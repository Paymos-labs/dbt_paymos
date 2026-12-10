{{ config(enabled=((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])) }}

{% set source_relation = source('paymos', 'payment_channel_deposits') %}
{% set col_map = paymos_relation_columns_map(source_relation) %}
{% set amount_type = paymos_type_amount() | trim %}

with raw_deposits as (

    select
        {{ paymos_select_string(col_map, ['id', 'deposit_id']) }} as deposit_id,
        {{ paymos_select_string(col_map, ['payment_channel_id', 'channel_id']) }} as channel_id,
        {{ paymos_select_string(col_map, ['project_id']) }} as project_id,
        {{ paymos_select_string(col_map, ['payment_channel_external_id']) }} as payment_channel_external_id,
        {{ paymos_select_string(col_map, ['tx_hash']) }} as tx_hash,
        {{ paymos_select_string(col_map, ['transfer_id']) }} as transfer_id,
        {{ paymos_select_string(col_map, ['status']) }} as raw_status,
        {{ paymos_select_boolean(col_map, ['is_final']) }} as raw_is_final,
        {{ paymos_select_boolean(col_map, ['is_test']) }} as raw_is_test,
        {{ paymos_select_string(col_map, ['currency']) }} as raw_currency,
        {{ paymos_select_string(col_map, ['network']) }} as raw_network,
        {{ paymos_select_amount(col_map, ['gross', 'gross_amount', 'amount']) }} as raw_gross_amount,
        {{ paymos_select_amount(col_map, ['fee', 'fee_amount']) }} as raw_fee_amount,
        {{ paymos_select_amount(col_map, ['net', 'net_amount']) }} as raw_net_amount,
        {{ paymos_select_amount(col_map, ['applied_fee_percent']) }} as applied_fee_percent,
        {{ paymos_select_amount(col_map, ['customer_fee_percent']) }} as customer_fee_percent,
        {{ paymos_select_string(col_map, ['source_address']) }} as source_address,
        {{ paymos_select_string(col_map, ['destination_address']) }} as destination_address,
        {{ paymos_select_string(col_map, ['explorer_url']) }} as explorer_url,
        {{ paymos_select_timestamp(col_map, ['created_at']) }} as created_at,
        {{ paymos_select_timestamp(col_map, ['updated_at']) }} as raw_updated_at,
        {{ paymos_select_timestamp(col_map, ['confirmed_at']) }} as confirmed_at
    from {{ source_relation }}

),

normalized as (

    select
        deposit_id,
        channel_id,
        project_id,
        payment_channel_external_id,
        tx_hash,
        transfer_id,
        lower(raw_status) as status,
        case
            when raw_is_final = true then true
            when raw_is_final = false then false
            when lower(raw_status) = 'confirmed' then true
            else false
        end as is_final,
        case when raw_is_test = true then true else false end as is_test,
        upper(raw_currency) as currency,
        {{ paymos_classify_asset('raw_currency') }} as asset_class,
        {{ paymos_normalize_network('raw_network') }} as network,
        raw_gross_amount as gross_amount,
        coalesce(
            raw_fee_amount,
            case
                when raw_gross_amount is not null
                    and raw_net_amount is not null
                    and raw_gross_amount >= raw_net_amount
                    then raw_gross_amount - raw_net_amount
                else cast(null as {{ amount_type }})
            end
        ) as fee_amount,
        coalesce(
            raw_net_amount,
            case
                when raw_gross_amount is not null
                    then raw_gross_amount - coalesce(raw_fee_amount, cast(0 as {{ amount_type }}))
                else cast(null as {{ amount_type }})
            end
        ) as net_amount,
        coalesce(raw_gross_amount, raw_net_amount) as amount,
        applied_fee_percent,
        customer_fee_percent,
        source_address,
        destination_address,
        explorer_url,
        created_at,
        coalesce(raw_updated_at, confirmed_at, created_at) as updated_at,
        confirmed_at
    from raw_deposits
    where deposit_id is not null

),

deduplicated as (

    select
        deposit_id,
        channel_id,
        project_id,
        payment_channel_external_id,
        tx_hash,
        transfer_id,
        status,
        is_final,
        is_test,
        currency,
        asset_class,
        case when asset_class = 'stablecoin' then true else false end as is_stablecoin,
        case when asset_class = 'gold_backed' then true else false end as is_gold_backed,
        network,
        {{ paymos_is_deposit_only_network('network') }} as is_deposit_only_network,
        gross_amount,
        fee_amount,
        net_amount,
        amount,
        applied_fee_percent,
        customer_fee_percent,
        source_address,
        destination_address,
        explorer_url,
        created_at,
        updated_at,
        confirmed_at,
        case
            when status = 'confirmed' and confirmed_at is not null then true
            else false
        end as is_confirmed,
        row_number() over (
            partition by deposit_id
            order by
                case when updated_at is null then 1 else 0 end asc,
                updated_at desc,
                case when confirmed_at is null then 1 else 0 end asc,
                confirmed_at desc,
                case when created_at is null then 1 else 0 end asc,
                created_at desc,
                case when status = 'confirmed' then 1 else 0 end desc,
                status desc
        ) as _dedup_row_num
    from normalized

)

select
    deposit_id,
    channel_id,
    project_id,
    payment_channel_external_id,
    tx_hash,
    transfer_id,
    status,
    is_final,
    is_test,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    network,
    is_deposit_only_network,
    gross_amount,
    fee_amount,
    net_amount,
    amount,
    applied_fee_percent,
    customer_fee_percent,
    source_address,
    destination_address,
    explorer_url,
    created_at,
    updated_at,
    confirmed_at,
    is_confirmed
from deduplicated
where _dedup_row_num = 1
