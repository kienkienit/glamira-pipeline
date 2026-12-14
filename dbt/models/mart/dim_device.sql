select distinct
    farm_fingerprint(device_type) as device_key
    , device_type
    , {{ audit_columns() }}
from {{ ref('stg_checkout_lines') }}
