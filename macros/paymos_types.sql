{% macro paymos_type_amount() -%}
    {{ return(adapter.dispatch('paymos_type_amount', 'dbt_paymos')()) }}
{%- endmacro %}

{% macro default__paymos_type_amount() -%}decimal(38, 18){%- endmacro %}

{% macro bigquery__paymos_type_amount() -%}bignumeric{%- endmacro %}

{% macro postgres__paymos_type_amount() -%}numeric(38, 18){%- endmacro %}


{% macro paymos_type_timestamp() -%}
    {{ return(adapter.dispatch('paymos_type_timestamp', 'dbt_paymos')()) }}
{%- endmacro %}

{% macro default__paymos_type_timestamp() -%}{{ dbt.type_timestamp() }}{%- endmacro %}

{% macro snowflake__paymos_type_timestamp() -%}timestamp_ntz{%- endmacro %}


{% macro paymos_from_unix_seconds(expr) -%}
    {{ return(adapter.dispatch('paymos_from_unix_seconds', 'dbt_paymos')(expr)) }}
{%- endmacro %}

{% macro default__paymos_from_unix_seconds(expr) -%}
    cast((to_timestamp(cast(({{ expr }}) as {{ dbt.type_bigint() }})) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro duckdb__paymos_from_unix_seconds(expr) -%}
    cast((to_timestamp(cast(({{ expr }}) as {{ dbt.type_bigint() }})) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro postgres__paymos_from_unix_seconds(expr) -%}
    cast((to_timestamp(cast(({{ expr }}) as double precision)) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro bigquery__paymos_from_unix_seconds(expr) -%}
    timestamp_seconds(cast(({{ expr }}) as int64))
{%- endmacro %}

{% macro snowflake__paymos_from_unix_seconds(expr) -%}
    to_timestamp_ntz(cast(({{ expr }}) as {{ dbt.type_bigint() }}), 0)
{%- endmacro %}

{% macro redshift__paymos_from_unix_seconds(expr) -%}
    (timestamp 'epoch' + cast(({{ expr }}) as {{ dbt.type_bigint() }}) * interval '1 second')
{%- endmacro %}

{% macro spark__paymos_from_unix_seconds(expr) -%}
    cast(timestamp_seconds(cast(({{ expr }}) as {{ dbt.type_bigint() }})) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro databricks__paymos_from_unix_seconds(expr) -%}
    cast(timestamp_seconds(cast(({{ expr }}) as {{ dbt.type_bigint() }})) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}


{% macro paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {{ return(adapter.dispatch('paymos_to_utc_timestamp', 'dbt_paymos')(expr, is_tz_aware)) }}
{%- endmacro %}

{% macro default__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {%- if is_tz_aware -%}
        cast((({{ expr }}) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- else -%}
        cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- endif -%}
{%- endmacro %}

{% macro duckdb__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {%- if is_tz_aware -%}
        cast((({{ expr }}) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- else -%}
        cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- endif -%}
{%- endmacro %}

{% macro postgres__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {%- if is_tz_aware -%}
        cast((({{ expr }}) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- else -%}
        cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- endif -%}
{%- endmacro %}

{% macro snowflake__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {%- if is_tz_aware -%}
        cast(convert_timezone('UTC', ({{ expr }})) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- else -%}
        cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- endif -%}
{%- endmacro %}

{% macro bigquery__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro redshift__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    {%- if is_tz_aware -%}
        cast((({{ expr }}) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- else -%}
        cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    {%- endif -%}
{%- endmacro %}

{% macro spark__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro databricks__paymos_to_utc_timestamp(expr, is_tz_aware=false) -%}
    cast(({{ expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}


{% macro paymos_parse_iso_timestamp_string(str_expr) -%}
    {{ return(adapter.dispatch('paymos_parse_iso_timestamp_string', 'dbt_paymos')(str_expr)) }}
{%- endmacro %}

{% macro default__paymos_parse_iso_timestamp_string(str_expr) -%}
    case
        when upper(right(({{ str_expr }}), 1)) = 'Z'
            or substr(({{ str_expr }}), 12) like '%+%'
            or substr(({{ str_expr }}), 12) like '%-%'
            then cast((({{ dbt.safe_cast(str_expr, 'timestamptz') }}) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
        else {{ dbt.safe_cast(str_expr, dbt_paymos.paymos_type_timestamp() | trim) }}
    end
{%- endmacro %}

{% macro duckdb__paymos_parse_iso_timestamp_string(str_expr) -%}
    case
        when upper(right(({{ str_expr }}), 1)) = 'Z'
            or substr(({{ str_expr }}), 12) like '%+%'
            or substr(({{ str_expr }}), 12) like '%-%'
            then cast((try_cast(({{ str_expr }}) as timestamptz) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
        else try_cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    end
{%- endmacro %}

{% macro postgres__paymos_parse_iso_timestamp_string(str_expr) -%}
    case
        when upper(right(({{ str_expr }}), 1)) = 'Z'
            or substr(({{ str_expr }}), 12) like '%+%'
            or substr(({{ str_expr }}), 12) like '%-%'
            then cast((cast(({{ str_expr }}) as timestamptz) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
        else cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    end
{%- endmacro %}

{% macro snowflake__paymos_parse_iso_timestamp_string(str_expr) -%}
    case
        when upper(right(({{ str_expr }}), 1)) = 'Z'
            or substr(({{ str_expr }}), 12) like '%+%'
            or substr(({{ str_expr }}), 12) like '%-%'
            then cast(convert_timezone('UTC', try_to_timestamp_tz(({{ str_expr }}))) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
        else try_to_timestamp_ntz(({{ str_expr }}))
    end
{%- endmacro %}

{% macro bigquery__paymos_parse_iso_timestamp_string(str_expr) -%}
    safe_cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro redshift__paymos_parse_iso_timestamp_string(str_expr) -%}
    case
        when upper(right(({{ str_expr }}), 1)) = 'Z'
            or substring(({{ str_expr }}), 12) like '%+%'
            or substring(({{ str_expr }}), 12) like '%-%'
            then cast((cast(({{ str_expr }}) as timestamptz) at time zone 'UTC') as {{ dbt_paymos.paymos_type_timestamp() | trim }})
        else cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
    end
{%- endmacro %}

{% macro spark__paymos_parse_iso_timestamp_string(str_expr) -%}
    cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}

{% macro databricks__paymos_parse_iso_timestamp_string(str_expr) -%}
    try_cast(({{ str_expr }}) as {{ dbt_paymos.paymos_type_timestamp() | trim }})
{%- endmacro %}


{% macro paymos_relation_columns_map(relation) -%}
    {%- set col_map = {} -%}
    {%- if execute -%}
        {%- set cols = adapter.get_columns_in_relation(relation) -%}
        {%- for col in cols -%}
            {%- do col_map.update({col.name | lower: col}) -%}
        {%- endfor -%}
    {%- endif -%}
    {{ return(col_map) }}
{%- endmacro %}


{% macro paymos_select_string(col_map, candidates) -%}
    {%- set exprs = [] -%}
    {%- for candidate in candidates -%}
        {%- set key = candidate | lower -%}
        {%- if key in col_map -%}
            {%- set qcol = adapter.quote(col_map[key].name) -%}
            {%- do exprs.append("nullif(trim(cast(" ~ qcol ~ " as " ~ dbt.type_string() ~ ")), '')") -%}
        {%- endif -%}
    {%- endfor -%}
    {%- if exprs | length == 0 -%}
        cast(null as {{ dbt.type_string() }})
    {%- elif exprs | length == 1 -%}
        {{ exprs[0] }}
    {%- else -%}
        coalesce({{ exprs | join(', ') }})
    {%- endif -%}
{%- endmacro %}


{% macro paymos_select_amount(col_map, candidates) -%}
    {%- set amount_type = dbt_paymos.paymos_type_amount() | trim -%}
    {%- set exprs = [] -%}
    {%- for candidate in candidates -%}
        {%- set key = candidate | lower -%}
        {%- if key in col_map -%}
            {%- set col = col_map[key] -%}
            {%- set qcol = adapter.quote(col.name) -%}
            {%- if col.is_number() or col.is_integer() -%}
                {%- do exprs.append("cast(" ~ qcol ~ " as " ~ amount_type ~ ")") -%}
            {%- else -%}
                {%- do exprs.append(dbt.safe_cast("nullif(trim(cast(" ~ qcol ~ " as " ~ dbt.type_string() ~ ")), '')", amount_type)) -%}
            {%- endif -%}
        {%- endif -%}
    {%- endfor -%}
    {%- if exprs | length == 0 -%}
        cast(null as {{ amount_type }})
    {%- elif exprs | length == 1 -%}
        {{ exprs[0] }}
    {%- else -%}
        coalesce({{ exprs | join(', ') }})
    {%- endif -%}
{%- endmacro %}


{% macro paymos_select_timestamp(col_map, candidates) -%}
    {%- set ts_type = dbt_paymos.paymos_type_timestamp() | trim -%}
    {%- set exprs = [] -%}
    {%- for candidate in candidates -%}
        {%- set key = candidate | lower -%}
        {%- if key in col_map -%}
            {%- set col = col_map[key] -%}
            {%- set qcol = adapter.quote(col.name) -%}
            {%- set dtype_lower = (col.data_type or '') | lower -%}
            {%- if col.is_integer() or col.is_number() -%}
                {%- do exprs.append(
                    "case when " ~ qcol ~ " is null then cast(null as " ~ ts_type ~ ") "
                    ~ "else " ~ dbt_paymos.paymos_from_unix_seconds(qcol) ~ " end"
                ) -%}
            {%- elif 'timestamp' in dtype_lower or 'date' in dtype_lower -%}
                {%- set is_tz_aware = (
                    'with time zone' in dtype_lower
                    or 'timestamptz' in dtype_lower
                    or 'timestamp_tz' in dtype_lower
                    or 'timestamp_ltz' in dtype_lower
                ) -%}
                {%- do exprs.append(dbt_paymos.paymos_to_utc_timestamp(qcol, is_tz_aware)) -%}
            {%- else -%}
                {%- set trimmed = "nullif(trim(cast(" ~ qcol ~ " as " ~ dbt.type_string() ~ ")), '')" -%}
                {%- set non_digits = "replace(replace(replace(replace(replace(replace(replace(replace(replace(replace("
                    ~ trimmed ~ ", '0', ''), '1', ''), '2', ''), '3', ''), '4', ''), '5', ''), '6', ''), '7', ''), '8', ''), '9', '')" -%}
                {%- set unix_digits_only = "case when " ~ trimmed ~ " is not null and length(" ~ non_digits ~ ") = 0 and length(" ~ trimmed ~ ") <= 11 then " ~ trimmed ~ " else cast(null as " ~ dbt.type_string() ~ ") end" -%}
                {%- do exprs.append(
                    "case when " ~ trimmed ~ " is null then cast(null as " ~ ts_type ~ ") "
                    ~ "when length(" ~ non_digits ~ ") = 0 and length(" ~ trimmed ~ ") <= 11 "
                    ~ "then " ~ dbt_paymos.paymos_from_unix_seconds(unix_digits_only) ~ " "
                    ~ "when length(" ~ non_digits ~ ") = 0 then cast(null as " ~ ts_type ~ ") "
                    ~ "else " ~ dbt_paymos.paymos_parse_iso_timestamp_string(trimmed) ~ " end"
                ) -%}
            {%- endif -%}
        {%- endif -%}
    {%- endfor -%}
    {%- if exprs | length == 0 -%}
        cast(null as {{ ts_type }})
    {%- elif exprs | length == 1 -%}
        {{ exprs[0] }}
    {%- else -%}
        coalesce({{ exprs | join(', ') }})
    {%- endif -%}
{%- endmacro %}


{% macro paymos_select_boolean(col_map, candidates) -%}
    {%- set bool_type = dbt.type_boolean() -%}
    {%- set exprs = [] -%}
    {%- for candidate in candidates -%}
        {%- set key = candidate | lower -%}
        {%- if key in col_map -%}
            {%- set col = col_map[key] -%}
            {%- set qcol = adapter.quote(col.name) -%}
            {%- set dtype_lower = (col.data_type or '') | lower -%}
            {%- if 'bool' in dtype_lower -%}
                {%- do exprs.append("cast(" ~ qcol ~ " as " ~ bool_type ~ ")") -%}
            {%- else -%}
                {%- do exprs.append(
                    "case when lower(trim(cast(" ~ qcol ~ " as " ~ dbt.type_string() ~ "))) in ('true', 't', '1', 'yes') then true "
                    ~ "when lower(trim(cast(" ~ qcol ~ " as " ~ dbt.type_string() ~ "))) in ('false', 'f', '0', 'no') then false "
                    ~ "else cast(null as " ~ bool_type ~ ") end"
                ) -%}
            {%- endif -%}
        {%- endif -%}
    {%- endfor -%}
    {%- if exprs | length == 0 -%}
        cast(null as {{ bool_type }})
    {%- elif exprs | length == 1 -%}
        {{ exprs[0] }}
    {%- else -%}
        coalesce({{ exprs | join(', ') }})
    {%- endif -%}
{%- endmacro %}
