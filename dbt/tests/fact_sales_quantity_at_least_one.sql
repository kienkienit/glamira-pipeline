select
    order_id
    , line_number
    , quantity
from {{ ref('fact_sales_order_detail_tt') }}
where quantity is null
    or quantity < 1
