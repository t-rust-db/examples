-- COMMIT refuses a deferred key that is still broken.
-- expect: error
PRAGMA foreign_keys = ON;
BEGIN;
INSERT INTO placed VALUES (3, NULL, 0, 7);
COMMIT;
