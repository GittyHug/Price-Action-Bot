# Detector reference

| Record | Availability and evidence |
| --- | --- |
| SWING | Source pivot and actual right-window closure/observation. Separate internal and external records and explicit dual-pivot ambiguity. |
| PROGRESSION | Confirming pivot and the previously eligible same-type pivot ID and price. |
| BOS / WICK / REPEAT_TEST | Earlier structural pivot ID, original level, subsequently observed candle, penetration or close, and strength. |
| CHOCH / TRANSITION_CONFIRMED / TRANSITION_FAILED | Prior state, protected reference and later confirmation or reclaim from the state machine. |
| ZONE / ZONE_REACTION / ZONE_FLIP / ZONE_INVALID | Zone bounds, age derivable through timestamps, observed independent reactions and lifecycle progression. |
| SWEEP | Earlier liquidity candidate ID, direction, bar wick, close location, penetration, prior evaluated regime and magnitude. |
| CANDLE | Measured candle flags with a closed trigger. Pattern classes may coexist. |
| BASE_ZONE | First base candle, second base identity, ranges and the later displacement trigger. |
| GAP | Explicit classification according to the stream calendar. |

The snapshot also exposes structure, separate regime and volatility, evidence IDs, and current support/resistance and supply/demand candidates. Prior swing, equal-level, range, daily and session levels are candidates for sweeps. The [rulebook](PRICE_ACTION_RULEBOOK.md) specifies exact thresholds and timestamps.
