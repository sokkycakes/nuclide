"""Record/replay an actual FTEW match and verify cameras plus live spectators.
Run from any directory: python Tools/stiletto/test_mvd_playback.py --exe fteqw64.exe
Requires Pillow. Logs/captures/fixtures are retained under worldsrc/build/mvd-playback.
"""
from pathlib import Path
import argparse,ctypes,json,re,socket,struct,subprocess,tempfile,time
from PIL import Image
ROOT=Path(__file__).resolve().parents[2]
p=argparse.ArgumentParser();p.add_argument('--exe',default='fteqw64.exe');a=p.parse_args()
OUT=ROOT/'worldsrc/build/mvd-playback'/time.strftime('%Y%m%d-%H%M%S');OUT.mkdir(parents=True)
PREFIX='mvd_check_'+OUT.name.replace('-','_')
configs=[];processes=[];streams=[]

def cache_probe():
    # FTE's cache key is the XOR of the four little-endian MD4 words.
    api=ctypes.WinDLL('advapi32',use_last_error=True)
    provider=ctypes.c_void_p();digest=ctypes.c_void_p()
    assert api.CryptAcquireContextW(ctypes.byref(provider),None,None,1,0xf0000000)
    try:
        assert api.CryptCreateHash(provider,0x8002,None,0,ctypes.byref(digest))
        data=(ROOT/'base/maps/mvd_probe_client.dat').read_bytes()
        assert api.CryptHashData(digest,data,len(data),0)
        value=ctypes.create_string_buffer(16);size=ctypes.c_uint(16)
        assert api.CryptGetHashParam(digest,2,value,ctypes.byref(size),0)
        words=struct.unpack('<4I',value.raw)
        checksum=words[0]^words[1]^words[2]^words[3]
        cache=ROOT/'base/csprogsvers'/('%x.dat'%checksum)
        cache.parent.mkdir(exist_ok=True);cache.write_bytes(data)
        return cache
    finally:
        if digest:api.CryptDestroyHash(digest)
        api.CryptReleaseContext(provider,0)

def compile_probe():
    folder=ROOT/'base/src/client'
    with tempfile.NamedTemporaryFile(mode='w',suffix='.src',prefix='_mvd_',dir=folder,delete=False) as f:
        f.write((folder/'progs.src').read_text(encoding='utf-8').replace('#endlist','../../../Tools/tests/mvd_playback_client.qc\n#endlist'));source=Path(f.name)
    try:
        r=subprocess.run([str(ROOT/'fteqcc.exe'),'-srcfile',source.name,'-o',str(ROOT/'base/maps/mvd_probe_client.dat')],cwd=folder,capture_output=True)
        (OUT/'compile.log').write_bytes(r.stdout+r.stderr)
        assert r.returncode==0,'Probe compile failed'
    finally:source.unlink()

