import json
import re
import subprocess
import sys
import unittest
from pathlib import Path
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[2]


class FoundationIntegrationTests(unittest.TestCase):
    def test_journal_cli(self):
        fixture = ROOT / "tests/fixtures/observation_journal.txt"
        work = ROOT / "build"
        work.mkdir(exist_ok=True)
        for encoding in ("utf-8", "utf-16", "utf-16-le"):
            with self.subTest(encoding=encoding):
                journal = work / f"journal-{uuid4()}.log"
                self.addCleanup(journal.unlink, missing_ok=True)
                journal.write_text(fixture.read_text(), encoding=encoding)
                result = subprocess.run(
                    [sys.executable, str(ROOT / "research/read_diagnostics.py"), str(journal)],
                    check=True, capture_output=True, text=True,
                )
                self.assertEqual(json.loads(result.stdout)["event_code"], "CLOSED_BAR")

    def test_phase_has_no_order_submission_or_external_code_imports(self):
        forbidden = re.compile(
            r"\b(?:OrderSend(?:Async)?|CTrade|TRADE_ACTION_[A-Z_]+|WebRequest|SocketCreate)\b"
            r"|^\s*#\s*import\b", re.MULTILINE
        )
        for source in (ROOT / "MQL5").rglob("*.mq*"):
            with self.subTest(source=source):
                self.assertIsNone(forbidden.search(source.read_text()))

    def test_mql_includes_resolve_only_within_reviewed_sources(self):
        sources = {path.resolve() for path in (ROOT / "MQL5").rglob("*.mq*")}
        for source in sources:
            for line in source.read_text().splitlines():
                if re.match(r"^\s*#\s*include\b", line):
                    with self.subTest(source=source, directive=line):
                        match = re.fullmatch(r'\s*#\s*include\s*"([^"]+)"\s*', line)
                        self.assertIsNotNone(match)
                        self.assertIn((source.parent / match[1]).resolve(), sources)

    def test_sensitive_terminal_artifacts_are_ignored(self):
        paths = ["accounts.dat", "servers.dat", "common.ini", "certificates/account.pfx",
                 "bases/example/symbols.dat", "tester/agent/cache.bin"]
        result = subprocess.run(
            ["git", "check-ignore", "--", *paths], cwd=ROOT,
            capture_output=True, text=True, check=True,
        )
        self.assertCountEqual(result.stdout.splitlines(), paths)

    def test_disabled_default_and_unconditional_gate(self):
        ea = (ROOT / "MQL5/Experts/PAX1.mq5").read_text()
        gate = (ROOT / "MQL5/Include/PAX1/Execution/Gate.mqh").read_text()
        self.assertRegex(ea, r"input\s+PaxMode\s+InpMode\s*=\s*DISABLED;")
        self.assertRegex(gate, r"Authorized\(\)\s*const\s*\{\s*return false;\s*\}")
