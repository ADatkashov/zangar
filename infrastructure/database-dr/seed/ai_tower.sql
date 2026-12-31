-- A few rows so that a later migration is validated against a populated schema.
INSERT INTO audit_log (at, actor, action, target, detail) VALUES (now(), 'seed', 'SEED', 'database', 'database-dr');
