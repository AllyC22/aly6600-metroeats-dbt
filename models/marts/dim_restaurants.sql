-- dim_restaurant: one row per restaurant (SCD Type 1).

select
    row_number() over (order by restaurant_id) as restaurant_key,   
    restaurant_id,                                                
    restaurant_name,
    cuisine,
    city,
    state,
    zip,
    commission_rate,
    is_active
from {{ ref('stg_restaurants') }}
where restaurant_id not in (41, 42)