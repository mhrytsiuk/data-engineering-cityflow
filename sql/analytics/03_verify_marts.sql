-- Комплексна звірка аналітичних вітрин dbt (analytics.*) проти джерел (dwh.* та validated.*)
-- Виконувати у робочому середовищі dev після `dbt build --project-dir dbt --profiles-dir dbt`.

-- 1. Звірка кількостей та ключів між джерелами і staging-представленнями
SELECT
    'dwh.fact_orders -> analytics.stg_orders' AS pair,
    (SELECT count(*) FROM dwh.fact_orders) AS source_rows,
    (SELECT count(*) FROM analytics.stg_orders) AS staging_rows,
    (SELECT count(*) FROM (SELECT order_id FROM dwh.fact_orders EXCEPT ALL SELECT order_id FROM analytics.stg_orders) a)
    + (SELECT count(*) FROM (SELECT order_id FROM analytics.stg_orders EXCEPT ALL SELECT order_id FROM dwh.fact_orders) b) AS key_diff
UNION ALL
SELECT
    'dwh.fact_order_items -> analytics.stg_items',
    (SELECT count(*) FROM dwh.fact_order_items),
    (SELECT count(*) FROM analytics.stg_items),
    (SELECT count(*) FROM (SELECT order_item_id FROM dwh.fact_order_items EXCEPT ALL SELECT order_item_id FROM analytics.stg_items) a)
    + (SELECT count(*) FROM (SELECT order_item_id FROM analytics.stg_items EXCEPT ALL SELECT order_item_id FROM dwh.fact_order_items) b)
UNION ALL
SELECT
    'validated.delivery_events -> analytics.stg_events',
    (SELECT count(*) FROM validated.delivery_events),
    (SELECT count(*) FROM analytics.stg_events),
    (SELECT count(*) FROM (SELECT event_id FROM validated.delivery_events EXCEPT ALL SELECT event_id FROM analytics.stg_events) a)
    + (SELECT count(*) FROM (SELECT event_id FROM analytics.stg_events EXCEPT ALL SELECT event_id FROM validated.delivery_events) b);

-- 2. Помісячна звірка доставлених замовлень (dwh.fact_orders vs analytics.mart_orders_daily) у Europe/Kyiv за валютами
WITH src_m AS (
    SELECT
        to_char((created_at AT TIME ZONE 'Europe/Kyiv')::date, 'YYYY-MM') AS ym,
        currency,
        COUNT(*) AS orders_cnt,
        ROUND(SUM(total_amount)::numeric, 2) AS sum_amount
    FROM dwh.fact_orders
    WHERE order_status = 'delivered'
    GROUP BY 1, 2
),
mart_m AS (
    SELECT
        to_char(report_date, 'YYYY-MM') AS ym,
        currency,
        SUM(order_count) AS orders_cnt,
        ROUND(SUM(order_amount)::numeric, 2) AS sum_amount
    FROM analytics.mart_orders_daily
    GROUP BY 1, 2
)
SELECT
    COALESCE(s.ym, m.ym) AS month_kyiv,
    COALESCE(s.currency, m.currency) AS currency,
    COALESCE(s.orders_cnt, 0) AS src_orders,
    COALESCE(s.sum_amount, 0) AS src_amount,
    COALESCE(m.orders_cnt, 0) AS mart_orders,
    COALESCE(m.sum_amount, 0) AS mart_amount,
    COALESCE(m.sum_amount, 0) - COALESCE(s.sum_amount, 0) AS diff_amount
FROM src_m s
FULL OUTER JOIN mart_m m ON s.ym = m.ym AND s.currency = m.currency
ORDER BY month_kyiv DESC, currency
LIMIT 15;

-- 3. Звірка підсумкових показників (known_units, доставки, виміряні та невиміряні тривалості)
SELECT
    'known_units (delivered orders)' AS metric,
    (
        SELECT COALESCE(SUM(fi.quantity), 0)
        FROM dwh.fact_order_items fi
        JOIN dwh.fact_orders fo ON fo.order_id = fi.order_id
        WHERE fo.order_status = 'delivered'
    ) AS source_val,
    (SELECT COALESCE(SUM(known_units), 0) FROM analytics.mart_orders_daily) AS mart_val,
    (SELECT COALESCE(SUM(known_units), 0) FROM analytics.mart_orders_daily)
    - (
        SELECT COALESCE(SUM(fi.quantity), 0)
        FROM dwh.fact_order_items fi
        JOIN dwh.fact_orders fo ON fo.order_id = fi.order_id
        WHERE fo.order_status = 'delivered'
    ) AS diff
UNION ALL
SELECT
    'all delivery_id',
    (SELECT COUNT(DISTINCT delivery_id) FROM validated.delivery_events),
    (SELECT COALESCE(SUM(delivery_count), 0) FROM analytics.mart_delivery_daily),
    (SELECT COALESCE(SUM(delivery_count), 0) FROM analytics.mart_delivery_daily)
    - (SELECT COUNT(DISTINCT delivery_id) FROM validated.delivery_events)
UNION ALL
SELECT
    'measured deliveries (valid pair)',
    (SELECT COUNT(*) FROM analytics.int_delivery_times WHERE has_valid_duration),
    (SELECT COALESCE(SUM(measured_count), 0) FROM analytics.mart_delivery_daily),
    (SELECT COALESCE(SUM(measured_count), 0) FROM analytics.mart_delivery_daily)
    - (SELECT COUNT(*) FROM analytics.int_delivery_times WHERE has_valid_duration)
UNION ALL
SELECT
    'missing duration deliveries',
    (SELECT COUNT(*) FROM analytics.int_delivery_times WHERE NOT has_valid_duration),
    (SELECT COALESCE(SUM(missing_duration_count), 0) FROM analytics.mart_delivery_daily),
    (SELECT COALESCE(SUM(missing_duration_count), 0) FROM analytics.mart_delivery_daily)
    - (SELECT COUNT(*) FROM analytics.int_delivery_times WHERE NOT has_valid_duration);

-- 4. Приклад денної групи з замовленнями без позицій (або з кількома замовленнями) у mart_orders_daily
SELECT
    report_date,
    merchant_key,
    merchant_name,
    currency,
    order_count,
    order_amount,
    avg_order_amount,
    known_units,
    orders_without_items
FROM analytics.mart_orders_daily
ORDER BY orders_without_items DESC, order_count DESC, report_date DESC
LIMIT 5;

-- 5. Приклад закінченої доставки з двома позначками часу та обчисленими хвилинами
SELECT
    delivery_id,
    order_id,
    picked_up_at,
    delivered_at,
    ROUND(duration_minutes::numeric, 2) AS duration_minutes,
    has_valid_duration
FROM analytics.int_delivery_times
ORDER BY has_valid_duration DESC, delivery_id
LIMIT 5;

-- 6. Вміст вітрини analytics.mart_delivery_daily
SELECT
    report_date,
    merchant_key,
    merchant_name,
    currency,
    delivery_count,
    measured_count,
    missing_duration_count,
    total_duration_minutes,
    avg_duration_minutes
FROM analytics.mart_delivery_daily
ORDER BY report_date, merchant_key;
