"""Create the selectable Duel fixture from the native world lab geometry."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[2]
s = (root/'worldsrc/maps/editor_lab.tscn').read_text()
s = re.sub(r' uid="[^"]*"', '', s)
s = s.replace('map_script = "res://maps/editor_lab.qc"', 'map_name = "duel_parallel_lab"')
s = s.replace('Stiletto native world lab', 'Parallel Play lab')
s = s.replace('-5.1660786, 1.5, 6', '-8, 1.5, 6')
s = s.replace('0.9800666, 0, 0.19866933, 0, 1, 0, -0.19866933, 0, 0.9800666, -2.4993238, 1.5, 6',
              '-1, 0, 0, 0, 1, 0, 0, 0, -1, 8, 1.5, -6')
(root/'worldsrc/maps/duel_parallel_lab.tscn').write_text(s)
