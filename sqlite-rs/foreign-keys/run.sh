#!/usr/bin/env bash
# Runs every cases/*.sql through sqlite-rs and sqlite3, each on its own
# copy of schema.sql, and compares what happened and what is left.
#
#   ./run.sh
#
# $SQLITE_RS picks the binary (see ../../lib/tool.sh), $ORACLE the sqlite3.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$ROOT/../../lib/tool.sh"
. "$ROOT/../../lib/oracle.sh"
BIN="$(find_tool sqlite-rs sqlite-rs SQLITE_RS)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
require_foreign_keys "$WORK"

"$ORACLE" "$WORK/seed.db" <"$ROOT/schema.sql"
TABLES="$("$ORACLE" "$WORK/seed.db" "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name")"

for case in "$ROOT"/cases/*.sql; do
    name="$(basename "$case" .sql)"
    expect="$(sed -n 's/^-- expect: //p' "$case")"
    echo "=== $name: $(sed -n '1s/^-- //p' "$case")"
    cp "$WORK/seed.db" "$WORK/ours.db"
    cp "$WORK/seed.db" "$WORK/theirs.db"
    same_write "$name ($expect)" "$WORK/ours.db" "$WORK/theirs.db" "$(sql_of "$case")" "$expect"
    for table in $TABLES; do
        same_query "$table" "$WORK/ours.db" "$WORK/theirs.db" "SELECT * FROM $table"
    done
done
summary
