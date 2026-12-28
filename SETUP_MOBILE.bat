@echo off
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel%==0 (
    py -3 tools\setup_mobile.py
) else (
    python tools\setup_mobile.py
)
pause
