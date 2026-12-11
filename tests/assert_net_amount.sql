-- Business rule: a valid order line can never have negative net revenue.
-- Net revenue = unit_price * quantity - discount. If a discount were larger
-- than the line value, revenue and commission would be understated.
-- The test returns the lines that break the rule, so it passes when no rows return.
select
    order_id,
    line_number,
    gross_amount,
    discount_amount,
    net_amount
from {{ ref('fct_order_lines') }}
where is_quantity_valid
  and net_amount < 0