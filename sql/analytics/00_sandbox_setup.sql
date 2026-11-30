-- Run ONLY in your teaching DB. Copies three warehouse rows to an isolated test schema.
-- Existing dwh/core/validated tables are READ-ONLY for this exercise.
BEGIN;
CREATE SCHEMA IF NOT EXISTS lab07_check;
CREATE TABLE IF NOT EXISTS lab07_check.fact_orders (LIKE dwh.fact_orders INCLUDING DEFAULTS);
CREATE UNIQUE INDEX IF NOT EXISTS ux_lab07_order ON lab07_check.fact_orders(order_id);
TRUNCATE lab07_check.fact_orders;
INSERT INTO lab07_check.fact_orders SELECT * FROM dwh.fact_orders ORDER BY created_at,order_id LIMIT 3;
UPDATE lab07_check.fact_orders SET warehouse_modified_at=TIMESTAMPTZ '2026-09-08 08:00:00+00';
DO $$ BEGIN IF (SELECT count(*) FROM lab07_check.fact_orders)<>3 THEN
 RAISE EXCEPTION 'Need at least three warehouse orders'; END IF; END $$;
CREATE TABLE IF NOT EXISTS lab07_check.baseline (LIKE lab07_check.fact_orders INCLUDING DEFAULTS);
TRUNCATE lab07_check.baseline;
INSERT INTO lab07_check.baseline SELECT * FROM lab07_check.fact_orders;
COMMIT;
SELECT order_id,currency,total_amount,created_at,warehouse_modified_at FROM lab07_check.fact_orders ORDER BY order_id;
