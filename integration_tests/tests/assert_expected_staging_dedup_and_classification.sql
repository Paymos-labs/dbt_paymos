{{ config(enabled=var('paymos_invoices_identifier', 'invoices') == 'raw_paymos_invoices') }}

-- Verifies deduplication, network alias normalization (incl. C-CHAIN -> AVAX),
-- 18-decimal precision, XAUT gold_backed classification, fiat->crypto settlement
-- columns, paid_amount=0 fallback, UTC offset + string Unix epoch parsing,
-- unsupported currency -> unknown, and derived deposit fee_amount.

{% set amount_type = dbt_paymos.paymos_type_amount() | trim %}

with failures as (

    -- 1. Invoices deduplicated from 20 raw rows to exactly 19 unique invoices
    select 'invoice_dedup_count' as check_name
    from (select count(*) as cnt from {{ ref('stg_paymos__invoices') }}) as t
    where cnt != 19

    union all

    -- 2. inv_001 kept latest 'paid' row and normalized TRON -> TRC20
    select 'inv_001_dedup_and_tron_alias' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_001'
            and status = 'paid'
            and is_settled = true
            and is_test = false
            and network = 'TRC20'
            and is_deposit_only_network = false
            and asset_class = 'stablecoin'
            and is_stablecoin = true
            and is_gold_backed = false
    ) as t
    where cnt != 1

    union all

    -- 3. inv_003 mapped legacy 'overpaid' -> 'paid_over' and MATIC -> POLYGON
    select 'inv_003_overpaid_and_matic_alias' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_003'
            and status = 'paid_over'
            and is_settled = true
            and network = 'POLYGON'
            and paid_amount = cast('105.25' as {{ amount_type }})
            and settlement_amount = cast('105.25' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 4. inv_006 preserved exact 18-decimal DAI precision and ARB -> ARBITRUM
    select 'inv_006_dai_18_decimals_and_arb_alias' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_006'
            and currency = 'DAI'
            and asset_class = 'stablecoin'
            and network = 'ARBITRUM'
            and amount = cast('42.123456789012345678' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 5. inv_007 classified XAUT as gold_backed (never stablecoin) and ETH -> ERC20
    select 'inv_007_xaut_gold_backed_and_eth_alias' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_007'
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and is_gold_backed = true
            and is_stablecoin = false
            and network = 'ERC20'
    ) as t
    where cnt != 1

    union all

    -- 6. inv_015 fiat EUR invoice settled in 0.0385 XAUT keeps order EUR and settlement XAUT cleanly separated
    select 'inv_015_fiat_eur_settled_in_xaut' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_015'
            and currency = 'EUR'
            and asset_class = 'fiat'
            and amount = cast('100.00' as {{ amount_type }})
            and payment_currency = 'XAUT'
            and payment_asset_class = 'gold_backed'
            and settlement_currency = 'XAUT'
            and settlement_asset_class = 'gold_backed'
            and settlement_is_gold_backed = true
            and settlement_is_stablecoin = false
            and settlement_amount = cast('0.038500' as {{ amount_type }})
            and network = 'ERC20'
    ) as t
    where cnt != 1

    union all

    -- 7. inv_016 paid_amount=0 falls back to order amount=88.00 and C-CHAIN -> AVAX
    select 'inv_016_zero_paid_fallback_and_cchain' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_016'
            and currency = 'USDT'
            and network = 'AVAX'
            and is_deposit_only_network = false
            and settlement_amount = cast('88.00' as {{ amount_type }})
    ) as t
    where cnt != 1

    union all

    -- 8. inv_018 parses +02:00 offset to UTC previous day AND string Unix epoch '1796119500'
    select 'inv_018_utc_offset_and_string_unix_epoch' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where invoice_id = 'inv_018'
            and created_at = cast('2026-11-30 23:00:00' as {{ dbt.type_timestamp() }})
            and paid_at = cast('2026-12-01 10:05:00' as {{ dbt.type_timestamp() }})
    ) as t
    where cnt != 1

    union all

    -- 9. inv_019 unsupported symbol BTC classifies as 'unknown', NOT 'fiat';
    --    13-digit ('1796119500000') and 20-digit ('99999999999999999999') all-digit timestamp
    --    strings evaluate cleanly to NULL without overflowing or crashing
    select 'inv_019_unsupported_currency_and_digit_overflow_ts_null' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where (
            invoice_id = 'inv_019'
            and currency = 'BTC'
            and asset_class = 'unknown'
            and is_stablecoin = false
            and is_gold_backed = false
            and expires_at is null
        )
        or (
            invoice_id = 'inv_013'
            and expires_at is null
        )
    ) as t
    where cnt != 2

    union all

    -- 10. NEAR and SUI flagged as deposit-only; OP -> OPTIMISM; BSC -> BEP20; Sandbox inv_017 flagged is_test=true
    select 'network_aliases_deposit_only_and_sandbox' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__invoices') }}
        where (invoice_id = 'inv_008' and network = 'NEAR' and is_deposit_only_network = true)
            or (invoice_id = 'inv_009' and network = 'SUI' and is_deposit_only_network = true)
            or (invoice_id = 'inv_010' and network = 'OPTIMISM' and is_deposit_only_network = false)
            or (invoice_id = 'inv_011' and network = 'BEP20' and is_deposit_only_network = false)
            or (invoice_id = 'inv_012' and asset_class = 'fiat' and network is null and is_deposit_only_network = false)
            or (invoice_id = 'inv_013' and asset_class = 'fiat' and network is null and is_deposit_only_network = false)
            or (invoice_id = 'inv_017' and is_test = true)
    ) as t
    where cnt != 7

    {% if ((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    -- 11. Payment channels deduplicated from 6 raw rows to 5 (4 live + 1 test), keeping pch_004 = blocked
    select 'payment_channels_dedup' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__payment_channels') }}
    ) as t
    where cnt != 5

    union all

    select 'pch_004_latest_blocked_and_xaut' as check_name
    from (
        select count(*) as cnt
        from {{ ref('stg_paymos__payment_channels') }}
        where channel_id = 'pch_004'
            and status = 'blocked'
            and is_accepting_payments = false
            and currency = 'XAUT'
            and asset_class = 'gold_backed'
            and network = 'ERC20'
    ) as t
    where cnt != 1
    {% endif %}

    {% if ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    -- 12. Deposits deduplicated from 8 raw rows to 7, with 5 confirmed (4 live + 1 test)
    --     and pcd_test_1 derives fee_amount = gross - net = 7.77
    select 'deposits_dedup_and_derived_fee' as check_name
    from (
        select
            count(*) as total_cnt,
            sum(case when is_confirmed then 1 else 0 end) as confirmed_cnt,
            sum(case when deposit_id = 'pcd_test_1' and is_test = true and fee_amount = cast('7.77' as {{ amount_type }}) then 1 else 0 end) as derived_fee_ok
        from {{ ref('stg_paymos__payment_channel_deposits') }}
    ) as t
    where total_cnt != 7 or confirmed_cnt != 5 or derived_fee_ok != 1
    {% endif %}

)

select * from failures
