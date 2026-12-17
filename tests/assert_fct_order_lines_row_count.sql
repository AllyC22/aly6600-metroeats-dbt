with fact as (
    select count(*) as n from {{ ref('fct_order_lines') }}
),
source as (
    select count(*) as n from {{ ref('int_orders_lines') }}
)
select fact.n as fact_rows, source.n as source_rows
from fact
cross join source
where fact.n != source.n