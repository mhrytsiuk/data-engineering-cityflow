SELECT
    order_id,
    SUM(quantity)::bigint AS known_units,
    COUNT(*)::bigint AS item_count
FROM {{ ref('stg_items') }}
GROUP BY order_id
