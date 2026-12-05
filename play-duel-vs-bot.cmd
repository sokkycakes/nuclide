@echo off
setlocal
rem Double-click to play a Duel against one bot on duel_terraces_counter.
rem The bot picks its hero from bot_hero (default vagrant; "random" uses bot_heroPool).
rem Open the Arena Menu (M) and choose a hero + READY to start the match; the bot readies on its own.
rem Console: addBot marco / kickAllBots / bot_skill 1-3 / bot_stiletto_debug 1
rem Pass --dry-run to check required files and print the launch command.
set "STILETTO_RUNTIME=%~dp0"
set "STILETTO_MAP=duel_terraces_counter.ftew"
set "STILETTO_BOT_HERO=vagrant"
if not "%~1"=="" if /I not "%~1"=="--dry-run" set "STILETTO_MAP=%~1"
if not "%~2"=="" set "STILETTO_BOT_HERO=%~2"

for %%F in (fteqw64.exe base.fmf base\maps\%STILETTO_MAP% base\progs.dat base\csprogs.dat base\progs\duel.dat base\scripts\bots.txt resources\icudt67l.dat) do (
    if not exist "%STILETTO_RUNTIME%%%F" (
        echo Missing required file: %STILETTO_RUNTIME%%%F
        if /I not "%~1"=="--dry-run" pause
        exit /b 1
    )
)

set "STILETTO_ARGS=-basedir "%STILETTO_RUNTIME%." -manifest "%STILETTO_RUNTIME%base.fmf" -nohome -window -width 1280 -height 720 +set cfg_save_auto 0 +set cl_idlefps 60 +set cl_maxfps 120 +set spectator 0 +set sv_public 0 +set net_enable 1 +set sv_progs progs.dat +set sv_csqc_progname csprogs.dat +set vfx_zoo_enabled 0"
set "STILETTO_BOTS=+set bot_enable 1 +set bot_minClients 2 +set bot_hero %STILETTO_BOT_HERO% +set bot_skill 2 +set bot_stiletto 1"
set "STILETTO_START=start"
if /I "%~1"=="--dry-run" set "STILETTO_START=echo start"

echo Starting Duel on %STILETTO_MAP% against one %STILETTO_BOT_HERO% bot.
%STILETTO_START% "Duel vs Bot" /D "%STILETTO_RUNTIME%." "%STILETTO_RUNTIME%fteqw64.exe" %STILETTO_ARGS% %STILETTO_BOTS% +set name Player1 +set maxclients 4 +set coop 0 +set deathmatch 1 +set teamplay 0 +set g_gametype duel +map %STILETTO_MAP%
