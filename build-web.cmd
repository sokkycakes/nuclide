@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\web\build.ps1" %*
if errorlevel 1 exit /b 1
