# PA-X1 price action rulebook

Rule version `0.2.0`. These are provisional engineering rules. No parameter optimization, entry signals or performance claims are part of this version.

## Time and data

Use the exact broker symbol and timeframe in broker-wall-clock time. The nominal close is the open plus PeriodSeconds. The actual observation and confirmation timestamps are supplied by the input event. To confirm a bar, both must be at or after nominal close. For batch warm-up, the real retrieval time stamps the entire batch. Historical evaluation still processes source bars in chronological order. Only levels established on an earlier trigger candle can qualify a later break or sweep. In research fixtures the actual observation can be deliberately delayed to test that boundary. No forming OHLC enters analysis.

A gap is the interval between one nominal close and the next open. A supplied calendar interval can declare the whole gap closed or expected open. Unclassified gaps remain UNKNOWN. Declared closures retain structural evidence across trading bars. Unexpected and unknown gaps reset forward context while keeping existing confirmed events. Missing prices are never inserted. The nominal clock does not model shortened candles or broker DST transitions without explicit calendar qualification.

## Defaults and configuration

| Parameter | Default | Units and current validation |
| --- | --- | --- |
| History D1 / H4 / H1 / M15 / M5 | 250 / 500 / 1000 / 1000 / 2000 | Closed bars, up to 5000 per stream |
| Internal left/right | 2 / 2 | Closed candles on each side, 1–12 |
| External multiplier | 2 | Applies to both windows, 2–4 |
| Equality tolerance | 0 | Integer ticks, 0–20 |
| Break buffer | 1 | Integer ticks, 0–50 |
| Prior volatility lookback | 8 | Closed candles, 3–100 |
| Independent reaction separation | 3 | Candle indices, 1–100 |
| Zone half-width factor | 0.15 | Fraction of prior mean range, greater than zero and at most 2 |
| Swing prominence | Enabled | Export dimensionless prominence when prior mean range exists |
| Calendar | Empty | Up to 128 sorted disjoint broker-time windows, format `C|YYYY.MM.DD HH:MM|YYYY.MM.DD HH:MM` for closures or `O|...` for expected-open periods |
| Session | Existing broker/session UTC offsets and minute window | Boundaries use a fixed offset per run. Equal endpoints disable the intraday session candidate layer. |

Analytical warm-up is max((left + right) × multiplier + 1, volatility lookback + 2). Storage must additionally fit that warm-up plus one volatility lookback. A gap reset can leave a previously loaded stream with insufficient contiguous evidence for a regime. The event key contains rule version, configured numeric settings, tick size and session window, instrument, timeframe, detector, scale, side, source and trigger, and reference identity. Feed/calendar manifests are required when comparing separate datasets.

## Swing and structure

Map prices to nearest integer ticks for directional comparisons. Equal prices are at most the configured tick tolerance apart. A high strictly exceeds every neighbor in the left and right windows at its scale. A low is strictly below every neighbor. A plateau member cannot be strict. If both conditions hold, emit both raw swings and promote neither into structural legs. Normalize optional prominence by the prior mean range relative to the most extreme neighboring candle, with zero when a nonzero baseline is unavailable.

Structure compares eligible highs with highs and lows with lows. A more extreme consecutive same-side pivot can replace its predecessor. An alternating pivot starts the next eligible leg. HH, LH, EH classify highs. HL, LL, EL classify lows. The external state, protected pivots and opposite-transition rules follow the [state table](MARKET_STRUCTURE_STATE_MACHINE.md).

## Break and sweep

For side +1 at a high or −1 at a low, a break requires the closed price to exceed the level by strictly more than the tick buffer in that direction. A wick beyond the buffer with no closing break is a penetration. A close beyond the buffer consumes the structural level once. A return through the buffer and a subsequent new crossing can emit one repeat-test event. A break is strong when the break candle qualifies as directional displacement in its break direction. Other closing breaks are weak. The event stores level, observed close, trigger, evidence ID and the prior structure state.

