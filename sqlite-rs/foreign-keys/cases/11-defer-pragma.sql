-- defer_foreign_keys defers an immediate key.
-- expect: ok
PRAGMA foreign_keys = ON;
BEGIN;
PRAGMA defer_foreign_keys = ON;
INSERT INTO book VALUES (13, 3);
INSERT INTO author VALUES (3, 'Calvino');
COMMIT;
