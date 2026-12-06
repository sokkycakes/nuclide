"""Native DLL regression/benchmark: damage, idle, animation, visibility, arena input.

Run --baseline before installing the new host to capture its idle paint cost.
FTEWEBCORE_DLL can select a staged host without changing the installed runtime.
"""
import ctypes as c
from ctypes import wintypes
import importlib.util
import json
import mimetypes
import os
from pathlib import Path
import statistics
import sys
import time
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/webcore-performance'
OUT.mkdir(parents=True, exist_ok=True)
spec = importlib.util.spec_from_file_location('webcore_types', ROOT.parent / 'workspace/webcore-fte/Tools/FTE/tests/test_timer_runtime.py')
t = importlib.util.module_from_spec(spec)
spec.loader.exec_module(t)

class Rect(c.Structure):
    _fields_ = [(n, c.c_int) for n in ['x', 'y', 'width', 'height']]

class Host:
    def __init__(self):
        dll = Path(os.environ.get('FTEWEBCORE_DLL', ROOT / 'ftewebcore.dll'))
        self.directories = [os.add_dll_directory(str(dll.parent)), os.add_dll_directory(str(ROOT))]
        self.lib = c.WinDLL(str(dll))
        get = self.lib.ftewebcore_get_api
        get.argtypes = [c.c_uint32, c.POINTER(t.API)]; get.restype = c.c_int
        self.api = t.API(); self.api.struct_size = c.sizeof(self.api)
        assert get(1, c.byref(self.api)) and self.api.initialize()
        self.execute = c.WINFUNCTYPE(None, c.c_void_p, c.c_char_p)(self.api.execute_javascript)
        self.resize = c.WINFUNCTYPE(None, c.c_void_p, c.c_int, c.c_int)(self.api.resize)
        self.move = c.WINFUNCTYPE(None, c.c_void_p, c.c_int, c.c_int)(self.api.mouse_move)
        self.property = c.WINFUNCTYPE(c.c_size_t, c.c_void_p, c.c_char_p, c.c_void_p, c.c_size_t)(self.api.get_property)
        self.buffers = []; self.values = []; self.commands = []; self.missing = []
        self.hud_state = None
        self.paints = []; self.latest = None; self.capture = True; self.view = None
        self.state = json.loads((ROOT / 'Tools/tests/fixtures/webcore-arena.json').read_text())
        self.instrument = b'''<script>window.draws=0;window.errors=[];window.addEventListener('error',e=>errors.push(e.message));var clear=CanvasRenderingContext2D.prototype.clearRect;CanvasRenderingContext2D.prototype.clearRect=function(){if(this.canvas.id==='c')draws++;return clear.apply(this,arguments)};</script>'''
        self.html = b'''<!doctype html><style>html,body{margin:0;background:transparent}#box{position:absolute;left:20px;top:20px;width:40px;height:30px;background:#00ff00}canvas{position:absolute;left:200px;top:100px}#scroll{position:absolute;left:50px;top:150px;width:80px;height:60px;overflow:scroll}#content{height:400px;background:linear-gradient(red,blue)}@keyframes slide{to{transform:translateX(80px)}}</style><div id=box></div><canvas id=small width=40 height=40></canvas><div id=scroll><div id=content></div></div><script>window.tick=0;setInterval(()=>tick++,30)</script>'''

        @t.RESOURCE_OPEN
        def resource_open(_u, url, data, size, mime, resource):
            if url == b'fte://data/performance.html': payload, kind = self.html, b'text/html'
            else:
                parts = urlsplit(url.decode())
                path = (ROOT / 'base' / parts.netloc / unquote(parts.path).lstrip('/')).resolve()
                if ROOT / 'base' not in path.parents or not path.is_file():
                    self.missing.append(str(path)); return 0
                payload = path.read_bytes()
                if path.name == 'index.html': payload = payload.replace(b'<head>', b'<head>' + self.instrument)
                kind = (mimetypes.guess_type(str(path))[0] or 'application/octet-stream').encode()
            buf = c.create_string_buffer(payload); kind = c.c_char_p(kind)
            self.buffers.extend([buf, kind]); data[0] = c.cast(buf, c.c_void_p)
            size[0] = len(payload); mime[0] = kind; resource[0] = c.c_void_p(len(self.buffers)); return 1

        @t.RESOURCE_CLOSE
        def resource_close(*_): pass

        @t.JS_QUERY
        def query(_u, request, reply, capacity):
            req = request.decode(); response = 'ok'
            if req == 'getarena': response = json.dumps(self.state)
            elif req == 'gethud' and self.hud_state is not None: response = json.dumps(self.hud_state)
            elif req.startswith('test:') and not reply: self.values.append(json.loads(req[5:]))
            elif req.startswith(('arena_action:', 'arena_preview:')):
                response = '{"ok":true}'
                if reply: self.commands.append(req)
            data = response.encode()
            if reply and capacity: c.memmove(reply, data + b'\0', min(capacity, len(data) + 1))
            return len(data)

        @t.PAINT
        def paint(_u, pixels, width, height, stride, rects, count):
            rects = c.cast(rects, c.POINTER(Rect))
            area = sum(rects[i].width * rects[i].height for i in range(count))
            self.paints.append((width, height, area))
            if self.capture: self.latest = (c.string_at(pixels, stride * height), width, height, stride)
        self.cb = t.Callbacks(c.sizeof(t.Callbacks), None, resource_open, resource_close, query, paint)

    def open(self, url, width=320, height=240):
        if self.view: self.api.destroy_view(self.view)
        self.paints.clear(); self.latest = None
        self.view = self.api.create_view(url.encode(), width, height, c.byref(self.cb))
        assert self.view
        self.execute(self.view, b'__fte_transparent:1')
        self.pump(.6)

    def pump(self, duration=.12, pause=.002):
        end = time.perf_counter() + duration; elapsed = []
        while time.perf_counter() < end:
            start = time.perf_counter(); self.api.update(); elapsed.append((time.perf_counter() - start) * 1000)
            if pause: time.sleep(pause)
        return elapsed

    def js(self, script):
        self.execute(self.view, script.encode()); self.pump()

    def value(self, expression):
        old = len(self.values)
        self.js("fte_query('test:'+JSON.stringify(" + expression + "))")
        assert len(self.values) > old
        return self.values[-1]

    def pixel(self, x, y):
        data, w, h, stride = self.latest
        return tuple(data[y * stride + x * 4:y * stride + x * 4 + 4])

    def reference(self):
        # A full repaint of unchanged content must match the retained partial image.
        before, w, h, _ = self.latest
        self.resize(self.view, w, h); self.pump()
        if self.latest[0] != before:
            from PIL import Image, ImageChops
            a = Image.frombytes('RGBA', (w,h), before, 'raw', 'BGRA', self.latest[3])
            b = Image.frombytes('RGBA', (w,h), self.latest[0], 'raw', 'BGRA', self.latest[3])
            diff = ImageChops.difference(a,b)
            # Cairo's clipped, scaled image filtering can round RGB by 1-2/255.
            # Alpha must match exactly; larger color errors indicate stale pixels.
            extrema = diff.getextrema()
            if extrema[3][1] or any(channel[1] > 2 for channel in extrema[:3]):
                a.save(OUT/'partial-failure.png'); b.save(OUT/'full-reference.png')
                diff.save(OUT/'difference.png')
                print('Pixel differences:', diff.convert('RGB').getbbox(), extrema, flush=True)
                raise AssertionError('partial image differs from a full repaint')

    def bench(self, label):
        self.capture = False; self.paints.clear()
        samples = self.pump(1, pause=1/60)
        result = dict(label=label, calls=len(samples), paints=len(self.paints),
                      dirty_pixels=sum(p[2] for p in self.paints), update_ms_mean=statistics.mean(samples),
                      update_ms_total=sum(samples), update_ms_max=max(samples))
        self.capture = True
        print(json.dumps(result), flush=True)
        return result

    def close(self):
        if self.view: self.api.destroy_view(self.view)
        self.api.shutdown()
        for directory in self.directories: directory.close()

