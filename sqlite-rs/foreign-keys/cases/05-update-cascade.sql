-- A new key reaches the children and theirs.
-- expect: ok
PRAGMA foreign_keys = ON;
UPDATE author SET id = id + 100;
