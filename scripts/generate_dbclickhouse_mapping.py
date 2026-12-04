#!/usr/bin/env python3
"""Regenerate rank-42 ClickHouse source accounting and exact comment ledger."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-db/src/clickhouse.rs'
SNAPSHOT = ROOT / 'reference/ide_db_clickhouse.rs'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    if len(data) != 81004 or data.count(b'\n') != 1741 or audit.digest(data) != '07faa9b76232f6ec0c910c4b4261a9c940ad76553a7087ca962a8f0a04c3dedd':
        raise SystemExit('rank-42 snapshot differs from the pinned top100 source')
    inventory = audit.rust_inventory(data.decode())
    symbols = {}
    for path in sorted((ROOT / 'dbclickhouse').glob('*.v')):
        for item in audit.v_symbols(path.read_text()):
            symbols[item['symbol']] = str(path.relative_to(ROOT))

    def target(symbol):
        if symbol not in symbols:
            raise SystemExit('missing native symbol: ' + symbol)
        return {'file': symbols[symbol], 'symbol': symbol}

    methods = {'session', 'initialize', 'ping', 'release_console', 'close', 'is_closed', 'client',
               'request', 'execute', 'execute_from', 'execute_in_console', 'execute_request',
               'workspace_rows', 'kill', 'redact_error', 'server_error'}
    helpers = {'read_request', 'reply', 'server', 'source', 'property', 'request_url', 'query_value',
               'decode', 'decode_from', 'assert_stateless_requests_overlap'}
    extras = {
        'connect': ['connect_with_services'],
        'session': ['SessionLease', 'SessionLease.drop', 'new_session_slot'],
        'execute_request': ['ClickhousePool.execute_request_control', 'ClickhousePool.fetch', 'request_error'],
        'workspace_rows': ['ClickhousePool.workspace_request', 'ClickhousePool.workspace_fetch', 'next_workspace_event'],
        'line': ['raw_array', 'JsonWireParser.skip_raw_value', 'decoded_string', 'header_strings'],
        'request': ['saturated_add'],
        'http_error': ['HttpFailure'],
        'server_error': ['status_reason'],
    }
    functions = []
    for item in inventory['functions']:
        name = item['name']
        if item['is_test']:
            symbol = name if name in helpers else 'test_' + name
        elif name in methods:
            symbol = 'ClickhousePool.' + name
        elif name in {'push', 'line', 'finish'}:
            symbol = 'RowReader.' + name
        elif name == 'new':
            symbol = 'new_row_reader'
        else:
            symbol = name
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]}
        if not item['is_test']:
            entry['targets'] += [target(x) for x in extras.get(name, ())]
        if name in {'read_request', 'reply', 'server', 'request_url', 'query_value'}:
            entry['notes'] = 'The source loopback wire-server helper is adapted at the typed reqwest transport primitive boundary. It captures actual selected-source Request construction and provides ordered streamed HTTP events; it does not claim TCP/TLS interoperability.'
        if name in {'clickhouse_live_http_session_settings', 'clickhouse_cloud_transport'}:
            entry['notes'] = 'The source opt-in external-server test is translated as a deterministic transport-adapter scenario retaining its SQL/session/result contracts. It is not reported as a live ClickHouse Cloud or disposable-server validation.'
        if name == 'connect':
            entry['notes'] = 'connect installs explicit unavailable imported services; connect_with_services retains all native option/TLS/config/startup/session policy. dbconn.Setup has already normalized source properties and split startup statements, matching the selected-source input boundary.'
        if name == 'session':
            entry['notes'] = 'The owned lease replaces MutexGuard. Capacity-one channels serialize sessions; Arc retains slots and owner state. Initialization deadlines and cancellation are checked natively.'
        if name == 'execute_request':
            entry['notes'] = 'Native polling preserves biased cancellation, response inactivity deadlines, headers, streaming, result timing and independent KILL. Transport callbacks only create/poll/release HTTP resources and return typed events.'
        if name == 'workspace_rows':
            entry['notes'] = 'Consumer is an exclusively borrowed native interface. The selected source keeps its independent 25-second budget, byte bound, format checks, KILL on every fetch/consumer failure, and original-error redaction.'
        if name == 'line':
            entry['notes'] = 'RawValue parsing preserves exact non-string lexemes and uses an iterative unlimited-depth syntax stack. Header/string-cell decoding separately validates Unicode surrogate pairs; skipped and excess array rows stay unparsed.'
        functions.append(entry)
    declarations = []
    constants = {'FORMAT': 'format', 'DEFAULT_READ_TIMEOUT': 'default_read_timeout', 'SESSION_LOST': 'session_lost', 'LIMIT': 'prefix_limit', 'ONE': 'one'}
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        symbol = constants.get(item['name'], item['name'])
        declarations.append({'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]})
    dependencies = [
        {'rust_symbol': 'reqwest::{Client,RequestBuilder,Response,Url,Certificate,Identity}; ide_http::client::with_proxy; ide_core::proxy_settings::proxy',
         'reason': 'HTTP/TLS/proxy, URL normalization and certificate parsing belong to imported crates/services, not the selected ClickHouse implementation.',
         'behavior': 'Explicit Services retain TransportContext through Arc. Client and request identities have independent owned lifetimes and exactly-once close hooks. Poll emits connected/header/chunk/EOF or a structured URL-free error; native V owns all ClickHouse policy/timers. Unconfigured fallible callbacks return named unavailable errors. No actual HTTP/TLS/proxy adapter is installed by default.',
         'targets': [target(x) for x in ['Dependencies', 'Services', 'TransportContext', 'ClientConfig', 'TransportEvent', 'NativeClient', 'NativeClient.drop', 'Client', 'Exchange', 'Exchange.drop', 'Exchange.next', 'missing_endpoint', 'missing_ca', 'missing_identity', 'missing_open', 'missing_request', 'missing_poll']]},
        {'rust_symbol': 'ide_ssh::expand',
         'reason': 'Home/path expansion belongs to the imported SSH service.',
         'behavior': 'Services.expand_path returns an owned path; selected read_pem performs native file reading and source error wrapping. An unconfigured path adapter reports unavailable.',
         'targets': [target('missing_expand')]},
        {'rust_symbol': 'crate::split::clickhouse_keyword',
         'reason': 'Leading keyword parsing is implemented in the sibling split.rs outside the selected source.',
         'behavior': 'A native compatibility helper preserves Unicode whitespace/BOM handling, nested block comments, line comments and unquoted ASCII words. session_set_statement retains the selected SET DEFAULT ROLE exception.',
         'targets': [target('clickhouse_keyword')]},
    ]
    mapping = {
        'source': SOURCE, 'upstream_commit': audit.UPSTREAM_COMMIT,
        'source_sha256': audit.digest(data), 'source_counts': inventory['summary'],
        'ownership': 'Requires v -ownership and -no-skip-unused. Pool/client/slot/transport contexts have explicit Arc owners, owning guards return session snapshots, request resources close exactly once, and no raw owner pointer is retained. dbconn supplies owned source/setup/result/cancellation records; dbsql supplies ClickHouse identifier quoting.',
        'functions': functions, 'declarations': declarations,
        'external_placeholders': dependencies,
        'comment_ledger': 'dbclickhouse/source_comments.v',
    }
    outputs = {
        ROOT / 'dbclickhouse/source_comments.v': audit.comment_ledger({'module': 'dbclickhouse', 'source': SOURCE, **inventory}),
        ROOT / 'dbclickhouse/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, text in outputs.items() if not path.exists() or path.read_text() != text]
        if stale:
            raise SystemExit('stale dbclickhouse accounting: ' + ', '.join(stale))
    else:
        for path, text in outputs.items(): path.write_text(text)
    print(f"dbclickhouse {'current' if args.check else 'generated'}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")


if __name__ == '__main__':
    main()
