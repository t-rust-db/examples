-- Two-column keys cascade as one.
-- expect: ok
PRAGMA foreign_keys = ON;
UPDATE edition SET n = 3 WHERE n = 2;
DELETE FROM edition WHERE n = 1;
