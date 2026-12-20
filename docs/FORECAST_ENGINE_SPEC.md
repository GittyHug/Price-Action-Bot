# Forecast engine specification

The Forecast Engine consumes the Market Intelligence Engine's confirmed events, regime assessment and closed-source watermark. It issues conditional scenarios for analysis. See the native [forecast contracts](../MQL5/Include/PAX1/Forecast/Contracts.mqh). The evaluation interface and journal contract have no registered producers or storage implementation in Phase 01.

## Immutable forecast record

Each issued forecast fixes its unique ID, broker symbol, forecast timeframe, generation timestamp, latest available source candle, regime, bias, versioned model or strategy and configuration, expiry, and horizon in closed forecast-timeframe bars. The source records its open, nominal close and observed confirmation times. Evidence includes source and confirmation provenance. Data must have been available at generation. Price levels use the source instrument's quote units and the forecast must declare the side and data convention used to evaluate them in its versioned rules.

The primary and alternative scenarios each have an identifier, direction, plain-language rationale, explicit confirmation conditions, invalidation price, optional entry zone and structural stop, and target zones. Zone prices have ordered bounds. The condition type selects a versioned market event or a closed-price predicate. A scenario's confirmation conditions are conjunctive. Define scenario-selection and same-event collision precedence before an evaluator is qualified. Record insufficient resolution when historical OHLC cannot establish the order of intra-bar events.

Record WAITING at issuance. The Analysis Journal must append a deep copy of the generated record under a unique ID. Reject conflicting writes under an existing ID. Return detached copies to readers. Every lifecycle change is a separate, sequence-numbered event with observation time, scenario, reason, evidence and a replacement ID when applicable. Calculate current status from the initial record and later events. Allow a new forecast only under a new ID.

| Status | Interpretation |
| --- | --- |
| WAITING | Conditions are pending after generation. |
| CONFIRMED | One scenario's published confirmation rules were met within the validity window. |
| INVALIDATED | The relevant scenario hit its specified invalidation under the versioned evaluation rules. |
| TARGET_REACHED | The selected scenario reached the predefined completion target following confirmation. Log intermediate targets as observed outcomes. |
| EXPIRED | The validity window ended before a terminal outcome. Preserve the prior confirmation event if it occurred. |
| SUPERSEDED | A separately issued forecast replaces an open forecast for display. The original remains in the journal and in evaluation cohorts. |

WAITING may become CONFIRMED, INVALIDATED, EXPIRED or SUPERSEDED. CONFIRMED may become TARGET_REACHED, INVALIDATED, EXPIRED or SUPERSEDED. Terminal transitions are absorbing for the lifecycle view. Research must independently follow immutable originals through their predeclared horizon where sufficient data exists, even when the display retires them early. Deduplication and status updates require atomic append against the expected sequence. Persist and recover journal cursors before emitting decisions in any future authorized execution phase.

The engine leaves forecasts as conditional analysis. Trading authorization remains in the separate risk and execution boundary. Probability and confidence fields require independent calibration before introduction. See the [research protocol](RESEARCH_PROTOCOL.md).
