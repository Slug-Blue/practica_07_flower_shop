#!/usr/bin/env bash
set -Eeuo pipefail
cd /home/student/pm07
mkdir -p evidence
export PGPASSFILE="$PWD/auth/pgpass"
psql_role() { psql -X -w -h 127.0.0.1 -p 5432 -U "$1" -d "${3:-pm07_v07}" -v ON_ERROR_STOP=1 -P pager=off -c "$2"; }
{
 date -Is; cat /etc/os-release | head -n 5; id; psql --version
 psql_role admin 'SELECT current_user,current_database(),version();'
 psql -X -w -h 127.0.0.1 -U admin -d pm07_v07 -P pager=off -f verify.sql
} > evidence/01-source.txt 2>&1
{
 echo 'NEW CONNECTION: admin'
 psql_role admin 'SELECT current_user; CREATE TABLE check_admin(id int); DROP TABLE check_admin;'
 echo 'NEW CONNECTION: app_user'
 psql_role app_user 'SELECT current_user; INSERT INTO access_probe VALUES(9001,20); UPDATE access_probe SET value=30 WHERE id=9001; SELECT * FROM access_probe WHERE id=9001; DELETE FROM access_probe WHERE id=9001;'
 echo 'NEW CONNECTION: readonly'
 psql_role readonly 'SELECT current_user; SELECT * FROM access_probe;'
} > evidence/03-allowed.txt 2>&1
denied() {
 local role="$1" query="$2" rc
 echo "ROLE=$role SQL=$query"
 set +e
 psql_role "$role" "SELECT current_user; $query"
 rc=$?
 set -e
 echo "exit=$rc (expected nonzero: permission denied)"
 test "$rc" -ne 0
}
{
 denied readonly 'INSERT INTO access_probe VALUES(2,20);'
 denied readonly 'DELETE FROM access_probe WHERE id=1;'
} > evidence/04-readonly-denied.txt 2>&1
{
 denied app_user 'CREATE TABLE forbidden_app(id int);'
 denied app_user 'CREATE ROLE forbidden_probe LOGIN;'
} > evidence/05-app-denied.txt 2>&1
psql -X -w -h 127.0.0.1 -U admin -d pm07_v07 -P pager=off -f verify.sql > rows-before.txt
cp rows-before.txt evidence/07-before.txt
{
 date -Is
 echo 'pg_dump -h 127.0.0.1 -p 5432 -U admin -d pm07_v07 -Fc -Z 6 -f backups/manual.dump'
 pg_dump -w -h 127.0.0.1 -U admin -d pm07_v07 -Fc -Z 6 -f backups/manual.dump
 echo "exit=$?"
 realpath backups/manual.dump
 sha256sum backups/manual.dump
 pg_restore --list backups/manual.dump | head -n 23
} > evidence/06-manual-backup.txt 2>&1
{
 echo 'pg_restore --no-owner --no-privileges --exit-on-error -d pm07_v07_restore backups/manual.dump'
 pg_restore -w -h 127.0.0.1 -U admin -d pm07_v07_restore --no-owner --no-privileges --exit-on-error backups/manual.dump
 echo "restore_exit=$?"
 psql -X -w -h 127.0.0.1 -U admin -d pm07_v07_restore -P pager=off -f verify.sql
} > evidence/08-restore.txt 2>&1
{
 echo 'run_task and configuration (password profile excluded)'
 sed -n '/dump_db()/,/^log INFO "START/p' run.sh
 cat config.env
} > evidence/09-operation.txt
{
 date -Is
 echo 'bash ./run.sh'
 bash ./run.sh
 echo "exit=$?"
 tail -n 5 logs/run.log
 find backups -maxdepth 1 -name 'pm07_v07_*.dump' -printf '%f %s bytes\n'
 latest=$(find backups -maxdepth 1 -name 'pm07_v07_*.dump' | sort | tail -n1)
 pg_restore --list "$latest" | head -n 18
 echo 'Restore exact automatic archive to a separate empty database pm07_v07_restore2'
 pg_restore -w -h 127.0.0.1 -U admin -d pm07_v07_restore2 --no-owner --no-privileges --exit-on-error "$latest"
 psql_role admin "SELECT 'clients' AS table_name, COUNT(*),SUM(id),SUM(amount) FROM clients UNION ALL SELECT 'masters',COUNT(*),SUM(id),SUM(amount) FROM masters UNION ALL SELECT 'appointments',COUNT(*),SUM(id),SUM(amount) FROM appointments;" pm07_v07_restore2
} > evidence/10-operation-run.txt 2>&1
mkdir -p test-failure
cp run.sh config.env test-failure/
sed -i 's/DB="pm07_v07"/DB="pm07_v07_missing"/' test-failure/config.env
sed -i 's|^AUTH=.*|AUTH="/home/student/pm07/auth/pgpass"|' test-failure/config.env
{
 echo 'Test copy only: DB=pm07_v07_missing'
 set +e
 bash test-failure/run.sh
 rc=$?
 set -e
 echo "exit=$rc"
 test "$rc" -ne 0
 cat test-failure/logs/run.log
 grep ERROR test-failure/logs/run.log
} > evidence/11-controlled-failure.txt 2>&1
{
 echo 'SHELL=/bin/bash'
 echo '*/2 * * * * /bin/bash "$HOME/pm07/run.sh" >> "$HOME/pm07/logs/cron.log" 2>&1'
} | crontab -
{
 date -Is; id; crontab -l
 echo 'Wait for the next even minute. Do not use a manual trigger.'
} > evidence/12-cron-config.txt
