#!/usr/bin/env bash
#
# Proves FuelCue's database rules against a real Postgres.
#
#   tool/db-test.sh            create a throwaway database, test, drop it
#   tool/db-test.sh --keep     ...but leave the database behind for inspection
#
# What it does, in order:
#
#   1. checks that migrations/0002_seed_builtin_foods.sql still matches
#      assets/baon/builtin_foods.json            (tool/gen_food_seed.py --check)
#   2. creates a database with a unique name
#   3. applies supabase/local/00-supabase-shim.sql  (stands in for Supabase)
#   4. applies every supabase/migrations/*.sql in filename order, one
#      transaction per file
#   5. runs supabase/tests/rls_test.sql
#   6. drops the database, prints PASS or FAIL with the assertion counts,
#      and exits non-zero unless everything passed
#
# WHICH SERVER
#
#   It needs a Postgres 15+ it can create a database on, as a superuser. It
#   does NOT need a Supabase project. The server is taken from, in order:
#
#     TEST_DATABASE_URL   postgres://user:pass@host:port/anything
#     DATABASE_URL        the same
#     PGHOST, PGPORT, PGUSER, PGPASSWORD   (what CI sets; libpq defaults apply)
#
#   Only the server part of a URL is used. The database it names is never
#   touched, and anything after `?` is dropped (so a Prisma-style
#   `?schema=public` does no harm). The tests always run in a database this
#   script created a moment earlier.
#
#   In GitHub Actions, with a `postgres:16` service on port 5432:
#
#     env: { PGHOST: localhost, PGPORT: 5432, PGUSER: postgres, PGPASSWORD: postgres }
#     run: fuelcue/tool/db-test.sh
#
# SAFETY
#
#   The shim creates the roles anon / authenticated / service_role on the
#   server (roles are cluster-wide and stay behind; they cannot log in). That
#   is fine on a local or CI server and wrong on anything shared, so the script
#   refuses a host other than localhost unless FUELCUE_TEST_ALLOW_REMOTE=1.
#   Never point it at a real Supabase project.

set -euo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
supa="$project/supabase"

keep=0
for arg in "$@"; do
  case "$arg" in
    --keep) keep=1 ;;
    -h|--help)
      # Print the comment block at the top of this file.
      awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "${BASH_SOURCE[0]}"
      exit 0 ;;
    *) echo "db-test: unknown argument: $arg (try --help)" >&2; exit 2 ;;
  esac
done

command -v psql >/dev/null 2>&1 || { echo "db-test: psql not found on PATH" >&2; exit 2; }

# ---------------------------------------------------------------- connection
maintenance_db="${FUELCUE_TEST_MAINTENANCE_DB:-postgres}"
db="fuelcue_test_$$_${RANDOM}"
url="${TEST_DATABASE_URL:-${DATABASE_URL:-}}"

