# Architecture

The EA handles configuration, chart symbol selection, event scheduling and status. The native self-test imports the same production validation, identifier, cursor and execution-gate logic.

- **Core and MarketData** validate operating inputs, symbol metadata, quote freshness, volume constraints, and H1/M15/M5 history. The symbol is the exact attached chart symbol. Currency metadata confirms the canonical pair. Optional explicit prefix and suffix make matching stricter.
- **MarketStructure, PriceAction and MarketRegime** define event, detector and regime assessment types. Evidence carries symbol, timeframe, source-bar span, detection and confirmation times, versioned detector identity and reason code.
- **Strategies and SignalEngine** define a shared interface for independent strategy implementations. IDs cover S01 Trend Pullback, S02 Breakout and Retest, S03 Liquidity Sweep Reversal, S04 Range Rejection, S05 Market Structure Reversal and S06 Momentum Continuation. TradeProposal is data only. Strategy version, broker symbol, timeframe, setup anchor, direction and stable pattern key identify a setup across evaluations.
- **RiskManagement and Execution** validate policy limits and deny all execution. No broker trade methods are wired.
- **Persistence and TradeManagement** define versioned recovery snapshots, scope, optimistic revision and broker reconciliation contracts. A future store must atomically commit deduplication markers with state and restore them before processing. Reconcile uncertain pending and open exposures against broker state before enabling qualified execution. Phase 01 provides a cursor codec and in-memory cursor.
- **Diagnostics** writes CSV records prefixed with PAX1 to MT5 Experts or Tester logs. The timestamp is the MT5 server-clock integer, with zero representing unavailable. The fields after it are symbol, timeframe, component, event code, severity, measurements, rejection reason and configuration schema version.

## Decision clock and synchronization

Outside the tester, the EA polls once per second and checks terminal connectivity. TimeCurrent supplies the latest known server timestamp across Market Watch, sampled after the chart quote. An elapsed-time counter ages unchanged chart quotes even when the server watermark stalls. A quote already too old on first observation fails the server-time check. The tester uses simulated time alone. Each timeframe copies three bars into an oldest-first buffer, requires synchronized series metadata and checks the current interval against both the common server timestamp and chart quote. The current timestamp must be on the timeframe grid and the last two bars must be consecutive closed bars. Only the two closed bars enter the snapshot. The forming bar open records the previous bar's nominal close. The diagnostic timestamp records the server watermark at observation. H4 and D1 require separate broker calendar qualification.

A disconnected or stale quote, insufficient history, gap, invalid specification or forming interval transition can leave the entire snapshot unready. After some scheduled gaps the EA can wait until there are two consecutive closed H1 candles. Late and repeated M5 timestamps are suppressed per exact symbol within the loaded EA instance, including chart switches and same-symbol timeframe changes. When data resumes the observer processes the newest valid M5 candle. Reattaching or restarting resets the cursors. Independent attachments can report the same candle, and intervening candles are skipped. A broker-clock rollback can suppress repeated server timestamps. The Phase 01 module has no persistent recovery backend.

## Recovery and portfolio qualification

Future coordination requires a single writer or an atomic cross-instance compare-and-swap operation per portfolio scope. MQL5 serializes events within one instance while separate chart EAs can run independently. Preserve setup-scoped idempotency across retries. A failed state load must hold risk authorization closed until the system distinguishes a new scope from unreadable or corrupt state. Reconciliation must handle fills and cancellations between pending-order and position reads. Qualify a coherent broker snapshot or retry an inconsistent read before using it to establish exposure. The Phase 01 interfaces do not implement this coordination.

The session window uses minutes since midnight in the configured session clock, with inclusive start, exclusive end and equal bounds for 24 hours. Configure the broker and session UTC offsets explicitly. They are fixed for a run and require adjustment at DST changes. Session membership is recorded as a diagnostic and does not control data readiness.

## Approved analysis modules

1. The **Market Intelligence Engine** converts synchronized closed candles into versioned events and regime evidence. It will publish explicit observation and confirmation times.
2. The **Forecast Engine** accepts only the evidence available at its decision time. It emits immutable conditional scenarios through the typed [forecast contracts](FORECAST_ENGINE_SPEC.md).
3. The **Analysis Journal** persists forecasts by ID and appends separate lifecycle transitions with an expected sequence. Renderers and evaluators read detached records. The journal resolves later status from append order.
4. The **Visual Analysis Engine** consumes events and journal records through a one-way display interface. Its [MT5 design](VISUAL_ANALYSIS_SPEC.md) covers native objects, ownership and render budgets.
5. The **TradingView Pine Script Companion** implements versioned equivalent analysis rules on TradingView's own feed. Its [design](TRADINGVIEW_COMPANION_SPEC.md) defines parity checks and feed differences.
6. The **Forecast Evaluation Engine** reads immutable originals and later observations and computes the [research metrics](RESEARCH_PROTOCOL.md) offline. It reports missing or ambiguous outcomes explicitly.
