#!/usr/bin/env python3
"""Regenerate the reviewed rank-40 source map and exact source-comment ledger."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-host/src/plugins/ui_points.rs'
SNAPSHOT = ROOT / 'reference/ide_host_plugins_ui_points.rs'


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    if len(data) != 81973 or data.count(b'\n') != 1878 or hashlib.sha256(data).hexdigest() != '4f359fb822ba04b918ad7a9520c6810bfc541ded1372b774b1726c2d476fa7bf':
        raise SystemExit('rank-40 snapshot differs from the pinned source')
    inventory = audit.rust_inventory(data.decode('utf-8'))
    definitions = {}
    for path in sorted((ROOT / 'pluginuipoints').glob('*.v')):
        for definition in audit.v_symbols(path.read_text()):
            definitions[definition['symbol']] = str(path.relative_to(ROOT))
    def target(symbol):
        if symbol not in definitions:
            raise SystemExit('missing native symbol: ' + symbol)
        return {'file': definitions[symbol], 'symbol': symbol}
    aliases = {
        'L401:expecting': 'Properties.expecting',
        'L405:visit_map': 'Properties.visit_map',
        'L457:accepts': 'SettingSchema.accepts',
        'L1842:package_with_catalogs': 'package_with_catalogs',
    }
    functions = []
    for item in inventory['functions']:
        symbol = aliases.get(item['id'], ('test_' if item['is_test'] else '') + item['name'])
        notes = 'Source-local declaration validation, defaults, API gates, capability checks and native owned output are retained. Declaration input is the type-preserving JSON form of the already parsed TOML value; strict codecs reject unknown, duplicate and missing required fields without coercion.'
        if item['is_test']:
            notes = 'Original embedded regression is translated and runs against production validators. Isolated temporary packages replace CARGO_MANIFEST_DIR fixtures. Explicit deterministic adapters represent external asset, URL and Glob engines; they are test-only and do not replace production imports.'
        elif item['name'] in {'setting', 'setting_at', 'parse_settings_schema', 'ordered_properties', 'expecting', 'visit_map', 'accepts'}:
            notes = 'Native raw-value scanner preserves schema order and rejects duplicate property keys before dictionary conversion. JSON token types retain exact i64/u64 limits, floating-point distinctions, explicit nulls, cell counts, schema depth and string byte limits. Owning recursive records and serialized Value fields retain all source payloads.'
        elif item['name'] == 'settings':
            notes = 'Page/schema exclusivity, unique page IDs and cross-page keys, action declarations, API gates, ordered aggregate properties and package file provenance are implemented. Native Package.read_text confines canonical paths and enforces the imported 8 MiB UTF-8 read contract.'
        elif item['name'] in {'frame_origin', 'frame_origins'}:
            notes = 'All selected origin and capability policy is native. The exact WHATWG URL parser is a typed external adapter returning canonical host/origin, credential flags, scheme, path/query/fragment and exact loopback classification. No RFC3986 approximation is silently substituted.'
        elif item['name'] in {'file_icon', 'marker_icon'}:
            notes = 'Source asset ordering, IDs, light/dark variants, tracked paths and BLAKE3 revision of UTF-8 JSON asset tuples are native. The unselected read_icon dependency must return sanitized SVG under the exact 64 KiB limit.'
        functions.append({'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)], 'notes': notes})
    declarations = []
    declaration_aliases = {'SETTINGS': 'settings_point', 'RUN_ANYTHING': 'run_anything_point', 'Value': 'PropertyValues'}
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        name = item['name']
        symbol = declaration_aliases.get(name, name.lower() if item['kind'] == 'const' else name)
        declarations.append({'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)],
                             'notes': 'Complete native declaration or constant. Recursive boxed items use an owned zero-or-one array; schema defaults retain serialized JSON at the original dynamic Value boundary. Ordered property visitors use explicit native records.'})
    dependencies = [
        ('plugins::web::web_files', 'missing_web_files', 'Validates and enumerates the packaged web-entry assets. This unselected sibling does not render a page; no browser runtime is installed by the port.'),
        ('plugins::icons::read_icon / sanitize_svg', 'missing_read_icon', 'Must enforce the supplied 64 KiB maximum, resolve package paths and return sanitized SVG. The source-local contribution and revision logic remains native.'),
        ('url::Url::parse', 'missing_parse_url', 'Full WHATWG parsing, IDNA, IPv4/IPv6 normalization and origin serialization return ParsedUrl. Native frame_origin enforces every selected policy condition.'),
        ('globset::Glob::new', 'missing_validate_glob', 'Checks exact globset syntax. Native file_patterns enforces count, byte length and filename-only restrictions before invoking this imported parser.'),
    ]
    placeholders = [{'rust_symbol': name, 'reason': 'This engine is imported by the selected file and is defined in an unselected sibling or external crate.',
                     'behavior': detail + ' The default adapter fails explicitly with its import name.',
                     'targets': [target('Services'), target(symbol)]} for name, symbol, detail in dependencies]
    mapping = {'source': SOURCE, 'upstream_commit': audit.UPSTREAM_COMMIT,
               'source_sha256': audit.digest(data), 'source_counts': inventory['summary'],
               'ownership': 'Requires unmodified v -ownership. Package is borrowed during validation. UiDecl, schemas, paths, assets, returned strings and recursive arrays own independent storage. Plain callbacks borrow package/value inputs and return owned data. Manifest integration supplies the exact set of older accepted API minors and canonical capability strings, rather than an approximate semver minimum. No callback captures, retained raw pointers, mutable globals or disabled destructor checks are used.',
               'functions': functions, 'declarations': declarations, 'external_placeholders': placeholders,
               'comment_ledger': 'pluginuipoints/source_comments.v'}
    outputs = {
        ROOT / 'pluginuipoints/source_comments.v': audit.comment_ledger({'module': 'pluginuipoints', 'source': SOURCE, **inventory}),
        ROOT / 'pluginuipoints/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, expected in outputs.items() if not path.is_file() or path.read_text() != expected]
        if stale: raise SystemExit('stale pluginuipoints mapping: ' + ', '.join(stale))
    else:
        for path, content in outputs.items(): path.write_text(content)
    print(f'pluginuipoints {"current" if args.check else "generated"}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory["comments"])} comments')


if __name__ == '__main__':
    main()
