-- dim_customer: one row per version of each customer (SCD Type 2).
-- Built from snap_customers, so a change in city, state, zip or loyalty_tier
-- creates a new row instead of overwriting the old one.

with snapshot_rows as (

    select
        *,
        row_number() over (
            partition by customer_id
            order by dbt_valid_from
        ) as version_number
    from {{ ref('snap_customers') }}

)

select
    row_number() over (order by customer_id, dbt_valid_from) as customer_key,   -- surrogate key
    customer_id,                                                              -- natural key
    first_name,
    last_name,
    email,
    phone,
    city,
    state,
    zip,
    loyalty_tier,
    signup_date,
    case
        when version_number = 1 then date '2024-01-01'
        else date(dbt_valid_from)
    end                                                  as effective_date,
    coalesce(date(dbt_valid_to), date '9999-12-31')      as expiration_date,
    case when dbt_valid_to is null then 'Y' else 'N' end as is_current
from snapshot_rows