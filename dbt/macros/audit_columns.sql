{% macro audit_columns() -%}
false as is_deleted
, current_timestamp() as inserted_date
, session_user() as inserted_user
, current_timestamp() as updated_date
, session_user() as updated_user
{%- endmacro %}
