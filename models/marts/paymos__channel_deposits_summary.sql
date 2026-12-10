{{ config(
    enabled=((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])
        and ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])
) }}

{% set amount_type = paymos_type_amount() | trim %}

with channels as (

    select
        channel_id,
        project_id,
        external_id,
        status as channel_status,
        is_accepting_payments,
        is_test,
        currency as channel_currency,
        network as channel_network,
        created_at as channel_created_at
    from {{ ref('stg_paymos__payment_channels') }}
    {% if not ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    where is_test = false
    {% endif %}

),

confirmed_deposits as (

    select
        deposit_id,
        channel_id,
        is_test,
        currency,
        network,
        amount,
        fee_amount,
        net_amount,
        confirmed_at
    from {{ ref('stg_paymos__payment_channel_deposits') }}
    where is_confirmed = true
        {% if not ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
        and is_test = false
        {% endif %}

),

joined as (

    select
        c.channel_id,
        c.project_id,
        c.external_id,
        c.channel_status,
        c.is_accepting_payments,
        c.is_test,
        c.channel_created_at,
        coalesce(d.currency, c.channel_currency) as currency,
        {{ paymos_classify_asset('coalesce(d.currency, c.channel_currency)') }} as asset_class,
        coalesce(d.network, c.channel_network) as network,
        d.deposit_id,
        d.amount,
        d.fee_amount,
        d.net_amount,
        d.confirmed_at
    from channels as c
    left join confirmed_deposits as d
        on c.channel_id = d.channel_id
        and c.is_test = d.is_test

),

aggregated as (

    select
        channel_id,
        project_id,
        external_id,
        channel_status,
        is_accepting_payments,
        is_test,
        channel_created_at,
        currency,
        asset_class,
        case when asset_class = 'stablecoin' then true else false end as is_stablecoin,
        case when asset_class = 'gold_backed' then true else false end as is_gold_backed,
        network,
        {{ paymos_is_deposit_only_network('network') }} as is_deposit_only_network,
        count(deposit_id) as confirmed_deposit_count,
        coalesce(sum(amount), cast(0 as {{ amount_type }})) as total_confirmed_amount,
        coalesce(sum(fee_amount), cast(0 as {{ amount_type }})) as total_confirmed_fee_amount,
        coalesce(sum(net_amount), cast(0 as {{ amount_type }})) as total_confirmed_net_amount,
        min(confirmed_at) as first_deposit_at,
        max(confirmed_at) as last_deposit_at
    from joined
    group by
        channel_id,
        project_id,
        external_id,
        channel_status,
        is_accepting_payments,
        is_test,
        channel_created_at,
        currency,
        asset_class,
        network

)

select
    {{ dbt.concat([
        "channel_id",
        "'|'",
        "case when is_test then 'test' else 'live' end",
        "'|'",
        "coalesce(currency, '__none__')",
        "'|'",
        "coalesce(network, '__none__')"
    ]) }} as channel_deposit_summary_key,
    channel_id,
    project_id,
    external_id,
    channel_status,
    is_accepting_payments,
    is_test,
    channel_created_at,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    network,
    is_deposit_only_network,
    confirmed_deposit_count,
    total_confirmed_amount,
    total_confirmed_fee_amount,
    total_confirmed_net_amount,
    first_deposit_at,
    last_deposit_at
from aggregated