if [ -n "$url" ]; then
  # scheme://authority, then an optional /database and ?query we do not use.
  if [[ "$url" =~ ^(postgres(ql)?://[^/?#]*)(/[^?#]*)?([?#].*)?$ ]]; then
    server="${BASH_REMATCH[1]}"
  else
    echo "db-test: cannot parse the database URL (expected postgres://user@host:port/db)" >&2
    exit 2
  fi
  admin_conn="$server/$maintenance_db"
  test_conn="$server/$db"
  hostport="${server#*://}"
  hostport="${hostport##*@}"
  if [[ "$hostport" == \[* ]]; then        # [::1]:5432
    host="${hostport#\[}"; host="${host%%\]*}"
  else
    host="${hostport%%:*}"
  fi
else
  admin_conn="dbname=$maintenance_db"
  test_conn="dbname=$db"
  host="${PGHOST:-}"
fi

case "$host" in
  ""|localhost|127.0.0.1|::1|/*) ;;        # empty or a socket directory is local
  *)
    if [ "${FUELCUE_TEST_ALLOW_REMOTE:-0}" != "1" ]; then
      echo "db-test: refusing to run against host '$host'." >&2
      echo "         This creates roles and a database on the server; use a local or CI Postgres," >&2
      echo "         or set FUELCUE_TEST_ALLOW_REMOTE=1 if '$host' really is a throwaway." >&2
      exit 2
    fi
    ;;
esac

# The seed may one day contain non-ASCII food names; do not let the caller's
# locale decide how those bytes are read.
export PGCLIENTENCODING=UTF8
# NOTICEs ("role already exists, skipping") are noise here; errors still show.
export PGOPTIONS="-c client_min_messages=warning ${PGOPTIONS:-}"

run_psql() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }

created=0
cleanup() {
  if [ "$created" = "1" ]; then
    if [ "$keep" = "1" ]; then
      echo "→ kept database $db (drop it yourself when done)"
    else
      psql -X -q "$admin_conn" -c "drop database if exists \"$db\" with (force);" >/dev/null 2>&1 \
        || echo "db-test: warning: could not drop database $db" >&2
    fi
  fi
}
trap cleanup EXIT

# ------------------------------------------------------- 1. seed drift check
seed_ok=1
if command -v python3 >/dev/null 2>&1; then
  echo "→ checking the food seed against assets/baon/builtin_foods.json"
  python3 "$project/tool/gen_food_seed.py" --check || seed_ok=0
else
  echo "→ python3 not found: skipping the food seed drift check"
fi

# --------------------------------------------------------------- 2. database
echo "→ creating throwaway database $db on ${host:-the local socket}"
run_psql "$admin_conn" -c "create database \"$db\";"
created=1

# ------------------------------------------------------------------- 3. shim
echo "→ applying the Supabase shim (local only)"
run_psql "$test_conn" -1 -f "$supa/local/00-supabase-shim.sql"

# ------------------------------------------------------------- 4. migrations
# `sort` under the C locale, so the order is the same on every machine and is
# the order Supabase applies them in: by filename.
migrations=()
while IFS= read -r file; do
  migrations+=("$file")
done < <(find "$supa/migrations" -maxdepth 1 -type f -name '*.sql' | LC_ALL=C sort)

if [ "${#migrations[@]}" -eq 0 ]; then
  echo "db-test: no migrations found in $supa/migrations" >&2
  exit 2
fi

for file in "${migrations[@]}"; do
  echo "→ applying migrations/$(basename "$file")"
  run_psql "$test_conn" -1 -f "$file"
done

# ------------------------------------------------------------------ 5. tests
echo "→ running supabase/tests/rls_test.sql"
status=0
# The test re-derives the built-in foods from the JSON and compares them with
# what the migration actually stored, so it needs the file's content.
foods_json="$(cat "$project/assets/baon/builtin_foods.json")"
output="$(run_psql "$test_conn" -v "builtin_foods_json=$foods_json" -f "$supa/tests/rls_test.sql" 2>&1)" || status=$?
printf '%s\n' "$output"

# ---------------------------------------------------------------- 6. verdict
summary="$(printf '%s\n' "$output" | grep -E '^fuelcue rls: [0-9]+ passed, [0-9]+ failed$' | tail -n 1 || true)"

tests_ok=0
if [ "$status" -eq 0 ] \
  && [[ "$summary" =~ ^fuelcue\ rls:\ ([0-9]+)\ passed,\ 0\ failed$ ]] \
  && [ "${BASH_REMATCH[1]}" -gt 0 ]; then
  tests_ok=1
fi

echo
if [ "$tests_ok" = "1" ] && [ "$seed_ok" = "1" ]; then
  echo "PASS  $summary"
  exit 0
fi

if [ "$seed_ok" != "1" ]; then
  echo "FAIL  the food seed is out of date: run python3 tool/gen_food_seed.py and commit the result"
fi
if [ "$tests_ok" = "1" ]; then
  echo "      (the database tests themselves passed: $summary)"
elif [ -n "$summary" ]; then
  echo "FAIL  $summary"
else
  echo "FAIL  fuelcue rls: the test script stopped before it could print a summary (see the error above)"
fi
exit 1
