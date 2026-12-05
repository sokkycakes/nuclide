"""Check the EX meter in the installed WebCore renderer."""
from pathlib import Path
from PIL import Image, ImageChops
from test_webcore_performance import Host
OUT = Path(__file__).resolve().parents[2] / 'worldsrc/build/ex_gauge'
OUT.mkdir(parents=True, exist_ok=True)
h = Host()
try:
    h.open('fte://data/web/hud/index.html', 1440, 1080)
    h.pump(1)
    h.hud_state = {"groove": 1, "resource": 0, "resourceMax": 100}
    assert h.value('AssetLoader.images.gaugeFull.naturalWidth') > 0
    captures = []
    for charge in [0, 50, 100]:
        h.hud_state['resource'] = charge
        h.js('refreshState();render()')
        assert h.value('HudState.resource') == charge
        assert h.value('HudState.resourceCount') == (1 if charge == 100 else 0)
        assert h.value('HudState.resourceAtMax') == (charge == 100)
        data, w, height, stride = h.latest
        img = Image.frombytes('RGBA', (w, height), data, 'raw', 'BGRA', stride)
        img.save(OUT / ('hud-ex-%s.png' % charge))
        captures.append(img.crop((63, 921, 545, 954)))
        # Sample both halves away from the overlaid charge number.
        left = img.getpixel((100, 937))
        right = img.getpixel((500, 937))
        yellow = lambda pixel: pixel[0] > 180 and pixel[1] > 150 and pixel[2] < 100
        assert yellow(left) == (charge >= 50), (charge, left)
        assert yellow(right) == (charge == 100), (charge, right)
    assert ImageChops.difference(captures[0], captures[1]).getbbox()
    assert ImageChops.difference(captures[1], captures[2]).getbbox()
    h.js('refreshState=function(){};WebCoreHud_Receive({groove:1,resource:12.5,resourceMax:100})')
    assert h.value('HudState.resource') == 12.5
    assert h.value('HudState.resourceCount') == 0
    assert not h.value('errors'), h.value('errors')
    print('PASS: native WebCore empty, half, full; charge count and retained redraw')
finally:
    h.close()
