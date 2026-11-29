#!/usr/bin/env python3
"""Rank tracked Rust and TypeScript source files by bytes, largest first.

Generated sources, declarations and TSX are included. Tests, fixtures and test
harnesses are excluded using the audited policy in source.json. Production code
that implements testing features remains eligible. The path breaks size ties
deterministically. Output contains exactly 100 records, each with rank, bytes,
logical lines and source-relative path (tab separated).
"""

from pathlib import Path
import argparse
from fnmatch import fnmatchcase
import json
import subprocess


SOURCE_INFO = Path(__file__).resolve().parent.parent / "source.json"


def is_test_source(path: str, policy: dict) -> bool:
    """Classify a tracked path without treating the word 'test' as a substring.

    Exact exceptions retain verified product implementations such as XCTest
    configuration discovery. Inline Rust unit tests do not exclude their
    surrounding production file.
    """
    if path in policy["production_exceptions"]:
        return False
    parts = Path(path).parts
    return (
        path in policy["paths"]
        or parts[0] in policy["root_directories"]
        or any(part in policy["directory_segments"] for part in parts[:-1])
        or any(fnmatchcase(parts[-1], pattern) for pattern in policy["filename_patterns"])
    )


def rank_sources(source: Path) -> list[tuple[int, int, str]]:
    ranking = json.loads(SOURCE_INFO.read_text(encoding="utf-8"))["ranking"]
    tracked = subprocess.check_output(["git", "-C", str(source), "ls-files", "-z"])
    records = []
    for encoded_path in tracked.split(b"\0"):
        if not encoded_path:
            continue
        path = encoded_path.decode("utf-8")
        if Path(path).suffix.lower() not in ranking["extensions"]:
            continue
        if is_test_source(path, ranking["test_exclusions"]):
            continue
        data = (source / path).read_bytes()
        lines = data.count(b"\n") + int(bool(data) and not data.endswith(b"\n"))
        records.append((len(data), lines, path))
    return sorted(records, key=lambda record: (-record[0], record[2]))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="depth-one upstream Git checkout")
    parser.add_argument("--output", type=Path, default=Path("top100.txt"))
    args = parser.parse_args()
    records = rank_sources(args.source)
    if len(records) < 100:
        raise SystemExit(f"Expected at least 100 sources, found {len(records)}")
    args.output.write_text("".join(
        f"{rank}\t{size}\t{lines}\t{path}\n"
        for rank, (size, lines, path) in enumerate(records[:100], 1)
    ), encoding="utf-8")
    print(f"Ranked {len(records)} sources; first: {records[0][2]}")


if __name__ == "__main__":
    main()
