# Multi-timeframe analysis

| Frame | Role |
| --- | --- |
| D1 | Broad confirmed structure |
| H4 | Broad structure and major candidate levels |
| H1 | Primary external structure and market regime |
| M15 | Intermediate structure and reactions |
| M5 | Detailed structure, candle measurements and sweep confirmation |

Each frame confirms independently. An M5 decision cannot import a developing H1 candle. Native tests replay and delay the actual confirmation time of a higher-timeframe fixture. Current snapshots carry the actual observation timestamp, per-frame watermarks, history and connection states, internal and external trend, recent structure and sweep evidence IDs, candidate zones and levels, normalized regime evidence and a deterministic explanation.

The consolidated agreement counts ready bullish and bearish external states. Both nonzero counts mark conflict. Unknown, transition and range remain visible in the frame summaries. Conflict describes differing timeframe views. Strategy eligibility is outside this phase.

Broker session assumptions belong to each run's explicit calendar. A default empty calendar classifies gaps as unknown. The existing chart/session configuration converts fixed session UTC offsets to broker-wall-clock minute windows. Record broker server and DST conventions when comparing runs. User charts may include other timeframes; the renderer keeps the five status lines and limits price-level drawing to the selected analytical frame.
