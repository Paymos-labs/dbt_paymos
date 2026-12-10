{% set amount_type = paymos_type_amount() | trim %}

with invoices as (

    select
        cast({{ dbt.date_trunc('day', 'created_at') }} as date) as metric_date,
        project_id,
        is_test,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed,
        network,
        is_deposit_only_network,
        status,
        is_settled,
        amount,
        payment_currency,
        paid_amount
    from {{ ref('stg_paymos__invoices') }}
    where created_at is not null
        {% if not ((var('paymos_include_test_data', true) | string | lower | trim) in ['true', '1', 'yes']) %}
        and is_test = false
        {% endif %}

),

aggregated as (

    select
        metric_date,
        project_id,
        is_test,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed,
        network,
        is_deposit_only_network,
        count(*) as total_invoice_count,
        sum(case when is_settled then 1 else 0 end) as settled_invoice_count,
        sum(case when status = 'paid' then 1 else 0 end) as paid_invoice_count,
        sum(case when status = 'paid_over' then 1 else 0 end) as overpaid_invoice_count,
        sum(case when status in ('underpaid', 'underpaid_waiting') then 1 else 0 end) as underpaid_invoice_count,
        sum(case when status = 'expired' then 1 else 0 end) as expired_invoice_count,
        sum(case when status = 'cancelled' then 1 else 0 end) as cancelled_invoice_count,
        sum(case when status in ('awaiting_client', 'awaiting_payment', 'confirming') then 1 else 0 end) as open_invoice_count,
        coalesce(sum(amount), cast(0 as {{ amount_type }})) as gross_requested_amount,
        coalesce(
            sum(
                case
                    when is_settled and (payment_currency is null or payment_currency = currency)
                        then coalesce(nullif(paid_amount, cast(0 as {{ amount_type }})), amount)
                    when is_settled
                        then amount
                    else cast(0 as {{ amount_type }})
                end
            ),
            cast(0 as {{ amount_type }})
        ) as settled_amount
    from invoices
    group by
        metric_date,
        project_id,
        is_test,
        currency,
        asset_class,
        is_stablecoin,
        is_gold_backed,
        network,
        is_deposit_only_network

)

select
    {{ dbt.concat([
        "cast(metric_date as " ~ dbt.type_string() ~ ")",
        "'|'",
        "coalesce(project_id, '__null__')",
        "'|'",
        "case when is_test then 'test' else 'live' end",
        "'|'",
        "coalesce(currency, '__null__')",
        "'|'",
        "asset_class",
        "'|'",
        "coalesce(network, '__unassigned__')"
    ]) }} as daily_metric_key,
    metric_date,
    project_id,
    is_test,
    currency,
    asset_class,
    is_stablecoin,
    is_gold_backed,
    network,
    is_deposit_only_network,
    total_invoice_count,
    settled_invoice_count,
    paid_invoice_count,
    overpaid_invoice_count,
    underpaid_invoice_count,
    expired_invoice_count,
    cancelled_invoice_count,
    open_invoice_count,
    gross_requested_amount,
    settled_amount,
    cast(settled_invoice_count as {{ dbt.type_float() }})
        / cast(nullif(total_invoice_count, 0) as {{ dbt.type_float() }}) as settlement_rate
from aggregated
