# graph-sim example

A graph database simulated on sqlite-rs: a `node` table, an `edge` table,
foreign keys to keep them consistent, and every answer checked against the
real `sqlite3`.

```bash
./run.sh
```

## The graph

`schema.sql` and `seed.sql` build 120 nodes (`host`, `service`, `user`) in
three islands: a chain with shortcuts and back edges, a tree, and a ring with
chords. It is the same on every run.

## What a graph query becomes

| Graph operation | Here |
|---|---|
| Neighbours, either direction | a lookup on `edge`, `UNION` |
| Fixed-length paths, triangles | self-joins of `edge`, one per hop |
| Typed pattern `(user)-->(service)` | join `node`, `edge`, `node` |
| Delete a node with its edges | `ON DELETE CASCADE` |
| Breadth-first search | one `INSERT OR IGNORE ... SELECT` per hop, in a loop |
| Weighted shortest paths | relax all edges until no cost changes |
| Connected components | pass the smallest id along until nothing changes |

The queries for the first rows are in `queries/`; the loops are in `run.sh`.
Their results are compared with `sqlite3`'s `WITH RECURSIVE`, an independent
way to the same answer.

## Limits

- No `WITH RECURSIVE` yet
  ([db-core#1077](https://github.com/t-rust-db/db-core/issues/1077)), so a
  traversal of unknown depth is driven from outside, one statement per round.
- A join can't return an arithmetic expression next to a column
  ([db-core#1078](https://github.com/t-rust-db/db-core/issues/1078)), so the
  shortest-path loop stages the join in a `step` table first.

## Requirements

A sqlite-rs whose `exec` enforces foreign keys
([t-rust-db/tools#141](https://github.com/t-rust-db/tools/pull/141)); until
that is merged, point `SQLITE_RS` at a build of that branch. `ORACLE` picks
the `sqlite3` to compare with.
