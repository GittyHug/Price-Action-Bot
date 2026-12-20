# MT5 visual analysis specification

The Visual Analysis Engine consumes confirmed events, open observations and immutable forecast records with lifecycle events. It renders them on the attached chart using MQL5 chart objects and preserves their original timestamps. The renderer owns no risk, order, or lifecycle decisions.

| Layer | Chart objects and information |
| --- | --- |
| Market structure | Text or arrows for swing highs/lows and HH, HL, LH, LL. Horizontal or trend segments and labels for break of structure and change of character. Mark the event's source location and expose its confirmation time. |
| Zones and liquidity | Rectangles for support/resistance, supply/demand candidates and breakout/retest areas. Horizontal levels for potential liquidity and labeled markers for sweeps. |
| Direction and scenarios | A compact label for bullish, bearish or neutral bias. Dashed native trend segments for conditional projected paths with primary/alternative labels and expiry. |
| Forecast planning levels | Entry-zone rectangle, structural stop and take-profit lines or target boxes. Paired rectangles show risk and reward above or below an entry reference for a long or short scenario. |
| Forecast lifecycle | Confirmation and invalidation markers tied to the observed event time, plus short explanations derived from published conditions and reason codes. |

Confirmed historical evidence uses solid strokes and labels. Unconfirmed observations use dotted strokes and a pending label. Future projections use dashed strokes and scenario labels. Do not rely on color alone. Forecast changes update the visible lifecycle and select the newest applicable record while the journal maintains the original.

Allocate a bounded, versioned object name with an exclusive chart-instance namespace and stable event/forecast key, layer, role and segment index. Maintain a registry of names created successfully by that instance and confirm initialization without taking over existing objects. Reuse objects where the layer and identity match. Delete only exact registered names after checking ownership. A chart change, display clear, or deinitialization must leave user drawings and other instances' objects intact. A future restart may reclaim prior objects only with verifiable ownership metadata. MT5 queues object operations asynchronously. Verify failed or conflicting batches and request at most one redraw per update. [MQL5 chart objects](https://www.mql5.com/en/docs/objects)

Provide visibility toggles for structure, zones, liquidity, forecasts, planning levels and explanation verbosity. Start qualification with a 200-object and 150-closed-bar display cap per instance and a one-redraw-per-second cap. Keep active forecasts and recent confirmed events first. Degrade by dropping the oldest display-only marks, never by deleting journal data. Measure render backlog and redraw cost on time-based charts with dense event streams. Include ownership collision, timeframe-switch and user-drawing preservation tests before enabling the renderer.
