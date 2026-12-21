# Research protocol

Before developing a strategy, register the hypothesis, eligible instruments, broker feed, clock, sample window, target markets, costs, parameters and predeclared evaluation metrics. Split data chronologically into development, validation and untouched final holdout windows. Record exact timestamp boundaries and the handling of open trades, feature warm-up and overlapping labels at boundaries. Never randomly shuffle time series. Restrict selection and parameter tuning to the development and validation windows. Freeze code, parameters, costs, metrics and acceptance thresholds before accessing the final holdout. If the holdout informs changes, retire it and obtain a fresh untouched interval.

Record provider, server timezone and DST, symbol mapping, contract rules, tick provenance, missing intervals, outliers and spread coverage. Keep a manifest of timestamps, file hashes, broker and terminal build, code commit, preset, tester model and accessible data location. Store large raw datasets outside Git. Repository fixtures must be small and synthetic or suitable for redistribution.

For execution research, use MT5's Every tick based on real ticks model and flag missing or synthesized sections. Check that signals, pivots and labels are available at the decision instant. Closed candle open time and confirmation time are separate values. Assess each strategy on its own before evaluating overlap and portfolio interactions.

Use walk-forward validation with training dates strictly before each forward window. Run parameter sensitivity near selected settings and stress spread, commission, swaps, slippage and fills. Record all runs, including discarded variants, with inputs, software version, data manifest, costs and results. Report sample sizes, turnover, exposure, drawdown and uncertainty intervals that account for dependence in time. Describe failure cases and regime sensitivity. No profitability optimization is authorized in Phase 01.

## Phase 02 event qualification

Version the [parameter rulebook](PRICE_ACTION_RULEBOOK.md) and broker calendar with each run. Preserve closed-bar observation times and distinguish source-bar location from actual confirmation. Compare full chronological evaluation with one-bar replay and require invariant records after each appended bar. Include missing and revised history, equality, outside-bar ambiguity, protected-level failure and delayed higher-timeframe evidence. Historical warm-up is analytical context. Evaluate profitability only in a separately authorized phase.

## Conditional forecast evaluation

Freeze the point-in-time forecast and follow its original horizon. Select evaluation price side, confirmation rules, target completion, overlap handling, intrabar tie rules and censoring policy before the run. When multiple barriers fall within an OHLC bar, use ordered tick evidence or mark the outcome ambiguous and report its frequency. Report each metric's denominator, missing data, event counts and uncertainty. Record a forecast's supersession as a lifecycle event and retain the original in the study cohort. A revised prediction receives a different ID and its own outcome.

| Metric | Evaluation |
| --- | --- |
| Directional accuracy | Compare frozen bias to a prespecified price-change label at each horizon from issuance. Report neutral and abstention coverage. |
| Confirmation, invalidation and completion | Report confirmation and invalidation over eligible issued forecasts, split invalidation before and after confirmation, and report target completion both overall and conditional on confirmation. Report forecasts that never confirm as their own cohort. |
| Time to event | Measure bars and elapsed time from issuance to confirmation or invalidation. Report expiry, censoring and no-event observations. |
| Favorable and adverse excursion | For confirmed scenarios use the documented reference price, side and path through the horizon or chosen terminal event. Separate confirmed forecast excursions from simulated trade outcomes. |
| Stability | Measure supersession frequency, conditional bias changes and movement of entry, invalidation and target levels between successive forecasts under versioned rules. |
| Breakdown and baselines | Stratify by symbol, regime and horizon, preserving chronological out-of-sample windows. Compare against predeclared simple baselines such as persistence of the prior signed return and a neutral/no-change forecast using matching eligibility and timestamps. Report coverage when baseline abstention differs. |
| Future probability calibration | Permit probabilities only after separate historical calibration and independent, chronological validation. Report reliability by bin with sample counts, proper scores such as Brier or log loss, and comparison with a base-rate baseline. Keep the final holdout untouched until frozen evaluation. |
