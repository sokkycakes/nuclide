@echo off
setlocal
set "STILETTO_RUNTIME=%~dp0"
if not exist "%STILETTO_RUNTIME%base\maps\vfx_zoo.ftew" (
    echo Export worldsrc/maps/vfx_zoo.tscn first.
    pause
    exit /b 1
)
start "Stiletto VFX Zoo" /D "%STILETTO_RUNTIME%." "%STILETTO_RUNTIME%fteqw-world.exe" -basedir "%STILETTO_RUNTIME%." -manifest "%STILETTO_RUNTIME%base.fmf" -nohome -window -width 1280 -height 720 +set cfg_save_auto 0 +set sv_public 0 +set maxclients 4 +set g_gametype singleplayer +set sv_progs maps/ftew_framework.dat +set sv_csqc_progname maps/ftew_client.dat +set webcore_hud 0 +set webcore_menu_enabled 1 +set pm_thirdPerson 0 +set r_showViewModels 1 +set vfx_zoo_enabled 1 +set vfx_zoo_solo 0 +set vfx_zoo_view -1 +map vfx_zoo.ftew
