-- Run after a check build. Expected: 3/3 initially, then 5/5 on each pass.
SELECT (SELECT count(*) FROM lab07_check.fact_orders) AS source_rows,
       (SELECT count(*) FROM lab07_check_result.int_orders) AS target_rows;
-- Both following queries must return zero rows. EXCEPT ALL retains duplicates.
WITH src AS (
    SELECT order_id, customer_key, merchant_key, date_key, created_at, order_status,
           currency, subtotal_amount, delivery_fee, discount_amount, total_amount,
           warehouse_modified_at
    FROM lab07_check.fact_orders
), dst AS (
    SELECT order_id, customer_key, merchant_key, date_key, created_at, order_status,
           currency, subtotal_amount, delivery_fee, discount_amount, total_amount,
           warehouse_modified_at
    FROM lab07_check_result.int_orders
)
SELECT 'source_only' AS difference, missing.*
FROM (TABLE src EXCEPT ALL TABLE dst) AS missing
UNION ALL
SELECT 'target_only' AS difference, extra.*
FROM (TABLE dst EXCEPT ALL TABLE src) AS extra;

SELECT order_id, count(*) AS copies FROM lab07_check_result.int_orders
GROUP BY order_id HAVING count(*) > 1;
