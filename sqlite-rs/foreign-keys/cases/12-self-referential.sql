-- A cascade walks a whole subtree.
-- expect: ok
PRAGMA foreign_keys = ON;
DELETE FROM category WHERE id = 1;
