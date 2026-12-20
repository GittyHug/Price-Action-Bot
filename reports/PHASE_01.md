# PA-X1 Phase 01 verification

## Environment

The project started in an empty Windows workspace. Git was initialized on main at the workspace root. The operating system is Windows 11 x64 build 26100. Git 2.56.1.windows.2 and Python 3.12.8 are available. MetaTrader and MetaEditor are build 6116 in `C:\Program Files\MetaTrader 5`. MetaEditor64.exe is the compiler entry point. The installed terminal's data directory is `%APPDATA%\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075`, confirmed via origin.txt.

## Implemented files

- `MQL5/Experts/PAX1.mq5` and `MQL5/Scripts/PAX1SelfTest.mq5` provide the EA and self-test.
- `MQL5/Include/PAX1/` contains 12 headers for configuration, market feeds, validation, diagnostics, typed intelligence and strategy contracts, risk policy, disarmed execution, persistence and reconciliation.
- `config/Observation.set`, `tools/Build-PAX1.ps1` and `research/read_diagnostics.py` provide an input preset, native build and journal analyzer.
- `tests/unit/test_diagnostics.py`, `tests/integration/test_foundation.py` and `tests/fixtures/observation_journal.txt` provide Python checks and a synthetic log fixture.
- README, CHANGELOG, AGENTS, .gitignore and the seven required guides under docs cover the repository, workflow, phase boundaries and research requirements.

## Actual MetaEditor results

```text
PAX1.mq5
Result: 0 errors, 0 warnings, 1123 ms elapsed, cpu='X64 Regular'

PAX1SelfTest.mq5
Result: 0 errors, 0 warnings, 1346 ms elapsed, cpu='X64 Regular'
```

Both EX5 files were generated. Full compiler logs are in the ignored build directory.

## Actual tests and acceptance

**Decision: PARTIAL.** The source, build, documentation and hard-disarm checks passed. The native runtime and broker-feed acceptance checks lack verdicts.

| Suite | Actual result |
| --- | --- |
| Python unit | 4 passed |
| Python integration | 3 passed |
| Native self-test | 42 assertions compiled. MT5 reported `script PAX1SelfTest (EURUSD,M5) loaded successfully`. Neither isolated launch produced assertion output or a summary. Pass and fail counts are unverified. |
| Observation and Strategy Tester integration | No verified successful feed run. The isolated startup reported loading the EA, without EA diagnostics. |

The Python integration suite initially failed when the Windows sandbox denied writes in the system temporary directory. With its generated fixture journals placed under the workspace build directory, the suite passed.

## Safety and limitations

The default is DISABLED, execution authorization always returns false, and the static source checks found no order submission APIs, trade wrapper or external imports in PA-X1. The installed terminal was not launched. The test used a separate portable terminal without account credentials and with loopback proxy configuration. No live or demo orders were submitted. No strategies or fabricated signals were used, and no profitability optimization ran.

The policy validator does not size or authorize positions. The persistence and reconciliation interfaces have no durable implementation. Runtime deduplication is per attached EA instance. The observation session uses fixed UTC offsets. End-to-end acceptance with a representative feed and restart/reconciliation qualification remain open.

For installation and observation mode, see [Setup](../docs/SETUP_GUIDE.md). For verification steps, see [Test plan](../docs/TEST_PLAN.md).
