-- Баланс лічильників у mart_delivery_daily: measured_count + missing_duration_count = delivery_count
-- та загальна кількість доставок збігається з int_delivery_times
SELECT
    'row_balance_mismatch' AS violation_type,
    report_date::text || ' / ' || merchant_key::text || ' / ' || currency AS context,
    delivery_count,
    measured_count + missing_duration_count AS sum_parts
FROM {{ ref('mart_delivery_daily') }}
WHERE measured_count + missing_duration_count <> delivery_count

UNION ALL

SELECT
    'total_delivery_count_mismatch' AS violation_type,
    'all_rows' AS context,
    (SELECT COALESCE(SUM(delivery_count), 0)::bigint FROM {{ ref('mart_delivery_daily') }}) AS delivery_count,
    (SELECT COUNT(*)::bigint FROM {{ ref('int_delivery_times') }}) AS sum_parts
WHERE (SELECT COALESCE(SUM(delivery_count), 0)::bigint FROM {{ ref('mart_delivery_daily') }})
   <> (SELECT COUNT(*)::bigint FROM {{ ref('int_delivery_times') }})
