"""Recover Dan's authored toon/gradation images from an HSD archive.

No source code or model geometry is copied. Reads relocated TObj descriptors,
validates their exported image symbols, and decodes GX RGB5A3 / RGBA8 tiles.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[2]


def extract(path, output):
    archive = path.read_bytes()
    size, length, relocations, publics, externals = struct.unpack_from('>5I', archive)
    assert size == len(archive)
    data = archive[32:32 + length]
    def u32(offset):
        return struct.unpack_from('>I', data, offset)[0]
    table = 32 + length
    pointers = {u32(struct.unpack_from('>I', archive, table + i * 4)[0])
                for i in range(relocations)}
    roots = table + relocations * 4
    strings = roots + (publics + externals) * 8
    symbols = {}
    for i in range(publics):
        offset, name = struct.unpack_from('>II', archive, roots + i * 8)
        start = strings + name
        symbols[offset] = archive[start:archive.index(b'\0', start)].decode('ascii')
    output.mkdir(parents=True, exist_ok=True)
    report = {'source': str(path), 'sha256': hashlib.sha256(archive).hexdigest(), 'images': {}}
    for kind, coord, fmt in [('toon', 4, 5), ('gradation', 5, 6)]:
        found = []
        for offset in sorted(pointers):
            if offset + 92 > length or u32(offset + 64) & 15 != coord:
                continue
            image = u32(offset + 76)
            if not 0 < image < length - 24:
                continue
            pixels, width, height, format_, mipmap, lo, hi = struct.unpack_from('>IHHIIff', data, image)
            symbol_kind = 'grad' if kind == 'gradation' else kind
            if symbol_kind + '_rampimage' not in symbols.get(pixels, ''):
                continue
            assert format_ == fmt and width == 4 and not mipmap
            found.append((pixels, width, height, u32(offset + 64), u32(offset + 72)))
        assert found and len(set(found)) == 1, (kind, found)
        pixels, width, height, flags, filter_ = found[0]
        rgba = bytearray()
        for y in range(height):
            for x in range(width):
                tile = ((y // 4) * ((width + 3) // 4) + x // 4)
                index = (y % 4) * 4 + x % 4
                if fmt == 5:
                    value = struct.unpack_from('>H', data, pixels + tile * 32 + index * 2)[0]
                    if value & 0x8000:
                        rgb = [((value >> shift) & 31) for shift in (10, 5, 0)]
                        r, g, b = [(v << 3) | (v >> 2) for v in rgb]
                        a = 255
                    else:
                        r, g, b = [((value >> shift) & 15) * 17 for shift in (8, 4, 0)]
                        v = (value >> 12) & 7
                        a = (v << 5) | (v << 2) | (v >> 1)
                else:
                    base = pixels + tile * 64 + index * 2
                    a, r = data[base:base + 2]
                    g, b = data[base + 32:base + 34]
                rgba.extend((b, g, r, a))
        # Top-origin uncompressed BGRA TGA; preserves GX texel row order.
        header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
        target = output / ('dan_' + kind + '.tga')
        target.write_bytes(header + rgba)
        report['images'][kind] = dict(symbol=symbols[pixels], offset=pixels,
            width=width, height=height, gx_format=fmt, flags=hex(flags),
            mag_filter=filter_, sha256=hashlib.sha256(target.read_bytes()).hexdigest())
    (output / 'provenance.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', type=Path, default=Path(
        r'D:\Documents\killer7\killer7\Data\3DData\Common\Model\Chara\Dan\Dan_M00.dat'))
    parser.add_argument('--output', type=Path, default=ROOT / 'base/textures/killer7')
    args = parser.parse_args()
    extract(args.source, args.output)
