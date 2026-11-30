SELECT
    event_id,
    delivery_id,
    order_id,
    event_type,
    occurred_at
FROM {{ source('accepted', 'delivery_events') }}
