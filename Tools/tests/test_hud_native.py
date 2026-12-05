"""Benchmark the real WebCore HUD; capture retained/full repaint parity."""
import json
import sys
from pathlib import Path
from PIL import Image, ImageChops
from test_webcore_performance import Host, OUT

def save(h, name):
    data, w, height, stride = h.latest
    image = Image.frombytes('RGBA', (w, height), data, 'raw', 'BGRA', stride)
    image.save(OUT / name)
    return image

def main():
    baseline = '--baseline' in sys.argv
    h = Host()
    results = []
    try:
        for w, height in [(960, 720), (1920, 1440), (2880, 2160)]:
            h.open('fte://data/web/hud/index.html', w, height)
            h.pump(1)
            h.js("refreshState=function(){};HudState.duelWarmup=false;HudState.playerOne.name='Alice';HudState.playerTwo.name='Bob'")
            assert not h.value('errors'), h.value('errors')
            results.append(h.bench(f'{w}x{height}-idle'))
            if not baseline:
                assert results[-1]['paints'] == 0, results[-1]
                assert h.value('canvas.width') == w
                assert h.value('canvas.height') == height
            h.js("window.motion=setInterval(function(){HudState.speed=(HudState.speed+7)%999},16)")
            results.append(h.bench(f'{w}x{height}-moving'))
            h.js('clearInterval(motion)')
            if not baseline:
                assert results[-1]['paints'] > 10, results[-1]
                assert results[-1]['dirty_pixels'] < w*height*3, results[-1]
                h.js("window.combat=setInterval(function(){HudState.speed=(HudState.speed+7)%999;applyHudData({health:Math.max(1,HudState.health-1),ammoCurrent:Math.floor(HudState.speed)%30,reload:1+HudState.speed/1000})},16)")
                results.append(h.bench(f'{w}x{height}-combat'))
                h.js('clearInterval(combat)'); h.pump(.8)
                # Restore a predictable frame and compare each retained layer
                # with the original single-canvas rendering at native density.
                for state in [
                    "HudState.speed=321",
                    "HudState.health=1;HudState.healthVisualState='low';HudState.reloadSeconds=1.2",
                    "HudState.healthVisualState='dead';HudState.reloadSeconds=0;HudState.resourceAtMax=true",
                    "HudState.duelWarmup=true",
                    "HudState.archstiletto=true;HudState.archPhase='ROUND';HudState.bossHealth=450;HudState.bossHealthMax=1000;HudState.bossTimeRemaining=59;HudState.challengersAlive=3",
                    "HudState.freezeTag=true;HudState.frozen=true;HudState.thawPercent=42",
                    "HudState.frozen=false;HudState.archstiletto=false;HudState.duelWarmup=false;HudSettings.showDecorativeRing=false",
                ]:
                    h.js(state)
                    retained = save(h, 'hud-retained.png')
                    h.js('window.retainedRender=render;render=renderFull;setHudLayersVisible(false);render()')
                    full = save(h, 'hud-full.png')
                    diff = ImageChops.difference(retained, full)
                    extrema = diff.getextrema()
                    # Independent transparent canvases introduce at most a few
                    # Cairo blend-rounding levels, especially overlapping text.
                    if any(v[1] > 4 for v in extrema):
                        diff.save(OUT / 'hud-difference.png')
                        raise AssertionError((state, extrema))
                    h.js('render=retainedRender;invalidateHudLayers();render()')
                h.js('HudState.visible=false')
                assert not save(h, 'hud-hidden.png').getbbox()
                h.js('HudState.visible=true;HudSettings.showDecorativeRing=true')
                h.resize(h.view, w//2, height//2); h.pump(.3)
                assert h.value('canvas.width') == w//2
                assert not h.value('errors')
            save(h, f'hud-{w}-' + ('baseline.png' if baseline else 'native.png'))
        (OUT / ('hud-baseline.json' if baseline else 'hud-native.json')).write_text(json.dumps(results, indent=2))
        print('PASS HUD benchmark' + ('' if baseline else ' and retained/full rendering parity'), flush=True)
    finally:
        h.close()

if __name__ == '__main__':
    main()