def main():
    baseline = '--baseline' in sys.argv
    h = Host(); results = []
    try:
        h.open('fte://data/performance.html')
        results.append(h.bench('static'))
        if not baseline:
            assert results[-1]['paints'] == 0
            assert h.pixel(25,25) == (0,255,0,255)
            h.paints.clear()
            h.js("box.style.left='100px'")
            assert h.pixel(25,25)[3] == 0 and h.pixel(105,25) == (0,255,0,255)
            assert 0 < sum(p[2] for p in h.paints) < 320*240
            h.reference()
            h.js("small.getContext('2d').fillStyle='#ff0000';small.getContext('2d').fillRect(5,5,10,10)")
            assert h.pixel(207,107) == (0,0,255,255); h.reference()
            h.js("small.getContext('2d').clearRect(0,0,40,40)")
            assert h.pixel(207,107)[3] == 0; h.reference()
            h.js("document.getElementById('scroll').scrollTop=125")
            h.reference()
            h.js("box.style.animation='slide .4s linear infinite alternate'")
            h.paints.clear(); h.pump(.35)
            assert 2 <= len(h.paints) <= 23, h.paints
            h.js("box.style.animation='none'"); h.reference()
            h.execute(h.view, b'__fte_visible:0')
            old = h.value('tick'); h.paints.clear(); h.pump(.2)
            assert h.value('tick') == old and not h.paints
            h.execute(h.view, b'__fte_visible:1'); h.pump()
            assert h.value('tick') > old and h.paints
            h.resize(h.view, 480, 300); h.pump()
            assert h.latest[1:3] == (480,300); h.reference()

        h.open('fte://data/web/ql-menu/index.html?mode=arena', 1280, 720)
        h.pump(2)
        assert not h.value('errors')
        assert not h.value('Array.from(document.images).some(i=>!i.naturalWidth)')
        before = h.value('draws')
        results.append(h.bench('arena-idle'))
        assert h.value('draws') == before, 'stationary arena kept redrawing'
        if not baseline:
            assert results[-1]['paints'] == 0, results[-1]
            # FTE's own event loop can dispatch DOM timers before host.update.
            # Snapshot polling must defer its bridge call until a rendering update.
            user32 = c.WinDLL('user32')
            msg = wintypes.MSG()
            user32.PeekMessageW.argtypes = [c.POINTER(wintypes.MSG), wintypes.HWND, c.c_uint, c.c_uint, c.c_uint]
            user32.TranslateMessage.argtypes = [c.POINTER(wintypes.MSG)]
            user32.DispatchMessageW.argtypes = [c.POINTER(wintypes.MSG)]
            h.paints.clear()
            for _ in range(30):
                time.sleep(.025)
                while user32.PeekMessageW(c.byref(msg), None, 0, 0, 1):
                    user32.TranslateMessage(c.byref(msg))
                    user32.DispatchMessageW(c.byref(msg))
                h.api.update()
            assert h.value('draws') == before and not h.paints, 'external Windows timer pump churned arena state'
            h.paints.clear(); h.move(h.view, 210, 20); h.pump()
            assert h.value('draws') == before, 'cursor forced canvas redraw'
            assert h.paints and max(p[2] for p in h.paints) < 1280*720/2
            h.reference()
        h.state['players'][0] = 'Changed player'; h.pump(.4)
        assert h.value('draws') > before
        if not baseline: h.reference()
        h.js("document.getElementById('c').dispatchEvent(new MouseEvent('click',{clientX:500,clientY:228,bubbles:true}))")
        assert any('hero_vagrant' in cmd for cmd in h.commands)
        assert not h.value('errors')
        from PIL import Image
        data, w, ht, stride = h.latest
        Image.frombytes('RGBA', (w,ht), data, 'raw', 'BGRA', stride).save(OUT / ('arena-baseline.png' if baseline else 'arena-optimized.png'))
        (OUT / ('baseline.json' if baseline else 'optimized.json')).write_text(json.dumps(results, indent=2))
        print('PASS native performance and rendering checks', flush=True)
    finally: h.close()

if __name__ == '__main__': main()
