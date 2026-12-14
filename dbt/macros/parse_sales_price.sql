{% macro parse_sales_price(price_column) -%}
{%- set cleaned = "replace(replace(replace(trim(" ~ price_column ~ "), ' ', ''), chr(39), ''), chr(1643), '.')" -%}
cast(
    case
        when nullif({{ cleaned }}, '') is null then null
        when strpos({{ cleaned }}, '.') > 0
            and strpos({{ cleaned }}, ',') > 0
            and strpos({{ cleaned }}, '.') > strpos({{ cleaned }}, ',')
            then replace({{ cleaned }}, ',', '')
        when strpos({{ cleaned }}, '.') > 0
            and strpos({{ cleaned }}, ',') > 0
            then replace(replace({{ cleaned }}, '.', ''), ',', '.')
        when strpos({{ cleaned }}, '.') > 0
            and length({{ cleaned }}) - strpos({{ cleaned }}, '.') = 2
            then {{ cleaned }}
        when strpos({{ cleaned }}, ',') > 0
            and length({{ cleaned }}) - strpos({{ cleaned }}, ',') = 2
            then replace({{ cleaned }}, ',', '.')
        when strpos({{ cleaned }}, '.') > 0
            then replace({{ cleaned }}, '.', '')
        when strpos({{ cleaned }}, ',') > 0
            then replace({{ cleaned }}, ',', '')
        else {{ cleaned }}
    end
    as numeric
)
{%- endmacro %}
