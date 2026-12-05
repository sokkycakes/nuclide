@echo off
setlocal
rem Double-click to play ai deathmatch with two local game windows.
rem Close the host window to end the server. Settings are not saved.
rem Pass --dry-run to check required files and print the launch commands.
set "STILETTO_RUNTIME=%~dp0"
set "STILETTO_PORT=27510"

for %%F in (fteqw64.exe base.fmf base\maps\ai.bsp base\progs.dat base\csprogs.dat base\progs\deathmatch.dat resources\icudt67l.dat) do (
    if not exist "%STILETTO_RUNTIME%%%F" (
        echo Missing required file: %STILETTO_RUNTIME%%%F
        if /I not "%~1"=="--dry-run" pause
        exit /b 1
    )
)

set "STILETTO_ARGS=-basedir "%STILETTO_RUNTIME%." -manifest "%STILETTO_RUNTIME%base.fmf" -nohome -window -width 960 -height 540 +set cfg_save_auto 0 +set cl_idlefps 60 +set cl_maxfps 120 +set spectator 0 +set sv_public 0 +set net_enable 1 +set sv_progs progs.dat +set sv_csqc_progname csprogs.dat +set vfx_zoo_enabled 0"
set "STILETTO_START=start"
if /I "%~1"=="--dry-run" set "STILETTO_START=echo start"

echo Starting Player1 as the host on ai in deathmatch mode.
%STILETTO_START% "AI Deathmatch - Host" /D "%STILETTO_RUNTIME%." "%STILETTO_RUNTIME%fteqw64.exe" %STILETTO_ARGS% -ip 127.0.0.1 -port %STILETTO_PORT% +set name Player1 +set maxclients 2 +set coop 0 +set deathmatch 1 +set teamplay 0 +set g_gametype deathmatch +map ai
if /I not "%~1"=="--dry-run" timeout /t 5 /nobreak >nul

echo Connecting Player2 to the host at 127.0.0.1:%STILETTO_PORT%.
%STILETTO_START% "AI Deathmatch - Client" /D "%STILETTO_RUNTIME%." "%STILETTO_RUNTIME%fteqw64.exe" %STILETTO_ARGS% -port 0 +set name Player2 +connect 127.0.0.1:%STILETTO_PORT%
