# Market structure state machine

The engine processes closed candles in availability order. It evaluates penetrations against the levels available before that candle, then confirms any pivots for which the candle completes the right window. A break candle must open at or after the nominal close of the candle that made the reference eligible. Its observation time can match the reference's observation time during catch-up, when the terminal returns both candles in one batch. A new pivot cannot be broken by its own confirmation candle.

Each scale tracks the last eligible high and low, their same-side progression, the newest pivot's side, and the most recent alternating low and high. A consecutive same-side high replaces the eligible high only when it is more extreme. The low rule is symmetric. A confirmed raw pivot is retained as evidence even when it is ineligible for structural promotion. Both scales run independently. External windows are twice as wide as internal windows under the baseline. External progression governs the reported trend.

| Current state | New evidence | Next state |
| --- | --- | --- |
| UNKNOWN or RANGING | Eligible HH and HL | BULLISH, protected low is the latest eligible low |
| UNKNOWN or RANGING | Eligible LH and LL | BEARISH, protected high is the latest eligible high |
| UNKNOWN or RANGING | Two classified legs with non-directional progression | RANGING |
| BULLISH | An eligible higher low closes its confirmation window and stays above the unbroken protected low | BULLISH, advance protected low |
| BEARISH | An eligible lower high closes its confirmation window and stays below the unbroken protected high | BEARISH, advance protected high |
| BULLISH | Subsequent close beyond protected low by the break buffer | TRANSITION toward BEARISH |
| BEARISH | Subsequent close beyond protected high by the break buffer | TRANSITION toward BULLISH |
| TRANSITION | Both eligible legs were confirmed after the CHoCH, and both progress in the candidate direction | Establish candidate trend and protect its eligible opposite-side pivot |
| TRANSITION | Later close reclaims the broken level beyond the buffer in the original direction | Failed transition, return to the prior trend and protect the current eligible opposite-side pivot when it is still on the protected side of price |
| Any | Missing or unknown interval | UNKNOWN for new evaluations after the gap, with confirmed history retained |
| Any | Other evidence, including a single opposite leg or wick penetration | Retain state |

Every eligible structural level can emit one BOS. Breaking a protected level may also emit one CHoCH. A later close crossing the same broken level records a repeat test only once. Equal moves use the configured tick tolerance. A simultaneous raw high/low pivot emits both swing observations and neither advances the alternating structural legs.
