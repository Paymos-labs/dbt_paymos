-- Asserts that NEAR and SUI are always flagged as deposit-only networks,
-- the 11 withdrawal-enabled mainnet networks are never flagged as deposit-only,
-- and is_deposit_only_network is never NULL across all enabled staging and mart models.

with rows_to_check as (

    select
        'stg_paymos__invoices' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('stg_paymos__invoices') }}

    union all

    select
        'paymos__invoice_metrics_daily' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('paymos__invoice_metrics_daily') }}

    union all

    select
        'paymos__treasury_flow_daily' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('paymos__treasury_flow_daily') }}

    {% if ((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    select
        'stg_paymos__payment_channels' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('stg_paymos__payment_channels') }}
    {% endif %}

    {% if ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    select
        'stg_paymos__payment_channel_deposits' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('stg_paymos__payment_channel_deposits') }}
    {% endif %}

    {% if (((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])) and (((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])) %}
    union all

    select
        'paymos__channel_deposits_summary' as model_name,
        network,
        is_deposit_only_network
    from {{ ref('paymos__channel_deposits_summary') }}
    {% endif %}

)

select *
from rows_to_check
where is_deposit_only_network is null
    or (
        network in ('NEAR', 'SUI')
        and is_deposit_only_network != true
    )
    or (
        network in (
            'TRC20', 'ERC20', 'BEP20', 'POLYGON', 'ARBITRUM',
            'OPTIMISM', 'BASE', 'TON', 'AVAX', 'SOL', 'PLASMA'
        )
        and is_deposit_only_network != false
    )
    or (
        network is null
        and is_deposit_only_network != false
    )