Sweep candidates require an already eligible high or low. The wick penetrates beyond the buffer and the close returns strictly to the other side of the level. Equality yields neither a sweep nor a buffered closing break. Store distance beyond the level, wick size, close position, prior regime and rejection strength. Strength is min(relevant wick ratio, directional close-location fraction away from that wick). A sweep or buffered close consumes that candidate. Price-derived candidates describe visible price behavior and carry no claim about actual order inventory.

## Candle equations

Use range = high − low, body = |close − open|, upper wick = high − max(open, close), lower wick = min(open, close) − low, and close position = (close − low)/range. The three shape ratios divide their numerator by range. Zero range yields all shape ratios zero and close position 0.5. Prior mean range is the simple mean of the last configured usable ranges before the candle. Relative range is current range divided by that prior mean. A missing or zero normalization denominator yields zero and the volatility classifier preserves UNKNOWN. Direction compares rounded open and close ticks. Overlap is interval intersection length divided by the smaller of the two ranges, or zero for a zero denominator.

| Detection | Threshold |
| --- | --- |
| Bullish / bearish rejection | Lower wick ratio ≥ 0.50 and close position ≥ 0.65, or upper wick ratio ≥ 0.50 and close position ≤ 0.35 |
| Bullish / bearish engulfing | Opposite candle direction, current body contains prior body on the tick grid and is strictly larger |
| Inside | Both extremes within prior extremes, with at least one strict inequality |
| Outside | Both extremes strictly beyond the prior extremes |
| Compression | Positive prior mean and relative range ≤ 0.65 |
| Displacement | Relative range ≥ 1.50 and body-to-range ≥ 0.60 |
| Momentum deterioration | Same nonzero direction, current body ≤ 50% of prior body, overlap ≥ 0.50 |
| Indecision | Body-to-range ≤ 0.20, including zero-range candles |

## Zones and regime

Zone half-width is max(one tick, ceil(prior mean range × zone fraction / tick) × tick). A matching same-kind overlapping zone keeps its earliest published boundaries. Completed session and daily extrema qualify only after the covered period ends and the next candle is observed. Intraday period reconstruction requires the opening and nominal ending slots. An uncovered unknown gap resets the reconstruction. Two price rejections within one half-width and separated by the configured number of bars can independently create a zone with two observed reactions. A subsequent overlap counts only when the close returns beyond the near edge and enough bar indices elapsed. Zone age derives from creation time and current observation. A support or resistance zone flips once after a buffered close beyond its far edge. A later opposite breach invalidates it. Use the terms support and resistance for candidate zones.

Demand or supply requires a two-candle overlapping base, combined width at most the prior mean range, a buffered close beyond its boundary with directional displacement, and a same-candle directional BOS or overlap with a previously reacted zone. Follow candidates as fresh, tested, partially penetrated or invalidated. A buffered close through the far edge invalidates supply and demand. Zone evidence carries source, second base identity and displacement confirmation. Candidate records express price structure only.

Directional efficiency is |last close − first close| divided by the sum of absolute consecutive close changes over the configured window. A zero path yields zero. The classifier also reports mean adjacent overlap, compression share, count of displacement candles, active boundary reactions and normalized current range. Once warmed up, relative range < 0.65 is low volatility, > 1.50 high, and the rest normal. An undefined or zero baseline keeps volatility unknown. A trend requires established directional structure, efficiency ≥ 0.35, and either positive displacement count or overlap < 0.55. A range requires ranging structure, efficiency ≤ 0.45, overlap ≥ 0.45 or compression share ≥ 0.25, and at least two boundary reactions. A protected breach in an established trend has transition precedence once the context is warmed up. Other outcomes stay unknown.

## Expected failure cases

Flat or plateau-heavy series may have no eligible pivots. Short coverage, session gaps, or late historical corrections can make the engine unready. Ticks and prices cannot establish liquidity beyond their observable price behavior. The small fixed zone and event budgets intentionally retain recent evidence. Candles do not resolve intrabar ordering. No directional conclusion overrides an unready feed.
