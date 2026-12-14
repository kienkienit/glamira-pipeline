with sold as (
    select distinct product_id
    from {{ ref('stg_checkout_lines') }}
    where product_id is not null
)

, catalog as (
    select
        product_id
        , product_name
        , category_name
        , product_description
    from {{ ref('stg_products') }}
)

, product as (
    select
        coalesce(catalog.product_id, sold.product_id) as product_id
        , catalog.product_name
        , catalog.category_name
        , catalog.product_description
    from sold
    full outer join catalog
        on sold.product_id = catalog.product_id
)

select
    farm_fingerprint(product_id) as product_key
    , product_id
    , product_name
    , category_name
    , product_description
    , {{ audit_columns() }}
from product
