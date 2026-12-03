#!/usr/bin/env python3
"""Regenerate the reviewed rank-39 SDK export map and exact source comment ledger."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re

import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'sdk/rust/openidea-plugin/src/lib.rs'
SNAPSHOT = ROOT / 'reference/openidea_plugin_lib.rs'


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    blob = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
    if len(data) != 83459 or data.count(b'\n') != 1836 or blob != '609f138c1f0c0567b5c7fe55d64c35e625109717':
        raise SystemExit('rank-39 snapshot differs from the pinned source')
    inventory = audit.rust_inventory(data.decode('utf-8'))
    # This manifest is reviewed against pinned SDK siblings and WIT schemas;
    # checking it is independent of regenerating the source map below.
    contracts = json.loads((ROOT / 'pluginsdk/imported_contracts.json').read_text())
    types = (ROOT / 'pluginsdk/types_d_ownership.v').read_text()
    for name, expected in contracts['native_records'].items():
        match = re.search(r'pub struct ' + re.escape(name) + r' implements IClone \{(.*?)\n\}', types, re.S)
        if not match: raise SystemExit('missing contract record: ' + name)
        actual = []
        for line in match[1].splitlines():
            field = re.fullmatch(r'\s*([a-z_]\w*)\s+(\??(?:\[\])*[\w.]+)\s*', line)
            if field: actual.append([field[1], field[2]])
        if actual != expected: raise SystemExit(f'contract fields changed for {name}: {actual!r} != {expected!r}')
    for name, expected in contracts['native_variants'].items():
        match = re.search(r'pub type ' + re.escape(name) + r' = (.*?)(?=\n\s*\n|\Z)', types, re.S)
        actual = re.findall(r'[A-Z][\w.]*|sdkhost\.Location', match[1]) if match else []
        if sorted(actual) != sorted(expected): raise SystemExit(f'contract variants changed for {name}: {actual!r}')
    definitions = {}
    for path in sorted((ROOT / 'pluginsdk').glob('*.v')):
        if path.name.endswith('_test.v'):
            continue
        for definition in audit.v_symbols(path.read_text()):
            definitions[definition['symbol']] = str(path.relative_to(ROOT))

    def target(symbol):
        if symbol not in definitions:
            raise SystemExit(f'native symbol is absent: {symbol}')
        return {'file': definitions[symbol], 'symbol': symbol}

    aliases = {
        'L302:activate': 'DefaultPlugin.activate', 'L307:deactivate': 'DefaultPlugin.deactivate',
        'L312:run_command': 'Plugin.run_command', 'L315:handle_events': 'DefaultPlugin.handle_events',
        'L431:completion': 'Component.completion_list', 'L553:render': 'Component.render_view',
        'L564:handle': 'Component.view_event', 'L582:code_actions': 'Component.file_actions',
        'L589:resolve': 'Component.resolve_file_action', 'L608:index': 'Component.index_document',
        'L653:detail': 'Component.service_detail', 'L674:check': 'Component.commit_check',
        'L770:run': 'Component.run_command', 'L783:handle': 'Component.handle_events',
        'L808:with': 'with_plugin', 'L1653:configurations': 'Component.launch_configurations',
        'L1665:configurations': 'Component.execution_configurations', 'L1677:parse': 'Component.test_results',
        'L1710:folding': 'Component.language_folding', 'L1749:call': 'McpProvider.call',
        'L1767:call': 'Component.mcp_call', 'L1794:complete': 'Component.run_configuration_complete',
        'L1807:suggest': 'Component.run_anything_suggest', 'L1810:run': 'Component.run_anything_run',
        'L1830:validate': 'Component.validate_run_target',
    }
    helpers = {'doc', 'at', 'loc', 'edit_out', 'action_out', 'action_in', 'anchor', 'file_doc', 'file_action_out', 'file_action_in', 'error_out', 'view_out', 'offset'}
    extras = {
        'with_plugin': ['Component.begin', 'Component.finish'],
        'Component.completion': ['completion_item_out'],
        'Component.completion_list': ['completion_item_out'],
        'Component.code_actions': ['action_out'],
        'Component.resolve_code_action': ['action_in', 'action_out'],
        'Component.index_document': ['index_doc', 'edges_out', 'anchor'],
        'Component.file_actions': ['file_action_out'],
        'Component.resolve_file_action': ['file_action_in', 'file_action_out'],
        'view_out': ['field_value_out'],
        'Component.render_view': ['view_out', 'field_value_out'],
        'Component.view_event': ['view_event_in'],
        'Component.launch_configurations': ['launch_out', 'debugger_out'],
        'Component.execution_configurations': ['execution_out', 'launch_out', 'debugger_out'],
        'Component.test_results': ['test_event_out'],
        'Component.search': ['search_page_out'],
        'Component.service_detail': ['detail_out'],
        'Component.highlights': ['token_out', 'offset'],
        'Component.outline': ['symbol_out', 'offset'],
        'Component.folding': ['fold_out'],
    }
    language = {'format', 'signature_help', 'document_highlights', 'document_links', 'code_lenses', 'selection_ranges', 'language_folding', 'colors', 'color_presentations', 'document_symbols', 'implementation', 'type_definition', 'gutter_actions', 'injections'}
    functions = []
    for item in inventory['functions']:
        symbol = aliases.get(item['id'], item['name'] if item['name'] in helpers else 'Component.' + item['name'])
        if not item['has_body']:
            notes = 'Required Plugin/McpProvider method remains an abstract typed native interface; implementations are supplied by the plugin.'
        elif item['name'] == 'with':
            notes = 'The zero-or-one owned Component<T> slot, lazy factory and exclusive mutable borrow replace thread-local RefCell<Option<Box<dyn Any>>>; T prevents cross-type downcasts and the busy guard rejects reentrancy. No plugin is cloned for dispatch.'
        elif symbol.removeprefix('Component.') in language and item['line'] >= 1704:
            notes = 'This selected inline Guest macro body forwards the exact wire-shaped input and output to the typed unselected language_features::wasm boundary. It passes the retained mutable T; default missing adapters fail explicitly and are mapped only as external dependencies.'
        elif symbol.startswith('DefaultPlugin.'):
            notes = 'The exact source default hook is implemented by the embeddable DefaultPlugin; no optional provider behavior is substituted.'
        elif symbol.startswith('Component.'):
            notes = f'The selected Guest macro wrapper and __rt::{item["name"]} are consolidated into the native exported Component method. Registered exports use the same lazy T; the listed conversion helpers preserve all fields, variants, options and error semantics. Shared DTO shapes are field-complete owned IClone records in types_d_ownership.v.'
        else:
            notes = 'Source-local conversion retained as a native helper; references are borrowed and all outbound strings, nested arrays and optional payloads are independently owned. Struct-shaped tuple cases preserve every payload field.'
        functions.append({'rust_id': item['id'], 'status': 'translated' if item['has_body'] else 'abstract', 'targets': [target(symbol)] + [target(s) for s in extras.get(symbol, [])], 'notes': notes})

    declaration_targets = {
        'L295:API_VERSION': ['api_version'],
        'L299:Plugin': ['Plugin', 'DefaultPlugin'],
        'L325:_': ['register_plugin'],
        'L327:_': ['register_plugin', 'Export'],
        'L328:__OpenideaComponent': ['Component'],
        'L805:INSTANCE': ['Component', 'Component.begin'],
        'L1748:McpProvider': ['McpProvider'],
    }
    declarations = [{'rust_id': item['id'], 'status': 'translated', 'targets': [target(s) for s in declaration_targets[item['id']]], 'notes': 'Native registration retains the explicit factory, concrete plugin type and selected export set. Component is the isolated native instance owner; API version and required interfaces preserve their source contracts. Component Model binary emission remains the distinct imported wit-bindgen boundary.'} for item in inventory['declarations'] if item['kind'] != 'mod']
    dependencies = [
        {'rust_symbol': 'wit_bindgen::generate! / generated world export macros', 'reason': 'The Component Model code generator and Wasm ABI are unselected external engines. All selected Guest dispatcher bodies are implemented natively.', 'behavior': 'emit_wasm_component fails explicitly with an unavailable-engine error. Native Component exports and their typed wire-shaped records remain fully callable without claiming a Wasm binary was generated.', 'targets': [target('emit_wasm_component')]},
        {'rust_symbol': 'crate::language_features::wasm', 'reason': 'The fourteen conversion engines called by inline Guest macros live in the unselected language_features.rs sibling, whose exact signatures and DTOs were inspected at the pinned commit.', 'behavior': 'LanguageFeatureApi<T> receives the same retained mutable plugin T and complete typed WIT input/output. Missing formatting returns a typed WireError; infallible protocols panic with the exact unavailable import name. Installed adapters are exercised for every selected wrapper.', 'targets': [target('LanguageFeatureApi')] + [target('missing_' + name) for name in sorted(language)]},
    ]
    mapping = {
        'source': SOURCE, 'upstream_commit': audit.UPSTREAM_COMMIT,
        'source_sha256': audit.digest(data), 'source_counts': inventory['summary'],
        'ownership': 'Requires unmodified v -ownership. Component<T> is move-only, owns its factory and a zero-or-one plugin array, and serializes calls by exclusive mutable borrow plus reentrancy detection. Activation failure retains T; deactivation lazily creates if needed, calls the hook, drops T and permits recreation. All DTOs own nested strings/arrays/options; invocation views borrow sdkhost Client and token for the call. Imported callback state belongs in the retained T, never in an unretained closure capture.',
        'functions': functions, 'declarations': declarations,
        'external_placeholders': dependencies, 'comment_ledger': 'pluginsdk/source_comments.v',
    }
    outputs = {
        ROOT / 'pluginsdk/source_comments.v': audit.comment_ledger({'module': 'pluginsdk', 'source': SOURCE, **inventory}),
        ROOT / 'pluginsdk/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, expected in outputs.items() if not path.is_file() or path.read_text() != expected]
        if stale: raise SystemExit('stale pluginsdk mapping: ' + ', '.join(stale))
    else:
        for path, content in outputs.items(): path.write_text(content)
    print(f'pluginsdk {"current" if args.check else "generated"}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory["comments"])} comments')


if __name__ == '__main__':
    main()
