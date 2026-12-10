{{ config(
    enabled=(
        var('paymos_invoices_identifier', 'invoices') == 'raw_paymos_invoices'
        and (((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes']))
        and (((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']))
    )
) }}

-- Verifies exact expected aggregates in paymos__channel_deposits_summary,
-- including LEFT JOIN preservation of zero-deposit channel pch_002,
-- Sandbox is_test isolation/filtering, derived fee_amount, and exclusion of
-- unconfirmed / reorged deposits.

{% set amount_type = dbt_paymos.paymos_type_amount() | trim %}

with failures as (

    {% if ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    -- 4 live channels + 1 sandbox channel = 5 rows
    select 'channel_summary_row_count_with_test' as check_name
    from (select count(*) as cnt from {{ ref('paymos__channel_deposits_summary') }}) as t
    where cnt != 5

    union all

    -- Sandbox channel pch_test_1 shows derived fee = 7.77
    select 'pch_test_1_sandbox_and_derived_fee' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where channel_id = 'pch_test_1'
            and is_test = true
            and confirmed_deposit_count = 1
            and total_confirmed_amount = cast('777.00' as {{ amount_type }})
            and total_confirmed_fee_amount = cast('7.77' as {{ amount_type }})
            and total_confirmed_net_amount = cast('769.23' as {{ amount_type }})
    ) as t
    where cnt != 1
    {% else %}
    -- Strictly 4 live channels and ZERO is_test=true rows when paymos_include_test_data=false
    select 'channel_summary_row_count_live_only' as check_name
    from (
        select
            count(*) as cnt,
            sum(case when is_test then 1 else 0 end) as test_cnt
        from {{ ref('paymos__channel_deposits_summary') }}
    ) as t
    where cnt != 4 or test_cnt != 0
    {% endif %}

    union all

    -- pch_001: 2 confirmed live deposits (50 + 150 = 200), unconfirmed 999 & reorged 500 excluded
    select 'pch_001_confirmed_only' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where channel_id = 'pch_001'
            and is_test = false
            and currency = 'USDT'
            and asset_class = 'stablecoin'
            and network = 'TRC20'
            and confirmed_deposit_count = 2
            and total_confirmed_amount = cast('200.00' as {{ amount_type }})
            and total_confirmed_fee_amount = cast('2.00' as {{ amount_type }})
            and total_confirmed_net_amount = cast('198.00' as {{ amount_type }})
            and first_deposit_at = cast('2026-12-01 11:02:00' as {{ dbt.type_timestamp() }})
            and last_deposit_at = cast('2026-12-02 14:03:00' as {{ dbt.type_timestamp() }})
    ) as t
    where cnt != 1

    union all

    -- pch_002: zero-deposit channel MUST appear with 0 count, 0 volume, NULL timestamps
    select 'pch_002_zero_deposit_channel' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where channel_id = 'pch_002'
            and is_test = false
            and currency = 'USDC'
            and network = 'BASE'
            and confirmed_deposit_count = 0
            and total_confirmed_amount = cast('0' as {{ amount_type }})
            and total_confirmed_fee_amount = cast('0' as {{ amount_type }})
            and total_confirmed_net_amount = cast('0' as {{ amount_type }})
            and first_deposit_at is null
            and last_deposit_at is null
    ) as t
    where cnt != 1

    union all

    -- pch_003: deposit-only NEAR channel with 1 confirmed USDC deposit (120.00)
    select 'pch_003_near_deposit_only' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where channel_id = 'pch_003'
            and is_test = false
            and currency = 'USDC'
            and network = 'NEAR'
            and is_deposit_only_network = true
            and confirmed_deposit_count = 1
            and total_confirmed_amount = cast('120.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- pch_004: blocked channel still retains historical confirmed XAUT (gold_backed) deposit
    select 'pch_004_xaut_gold_backed' as check_name
    from (
        select count(*) as cnt
        from {{ ref('paymos__channel_deposits_summary') }}
        where channel_id = 'pch_004'
            and is_test = false
            and channel_status = 'blocked'
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and is_gold_backed = true
            and is_stablecoin = false
            and network = 'ERC20'
            and confirmed_deposit_count = 1
            and total_confirmed_amount = cast('0.50' as {{ amount_type }})
    ) as t
    where cnt != 1

)

select * from failures
