#!/usr/bin/env bash
# Validate migrations + SQL tests on a plain PostgreSQL instance (no Supabase/Docker).
# Spins up a throwaway cluster, applies the auth/roles bootstrap, all migrations, the seed,
# the test helpers, and every test file. Any failing assertion aborts with a non-zero exit.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MIG="$ROOT/supabase/migrations"
TESTS="$ROOT/supabase/tests"
SEED="$ROOT/supabase/seed/seed.sql"

PGBIN="${PGBIN:-/usr/lib/postgresql/16/bin}"
DATADIR="$(mktemp -d)/pgdata"
SOCKDIR="$(mktemp -d)"
PORT="${PGPORT:-55432}"
export PGPORT="$PORT"
export PGHOST="$SOCKDIR"
export PGDATABASE=earlyed_test

cleanup() {
  "$PGBIN/pg_ctl" -D "$DATADIR" -m immediate stop >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "==> initdb"
"$PGBIN/initdb" -D "$DATADIR" -U postgres --auth=trust >/dev/null

echo "==> start postgres (port $PORT, socket $SOCKDIR)"
"$PGBIN/pg_ctl" -D "$DATADIR" -o "-k $SOCKDIR -p $PORT -c listen_addresses=''" -w start >/dev/null

createdb -U postgres "$PGDATABASE"

PSQL=(psql -U postgres -v ON_ERROR_STOP=1 -q -d "$PGDATABASE")

echo "==> bootstrap (roles + auth stub)"
"${PSQL[@]}" -f "$TESTS/00_bootstrap_local.sql"

echo "==> apply migrations"
for f in "$MIG"/*.sql; do
  echo "    - $(basename "$f")"
  "${PSQL[@]}" -f "$f"
done

echo "==> seed"
"${PSQL[@]}" -f "$SEED"

echo "==> test helpers"
"${PSQL[@]}" -f "$TESTS/000_setup.sql"

echo "==> run tests"
for t in "$TESTS"/0[1-9]*_*.sql; do
  echo "--- $(basename "$t") ---"
  "${PSQL[@]}" -f "$t"
done

echo "==> ALL TESTS PASSED"
