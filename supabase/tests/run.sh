#!/usr/bin/env bash
# Runs migrations + seed + tests in a throwaway database on a local Postgres.
# Connection comes from the usual libpq variables (PGHOST, PGPORT, PGUSER, PGPASSWORD).
# The user must be a superuser (it creates roles). Usage: bash run.sh
set -euo pipefail
export PGOPTIONS="-c client_min_messages=notice"
here="$(cd "$(dirname "$0")" && pwd)"
db="ff_test_$$"
psql -d postgres -qc "create database $db"
trap 'psql -d postgres -qc "drop database $db"; psql -d postgres -qc "drop role if exists anon, authenticated, service_role"' EXIT
run() { psql -d "$db" -q -v ON_ERROR_STOP=1 -f "$1"; }
run "$here/00_supabase_shim.sql"
for f in "$here"/../migrations/*.sql; do run "$f"; done
run "$here/../seed.sql"
psql -d "$db" -q -v ON_ERROR_STOP=1 -o /dev/null -f "$here/10_tests.sql" 2>&1 | sed -n "s/.*NOTICE:  //p; /ERROR/p"
echo "ALL TESTS PASSED"
