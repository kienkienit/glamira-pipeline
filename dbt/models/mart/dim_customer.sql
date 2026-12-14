with latest_user as (
    select
        user_id
        , email_address
    from {{ ref('stg_checkout_lines') }}
    where user_id is not null
    qualify row_number() over (
        partition by user_id
        order by time_stamp desc, order_id desc, line_number desc
    ) = 1
)

select
    farm_fingerprint(user_id) as customer_key
    , user_id
    , email_address
    , {{ audit_columns() }}
from latest_user
