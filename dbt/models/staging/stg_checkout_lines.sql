with kept_event as (
    select
        json_value(order_id) as order_id
        , cart_products
        , local_time
        , ip as ip_address
        , nullif(trim(user_id_db), '') as user_id
        , nullif(trim(email_address), '') as email_address
        , store_id
        , user_agent
        , time_stamp
    from {{ source('raw', 'summary') }}
    where collection = 'checkout_success'
        and json_value(order_id) is not null
    qualify row_number() over (
        partition by json_value(order_id)
        order by time_stamp desc, _id desc
    ) = 1
)

, cart_line as (
    select
        kept_event.order_id
        , offset + 1 as line_number
        , cast(line.product_id as string) as product_id
        , line.amount as quantity
        , nullif(replace(trim(line.price), ' ', ''), '') as price_text
        , nullif(trim(line.currency), '') as line_currency
        , kept_event.local_time
        , kept_event.ip_address
        , kept_event.user_id
        , kept_event.email_address
        , kept_event.store_id
        , kept_event.user_agent
        , kept_event.time_stamp
        , cast(
            format_date(
                '%Y%m%d'
                , date(timestamp_seconds(kept_event.time_stamp), 'UTC')
            ) as int64
        ) as date_key
        , case
            when kept_event.user_agent is null or trim(kept_event.user_agent) = '' then 'unknown'
            when regexp_contains(lower(kept_event.user_agent), r'ipad|tablet') then 'tablet'
            when regexp_contains(lower(kept_event.user_agent), r'android')
                and not regexp_contains(lower(kept_event.user_agent), r'mobile') then 'tablet'
            when regexp_contains(lower(kept_event.user_agent), r'mobile|iphone|android') then 'mobile'
            else 'desktop'
        end as device_type
    from kept_event
    cross join unnest(kept_event.cart_products) as line with offset as offset
)

, store_currency as (
    select
        store_id
        , any_value(line_currency) as store_currency_code
    from cart_line
    where line_currency is not null
    group by store_id
    having count(distinct line_currency) = 1
)

select
    cart_line.order_id
    , cart_line.line_number
    , cart_line.product_id
    , cart_line.quantity
    , {{ parse_sales_price('cart_line.price_text') }} as sales_price
    , coalesce(cart_line.line_currency, store_currency.store_currency_code) as currency_code
    , cart_line.local_time
    , cart_line.ip_address
    , cart_line.user_id
    , cart_line.email_address
    , cart_line.store_id
    , cart_line.time_stamp
    , cart_line.date_key
    , cart_line.device_type
    , coalesce(location.country_name, '') as country_name
    , coalesce(location.region_name, '') as region_name
    , coalesce(location.city_name, '') as city_name
from cart_line
left join store_currency
    on cart_line.store_id = store_currency.store_id
left join {{ ref('stg_ip_locations') }} as location
    on cart_line.ip_address = location.ip_address
