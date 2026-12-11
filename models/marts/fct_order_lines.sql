-- fct_order_lines: one row per item line on an order (grain).

with lines as (

    select * from {{ ref('int_orders_lines') }}

)

select
    -- degenerate dimensions
    lines.order_id,
    lines.line_number,

    -- foreign keys to the dimensions
    dd.date_key                                    as order_date_key,
    dc.customer_key,
    dr.restaurant_key,
    dm.menu_item_key,
    dv.driver_key,

    -- descriptive columns kept on the fact
    lines.order_hour,
    lines.payment_method,
    lines.order_status,

    -- measures
    lines.quantity,
    lines.unit_price,
    lines.unit_price * lines.quantity                                    as gross_amount,
    coalesce(lines.discount, 0)                                          as discount_amount,
    lines.unit_price * lines.quantity - coalesce(lines.discount, 0)      as net_amount,
    (lines.unit_price * lines.quantity - coalesce(lines.discount, 0))
        * dr.commission_rate                                             as commission_amount,

    -- data quality flags
    not lines.is_quantity_invalid                  as is_quantity_valid,
    lines.discount is not null                     as is_discount_recorded

from lines
join {{ ref('dim_date') }}       as dd
    on dd.full_date = lines.order_date
join {{ ref('dim_customers') }}   as dc
    on  dc.customer_id = lines.customer_id
    and lines.order_date >= dc.effective_date
    and lines.order_date <  dc.expiration_date
join {{ ref('dim_restaurants') }} as dr
    on dr.restaurant_id = lines.restaurant_id
join {{ ref('dim_menu_items') }}  as dm
    on dm.item_id = lines.item_id
join {{ ref('dim_drivers') }}     as dv
    on dv.driver_id = lines.driver_id