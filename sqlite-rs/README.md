# sqlite-rs example

A small, runnable tour of [sqlite-rs](https://github.com/t-rust-db/tools/tree/main/sqlite-rs), the
byte-compatible SQLite clone in the t-rust-db family. A four-table schema --
`directors`, `movies`, `actors`, and a `movie_cast` junction table -- populated
with Quentin Tarantino's and the Coen Brothers' filmographies and their lead
cast, then a query joining all four tables.

## Fixture

One SQLite database file, built with the real `sqlite3` CLI (sqlite-rs has no
API to create a brand-new database from nothing, only to open an
already-valid one):

- `directors` -- 2 rows: `id`, `name`
- `movies` -- 9 rows: `id`, `title`, `year`, `director_id`
- `actors` -- 10 rows: `id`, `name`
- `movie_cast` -- 13 rows: `movie_id`, `actor_id`, `role`, `is_lead`

```bash
./fixture/generate.sh
```

Regenerate any time -- `movies.db` isn't committed.

## Queries

| File | Demonstrates |
|---|---|
| `queries/lead_cast.sql` | 4-table `JOIN`, `WHERE`, `ORDER BY` |

## Running

```bash
./run.sh
```

Generates the fixture if it's missing, then runs every query in `queries/`
against sqlite-rs, printing the SQL and its output. To run it by hand, once
the fixture exists:

```bash
sqlite-rs query fixture/movies.db \
    "SELECT movies.year, movies.title, directors.name, actors.name, movie_cast.role \
     FROM movies JOIN directors ON movies.director_id = directors.id \
     JOIN movie_cast ON movie_cast.movie_id = movies.id \
     JOIN actors ON actors.id = movie_cast.actor_id \
     WHERE movie_cast.is_lead = 1 ORDER BY movies.year"
```

Expected output starts with:

```
1994|Pulp Fiction|Quentin Tarantino|John Travolta|Vincent Vega
1994|Pulp Fiction|Quentin Tarantino|Uma Thurman|Mia Wallace
1996|Fargo|Coen Brothers|Frances McDormand|Marge Gunderson
```

### Finding the sqlite-rs binary

`run.sh` resolves the binary in this order (`../lib/tool.sh`), and prints
the version it uses:

1. `$$SQLITE_RS` — explicit path, if set
2. `../../tools/target/release/sqlite-rs`, built first with `cargo build
   --release` when the `t-rust-db/tools` workspace is checked out as a
   sibling of this `examples` repo under `t-rust-db/` (cargo rebuilds only
   what changed, so this is quick once built)
3. `sqlite-rs` on `$PATH` — a globally installed/linked build

## Foreign keys

`foreign-keys/` checks sqlite-rs's foreign key enforcement against the real
`sqlite3`. Each `cases/*.sql` runs through both, on separate copies of
`schema.sql`; both must succeed or fail as the case says, leave the same rows
in every table, and the sqlite-rs file must pass `integrity_check`.

```bash
./foreign-keys/run.sh
```

It covers `PRAGMA foreign_keys` off and on; `CASCADE`, `SET NULL`,
`SET DEFAULT`, `RESTRICT` and `NO ACTION`; deferred keys and
`defer_foreign_keys`; self-referential and two-column keys; `REPLACE`;
statement atomicity; and `foreign_key_check`. It exits non-zero on any
difference.

It needs a sqlite-rs whose `exec` enforces foreign keys
([t-rust-db/tools#141](https://github.com/t-rust-db/tools/pull/141)); until
that is merged, point `SQLITE_RS` at a build of that branch. `ORACLE` picks
the `sqlite3` to compare with.
