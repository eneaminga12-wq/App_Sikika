@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>nul
if %errorlevel%==0 (
  py -3.12 -V >nul 2>nul
  if errorlevel 1 (
    py -3 tools\start_backend.py
  ) else (
    py -3.12 tools\start_backend.py
  )
) else (
  python tools\start_backend.py
)
if errorlevel 1 echo Setup failed. Check Python version and Internet connection; see README.md.
pause
