-- Asserts that XAUT (gold-backed asset) is NEVER classified as 'stablecoin'
-- and ALWAYS carries asset_class = 'gold_backed', is_stablecoin = false,
-- and is_gold_backed = true (never NULL) across all enabled Paymos models.

with violations as (

    select
        'stg_paymos__invoices_order' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('stg_paymos__invoices') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )

    union all

    select
        'stg_paymos__invoices_settlement' as model_name,
        settlement_currency as currency,
        settlement_asset_class as asset_class,
        settlement_is_stablecoin as is_stablecoin,
        settlement_is_gold_backed as is_gold_backed
    from {{ ref('stg_paymos__invoices') }}
    where settlement_currency = 'XAUT'
        and (
            settlement_asset_class is null
            or settlement_asset_class = 'stablecoin'
            or settlement_asset_class != 'gold_backed'
            or settlement_is_stablecoin is null
            or settlement_is_stablecoin = true
            or settlement_is_gold_backed is null
            or settlement_is_gold_backed != true
        )

    union all

    select
        'paymos__invoice_metrics_daily' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('paymos__invoice_metrics_daily') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )

    union all

    select
        'paymos__treasury_flow_daily' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('paymos__treasury_flow_daily') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )

    {% if ((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    select
        'stg_paymos__payment_channels' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('stg_paymos__payment_channels') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )
    {% endif %}

    {% if ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    select
        'stg_paymos__payment_channel_deposits' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('stg_paymos__payment_channel_deposits') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )
    {% endif %}

    {% if (((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])) and (((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])) %}
    union all

    select
        'paymos__channel_deposits_summary' as model_name,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed
    from {{ ref('paymos__channel_deposits_summary') }}
    where currency = 'XAUT'
        and (
            asset_class is null
            or asset_class = 'stablecoin'
            or asset_class != 'gold_backed'
            or is_stablecoin is null
            or is_stablecoin = true
            or is_gold_backed is null
            or is_gold_backed != true
        )
    {% endif %}

)

select * from violations
