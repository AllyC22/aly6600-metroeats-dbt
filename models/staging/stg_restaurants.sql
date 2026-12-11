
select
    restaurant_id,
    trim(restaurant_name)          as restaurant_name,
    trim(cuisine)                  as cuisine,
    zip,
    trim(city)                     as city,
    upper(trim(state))             as state,
    commission_rate,
    cast(is_active as bool)        as is_active      
from {{ source('final_project', 'fp_restaurants') }}