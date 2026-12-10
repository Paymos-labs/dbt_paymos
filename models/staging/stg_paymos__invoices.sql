{% set source_relation = source('paymos', 'invoices') %}
{% set col_map = paymos_relation_columns_map(source_relation) %}
{% set amount_type = paymos_type_amount() | trim %}

with raw_invoices as (

    select
        {{ paymos_select_string(col_map, ['invoice_id', 'id']) }} as invoice_id,
        {{ paymos_select_string(col_map, ['project_id']) }} as project_id,
        {{ paymos_select_string(col_map, ['external_order_id', 'order__external_id']) }} as external_order_id,
        {{ paymos_select_string(col_map, ['client_id', 'order__client_id']) }} as client_id,
        {{ paymos_select_string(col_map, ['status']) }} as raw_status,
        {{ paymos_select_boolean(col_map, ['is_final']) }} as raw_is_final,
        {{ paymos_select_boolean(col_map, ['is_test']) }} as raw_is_test,
        {{ paymos_select_string(col_map, ['currency', 'order__currency']) }} as raw_currency,
        {{ paymos_select_amount(col_map, ['amount', 'order__amount']) }} as amount,
        {{ paymos_select_string(col_map, ['payment_currency', 'payment__currency']) }} as raw_payment_currency,
        {{ paymos_select_amount(col_map, ['paid_amount', 'payment__paid']) }} as paid_amount,
        {{ paymos_select_string(col_map, ['network', 'payment__network', 'order__network']) }} as raw_network,
        {{ paymos_select_string(col_map, ['payment_address', 'payment__address']) }} as payment_address,
        {{ paymos_select_timestamp(col_map, ['created_at']) }} as created_at,
        {{ paymos_select_timestamp(col_map, ['updated_at']) }} as raw_updated_at,
        {{ paymos_select_timestamp(col_map, ['paid_at']) }} as raw_paid_at,
        {{ paymos_select_timestamp(col_map, ['completed_at']) }} as completed_at,
        {{ paymos_select_timestamp(col_map, ['paid_late_at']) }} as paid_late_at,
        {{ paymos_select_timestamp(col_map, ['expires_at']) }} as expires_at
    from {{ source_relation }}

),

normalized as (

    select
        invoice_id,
        project_id,
        external_order_id,
        client_id,
        case
            when lower(raw_status) = 'overpaid' then 'paid_over'
            else lower(raw_status)
        end as status,
        raw_is_final,
        case when raw_is_test = true then true else false end as is_test,
        upper(raw_currency) as currency,
        {{ paymos_classify_asset('raw_currency') }} as asset_class,
        amount,
        upper(raw_payment_currency) as payment_currency,
        {{ paymos_classify_asset('raw_payment_currency') }} as payment_asset_class,
        coalesce(upper(raw_payment_currency), upper(raw_currency)) as settlement_currency,
        {{ paymos_classify_asset('coalesce(raw_payment_currency, raw_currency)') }} as settlement_asset_class,
        paid_amount,
        {{ paymos_normalize_network('raw_network') }} as network,
        payment_address,
        created_at,
        coalesce(
            raw_updated_at,
            case
                when paid_late_at is not null
                    and (completed_at is null or paid_late_at >= completed_at)
                    then paid_late_at
                else completed_at
            end,
            created_at
        ) as updated_at,
        raw_paid_at,
        completed_at,
        paid_late_at,
        expires_at
    from raw_invoices
    where invoice_id is not null

),

deduplicated as (

    select
        invoice_id,
        project_id,
        external_order_id,
        client_id,
        status,
        case
            when raw_is_final = true then true
            when raw_is_final = false then false
            when status in ('paid', 'paid_over', 'underpaid', 'expired', 'cancelled') then true
            else false
        end as is_final,
        is_test,
        currency,
        asset_class,
        case when asset_class = 'stablecoin' then true else false end as is_stablecoin,
        case when asset_class = 'gold_backed' then true else false end as is_gold_backed,
        amount,
        payment_currency,
        payment_asset_class,
        paid_amount,
        settlement_currency,
        settlement_asset_class,
        case when settlement_asset_class = 'stablecoin' then true else false end as settlement_is_stablecoin,
        case when settlement_asset_class = 'gold_backed' then true else false end as settlement_is_gold_backed,
        case
            when status in ('paid', 'paid_over') then
                case
                    when payment_currency is not null and payment_currency != currency
                        then nullif(paid_amount, cast(0 as {{ amount_type }}))
                    else coalesce(nullif(paid_amount, cast(0 as {{ amount_type }})), amount)
                end
            else cast(null as {{ amount_type }})
        end as settlement_amount,
        network,
        {{ paymos_is_deposit_only_network('network') }} as is_deposit_only_network,
        payment_address,
        case when status in ('paid', 'paid_over') then true else false end as is_settled,
        created_at,
        updated_at,
        coalesce(
            raw_paid_at,
            case
                when status in ('paid', 'paid_over') then completed_at
                else cast(null as {{ paymos_type_timestamp() | trim }})
            end
        ) as paid_at,
        completed_at,
        paid_late_at,
        expires_at,
        row_number() over (
            partition by invoice_id
            order by
                case when updated_at is null then 1 else 0 end asc,
                updated_at desc,
                case when paid_late_at is null then 1 else 0 end asc,
                paid_late_at desc,
                case when completed_at is null then 1 else 0 end asc,
                completed_at desc,
                case when created_at is null then 1 else 0 end asc,
                created_at desc,
                case
                    when status in ('paid', 'paid_over', 'underpaid', 'expired', 'cancelled') then 1
                    else 0
                end desc,
                status desc
        ) as _dedup_row_num
    from normalized

)

select
    invoice_id,
    project_id,
    external_order_id,
    client_id,
    status,
    is_final,
    is_test,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    amount,
    payment_currency,
    payment_asset_class,
    paid_amount,
    settlement_currency,
    settlement_asset_class,
    settlement_is_stablecoin,
    settlement_is_gold_backed,
    settlement_amount,
    network,
    is_deposit_only_network,
    payment_address,
    is_settled,
    created_at,
    updated_at,
    paid_at,
    completed_at,
    paid_late_at,
    expires_at
from deduplicated
where _dedup_row_num = 1
