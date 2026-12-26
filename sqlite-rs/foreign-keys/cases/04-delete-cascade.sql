-- Deleting an author takes the books and their reviews.
-- expect: ok
PRAGMA foreign_keys = ON;
DELETE FROM author WHERE id = 1;
