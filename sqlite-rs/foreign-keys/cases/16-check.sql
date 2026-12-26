-- foreign_key_check finds what was written with enforcement off.
-- expect: ok
INSERT INTO book VALUES (13, 99);
INSERT INTO review VALUES (103, 98);
PRAGMA foreign_key_check;
