#!/usr/bin/env python3
"""Regenerate Rust 1.96 / Unicode 17 lowercase support used by rename policy."""
from __future__ import annotations

import argparse
from bisect import bisect_right
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent


def bounds(table: dict) -> list[int]:
    runs, offsets = table['runs'], table['offsets']
    out = []
    for i, (start, end) in enumerate(runs):
        position = runs[i - 1][1] if i else 0
        stop = runs[i + 1][0] if i + 1 < len(runs) else len(offsets)
        for j in range(start, stop):
            following = position + offsets[j] if j + 1 < stop else end
            if j % 2 and following > position:
                out.extend((position, following))
            position = following
        assert position == end
    return out


def compressed_lookup(code: int, table: dict) -> bool:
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


def generated(data: dict) -> str:
    lines = [
        '// Unicode 17.0.0 lowercase, Cased and Case_Ignorable data from Rust 1.96.0.',
        '// Copyright (c) The Rust Project Contributors; see unicode_license.txt.',
        '// Source: ' + data['source_url'], '// SHA-256: ' + data['source_sha256'],
        '// Regenerate with python3 agentworktree/generate_unicode.py.',
        'module agentworktree', '',
    ]
    for name, table in data['properties'].items():
        lines += ['const ' + name + '_bounds = [']
        lines += [f'\tu32(0x{value:x}),' for value in bounds(table)]
        lines += [']!', '']
    lines += ['const lowercase_ranges = [']
    for start, end, step, delta in data['lower_ranges']:
        lines += [f'\t[{start}, {end}, {step}, {delta}]!,']
    lines += [']!', '']
    return '\n'.join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--verify-all', action='store_true')
    args = parser.parse_args()
    data = json.loads((ROOT / 'unicode_source.json').read_text())
    assert data['lower_multis'] == [[0x130, 0x69, 0x307]]
    if args.verify_all:
        for table in data['properties'].values():
            limits = bounds(table)
            for code in range(0x110000):
                if 0xd800 <= code <= 0xdfff:
                    continue
                assert (bisect_right(limits, code) % 2 == 1) == compressed_lookup(code, table), hex(code)
        print('Cased and Case_Ignorable match compressed Rust tables for all 1,112,064 Unicode scalars')
    path = ROOT / 'unicode_tables_d_ownership.v'
    output = generated(data)
    if args.check:
        assert re.sub(r'\s+', '', path.read_text()) == re.sub(r'\s+', '', output), 'Unicode tables are stale'
    else:
        path.write_text(output)
    print('Rust Unicode lowercase tables are current')


if __name__ == '__main__':
    main()
