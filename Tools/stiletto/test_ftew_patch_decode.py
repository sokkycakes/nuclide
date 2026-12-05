"""Decode a received patch into poisoned storage using the real engine function."""
from pathlib import Path
import subprocess
import os

ROOT=Path(__file__).resolve().parents[2]
BUILD=ROOT/'worldsrc/build/ftew-client-freeze/decode'
ENGINE=ROOT.parent/'workspace/fteqw/_worktrees/webcore-cpu-renderer'

def function(source):
    start=source.index('static qboolean Patch_Deserialise(')
    end=source.index('\nstatic void Brush_Serialise',start)
    return source[start:end]

HARNESS=r'''
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef int qboolean;
#define true 1
typedef struct qcpatchvert_s { float v[3], rgba[4], tc[2]; } qcpatchvert_t;
typedef struct { int unused; } heightmap_t;
typedef struct { int unused; } brushtex_t;
typedef struct { int unused; } patchtessvert_t;
typedef struct patchdata_s {
    brushtex_t *tex;
    unsigned short numcp[2];
    short subdiv[2];
    unsigned short tesssize[2];
    patchtessvert_t *tessvert;
    qcpatchvert_t cp[1];
} patchdata_t;
typedef struct { unsigned numplanes, axialplanes; patchdata_t *patch; } brushes_t;
static brushtex_t texture;
static int floats, subdivision;
static int MSG_ReadByte(void) { return 5; }
static int MSG_ReadShort(void) { return subdivision; }
static char *MSG_ReadString(void) { return "test/material"; }
static float MSG_ReadFloat(void) { return ++floats; }
static brushtex_t *Terr_Brush_FindTexture(heightmap_t *hm, const char *name) { return &texture; }
'''
MAIN=r'''
int main(void) {
    heightmap_t hm;
    for (subdivision=0; subdivision<=3; subdivision+=3) {
        brushes_t brush = {2,2,NULL};
        void *storage=malloc(sizeof(patchdata_t)+3*sizeof(qcpatchvert_t));
        memset(storage,0xa5,sizeof(patchdata_t)+3*sizeof(qcpatchvert_t));
        floats=0;
        if (!Patch_Deserialise(&hm,&brush,storage)) return 2;
        patchdata_t *p=brush.patch;
        if (p->numcp[0]!=2 || p->numcp[1]!=2 || p->subdiv[0]!=subdivision ||
            p->subdiv[1]!=subdivision || p->tex!=&texture || floats!=28 ||
            p->cp[0].v[0]!=1 || p->cp[0].tc[0]!=4 || p->cp[0].rgba[0]!=6 ||
            p->cp[0].rgba[1]!=1 || p->cp[0].rgba[2]!=7 || p->cp[3].v[0]!=22)
            return 3;
        int clean=!p->tessvert && !p->tesssize[0] && !p->tesssize[1];
        free(storage);
        if (!clean) { puts("FAIL: received patch retains poisoned render cache"); return 1; }
    }
    puts("PASS: geometry preserved; local cache cleared for plain and subdivided patches");
    return 0;
}
'''

def main():
    BUILD.mkdir(parents=True,exist_ok=True)
    for label,path,expected in [
        ('before',BUILD.parent/'source-before/gl_heightmap.c',1),
        ('after',ENGINE/'engine/gl/gl_heightmap.c',0)]:
        source=BUILD/(label+'.c');exe=BUILD/(label+'.exe')
        source.write_text(HARNESS+function(path.read_text())+MAIN)
        env=dict(os.environ,PATH='C:/msys64/mingw64/bin;'+os.environ['PATH'])
        subprocess.run(['C:/msys64/mingw64/bin/gcc.exe','-std=c99','-O2',str(source),'-o',str(exe)],check=True,env=env)
        result=subprocess.run([str(exe)],capture_output=True,text=True)
        (BUILD/(label+'.log')).write_text(result.stdout+result.stderr)
        print(label+': '+result.stdout.strip())
        assert result.returncode==expected,(label,result.returncode)

if __name__=='__main__':main()
