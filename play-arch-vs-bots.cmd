@echo off
setlocal
rem Double-click to host an Archstiletto match against bots on arch_alley.
rem Args: [map] [bot count] [bot hero]   e.g. play-arch-vs-bots.cmd arch_alley.ftew 9 random
rem bot count = number of bots (you are added on top). Boss mode seats at most 8 competitors
rem per matchup (boss + 7 challengers); extra players wait in the queue and rotate in next round.
rem Open the Arena Menu (M), pick a hero and READY; the bots ready on their own.
rem Console: addBot marco / kickAllBots / bot_skill 1-3 / bot_stiletto_debug 1
set "STILETTO_RUNTIME=%~dp0"
set "STILETTO_MAP=arch_alley.ftew"
set "STILETTO_BOTS_N=9"
set "STILETTO_BOT_HERO=random"
if not "%~1"=="" if /I not "%~1"=="--dry-run" set "STILETTO_MAP=%~1"
if not "%~2"=="" set "STILETTO_BOTS_N=%~2"
if not "%~3"=="" set "STILETTO_BOT_HERO=%~3"
set /a STILETTO_MINCLIENTS=%STILETTO_BOTS_N%+1

for %%F in (fteqw64.exe base.fmf base\maps\%STILETTO_MAP% base\progs.dat base\csprogs.dat base\progs\archstiletto.dat base\scripts\bots.txt resources\icudt67l.dat) do (
    if not exist "%STILETTO_RUNTIME%%%F" (
        echo Missing required file: %STILETTO_RUNTIME%%%F
        if /I not "%~1"=="--dry-run" pause
        exit /b 1
    )
)

set "STILETTO_ARGS=-basedir "%STILETTO_RUNTIME%." -manifest "%STILETTO_RUNTIME%base.fmf" -nohome -window -width 1280 -height 720 +set cfg_save_auto 0 +set cl_idlefps 60 +set cl_maxfps 120 +set spectator 0 +set sv_public 0 +set net_enable 1 +set sv_progs progs.dat +set sv_csqc_progname csprogs.dat +set vfx_zoo_enabled 0"
set "STILETTO_BOTS=+set bot_enable 1 +set bot_minClients %STILETTO_MINCLIENTS% +set bot_hero %STILETTO_BOT_HERO% +set bot_skill 2 +set bot_stiletto 1"
set "STILETTO_START=start"
if /I "%~1"=="--dry-run" set "STILETTO_START=echo start"

echo Starting Archstiletto on %STILETTO_MAP% with %STILETTO_BOTS_N% bots (%STILETTO_BOT_HERO%).
%STILETTO_START% "Archstiletto vs Bots" /D "%STILETTO_RUNTIME%." "%STILETTO_RUNTIME%fteqw64.exe" %STILETTO_ARGS% %STILETTO_BOTS% +set name Player1 +set maxclients 16 +set sv_playerslots 16 +set coop 0 +set deathmatch 1 +set teamplay 0 +set g_gametype archstiletto +map %STILETTO_MAP%
