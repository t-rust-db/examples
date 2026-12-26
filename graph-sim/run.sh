#!/usr/bin/env bash
# Simulates a graph database on two tables and compares every answer with
# sqlite3.
#
#   ./run.sh
#
# db-core has no WITH RECURSIVE yet (t-rust-db/db-core#1077), so traversals
# are loops here: each round is one statement. sqlite3 checks each loop's
# result against the recursive query it stands in for.
#
# $SQLITE_RS picks the binary (see ../lib/tool.sh), $ORACLE the sqlite3.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$ROOT/../lib/tool.sh"
. "$ROOT/../lib/oracle.sh"
BIN="$(find_tool sqlite-rs sqlite-rs SQLITE_RS)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
require_foreign_keys "$WORK"
OURS="$WORK/ours.db" THEIRS="$WORK/theirs.db"
ON='PRAGMA foreign_keys = ON;'

# write <label> <script> [ok|error]: on both databases.
write() { same_write "$1" "$OURS" "$THEIRS" "$2" "${3:-ok}"; }
# query <label> <SELECT>: on both databases.
query() { same_query "$1" "$OURS" "$THEIRS" "$2"; }
# against <label> <SELECT for sqlite-rs> <SELECT for sqlite3>
against() {
    local ours theirs
    ours="$("$BIN" query "$OURS" "$2" 2>&1)" || true
    theirs="$("$ORACLE" "$THEIRS" "$3")"
    if [ "$ours" = "$theirs" ]; then pass "$1"; else
        fail "$1" "sqlite-rs: $(echo "$ours" | head -5 | tr '\n' ' ')" "recursive: $(echo "$theirs" | head -5 | tr '\n' ' ')"
    fi
}
value() { "$BIN" query "$OURS" "$1"; }
# step <script>: one round of a loop, on both databases.
step() {
    "$BIN" exec "$OURS" "$1"
    "$ORACLE" "$THEIRS" "$1"
}
traversals() { echo "=== $1"; }

traversals "build the graph"
write schema "$(sql_of "$ROOT/schema.sql")"
write seed "$ON $(sql_of "$ROOT/seed.sql")"
query nodes "SELECT * FROM node ORDER BY id"
query edges "SELECT * FROM edge ORDER BY src, dst, kind"

