-- snap_customers: SCD Type 2 history of customers.
-- The check strategy compares the columns listed in check_cols on every
-- `dbt snapshot` run. When one of them changes, dbt closes the old row
-- (dbt_valid_to is filled in) and inserts a new current row.
-- City, state, zip and loyalty_tier are tracked because revenue by city and
-- by tier must stay with the value that was true when each order was placed.
{% snapshot snap_customers %}

    {{
        config(
            unique_key="customer_id",
            strategy="check",
            check_cols=["city", "state", "zip", "loyalty_tier"],
        )
    }}

    select *
    from {{ ref("stg_customers") }}

{% endsnapshot %}
