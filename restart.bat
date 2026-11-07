@echo off
rem Restarts KeyboardAutoDim (e.g. after editing settings.json).
powershell -NoProfile -Command "try { [void][System.Threading.EventWaitHandle]::OpenExisting('Local\KeyboardAutoDim_Stop').Set() } catch {}"
timeout /t 2 /nobreak >nul
start "" wscript.exe "%~dp0KeyboardAutoDim.vbs"
