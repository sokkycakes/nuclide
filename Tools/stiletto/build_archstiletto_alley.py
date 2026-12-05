"""Derive Archstiletto Alley from the current FTEW export, preserving geometry.

Only ENTS changes: a boss start on the central platform inside the arena and four challenger starts on each
colored side. Re-run after exporting the editable duel_alley Godot scene.
"""
from pathlib import Path
import re
import struct
ROOT = Path(__file__).resolve().parents[2]

def main():
    source = ROOT / 'base/maps/duel_alley.ftew'
    data = source.read_bytes()
    magic, version, size, models = struct.unpack_from('<4s3I', data)
    assert (magic, version, size) == (b'FTEW', 1, len(data))
    sections = [struct.unpack_from('<4s3I', data, 16 + i * 16) for i in range(5)]
    tag, offset, length, count = next(s for s in sections if s[0] == b'ENTS')
    entities = [dict(re.findall(r'"([^"\n]+)"\s+"([^"\n]*)"', block))
                for block in re.findall(r'\{([^{}]*)\}', data[offset:offset+length].rstrip(b'\0').decode())]
    starts = [e for e in entities if e.get('classname') == 'info_player_deathmatch']
    assert len(starts) == 2, 'Expected the authored red and blue starts'
    entities = [e for e in entities if e.get('classname') not in ('info_player_deathmatch', 'info_player_start', 'info_player_team1', 'info_player_team2')]
    entities[0]['message'] = 'Archstiletto - Alley'
    # Interior platform top is Z=-368; Z=128 is the outer roof, not a play surface.
    # Centered player hull extends 36 below its origin; leave 4 units to settle.
    entities.append({'classname': 'info_player_start', 'origin': '16 48 -328', 'angle': '90'})
    for start in starts:
        x, y, z = map(float, start['origin'].split())
        side = 1 if y < 0 else 2
        for dx in (-144, -48, 48, 144):
            spawn = {'classname': 'info_player_team%d' % side,
                     'origin': '%g %g %g' % (x+dx, y, z), 'angles': start['angles']}
            entities.append(spawn)
            entities.append(dict(spawn, classname='info_player_deathmatch'))
    replacement = (''.join('{\n'+''.join('"%s" "%s"\n' % pair for pair in e.items())+'}\n' for e in entities)+'\0').encode()
    output = bytearray(data[:96])
    for i, (tag, offset, length, count) in enumerate(sections):
        payload = replacement if tag == b'ENTS' else data[offset:offset+length]
        struct.pack_into('<4s3I', output, 16+i*16, tag, len(output), len(payload), count)
        output += payload
    struct.pack_into('<I', output, 8, len(output))
    target = ROOT / 'base/maps/arch_alley.ftew'
    target.write_bytes(output)
    # Every non-entity section, including collision/inline ladder models, is exact.
    for i, (tag, offset, length, count) in enumerate(sections):
        if tag == b'ENTS': continue
        _, new_offset, new_length, _ = struct.unpack_from('<4s3I', output, 16+i*16)
        assert data[offset:offset+length] == output[new_offset:new_offset+new_length]
    print('Built arch_alley.ftew from duel_alley.ftew; geometry unchanged, center boss + 8 side starts.')

if __name__ == '__main__': main()
