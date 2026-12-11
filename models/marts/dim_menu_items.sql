-- dim_menu_item: one row per menu item (SCD Type 1).
select
    row_number() over (order by item_id) as menu_item_key,   -- surrogate key
    item_id,                                               -- natural key
    restaurant_id,
    item_name,
    item_category,
    base_price,
    case
        when base_price < 10 then 'Under 10'
        when base_price < 20 then '10 to 20'
        else '20 and over'
    end as price_band
from {{ ref('stg_menu_items') }}