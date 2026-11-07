@echo off
rem Installs KeyboardAutoDim for the current user (autostart at logon) and starts it.
cd /d "%~dp0"
rem stop a running instance (new and old name) so the new version takes over
powershell -NoProfile -Command "foreach ($n in 'Local\KeyboardAutoDim_Stop','Local\TastaturAutoAus_Stop') { try { [void][System.Threading.EventWaitHandle]::OpenExisting($n).Set() } catch {} }"
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v TastaturAutoAus /f >nul 2>&1
timeout /t 2 /nobreak >nul
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v KeyboardAutoDim /t REG_SZ /d "wscript.exe \"%~dp0KeyboardAutoDim.vbs\"" /f >nul
start "" wscript.exe "%~dp0KeyboardAutoDim.vbs"
echo KeyboardAutoDim installed and started.
timeout /t 3 >nul
