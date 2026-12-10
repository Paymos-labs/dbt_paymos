{% macro paymos_classify_asset(currency_expr) -%}
    case
        when ({{ currency_expr }}) is null
            or trim(cast(({{ currency_expr }}) as {{ dbt.type_string() }})) = ''
            then 'unknown'
        when upper(trim(cast(({{ currency_expr }}) as {{ dbt.type_string() }}))) in (
            'USDT', 'USDC', 'USD1', 'DAI'
        )
            then 'stablecoin'
        when upper(trim(cast(({{ currency_expr }}) as {{ dbt.type_string() }}))) = 'XAUT'
            then 'gold_backed'
        when upper(trim(cast(({{ currency_expr }}) as {{ dbt.type_string() }}))) in (
            'USD', 'EUR', 'GBP', 'CHF', 'CAD', 'AUD', 'NZD', 'JPY', 'PLN',
            'CZK', 'DKK', 'SEK', 'NOK', 'HUF', 'RUB', 'UAH', 'GEL', 'CNY',
            'HKD', 'KRW', 'INR', 'IDR', 'MYR', 'PHP', 'THB', 'VND', 'PKR',
            'SGD', 'BRL', 'MXN', 'ARS', 'CLP', 'TRY', 'AED', 'ILS', 'NGN',
            'ZAR', 'BDT', 'BHD', 'BMD', 'KWD', 'LKR', 'MMK', 'SAR', 'TWD'
        )
            then 'fiat'
        else 'unknown'
    end
{%- endmacro %}


{% macro paymos_normalize_network(network_expr) -%}
    case
        when ({{ network_expr }}) is null
            or trim(cast(({{ network_expr }}) as {{ dbt.type_string() }})) = ''
            then cast(null as {{ dbt.type_string() }})
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) = 'TRON'
            then 'TRC20'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) in ('ETH', 'ETHEREUM')
            then 'ERC20'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) in ('BSC', 'BNB', 'BINANCE')
            then 'BEP20'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) = 'MATIC'
            then 'POLYGON'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) = 'ARB'
            then 'ARBITRUM'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) = 'OP'
            then 'OPTIMISM'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) in ('AVALANCHE', 'C-CHAIN')
            then 'AVAX'
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) = 'SOLANA'
            then 'SOL'
        else upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }})))
    end
{%- endmacro %}


{% macro paymos_is_deposit_only_network(network_expr) -%}
    case
        when upper(trim(cast(({{ network_expr }}) as {{ dbt.type_string() }}))) in ('NEAR', 'SUI')
            then true
        else false
    end
{%- endmacro %}
