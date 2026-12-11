select
    customer_id,
    trim(first_name)             as first_name,
    trim(last_name)              as last_name,
    lower(trim(email))           as email,
    trim(phone)                  as phone,
    zip,                                     -- already STRING, keeps 02108
    trim(city)                   as city,
    upper(trim(state))           as state,
    initcap(trim(loyalty_tier))  as loyalty_tier,
    signup_date
from {{ source('final_project', 'fp_customers') }}