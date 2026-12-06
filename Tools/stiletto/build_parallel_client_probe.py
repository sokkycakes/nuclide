from pathlib import Path
import subprocess
import tempfile
import sys

ROOT = Path(__file__).resolve().parents[2]
source_dir = ROOT / 'base/src/client'
fixture = 'countdown_audio_client' if '--audio' in sys.argv else 'parallel_weapon_client'
source = (source_dir / 'progs.src').read_text().replace(
    '#endlist', '../../../Tools/tests/' + fixture + '.qc\n#endlist')
with tempfile.NamedTemporaryFile(mode='w', suffix='.src', prefix='parallel_weapon_',
                                 dir=source_dir, delete=False) as handle:
    handle.write(source)
    source_path = Path(handle.name)
try:
    result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', source_path.name,
                             '-o', str(ROOT/('base/maps/' + fixture + '.dat'))],
                            cwd=source_dir, capture_output=True, text=True)
    (ROOT/'worldsrc/build/csqc-weapon-constructor/probe-client-compile.log').write_text(result.stdout+result.stderr)
    print(result.stdout[-1000:] + result.stderr[-1000:])
    raise SystemExit(result.returncode)
finally:
    source_path.unlink()
