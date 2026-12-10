-- Direct unit assertions for dbt_paymos classification, network normalization,
-- and UTC timestamp macros.

with currency_cases as (

    select 'USDT' as raw_code, 'stablecoin' as expected_class
    union all select 'USDC', 'stablecoin'
    union all select 'USD1', 'stablecoin'
    union all select 'DAI', 'stablecoin'
    union all select 'XAUT', 'gold_backed'
    union all select 'USD', 'fiat'
    union all select 'EUR', 'fiat'
    union all select 'GBP', 'fiat'
    union all select 'SAR', 'fiat'
    union all select 'TWD', 'fiat'
    union all select 'BTC', 'unknown'
    union all select 'ETH', 'unknown'
    union all select 'XYZ', 'unknown'
    union all select '', 'unknown'
    union all select cast(null as {{ dbt.type_string() }}), 'unknown'

),

network_cases as (

    select 'C-CHAIN' as raw_net, 'AVAX' as expected_net
    union all select 'AVALANCHE', 'AVAX'
    union all select 'TRON', 'TRC20'
    union all select 'ETH', 'ERC20'
    union all select 'ETHEREUM', 'ERC20'
    union all select 'BSC', 'BEP20'
    union all select 'MATIC', 'POLYGON'
    union all select 'ARB', 'ARBITRUM'
    union all select 'OP', 'OPTIMISM'
    union all select 'SOLANA', 'SOL'
    union all select 'NEAR', 'NEAR'
    union all select 'SUI', 'SUI'
    union all select 'PLASMA', 'PLASMA'

),

failures as (

    select 'classify_' || coalesce(raw_code, 'null') as check_name
    from currency_cases
    where ({{ dbt_paymos.paymos_classify_asset('raw_code') }}) != expected_class

    union all

    select 'network_' || raw_net as check_name
    from network_cases
    where ({{ dbt_paymos.paymos_normalize_network('raw_net') }}) != expected_net

    union all

    select 'utc_timestamptz_normalization' as check_name
    from (
        select {{ dbt_paymos.paymos_to_utc_timestamp("cast('2026-12-01 01:00:00+02' as timestamptz)", true) }} as ts_utc
    ) as t
    where ts_utc != cast('2026-11-30 23:00:00' as {{ dbt.type_timestamp() }})

    union all

    select 'utc_unix_seconds_conversion' as check_name
    from (
        select {{ dbt_paymos.paymos_from_unix_seconds('1796119200') }} as ts_utc
    ) as t
    where ts_utc != cast('2026-12-01 10:00:00' as {{ dbt.type_timestamp() }})

)

select * from failures
