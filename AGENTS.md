# PA-X1 engineering rules

- Keep broker submission hard-disarmed in Phase 01 and require explicit user approval before starting any later phase. Require independent execution and risk qualification before an approved phase enables simulated execution or demo trading. Never use a live account for development or testing.
- Never request, store, print or commit trading passwords. Keep account caches, generated binaries and market data out of Git. Commit small synthetic fixtures under tests/fixtures when needed.
- Separate analysis, strategy proposals, risk, execution and persistence. Every event and decision must be attributable to versioned inputs and available at its recorded confirmation time. Use closed bars and preserve missingness. Never fabricate signals or logs.
- Treat risk inputs as percentage points. Apply the prohibitions and broker-specific calculation requirements in docs/RISK_POLICY.md.
- Follow docs/RESEARCH_PROTOCOL.md. Freeze and protect the chronological holdout. Keep all experiments, including failed runs, and claim performance only from reproducible evidence.
- Compile all native entry points in MetaEditor and record real warnings and errors. Record native runtime results separately from Python checks. Never claim that recovery has been verified without restart, disconnect and reconciliation evidence.
- Keep generated forecasts immutable. Append sequenced lifecycle events under the original ID and issue a new ID for a new forecast. Keep originals in evaluation, including superseded and never-confirmed forecasts. Require independent calibration before publishing probabilities.
- Preserve user-owned chart objects. Render only from attributed evidence, label provisional and projected objects, and use shared versioned rules and fixtures to qualify MT5 and Pine behavior. Keep execution in the authorized MT5 boundary.