def launch(role,commands,extra=()):
    name=PREFIX+'_'+role
    actions=ROOT/'base'/(name+'_actions.cfg');configs.append(actions)
    actions.write_text('\n'.join(c for c in commands if c.startswith('in '))+'\n')
    (OUT/(role+'_actions.cfg')).write_bytes(actions.read_bytes())
    commands=[c for c in commands if not c.startswith('in ')]+['set mvd_test_actions '+actions.name]
    cfg=ROOT/'base'/(name+'.cfg'); configs.append(cfg)
    cfg.write_text('\n'.join(['cfg_save_auto 0','log_enable 1','log_name '+name,'cl_maxfps 60','cl_idlefps 60','set webcore_menumap ""','set webcore_hud 0']+commands)+'\n')
    (OUT/(role+'.cfg')).write_bytes(cfg.read_bytes())
    args=[str(ROOT/a.exe),'-basedir',str(ROOT),'-manifest',str(ROOT/'base.fmf'),'-nohome','-noupdates','-window','-width','960','-height','720','-nosound','-nojoy','+set','cfg_save_auto','0']+list(extra)+['+exec',cfg.name]
    log=(OUT/(role+'.stdout')).open('w');streams.append(log)
    proc=subprocess.Popen(args,cwd=OUT,stdout=log,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
    processes.append(proc);return proc

def log_text(role):
    path=ROOT/'base'/(PREFIX+'_'+role+'.log')
    return path.read_text(errors='replace') if path.exists() else ''

def collect(role):
    text=log_text(role);(OUT/(role+'.log')).write_text(text)
    for path in (ROOT/'base').glob(PREFIX+'_'+role+'*.png'):
        (OUT/path.name).write_bytes(path.read_bytes());path.unlink()
    return text

def wait_marker(role,marker,timeout):
    end=time.monotonic()+timeout
    while time.monotonic()<end:
        if marker in log_text(role):return
        time.sleep(.2)
    raise AssertionError('Missing '+role+': '+marker)

checks={}
try:
    compile_probe()
    cache=cache_probe()
    with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as sock:
        sock.bind(('127.0.0.1',0));port=sock.getsockname()[1]
    demo=PREFIX
    host=launch('host',['set webcore_menu_enabled 0','sv_public 0','maxplayers 4','maxspectators 4','spectator 0','name MVDTest','set g_gametype duel','deathmatch 1','sv_cheats 1','sv_bigcoords 1','sv_progs maps/ftew_framework.dat','sv_csqc_progname maps/mvd_probe_client.dat','sv_demoExtensions','sv_demo_write_csqc','sv_demoCacheSize','map duel_alley.ftew','in 5 cmd play','in 6 cmd changehero hero_vagrant','in 8 mvdrecord '+demo,'in 9 hideArenaSelectionMenu','in 10 +forward','in 11 -forward','in 12 +moveleft','in 13 -moveleft','in 14 screenshot '+PREFIX+'_host.png','in 16 cmd changehero hero_collier','in 18 +moveright','in 19 -moveright','in 31 mvdstop','in 33 quit'],['-ip','127.0.0.1','-port',str(port)])
    wait_marker('host','CSQC_WorldLoaded',20)
    observer=launch('observer',['set webcore_menu_enabled 0','spectator 1','name MVDObserver','connect 127.0.0.1:'+str(port),'in 9 cmd specTarget 1','in 12 screenshot '+PREFIX+'_observer.png','in 14 quit'])
    observer.wait(timeout=35);host.wait(timeout=50)
    hostlog=collect('host');observerlog=collect('observer')
    checks['record_exit']=host.returncode==0
    checks['observer_exit']=observer.returncode==0
    checks['live_player_rendered']='MVD_LIVE local=0 entity=1 class=ncPlayer' in hostlog
    checks['live_spectator_rendered']=bool(re.search(r'MVD_LIVE local=\d+ entity=[1-9]\d* class=(?:ncSpectator|spectator)',observerlog))
    checks['record_completed']='Server recording complete' in hostlog
    print('Process exits:',host.returncode,observer.returncode,flush=True)
    data=(ROOT/'base/demos'/(demo+'.mvd')).read_bytes()
    assert len(data)>16, 'Empty demo: see host.log and host.stdout'
    i=data.find(b'FTEX');j=data.find(b'FTE2');ext=struct.unpack_from('<I',data,i+4)[0];ext2=struct.unpack_from('<I',data,j+4)[0]
    checks['csqc_recorded']=bool(ext&0x40000000)
    checks['modern_updates_preserved']=bool(ext2&8)
    probe=ROOT/'base/maps/mvd_probe_client.dat'
    checks['embedded_client']=probe.read_bytes()[4096:4608] in data
    (OUT/'probe.dat').write_bytes(probe.read_bytes())
    probe.unlink();cache.unlink() # replay must recover the embedded program
    viewer=launch('replay',['cl_nocsqc 0','playdemo demos/'+demo+'.mvd','in 4 track MVDTest','in 5 showClassSelectionMenu','in 6 screenshot '+PREFIX+'_replay_follow.png','in 7 autotrack user','in 7 track off','in 8 +forward','in 9 -forward','in 10 screenshot '+PREFIX+'_replay_free.png','in 11 weapnext','in 13 screenshot '+PREFIX+'_replay_follow_again.png','in 14 weapprev','in 15 +showscores','in 16 -showscores','in 17 quit'])
    viewer.wait(timeout=35);replay=collect('replay')
    rows=re.findall(r'MVD_PROBE local=(\d+) tracked=(\d+) owner=(\d+) players=(\d+) origin=([^\r\n]+?) angles=',replay)
    tracked=[r for r in rows if r[1]=='1'];free=[r for r in rows if r[1]!='1']
    checks['replay_exit']=viewer.returncode==0
    checks['recorded_players_present']=bool(rows) and any(int(r[3])>=1 for r in rows)
    checks['no_local_prediction_owner']=bool(rows) and all(r[2]=='0' for r in rows)
    first_free=next((i for i,r in enumerate(rows) if r[1]!='1'),len(rows))
    checks['tracking_camera_moves']=len({r[4] for r in rows[:first_free]})>1
    errors=re.findall(r'MVD_EYE_ERROR ([0-9.e+-]+)',replay)
    checks['tracking_matches_recorded_eye']=bool(errors) and all(float(e)<.5 for e in errors)
    checks['free_camera_moves']=len({r[4] for r in free})>1
    checks['wheel_reacquires_target']=bool(free) and bool(rows) and rows[-1][1]=='1'
    checks['no_replay_selectors']='selector=1' not in replay and 'webcore_menu: fte://data/web/ql-menu' not in replay
    checks['no_runtime_errors']=not any(e in hostlog+observerlog+replay for e in ['QC Exception','NULL function','CSQC_Abort','Host_Error','Host_EndGame','mod by zero'])
    checks['all_captures_present']=len(list(OUT.glob('*.png')))==5
    for path in OUT.glob('*.png'):
        im=Image.open(path).convert('RGB');lit=sum(max(v)>30 for v in im.getdata())/(im.width*im.height)
        checks['visible_'+path.stem]=lit>.1
    result={'ok':all(checks.values()),'checks':checks,'demo':'base/demos/'+demo+'.mvd','extensions':[hex(ext),hex(ext2)]}
    (OUT/'result.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2));print(OUT)
    if not result['ok']:raise SystemExit(1)
finally:
    for proc in processes:
        if proc.poll() is None:proc.kill();proc.wait()
    for stream in streams:stream.close()
    for cfg in configs:cfg.unlink(missing_ok=True)
