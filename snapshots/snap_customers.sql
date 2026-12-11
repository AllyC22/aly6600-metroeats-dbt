-- snap_customers: SCD Type 2 history of customers.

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
