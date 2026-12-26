-- RESTRICT stops a cascade half way, and nothing changes.
-- expect: error
PRAGMA foreign_keys = ON;
DELETE FROM author WHERE id = 2;
