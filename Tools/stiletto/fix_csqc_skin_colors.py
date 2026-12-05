"""Apply skin color overrides before model-specific rendering can bypass them."""
from pathlib import Path
root=Path(__file__).resolve().parents[2]
p=root.parent/'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/client/pr_csqc.c'
s=p.read_text()
marker='\tout->customskin = (in->skinobject<0)?-in->skinobject:in->skinobject;'
patch="""
#ifdef QWSKINS
	/* Resolve entity colors before model-specific surface replacement/forced
	 * shader paths. GoldSrc replacements otherwise skip q1upper/q1lower. */
	if (out->customskin)
	{
		skinfile_t *sk = Mod_LookupSkin(out->customskin);
		if (sk)
		{
			if (sk->q1upper != Q1UNSPECIFIED)
				out->topcolour = sk->q1upper;
			if (sk->q1lower != Q1UNSPECIFIED)
				out->bottomcolour = sk->q1lower;
		}
	}
#endif
"""
if patch not in s:
    assert s.count(marker)==1
    p.write_text(s.replace(marker,marker+patch))
print('CSQC skin colors fixed:',p)
