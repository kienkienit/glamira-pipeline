select
    ip as ip_address
    , country_name
    , region_name
    , city_name
from {{ source('raw', 'ip_locations') }}
where ip is not null
