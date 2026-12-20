# PA-X1 independent Phase 01 audit

**Decision: PARTIAL.** The audited EA and self-test compile cleanly. Python checks and static execution controls pass. Native runtime assertions and representative feed integration require verified terminal output.

## Scope and evidence

The baseline was Git commit `2e24567cdf131673f421aea4b02cbdd591d275e1` on `main`. I reviewed the working tree, initial commit, EA entry points and full include tree, preset, build script and logs, diagnostics analyzer, native and Python suites, and the architecture, risk and research documentation. I rebuilt the baseline and audited versions with MetaEditor 5.0.0.6116. The build gate also checked that each compilation created its EX5.

## Critical findings

None confirmed. The checked include tree has no broker-order methods, trade wrapper, DLL or external program imports, or network execution calls. The execution gate returns false unconditionally. DISABLED starts no data processing. OBSERVATION and SHADOW can only collect data and log. BACKTEST admits only the tester and has no simulated execution route. DEMO rejects initialization. The audit launched only isolated portable copies with no saved accounts, loopback proxy settings, and terminal trading disabled. It submitted zero orders.

## High-priority findings

| Finding | Corrective action and regression evidence |
| --- | --- |
| A global candle cursor survived chart symbol changes, because MT5 reinitializes the EA without clearing its globals on chart symbol/timeframe changes. A cursor advanced on EURUSD could suppress a valid GBPUSD bar. | Keyed the cursor to the exact broker symbol, retaining the same-symbol timestamp across reinitialization and retaining each symbol's cursor when switching back. Added native tests for each transition. |
| Snapshot validation accepted a newly opened higher-timeframe interval alongside a chart quote sampled before that interval. It also accepted a whole contiguous series shifted off its timeframe grid. | Validate the current open against the timeframe grid and the chart quote as well as the common server timestamp. Record nominal closes separately from the observation timestamp. Added native regressions for a pre-interval quote and shifted H1 bars. |
| Quote age and frame selection depended on a client-calculated clock sensitive to the desktop's clock settings. The quote validator did not check the millisecond timestamp written to diagnostics. | Use the last known server quote time, read after sampling the chart quote. Use a monotonic elapsed check outside the tester to expire unchanged quotes even if the server watermark stalls. Check timestamp consistency and reject regressions within the observation run. Added native coverage for a frozen watermark, initially delayed quote, exact staleness boundary, out-of-order timestamp and recovery. |
| The baseline's native assertions and feed checks lacked runtime verdicts. Static source checks could miss transitive code outside the scanned MQL5 tree. | Added a check that every include resolves to reviewed repository source and added native mode-admission assertions. Native and feed runtime evidence remains open. |

## Medium-priority findings

| Finding | Corrective action and regression evidence |
| --- | --- |
| A diagnostic marker in the terminal source label could cause the parser to discard the actual message silently. | Parse the journal envelope before interpreting its message as CSV. Reproduced the drop with a baseline failing Python test and added a quoted-tab payload case. Both now pass. |
| Terminal account and server caches and common configuration could be staged if copied into the repository outside the ignored build directory. No such files were tracked in the baseline. | Added ignore rules for standard terminal artifacts and a Git integration regression that checks the exclusions. |
| The future state store has no atomic backend and reconciliation reads positions and orders separately. A fill between reads can make exposure inconsistent. Separate chart EAs can race despite serial events within each EA. | Documented the cross-instance writer/atomic commit requirement, failure semantics and reconciliation retry requirement. No backend or execution pathway was added. |

## Low-priority findings

- The architecture described active strategy implementations. The repository contains strategy contracts and explicitly reports that there are no evaluators. The architecture now uses that distinction consistently.
- The setup guide implied a disconnected chart could be used for feed observation. It now describes an authorized demo feed for OBSERVATION and the native self-test or local Strategy Tester for offline checks.

## Additional review results

- CopyRates places the oldest copied element at the start of the physical buffer. The existing index selection for the previous and most recent closed bars was correct. The forming bar contributes its timestamp only. No active look-ahead trading path or repainting strategy was present. Contiguous history and no-replay collection remain intentional Phase 01 constraints. [MQL5 CopyRates reference](https://www.mql5.com/en/docs/series/copyrates)
- Exact chart-symbol matching combines broker currency metadata and optional affixes with the supported FX pair set. The static and synthetic checks do not certify broker-specific symbol naming. H4, D1 and metals remain outside this runtime audit.
- Risk inputs use percentage points. The defaults and caps match the brief, and there is no sizing, division by a percent factor, or risk authorization path. The research protocol retains the chronological holdout and experiment-log requirements. No strategy evaluation or optimization ran.
- Setup IDs and cursor serialization are deterministic source-level contracts. The runtime cursor covers one loaded EA instance. Without durable state, a restart, reattachment or second instance can emit the same candle again. A broker clock rollback can also repeat timestamp keys. These are observation-only limitations.
- The previous use of the estimated clock and the symbol-switch behavior were checked against the official runtime semantics. [MQL5 program runtime](https://www.mql5.com/en/docs/runtime/running), [TimeTradeServer](https://www.mql5.com/en/docs/dateandtime/timetradeserver), [TimeCurrent](https://www.mql5.com/en/docs/dateandtime/timecurrent)

## Actual before-and-after results

| Check | Independently rebuilt baseline | Audited version |
| --- | --- | --- |
| EA compile | `Result: 0 errors, 0 warnings, 1520 ms elapsed, cpu='X64 Regular'` | `Result: 0 errors, 0 warnings, 1124 ms elapsed, cpu='X64 Regular'` |
| Native self-test compile | `Result: 0 errors, 0 warnings, 1342 ms elapsed, cpu='X64 Regular'` | `Result: 0 errors, 0 warnings, 1122 ms elapsed, cpu='X64 Regular'` |
| Python unit | 4 passed. Running the 6-test expanded suite against the original analyzer produced 5 passes and 1 error. | 6 passed |
| Python integration | 3 passed | 5 passed |
| Native assertions | 42 compiled | 58 compiled |
| Portable MT5 runtime | The process timed out during startup without assertion output. | MT5 logged that the disabled EA and self-test loaded successfully on EURUSD M5. The process timed out without EA diagnostics or assertion output. |

The first corrective build caught a variable-shadowing warning. Renaming the EA's global quote-age object eliminated it. All compile counts shown above are actual MetaEditor output. Native assertion counts are counts in the source and are separate from runtime results.

The isolated configurations used no production terminal credentials. The audited portable terminal also logged a MetaEditor update notice in that portable copy. The separate installed MetaEditor compile logs show the clean builds above. No authenticated broker-feed test or representative local Strategy Tester run completed. Actual pass and fail counts for the native assertions are unknown.

## Git provenance

The baseline hash is above. The audit commit hash can be resolved from the checkout with `git log -1 --format=%H -- reports/PHASE_01_AUDIT.md`.
