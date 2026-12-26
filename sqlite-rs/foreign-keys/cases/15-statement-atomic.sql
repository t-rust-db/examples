-- One bad row undoes the whole statement.
-- expect: error
PRAGMA foreign_keys = ON;
INSERT INTO book VALUES (13, 1), (14, 99);
