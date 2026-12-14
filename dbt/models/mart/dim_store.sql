select distinct
    farm_fingerprint(store_id) as store_key
    , store_id
    , {{ audit_columns() }}
from {{ ref('stg_checkout_lines') }}
where store_id is not null
