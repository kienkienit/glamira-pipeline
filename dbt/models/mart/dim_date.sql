with calendar as (
    select full_date
    from unnest(generate_date_array(date '2020-04-01', date '2020-06-30')) as full_date
)

select
    cast(format_date('%Y%m%d', full_date) as int64) as date_key
    , full_date
    , format_date('%A', full_date) as day_of_week
    , extract(dayofweek from full_date) in (1, 7) as is_weekend
    , extract(day from full_date) as day_of_month
    , extract(dayofyear from full_date) as day_of_year
    , extract(isoweek from full_date) as week_of_year
    , extract(month from full_date) as month
    , date_trunc(full_date, month) as year_month
    , extract(quarter from full_date) as quarter_number
    , extract(year from full_date) as year_number
    , {{ audit_columns() }}
from calendar
