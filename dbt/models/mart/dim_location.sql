with place as (
    select distinct
        country_name
        , region_name
        , city_name
    from {{ ref('stg_checkout_lines') }}
)

select
    farm_fingerprint(concat(country_name, '|', region_name, '|', city_name)) as location_key
    , country_name
    , region_name
    , city_name
    , {{ audit_columns() }}
from place
