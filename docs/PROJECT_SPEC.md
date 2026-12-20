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

## Approved analysis scope

Future releases will provide automated visual price action analysis and conditional forecasting. The **Market Intelligence Engine** produces versioned structure, regime and price action evidence. The **Forecast Engine** publishes immutable primary and alternative scenarios. The **Visual Analysis Engine** displays structure, scenario paths, planning levels and lifecycle events on the MT5 chart. The **Analysis Journal** retains original forecasts and sequenced lifecycle events. The **TradingView Pine Script Companion** reproduces shared analysis rules and renders its own visual objects. The **Forecast Evaluation Engine** measures original forecasts on chronological data and compares them with baselines.

Phase 01 delivers the [forecast contracts](FORECAST_ENGINE_SPEC.md), [MT5 visual design](VISUAL_ANALYSIS_SPEC.md) and [Pine companion design](TRADINGVIEW_COMPANION_SPEC.md). Future strategy implementation, forecast generation and execution qualification require approval to start. A forecast provides analysis only. MT5 owns the execution boundary.
