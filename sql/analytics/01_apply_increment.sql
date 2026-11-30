-- A controlled training update to lab07_check only. Never a change to real core/dwh.
BEGIN;
WITH first_order AS (SELECT * FROM lab07_check.baseline ORDER BY created_at,order_id LIMIT 1)
UPDATE lab07_check.fact_orders t SET subtotal_amount=b.subtotal_amount+5,
 total_amount=b.total_amount+5,warehouse_modified_at=TIMESTAMPTZ '2026-10-01 10:00:00+00'
FROM first_order b WHERE t.order_id=b.order_id;
INSERT INTO lab07_check.fact_orders
(order_id,customer_key,merchant_key,date_key,created_at,order_status,currency,
 subtotal_amount,delivery_fee,discount_amount,total_amount,warehouse_modified_at)
SELECT b.order_id||suffix,b.customer_key,b.merchant_key,
 ((b.created_at+shift) AT TIME ZONE 'Europe/Kyiv')::date,
 b.created_at+shift,b.order_status,b.currency,b.subtotal_amount,b.delivery_fee,
 b.discount_amount,b.total_amount,TIMESTAMPTZ '2026-10-01 10:00:00+00'
FROM (SELECT * FROM lab07_check.baseline ORDER BY created_at,order_id LIMIT 1) b
CROSS JOIN (VALUES ('__LAB07_NEW',interval '1 day'),('__LAB07_LATE',interval '-1 day')) v(suffix,shift)
ON CONFLICT(order_id) DO NOTHING;
COMMIT;
SELECT count(*) AS expected_rows FROM lab07_check.fact_orders; -- 5
