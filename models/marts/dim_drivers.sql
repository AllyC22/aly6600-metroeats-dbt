-- dim_driver: one row per delivery driver (SCD Type 1).

select
    row_number() over (order by driver_id) as driver_key,   -- surrogate key
    driver_id,                                            -- natural key
    driver_name,
    vehicle_type,
    region,
    hire_date,
    status
from {{ ref('stg_drivers') }}