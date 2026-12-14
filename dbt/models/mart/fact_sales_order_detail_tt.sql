select
    farm_fingerprint(
        concat(line.order_id, '|', cast(line.line_number as string))
    ) as sk_order_detail_key
    , line.order_id
    , line.line_number
    , line.local_time
    , line.ip_address
    , customer.customer_key
    , product.product_key
    , location.location_key
    , store.store_key
    , line.date_key
    , device.device_key
    , currency.currency_key
    , line.quantity
    , line.sales_price
    , line.quantity * line.sales_price as line_total
    , {{ audit_columns() }}
from {{ ref('stg_checkout_lines') }} as line
left join {{ ref('dim_customer') }} as customer
    on line.user_id = customer.user_id
left join {{ ref('dim_product') }} as product
    on line.product_id = product.product_id
left join {{ ref('dim_location') }} as location
    on line.country_name = location.country_name
    and line.region_name = location.region_name
    and line.city_name = location.city_name
left join {{ ref('dim_store') }} as store
    on line.store_id = store.store_id
left join {{ ref('dim_device') }} as device
    on line.device_type = device.device_type
left join {{ ref('dim_currency') }} as currency
    on line.currency_code = currency.currency_code
