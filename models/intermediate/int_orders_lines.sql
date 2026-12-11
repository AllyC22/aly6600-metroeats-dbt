-- int_order_lines: one row per item line on an order, with a line_number key.

with distinct_lines as (

    select distinct
        order_id,
        order_datetime,
        order_date,
        order_hour,
        customer_id,
        restaurant_id,
        driver_id,
        item_id,
        unit_price,
        quantity,
        is_quantity_invalid,
        discount,
        tip,
        payment_method,
        order_status
    from {{ ref('stg_orders') }}

)

select
    *,
    row_number() over (
        partition by order_id
        order by item_id, quantity, discount
    ) as line_number
from distinct_lines