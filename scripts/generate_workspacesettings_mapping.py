#!/usr/bin/env python3
"""Regenerate rank-35 workspace settings accounting and exact comment ledger."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-workspace/src/settings.rs'
SNAPSHOT = ROOT / 'reference/ide_workspace_settings.rs'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    if len(data) != 85061 or data.count(b'\n') != 1789:
        raise SystemExit('rank-35 snapshot differs from top100.txt')
    inventory = audit.rust_inventory(data.decode())
    symbols = {}
    for path in sorted((ROOT / 'workspacesettings').glob('*.v')):
        for item in audit.v_symbols(path.read_text()):
            symbols[item['symbol']] = str(path.relative_to(ROOT))

    def target(symbol):
        if symbol not in symbols:
            raise SystemExit('missing native symbol: ' + symbol)
        return {'file': symbols[symbol], 'symbol': symbol}

    methods = {'for_project', 'file', 'layers', 'named_removed_theme', 'compute', 'effective',
               'read_effective', 'layer', 'set', 'set_map_entry', 'set_segments', 'global_layer',
               'apply_global_changes', 'reload', 'export_bundle', 'import_bundle'}
    extra = {
        'ui_locale_for': ['rust_trim'],
        'initialize_global_locale': ['path_exists', 'write_atomic'],
        'restrict_project_layer': ['changed_json', 'json_at'],
        'parse_layer': ['toml_json'],
        'set_in_document': ['document_nodes', 'value_end', 'key_parts', 'inline_nodes', 'edit_inline', 'replace_span', 'table_body'],
        'load': ['load_with_services', 'StoreState', 'SettingsStore.clone', 'SettingsStore.drop'],
        'set_segments': ['write_atomic'],
        'apply_global_changes': ['GlobalChange', 'write_atomic'],
        'import_bundle': ['decode_bundle', 'write_atomic'],
        'export_bundle': ['pretty_json', 'write_atomic'],
        'read_jetbrains_folder': ['real_dir', 'real_file', 'bounded_text'],
        'read_jetbrains_archive': ['open_zip', 'NativeZip.read_prefix', 'zip_effective_name', 'zip_decode_name'],
        'installed_plugin_ids': ['jar_files'],
        'plugin_id': ['NativeZip.open_entry', 'NativeZip.read_prefix', 'rust_trim'],
    }
    functions = []
    for item in inventory['functions']:
        name = item['name']
        symbol = 'test_' + name if item['is_test'] else 'SettingsStore.' + name if name in methods else name
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]}
        entry['targets'] += [target(x) for x in extra.get(name, ())]
        if name == 'read_effective':
            entry['notes'] = 'Callback borrows settings under the shared synchronization cell. It must return an owned value rather than exporting a borrow past the callback/lock.'
        if name == 'file':
            entry['notes'] = 'Returns an explicitly owned path snapshot so a borrow cannot outlive its shared store owner.'
        if name == 'compute':
            entry['notes'] = 'Selected merge/restriction algorithm is native; genuine sibling Workspace::load/is_container conversion is the typed Services.workspace import.'
        if name == 'set_in_document':
            entry['notes'] = 'Native TOML span editor preserves untouched bytes and replaces scalar/inline values in place, including quoted/dotted keys and multiline values. Native V TOML parsing validates complete layers.'
        sharing = {
            'ui_locale_for': 'rust_trim is the same Unicode White_Space primitive used for the source plugin-id trim; locale policy stays in ui_locale_for.',
            'initialize_global_locale': 'write_atomic shares only native filesystem resource mechanics. Its no_clobber branch preserves NamedTempFile publication and skips the regular VFS replacement policy.',
            'set_segments': 'write_atomic is the supporting native ide_vfs::write_atomic import; this selected function retains key validation, full-stack validation, document edits and reload.',
            'apply_global_changes': 'write_atomic is shared with ordinary settings persistence; this selected function retains ordered batch edits, validation-only mode and one publication.',
            'export_bundle': 'write_atomic is shared native filesystem publication; export retains source TOML verbatim and serializes the complete typed bundle locally.',
            'import_bundle': 'write_atomic is shared native filesystem publication; import retains independent strict bundle decoding, source-version/type checks and prewrite validation.',
            'read_jetbrains_archive': 'NativeZip.read_prefix is shared with plugin_id because both source sites apply the same Take(4 MiB) UTF-8 stream contract; archive marker/selection policy stays here.',
            'plugin_id': 'NativeZip.read_prefix shares the source Take(4 MiB) stream contract with settings archives. rust_trim shares Rust Unicode whitespace with ui_locale_for; comment stripping and id/name fallback stay here.',
        }
        if name in sharing:
            entry['notes'] = (entry.get('notes', '') + ' ' + sharing[name]).strip()
        functions.append(entry)
    declarations = []
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        name = item['name']
        symbol = 'removed_theme_in' if name == 'KEYS' else name.lower() if item['kind'] == 'const' else name
        declarations.append({'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]})
    dependencies = [
        {'rust_symbol': 'crate::workspace::Workspace::{load,is_container}',
         'reason': 'Container discovery and workspace document resolution live in the unselected workspace.rs sibling.',
         'behavior': 'Services.workspace returns an optional resolved WorkspaceContainer with name and IPC project paths; errors are ignored exactly as the source if-let Ok pattern. Missing integration returns an explicit dependency error, not a fabricated workspace.',
         'targets': [target(x) for x in ['Services', 'WorkspaceLookup', 'WorkspaceContainer', 'missing_workspace']]},
        {'rust_symbol': 'zip::ZipArchive',
         'reason': 'ZIP container and deflate decoding are an external Rust crate.',
         'behavior': 'Reuses the existing javasdk/miniz native resource boundary and matching ZIP effective-name decoding. Only archive bytes/OS I/O cross C; native V selects files, bounds text to 4 MiB, validates UTF-8 and implements plugin discovery.',
         'targets': [target(x) for x in ['NativeZip', 'NativeZip.drop']]},
    ]
    mapping = {
        'source': SOURCE, 'upstream_commit': audit.UPSTREAM_COMMIT,
        'source_sha256': audit.digest(data), 'source_counts': inventory['summary'],
        'ownership': 'Requires v -ownership. A shared Arc and capacity-one ownership channel protect effective typed settings. Settings/JSON snapshots clone explicitly; writes consume their JSON/storage inputs; native file/archive resources have bounded lifetime. coresettings supplies the already translated default and strict serde contracts.',
        'functions': functions, 'declarations': declarations,
        'external_placeholders': dependencies,
        'comment_ledger': 'workspacesettings/source_comments.v',
    }
    outputs = {
        ROOT / 'workspacesettings/source_comments.v': audit.comment_ledger({'module': 'workspacesettings', 'source': SOURCE, **inventory}),
        ROOT / 'workspacesettings/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, text in outputs.items() if not path.exists() or path.read_text() != text]
        if stale:
            raise SystemExit('stale workspacesettings accounting: ' + ', '.join(stale))
    else:
        for path, text in outputs.items():
            path.write_text(text)
    print(f"workspacesettings {'current' if args.check else 'generated'}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")


if __name__ == '__main__':
    main()
