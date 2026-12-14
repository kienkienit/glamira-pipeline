select
    product_id
    , product_name
    , category as category_name
    , description as product_description
from {{ source('raw', 'products') }}
where product_id is not null
