# Glamira sales model

Design for Project 7, updated after review. No dbt transformation is built from this document yet.

Source dataset: `raw` in BigQuery project `glamira-analytics-513516`, region `asia-southeast1`.

The sales fact is built only from `raw.summary` where `collection = 'checkout_success'`. `raw.products` describes the product. `raw.ip_locations` describes the place. Orders run from 1 April 2020 through 4 June 2020. `dim_date` runs through 30 June 2020 so the exchange-rate snapshot can use the same dates.

A fact name ends with the fact type.

| Suffix | Type | Table in this model |
| --- | --- | --- |
| `_tt` | Transaction. One row per event. Rows are inserted and not updated later. | `fact_sales_order_detail_tt` |
| `_pd` | Periodic snapshot. One row per subject per period. | `fact_exchange_rate_pd` |
| `_acc` | Accumulating snapshot. One row per process, updated when each milestone happens. | None. A checkout is one event, not a sequence of milestones. |

## Grain

`fact_sales_order_detail_tt` has one stored row for one cart line on one successful order.

A checkout event stores the lines in `cart_products`. `line_number` is the position of the item in that array, starting at 1.

The business key is `order_id` + `product_id`, as suggested in review. It is not hashed. The storage key is a separate column, `sk_order_detail_key`, hashed from `order_id` and `line_number`. The same product can appear twice on one order at two prices, so the business key is not unique. On the latest event, 226 pairs are repeated, covering 468 lines, and 71 of those pairs have two prices. Order `720248396` has product `90736` at 339 and at 275. Those two lines stay two rows, with two storage keys.

`order_id` on `checkout_success` is always a JSON number. It is stored as text. There are 26,079 checkout events and 26,031 distinct order ids. Thirty order ids appear on more than one event, and the later event can change the cart, the price, and the device. The model keeps the latest event for each `order_id` (`time_stamp`, then `_id`). That leaves 26,031 orders and 35,004 fact rows.

## Star schema

| Question | Table | One row is |
| --- | --- | --- |
| Who | `mart.dim_customer` | One logged-in user |
| What | `mart.dim_product` | One product id, from the catalog or from a sold line |
| Where | `mart.dim_location` | One country, region, and city combination |
| Where | `mart.dim_store` | One Glamira store id |
| When | `mart.dim_date` | One calendar date |
| How | `mart.dim_device` | One device class: mobile, desktop, tablet, or unknown |
| Money | `mart.dim_currency` | One currency symbol seen on a checkout line |

`mart.fact_sales_order_detail_tt` holds the measures. `mart.fact_exchange_rate_pd` is a separate periodic snapshot, one row per currency per day.

## Audit columns

Every table below includes these columns. They record the pipeline run, not a person on the website.

| Column | Type | Role |
| --- | --- | --- |
| `is_deleted` | BOOL | False for a current row |
| `inserted_date` | TIMESTAMP | When the row was loaded |
| `inserted_user` | STRING | Account that loaded the row |
| `updated_date` | TIMESTAMP | When the row was last loaded |
| `updated_user` | STRING | Account that last loaded the row |

## Fact: mart.fact_sales_order_detail_tt

Transaction fact. Rows are appended for a checkout. They are not updated as an order moves through later stages.

| Column | Type | Role |
| --- | --- | --- |
| `sk_order_detail_key` | INT64 | Primary key, for storage only. See Primary keys |
| `order_id` | STRING | Degenerate dimension. Part of the business key. Also one input of the storage key, together with `line_number` |
| `line_number` | INT64 | Calculated. Position in `cart_products`, starting at 1. See Calculated columns |
| `local_time` | STRING | Degenerate dimension. Local clock text from the event |
| `ip_address` | STRING | Degenerate dimension. Used to find the location. Masked at the end of the project |
| `customer_key` | INT64 | Foreign key to `dim_customer`. Null when the checkout has no `user_id_db` |
| `product_key` | INT64 | Foreign key to `dim_product` |
| `location_key` | INT64 | Foreign key to `dim_location` |
| `store_key` | INT64 | Foreign key to `dim_store` |
| `date_key` | INT64 | Foreign key to `dim_date`, shape `YYYYMMDD` |
| `device_key` | INT64 | Foreign key to `dim_device` |
| `currency_key` | INT64 | Foreign key to `dim_currency`. Null when the line and the store have no symbol |
| `quantity` | INT64 | `cart_products.amount`. Observed range is 1 to 9999 |
| `sales_price` | DECIMAL(18,2) | Calculated from `cart_products.price`. See Calculated columns |
| `line_total` | DECIMAL(18,2) | Calculated. `quantity * sales_price` |

