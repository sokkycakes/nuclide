"""Build a temporary buffered frame profiler, restoring engine sources afterward."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / 'workspace/fteqw/_worktrees/webcore-cpu-renderer/engine'
OUT = ROOT / 'worldsrc/build/frame-hitches'
OUT.mkdir(parents=True, exist_ok=True)
paths = [ENGINE / 'client/cl_main.c', ENGINE / 'client/cl_screen.c',
         ENGINE / 'qclib/execloop.h', ENGINE / 'qclib/pr_exec.c', ENGINE / 'qclib/initlib.c']
originals = {p: p.read_bytes() for p in paths}
header = r'''
/* Temporary buffered diagnostic: no per-frame console or filesystem writes. */
typedef struct { double t; int pass[4], stages[RSPEED_MAX], detail[12], hud; } hitchrow_t;
static double hitchdetail[12];
#define HITCH_DETAIL(n,call) do { double hstart=Sys_DoubleTime(); call; hitchdetail[n] += (Sys_DoubleTime()-hstart)*1000000; } while(0)
static hitchrow_t hitchrows[40000];
static unsigned hitchcount;
static int hitchprev[RSPEED_MAX];
static void HitchCapture(int idle, int server, int gfx, int sound)
{
    int i;
    if (hitchcount < sizeof(hitchrows)/sizeof(hitchrows[0])) {
        hitchrow_t *r = &hitchrows[hitchcount++];
        r->t = Sys_DoubleTime();
        r->pass[0]=idle; r->pass[1]=server; r->pass[2]=gfx; r->pass[3]=sound;
        r->hud = Cvar_Get("webcore_hud", "1", 0, "Diagnostics")->ival;
        for(i=0;i<RSPEED_MAX;i++) r->stages[i]=rspeeds[i]-hitchprev[i];
        for(i=0;i<12;i++) r->detail[i]=(int)hitchdetail[i];
    }
    memcpy(hitchprev, rspeeds, sizeof(hitchprev));
    memset(hitchdetail,0,sizeof(hitchdetail));
}
static void HitchFlush(void)
{
    unsigned j; int i;
    FILE *f;
    if (!hitchcount) return;
    f=fopen("frame-profile.csv", "a");
    if(f) {
        for(j=0;j<hitchcount;j++) {
            hitchrow_t *r=&hitchrows[j];
            fprintf(f,"%.6f,%d",r->t,r->hud);
            for(i=0;i<4;i++) fprintf(f,",%d",r->pass[i]);
            for(i=0;i<RSPEED_MAX;i++) fprintf(f,",%d",r->stages[i]);
            for(i=0;i<12;i++) fprintf(f,",%d",r->detail[i]);
            fprintf(f,"\n");
        }
        fclose(f);
    }
    hitchcount=0;
    memcpy(hitchprev, rspeeds, sizeof(hitchprev));
}
'''
try:
    text = originals[paths[0]].decode().replace('\r\n', '\n')
    marker = 'cvar_t\thost_speeds = CVAR("host_speeds","0");'
    start = text.index(marker)
    end = text.index('\n', start)
    text = text[:end+1] + header + text[end+1:]
    marker = '\t\tCon_Printf ("%4i tot %4i idle %4i server %4i gfx %4i snd\\n",'
    assert text.count(marker) == 1
    text = text.replace(marker, '\t\tif (host_speeds.ival == 2) HitchCapture(pass0, pass1, pass2, pass3);\n\t\telse\n' + marker)
    marker = '\t\t\t\t\tpass0+pass1+pass2+pass3, pass0, pass1, pass2, pass3);\n\t}'
    assert text.count(marker) == 1
    text = text.replace(marker, marker + '\n\telse HitchFlush();')
    start = text.index('double Host_Frame (double time)')
    end = text.index('static void simple_crypt', start)
    frame = text[start:end]
    for n, call in enumerate(['COM_MainThreadWork()', 'Sys_SendKeyEvents ()', 'INS_Move()',
                              'IN_Commands ()', 'Cbuf_Execute ()', 'CL_ReadPackets ()',
                              'CL_RequestNextDownload()', 'SV_Frame()', 'WebcoreMenu_Frame()',
                              'Lobby_RunFrame()', 'Plug_Tick()', 'NET_Tick()']):
        assert call + ';' in frame, call
        frame = frame.replace(call + ';', 'HITCH_DETAIL(%d, %s);' % (n, call))
    text = text[:start] + frame + text[end:]
    paths[0].write_bytes(text.encode())
    text = originals[paths[1]].decode().replace('\r\n', '\n')
    marker = '\tif (!r_speeds.ival)\n\t\treturn;'
    assert text.count(marker) == 1
    text = text.replace(marker, '\textern cvar_t host_speeds;\n\tif (!r_speeds.ival || host_speeds.ival == 2)\n\t\treturn;')
    paths[1].write_bytes(text.encode())
    text = originals[paths[2]].decode().replace('\r\n', '\n')
    call = '(*externs->globalbuiltins[i]) (&progfuncs->funcs, (struct globalvars_s *)current_progstate->globals);'
    assert text.count(call) == 1
    text = text.replace(call, '''{
                        prclocks_t hs=Sys_GetClock(), he;
                        const char *hn=PR_StringToNative(&progfuncs->funcs,newf->s_name);
                        const char *hc=PR_StringToNative(&progfuncs->funcs,prinst.pr_xfunction->s_name);
                        ''' + call + '''
                        he=Sys_GetClock()-hs;
                        if(he > Sys_GetClockRate()/200)
                            fprintf(stderr,"HITCH_BUILTIN %s caller=%s ms=%.3f\\n",hn,hc,(double)he*1000/Sys_GetClockRate());
                    }''')
    paths[2].write_bytes(text.encode())
    text = originals[paths[3]].decode().replace('\r\n', '\n')
    call = '\t\tPR_RunGC(progfuncs);'
    assert text.count(call) == 1
    text = text.replace(call, '''{
        prclocks_t hs=Sys_GetClock(), he;
        PR_RunGC(progfuncs);
        he=Sys_GetClock()-hs;
        if(he > Sys_GetClockRate()/200)
            fprintf(stderr,"HITCH_GC ms=%.3f\\n",(double)he*1000/Sys_GetClockRate());
    }''')
    paths[3].write_bytes(text.encode())
    text = originals[paths[4]].decode().replace('\r\n', '\n')
    marker = '\t\twhile (prinst.gccontext)\n\t\t{\n\t\t\tCOM_WorkerPartialSync(prinst.gccontext, &prinst.gccontext->done, false);\n\t\t\tPR_RunGC(progfuncs);\n\t\t}'
    assert text.count(marker) == 1
    text = text.replace(marker, '''        {
            double hs=Sys_DoubleTime();
            unsigned hmax=prinst.maxtempstrings, hlive=prinst.livetemps;
''' + marker + '''
            double elapsed=(Sys_DoubleTime()-hs)*1000;
            if(elapsed>2) fprintf(stderr,"HITCH_GC_WAIT time=%.6f ms=%.3f capacity=%u live=%u memory=%u\\n",Sys_DoubleTime(),elapsed,hmax,hlive,(unsigned)prinst.addressableused);
        }''')
    paths[4].write_bytes(text.encode())
    script = r'''export PATH="/c/msys64/mingw64/bin:/c/msys64/usr/bin:$PATH"
make -C ../workspace/fteqw/_worktrees/webcore-cpu-renderer/engine -j8 m-rel FTE_TARGET=win64 BASE_DIR=. ARCH=x86_64-w64-mingw32 RELEASE_DIR=release-world HAVE_SLINT_UI= HAVE_GRIDA_UI= USE_OPUS=0 USE_SPEEX=0 USE_VORBISFILE=0 LINK_FREETYPE=0 LINK_PNG=0 LINK_JPEG=0 LINK_ZLIB=0 CFLAGS="-DNO_GNUTLS"
'''
    with (OUT / 'build.log').open('w') as log:
        result = subprocess.run(['C:/msys64/usr/bin/bash.exe', '-c', script], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
    if result.returncode:
        raise SystemExit('Profiler build failed: ' + str(OUT / 'build.log'))
    (ROOT / 'fteqw-hitch-profile.exe').write_bytes((ENGINE / 'release-world/fteqw64.exe').read_bytes())
    print('Built fteqw-hitch-profile.exe')
finally:
    for path, original in originals.items():
        path.write_bytes(original)
    print('Restored original engine source files.')
