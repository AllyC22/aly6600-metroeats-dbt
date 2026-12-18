# MetroEats Analytics Pipeline

An ELT pipeline and star schema were built for the food delivery platform MetroEats (a platform that connects customers, local restaurants and delivery riders). The raw order data is imported into BigQuery, cleaned and modelled using dbt, tested, and finally presented in the Tableau dashboard.

The project was built over four milestones: data profiling and a normalized 3NF design (Milestone 1), analytical SQL on the normalized tables (Milestone 2), a dimensional model built with dbt (Milestone 3), and the dashboard and documentation (Milestone 4).

## 1. Business problem

MetroEats wants to understand where its delivered revenue comes from and whether its loyalty programme changes customer behaviour. The pipeline answers three questions:

1. How does delivered net revenue change month by month?
2. Which restaurants earn the most within each cuisine?
3. Do higher loyalty tiers order more often or spend more per order?

## 2. Data sources

The source data is a raw export of five tables, loaded into the BigQuery dataset `final_project` in project `aly6600-data-1022` (location: multi-region US).

| Table | Grain | Rows | Key content |
|---|---|---|---|
| `fp_orders` | One row per item line on an order | 5,011 | Order date and hour, customer, restaurant, driver, item, quantity, price, discount, tip, status, payment method |
| `fp_customers` | One row per customer | 200 | Name, contact details, address, loyalty tier, signup date |
| `fp_restaurants` | One row per restaurant | 42 (including two duplicates) | Name, cuisine, address, commission rate, active flag |
| `fp_menu_items` | One row per menu item | 214 | Restaurant, item name, category, base price |
| `fp_drivers` | One row per driver | 30 | Name, vehicle type, region, hire date, status |

The export is deliberately imperfect. Profiling in Milestone 1 found these problems, which the staging layer handles:

- `order_status` was recorded with five different spellings. Staging standardizes it to `delivered` or `cancelled`.
- Some quantities were the invalid value 99. They are set to NULL and flagged with `is_quantity_valid`.
- Some discounts and tips were missing. Missing discounts are stored as 0 and flagged with `is_discount_recorded`. Missing tips stay NULL and are flagged with `is_tip_recorded`.
- Restaurants 41 and 42 were duplicates. They are removed in `dim_restaurants`.
- ZIP codes must be stored as STRING to keep leading zeros (for example 02108).
- Discount varies between lines of the same order in 1,002 orders, so discount must be kept at line level.

## 3. Dimensional model

The model follows Kimball's four steps.

1. **Business process:** customers placing food-delivery orders.
2. **Grain:** one row per item line on an order (`fct_order_lines`). Tip is recorded once per order, so a second fact table, `fct_orders`, stores order-level facts at one row per order.
3. **Dimensions:** customers, restaurants, menu items, drivers and date.
4. **Facts:** quantity, unit price, gross amount, discount amount, net amount and commission amount at line level; item line count, order net amount and tip at order level.

![Star schema ERD](star_schema_erd.png)

| Table | Type | Grain | Keys |
|---|---|---|---|
| `fct_order_lines` | Fact | One row per item line | (`order_id`, `line_number`); foreign keys to all five dimensions |
| `fct_orders` | Fact | One row per order | `order_id`; foreign keys to customers, restaurants, drivers and date |
| `dim_customers` | Dimension, SCD Type 2 | One row per customer version | `customer_key` (surrogate), `customer_id` (natural) |
| `dim_restaurants` | Dimension, SCD Type 1 | One row per restaurant | `restaurant_key`, `restaurant_id` |
| `dim_menu_items` | Dimension, SCD Type 1 | One row per menu item | `menu_item_key`, `item_id` |
| `dim_drivers` | Dimension, SCD Type 1 | One row per driver | `driver_key`, `driver_id` |
| `dim_date` | Dimension | One row per date | `date_key` (YYYYMMDD) |

`order_id` and `line_number` are degenerate dimensions: identifiers with no attributes of their own. `order_hour`, `payment_method` and `order_status` are low-cardinality attributes that are also stored in the fact tables for simplicity. The textbook design would move them into a junk dimension (see Limitations).