`sk_order_detail_key` is the only primary key. `order_id` and `product_id` remain the business key and are not hashed into that column. `product_id` is reached through `product_key`.

`line_total` stays in the original currency. A revenue total has to be grouped by currency. The source symbols are `€`, `£`, `kr`, `$`, and others. `kr` and `$` do not identify one ISO code.

`is_paypal` is not a column. That flag exists on `add_to_cart_action`, not on `checkout_success`.

## Fact: mart.fact_exchange_rate_pd

Periodic snapshot. One row per currency per calendar day from 1 April 2020 through 30 June 2020.

| Column | Type | Role |
| --- | --- | --- |
| `sk_exchange_rate_key` | INT64 | Primary key, for storage only. See Primary keys |
| `currency_key` | INT64 | Foreign key to `dim_currency` |
| `exchange_date_key` | INT64 | Foreign key to `dim_date` |
| `exchange_rate_usd` | DECIMAL(18,6) | US dollars for 1 unit of the currency on that date |

The checkout source has no exchange rates. This table needs a rate file for those dates. `exchange_rate_usd` is how many US dollars one unit of that currency buys on that date. `line_total` on the sales fact stays in the original currency. A comparable total is `line_total * exchange_rate_usd`.

## Dimensions

### mart.dim_customer

A customer is a logged-in user. The natural key is `user_id_db`. `device_id` is a browser id, so it is not a column here. `user_id_db` and `email_address` are empty on 9,198 of 26,079 checkout events. Those guest checkouts keep a null `customer_key`.

| Column | Type | Role |
| --- | --- | --- |
| `customer_key` | INT64 | Primary key. See Primary keys |
| `user_id` | STRING | Natural key |
| `email_address` | STRING | Address from the event. Masked at the end of the project, not hashed in this model |

### mart.dim_product

The catalog has 18,658 products, and 4,666 of them have no category. 6,768 checkout lines use a `product_id` that is not in the catalog. Those ids still get a dimension row, with a null name, so the fact can keep the sale. A null name is enough to see that the id was not crawled.

| Column | Type | Role |
| --- | --- | --- |
| `product_key` | INT64 | Primary key. See Primary keys |
| `product_id` | STRING | Natural key. The cart stores this id as an integer; it is cast to text |
| `product_name` | STRING | Catalog name. Null when the id was not crawled |
| `category_name` | STRING | Catalog category |
| `product_description` | STRING | Catalog description |

The crawled catalog price is one configuration and has no currency, so it is not a sales measure and is not a column here.

### mart.dim_location

The location comes from `raw.ip_locations` through the event IP. Many IP addresses share one place. The IP is stored on the fact, not in this table. The grain is country, region, and city. An unknown combination is one row for checkouts whose lookup has no country.

| Column | Type | Role |
| --- | --- | --- |
| `location_key` | INT64 | Primary key. See Primary keys |
| `country_name` | STRING | Country |
| `region_name` | STRING | Region, state, or province |
| `city_name` | STRING | City |

### mart.dim_store

The source has `store_id` only. It has no store name.

| Column | Type | Role |
| --- | --- | --- |
| `store_key` | INT64 | Primary key. See Primary keys |
| `store_id` | STRING | Natural key |

Currency is not a column here. It is `dim_currency`, because the line currency is a property of the sale. Store `51` has checkout lines with a blank currency symbol.

### mart.dim_currency

One row per currency symbol found on a checkout line. The symbol is kept as `currency_code`. It is not converted to an ISO code in this model.

| Column | Type | Role |
| --- | --- | --- |
| `currency_key` | INT64 | Primary key. See Primary keys |
| `currency_code` | STRING | Natural key. The symbol from the line, such as `€` or `£` |
| `currency_name` | STRING | Calculated from the symbol. See Calculated columns |

### mart.dim_date

One row per calendar date from 1 April 2020 through 30 June 2020, including dates with no order. Every column is calculated from that date. `date_key` is the integer `YYYYMMDD`, not a timestamp. The same table serves orders and exchange rates, so the date column is `full_date`, not `order_date`. The formulas are in Calculated columns.

