@echo off
setlocal
set "DOCKER=C:\Program Files\Docker\Docker\resources\bin\docker.exe"
"%DOCKER%" info >nul 2>&1
if not errorlevel 1 goto ready
if /i "%~1"=="--check" exit /b 1
start "" "C:\Program Files\Docker\Docker\Docker Desktop.exe"
set /a attempts=0
:wait_docker
timeout /t 2 /nobreak >nul
set /a attempts+=1
"%DOCKER%" info >nul 2>&1
if not errorlevel 1 goto ready
if %attempts% LSS 60 goto wait_docker
echo Docker Desktop is not ready. Open Docker Desktop and try again.
pause
exit /b 1
:ready
"%DOCKER%" start pm07-v07-20261127 pm07-pgadmin-20261127
if errorlevel 1 exit /b 1
if /i "%~1"=="--check" exit /b 0
start "" "http://127.0.0.1:50517/browser/"
echo Practice is running. Database: pm07_v07
echo Open http://127.0.0.1:50517/browser/ in your browser.
