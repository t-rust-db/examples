-- 120 nodes in three islands (1-60, 61-100, 101-120) with no edges between
-- them. Edges are arithmetic, so every run builds the same graph.
CREATE TABLE digit(d INTEGER);
INSERT INTO digit VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9);
CREATE TABLE seq(n INTEGER PRIMARY KEY);
INSERT INTO seq SELECT a.d * 100 + b.d * 10 + c.d + 1
    FROM digit a, digit b, digit c WHERE a.d * 100 + b.d * 10 + c.d < 120;
INSERT INTO node SELECT n,
    CASE n % 3 WHEN 0 THEN 'host' WHEN 1 THEN 'service' ELSE 'user' END,
    'n' || n FROM seq;
-- island 1: a chain with shortcuts and back edges
INSERT INTO edge SELECT n, n + 1, 'next', 1 + n % 4 FROM seq WHERE n < 60;
INSERT INTO edge SELECT n, n + 7, 'skip', 9 FROM seq WHERE n <= 53 AND n % 5 = 0;
INSERT INTO edge SELECT n, n - 3, 'back', 2 FROM seq WHERE n <= 60 AND n > 3 AND n % 11 = 0;
-- three triangles on the chain: n -> n+1 -> n+2 -> n
INSERT INTO edge SELECT n + 2, n, 'loop', 3 FROM seq WHERE n <= 58 AND n % 20 = 4;
-- island 2: a tree
INSERT INTO edge SELECT 61 + (n - 62) / 3, n, 'child', 1 + n % 5 FROM seq WHERE n BETWEEN 62 AND 100;
-- island 3: a ring with chords
INSERT INTO edge SELECT n, 101 + (n - 100) % 20, 'ring', 1 FROM seq WHERE n > 100;
INSERT INTO edge SELECT n, 101 + (n - 93) % 20, 'chord', 5 FROM seq WHERE n > 100 AND n % 4 = 0;
DROP TABLE seq;
DROP TABLE digit;
