-- A child needs its parent.
-- expect: error
PRAGMA foreign_keys = ON;
INSERT INTO book VALUES (13, 99);