traversals "patterns"
for q in "$ROOT"/queries/*.sql; do
    query "$(basename "$q" .sql): $(sed -n '1s/^-- //p' "$q")" "$(sql_of "$q")"
done

# Breadth-first search: round d adds the unseen neighbours of round d-1.
bfs() {
    local start="$1" depth=0 before=0 now=1
    write "bfs from $start: start" "DROP TABLE IF EXISTS visited;
        CREATE TABLE visited(id INTEGER PRIMARY KEY, depth INTEGER);
        INSERT INTO visited VALUES ($start, 0);"
    while [ "$now" != "$before" ]; do
        before="$now"
        step "INSERT OR IGNORE INTO visited
            SELECT e.dst, $((depth + 1)) FROM visited v JOIN edge e ON e.src = v.id WHERE v.depth = $depth"
        depth=$((depth + 1))
        now="$(value "SELECT COUNT(*) FROM visited")"
    done
    against "bfs from $start: $now nodes in $((depth - 1)) hops" \
        "SELECT id, depth FROM visited ORDER BY id" \
        "WITH RECURSIVE walk(id, depth) AS (
             SELECT $start, 0
             UNION SELECT e.dst, w.depth + 1 FROM walk w JOIN edge e ON e.src = w.id WHERE w.depth < 120)
         SELECT id, MIN(depth) FROM walk GROUP BY id ORDER BY id"
}

traversals "reachability and hop distance"
bfs 1
bfs 61
bfs 101

# Cheapest path: relax every edge until no distance improves.
traversals "weighted shortest paths"
write "dijkstra: start" "CREATE TABLE dist(id INTEGER PRIMARY KEY, cost INTEGER);
    CREATE TABLE step(id INTEGER, cost INTEGER, weight INTEGER);
    INSERT INTO dist VALUES (1, 0);"
before="" now="start"
while [ "$now" != "$before" ]; do
    before="$now"
    # The join is staged in `step` because a join cannot yet return
    # `cost + weight` next to a column (t-rust-db/db-core#1078).
    step "DELETE FROM step;
        INSERT INTO step SELECT e.dst, d.cost, e.weight FROM dist d JOIN edge e ON e.src = d.id;
        INSERT OR REPLACE INTO dist
            SELECT id, MIN(cost) FROM (
                SELECT id, cost FROM dist UNION ALL SELECT id, cost + weight FROM step
            ) GROUP BY id"
    now="$(value "SELECT COUNT(*), SUM(cost) FROM dist")"
done
against "cheapest cost from node 1" "SELECT id, cost FROM dist ORDER BY id" \
    "WITH RECURSIVE walk(id, cost) AS (
         SELECT 1, 0
         UNION SELECT e.dst, w.cost + e.weight FROM walk w JOIN edge e ON e.src = w.id WHERE w.cost + e.weight < 400)
     SELECT id, MIN(cost) FROM walk GROUP BY id ORDER BY id"

# Connected components: every node takes the smallest label around it.
traversals "connected components"
write "components: start" "CREATE TABLE component(id INTEGER PRIMARY KEY, root INTEGER);
    INSERT INTO component SELECT id, id FROM node;"
before="" now="start"
while [ "$now" != "$before" ]; do
    before="$now"
    spread="INSERT OR REPLACE INTO component
        SELECT id, MIN(root) FROM (
            SELECT id, root FROM component
            UNION ALL SELECT e.dst, c.root FROM component c JOIN edge e ON e.src = c.id
            UNION ALL SELECT e.src, c.root FROM component c JOIN edge e ON e.dst = c.id
        ) GROUP BY id"
    step "$spread"
    now="$(value "SELECT SUM(root) FROM component")"
done
against "three islands" "SELECT root, COUNT(*) FROM component GROUP BY root ORDER BY root" \
    "WITH RECURSIVE both(a, b) AS (SELECT src, dst FROM edge UNION SELECT dst, src FROM edge),
         reach(root, id) AS (SELECT id, id FROM node UNION SELECT r.root, b.b FROM reach r JOIN both b ON b.a = r.id)
     SELECT root, COUNT(*) FROM (SELECT id, MIN(root) AS root FROM reach GROUP BY id) GROUP BY root ORDER BY root"

# Changing the graph: foreign keys do the bookkeeping.
traversals "mutations"
write "an edge to a missing node is refused" "$ON INSERT INTO edge VALUES (1, 999, 'next', 1)" error
write "a duplicate edge is refused" "$ON INSERT INTO edge VALUES (1, 2, 'next', 1)" error
write "upsert an edge by replacing it" "$ON INSERT OR REPLACE INTO edge VALUES (1, 2, 'next', 7)"
write "deleting a node takes its edges" "$ON DELETE FROM node WHERE id = 30"
write "deleting a label takes its edges" "$ON DELETE FROM node WHERE label = 'host' AND id > 100"
write "renumbering a node moves its edges" "$ON UPDATE node SET id = 500 WHERE id = 61"
write "relationships are rewired in one transaction" "$ON BEGIN;
    UPDATE edge SET src = 2 WHERE src = 3;
    DELETE FROM node WHERE id = 3;
    COMMIT;"
query "nodes after mutations" "SELECT * FROM node ORDER BY id"
query "edges after mutations" "SELECT * FROM edge ORDER BY src, dst, kind"
against "no dangling edges" "SELECT COUNT(*) FROM edge e WHERE e.src NOT IN (SELECT id FROM node) OR e.dst NOT IN (SELECT id FROM node)" "SELECT 0"
bfs 1

summary
