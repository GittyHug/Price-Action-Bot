# Architecture

The EA handles configuration, chart symbol selection, event scheduling and status. The native self-test imports the same production validation, identifier, cursor and execution-gate logic.

- **Core and MarketData** validate operating inputs, symbol metadata, quote freshness, volume constraints, and H1/M15/M5 history. The symbol is the exact attached chart symbol. Currency metadata confirms the canonical pair. Optional explicit prefix and suffix make matching stricter.
- **MarketStructure, PriceAction and MarketRegime** define event, detector and regime assessment types. Evidence carries symbol, timeframe, source-bar span, detection and confirmation times, versioned detector identity and reason code.
- **Strategies and SignalEngine** use independent implementations of a shared strategy interface. IDs cover S01 Trend Pullback, S02 Breakout and Retest, S03 Liquidity Sweep Reversal, S04 Range Rejection, S05 Market Structure Reversal and S06 Momentum Continuation. TradeProposal is data only. Strategy version, broker symbol, timeframe, setup anchor, direction and stable pattern key identify a setup across evaluations.
- **RiskManagement and Execution** validate policy limits and deny all execution. No broker trade methods are wired.
- **Persistence and TradeManagement** define versioned recovery snapshots, scope, optimistic revision and broker reconciliation contracts. A future store must atomically commit deduplication markers with state and restore them before processing. Reconcile uncertain pending and open exposures against broker state before enabling qualified execution. Phase 01 provides a cursor codec and in-memory cursor.
- **Diagnostics** writes CSV records prefixed with PAX1 to MT5 Experts or Tester logs. The timestamp is the MT5 server-clock integer, with zero representing unavailable. The fields after it are symbol, timeframe, component, event code, severity, measurements, rejection reason and configuration schema version.

## Decision clock and synchronization

Outside the tester, the EA polls once per second using TimeTradeServer and checks terminal connectivity. MT5 estimates that clock in the terminal. In the tester the EA processes ticks using simulated server time. Each timeframe copies three bars into an oldest-first buffer, requires synchronized series metadata, checks the current interval against the common server timestamp and accepts the previous two consecutive bars as closed. The forming bar's OHLC never reaches consumers. The current bar open records confirmation of the latest closed bar. The same frame reader can be called for H4 or D1. Their broker calendar behavior needs separate qualification.

A disconnected or stale quote, seed history, gap, invalid specification or forming interval transition can leave the entire snapshot unready. After some scheduled gaps the EA can wait until there are two consecutive closed H1 candles. Late and repeated M5 timestamps are suppressed per EA instance. When data resumes the observer processes the newest valid M5 candle. It does not replay intervening candles. Reattaching or restarting resets the cursor. The Phase 01 module has no persistent recovery backend.

The session window uses minutes since midnight in the configured session clock, with inclusive start, exclusive end and equal bounds for 24 hours. Configure the broker and session UTC offsets explicitly. They are fixed for a run and require adjustment at DST changes. Session membership is recorded as a diagnostic and does not control data readiness.
