-- REPLACE removes the old parent, so its actions run.
-- expect: ok
PRAGMA foreign_keys = ON;
INSERT OR REPLACE INTO shelf VALUES (1);
