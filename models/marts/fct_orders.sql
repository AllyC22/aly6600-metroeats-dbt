-- fct_orders: one row per order (grain).

with lines as (

    select * from {{ ref('fct_order_lines') }}

),

tips as (

    select
        order_id,
        max(tip) as tip       
    from {{ ref('int_orders_lines') }}
    group by order_id

)

select
    lines.order_id,                                         
    max(lines.order_date_key)    as order_date_key,
    max(lines.customer_key)      as customer_key,
    max(lines.restaurant_key)    as restaurant_key,
    max(lines.driver_key)        as driver_key,
    max(lines.order_hour)        as order_hour,
    max(lines.payment_method)    as payment_method,
    max(lines.order_status)      as order_status,
    count(*)                     as item_line_count,

    case
        when count(*) = count(lines.quantity) then sum(lines.net_amount)
    end                          as order_net_amount,
    count(*) = count(lines.quantity) as is_complete_order,
    tips.tip                     as tip_amount,
    tips.tip is not null         as is_tip_recorded
from lines
join tips
    on tips.order_id = lines.order_id
group by lines.order_id, tips.tip