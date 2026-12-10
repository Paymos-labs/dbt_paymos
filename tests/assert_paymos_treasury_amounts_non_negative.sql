-- Asserts that all monetary volumes, counts, and settlement rates across
-- enabled Paymos staging and mart models are non-negative, non-null where
-- required, and within valid bounds.

with violations as (

    select
        'stg_paymos__invoices' as model_name,
        invoice_id as record_key
    from {{ ref('stg_paymos__invoices') }}
    where amount is null
        or amount < 0
        or (paid_amount is not null and paid_amount < 0)
        or (settlement_amount is not null and settlement_amount < 0)

    {% if ((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes']) %}
    union all

    select
        'stg_paymos__payment_channel_deposits' as model_name,
        deposit_id as record_key
    from {{ ref('stg_paymos__payment_channel_deposits') }}
    where amount is null
        or amount < 0
        or (gross_amount is not null and gross_amount < 0)
        or (fee_amount is not null and fee_amount < 0)
        or (net_amount is not null and net_amount < 0)
    {% endif %}

    union all

    select
        'paymos__treasury_flow_daily' as model_name,
        treasury_flow_key as record_key
    from {{ ref('paymos__treasury_flow_daily') }}
    where total_amount is null
        or total_amount < 0
        or payment_count is null
        or payment_count <= 0

    union all

    select
        'paymos__invoice_metrics_daily' as model_name,
        daily_metric_key as record_key
    from {{ ref('paymos__invoice_metrics_daily') }}
    where gross_requested_amount is null
        or gross_requested_amount < 0
        or settled_amount is null
        or settled_amount < 0
        or total_invoice_count is null
        or total_invoice_count <= 0
        or settled_invoice_count is null
        or settled_invoice_count < 0
        or settled_invoice_count > total_invoice_count
        or settlement_rate is null
        or settlement_rate < 0
        or settlement_rate > 1

    {% if (((var('paymos_enable_payment_channels', true) | string | lower | trim) in ['true', '1', 'yes'])) and (((var('paymos_enable_deposits', true) | string | lower | trim) in ['true', '1', 'yes'])) %}
    union all

    select
        'paymos__channel_deposits_summary' as model_name,
        channel_deposit_summary_key as record_key
    from {{ ref('paymos__channel_deposits_summary') }}
    where confirmed_deposit_count is null
        or confirmed_deposit_count < 0
        or total_confirmed_amount is null
        or total_confirmed_amount < 0
        or total_confirmed_fee_amount is null
        or total_confirmed_fee_amount < 0
        or total_confirmed_net_amount is null
        or total_confirmed_net_amount < 0
    {% endif %}

)

select * from violations
