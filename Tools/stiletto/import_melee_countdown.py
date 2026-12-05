"""Extract Melee 1.02's countdown motion, without importing its artwork.

The tdsce model in IfAll.dat supplies five 59-frame HSD animation clips.
ifTime_UpdateCountdown selects them in 5-to-1 order and restarts at frame zero.
Only the original X/Y scale keys are shipped; the HUD keeps its own typeface
and center anchor. See docs/workflows/melee-countdown.md for source references.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct


ROOT = Path(__file__).resolve().parents[2]


def u32(data, offset):
    return struct.unpack_from('>I', data, offset)[0]


def extract_ifall(iso):
    with Path(iso).open('rb') as disc:
        header = disc.read(0x440)
        if header[:6] != b'GALE01' or header[7] != 2 or u32(header, 0x1c) != 0xc2339f3d:
            raise ValueError('Expected a US Melee 1.02 GameCube ISO (GALE01 revision 2).')
        disc.seek(u32(header, 0x424))
        fst = disc.read(u32(header, 0x428))
        count = u32(fst, 8)
        strings = count * 12
        for index in range(1, count):
            tag, offset, size = struct.unpack_from('>III', fst, index * 12)
            if tag >> 24:
                continue
            name_at = strings + (tag & 0xffffff)
            name = fst[name_at:fst.index(b'\0', name_at)].decode('ascii')
            if name.lower() == 'ifall.dat':
                disc.seek(offset)
                data = disc.read(size)
                if len(data) != size:
                    raise ValueError('Truncated IfAll.dat in disc image.')
                return data
    raise ValueError('IfAll.dat was not found in the disc filesystem.')


class Archive:
    def __init__(self, data):
        size, data_size, relocations, roots, externs = struct.unpack_from('>5I', data)
        if size != len(data):
            raise ValueError('Invalid DAT size.')
        self.data = data[32:32 + data_size]
        root_at = 32 + data_size + relocations * 4
        strings_at = root_at + (roots + externs) * 8
        self.symbols = {}
        for index in range(roots):
            address, name_offset = struct.unpack_from('>II', data, root_at + index * 8)
            start = strings_at + name_offset
            name = data[start:data.index(b'\0', start)].decode('ascii')
            self.symbols[name] = address

    def uint(self, offset):
        return u32(self.data, offset)

    def pointers(self, offset):
        result = []
        while offset and self.uint(offset):
            result.append(self.uint(offset))
            offset += 4
        return result

    def tracks(self, animation):
        aobj = self.uint(animation + 8)
        end_frame = struct.unpack_from('>f', self.data, aobj + 4)[0]
        track = self.uint(aobj + 8)
        result = {}
        while track:
            length = self.uint(track + 4)
            start_frame = struct.unpack_from('>f', self.data, track + 8)[0]
            kind, value_format, slope_format, _ = self.data[track + 12:track + 16]
            stream = self.uint(track + 16)
            result[kind] = {
                'keys': decode_keys(self.data[stream:stream + length], value_format),
                'stream': self.data[stream:stream + length].hex(),
                'valueFormat': value_format, 'slopeFormat': slope_format,
                'startFrame': start_frame,
            }
            if start_frame != 0:
                raise ValueError('Unexpected countdown track start frame.')
            track = self.uint(track)
        return end_frame, result


def decode_keys(stream, value_format):
    """Read HSD constant/linear keys (the only opcodes in these scale clips).

    Values and variable-length frame delays are little-endian within a DAT.
    The opcode on a key describes interpolation from that key to the next.
    This follows HSD_FObjInterpretAnim/FObjUpdateAnim in the decompilation.
    """
    cursor, frame, keys = 0, 0, []

    def byte():
        nonlocal cursor
        value = stream[cursor]
        cursor += 1
        return value

    def value():
        nonlocal cursor
        kind = value_format & 0xe0
        fmt = {0: '<f', 0x20: '<h', 0x40: '<H', 0x60: '<b', 0x80: '<B'}[kind]
        raw = struct.unpack_from(fmt, stream, cursor)[0]
        cursor += struct.calcsize(fmt)
        return raw if kind == 0 else raw / (1 << (value_format & 0x1f))

    while cursor < len(stream):
        tag = byte()
        opcode, count = tag & 15, ((tag >> 4) & 7) + 1
        shift = 3
        while tag & 0x80:
            tag = byte()
            count += (tag & 0x7f) << shift
            shift += 7
        if opcode not in (1, 2):
            raise ValueError('Unexpected countdown interpolation opcode: %s' % opcode)
        for _ in range(count):
            keys.append([frame, value(), opcode])
            wait, shift = 0, 0
            while True:
                tag = byte()
                wait |= (tag & 0x7f) << shift
                shift += 7
                if not tag & 0x80:
                    break
            frame += wait
    return keys


def sample_curve(keys, frame):
    for index in range(1, len(keys)):
        previous, following = keys[index - 1], keys[index]
        if frame < following[0]:
            if previous[2] == 1:
                return previous[1]
            t = (frame - previous[0]) / (following[0] - previous[0])
            return previous[1] + (following[1] - previous[1]) * t
    return keys[-1][1]


def import_motion(data):
    archive = Archive(data)
    model = archive.uint(archive.symbols['tdsce'])
    animations = archive.pointers(archive.uint(model + 4))
    if len(animations) != 5 or archive.uint(model + 8) != 0 or archive.uint(model + 12) != 0:
        raise ValueError('Unexpected Melee countdown model/animation layout.')
    clips, evidence = {}, {}
    for index, animation in enumerate(animations):
        child = archive.uint(animation)
        visible = []
        while child:
            end_frame, tracks = archive.tracks(child)
            if end_frame != 59 or set(tracks) != {6, 8, 9, 12}:
                raise ValueError('Unexpected countdown duration or motion channels.')
            if sample_curve(tracks[12]['keys'], 0) > 0.5:
                visible.append(tracks)
            child = archive.uint(child + 4)
        if len(visible) != 1:
            raise ValueError('Expected exactly one visible digit per clip.')
        digit = str(5 - index)
        tracks = visible[0]
        # Vertical translation is constant per digit, authored for its mesh.
        # Preserve our screen-center anchor rather than the Melee timer anchor.
        if len({key[1] for key in tracks[6]['keys']}) != 1:
            raise ValueError('Unexpected animated countdown translation.')
        clips[digit] = {'x': tracks[8]['keys'], 'y': tracks[9]['keys']}
        evidence[digit] = tracks
    reference = [sample_curve(clips['5'][axis], 5) for axis in ('x', 'y')]
    motion = {'fps': 60, 'lastFrame': 59, 'referenceScale': reference, 'clips': clips}
    return motion, evidence


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument('--iso', type=Path)
    source.add_argument('--dat', type=Path)
    parser.add_argument('--output', type=Path, default=ROOT / 'base/data/web/hud/countdown-data.js')
    parser.add_argument('--evidence', type=Path, default=ROOT / 'worldsrc/build/countdown-melee/extracted-motion.json')
    args = parser.parse_args()
    data = extract_ifall(args.iso) if args.iso else args.dat.read_bytes()
    motion, tracks = import_motion(data)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text('// Generated by Tools/stiletto/import_melee_countdown.py from GALE01 IfAll.dat.\n'
                           '// Original motion only; the HUD supplies its own font and center position.\n'
                           'window.MELEE_COUNTDOWN = ' + json.dumps(motion, separators=(',', ':')) + ';\n')
    args.evidence.parent.mkdir(parents=True, exist_ok=True)
    args.evidence.write_text(json.dumps({'sha256': hashlib.sha256(data).hexdigest(),
                                        'motion': motion, 'tracks': tracks}, indent=2))
    print('Imported the five original Melee countdown scale clips:', args.output)


if __name__ == '__main__':
    main()
