-- A deferred key may be broken until COMMIT.
-- expect: ok
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO placed VALUES (3, NULL, 0, 7);
INSERT INTO shelf VALUES (7);
COMMIT;
