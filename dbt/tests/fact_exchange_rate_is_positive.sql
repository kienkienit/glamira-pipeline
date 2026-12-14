select
    sk_exchange_rate_key
    , exchange_rate_usd
from {{ ref('fact_exchange_rate_pd') }}
where exchange_rate_usd is null
    or exchange_rate_usd <= 0
