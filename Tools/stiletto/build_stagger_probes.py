"""Compile diagnostics separately from the production game programs."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
for kind, output in [('server', 'stagger_framework'), ('client', 'stagger_client')]:
    directory = ROOT/'base/src'/kind
    source = (directory/'progs.src').read_text().replace('#endlist',
        '../../../Tools/tests/parallel_stagger_'+kind+'.qc\n#endlist')
    with tempfile.NamedTemporaryFile(mode='w', suffix='.src', dir=directory, delete=False) as f:
        f.write(source)
        temporary = Path(f.name)
    try:
        result = subprocess.run([str(ROOT/'fteqcc.exe'), '-srcfile', temporary.name,
            '-o', str(ROOT/'base/maps'/(output+'.dat'))], cwd=directory, capture_output=True, text=True)
        (ROOT/'worldsrc/build'/('stagger-'+kind+'-compile.log')).write_text(result.stdout+result.stderr)
        print(kind, result.returncode, result.stdout[-400:])
        if result.returncode: raise SystemExit(result.returncode)
    finally:
        temporary.unlink()
