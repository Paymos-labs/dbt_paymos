{{ config(enabled=var('paymos_invoices_identifier', 'invoices') == 'raw_dlt_invoices') }}

-- Verifies seamless compatibility with raw Paymos Merchant API / dlt-paymos / tap-paymos
-- wire schemas (invoice_id without id, Unix epoch integer timestamps, paid_late_at
-- dedup tie-break without updated_at, payment_channels without top-level currency/network,
-- and payment_channel_deposits with payment_channel_id + gross/fee/net).

{% set amount_type = dbt_paymos.paymos_type_amount() | trim %}

with failures as (

    -- 4 raw rows deduplicate to 3 invoices, keeping inv_dlt_3's paid_late_at update (1796202600 -> 2026-12-02 09:10:00)
    select 'dlt_invoices_dedup_count' as check_name
    from (select count(*) as cnt from {{ ref('stg_paymos__invoices') }}) as t
    where cnt != 3

    union all

    select 'dlt_invoices_unix_ts_paid_late_and_classification' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where (
            invoice_id = 'inv_dlt_1'
            and currency = 'USDT'
            and asset_class = 'stablecoin'
            and created_at = cast('2026-12-01 10:00:00' as {{ dbt.type_timestamp() }})
            and paid_at = cast('2026-12-01 10:05:00' as {{ dbt.type_timestamp() }})
        )
        or (
            invoice_id = 'inv_dlt_2'
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and is_gold_backed = true
            and is_stablecoin = false
            and status = 'paid_over'
        )
        or (
            invoice_id = 'inv_dlt_3'
            and currency = 'USD'
            and asset_class = 'fiat'
            and created_at = cast('2026-12-02 08:00:00' as {{ dbt.type_timestamp() }})
            and paid_at is null
            and paid_late_at = cast('2026-12-02 09:10:00' as {{ dbt.type_timestamp() }})
            and updated_at = cast('2026-12-02 09:10:00' as {{ dbt.type_timestamp() }})
        )
    ) as t
    where cnt != 3

    {% if (((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])) and (((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])) %}
    union all

    -- Multi-asset channel pch_dlt_1 separates USDT/TRC20 and XAUT/ERC20 without mixing assets,
    -- while zero-deposit channel pch_dlt_2 appears with 0 count and 0 volume
    select 'dlt_channel_summary_multi_rail_and_zero_deposit' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where (
            channel_id = 'pch_dlt_1'
            and currency = 'USDT'
            and asset_class = 'stablecoin'
            and network = 'TRC20'
            and confirmed_deposit_count = 1
            and total_confirmed_amount = cast('250.00' as {{ amount_type }})
            and total_confirmed_fee_amount = cast('2.50' as {{ amount_type }})
            and total_confirmed_net_amount = cast('247.50' as {{ amount_type }})
        )
        or (
            channel_id = 'pch_dlt_1'
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and network = 'ERC20'
            and confirmed_deposit_count = 1
            and total_confirmed_amount = cast('0.75' as {{ amount_type }})
        )
        or (
            channel_id = 'pch_dlt_2'
            and currency is null
            and asset_class = 'unknown'
            and confirmed_deposit_count = 0
            and total_confirmed_amount = cast('0' as {{ amount_type }})
            and first_deposit_at is null
        )
    ) as t
    where cnt != 3
    {% endif %}

    union all

    -- Unified treasury flow produces 4 daily slices with deposits enabled, or 2 invoices-only when disabled
    select 'dlt_treasury_flow_count' as check_name
    from (select count(*) as cnt from {{ ref('paymos__treasury_flow_daily') }}) as t
    {% if (var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'] %}
    where cnt != 4
    {% else %}
    where cnt != 2
    {% endif %}

)

select * from failures
