#!/usr/bin/env python3
"""Map every rank-24 function to its concrete native SDK implementation."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

NOTES = {
    'L19:error': 'All six WIT recoverable error variants retain their exact payloads. Errorless variants drop the unused wire payload; ABI traps remain distinct native errors.',
    'L135:wit_status_menu': 'The native ABI shares the exact action/separator/header variant definitions. Each action field and header label is copied into an independent owned value.',
    'L412:diagnostic_in': 'All related-information messages and locations survive conversion. Only unnecessary/deprecated tags become SDK booleans; unknown tags are ignored as in the source.',
    'L736:diagnostic_to': 'SDK booleans produce the ordered unnecessary/deprecated tags, and related messages, locations, severity and optional code/source are retained.',
    'L1230:event': 'Known wire variants convert directly; action source names use the imported SDK mapping. The native additive-event decoder preserves unknown/malformed data and full u64 identifiers.',
    'L1252:__new': 'The generic native Invocation borrows both its Client and invocation token for the call lifetime. The InvocationRef identifies the host-owned invocation; the view never releases it.',
    'L1537:events': 'The consuming method transfers the ResponseStream owner into EventStream. Native support also implements the imported SSE parser, queues, timeout/EOF distinction and resource cleanup.',
    'L1583:drop': 'The explicit SDK close ignores its error as the Rust Drop body does. The imported WIT resource release follows it exactly once. Both host close/release operations must be idempotent, as in the source.',
    'L1649:setting_bool': 'Exact lowercase true/false parsing, without whitespace, JSON coercion or a default value.',
    'L1654:setting_string': 'The source strips one opening/closing quote and uses the permissive SDK unescape helper; this intentionally does not substitute a strict JSON-string decoder.',
    'L1661:setting_number': 'Rust decimal FromStr syntax, signed zero, underflow, NaN/infinity spellings and overflow to infinity are retained; trailing text and whitespace are rejected.',
    'L1691:arg': 'The builder consumes Command and appends an owned copy of its borrowed argument.',
    'L1697:args': 'The native builder accepts a borrowed string array and appends owned copies in source order. V names it with_args to keep the args data field unambiguous.',
    'L1707:env': 'The consuming with_env builder preserves duplicate environment entries and order; validation remains the host spawn operation, exactly as in this SDK facade.',
    'L1856:transform_selections': 'Selections are read once. Each of two attempts reads a fresh document, transforms each original range, skips equal text and submits even an empty edit list. Only typed Stale errors retry; the second Stale and other errors propagate. FnMut backing state is an explicit exclusively borrowed SelectionTransform interface.',
}


def generate():
    inventory = rust_inventory((ROOT / 'reference/openidea_plugin_host.rs').read_text())
    names = json.loads((ROOT / 'sdkhost/native_mapping.json').read_text())
    expected = {item['id'] for item in inventory['functions']}
    if set(names) != expected:
        raise ValueError(f'Function map differs from source: missing={expected-set(names)}, extra={set(names)-expected}')
    symbols = {}
    for path in sorted((ROOT / 'sdkhost').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': symbol['symbol']})

    def target(name):
        hits = symbols.get(name, [])
        if len(hits) != 1:
            raise ValueError(f'Expected exactly one definition of {name}, found {hits}')
        return hits[0]

    functions = []
    for item in inventory['functions']:
        source_id = item['id']
        row = {'rust_id': source_id, 'status': 'translated', 'targets': [target(names[source_id])]}
        if source_id in NOTES:
            row['notes'] = NOTES[source_id]
        if item['name'] == 'event' and item['scope'] and item['scope'][0]['name'] == 'imp':
            row['targets'] += [target('event_from_other'), target('decode_other_event')]
            row['notes'] = 'Direct event variants and action source parsing are native. Additive events use the native typed SDK decoder, retaining unknown/malformed payloads and full-width integers.'
        if source_id == 'L1856:transform_selections':
            row['targets'] += [target('Document.text_in'), target('text_offset')]
        if source_id == 'L1661:setting_number':
            row['targets'].append(target('parse_rust_float'))
        if source_id == 'L1654:setting_string':
            row['targets'].append(target('unescape_json'))
        functions.append(row)

    declarations = []
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        declarations.append({'rust_id': item['id'], 'status': 'translated', 'targets': [target(item['name'])]})

    external = []
    abi = json.loads((ROOT / 'sdkhost/abi_contracts.json').read_text())
    for name, contract in abi.items():
        fallible = contract['return'].startswith('!')
        external.append({
            'rust_symbol': 'generated openidea:plugin@1.0.0 WIT import used by imp::' + name,
            'reason': 'The generated component ABI and actual IDE service live outside the selected SDK host facade. Its native source-local conversion and wrapper are implemented separately.',
            'behavior': 'Explicit failed error naming the unavailable ABI import.' if fallible else 'Explicit panic naming the unavailable infallible ABI import; no synthetic successful value.',
            'targets': [target('missing_' + name)],
        })
    external.append({
        'rust_symbol': 'generated WIT resource Drop imports',
        'reason': 'The underlying component/native host owns the resource table. Each native SDK resource retains that host context and invokes its typed release boundary once.',
        'behavior': 'Explicit panic naming the resource kind and identifier when no release adapter is installed.',
        'targets': [target('missing_release_resource')],
    })
    return {
        'schema': 1,
        'source': 'sdk/rust/openidea-plugin/src/host.rs',
        'upstream_commit': UPSTREAM_COMMIT,
        'module': 'sdkhost',
        'comment_ledger': 'sdkhost/source_comments.v',
        'ownership': 'Requires v -ownership. Client owns an Arc-backed typed host context; Project, TextEditor, Task, Child, Connection, WebSocket, ResponseStream and Loopback uniquely own their resource ids and retain their Client. Invocation borrows a call lifetime. DTOs own their fields; inputs borrow them and conversions retain independent copies. Command builders and SSE transfer consume their source owners.',
        'functions': functions,
        'declarations': declarations,
        'external_placeholders': external,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    content = json.dumps(generate(), ensure_ascii=False, indent=2) + '\n'
    path = ROOT / 'sdkhost/translation.json'
    if args.check:
        if not path.is_file() or path.read_text() != content:
            print('sdkhost/translation.json is stale', file=sys.stderr)
            return 1
    else:
        path.write_text(content)
    print('sdkhost translation mapping is current')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
