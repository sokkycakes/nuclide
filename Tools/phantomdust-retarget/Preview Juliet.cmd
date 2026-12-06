@echo off
cd /d "%~dp0\..\.."
fteqw64.exe -basedir . -manifest base.fmf -nohome -window -nojoy -nosound -width 1200 -height 800 -port 0 +set cfg_save_auto 0 +set sv_public 0 +set net_enable 0 +set webcore_hud 0 +set webcore_menu_enabled 0 +set vfx_zoo_enabled 0 +set g_gametype singleplayer +set sv_progs maps/ftew_framework.dat +set sv_csqc_progname maps/juliet_phantomdust_preview.dat +set pd_preview_animate 1 +set pd_preview_speed 1 +map arch_alley.ftew
