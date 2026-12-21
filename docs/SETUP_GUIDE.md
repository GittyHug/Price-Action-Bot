# Windows setup

Install MetaTrader 5 with MetaEditor, Git and Python 3.10+ if needed. Phase 01 has no Python package, paid data or AI service dependency. The deployment data directory can differ from the install folder. Identify it using File → Open Data Folder in the intended terminal. The matching folder's origin.txt identifies its installation path.

## Build

From the checkout run:

```powershell
.\tools\Build-PAX1.ps1
# Optional when MetaEditor is installed elsewhere
.\tools\Build-PAX1.ps1 -MetaEditor 'D:\MT5\MetaEditor64.exe'
```

The build writes compile logs to build and EX5 files alongside both sources. MetaEditor also supports opening the sources from the checkout and pressing F7. The project keeps headers in MQL5/Include/PAX1 and references them relative to each entry point. [MetaQuotes compilation guide](https://www.mql5.com/en/book/intro/edit_compile_run)

## Attach in observation mode

1. For feed observation, use an authorized demo data connection. For offline checks, use the native self-test or the Strategy Tester with local history. Leave Algo Trading off and choose File → Open Data Folder.
2. Copy MQL5/Experts/PAX1.ex5 into the terminal data folder's MQL5/Experts. To run the checks, also copy MQL5/Scripts/PAX1SelfTest.ex5 into MQL5/Scripts.
3. Refresh Navigator and open the broker's EURUSD, GBPUSD or USDJPY chart at any timeframe. Attach PAX1 from Expert Advisors.
4. In Inputs set InpMode to OBSERVATION or load config/Observation.set. The EA validates the attached chart symbol against broker currency metadata. For a strict affix match, enter the exact prefix and suffix. Set the two UTC offsets when interpreting a restricted session window.
5. Check the on-chart data readiness and hard-disarmed status. Use the Experts tab to inspect DATA_READY, CLOSED_BAR and any DATA_REJECTED reasons. A fresh quote and enough aligned history on all three frames are required.

Run PAX1SelfTest from Navigator → Scripts on an isolated offline chart and save the summary and assertion lines from the Experts tab. The test creates no trade requests and requires no login. For a local Strategy Tester observation run, select PAX1, a supported symbol with cached ticks and the BACKTEST input. Broker execution and simulated execution are both disarmed in this phase.

For portable offline qualification, use a separate folder with the MT5 executable and compiled scripts. An isolated chart may need the local Default market symbol definitions and cached history for the selected chart before the startup script dispatches. Bring over only market-data cache files for the intended symbols. Start the portable terminal with no account credentials and a loopback-only proxy configuration. The [platform startup reference](https://www.metatrader5.com/en/terminal/help/start_advanced/start) documents the StartUp script, symbol, timeframe and shutdown options.

The self-test writes a receipt to MQL5/Files/PAX1SelfTest.log. PAX1HistoryProbe takes an explicit InpAsOf server-wall-clock datetime and records cached OHLC series and locally available specifications for EURUSD, GBPUSD and USDJPY. Compare a historical weekday with a weekend timestamp. The probe does not construct or inject quotes. The separate PAX1Qualification EA is a tester-only wrapper around the self-test. MetaTrader may still require a tester account environment even with local history.

For the Phase 02 native checks, also copy PAX1IntelligenceTest.ex5 to MQL5/Scripts and run it on an isolated chart. Save PAX1IntelligenceTest.log from MQL5/Files. For authorized feed observation, the PAX1 inputs expose per-frame history depths, rule settings and visibility for structure, zones, liquidity and status. See the [rulebook](PRICE_ACTION_RULEBOOK.md) for the broker-calendar syntax and warm-up requirements.

Read exported or local Experts journal logs using:

```powershell
python research/read_diagnostics.py 'C:\path\to\MQL5\Logs\YYYYMMDD.log'
```

[MetaTrader data folders and platform start](https://www.metatrader5.com/en/terminal/help/start_advanced/start)
