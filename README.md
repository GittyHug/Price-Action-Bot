# PA-X1

PA-X1 is a native MetaTrader 5 Expert Advisor for per-chart observation of EURUSD, GBPUSD and USDJPY. Phase 02 adds closed-bar market intelligence for D1, H4, H1, M15 and M5. The default mode is DISABLED. Every operational mode remains hard-disarmed.

Run from the repository root in PowerShell:

```powershell
.\tools\Build-PAX1.ps1
python -m unittest discover -s tests/unit -v
python -m unittest discover -s tests/integration -v
```

The [setup guide](docs/SETUP_GUIDE.md) covers installation. See the [Phase 02 implementation report](reports/PHASE_02_IMPLEMENTATION.md) for analytical evidence and the [final Phase 01 qualification report](reports/PHASE_01_FINAL_QUALIFICATION.md) for the outstanding feed and Strategy Tester checks.
