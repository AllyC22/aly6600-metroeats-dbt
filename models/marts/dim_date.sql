-- dim_date: one row per calendar day on which orders were placed.
-- Built from the order dates in stg_orders, so it covers the full order
-- period (2024-01-01 to 2025-02-04).
-- date_key uses the YYYYMMDD format, for example 20240101.
with order_dates as (

    select distinct order_date as full_date
    from {{ ref('stg_orders') }}

)

select
    cast(format_date('%Y%m%d', full_date) as int64)  as date_key,   -- surrogate key
    full_date,
    extract(year from full_date)                     as year,
    extract(quarter from full_date)                  as quarter,
    extract(month from full_date)                    as month_number,
    format_date('%B', full_date)                     as month_name,  -- e.g. January
    format_date('%A', full_date)                     as day_name,    -- e.g. Monday
    extract(dayofweek from full_date) in (1, 7)      as is_weekend   -- 1 = Sunday, 7 = Saturday
from order_dates