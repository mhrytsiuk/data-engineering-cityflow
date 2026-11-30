-- Перевірка, що known_units у mart_orders_daily точно збігаються з прийнятими позиціями доставлених замовлень
WITH src_units AS (
    SELECT
        COALESCE(SUM(fi.quantity), 0)::bigint AS total_units
    FROM {{ source('warehouse', 'fact_order_items') }} fi
    JOIN {{ source('order_source', 'fact_orders') }} fo
      ON fo.order_id = fi.order_id
    WHERE fo.order_status = 'delivered'
),
mart_units AS (
    SELECT
        COALESCE(SUM(known_units), 0)::bigint AS total_units
    FROM {{ ref('mart_orders_daily') }}
)
SELECT
    s.total_units AS src_known_units,
    m.total_units AS mart_known_units
FROM src_units s
CROSS JOIN mart_units m
WHERE s.total_units <> m.total_units
