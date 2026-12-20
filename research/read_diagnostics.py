"""Extract PA-X1 CSV diagnostics from MetaTrader journal files as JSON Lines."""

import argparse
import csv
import io
import json
import sys
from pathlib import Path

FIELDS = (
    "server_timestamp", "symbol", "timeframe", "component", "event_code",
    "severity", "measurements", "rejection_reason", "configuration_version",
)


def read_journal(path):
    data = path.read_bytes()
    if data.startswith((b"\xff\xfe", b"\xfe\xff")):
        return data.decode("utf-16")
    if b"\x00" in data[:128]:
        return data.decode("utf-16-le")
    return data.decode("utf-8-sig")


def parse_diagnostics(journal):
    for line_number, line in enumerate(io.StringIO(journal), 1):
        # MT5 prefixes severity, status, time and source. Tabs in the message
        # belong to its CSV payload.
        fields = line.split("\t", 4) if not line.startswith("PAX1,") else [line]
        if len(fields) not in (1, 5) or not fields[-1].startswith("PAX1,"):
            continue
        try:
            cells = next(csv.reader([fields[-1]], strict=True))
            if len(cells) != len(FIELDS) + 1:
                raise ValueError("wrong number of fields")
            record = dict(zip(FIELDS, cells[1:], strict=True))
            record["server_timestamp"] = int(record["server_timestamp"])
        except (ValueError, csv.Error) as error:
            raise ValueError(f"journal line {line_number} has invalid diagnostics: {error}") from error
        yield record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("journal", type=Path)
    args = parser.parse_args()
    try:
        for record in parse_diagnostics(read_journal(args.journal)):
            print(json.dumps(record))
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
