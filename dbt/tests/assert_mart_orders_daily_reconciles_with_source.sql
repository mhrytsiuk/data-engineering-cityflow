-- Звірка місячних кількостей і сум доставлених замовлень між mart_orders_daily та dwh.fact_orders
WITH src_monthly AS (
    SELECT
        date_trunc('month', (created_at AT TIME ZONE 'Europe/Kyiv')::date)::date AS report_month,
        currency,
        COUNT(*)::bigint AS order_count,
        ROUND(SUM(total_amount)::numeric, 2) AS order_amount
    FROM {{ source('order_source', 'fact_orders') }}
    WHERE order_status = 'delivered'
    GROUP BY 1, 2
),
mart_monthly AS (
    SELECT
        date_trunc('month', report_date)::date AS report_month,
        currency,
        SUM(order_count)::bigint AS order_count,
        ROUND(SUM(order_amount)::numeric, 2) AS order_amount
    FROM {{ ref('mart_orders_daily') }}
    GROUP BY 1, 2
)
SELECT
    COALESCE(s.report_month, m.report_month) AS report_month,
    COALESCE(s.currency, m.currency) AS currency,
    s.order_count AS src_order_count,
    m.order_count AS mart_order_count,
    s.order_amount AS src_order_amount,
    m.order_amount AS mart_order_amount
FROM src_monthly s
FULL OUTER JOIN mart_monthly m
  ON s.report_month = m.report_month
 AND s.currency = m.currency
WHERE COALESCE(s.order_count, -1) <> COALESCE(m.order_count, -1)
   OR COALESCE(s.order_amount, -1) <> COALESCE(m.order_amount, -1)
