{{ config(enabled=var('paymos_invoices_identifier', 'invoices') == 'raw_paymos_invoices') }}

-- Verifies exact expected aggregates in paymos__invoice_metrics_daily,
-- including is_test isolation, paymos_include_test_data filtering,
-- order-currency preservation for fiat->crypto invoices, and UTC date truncation.

{% set amount_type = dbt_paymos.paymos_type_amount() | trim %}

with failures as (

    {% if ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    -- 15 live slices + 1 sandbox slice = 16 rows
    select 'invoice_metrics_row_count_with_test' as check_name
    from (select count(*) as cnt from {{ ref('paymos__invoice_metrics_daily') }}) as t
    where cnt != 16

    union all

    -- Sandbox 500 USDT on 2026-12-01 TRC20 stays isolated in is_test=true slice
    select 'sandbox_usdt_trc20_isolated' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-01'
            and is_test = true
            and currency = 'USDT'
            and network = 'TRC20'
            and total_invoice_count = 1
            and settled_amount = cast('500.00' as {{ amount_type }})
    ) as t
    where cnt != 1
    {% else %}
    -- Strictly 15 live slices and ZERO is_test=true rows when paymos_include_test_data=false
    select 'invoice_metrics_row_count_live_only' as check_name
    from (
        select
            count(*) as cnt,
            sum(case when is_test then 1 else 0 end) as test_cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
    ) as t
    where cnt != 15 or test_cnt != 0
    {% endif %}

    union all

    -- 2026-12-01 LIVE USDT TRC20: 3 total (2 paid + 1 expired), gross=350.50, settled=300.50, rate=2/3
    -- Sandbox inv_017 (500.00) MUST NOT contaminate this slice!
    select 'usdt_trc20_dec01_live_metrics' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-01'
            and project_id = 'prj_main'
            and is_test = false
            and currency = 'USDT'
            and asset_class = 'stablecoin'
            and network = 'TRC20'
            and total_invoice_count = 3
            and settled_invoice_count = 2
            and paid_invoice_count = 2
            and overpaid_invoice_count = 0
            and expired_invoice_count = 1
            and gross_requested_amount = cast('350.50' as {{ amount_type }})
            and settled_amount = cast('300.50' as {{ amount_type }})
            and abs(settlement_rate - (2.0 / 3.0)) < 0.0001
    ) as t
    where cnt != 1

    union all

    -- 2026-12-01 USDC POLYGON: 2 overpaid invoices (MATIC + POLYGON), gross=150.00, settled=156.25
    select 'usdc_polygon_dec01_overpaid_metrics' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-01'
            and is_test = false
            and currency = 'USDC'
            and network = 'POLYGON'
            and total_invoice_count = 2
            and settled_invoice_count = 2
            and overpaid_invoice_count = 2
            and gross_requested_amount = cast('150.00' as {{ amount_type }})
            and settled_amount = cast('156.25' as {{ amount_type }})
            and settlement_rate = 1.0
    ) as t
    where cnt != 1

    union all

    -- 2026-12-02 EUR ERC20 (inv_015 settled in 0.0385 XAUT): order-currency settled_amount stays 100.00 EUR
    select 'eur_erc20_dec02_order_currency_preserved' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-02'
            and is_test = false
            and currency = 'EUR'
            and asset_class = 'fiat'
            and network = 'ERC20'
            and total_invoice_count = 1
            and settled_invoice_count = 1
            and gross_requested_amount = cast('100.00' as {{ amount_type }})
            and settled_amount = cast('100.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 2026-11-30 USDC BASE (inv_018 created 2026-12-01T01:00:00+02:00 -> UTC 2026-11-30)
    select 'usdc_base_nov30_utc_rollup' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-11-30'
            and is_test = false
            and currency = 'USDC'
            and network = 'BASE'
            and settled_amount = cast('25.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 2026-12-02 USDT AVAX (inv_016 C-CHAIN -> AVAX, paid_amount=0 fallback -> 88.00)
    select 'usdt_avax_dec02_zero_paid_fallback' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-02'
            and is_test = false
            and currency = 'USDT'
            and network = 'AVAX'
            and settled_amount = cast('88.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 2026-12-02 unsettled slices + BTC unknown asset_class
    select 'dec02_unsettled_and_unknown_slices' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__invoice_metrics_daily') }}
        where metric_date = date '2026-12-02'
            and is_test = false
            and (
                (currency = 'USDT' and network = 'OPTIMISM' and underpaid_invoice_count = 1 and settled_amount = 0)
                or (currency = 'USDT' and network = 'BEP20' and open_invoice_count = 1 and settled_amount = 0)
                or (currency = 'USD' and asset_class = 'fiat' and network is null and expired_invoice_count = 1 and settled_amount = 0)
                or (currency = 'EUR' and asset_class = 'fiat' and network is null and cancelled_invoice_count = 1 and settled_amount = 0)
                or (currency = 'BTC' and asset_class = 'unknown' and network is null and cancelled_invoice_count = 1 and settled_amount = 0)
            )
    ) as t
    where cnt != 5

)

select * from failures
