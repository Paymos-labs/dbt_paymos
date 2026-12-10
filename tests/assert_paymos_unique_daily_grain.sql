-- Asserts composite grain uniqueness across daily Paymos mart tables
-- (including is_test environment isolation) without external dbt packages.

with duplicate_invoice_metrics as (

    select
        'paymos__invoice_metrics_daily' as model_name,
        count(*) as duplicate_count
    from {{ ref('paymos__invoice_metrics_daily') }}
    group by
        metric_date,
        project_id,
        is_test,
        currency,
        asset_class,
        network
    having count(*) > 1

),

duplicate_treasury_flows as (

    select
        'paymos__treasury_flow_daily' as model_name,
        count(*) as duplicate_count
    from {{ ref('paymos__treasury_flow_daily') }}
    group by
        flow_date,
        project_id,
        is_test,
        flow_source,
        currency,
        asset_class,
        network
    having count(*) > 1

)

select * from duplicate_invoice_metrics
union all
select * from duplicate_treasury_flows
