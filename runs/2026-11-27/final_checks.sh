#!/usr/bin/env bash
set -Eeuo pipefail
cd /home/student/pm07
export PGPASSFILE="$PWD/auth/pgpass"
{
 echo 'SHELL=/bin/bash'
 echo '*/2 * * * * /bin/bash "$HOME/pm07/cron-entry.sh" >> "$HOME/pm07/logs/cron.log" 2>&1'
} | crontab -
{
 date -Is; id; crontab -l
 echo 'Expected: next even minute; actual trigger must be confirmed in syslog.'
} > evidence/12-cron-config.txt
sed -i 's/^CHECKSUM=.*/CHECKSUM="0"/' config.env
{
 echo 'Baseline CHECKSUM=0'
 bash ./run.sh; echo "exit=$?"
 latest=$(find backups -maxdepth 1 -name 'pm07_v07_*.dump' | sort | tail -n1)
 ls -l "$latest" "$latest.toc.txt"
 test ! -e "$latest.sha256"
 echo 'No checksum sidecar for this baseline archive'
} > evidence/14-before-addition.txt 2>&1
sed -i 's/^CHECKSUM=.*/CHECKSUM="1"/' config.env
{
 echo 'Addition CHECKSUM=1: SHA-256 sidecar and verification'
 bash ./run.sh; echo "exit=$?"
 latest=$(find backups -maxdepth 1 -name 'pm07_v07_*.dump' | sort | tail -n1)
 cat "$latest.sha256"
 (cd backups && sha256sum --check "$(basename "$latest").sha256")
 mkdir -p test-checksum
 cp "$latest" test-checksum/
 cp "$latest.sha256" test-checksum/
 printf 'controlled corruption' >> "test-checksum/$(basename "$latest")"
 set +e
 (cd test-checksum && sha256sum --check "$(basename "$latest").sha256")
 rc=$?
 set -e
 echo "corrupted_copy_check_exit=$rc"
 test "$rc" -ne 0
 tail -n 5 logs/run.log
} > evidence/15-addition-result.txt 2>&1
