# Project specification

Phase 01 establishes an auditable, per-chart MQL5 engine for EURUSD, GBPUSD and USDJPY. The workspace root is the PA-X1 repository. Source placement follows the terminal's MQL5 directory structure. Relative includes permit clean compilation directly from the checkout.

| Mode | Phase 01 behavior |
| --- | --- |
| DISABLED | Default. Displays status without starting data observation. |
| OBSERVATION | Collects and validates market data and emits diagnostics. |
| SHADOW | Observes data and records that no evaluators are registered. The proposal and decision contracts support future evaluators. |
| BACKTEST | Tester-only data observation. Simulated execution requires qualification in a future approved phase. |
| DEMO | Reserved. Initialization rejects this mode. |

All modes deny broker submission unconditionally. Future scope includes chart-independent portfolio coordination, XAUUSD, XAGUSD and other configurable instruments. There are no active strategies or profitability claims.
