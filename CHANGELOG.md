# Changelog

All notable changes to `dbt_paymos` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-10

### Added
- Initial cross-warehouse dbt package (`dbt_paymos`) targeting dbt Core `>=1.7.0, <2.0.0` with zero external `packages.yml` dependencies.
- Customizable source definitions (`models/staging/src_paymos.yml`) for `invoices`, `payment_channels`, and `payment_channel_deposits` with variable-driven database, schema, identifiers, feature flags (`| as_bool`), and Sandbox filtering (`paymos_include_test_data`).
- Cross-warehouse classification and type macros (`macros/paymos_classification.sql`, `macros/paymos_types.sql`):
  - `paymos_classify_asset` classifying `USDT`/`USDC`/`USD1`/`DAI` as `'stablecoin'`, `XAUT` as `'gold_backed'`, the exact 45 Paymos ISO-4217 invoicing currencies as `'fiat'`, and unsupported/blank values as `'unknown'`.
  - `paymos_normalize_network` normalizing Paymos network aliases (`TRON` -> `TRC20`, `ETH`/`ETHEREUM` -> `ERC20`, `BSC`/`BNB`/`BINANCE` -> `BEP20`, `MATIC` -> `POLYGON`, `ARB` -> `ARBITRUM`, `OP` -> `OPTIMISM`, `AVALANCHE`/`C-CHAIN` -> `AVAX`, `SOLANA` -> `SOL`).
  - `paymos_is_deposit_only_network` flagging `NEAR` and `SUI` as deposit-only.
  - Adapter-dispatched `paymos_type_amount` (`decimal(38, 18)` / `numeric(38, 18)` / `bignumeric`), `paymos_from_unix_seconds`, `paymos_to_utc_timestamp`, `paymos_parse_iso_timestamp_string`, and BigQuery-compatible `dbt.type_boolean()` / Snowflake-safe numeric `cast` selection helpers.
- Deduplicated, schema-adaptive staging models (`stg_paymos__invoices`, `stg_paymos__payment_channels`, `stg_paymos__payment_channel_deposits`) supporting canonical Paymos Merchant API / `dlt-paymos` / `tap-paymos` wire schemas (including `order__*`/`payment__*` columns, `paid_late_at` dedup precedence, fiat-to-crypto `settlement_currency`/`settlement_amount` separation, derived deposit fees, and integer/string Unix-epoch or UTC/offset timestamps).
- Daily analytics and treasury mart models (`paymos__invoice_metrics_daily`, `paymos__channel_deposits_summary`, `paymos__treasury_flow_daily`) with strict `is_test` Sandbox isolation and standard dbt `dbt_project.yml` materialization overrides.
- Schema tests and hardened custom singular tests asserting XAUT gold-backed classification, non-negative staging and mart monetary totals, composite daily grain uniqueness, and deposit-only network flags.
- DuckDB integration test suite (`integration_tests/`) covering default schemas, all feature-flag permutations, Sandbox filtering, raw Unix-epoch wire schemas, and direct macro unit assertions, plus hardened GitHub Actions CI matrix across dbt 1.7 (Python 3.10) and dbt 1.8+ (Python 3.11, 3.12).
