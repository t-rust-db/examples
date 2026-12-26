-- How many nodes have each out-degree.
SELECT degree, COUNT(*) FROM (SELECT n.id, COUNT(e.dst) AS degree FROM node n LEFT JOIN edge e ON e.src = n.id GROUP BY n.id) GROUP BY degree ORDER BY degree