Compared to the 3NF design from the "Milestone 1" phase, the star schema "flattens" the postal code data, incorporating it into the "Customer" and "Restaurant" dimensions; it merges "Orders" and "Order Details" into a single fact table; it stores derived metrics such as `net_amount`; and it utilizes surrogate keys to preserve historical records. In Milestone 2, calculating revenue by cuisine and customer city requires four table joins, while in the star schema it only requires two.

## 4. Slowly changing dimensions

| Dimension | Type | Tracked attributes | Reason |
|---|---|---|---|
| `dim_customers` | Type 2 | `city`, `state`, `zip`, `loyalty_tier` | Revenue by city and by tier must stay with the value that was true when each order was placed. |
| `dim_restaurants` | Type 1 | none | Kept simple; changes overwrite. `commission_rate` is a known limitation. |
| `dim_menu_items` | Type 1 | none | Descriptive attributes only. |
| `dim_drivers` | Type 1 | none | Descriptive attributes only. |

Type 2 history comes from the dbt snapshot `snap_customers`, which tracks the four attributes above. `dim_customers` turns the snapshot into one row per customer version with `effective_date`, `expiration_date` (9999-12-31 for the current version) and `is_current` (`Y` or `N`). Each fact row joins to the customer version that was current on the order date.

**Tested example.** Customer 13, Sean Ortiz, was moved in the source from Boston, MA 02108 to Chicago, IL 60601, and `dbt snapshot` was run again. The snapshot closed the Boston version (expiring 2026-12-11) and inserted a current Chicago version. All of his orders were placed in 2024, so they still join to the Boston version, and revenue by city is unchanged.

## 5. dbt pipeline

The project runs in dbt Cloud against BigQuery and writes all models to the dataset `dbt_acai`.

| Layer | Models | Purpose |
|---|---|---|
| Sources | `final_project.fp_*` | Raw export |
| Staging | `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers`, `stg_orders` | Rename columns, cast types, standardize status, flag invalid values |
| Snapshot | `snap_customers` | Type 2 history for customers |
| Intermediate | `int_orders_lines` | Removes exact duplicate rows and assigns `line_number` within each order |
| Marts | `dim_customers`, `dim_restaurants`, `dim_menu_items`, `dim_drivers`, `dim_date`, `fct_order_lines`, `fct_orders` | Star schema served to the dashboard; `fct_order_lines` calculates gross, net and commission amounts, using `commission_rate` from `dim_restaurants` |

![dbt DAG](dbt_DAG.png)

## 6. Testing strategy

The project has 13 tests, and all pass. They cover four kinds of risk:

- **Keys:** `unique` and `not_null` on surrogate keys such as `restaurant_key`, which catches the duplicate restaurants found in Milestone 1.
- **Referential integrity:** `not_null` and `relationships` tests on fact foreign keys such as `customer_key` in `fct_order_lines`.
- **Accepted values:** `order_status` must be `delivered` or `cancelled`; `loyalty_tier` must be Bronze, Silver or Gold; `is_current` must be `Y` or `N`.
- **Business rules (singular tests):**
  - `assert_net_amount`: a valid order line can never have negative net revenue.
  - `assert_fct_order_lines_row_count`: `fct_order_lines` must have the same number of rows as `int_orders_lines`.

The row-count test was added after instructor feedback on Milestone 3. `fct_order_lines` joins to `dim_customers` with an inner join on the order date. If a line has no matching customer version, the inner join drops it, so the `not_null` and `relations` tests on `customer_key` can never fail, and the lost revenue would go unnoticed.

![dbt test results](dbt_test_results.png)

## 7. Dashboard

The dashboard is built in Tableau with a live connection to the `dbt_acai` dataset. It uses only the star schema: `fct_order_lines` related to the five dimensions on their surrogate keys, with many-to-one cardinality. All views count delivered orders with valid quantities only.

