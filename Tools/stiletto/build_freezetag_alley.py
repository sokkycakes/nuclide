"""Derive lobby-ready Freeze Tag Alley without rebuilding unchanged geometry.

The playtest map is an FTEW: only its entity section changes, and every other
section stays byte-identical to duel_alley.ftew. The Q3 BSP entity lump is
still replaced for the local BSP probe; the playtest omits that BSP when the
FTEW is present. The matching editable .map gets the same entities.
"""
from pathlib import Path
import re
import struct

ROOT = Path(__file__).resolve().parents[2]
EXTRA = '''
{
"classname" "info_player_deathmatch"
"origin" "112 -1040 -588"
"angle" "90"
}
{
"classname" "info_player_deathmatch"
"origin" "-80 1136 -588"
"angle" "270"
}
{
"classname" "info_player_start"
"origin" "16 -1040 -588"
"angle" "90"
}
{
"classname" "info_intermission"
"origin" "16 -1040 -460"
"angles" "15 90 0"
}
'''


def team_spawns(entities):
    """Keep neutral warmup starts, and author separate red/blue match starts."""
    result = []
    for block in re.findall(r'\{[^{}]*\}', entities):
        if '"classname" "info_player_deathmatch"' not in block:
            continue
        origin = re.search(r'"origin"\s+"([^"]+)"', block).group(1)
        # spawns.def names team1 red and team2 blue. Alley's positive-Y
        # platform is blue; its negative-Y platform is red.
        side = 2 if float(origin.split()[1]) > 0 else 1
        result.append(block.replace('info_player_deathmatch', f'info_player_team{side}'))
    assert len(result) == 4
    assert sum('info_player_team1' in block for block in result) == 2
    assert sum('info_player_team2' in block for block in result) == 2
    return '\n' + '\n'.join(result) + '\n'


def write_ftew(folder):
    """Team and warmup starts on the current Alley FTEW. Geometry stays exact."""
    data = (folder / 'duel_alley.ftew').read_bytes()
    magic, version, size, _models = struct.unpack_from('<4s3I', data)
    assert (magic, version, size) == (b'FTEW', 1, len(data))
    sections = [struct.unpack_from('<4s3I', data, 16 + i * 16) for i in range(5)]
    _tag, offset, length, _count = next(s for s in sections if s[0] == b'ENTS')
    raw = data[offset:offset + length].rstrip(b'\0').decode()
    entities = [dict(re.findall(r'"([^"\n]+)"\s+"([^"\n]*)"', block))
                for block in re.findall(r'\{([^{}]*)\}', raw)]
    starts = [e for e in entities if e.get('classname') == 'info_player_deathmatch']
    assert len(starts) == 2, 'Expected the authored red and blue starts'
    kept = [e for e in entities if e.get('classname') != 'info_player_deathmatch']
    assert any(e.get('classname') == 'info_intermission' for e in kept)
    for entity in kept:
        if entity.get('classname') == 'worldspawn':
            entity['message'] = 'Freeze Tag - Alley'
    extras = [
        {'classname': 'info_player_deathmatch', 'origin': '112 -1040 -588', 'angle': '90'},
        {'classname': 'info_player_deathmatch', 'origin': '-80 1136 -588', 'angle': '270'},
    ]
    deathmatch = starts + extras
    teams = []
    for spawn in deathmatch:
        y = float(spawn['origin'].split()[1])
        copy = dict(spawn, classname='info_player_team%d' % (2 if y > 0 else 1))
        teams.append(copy)
    assert sum(t['classname'] == 'info_player_team1' for t in teams) == 2
    assert sum(t['classname'] == 'info_player_team2' for t in teams) == 2
    entities = kept + deathmatch + teams + [
        {'classname': 'info_player_start', 'origin': '16 -1040 -588', 'angle': '90'}]
    replacement = (''.join(
        '{\n' + ''.join('"%s" "%s"\n' % pair for pair in entity.items()) + '}\n'
        for entity in entities) + '\0').encode()
    output = bytearray(data[:96])
    for i, (tag, src_offset, src_length, count) in enumerate(sections):
        payload = replacement if tag == b'ENTS' else data[src_offset:src_offset + src_length]
        struct.pack_into('<4s3I', output, 16 + i * 16, tag, len(output), len(payload), count)
        output += payload
    struct.pack_into('<I', output, 8, len(output))
    for i, (tag, src_offset, src_length, _count) in enumerate(sections):
        if tag == b'ENTS':
            continue
        _tag, new_offset, new_length, _new_count = struct.unpack_from('<4s3I', output, 16 + i * 16)
        assert data[src_offset:src_offset + src_length] == output[new_offset:new_offset + new_length]
    (folder / 'ft_alley.ftew').write_bytes(output)


def main():
    folder = ROOT / 'base/maps'
    source = (folder / 'duel_alley.map').read_text()
    source = source.replace('"classname" "worldspawn"',
                            '"classname" "worldspawn"\n"message" "Freeze Tag - Alley"', 1)
    source += EXTRA
    (folder / 'ft_alley.map').write_text('// Derived from duel_alley by build_freezetag_alley.py\n' + source + team_spawns(source))
    data = bytearray((folder / 'duel_alley.bsp').read_bytes())
    assert data[:4] == b'IBSP' and struct.unpack_from('<i', data, 4)[0] == 46, 'Expected Quake 3 BSP'
    offset, size = struct.unpack_from('<ii', data, 8)
    entities = bytes(data[offset:offset + size]).rstrip(b'\0').decode('ascii')
    entities = entities.replace('"classname" "worldspawn"',
                                '"classname" "worldspawn"\n"message" "Freeze Tag - Alley"', 1)
    entities += EXTRA
    replacement = (entities + team_spawns(entities) + '\0').encode('ascii')
    data += b'\0' * (-len(data) % 4)
    struct.pack_into('<ii', data, 8, len(data), len(replacement))
    data += replacement
    (folder / 'ft_alley.bsp').write_bytes(data)
    assert entities.count('"classname" "info_player_deathmatch"') == 4
    write_ftew(folder)
    print('Built ft_alley.ftew, ft_alley.map and ft_alley.bsp (two starts per team, four neutral warmup starts).')


if __name__ == '__main__':
    main()