| Column | Type | Role |
| --- | --- | --- |
| `date_key` | INT64 | Primary key. See Primary keys |
| `full_date` | DATE | Calendar date |
| `day_of_week` | STRING | English weekday name |
| `is_weekend` | BOOL | True for Saturday and Sunday |
| `day_of_month` | INT64 | Day inside the month, 1–31 |
| `day_of_year` | INT64 | Day inside the year, 1–366 |
| `week_of_year` | INT64 | Week number |
| `month` | INT64 | Month number, 1–12 |
| `year_month` | DATE | First day of that month |
| `quarter_number` | INT64 | Quarter, 1–4 |
| `year_number` | INT64 | Year |

### mart.dim_device

This is the “how”. The raw `user_agent` is not stored. It is reduced to one class. There is one row per class, not one row per browser id.

| Column | Type | Role |
| --- | --- | --- |
| `device_key` | INT64 | Primary key. See Primary keys |
| `device_type` | STRING | Calculated from `user_agent`. See Calculated columns |

## Calculated columns

A column in this section is not stored under that name in `raw`. These columns are copied and only renamed: `ip` to `ip_address`, `local_time` unchanged, `cart_products.amount` to `quantity`, `user_id_db` to `user_id`, `email_address` unchanged, `store_id` unchanged, catalog name, category, and description to `product_name`, `category_name`, and `product_description`, and `ip_locations` country, region, and city to the same names on `dim_location`.

The sales fact keeps one `checkout_success` event per `order_id`: the greatest `time_stamp`, then the greatest `_id`. `line_number` and the measures below use that event's `cart_products` array, in stored order.

Primary keys are calculated in Primary keys.

### fact_sales_order_detail_tt

`line_number` is 1 plus the 0-based position of the element in `cart_products`. The first element is 1. Raw has no line number.

`order_id` is the JSON number rendered as a plain decimal string, with no scientific notation and no trailing decimal. `product_id` for the line is `cart_products.product_id` cast to text.

`sales_price` parses `cart_products.price`.

1. A null or blank price stays null.
2. Spaces are removed. An apostrophe used as a thousands separator is removed, so `1'621.00` becomes `1621.00`. The Arabic decimal separator `٫` is replaced with `.`, so `61٫00` becomes `61.00`.
3. When both `.` and `,` appear, the rightmost of the two is the decimal mark. The other is removed.
4. When only one appears and exactly two digits follow it, that character is the decimal mark.
5. When only one appears and the tail is not two digits, that character is removed.
6. A comma used as the decimal mark is replaced with `.`.
7. The result is `DECIMAL(18,2)`.

`750,00` becomes `750.00`. `76.00` stays `76.00`. `1.274,00` becomes `1274.00`. `1,395.00` becomes `1395.00`.

`line_total` is `quantity * sales_price` in the original currency. A null price makes a null total.

`date_key` is the `YYYYMMDD` integer of the UTC date of `time_stamp` on the kept event. `TIMESTAMP_SECONDS(time_stamp)` is read in UTC.

Each foreign key is the primary key of the dimension row with the same natural value. `customer_key` is null when `user_id` is null or blank. The currency symbol is `cart_products.currency` when that value is not blank. A blank line uses the one non-blank symbol of its `store_id`. Store `51` has none, so `currency_key` stays null.

### fact_exchange_rate_pd

`exchange_rate_usd` is not calculated from checkout data. It is loaded from `seeds/exchange_rates.csv`: US dollars for 1 unit of that currency on that date, stored as `DECIMAL(18,6)`. The figures are European Central Bank reference rates. A day with no published rate reuses the previous published rate. `USD $` is `1`.

### dim_date

The table is generated as one row for every date from 1 April 2020 through 30 June 2020.

| Column | Calculation |
| --- | --- |
| `full_date` | That calendar date |
| `date_key` | `YYYYMMDD`, so 1 April 2020 is `20200401` |
| `day_of_week` | English name of the weekday |
| `is_weekend` | True when the day is Saturday or Sunday |
| `day_of_month` | Day number inside the month |
| `day_of_year` | Day number inside the year |
| `week_of_year` | ISO week number |
| `month` | Month number, 1–12 |
| `year_month` | The first day of that month |
| `quarter_number` | Quarter number, 1–4 |
| `year_number` | The year |

### dim_device

`device_type` is derived from `user_agent`. The raw string is not stored. Checks run in this order, without case sensitivity:

1. A null or blank agent is `unknown`.
2. An agent containing `ipad` or `tablet` is `tablet`.
3. An agent containing `android` and not `mobile` is `tablet`.
4. An agent containing `mobile`, `iphone`, or `android` is `mobile`.
5. Any other agent is `desktop`.

