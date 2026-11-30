#!/usr/bin/env python3
"""Regenerate Rust 1.96's Unicode 17 completion predicate from pinned tables.

The selected upstream Cargo.toml requires Rust 1.96. Rust char::is_alphanumeric
uses the derived Alphabetic property, not just Unicode category L. The small
input retains Rust's compressed Alphabetic/N tables and exact source identity.
The runtime has no Python, Rust, or Unicode-library dependency.
"""
from __future__ import annotations

import argparse
from bisect import bisect_right
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent

FUNCTION = '''// completion_identifier_rune matches Rust 1.96 char::is_alphanumeric.
// The caller separately accepts underscore and dollar for completion words.
fn completion_identifier_rune(r rune) bool {
\tif (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`) || (r >= `0` && r <= `9`) {
\t\treturn true
\t}
\tif r < 0xaa || r > 0x10ffff {
\t\treturn false
\t}
\tcode := u32(r)
\tmut low := 0
\tmut high := completion_identifier_bounds.len
\tfor low < high {
\t\tmiddle := low + (high - low) / 2
\t\tif code < completion_identifier_bounds[middle] {
\t\t\thigh = middle
\t\t} else {
\t\t\tlow = middle + 1
\t\t}
\t}
\treturn low % 2 == 1
}
'''


def intervals(table: dict) -> list[tuple[int, int]]:
    runs, offsets = table['runs'], table['offsets']
    out = []
    for i, (start, end) in enumerate(runs):
        position = runs[i - 1][1] if i else 0
        stop = runs[i + 1][0] if i + 1 < len(runs) else len(offsets)
        for j in range(start, stop):
            following = position + offsets[j] if j + 1 < stop else end
            if j % 2 and following > position:
                out.append((position, following))
            position = following
        assert position == end
    assert len(out) == table['ranges']
    assert sum(end - start for start, end in out) == table['codepoints']
    return out


def merged_bounds(data: dict) -> list[int]:
    combined = sorted(interval for table in data['tables'].values() for interval in intervals(table))
    merged = []
    for start, end in combined:
        if merged and start <= merged[-1][1]:
            merged[-1] = (merged[-1][0], max(merged[-1][1], end))
        else:
            merged.append((start, end))
    return [value for interval in merged for value in interval]


def compressed_lookup(code: int, table: dict) -> bool:
    # Independently apply Rust's skip_search query, rather than the range decoder.
    runs, offsets = table['runs'], table['offsets']
    index = bisect_right([row[1] for row in runs], code)
    cursor = runs[index][0]
    stop = runs[index + 1][0] if index + 1 < len(runs) else len(offsets)
    total = code - (runs[index - 1][1] if index else 0)
    prefix = 0
    for _ in range(stop - cursor - 1):
        prefix += offsets[cursor]
        if prefix > total:
            break
        cursor += 1
    return cursor % 2 == 1


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--verify-all', action='store_true',
                        help='compare every Unicode scalar to Rust compressed lookup')
    args = parser.parse_args()
    data = json.loads((ROOT / 'unicode_source.json').read_text())
    bounds = merged_bounds(data)
    output = ROOT / 'unicode_d_ownership.v'
    if args.verify_all:
        for code in range(0x110000):
            if 0xd800 <= code <= 0xdfff:
                continue
            expected = any(compressed_lookup(code, table) for table in data['tables'].values())
            assert (bisect_right(bounds, code) % 2 == 1) == expected, hex(code)
        print('All 1,112,064 Unicode scalars match Rust compressed tables')
    if args.check:
        source = output.read_text()
        table = source.split('const completion_identifier_bounds =', 1)[1].split(']!', 1)[0]
        actual = [int(value, 16) for value in re.findall(r'0x([0-9a-f]+)', table)]
        assert actual == bounds, 'completion Unicode table is stale'
        function = source[source.index('// completion_identifier_rune'):]
        assert re.sub(r'\s+', '', function) == re.sub(r'\s+', '', FUNCTION), 'predicate is stale'
        assert data['source_sha256'] in source, 'source identity missing'
    else:
        lines = [
            '// Unicode 17.0.0 Alphabetic or Numeric data from Rust 1.96.0.',
            '// Copyright (c) The Rust Project Contributors; see unicode_license.txt.',
            f'// Source: {data["source_url"]}',
            f'// SHA-256: {data["source_sha256"]}',
            '// Regenerate with python3 lsphost/generate_unicode.py.',
            '// The bounds are alternating inclusive starts and exclusive ends.',
            'module lsphost', '', 'const completion_identifier_bounds = [',
        ]
        for i in range(0, len(bounds), 8):
            lines.append('\t' + ', '.join(f'u32(0x{x:04x})' for x in bounds[i:i + 8]) + ',')
        lines.extend([']!', '', FUNCTION.rstrip(), ''])
        output.write_text('\n'.join(lines))
    print(f'Unicode predicate current: {len(bounds) // 2} ranges')


if __name__ == '__main__':
    main()
