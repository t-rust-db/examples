-- SET NULL and SET DEFAULT on one row.
-- expect: ok
PRAGMA foreign_keys = ON;
DELETE FROM shelf WHERE id = 1;
