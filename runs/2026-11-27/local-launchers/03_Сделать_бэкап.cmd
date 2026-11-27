@echo off
setlocal
set "DOCKER=C:\Program Files\Docker\Docker\resources\bin\docker.exe"
"%DOCKER%" exec -u student pm07-v07-20261127 bash /home/student/pm07/run.sh
set "RUN_EXIT=%ERRORLEVEL%"
echo Backup exit code: %RUN_EXIT%
"%DOCKER%" exec pm07-v07-20261127 tail -n 6 /home/student/pm07/logs/run.log
pause
exit /b %RUN_EXIT%
