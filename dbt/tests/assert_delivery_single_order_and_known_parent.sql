-- Кожен delivery_id має належати рівно одному order_id, і кожна доставка має існувати в int_orders
SELECT
    'multiple_orders_per_delivery' AS violation_type,
    delivery_id,
    COUNT(DISTINCT order_id)::text AS detail
FROM {{ ref('stg_events') }}
GROUP BY delivery_id
HAVING COUNT(DISTINCT order_id) <> 1

UNION ALL

SELECT
    'missing_parent_order' AS violation_type,
    dt.delivery_id,
    dt.order_id AS detail
FROM {{ ref('int_delivery_times') }} dt
LEFT JOIN {{ ref('int_orders') }} o
  ON o.order_id = dt.order_id
WHERE o.order_id IS NULL
