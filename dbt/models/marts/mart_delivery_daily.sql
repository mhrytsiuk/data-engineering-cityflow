WITH deliveries_with_orders AS (
    SELECT
        dt.delivery_id,
        (o.created_at AT TIME ZONE 'Europe/Kyiv')::date AS report_date,
        o.merchant_key,
        o.currency,
        dt.duration_minutes,
        dt.has_valid_duration
    FROM {{ ref('int_delivery_times') }} dt
    JOIN {{ ref('int_orders') }} o
      ON o.order_id = dt.order_id
),
daily_delivery_agg AS (
    SELECT
        report_date,
        merchant_key,
        currency,
        COUNT(*)::bigint AS delivery_count,
        COUNT(*) FILTER (WHERE has_valid_duration)::bigint AS measured_count,
        COUNT(*) FILTER (WHERE NOT has_valid_duration)::bigint AS missing_duration_count,
        ROUND(
            COALESCE(SUM(duration_minutes) FILTER (WHERE has_valid_duration), 0)::numeric,
            2
        ) AS total_duration_minutes,
        CASE
            WHEN COUNT(*) FILTER (WHERE has_valid_duration) > 0
            THEN ROUND(
                (
                    SUM(duration_minutes) FILTER (WHERE has_valid_duration)
                    / COUNT(*) FILTER (WHERE has_valid_duration)
                )::numeric,
                2
            )
            ELSE NULL
        END AS avg_duration_minutes
    FROM deliveries_with_orders
    GROUP BY report_date, merchant_key, currency
)
SELECT
    d.report_date,
    d.merchant_key,
    m.merchant_name,
    d.currency,
    d.delivery_count,
    d.measured_count,
    d.missing_duration_count,
    d.total_duration_minutes,
    d.avg_duration_minutes
FROM daily_delivery_agg d
JOIN {{ source('warehouse', 'dim_merchant') }} m
  ON m.merchant_key = d.merchant_key
