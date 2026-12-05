"""Preserve an IQM surface's default textures when overriding its program."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine'
path = ENGINE / 'gl/gl_alias.c'
original = path.read_bytes()
text = original.decode()
old = '\t\tskin = skin?skin:NULL;'
new = '''\t\t/* A program override must retain this surface's original texture set.
\t\t * Ordinary IQM skins use regshader defaults, not an explicit skin. */
\t\tif (!skin && e->forcedshader)
\t\t{
\t\t\tint texframe = 0;
\t\t\tif (regshader->numdefaulttextures > 0)
\t\t\t{
\t\t\t\ttexframe = (int)(regshader->defaulttextures_fps *
\t\t\t\t\t(r_refdef.time - e->shaderTime - regshader->remaptime)) % regshader->numdefaulttextures;
\t\t\t\tif (texframe < 0)
\t\t\t\t\ttexframe += regshader->numdefaulttextures;
\t\t\t}
\t\t\tskin = regshader->defaulttextures + texframe;
\t\t}'''
if new not in text:
    assert text.count(old) == 1
    backup = ROOT / 'worldsrc/build/killer7/gl_alias.c.before'
    backup.parent.mkdir(parents=True, exist_ok=True)
    if not backup.exists():
        backup.write_bytes(original)
    path.write_bytes(text.replace(old, new).encode())
print('Forced material texture fix installed:', path)
