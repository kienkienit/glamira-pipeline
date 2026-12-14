select
    order_id
    , line_number
    , quantity
    , sales_price
    , line_total
from {{ ref('fact_sales_order_detail_tt') }}
where (sales_price is null and line_total is not null)
    or (sales_price is not null and line_total is null)
    or (
        sales_price is not null
        and line_total != cast(quantity as numeric) * sales_price
    )
