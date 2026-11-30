WITH delivered_orders AS (
    SELECT
        o.order_id,
        (o.created_at AT TIME ZONE 'Europe/Kyiv')::date AS report_date,
        o.merchant_key,
        o.currency,
        o.total_amount,
        ibo.order_id AS item_order_id,
        COALESCE(ibo.known_units, 0)::bigint AS known_units
    FROM {{ ref('int_orders') }} o
    LEFT JOIN {{ ref('int_items_by_order') }} ibo
      ON ibo.order_id = o.order_id
    WHERE o.order_status = 'delivered'
),
daily_agg AS (
    SELECT
        report_date,
        merchant_key,
        currency,
        COUNT(*)::bigint AS order_count,
        ROUND(SUM(total_amount)::numeric, 2) AS order_amount,
        ROUND((SUM(total_amount) / COUNT(*))::numeric, 2) AS avg_order_amount,
        SUM(known_units)::bigint AS known_units,
        COUNT(*) FILTER (WHERE item_order_id IS NULL)::bigint AS orders_without_items
    FROM delivered_orders
    GROUP BY report_date, merchant_key, currency
)
SELECT
    d.report_date,
    d.merchant_key,
    m.merchant_name,
    d.currency,
    d.order_count,
    d.order_amount,
    d.avg_order_amount,
    d.known_units,
    d.orders_without_items
FROM daily_agg d
JOIN {{ source('warehouse', 'dim_merchant') }} m
  ON m.merchant_key = d.merchant_key
