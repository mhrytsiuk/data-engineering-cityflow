WITH per_delivery AS (
    SELECT
        delivery_id,
        MIN(order_id) AS order_id,
        MIN(occurred_at) FILTER (WHERE event_type = 'courier_picked_up') AS picked_up_at,
        MAX(occurred_at) FILTER (WHERE event_type = 'delivered') AS delivered_at
    FROM {{ ref('stg_events') }}
    GROUP BY delivery_id
)
SELECT
    delivery_id,
    order_id,
    picked_up_at,
    delivered_at,
    CASE
        WHEN picked_up_at IS NOT NULL
         AND delivered_at IS NOT NULL
         AND delivered_at >= picked_up_at
        THEN EXTRACT(EPOCH FROM (delivered_at - picked_up_at)) / 60.0
        ELSE NULL
    END AS duration_minutes,
    (
        picked_up_at IS NOT NULL
        AND delivered_at IS NOT NULL
        AND delivered_at >= picked_up_at
    ) AS has_valid_duration
FROM per_delivery
