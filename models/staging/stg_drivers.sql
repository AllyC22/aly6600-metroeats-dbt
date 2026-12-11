select
    driver_id,
    trim(driver_name)       as driver_name,
    initcap(trim(vehicle_type)) as vehicle_type,
    initcap(trim(region))   as region,
    hire_date,
    initcap(trim(status))   as status
from {{ source('final_project', 'fp_drivers') }}