@echo off
cd /d "%~dp0"
echo Keep the game focused. Follow the on-screen still / moving / still prompts.
python Tools\profile_look_fps.py --physical --arch
pause
