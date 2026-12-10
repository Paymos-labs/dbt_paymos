{% set amount_type = paymos_type_amount() | trim %}

with invoice_flows as (

    select
        cast(
            {{ dbt.date_trunc('day', 'coalesce(paid_at, completed_at, updated_at, created_at)') }}
            as date
        ) as flow_date,
        project_id,
        is_test,
        'invoice' as flow_source,
        settlement_currency as currency,
        settlement_asset_class as asset_class,
        settlement_is_stablecoin as is_stablecoin,
        settlement_is_gold_backed as is_gold_backed,
        network,
        is_deposit_only_network,
        settlement_amount as flow_amount
    from {{ ref('stg_paymos__invoices') }}
    where is_settled = true
        and settlement_amount is not null
        and coalesce(paid_at, completed_at, updated_at, created_at) is not null
        {% if not ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
        and is_test = false
        {% endif %}

),

{% if (var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'] %}
deposit_flows as (

    select
        cast({{ dbt.date_trunc('day', 'd.confirmed_at') }} as date) as flow_date,
        {% if (var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'] %}
        coalesce(d.project_id, c.project_id) as project_id,
        {% else %}
        d.project_id as project_id,
        {% endif %}
        d.is_test,
        'payment_channel_deposit' as flow_source,
        d.currency,
        d.asset_class,
        d.is_stablecoin,
        d.is_gold_backed,
        d.network,
        d.is_deposit_only_network,
        d.amount as flow_amount
    from {{ ref('stg_paymos__payment_channel_deposits') }} as d
    {% if (var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'] %}
    left join {{ ref('stg_paymos__payment_channels') }} as c
        on d.channel_id = c.channel_id
        and d.is_test = c.is_test
    {% endif %}
    where d.is_confirmed = true
        {% if not ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
        and d.is_test = false
        {% endif %}

),

combined_flows as (

    select * from invoice_flows
    union all
    select * from deposit_flows

),
{% else %}
combined_flows as (

    select * from invoice_flows

),
{% endif %}

aggregated as (

    select
        flow_date,
        project_id,
        is_test,
        flow_source,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed,
        network,
        is_deposit_only_network,
        count(*) as payment_count,
        coalesce(sum(flow_amount), cast(0 as {{ amount_type }})) as total_amount
    from combined_flows
    group by
        flow_date,
        project_id,
        is_test,
        flow_source,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed,
        network,
        is_deposit_only_network

)

select
    {{ dbt.concat([
        "cast(flow_date as " ~ dbt.type_string() ~ ")",
        "'|'",
        "coalesce(project_id, '__null__')",
        "'|'",
        "case when is_test then 'test' else 'live' end",
        "'|'",
        "flow_source",
        "'|'",
        "coalesce(currency, '__null__')",
        "'|'",
        "asset_class",
        "'|'",
        "coalesce(network, '__unassigned__')"
    ]) }} as treasury_flow_key,
    flow_date,
    project_id,
    is_test,
    flow_source,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    network,
    is_deposit_only_network,
    payment_count,
    total_amount
from aggregated
