@echo off
setlocal
set "DOCKER=C:\Program Files\Docker\Docker\resources\bin\docker.exe"
"%DOCKER%" start pm07-v07-20261127 >nul
"%DOCKER%" exec -it -u student -e PGPASSFILE=/home/student/pm07/auth/pgpass pm07-v07-20261127 psql -X -w -h 127.0.0.1 -U admin -d pm07_v07
pause
