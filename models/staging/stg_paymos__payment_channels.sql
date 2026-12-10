{{ config(enabled=((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])) }}

{% set source_relation = source('paymos', 'payment_channels') %}
{% set col_map = paymos_relation_columns_map(source_relation) %}

with raw_channels as (

    select
        {{ paymos_select_string(col_map, ['id', 'channel_id', 'payment_channel_id']) }} as channel_id,
        {{ paymos_select_string(col_map, ['project_id']) }} as project_id,
        {{ paymos_select_string(col_map, ['external_id']) }} as external_id,
        {{ paymos_select_string(col_map, ['status']) }} as raw_status,
        {{ paymos_select_boolean(col_map, ['is_accepting_payments']) }} as raw_is_accepting_payments,
        {{ paymos_select_boolean(col_map, ['is_fully_provisioned']) }} as is_fully_provisioned,
        {{ paymos_select_boolean(col_map, ['is_test']) }} as raw_is_test,
        {{ paymos_select_amount(col_map, ['applied_fee_percent']) }} as applied_fee_percent,
        {{ paymos_select_amount(col_map, ['customer_fee_percent']) }} as customer_fee_percent,
        {{ paymos_select_string(col_map, ['currency']) }} as raw_currency,
        {{ paymos_select_string(col_map, ['network']) }} as raw_network,
        {{ paymos_select_timestamp(col_map, ['created_at']) }} as created_at,
        {{ paymos_select_timestamp(col_map, ['updated_at']) }} as raw_updated_at
    from {{ source_relation }}

),

normalized as (

    select
        channel_id,
        project_id,
        external_id,
        lower(raw_status) as status,
        case
            when raw_is_accepting_payments = true then true
            when raw_is_accepting_payments = false then false
            when lower(raw_status) = 'active' then true
            else false
        end as is_accepting_payments,
        is_fully_provisioned,
        case when raw_is_test = true then true else false end as is_test,
        applied_fee_percent,
        customer_fee_percent,
        upper(raw_currency) as currency,
        {{ paymos_classify_asset('raw_currency') }} as asset_class,
        {{ paymos_normalize_network('raw_network') }} as network,
        created_at,
        coalesce(raw_updated_at, created_at) as updated_at
    from raw_channels
    where channel_id is not null

),

deduplicated as (

    select
        channel_id,
        project_id,
        external_id,
        status,
        is_accepting_payments,
        is_fully_provisioned,
        is_test,
        applied_fee_percent,
        customer_fee_percent,
        currency,
        asset_class,
        case when asset_class = 'stablecoin' then true else false end as is_stablecoin,
        case when asset_class = 'gold_backed' then true else false end as is_gold_backed,
        network,
        {{ paymos_is_deposit_only_network('network') }} as is_deposit_only_network,
        created_at,
        updated_at,
        row_number() over (
            partition by channel_id
            order by
                case when updated_at is null then 1 else 0 end asc,
                updated_at desc,
                case when created_at is null then 1 else 0 end asc,
                created_at desc,
                status desc
        ) as _dedup_row_num
    from normalized

)

select
    channel_id,
    project_id,
    external_id,
    status,
    is_accepting_payments,
    is_fully_provisioned,
    is_test,
    applied_fee_percent,
    customer_fee_percent,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    network,
    is_deposit_only_network,
    created_at,
    updated_at
from deduplicated
where _dedup_row_num = 1
