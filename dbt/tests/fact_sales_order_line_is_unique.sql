select
    order_id
    , line_number
from {{ ref('fact_sales_order_detail_tt') }}
group by
    order_id
    , line_number
having count(*) > 1
