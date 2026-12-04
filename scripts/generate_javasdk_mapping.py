#!/usr/bin/env python3
"""Regenerate the reviewed rank-34 Java SDK source map and exact comment ledger."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-sdk/src/java.rs'
SNAPSHOT = ROOT / 'reference/ide_sdk_java.rs'


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    if len(data) != 87182 or data.count(b'\n') != 1870:
        raise SystemExit('rank-34 snapshot no longer matches top100.txt')
    inventory = audit.rust_inventory(data.decode('utf-8'))
    definitions = {}
    for path in sorted((ROOT / 'javasdk').glob('*.v')):
        for definition in audit.v_symbols(path.read_text()):
            definitions[definition['symbol']] = str(path.relative_to(ROOT))

    def target(symbol):
        if symbol not in definitions:
            raise SystemExit('native symbol is absent: ' + symbol)
        return {'file': definitions[symbol], 'symbol': symbol}

    methods = {'java_runs', 'java_runtime', 'project_jdk_is_usable', 'server_jdk_error',
               'java_execution_error', 'add_jdk_root', 'set_added_jdks', 'is_added',
               'is_downloaded', 'scan', 'rescan', 'rescan_jdks', 'installed_jdks',
               'jdtls_jdks', 'jdtls_runtime', 'jdtls_min_java', 'jdtls_required_java',
               'bundles_min_java', 'runtimes', 'configure_jdtls'}
    functions = []
    for item in inventory['functions']:
        name = item['name']
        if name == 'test_jdk':
            symbol = 'fixture_jdk'
        elif name == 'write_test_java':
            symbol = name
        elif item['is_test']:
            symbol = 'test_' + name
        elif name in methods:
            symbol = 'Java.' + name
        else:
            symbol = name
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]}
        extras = {
            'java_runs': ['Java.java_runs_timeout', 'metadata_nsec'],
            'jdk_at': ['launch_path', 'canonical_path', 'simplify_windows_canonical'],
            'configure_jdtls': ['serde_json', 'serde_float', 'add_default_vm_args', 'lombok_agent_in_args'],
            'jar_manifest': ['jar_entry', 'open_zip', 'NativeZip.load_names', 'NativeZip.open_entry', 'NativeZip.read_entry_bytes', 'zip_effective_name', 'zip_decode_name'],
            'kotlin_bridge_bundle': ['publish_bundle', 'write_then_rename', 'exact_bytes'],
            'install_bundle': ['publish_bundle', 'write_then_rename', 'exact_bytes'],
            'is_downloaded': ['starts_path', 'path_components', 'parsed_components'],
            'junit_launcher': ['file_name', 'parent_path', 'parent_for', 'path_join_for'],
        }
        entry['targets'] += [target(s) for s in extras.get(name, [])]
        if name in {'rescan', 'rescan_jdks', 'installed_jdks', 'jdtls_jdks'}:
            entry['notes'] = 'The shared application context preserves cache identity and synchronization. Returned lists independently own the same immutable JDK snapshot content as Rust Arc<[Jdk]>.'
        if name == 'configure_jdtls':
            entry['notes'] = 'The complete launch/workspace/runtime policy is native. Optional JDK arguments are consumed owned snapshots, while caller models retain explicit clones; typed adapters supply only the unselected global proxy snapshot.'
        if name == 'write_test_java':
            entry['notes'] = 'Unix uses the exact executable shell fixture; Windows builds a native V fixture executable in the temporary JDK instead of requiring an unrelated Rust compiler.'
        if name in {'kotlin_bridge_bundle', 'install_bundle'}:
            entry['notes'] = 'Shared native publication helpers preserve write-then-rename, exact-byte reuse and concurrent-winner recovery; the explicit cleanup flag retains Kotlin no-cleanup/warn-on-failure behavior versus the generic source cleanup/warn-only-when-unavailable behavior.'
        if name == 'junit_launcher':
            entry['notes'] = 'Native platform-explicit Path component/parent/filename helpers support source ancestor traversal and exact sibling repository layout; file_name and parent_path only select the host platform.'
        functions.append(entry)
    names = {'JAVA_PROBES': 'JavaProbes', 'EXTRA_ROOTS': 'ExtraRoots', 'ADDED': 'Added',
             'JDKS': 'State', 'BUNDLE_JAVA': 'BundleJava', 'JDTLS_MIN_JAVA': 'jdtls_minimum_java',
             'BINARY': 'write_test_java'}
    declarations = []
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        name = names.get(item['name'], item['name'].lower() if item['kind'] == 'const' else item['name'])
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(name)]}
        if item['kind'] == 'static' and item['name'] != 'BINARY':
            entry['targets'].append(target('new_java'))
            entry['notes'] = 'Static scope is represented by an explicitly shared Arc application context with a dedicated capacity-one channel as the mutex; cache/root payload ownership transfers only while locked.'
        if item['name'] == 'BINARY':
            entry['notes'] = 'Windows test fixture lifetime is bounded to the temporary JDK directory; a native V fixture replaces the Rust-only process-wide compilation cache.'
        if item['name'] == 'JunitLauncher':
            entry['targets'].append(target('JunitLauncherKind'))
        declarations.append(entry)
    dependencies = [
        ('zip::ZipArchive', 'The Rust zip 9.2.3 archive/deflate implementation is an external dependency, enabled with only the deflate feature.', 'The pinned V distribution miniz codec provides stored/deflate/ZIP64 resources and full EOF/CRC-validated extraction. Effective-name decoding, Unicode Path override validation, raw-before-decoded lookup, duplicate replacement and UTF-8 manifest validation remain native V; reads have no arbitrary prefix bound.', ['NativeZip', 'NativeZip.drop']),
        ('ide_core::version_managers::installs(Java)', 'Version-manager registry traversal is in the unselected version_managers.rs module.', 'Services.version_installs returns its ordered Java install directories; a missing adapter panics explicitly instead of representing no installed versions.', ['Services', 'missing_version_installs']),
        ('crate::jdtls::script_for', 'Launcher executable and Scoop shim resolution belong to the unselected ide-sdk jdtls.rs sibling, distinct from the already ported LSP jdtls module.', 'Services.script_for returns the resolved release launcher or none when it is not a supported launcher; a missing adapter fails explicitly. Parent-directory and bundle-version selection remain native here.', ['Services', 'missing_script_for']),
        ('ide_core::proxy_settings::proxy().jvm_args()', 'The current application-wide proxy settings registry belongs to the unselected proxy_settings.rs sibling.', 'Services.proxy_jvm_args returns the exact current JVM-property list; a missing adapter fails explicitly. Exact user-override recognition, ordering and idempotence remain native.', ['Services', 'missing_proxy']),
    ]
    mapping = {
        'source': SOURCE, 'upstream_commit': audit.UPSTREAM_COMMIT,
        'source_sha256': audit.digest(data), 'source_counts': inventory['summary'],
        'ownership': 'Requires v -ownership. Java explicitly shares an Arc-owned application registry with five independently locked cells; native process probes release the probe lock while waiting. JDK arrays, error strings, JSON trees, optional selections and archive payloads have explicit owned snapshots. A tiny C timestamp accessor only preserves filesystem nanosecond precision; policy and all source-local algorithms are native V.',
        'functions': functions, 'declarations': declarations,
        'external_placeholders': [{'rust_symbol': symbol, 'reason': reason, 'behavior': behavior, 'targets': [target(s) for s in targets]} for symbol, reason, behavior, targets in dependencies],
        'comment_ledger': 'javasdk/source_comments.v',
    }
    outputs = {
        ROOT / 'javasdk/source_comments.v': audit.comment_ledger({'module': 'javasdk', 'source': SOURCE, **inventory}),
        ROOT / 'javasdk/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, expected in outputs.items() if not path.is_file() or path.read_text() != expected]
        if stale:
            raise SystemExit('stale javasdk mapping: ' + ', '.join(stale))
    else:
        for path, text in outputs.items():
            path.write_text(text)
    print(f"javasdk {'current' if args.check else 'generated'}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")

if __name__ == '__main__':
    main()
