
select
    item_id,
    restaurant_id,
    trim(item_name)                 as item_name,
    initcap(trim(item_category))    as item_category,
    base_price
from {{ source('final_project', 'fp_menu_items') }}