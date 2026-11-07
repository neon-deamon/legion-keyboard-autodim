@echo off
rem Stops KeyboardAutoDim, restores the brightness and removes the autostart entry.
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v KeyboardAutoDim /f >nul 2>&1
powershell -NoProfile -Command "try { [void][System.Threading.EventWaitHandle]::OpenExisting('Local\KeyboardAutoDim_Stop').Set() } catch {}"
echo KeyboardAutoDim stopped and removed from autostart.
timeout /t 3 >nul
