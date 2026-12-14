select
    farm_fingerprint(
        concat(
            cast(currency.currency_key as string)
            , '|'
            , cast(calendar.date_key as string)
        )
    ) as sk_exchange_rate_key
    , currency.currency_key
    , calendar.date_key as exchange_date_key
    , rate.exchange_rate_usd
    , {{ audit_columns() }}
from {{ ref('exchange_rates') }} as rate
inner join {{ ref('dim_currency') }} as currency
    on rate.currency_code = currency.currency_code
inner join {{ ref('dim_date') }} as calendar
    on rate.rate_date = calendar.full_date
