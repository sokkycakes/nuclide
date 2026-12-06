"""Apply the MVD recording fixes to the canonical FTE worktree."""
from pathlib import Path
import argparse
p=argparse.ArgumentParser(); p.add_argument('--engine',type=Path,required=True); a=p.parse_args()
canonical=Path(__file__).resolve().parents[2].parent/'workspace/fteqw'
engine=a.engine.resolve()
if engine != canonical.resolve() and canonical.resolve() not in engine.parents:
    raise SystemExit('Expected the canonical FTE tree or its worktree')
path=engine/'engine/server/sv_ents.c'
raw=path.read_bytes(); text=raw.decode().replace('\r\n','\n')
old='''		if (client->pendingdeltabits[0] & UF_SV_REMOVE)
		{
			SV_EmitDeltaEntIndex(msg, 0, true, true);'''
new='''		if (client->pendingdeltabits[0] & UF_SV_REMOVE)
		{
			/* A fresh MVD recorder has no resend storage yet. The reset
			 * record needs capacity just like the entity records below. */
			if (outno >= outmax)
			{
				SV_ExpandNackFrames(client, outno+1, &frame);
				resend = frame->resend;
				outmax = frame->maxresend;
			}
			SV_EmitDeltaEntIndex(msg, 0, true, true);'''
if new not in text:
    assert text.count(old)==1
    text=text.replace(old,new,1)
# resend points to a 16-byte record, not a pointer-sized record. The old
# allocation, stride and copy size underallocated every frame on 64-bit builds.
text=text.replace('sizeof(newframes[i].resend)', 'sizeof(*newframes[i].resend)')
updated=text.replace('\n','\r\n').encode() if b'\r\n' in raw else text.encode()
if updated != raw:
    path.write_bytes(updated)
print(path)
path=engine/'engine/server/sv_user.c'
raw=path.read_bytes();text=raw.decode().replace('\r\n','\n')
start=text.index('if (client->prespawn_stage == PRESPAWN_CSPROGS)')
end=text.index('//send the data while possible+needed',start)
part=text[start:end]
part=part.replace('18+strlen(client->downloadfn)', '18+strlen("csprogs.dat")')
part=part.replace('ClientReliableWrite_String (client, client->downloadfn);',
                  '/* Demo playback accepts embedded code under this wire name only. */\n\t\t\t\t\tClientReliableWrite_String (client, "csprogs.dat");')
part=part.replace('\n\t\t\t\t\t\tClientReliableWrite_String (client, "csprogs.dat");', '\n\t\t\t\t\tClientReliableWrite_String (client, "csprogs.dat");')
assert 'ClientReliableWrite_String (client, "csprogs.dat");' in part
text=text[:start]+part+text[end:]
updated=text.replace('\n','\r\n').encode() if b'\r\n' in raw else text.encode()
if updated != raw:path.write_bytes(updated)
print(path)
path=engine/'engine/server/sv_mvd.c'
raw=path.read_bytes()
old=b'&demo.recorder.infosync, player);'
new=b'&demo.recorder.infosync, &player->userinfo);'
if old in raw:
    assert raw.count(old)==1
    path.write_bytes(raw.replace(old,new))
else:
    assert new in raw, 'Unexpected recorder userinfo synchronization layout'
print(path)
