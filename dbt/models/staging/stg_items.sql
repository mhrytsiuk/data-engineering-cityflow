SELECT
    order_item_id,
    order_id,
    customer_key,
    merchant_key,
    product_key,
    date_key,
    quantity,
    unit_price,
    line_discount,
    line_total,
    currency
FROM {{ source('warehouse', 'fact_order_items') }}
