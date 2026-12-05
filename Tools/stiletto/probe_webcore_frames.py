"""Install/remove a temporary, low-overhead GL frame probe in the active engine."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/gl/gl_screen.c'
ANCHOR = '\t\tRSpeedMark();\n\t\tVID_SwapBuffers();'
PROBE = '''\t\t/* Temporary WebCore frame diagnostic: the fixture alternates cyan/magenta. */
\t\t{
\t\t\tstatic cvar_t *probe;
\t\t\tstatic unsigned samples, missing;
\t\t\tif (!probe) probe = Cvar_Get("gl_webcore_frame_probe", "0", 0, "Diagnostics");
\t\t\tif (probe->ival)
\t\t\t{
\t\t\t\tunsigned char pixel[4];
\t\t\t\tqglReadPixels(probe->ival == 2 ? vid.pixelwidth/4 : vid.pixelwidth/2, probe->ival == 2 ? vid.pixelheight*3/10 : vid.pixelheight/2, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
\t\t\t\t++samples;
\t\t\t\tif (probe->ival == 2 ? !(pixel[0] > 100 && pixel[0] == pixel[1] && pixel[1] == pixel[2]) : !(pixel[2] > 80 && ((pixel[0] > 80 && pixel[1] < 30) || (pixel[1] > 80 && pixel[0] < 30))))
\t\t\t\t\t++missing;
\t\t\t\tif (!(samples % 120)) Con_Printf("WEBCORE_FRAME_PROBE samples=%u missing=%u rgba=%u,%u,%u,%u\\n", samples, missing, pixel[0], pixel[1], pixel[2], pixel[3]);
\t\t\t}
\t\t}
'''

source = SOURCE.read_bytes().decode().replace('\r\n', '\n')
if '--remove' in sys.argv:
    assert source.count(PROBE) == 1
    source = source.replace(PROBE, '')
else:
    assert source.count(ANCHOR) == 1 and PROBE not in source
    source = source.replace(ANCHOR, PROBE + ANCHOR)
SOURCE.write_bytes(source.encode())
print(SOURCE)
