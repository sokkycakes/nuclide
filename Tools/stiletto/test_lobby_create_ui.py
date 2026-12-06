"""Exercise creation failure/retry in both title menus using the shipped WebCore."""
import ctypes as c
import importlib.util
import json
import mimetypes
import os
from pathlib import Path
import time
from urllib.parse import unquote, urlsplit
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'worldsrc/build/lobby-reuse/ui'
spec = importlib.util.spec_from_file_location('webcore_types', ROOT.parent / 'workspace/webcore-fte/Tools/FTE/tests/test_timer_runtime.py')
t = importlib.util.module_from_spec(spec); spec.loader.exec_module(t)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    directory = os.add_dll_directory(str(ROOT))
    lib = c.WinDLL(str(ROOT/'ftewebcore.dll'))
    get = lib.ftewebcore_get_api; get.argtypes=[c.c_uint32,c.POINTER(t.API)]; get.restype=c.c_int
    api=t.API(); api.struct_size=c.sizeof(api)
    assert get(1,c.byref(api)) and api.initialize()
    buffers=[]; results=[]; commands=[]; paints=[]
    state={}; mode=['failure']
    cache={'rows': [], 'ready': 0, 'reads': 0}; joins=[]
    error='Could not open the LAN lobby. Another game window may still be hosting on this port. Leave that lobby and try again.'
    @t.RESOURCE_OPEN
    def resource_open(_u,url,data,size,mime,resource):
        parts=urlsplit(url.decode()); path=(ROOT/'base'/parts.netloc/unquote(parts.path).lstrip('/')).resolve()
        if ROOT/'base' not in path.parents or not path.is_file(): return 0
        payload=path.read_bytes(); buf=c.create_string_buffer(payload)
        kind=c.c_char_p((mimetypes.guess_type(str(path))[0] or 'application/octet-stream').encode())
        buffers.extend([buf,kind]); data[0]=c.cast(buf,c.c_void_p); size[0]=len(payload); mime[0]=kind; resource[0]=c.c_void_p(len(buffers)); return 1
    @t.RESOURCE_CLOSE
    def resource_close(*_): pass
    @t.JS_QUERY
    def query(_u,request,reply,capacity):
        req=request.decode(); response='ok'
        if req=='getlobby': response=json.dumps(state)
        elif req=='gethostcache':
            cache['reads'] += 1
            response=json.dumps(cache['rows'] if time.monotonic() >= cache['ready'] else [])
        elif req.startswith('lobby_join:') and reply: joins.append(req[11:])
        elif req.startswith('test:') and not reply: results.append(json.loads(req[5:]))
        elif req.startswith('cbuf:') and reply:
            commands.append(req[5:])
            if req[5:] in ('lobby_create_lan','lobby_create_online'):
                state.clear()
                if mode[0]=='failure': state.update(active=False,phase='IDLE',players=[],error=error)
                elif mode[0]=='success': state.update(active=True,isHost=True,phase='WAITING',players=[{'seat':0}])
        encoded=response.encode()
        if reply and capacity: c.memmove(reply,encoded+b'\0',min(capacity,len(encoded)+1))
        return len(encoded)
    @t.PAINT
    def paint(_u,pixels,w,h,stride,_r,_count): paints[:]=[(c.string_at(pixels,stride*h),w,h,stride)]
    cb=t.Callbacks(c.sizeof(t.Callbacks),None,resource_open,resource_close,query,paint)
    execute=c.WINFUNCTYPE(None,c.c_void_p,c.c_char_p)(api.execute_javascript)
    def pump(seconds=.2):
        end=time.monotonic()+seconds
        while time.monotonic()<end: api.update(); time.sleep(.005)
    try:
        for menu in ('title-menu','title-menu-v2'):
            commands.clear(); state.clear(); mode[0]='failure'
            view=api.create_view(('fte://data/web/'+menu+'/index.html').encode(),960,720,c.byref(cb))
            def js(source): execute(view,source.encode()); pump()
            def value(expression):
                n=len(results); js("fte_query('test:'+JSON.stringify("+expression+"));")
                assert len(results)>n; return results[-1]
            try:
                pump(1)
                js("document.querySelector('[data-action=\"create-lobby\"]').click()")
                pump(.5)
                js("document.getElementById('create-lan').click()")
                assert value("document.getElementById('create-status').textContent")==error
                assert 'menu_webcore_lobby' not in commands
                assert value("!document.getElementById('create-lan').disabled")
                if paints:
                    pixels,w,h,stride=paints[-1]
                    Image.frombytes('RGBA',(w,h),pixels,'raw','BGRA',stride).save(OUT/(menu+'-failure.png'))
                mode[0]='success'
                js("document.getElementById('create-lan').click()")
                assert commands.count('menu_webcore_lobby')==1
                # Pending creation must not navigate after the user returns to title.
                mode[0]='pending'
                js("document.getElementById('create-lan').click(); document.querySelector('button[data-join-close]').click()")
                state.update(active=True,isHost=True,players=[{'seat':0}]); pump(.5)
                assert commands.count('menu_webcore_lobby')==1
                print(menu+': failure, retry, and cancelled navigation passed')
                # A LAN reply can arrive after the initial refresh returns.
                cache.update(rows=[dict(addr='192.168.1.50:27501',name='LAN host',lobby=True,players=1,max=16)],
                             ready=time.monotonic()+.7)
                joins.clear()
                js("document.querySelector('[data-action=\"join-lobby\"]').click()")
                pump(1)
                assert value("document.querySelectorAll('#join-list li[data-addr]').length")==1
                js("document.querySelector('#join-list li[data-addr]').click()")
                cache['rows'].append(dict(addr='192.168.1.51:27501',name='Second host',lobby=True,players=1,max=16))
                pump(.3)
                assert value("document.querySelectorAll('#join-list li[data-addr]').length")==2
                assert value("document.querySelector('#join-list li.is-selected').getAttribute('data-addr')")=='192.168.1.50:27501'
                js("document.getElementById('join-connect').click()")
                assert joins==['192.168.1.50:27501']
                assert commands.count('menu_webcore_lobby')==2
                reads=cache['reads']; pump(.4)
                assert cache['reads']==reads, 'Hidden/joined UI kept polling discovery'
                print(menu+': delayed discovery, preserved selection, join navigation and polling cancellation passed')
            finally: api.destroy_view(view)
    finally: api.shutdown(); directory.close()

if __name__=='__main__':main()
