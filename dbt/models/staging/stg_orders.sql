SELECT
    order_id,
    created_at,
    order_status,
    currency,
    total_amount,
    customer_key,
    merchant_key,
    date_key,
    subtotal_amount,
    delivery_fee,
    discount_amount,
    warehouse_modified_at
FROM {{ source('order_source', 'fact_orders') }}
