select
    count(*) as row_count
    , count(distinct full_date) as distinct_dates
    , min(full_date) as first_date
    , max(full_date) as last_date
from {{ ref('dim_date') }}
having count(*) != 91
    or count(distinct full_date) != 91
    or min(full_date) != date '2020-04-01'
    or max(full_date) != date '2020-06-30'
