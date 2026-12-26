-- A property graph in two tables. Foreign keys keep edges from dangling
-- and take a node's edges with it.
CREATE TABLE node(id INTEGER PRIMARY KEY, label TEXT NOT NULL, name TEXT NOT NULL UNIQUE);
CREATE TABLE edge(
    src INTEGER NOT NULL REFERENCES node ON DELETE CASCADE ON UPDATE CASCADE,
    dst INTEGER NOT NULL REFERENCES node ON DELETE CASCADE ON UPDATE CASCADE,
    kind TEXT NOT NULL,
    weight INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY(src, dst, kind));
CREATE INDEX edge_dst ON edge(dst);
