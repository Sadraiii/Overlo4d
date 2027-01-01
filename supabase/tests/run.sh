#!/usr/bin/env bash
# Applies the migrations to a throwaway Postgres and checks the access rules.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
bin="$(dirname "$(ls /usr/lib/postgresql/*/bin/initdb | sort -V | tail -1)")"
work="$(mktemp -d)"
# Postgres refuses to run as root.
run() { if [ "$(id -u)" = 0 ]; then su postgres -c "$*"; else bash -c "$*"; fi; }
if [ "$(id -u)" = 0 ]; then chown postgres "$work"; fi
cp "$here"/stand-in.sql "$here"/sync.sql "$here"/../migrations/*.sql "$work"/
chmod a+r "$work"/*.sql
trap 'run "$bin/pg_ctl -D $work/db -m immediate stop" >/dev/null 2>&1 || true; rm -rf "$work"' EXIT

run "$bin/initdb -D $work/db -A trust" >/dev/null
run "$bin/pg_ctl -D $work/db -o '-k $work -c listen_addresses=' -l $work/log -w start" >/dev/null
psql_here() { run "psql -h $work -d postgres -v ON_ERROR_STOP=1 -q -f $1" >/dev/null; }
psql_here "$work/stand-in.sql"
for migration in "$here"/../migrations/*.sql; do psql_here "$work/$(basename "$migration")"; done
psql_here "$work/sync.sql"
echo "Database rules: all checks passed."
