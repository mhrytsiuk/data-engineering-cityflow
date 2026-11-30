{{ config(
    materialized='incremental',
    unique_key='order_id',
    incremental_strategy='delete+insert'
) }}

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
FROM {{ ref('stg_orders') }}
{% if is_incremental() %}
WHERE warehouse_modified_at >= (
    SELECT COALESCE(MAX(warehouse_modified_at), '-infinity'::timestamptz)
    FROM {{ this }}
)
{% endif %}
