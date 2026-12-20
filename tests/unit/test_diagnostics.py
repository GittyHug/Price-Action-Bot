import unittest

from research.read_diagnostics import parse_diagnostics


class DiagnosticTests(unittest.TestCase):
    def test_quoted_fields_and_journal_prefix(self):
        line = (
            'AA\t0\t09:00\tPAX1 (EURUSD,M5)\tPAX1,150,"fx.EURUSD","PERIOD_M5",'
            '"market_data","DATA_REJECTED","WARN","spread=1,2","bad ""quote""",1\n'
        )
        record, = parse_diagnostics(line)
        self.assertEqual(record["server_timestamp"], 150)
        self.assertEqual(record["measurements"], "spread=1,2")
        self.assertEqual(record["rejection_reason"], 'bad "quote"')
        self.assertEqual(record["configuration_version"], "1")

    def test_ignores_other_journal_messages(self):
        self.assertEqual(list(parse_diagnostics("PAX1_SELFTEST,PASS,new bar")), [])

    def test_marker_in_source_column_does_not_hide_record(self):
        journal = (
            'AA\t0\t09:00\tPAX1 (EURUSDPAX1,,M5)\tPAX1,150,EURUSD,'
            'M5,core,READY,INFO,,,1\n'
        )
        record, = parse_diagnostics(journal)
        self.assertEqual(record["event_code"], "READY")

    def test_quoted_tab_remains_in_message(self):
        journal = 'AA\t0\t09:00\tPAX1 (EURUSD,M5)\tPAX1,150,EURUSD,M5,core,READY,INFO,"a\tb",,1'
        record, = parse_diagnostics(journal)
        self.assertEqual(record["measurements"], "a\tb")

    def test_rejects_truncated_marker_row(self):
        with self.assertRaisesRegex(ValueError, "journal line 2"):
            list(parse_diagnostics("other journal data\nPAX1,150,EURUSD\n"))

    def test_rejects_invalid_timestamp(self):
        with self.assertRaisesRegex(ValueError, "invalid literal"):
            list(parse_diagnostics("PAX1,invalid,EURUSD,M5,core,READY,INFO,,,1\n"))
