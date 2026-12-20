# PA-X1

PA-X1 is a native MetaTrader 5 Expert Advisor foundation for per-chart observation of EURUSD, GBPUSD and USDJPY. It validates broker quotes, symbol specifications and synchronized closed H1, M15 and M5 candles. The default mode is DISABLED. Every Phase 01 mode has an unconditional execution denial and the code contains no order submission implementation.

Run from the repository root in PowerShell:

```powershell
.\tools\Build-PAX1.ps1
python -m unittest discover -s tests/unit -v
python -m unittest discover -s tests/integration -v
```

The [setup guide](docs/SETUP_GUIDE.md) covers installing the compiled EA and running the native checks. See the [final Phase 01 qualification report](reports/PHASE_01_FINAL_QUALIFICATION.md) for verification and the [project specification](docs/PROJECT_SPEC.md) for scope.
