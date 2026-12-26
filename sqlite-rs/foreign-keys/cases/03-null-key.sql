-- A NULL key refers to nothing.
-- expect: ok
PRAGMA foreign_keys = ON;
INSERT INTO book VALUES (13, NULL);