| View | Business question | Content |
|---|---|---|
| KPI | How much delivered net revenue did MetroEats earn? | Total delivered net revenue, January 2024 to January 2025: $82,621 |
| Monthly Revenue Trend | How did delivered net revenue change month by month? | Line chart of 13 months; peak in August 2024 ($7,692) |
| Top Restaurants by Cuisine | Which three restaurants earn the most within each cuisine? | Bar chart ranked with `RANK()` within each cuisine |
| Loyalty Tier Behaviour | Do higher loyalty tiers order more often or spend more? | Orders per customer and average order value by tier |

Two interactive filters, **Cuisine** (`dim_restaurants`) and **City** (`dim_customers`), apply to all four views. Because `dim_customers` is Type 2, the city filter counts each order under the city the customer lived in when the order was placed.

**Key insight.** The loyalty programme does not change behaviour. Gold customers place slightly fewer orders than Bronze customers (11.2 against 11.6 per customer), and average order value differs by only about $2 between tiers. The SQL analysis agrees: Gold customers wait longest between orders (32.8 days on average, against 30.1 for Bronze and 31.0 for Silver).

![Dashboard](metroeats_dashboard.png)

## 8. Assumptions and limitations

- **Junk dimension not built.** `order_hour`, `payment_method` and `order_status` are stored in the fact tables. A junk dimension (for example `dim_order_profile`) would be the better design.
- **Commission rate is Type 1.** If a restaurant's commission rate changed, past commission amounts would be recalculated at the new rate. Making it Type 2 would preserve history.
- **Snapshot history starts at the first run.** dbt sets `dbt_valid_from` to the time the snapshot runs, not the date a change happened in real life. `dim_customers` therefore sets the effective date of each customer's first version to 2024-01-01, so that it covers all historical orders, and later versions take effect from the snapshot run date.
- **Surrogate keys are positional.** `customer_key` is generated with `ROW_NUMBER()` ordered by `customer_id` and `dbt_valid_from`. When a new customer version is added, the keys of every later customer shift by one. Stable keys, such as a hash of `customer_id` and `dbt_valid_from`, would avoid this.
- **`dim_date` covers order dates only.** A full calendar table would also include days with no orders.
- **February 2025 is incomplete.** The data ends on 4 February 2025, so trend analysis stops at January 2025.
- **Invalid quantities are excluded.** Lines with the invalid quantity 99 have NULL amounts and are filtered out of revenue figures.
- **Orders before 2024-01-01 would be lost.** An order dated before 2024-01-01 would match no customer version and be dropped by the inner join in `fct_order_lines`; `assert_fct_order_lines_row_count` would catch this.

## 9. Setup

### Prerequisites

- A Google Cloud project with BigQuery enabled
- A dbt Cloud account, or dbt Core with the `dbt-bigquery` adapter
- A BigQuery service account with the BigQuery Data Editor and BigQuery Job User roles

### Steps

1. **Load the source data.** In BigQuery, create a dataset named `final_project` in the multi-region US location. Load each of the five CSV files as a table with **Auto detect off**, setting column types by hand. Make every ZIP code column STRING.
2. **Clone the repository.**
   ```
   git clone https://github.com/AllyC22/aly6600-metroeats-dbt.git
   ```
3. **Connect dbt.**
   - In **dbt Cloud**, create a project, connect it to this repository, and set up a BigQuery connection with your service account key. Set your development dataset to your own name (this project used `dbt_acai`).
   - In **dbt Core**, create a `profiles.yml` entry for BigQuery that points to your project and dataset.
   - Never commit the service account JSON key
4. **Update the project ID.** If your Google Cloud project is not `aly6600-data-1022`, change the `database:` value in the sources file in `models/staging` to your project ID.
5. **Build and test.**
   ```
   dbt build
   ```
   `dbt build` runs the snapshot, models and tests in DAG order. To run the steps separately, use `dbt snapshot`, then `dbt run`, then `dbt test`.
6. **Check the result.** All 13 tests should pass, and `dbt_acai` should contain the five dimensions and two fact tables.
7. **Connect Tableau.** In Tableau Desktop, connect to Google BigQuery, choose your project and the `dbt_acai` dataset, and relate `fct_order_lines` to each dimension on its surrogate key (`order_date_key` to `date_key` for the date dimension).
