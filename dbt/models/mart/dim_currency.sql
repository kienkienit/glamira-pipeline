with currency as (
    select distinct currency_code
    from {{ ref('stg_checkout_lines') }}
    where currency_code is not null
)

select
    farm_fingerprint(currency_code) as currency_key
    , currency_code
    , case currency_code
        when '€' then 'Euro'
        when '£' then 'Pound sterling'
        when 'CHF' then 'Swiss franc'
        when 'AU $' then 'Australian dollar'
        when 'CAD $' then 'Canadian dollar'
        when 'Kč' then 'Czech koruna'
        when 'Ft' then 'Hungarian forint'
        when 'zł' then 'Polish zloty'
        when 'MXN $' then 'Mexican peso'
        when 'SGD $' then 'Singapore dollar'
        when 'CLP' then 'Chilean peso'
        when 'лв.' then 'Bulgarian lev'
        when 'kn' then 'Croatian kuna'
        when 'NZD $' then 'New Zealand dollar'
        when '₺' then 'Turkish lira'
        when 'COP $' then 'Colombian peso'
        when '₱' then 'Philippine peso'
        when 'PEN S/.' then 'Peruvian sol'
        when ' din.' then 'Serbian dinar'
        when '₫' then 'Vietnamese dong'
        when 'HKD $' then 'Hong Kong dollar'
        when 'Lei' then 'Romanian leu'
        when 'GTQ Q' then 'Guatemalan quetzal'
        when 'USD $' then 'US dollar'
        when 'CRC ₡' then 'Costa Rican colon'
        when '₹' then 'Indian rupee'
        when 'UYU' then 'Uruguayan peso'
        when 'DOP $' then 'Dominican peso'
        when '₲' then 'Paraguayan guarani'
        when 'BOB Bs' then 'Bolivian boliviano'
        when 'د.ك.‏' then 'Kuwaiti dinar'
        when 'R$' then 'Brazilian real'
        else null
    end as currency_name
    , {{ audit_columns() }}
from currency
