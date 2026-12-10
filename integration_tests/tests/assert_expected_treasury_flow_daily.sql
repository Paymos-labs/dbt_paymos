{{ config(enabled=var('paymos_invoices_identifier', 'invoices') == 'raw_paymos_invoices') }}

-- Verifies exact expected unified incoming treasury flow in paymos__treasury_flow_daily
-- across deposit feature-flag modes, Sandbox is_test isolation/filtering, and fiat->crypto
-- settlement booking (100 EUR settled in 0.0385 XAUT booked strictly under XAUT gold_backed).

{% set amount_type = dbt_paymos.paymos_type_amount() | trim %}
{% set deposits_on = ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']) %}
{% set include_test = ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}

with failures as (

    {% if deposits_on and include_test %}
    -- 10 live invoice + 1 test invoice + 4 live deposit + 1 test deposit = 16 rows
    select 'treasury_flow_rows_all_on' as check_name
    from (select count(*) as cnt from {{ ref('paymos__treasury_flow_daily') }}) as t
    where cnt != 16
    {% elif (not deposits_on) and include_test %}
    -- 10 live invoice + 1 test invoice = 11 rows
    select 'treasury_flow_rows_no_deposits' as check_name
    from (
        select
            count(*) as cnt,
            sum(case when flow_source = 'payment_channel_deposit' then 1 else 0 end) as dep_cnt
        from {{ ref('paymos__treasury_flow_daily') }}
    ) as t
    where cnt != 11 or dep_cnt != 0
    {% elif deposits_on and (not include_test) %}
    -- 10 live invoice + 4 live deposit = 14 rows, ZERO is_test=true rows
    select 'treasury_flow_rows_live_only' as check_name
    from (
        select
            count(*) as cnt,
            sum(case when is_test then 1 else 0 end) as test_cnt
        from {{ ref('paymos__treasury_flow_daily') }}
    ) as t
    where cnt != 14 or test_cnt != 0
    {% else %}
    -- 10 live invoice rows only
    select 'treasury_flow_rows_live_invoices_only' as check_name
    from (
        select
            count(*) as cnt,
            sum(case when is_test then 1 else 0 end) as test_cnt,
            sum(case when flow_source = 'payment_channel_deposit' then 1 else 0 end) as dep_cnt
        from {{ ref('paymos__treasury_flow_daily') }}
    ) as t
    where cnt != 10 or test_cnt != 0 or dep_cnt != 0
    {% endif %}

    union all

    -- inv_015 (100 EUR invoice settled in 0.0385 XAUT) MUST be booked under XAUT (gold_backed), NEVER EUR
    select 'fiat_eur_invoice_booked_as_xaut_gold_backed' as check_name
    from (
        select
            sum(case when flow_date = date '2026-12-02' and is_test = false and flow_source = 'invoice' and currency = 'XAUT' and asset_class = 'gold_backed' and total_amount = cast('0.038500' as {{ amount_type }}) then 1 else 0 end) as xaut_ok,
            sum(case when currency = 'EUR' then 1 else 0 end) as eur_leak_cnt
        from {{ ref('paymos__treasury_flow_daily') }}
    ) as t
    where xaut_ok != 1 or eur_leak_cnt != 0

    union all

    -- Live 2026-12-01 USDT TRC20 invoice flow is strictly 300.50 (sandbox 500.00 isolated!)
    select 'invoice_flow_live_usdt_trc20_isolated' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-01'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'USDT'
            and network = 'TRC20'
            and payment_count = 2
            and total_amount = cast('300.50' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- Settled USDC POLYGON invoices use paid_amount (105.25 + 51.00 = 156.25)
    select 'invoice_flow_usdc_polygon_paid_amount' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-01'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'USDC'
            and network = 'POLYGON'
            and payment_count = 2
            and total_amount = cast('156.25' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- inv_018 paid_at='1796119500' (string Unix epoch -> 2026-12-01) booked on flow_date 2026-12-01
    select 'invoice_flow_string_unix_epoch_date' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-01'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'USDC'
            and network = 'BASE'
            and payment_count = 1
            and total_amount = cast('25.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- inv_016 paid_amount=0 falls back to 88.00 on AVAX (normalized from C-CHAIN)
    select 'invoice_flow_zero_paid_fallback_avax' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-02'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'USDT'
            and network = 'AVAX'
            and payment_count = 1
            and total_amount = cast('88.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- inv_008 created Dec 1, paid Dec 2 -> appears on flow_date 2026-12-02 (NEAR deposit-only)
    select 'invoice_flow_uses_settlement_date' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-02'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'USDT'
            and network = 'NEAR'
            and is_deposit_only_network = true
            and payment_count = 1
            and total_amount = cast('30.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 18-decimal DAI flow preserved verbatim
    select 'invoice_flow_dai_18_decimals' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-01'
            and is_test = false
            and flow_source = 'invoice'
            and currency = 'DAI'
            and network = 'ARBITRUM'
            and total_amount = cast('42.123456789012345678' as {{ amount_type }})
    ) as t
    where cnt != 1

    {% if deposits_on %}
    union all

    -- Confirmed live XAUT deposit on 2026-12-02 appears as gold_backed payment_channel_deposit
    select 'deposit_flow_xaut_dec02' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__treasury_flow_daily') }}
        where flow_date = date '2026-12-02'
            and is_test = false
            and flow_source = 'payment_channel_deposit'
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and is_gold_backed = true
            and is_stablecoin = false
            and network = 'ERC20'
            and payment_count = 1
            and total_amount = cast('0.50' as {{ amount_type }})
    ) as t
    where cnt != 1
    {% endif %}

)

select * from failures
