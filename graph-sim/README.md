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
chords. The chain has three triangles. It is the same on every run.

## The model

A property graph in two tables:

| Graph | Here | In the Cypher below |
|---|---|---|
| Node with a label | a `node` row; `label` is `host`, `service` or `user` | `(n:user {id: 2, name: 'n2'})` |
| Relationship with a type | an `edge` row from `src` to `dst`; `kind` is the type | `-[:next {weight: 3}]->` |
| Relationship property | the `weight` column | `e.weight` |

A node has exactly one label here, and `(src, dst, kind)` is the key, so two
nodes hold at most one relationship of each type in each direction.

The Cypher is there to say what each query asks. Only the SQL is run; the
Cypher has not been run against a graph database.

## Pattern queries

Each file in `queries/` carries the same Cypher above its SQL.

### [Outgoing neighbours of one node](queries/01-neighbours.sql)

What does node 30 point at, and by which relationship?

```cypher
MATCH (a {id: 30})-[e]->(n)
RETURN type(e), n.name
ORDER BY type(e), n.name
```

One join: the `edge` rows with `src = 30`, a prefix of the primary key, then each target in `node`.

### [Incoming neighbours, through the index on dst](queries/02-incoming.sql)

Who points at node 30?

```cypher
MATCH (n)-[e]->(a {id: 30})
RETURN type(e), n.name
ORDER BY type(e), n.name
```

The same join from the other end. The index `edge_dst` exists for this direction.

### [Neighbours ignoring direction](queries/03-either-direction.sql)

Every node one step from node 33, whichever way the arrow points.

```cypher
MATCH ({id: 33})--(n)
RETURN DISTINCT n.id
ORDER BY n.id
```

SQL has no undirected edge, so it takes both lookups and `UNION` removes the duplicates.

### [The nodes with most edges](queries/04-hubs.sql)

The ten nodes of highest degree, incoming and outgoing together.

```cypher
MATCH (n)-[e]-()
RETURN n.id, count(e) AS degree
ORDER BY degree DESC, n.id
LIMIT 10
```

`UNION ALL` lists each edge once per end, then `GROUP BY` counts them.

### [Two hops out, without the direct neighbours](queries/05-two-hops.sql)

Friend-of-a-friend: what node 10 reaches in two steps but not in one.

```cypher
MATCH (a {id: 10})-->()-->(n)
WHERE NOT (a)-->(n)
RETURN DISTINCT n.id
ORDER BY n.id
```

A self-join of `edge` for the two hops; the pattern predicate becomes `NOT IN`.

### [Every path of exactly three edges from one node](queries/06-three-hop-paths.sql)

All three-step walks from node 5, with their total weight.

```cypher
MATCH (a {id: 5})-[x]->(b)-[y]->(c)-[z]->(d)
RETURN a.id, b.id, c.id, d.id, x.weight + y.weight + z.weight AS total
ORDER BY a.id, b.id, c.id, d.id, total
```

One join of `edge` per hop. Cypher never uses a relationship twice in a match; a SQL self-join can, so on a graph with two-node cycles the SQL needs that condition written out.

### [Cycles of three, each reported once](queries/07-triangles.sql)

Directed triangles a -> b -> c -> a.

```cypher
MATCH (a)-->(b)-->(c)-->(a)
WHERE a.id < b.id AND a.id < c.id
RETURN a.id, b.id, c.id
ORDER BY a.id, b.id, c.id
```

Three hops whose last one returns to the start. Requiring the smallest id first drops the two rotations of each triangle.

### [Pairs that point at the same node](queries/08-common-neighbours.sql)

Which two nodes share a target? The start of a recommendation.

```cypher
MATCH (a)-->(t)<--(b)
WHERE a.id < b.id
RETURN a.id, b.id, t.id
ORDER BY a.id, b.id, t.id
```

Two edges joined on `dst`; `a.src < b.src` reports each pair once.

### [A typed pattern: (user)-->(service)](queries/09-label-pattern.sql)

Every relationship from a user to a service.

