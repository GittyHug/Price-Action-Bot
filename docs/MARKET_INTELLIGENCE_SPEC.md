# Market intelligence specification

Each symbol/timeframe stream consumes validated chronological closed observations with exact instrument identity, nominal close, source, actual observation and confirmation. The stream preflights the incoming batch and retained overlaps before mutation. It rejects duplicate timestamps within a batch, overlap regression, forming observations, invalid OHLC, mixed identities and changed retained prices. Repeating an identical overlap is idempotent. The processed watermark advances only while appending prevalidated bars on allocated buffers. Revisions fail closed and require a new scoped replay. No previously confirmed event is rewritten.

Bar depth is bounded independently per timeframe. The event ring retains up to 1024 records, the level table 16 candidates and the zone table 24 records per stream. Old entries can be evicted. Revision detection covers the overlapping retained dates and compares OHLC and nominal timing. The stream is analytical memory, with no durable event store. Runtime recovery and cross-instance deduplication are outside the current implementation.

Readiness is orthogonal:

- HISTORICAL_ANALYSIS_READY means a valid chronology of adequate length has been processed, including native fixtures without broker trading properties.
- CONNECTED_ANALYSIS_READY additionally requires a fresh chart quote, synchronized symbol and timeframe, a known tick increment, current interval coverage, and successful history ingestion. A disconnected chart may retain historical state in memory.
- EXECUTION_DATA_READY additionally requires the established strict Phase 01 specification/quote gate, trading permission flags, an open-direction trade mode, and broker stop-order permission. The execution gate still denies order submission unconditionally.

OBSERVATION and SHADOW share one pipeline. Native slices use closed OHLC only. Initial seed and catch-up records are marked warm-up and remain eligible for local analysis. New confirmations appear in diagnostics only after successfully processing a newly observed bar. An unchanged feed incurs a bounded periodic revision check. The EA's original strict-feed diagnostics remain available independently.

The chart layer plots recent events and active zones/levels for the displayed supported timeframe, plus all five timeframe statuses. Where connected evidence is unavailable it reports that state. The renderer maintains a bounded ownership registry, embeds confirmation and source times where they differ, and deletes exact owned chart objects only. It draws no projections.
