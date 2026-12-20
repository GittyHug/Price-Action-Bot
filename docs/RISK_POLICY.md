# Risk policy

| Input | Default and Phase 01 ceiling |
| --- | --- |
| Per-trade risk | 0.10% |
| Aggregate risk | 0.50% |
| Daily equity loss | 1.00% |
| Peak equity drawdown | 5.00% |
| Concurrent positions | 3 |
| Positions per broker symbol | 1 |

Inputs are percentage points. The value 0.10 means 0.10 percent, equivalent to the fraction 0.001. The contract requires positive finite limits, per-trade risk at most aggregate risk, and daily loss at most peak drawdown. The two position limits are positive integers under their ceilings.

Phase 01 validates inputs only. A future qualified risk engine must use the broker's profit and margin calculation APIs, costs, protective stop prices and volume steps. Round size down to allowed volume and reject any setup whose minimum permissible volume would exceed budget. Reserve exposure for pending orders and reconcile against broker state. Establish a documented equity-day boundary and persist daily and peak equity references and lockouts.

Martingale, grids for recovery, uncontrolled averaging down, automatic post-loss risk increases, trades without protective stops, forced trade frequency and bypasses for the minimum volume rule are prohibited.
