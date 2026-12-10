# dbt_paymos

[![Version](https://img.shields.io/badge/version-1.0.0-FF6B35)](https://github.com/Paymos-labs/dbt_paymos)
[![dbt Core](https://img.shields.io/badge/dbt--core-%3E%3D1.7.0%2C%3C2.0.0-FF694B)](https://hub.getdbt.com/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](https://github.com/Paymos-labs/dbt_paymos/blob/main/LICENSE)

Official cross-warehouse **dbt** analytics package for [Paymos](https://paymos.io) — maintained by **Paymos Labs**.

Transform raw Paymos Merchant API tables (`invoices`, `payment_channels`, and `payment_channel_deposits`) loaded from `https://api.paymos.io` by [`dlt-paymos`](https://github.com/Paymos-labs/dlt-paymos), [`tap-paymos`](https://github.com/Paymos-labs/tap-paymos), [`dagster-paymos`](https://github.com/Paymos-labs/dagster-paymos), or [`airflow-provider-paymos`](https://github.com/Paymos-labs/airflow-provider-paymos) into deduplicated, typed staging views and daily treasury and conversion marts.

---

## Key Features

- **Cross-warehouse SQL with zero external package dependencies:** Built exclusively on standard ANSI SQL, built-in `dbt.*` cross-database macros, and adapter-dispatched precision and UTC timestamp helpers. Works across **DuckDB**, **PostgreSQL**, **BigQuery**, **Snowflake**, **Redshift**, and **Databricks**.
- **18-decimal token precision preserved:** Uses `DECIMAL(38, 18)` (DuckDB, Snowflake, Databricks), `NUMERIC(38, 18)` (PostgreSQL, Redshift), and `BIGNUMERIC` (BigQuery) so 6-decimal and 18-decimal token amounts are never truncated.
- **Canonical Paymos asset and network classification:**
  - **4 stablecoins (`asset_class = 'stablecoin'`):** `USDT`, `USDC`, `USD1`, `DAI`.
  - **1 gold-backed asset (`asset_class = 'gold_backed'`):** `XAUT` (classified strictly as `'gold_backed'`, never `'stablecoin'`).
  - **45 fiat invoicing currencies (`asset_class = 'fiat'`):** Exact Paymos ISO-4217 invoicing allowlist (`USD`, `EUR`, `GBP`, and 42 additional currencies from the [supported currency list](https://paymos.io/docs/supported-currencies)). Unsupported or unrecognized symbols classify strictly as `'unknown'`.
  - **13 mainnet deposit networks:** `TRC20`, `ERC20`, `BEP20`, `POLYGON`, `ARBITRUM`, `OPTIMISM`, `BASE`, `TON`, `AVAX`, `SOL`, `NEAR`, `SUI`, `PLASMA` (with automatic normalization for common aliases such as `TRON`, `ETH`, `BSC`, `MATIC`, `ARB`, `OP`, `AVALANCHE`, `C-CHAIN`, and `SOLANA`).
  - **11 mainnet withdrawal networks:** `NEAR` and `SUI` are flagged automatically with `is_deposit_only_network = true`.
- **Safe fiat-to-crypto & Sandbox isolation:** Separates invoice order currency (`currency`, `amount`) from crypto settlement (`settlement_currency`, `settlement_amount`) so a fiat invoice settled in crypto (e.g. `EUR` settled in `XAUT`) never corrupts order metrics or treasury flow sums. Isolates Sandbox (`is_test = true`) from Production (`is_test = false`) in every mart, with an optional `paymos_include_test_data: false` toggle.
- **Schema-adaptive raw ingestion:** Works seamlessly whether your loader writes canonical Paymos Merchant API wire columns (`invoice_id`, `payment_channel_id`, `gross`/`fee`/`net`, `order__*`/`payment__*`, integer or string Unix-epoch timestamps) or normalized warehouse tables (`id`, `channel_id`, `paid_amount`, `TIMESTAMPTZ`, or ISO-8601 strings with timezone offsets).
- **Composable feature flags:** Disable `payment_channels` and/or `payment_channel_deposits` cleanly when your deployment only ingests invoices.

### About Paymos

[Paymos](https://paymos.io) is a custodial crypto payment processor serving both Sandbox (`pk_test_*` / `rk_test_*`) and Production (`pk_live_*` / `rk_live_*`) from a single canonical API origin (`https://api.paymos.io`). Paymos charges a standard **1.0%** incoming processing fee (**0.3%** available on request for high-volume merchants) and **0% Paymos withdrawal commission** (disclosed subsidised network fee only), with double-entry merchant balances kept separately per account in the Paymos ledger.

---

## Supported Warehouses

| Warehouse | Adapter | High-Precision Monetary Type | Unix-Epoch Timestamp Conversion |
|---|---|---|---|
| **DuckDB** | `dbt-duckdb` | `decimal(38, 18)` | `to_timestamp(...) at time zone 'UTC'` |
| **PostgreSQL** | `dbt-postgres` | `numeric(38, 18)` | `to_timestamp(...) at time zone 'UTC'` |
| **BigQuery** | `dbt-bigquery` | `bignumeric` | `timestamp_seconds(...)` |
| **Snowflake** | `dbt-snowflake` | `decimal(38, 18)` | `to_timestamp_ntz(..., 0)` |
| **Redshift** | `dbt-redshift` | `numeric(38, 18)` | `timestamp 'epoch' + ... * interval '1 second'` |
| **Databricks / Spark** | `dbt-databricks` / `dbt-spark` | `decimal(38, 18)` | `timestamp_seconds(...)` |

---

## Installation

Add `dbt_paymos` to your project's `packages.yml`:

```yaml
packages:
  - package: Paymos-labs/dbt_paymos
    version: [">=1.0.0", "<2.0.0"]
```

Or install directly from GitHub before the next dbt Package Hub index sync:

```yaml
packages:
  - git: "https://github.com/Paymos-labs/dbt_paymos.git"
    revision: v1.0.0
```

Then run:

```bash
dbt deps
dbt run --select dbt_paymos
dbt test --select dbt_paymos
```

Requires **dbt Core `>=1.7.0, <2.0.0`**.

---

## Configuration

Override source locations, table identifiers, feature flags, or Sandbox filtering in your root `dbt_project.yml`:

```yaml
vars:
  # Source location (paymos_database defaults to target.database when null)
  paymos_database: null
  paymos_schema: 'paymos'

  # Source table identifiers
  paymos_invoices_identifier: 'invoices'
  paymos_payment_channels_identifier: 'payment_channels'
  paymos_payment_channel_deposits_identifier: 'payment_channel_deposits'

  # Feature flags and environment filtering
  paymos_enable_payment_channels: true
  paymos_enable_deposits: true
  paymos_include_test_data: true
```

### Overriding Materializations

`dbt_paymos` follows standard dbt Package Hub precedence: staging models default to `view` and mart models default to `table` in `dbt_project.yml`, with no model-level `materialized` lock-in. Override them cleanly in your root `dbt_project.yml`:

```yaml
models:
  dbt_paymos:
    staging:
      +materialized: table
    marts:
      +materialized: view
```

### Variable Reference

| Variable | Default | Description |
|---|---|---|
| `paymos_database` | `null` | Warehouse database/catalog containing raw Paymos tables. Falls back to `target.database` when `null`. |
| `paymos_schema` | `'paymos'` | Schema or dataset containing raw Paymos tables (for example, the `dataset_name` configured in `dlt-paymos`). |
| `paymos_invoices_identifier` | `'invoices'` | Raw invoices table name inside `paymos_schema`. |
| `paymos_payment_channels_identifier` | `'payment_channels'` | Raw Payment Channels table name inside `paymos_schema`. |
| `paymos_payment_channel_deposits_identifier` | `'payment_channel_deposits'` | Raw Payment Channel deposits table name inside `paymos_schema`. |
| `paymos_enable_payment_channels` | `true` | Enables `stg_paymos__payment_channels` and (with `paymos_enable_deposits`) `paymos__channel_deposits_summary`. |
| `paymos_enable_deposits` | `true` | Enables `stg_paymos__payment_channel_deposits`, `paymos__channel_deposits_summary`, and deposit rows in `paymos__treasury_flow_daily`. |
| `paymos_include_test_data` | `true` | Includes Sandbox (`is_test = true`) records as isolated slices in mart models. Set to `false` for Production-only marts. |

> **Identifier & Quoting Note:** `paymos_database`, `paymos_schema`, and `paymos_*_identifier` are trusted project-level configuration identifiers (never untrusted user input). If your warehouse uses hyphenated or reserved schema/database names, enable source quoting in your root `dbt_project.yml` via `sources: dbt_paymos: paymos: +quoting: { database: true, schema: true, identifier: true }`.

### Example: Production Invoices-Only Deployment

```bash
dbt run --select dbt_paymos --vars '{"paymos_enable_payment_channels": false, "paymos_enable_deposits": false, "paymos_include_test_data": false}'
dbt test --select dbt_paymos --vars '{"paymos_enable_payment_channels": false, "paymos_enable_deposits": false, "paymos_include_test_data": false}'
```

---

## Models

### Staging Models (`models/staging/`)

| Model | Default Materialization | Grain | Description |
|---|---|---|---|
| `stg_paymos__invoices` | `view` | `invoice_id` | Deduplicated, typed invoices (preserving `paid_late_at` updates) with normalized status (`paid_over`), order vs. crypto settlement columns (`settlement_currency`, `settlement_asset_class`, `settlement_amount`), `is_stablecoin`, `is_gold_backed`, `is_settled`, normalized `network`, and `is_deposit_only_network`. |
| `stg_paymos__payment_channels` | `view` | `channel_id` | Deduplicated Payment Channels with canonical statuses (`active`, `blocked`, `provisioning`), fee percentages, optional top-level rail metadata, and UTC timestamps. Gated by `paymos_enable_payment_channels`. |
| `stg_paymos__payment_channel_deposits` | `view` | `deposit_id` | Deduplicated Payment Channel deposits with `gross_amount`, `fee_amount` (or derived `gross - net`), `net_amount`, canonical gross incoming `amount`, `asset_class`, normalized `network`, and `is_confirmed` (`status = 'confirmed' AND confirmed_at IS NOT NULL`). Gated by `paymos_enable_deposits`. |

### Mart Models (`models/marts/`)

| Model | Default Materialization | Grain | Description |
|---|---|---|---|
| `paymos__invoice_metrics_daily` | `table` | `metric_date`, `project_id`, `is_test`, `currency`, `asset_class`, `network` | Daily invoice funnel and order-currency volume metrics (strictly separating Sandbox `is_test = true` from Production and never mixing crypto settlement amounts into fiat order currencies): total, settled, paid, overpaid, underpaid, expired, cancelled, and open counts, `gross_requested_amount`, `settled_amount`, and zero-safe `settlement_rate`. |
| `paymos__channel_deposits_summary` | `table` | `channel_id`, `is_test`, `currency`, `network` | Per-channel confirmed deposit summary using a `LEFT JOIN` from `stg_paymos__payment_channels` so channels with zero confirmed deposits appear with `0` count and `0` volume. Exposes gross (`total_confirmed_amount`), fee (`total_confirmed_fee_amount`), and net (`total_confirmed_net_amount`) totals while separating multi-asset channel rails so distinct assets (`USDT` vs `XAUT`) are never summed together. Gated by `paymos_enable_payment_channels and paymos_enable_deposits`. |
| `paymos__treasury_flow_daily` | `table` | `flow_date`, `project_id`, `is_test`, `flow_source`, `currency`, `asset_class`, `network` | Unified daily confirmed **gross incoming** treasury flow combining settled invoices (`'invoice'`, booked in `settlement_currency` using `settlement_amount`) and, when enabled, confirmed Payment Channel deposits (`'payment_channel_deposit'`), strictly isolated by `is_test`. |

---

## Reusable Macros (`macros/`)

All package macros are prefixed with `paymos_` to prevent collisions with user projects or dbt Core macros. Call them from downstream projects with the `dbt_paymos.` namespace (for example, `{{ dbt_paymos.paymos_classify_asset('currency') }}`):

| Macro | Description |
|---|---|
| `dbt_paymos.paymos_classify_asset(currency_expr)` | Returns `'stablecoin'` for `USDT`/`USDC`/`USD1`/`DAI`, `'gold_backed'` for `XAUT`, `'fiat'` for the exact 45 Paymos ISO-4217 invoicing currencies, and `'unknown'` for `NULL`, blanks, or unsupported symbols. |
| `dbt_paymos.paymos_normalize_network(network_expr)` | Trims, uppercases, and normalizes aliases (`TRON` -> `TRC20`, `ETH`/`ETHEREUM` -> `ERC20`, `BSC`/`BNB`/`BINANCE` -> `BEP20`, `MATIC` -> `POLYGON`, `ARB` -> `ARBITRUM`, `OP` -> `OPTIMISM`, `AVALANCHE`/`C-CHAIN` -> `AVAX`, `SOLANA` -> `SOL`). |
| `dbt_paymos.paymos_is_deposit_only_network(network_expr)` | Returns `true` for `NEAR` and `SUI`, `false` otherwise. |
| `dbt_paymos.paymos_type_amount()` | Adapter-dispatched 18-decimal monetary SQL type (`decimal(38, 18)` / `numeric(38, 18)` / `bignumeric`). |
| `dbt_paymos.paymos_from_unix_seconds(expr)` | Adapter-dispatched UTC timestamp conversion from integer Unix seconds. |
| `dbt_paymos.paymos_to_utc_timestamp(expr, is_tz_aware)` | Adapter-dispatched UTC timestamp normalization for native `TIMESTAMP` and timezone-aware `TIMESTAMPTZ`/`TIMESTAMP_TZ`/`TIMESTAMP_LTZ` columns. |
| `dbt_paymos.paymos_parse_iso_timestamp_string(str_expr)` | Adapter-dispatched parser converting ISO-8601 strings (with or without `Z`/`+/-HH:MM` offsets) to UTC timestamp. |

---

## Data Quality Tests

The package ships with both schema tests (`unique`, `not_null`, `accepted_values`) and custom singular tests in `tests/`:

- `assert_paymos_xaut_never_classified_as_stablecoin` — guarantees `XAUT` (both order and settlement currency) is always `'gold_backed'` (`is_stablecoin = false`, `is_gold_backed = true`, never `NULL`) across all enabled models.
- `assert_paymos_treasury_amounts_non_negative` — guarantees all monetary amounts, counts, and settlement rates across staging and mart models remain non-negative and within valid bounds.
- `assert_paymos_unique_daily_grain` — guarantees strict composite daily grain uniqueness (including `is_test`) on `paymos__invoice_metrics_daily` and `paymos__treasury_flow_daily` without external packages.
- `assert_paymos_deposit_only_networks` — guarantees `NEAR` and `SUI` are always flagged `is_deposit_only_network = true` and the 11 withdrawal networks (and `NULL`) are always `false` across all enabled staging and mart models.

---

## Running Integration Tests Locally

This repository includes a self-contained DuckDB integration test project under `integration_tests/`:

```bash
cd integration_tests
pip install "dbt-core>=1.8,<2.0" "dbt-duckdb>=1.8,<2.0"
dbt deps --profiles-dir .
dbt parse --no-partial-parse --profiles-dir .
dbt seed --full-refresh --profiles-dir .
dbt compile --profiles-dir .
dbt run --profiles-dir .
dbt test --profiles-dir .
dbt docs generate --profiles-dir .
```

---

## Related Data & Orchestration Integrations

- [`Paymos-labs/dlt-paymos`](https://github.com/Paymos-labs/dlt-paymos) — Official `dlt` (data load tool) verified-source-compatible extractor for Paymos.
- [`Paymos-labs/tap-paymos`](https://github.com/Paymos-labs/tap-paymos) — Official Meltano / Singer SDK tap for Paymos.
- [`Paymos-labs/dagster-paymos`](https://github.com/Paymos-labs/dagster-paymos) — Official Dagster resource, asset, and deposit sensor integration.
- [`Paymos-labs/airflow-provider-paymos`](https://github.com/Paymos-labs/airflow-provider-paymos) — Official Apache Airflow provider for Paymos.

---

## Documentation & Support

- Website: [paymos.io](https://paymos.io)
- API Overview: [paymos.io/docs/overview](https://paymos.io/docs/overview)
- Server SDKs & Signing: [paymos.io/docs/server-sdks](https://paymos.io/docs/server-sdks)
- Webhooks Guide: [paymos.io/docs/webhooks](https://paymos.io/docs/webhooks)
- Supported Currencies & Networks: [paymos.io/docs/supported-currencies](https://paymos.io/docs/supported-currencies)
- Support: `support@paymos.io`

---

## License

MIT License — Copyright (c) 2026 Paymos Labs. See [LICENSE](https://github.com/Paymos-labs/dbt_paymos/blob/main/LICENSE).
