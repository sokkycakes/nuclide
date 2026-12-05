"""Install a validated candidate, refusing to overwrite concurrent model changes."""
from pathlib import Path
import hashlib,json,shutil,runpy
ROOT=Path(__file__).resolve().parents[2]
BUILD=ROOT/'worldsrc/build/phantomdust-juliet'
report=json.loads((BUILD/'report.json').read_text())
validation=json.loads((BUILD/'scene-validation.json').read_text())
assert set(validation)=={'pd_psycho_knife','pd_psycho_blade'}
assert len(report['clips'])==2
target=ROOT/'base/models/player/damus.iqm'
candidate=BUILD/'damus-phantomdust.iqm'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(candidate)==report['output_iqm_sha256'],'Candidate changed since validation'
assert all(v['validated_iqm_sha256']==sha(candidate) for v in validation.values()),'Validation is stale'
if sha(target)!=report['output_iqm_sha256']:
    previous_path=ROOT/'worldsrc/assets/juliet-phantomdust/report.json'
    previous=json.loads(previous_path.read_text()) if previous_path.exists() else {}
    replacing_import=(sha(target)==previous.get('output_iqm_sha256') and report['source_iqm_sha256']==previous.get('source_iqm_sha256'))
    assert sha(target)==report['source_iqm_sha256'] or replacing_import,'Live Juliet model changed; rebuild before installing'
    backup=BUILD/'damus-before-phantomdust.iqm'
    if backup.exists():assert sha(backup)==report['source_iqm_sha256'],'Pre-import backup differs'
    else:shutil.copy2(target,backup)
    if replacing_import:
        revision=BUILD/('damus-before-revision-'+sha(target)[:12]+'.iqm')
        if not revision.exists():shutil.copy2(target,revision)
    stage=target.with_suffix('.iqm.pd-new');shutil.copyfile(candidate,stage);stage.replace(target)
assets=ROOT/'worldsrc/assets/juliet-phantomdust';assets.mkdir(exist_ok=True)
for name in ['Juliet_PhantomDust.blend','source.json','report.json','scene-validation.json']:
    shutil.copy2(BUILD/name,assets/name)
assert sha(target)==report['output_iqm_sha256']
runpy.run_path(str(Path(__file__).with_name('root_motion.py')))
print('Installed both clips on Juliet:',target)
print('Editable scene:',assets/'Juliet_PhantomDust.blend')