### dim_currency

`currency_code` is the exact symbol string from the cart line, after the blank-line rule above. `currency_name` comes from a fixed map of that exact string to one English currency name. The map leaves `kr` and `$` null, because each stands for more than one currency. A symbol that already names one currency, such as `AU $` or `CHF`, receives that one name.

### dim_location

Names are copied from `ip_locations`. When the lookup has no country, one generated row is used: `country_name`, `region_name`, and `city_name` are empty strings. That row is the unknown place.

### Audit columns

`is_deleted` is false on load. `inserted_date` is the load timestamp in UTC, and `inserted_user` is the account that runs the load. On the first load, `updated_date` and `updated_user` equal the insert values. A later load of the same primary key changes only `updated_date` and `updated_user`.

## Primary keys

Every primary key is one `INT64` column. A fact key is named `sk_<name>_key` and exists for storage. A dimension key is named `<name>_key`. Where the key is a hash, the input is one string passed to `FARM_FINGERPRINT`. Several fields are joined with `|` first, so the boundary between fields stays fixed. `date_key` is not a hash.

| Table | Primary key | How it is created |
| --- | --- | --- |
| `fact_sales_order_detail_tt` | `sk_order_detail_key` | `FARM_FINGERPRINT(CONCAT(order_id, '\|', CAST(line_number AS STRING)))`. `order_id` is text. The business key `order_id` + `product_id` is not an input. |
| `fact_exchange_rate_pd` | `sk_exchange_rate_key` | `FARM_FINGERPRINT(CONCAT(CAST(currency_key AS STRING), '\|', CAST(exchange_date_key AS STRING)))`. One currency and one date. |
| `dim_customer` | `customer_key` | `FARM_FINGERPRINT(user_id)`. `user_id` is `user_id_db` as text. A checkout with no `user_id` has no customer row, and `customer_key` on the fact is null. |
| `dim_product` | `product_key` | `FARM_FINGERPRINT(product_id)`. A cart integer is cast to text first. |
| `dim_location` | `location_key` | `FARM_FINGERPRINT(CONCAT(country_name, '\|', region_name, '\|', city_name))`. A null name becomes an empty string before the hash. One unknown place is one row. |
| `dim_store` | `store_key` | `FARM_FINGERPRINT(store_id)`, with `store_id` as text. |
| `dim_currency` | `currency_key` | `FARM_FINGERPRINT(currency_code)`. `currency_code` is the symbol. A blank symbol does not create a row. |
| `dim_date` | `date_key` | The integer `YYYYMMDD` of `full_date`. 1 April 2020 is `20200401`. |
| `dim_device` | `device_key` | `FARM_FINGERPRINT(device_type)`. `device_type` is `mobile`, `desktop`, `tablet`, or `unknown`. |

## Keys and layers

| Dataset | Contents | Materialization |
| --- | --- | --- |
| `staging` | One cleaned view per raw source | view |
| `mart` | The dimensions and both facts | table |

`raw` stays the source layer loaded by Project 6.

## Personal data

Email and IP stay in the mart until the masking step at the end of the project. They are not hashed in this model.

| Field | Where it is stored |
| --- | --- |
| `email_address` | `dim_customer` |
| `ip_address` | `fact_sales_order_detail_tt` |
| `user_id` | `dim_customer` |

Masking uses a BigQuery policy tag or a masking rule on those two columns before a dashboard reads them.

## Tests to add after acceptance

- `sk_order_detail_key` is unique and not null.
- `order_id` and `line_number` are not null, and the pair is unique.
- `order_id` and `product_id` are not null. The pair is not unique.
- Every non-null fact key matches a row in its dimension.
- `quantity` is at least 1.
- `line_total` equals `quantity * sales_price`.
- `dim_date` has one row per day from 1 April 2020 through 30 June 2020.

## Open points

Keeping the latest checkout event per `order_id` drops the earlier cart when the same order id is sent again. Thirty order ids are affected.

`order_id` + `product_id` repeats on 226 pairs in the latest cart. Those lines stay separate, so a report grouped only by that pair has to decide how to treat two prices.

`fact_exchange_rate_pd` has no source inside the checkout data. The seed covers the symbols that map to one European Central Bank currency. `$`, `kr`, and `￥` are omitted because each stands for more than one currency. Symbols the ECB does not publish, such as `₫` and `CLP`, are omitted too.
