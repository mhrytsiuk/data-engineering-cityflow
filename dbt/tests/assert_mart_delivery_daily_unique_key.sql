-- Перевірка унікальності зерна (report_date, merchant_key, currency) у mart_delivery_daily
SELECT
    report_date,
    merchant_key,
    currency,
    COUNT(*) AS dup_count
FROM {{ ref('mart_delivery_daily') }}
GROUP BY report_date, merchant_key, currency
HAVING COUNT(*) > 1