```cypher
MATCH (u:user)-[e]->(s:service)
RETURN u.name, s.name, type(e)
ORDER BY u.id, s.id, type(e)
```

A node label is a column, so it becomes a `WHERE` condition on each end of the join.

### [Nodes with no way out](queries/10-leaves.sql)

Sinks: nodes without an outgoing relationship.

```cypher
MATCH (n)
WHERE NOT (n)-->()
RETURN n.id, n.name
ORDER BY n.id
```

`NOT EXISTS` over `edge`.

### [How many nodes have each out-degree](queries/11-degree-distribution.sql)

The shape of the graph: how many nodes have 0, 1, 2... outgoing edges.

```cypher
MATCH (n)
OPTIONAL MATCH (n)-[e]->()
WITH n, count(e) AS degree
RETURN degree, count(*)
ORDER BY degree
```

`OPTIONAL MATCH` is a `LEFT JOIN`, which keeps the nodes with degree 0. Two levels of `GROUP BY`.

## Traversals

A path of unknown length needs a loop, one statement per round, until a round
changes nothing. The loops are in `run.sh`, and each result is compared with
`sqlite3`'s `WITH RECURSIVE`, an independent way to the same answer.

### Reachability and hop distance (breadth-first search)

Which nodes can node 1 reach, and in how few hops? (Node 1 itself is at 0.)

```cypher
MATCH (a {id: 1}), (n)
WHERE n <> a
MATCH p = shortestPath((a)-[*]->(n))
RETURN n.id, length(p)
ORDER BY n.id
```

A `visited(id, depth)` table is the frontier. Round d inserts the targets of
the edges leaving depth d-1; `INSERT OR IGNORE` keeps the first, shortest,
depth of each node.

### Weighted shortest paths

The cheapest total weight from node 1 to every node it reaches.

```cypher
MATCH p = (a {id: 1})-[*]->(n)
WHERE n <> a
RETURN n.id, min(reduce(c = 0, r IN relationships(p) | c + r.weight)) AS cost
ORDER BY n.id
```

This states the question, but it enumerates every path; on a real graph
database you would use a Dijkstra procedure. Here a `dist(id, cost)` table is
relaxed over all edges until no cost changes.

### Connected components

Which islands does the graph fall into, ignoring direction?

```cypher
// Graph Data Science, on a projection of the graph named 'g'
CALL gds.wcc.stream('g') YIELD nodeId, componentId
RETURN componentId, count(*) AS size
```

Every node starts with its own id as label, and takes the smallest label of
its neighbours until nothing changes.

## Changing the graph

Foreign keys do the bookkeeping that a graph database does itself.

| Cypher | SQL | What the schema does |
|---|---|---|
| `MATCH (n {id: 30}) DETACH DELETE n` | `DELETE FROM node WHERE id = 30` | `ON DELETE CASCADE` removes its edges |
| `MATCH (n:host) WHERE n.id > 100 DETACH DELETE n` | `DELETE FROM node WHERE label = 'host' AND id > 100` | the same, for many nodes |
| `MATCH (n {id: 61}) SET n.id = 500` | `UPDATE node SET id = 500 WHERE id = 61` | `ON UPDATE CASCADE` moves its edges |
| `MATCH (a {id: 1}), (b {id: 999}) CREATE (a)-[:next {weight: 1}]->(b)` | `INSERT INTO edge VALUES (1, 999, 'next', 1)` | refused; Cypher matches nothing and creates nothing |
| `MATCH (a {id: 1})-[e:next]->(b {id: 2}) SET e.weight = 7` | `INSERT OR REPLACE INTO edge VALUES (1, 2, 'next', 7)` | the key finds the edge |

All need `PRAGMA foreign_keys = ON`, which is off by default.

## Limits

- No `WITH RECURSIVE` yet
  ([db-core#1077](https://github.com/t-rust-db/db-core/issues/1077)), so a
  traversal of unknown depth is driven from outside, one statement per round.

## Requirements

A sqlite-rs from `t-rust-db/tools` main. `SQLITE_RS` picks a binary, and
`ORACLE` the `sqlite3` to compare with.
