@echo off
setlocal
set "SCRIPT_NAME=%~n0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0%SCRIPT_NAME%.ps1" %*
