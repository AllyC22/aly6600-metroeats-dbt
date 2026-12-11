
select
    order_id,
    order_datetime,
    date(order_datetime)                  as order_date,
    extract(hour from order_datetime)     as order_hour,
    customer_id,
    restaurant_id,
    driver_id,
    item_id,
    unit_price,
    nullif(quantity, 99)                  as quantity,
    quantity = 99                         as is_quantity_invalid,
    discount,
    tip,
    lower(trim(payment_method))           as payment_method,
    lower(trim(order_status))             as order_status
from {{ source('final_project', 'fp_orders') }}