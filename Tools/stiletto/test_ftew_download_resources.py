"""Compile the FTEW download follow-up and check it requests materials."""
from pathlib import Path
import os
import subprocess

ROOT = Path(__file__).resolve().parents[2]
ENGINE = ROOT.parent / "workspace/fteqw/_worktrees/webcore-cpu-renderer/engine/client/cl_parse.c"
BUILD = ROOT / "worldsrc/build/ftew-download"
GAME = ROOT / "base"
MAP = GAME / "maps/duel_alley.ftew"

HARNESS = r'''
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>
typedef int qboolean;
#define true 1
#define false 0
typedef unsigned char qbyte;
typedef unsigned long long qofs_t;
#define MAX_QPATH 256
#define DLLF_ALLOWWEB 0
#define Q_snprintfz snprintf
#ifdef _WIN32
#define Q_strcasecmp _stricmp
#else
#define Q_strcasecmp strcasecmp
#endif
static void Q_strncpyz(char *d, const char *s, size_t n)
{ strncpy(d, s, n); d[n-1] = 0; }
char com_token[1024];
static const char *gamedir;
static char queued[256][MAX_QPATH];
static int nqueued;
static char *COM_Parse(char *data)
{
    int len = 0;
    com_token[0] = 0;
    if (!data) return NULL;
    while (*data) {
        if (data[0]=='/' && data[1]=='/') { while (*data && *data!='\n') data++; continue; }
        if (isspace((unsigned char)*data)) { data++; continue; }
        break;
    }
    if (!*data) return NULL;
    if (*data=='"') {
        data++;
        while (*data && *data!='"' && len<(int)sizeof(com_token)-1) com_token[len++] = *data++;
        if (*data=='"') data++;
        com_token[len] = 0;
        return data;
    }
    while (*data && !isspace((unsigned char)*data) && len<(int)sizeof(com_token)-1) com_token[len++] = *data++;
    com_token[len] = 0;
    return data;
}
static char *COM_ParseOut(char *data, char *out, int size)
{
    data = COM_Parse(data);
    strncpy(out, com_token, size-1); out[size-1]=0;
    return data;
}
static void COM_FileExtension(const char *in, char *out, int outlen)
{
    const char *dot = strrchr(in, '.');
    const char *slash = strrchr(in, '/');
    if (!dot || (slash && slash>dot) || !dot[1]) { out[0]=0; return; }
    strncpy(out, dot+1, outlen-1); out[outlen-1]=0;
}
static qboolean CL_CheckDLFile(const char *name) { (void)name; return false; }
static qboolean CL_CheckOrEnqueDownloadFile(const char *filename, const char *localname, unsigned int flags)
{
    int i; (void)localname; (void)flags;
    for (i=0;i<nqueued;i++) if (!strcmp(queued[i], filename)) return false;
    if (nqueued < 256) snprintf(queued[nqueued++], MAX_QPATH, "%s", filename);
    return false;
}
static qofs_t FS_LoadFile(const char *name, void **file)
{
    char path[1024]; FILE *f; long n; char *buf;
    snprintf(path, sizeof(path), "%s/%s", gamedir, name);
    f = fopen(path, "rb");
    if (!f) { *file=NULL; return (qofs_t)-1; }
    fseek(f,0,SEEK_END); n=ftell(f); rewind(f);
    buf = malloc((size_t)n+1);
    if (!buf) { fclose(f); *file=NULL; return (qofs_t)-1; }
    if (fread(buf,1,(size_t)n,f)!=(size_t)n) { free(buf); fclose(f); *file=NULL; return (qofs_t)-1; }
    buf[n]=0; fclose(f); *file=buf; return (qofs_t)n;
}
static void FS_FreeFile(void *file) { free(file); }
'''

MAIN = r'''
int main(int argc, char **argv)
{
    qbyte *file; qofs_t size; int i, mats=0, maps=0;
    if (argc<3) return 2;
    gamedir = argv[1];
    size = FS_LoadFile(argv[2], (void**)&file);
    if (!file) { puts("FAIL: missing ftew"); return 3; }
    if (!CL_CheckFtewResources(file, size)) { puts("FAIL: no downloads queued"); return 1; }
    FS_FreeFile(file);
    for (i=0;i<nqueued;i++) {
        size_t n=strlen(queued[i]);
        if (n>4 && !strcmp(queued[i]+n-4, ".mat")) {
            mats++;
            CL_CheckMaterialFile(queued[i]);
        }
    }
    for (i=0;i<nqueued;i++) {
        puts(queued[i]);
        if (strstr(queued[i], ".png") || strstr(queued[i], ".tga") || strstr(queued[i], ".jpg")) maps++;
    }
    if (mats<1 || maps<1) { printf("FAIL: mats=%d maps=%d\n", mats, maps); return 1; }
    printf("PASS: %d materials, %d images\n", mats, maps);
    return 0;
}
'''


def extract(source: str) -> str:
    start = source.index("/* FTEW download follow-up:")
    end = source.index("static qboolean CL_CheckModelResources (char *name)", start)
    body = source[start:end]
    assert "CL_CheckFtewResources" in body and "CL_CheckMaterialFile" in body
    return body


def main():
    assert MAP.is_file(), MAP
    BUILD.mkdir(parents=True, exist_ok=True)
    body = extract(ENGINE.read_text(encoding="utf-8", errors="replace"))
    source = BUILD / "check.c"
    exe = BUILD / "check.exe"
    source.write_text(HARNESS + body + MAIN, encoding="utf-8")
    env = dict(os.environ, PATH="C:/msys64/mingw64/bin;" + os.environ.get("PATH", ""))
    subprocess.run(
        ["C:/msys64/mingw64/bin/gcc.exe", "-std=c99", "-O2", str(source), "-o", str(exe)],
        check=True,
        env=env,
    )
    result = subprocess.run(
        [str(exe), str(GAME), "maps/duel_alley.ftew"],
        capture_output=True,
        text=True,
        env=env,
    )
    (BUILD / "check.log").write_text(result.stdout + result.stderr)
    print(result.stdout.strip())
    assert result.returncode == 0, result.stdout + result.stderr
    assert "textures/fteworld/duel_alley/" in result.stdout
    assert "diffusemap" not in result.stdout
    assert any(line.endswith(".png") or "/kenney" in line for line in result.stdout.splitlines())


if __name__ == "__main__":
    main()
