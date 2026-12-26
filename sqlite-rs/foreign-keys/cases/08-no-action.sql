-- An undeclared action refuses the delete.
-- expect: error
PRAGMA foreign_keys = ON;
DELETE FROM shelf WHERE id = 2;
