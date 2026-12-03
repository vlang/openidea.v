#!/usr/bin/env python3
"""Regenerate the exact rank-31 source-to-V declaration and comment ledger."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols, comment_ledger

SOURCE = 'crates/ide-tools/src/lib.rs'

def generated():
    data = (ROOT / 'reference/ide_tools_lib.rs').read_bytes()
    inventory = rust_inventory(data.decode())
    symbols = {}
    for path in sorted((ROOT / 'toolsmanager').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': symbol['symbol']})
    def target(name):
        rows = symbols.get(name, [])
        if len(rows) != 1:
            raise ValueError(f'expected one native definition for {name}, found {len(rows)}')
        return rows[0]
    aliases = {'Tools::new': 'new_tools', 'Tools::with_paths': 'with_paths', 'InstallGuard::acquire': 'acquire_install_guard'}
    additions = {
        'Tools::install_for_runtime': ['Tools.perform_install', 'Tools.perform_install_fan', 'FanSink.emit'],
        'Tools::detect': ['Tools.detect_python_module'],
        'Tools::install_gem': ['Tools.install_gem_commands'],
        'Tools::install_dotnet_tool': ['Tools.install_dotnet_commands'],
        'Tools::dotnet_tool_version': ['Tools.pick_dotnet'],
        'Tools::install_venv': ['Tools.venv_commands'],
        'Tools::pip_command': ['Tools.has_pip', 'Tools.pip_module'],
        'Tools::install_pip_user': ['Tools.pip_user_command'],
        'Tools::list': ['info_worker'],
        'Tools::updates': ['update_worker'],
        'Tools::latest_version': ['Tools.npm_view', 'latest_npm_error'],
        'Tools::manifest': ['read_manifest'],
        'Tools::write_manifest': ['manifest_to_json'],
        'join_install': ['drain_events', 'InstallSlot.snapshot', 'Outcome.result'],
    }
    functions = []
    for function in inventory['functions']:
        qualified = function['qualified_name']
        name = aliases.get(qualified, qualified.replace('::', '.'))
        row = {'rust_id': function['id'], 'status': 'translated', 'targets': [target(name)]}
        row['targets'].extend(target(extra) for extra in additions.get(qualified, []))
        if qualified == 'join_install':
            row['notes'] = 'Typed event packets distinguish real empty lines from V closed-channel defaults. Buffered packets are received directly after close, preserving Rust try_recv draining. Either caller cancellation reaches the shared token, and the outcome is independently cloned.'
        if qualified == 'Tools::list':
            row['notes'] = 'Eight native workers retain owned managers and task snapshots, return through owned result channels, and the combined result sorts by lowercased display name.'
        if qualified == 'Tools::updates':
            row['notes'] = 'One native worker per installed update source; replies are collected in registry order. Failed lookups are omitted and cancellation is checked after all workers finish, as in the source.'
        if qualified in {'Tools::with_downloads', 'Tools::with_runtime', 'Tools::with_custom_paths', 'Tools::with_found_paths', 'Tools::with_work_dir'}:
            row['notes'] = 'V builder method takes an exclusive mutable receiver and consumes the supplied configuration. The Rust builder returns the same consumed receiver; the retained configuration and ownership contract are equivalent.'
        if qualified == 'usages':
            row['notes'] = 'Native usage records preserve first tool kind/command/hint, ordered unique languages, first server defaults, plugin-host languages, companion status and fallback-chain precedence. Returned maps are explicitly cloned for the pinned compiler return-ownership inference.'
        functions.append(row)
    declarations = []
    declaration_aliases = {'MANIFEST': 'manifest_name', 'INSTALLING': 'installing', 'EXCLUSIVE': 'exclusive'}
    declaration_extra = {'ToolStatus': ['tool_status_name'], 'ToolInfo': ['tool_info_to_json'], 'InstallEvent': ['EventKind', 'install_event_to_json'], 'ToolUpdate': ['tool_update_to_json'], 'InstallSlot': ['SlotCell', 'SlotState'], 'Manifest': ['read_manifest', 'manifest_to_json']}
    for declaration in inventory['declarations']:
        if declaration['kind'] == 'mod':
            continue
        name = declaration['name']
        declarations.append({'rust_id': declaration['id'], 'status': 'translated', 'targets': [target(declaration_aliases.get(name, name))] + [target(extra) for extra in declaration_extra.get(name, [])]})
    dependencies = [
        ('ide_core::tool_path::search_path', 'search_path', 'Complete shell/user/version-manager search-path discovery belongs to an unselected sibling module.'),
        ('ide_core::version_managers::path_with_shims', 'path_with_shims', 'Version-manager registry and shim discovery belong to an unselected sibling module.'),
        ('ide_core::tool_path::find_command', 'find_command', 'Exact managed-root exclusion and command lookup policy belong to the imported core tool-path module.'),
        ('process::run_quiet/run_streamed/run_collect/run_streamed_picking', 'run', 'NativeHost supplies bounded/cancellable native argv execution; platform output decoding and NuGet diagnostic selection require a host adapter. No borrowed callbacks may escape.'),
        ('process::Http::get_text', 'http_get', 'HTTP transport and GitHub-only environment/gh-token authentication belong to the process sibling. The adapter must never expose tokens in argv or send them to unrelated origins.'),
        ('process::Http::effective_url', 'http_effective_url', 'Bounded, cancellable effective-URL lookup belongs to the process sibling.'),
        ('process::Http::download', 'http_download', 'HTTP download and progress transport belong to the process sibling and must honor cancellation and token-origin restrictions.'),
        ('sources::{github_pick,github_pick_web,hashicorp_pick,jdtls_download,openvsx_pick,maven_pick}', 'source_pick', 'Source-specific release parsing and asset selection belong to sources.rs. SourceRequest retains every parser input and selected platform.'),
        ('sources::openvsx_platform_url', 'openvsx_platform_url', 'Open VSX platform redirect selection belongs to sources.rs.'),
        ('sources::jdtls_latest_milestone', 'jdtls_latest_milestone', 'Eclipse milestone parsing belongs to sources.rs.'),
        ('sources::github_tag_from_url', 'github_tag_from_url', 'GitHub URL tag parsing belongs to sources.rs.'),
        ('sources::parse_checksum', 'parse_checksum', 'Published checksum-file format parsing belongs to sources.rs; source-local trust and retry decisions remain native.'),
        ('mirror::candidates', 'mirror_candidates', 'Mirror ordering, prefix parsing and cooldown policy belong to mirror.rs; settings retain the complete github_mirror/configured_registries_only fields.'),
        ('mirror::report', 'mirror_report', 'Mirror-health reporting belongs to mirror.rs.'),
        ('bundled::install', 'bundled_install', 'Embedded-archive materialization and repair belong to bundled.rs; the actual registry bytes are available in toolregistry.'),
        ('archive::extract', 'extract', 'Archive codecs and extraction confinement belong to archive.rs.'),
        ('archive::ArchiveKind::from_name', 'archive_kind', 'Exact archive-extension classification belongs to archive.rs; all six archive kinds are represented.'),
        ('archive::env_wrapper', 'env_wrapper', 'Platform-specific launcher generation and quoting belong to archive.rs.'),
        ('archive::link_executable_with_runtime', 'link_executable', 'Platform-specific launcher/symlink creation belongs to archive.rs.'),
        ('dotnet::newest_sdk', 'newest_dotnet_sdk', '.NET SDK version parsing belongs to dotnet.rs.'),
        ('dotnet::pick_tool_version', 'pick_dotnet_tool_version', 'NuGet version and target-framework resolution belong to dotnet.rs; the source-local fallback and diagnostic decisions remain native.'),
        ('ide_core::tool_path::RUBY_GEM_BIN_SCRIPT', 'ruby_gem_bin_script', 'Ruby introspection script belongs to the core tool-path sibling.'),
        ('ide_core::tool_path::gem_bin_dirs', 'gem_bin_dirs', 'Ruby introspection output parsing belongs to the core tool-path sibling.'),
        ('process::is_npm_registry_miss', 'npm_registry_miss', 'Exact registry failure classification belongs to the process sibling.'),
        ('process::npm_public_registry_args', 'npm_public_registry_args', 'Scoped npm/pnpm public-registry flags belong to the process sibling.'),
        ('process::run_npm_with_public_fallback', 'npm_install', 'The imported retry runner appends configured fallback arguments and packages to the native command prefix. Package pinning, manager selection and configured-only policy remain native.'),
    ]
    placeholders = [{'rust_symbol': rust, 'reason': reason, 'behavior': 'The typed Host method is required. MissingHost returns an explicit unavailable error for fallible operations and explicitly panics for infallible/optional imported operations, rather than reporting fabricated success or empty discovery.', 'targets': [target('Host.' + method), target('MissingHost.' + method)]} for rust, method, reason in dependencies]
    mapping = {'schema': 1, 'source': SOURCE, 'upstream_commit': UPSTREAM_COMMIT, 'source_sha256': hashlib.sha256(data).hexdigest(), 'source_counts': inventory['summary'], 'module': 'toolsmanager', 'comment_ledger': 'toolsmanager/source_comments.v', 'ownership': 'Tools owns configuration and an Arc retaining the host context. Global install slots and cancellation use explicit Arc ownership; outcomes clone all owning fields. Sinks are borrowed for a synchronous call with explicit lifetimes and cannot be retained by imported adapters. Workers consume snapshots and transfer owning results through channels. Native processes close handles and kill/reap cancelled or timed-out children.', 'functions': functions, 'declarations': declarations, 'external_placeholders': placeholders, 'native_adapters': ['toolregistry exact registry/types and archive locate', 'childprocess environment/process-group management', 'native filesystem, strict manifest decoding, SHA-256 streaming and rollback', 'exact serde-style ToolInfo/ToolUpdate/InstallEvent encoders', 'Rust-compatible selected-file version parser and path-list handling']}
    ledger = comment_ledger({'module': 'toolsmanager', 'source': SOURCE, **inventory})
    return mapping, ledger

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    mapping, ledger = generated()
    outputs = {'toolsmanager/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n', 'toolsmanager/source_comments.v': ledger}
    for name, text in outputs.items():
        path = ROOT / name
        if args.check:
            if not path.exists() or path.read_text() != text:
                raise ValueError(f'{name} is stale')
        else:
            path.write_text(text)
    print(f"toolsmanager {'current' if args.check else 'generated'}: {len(mapping['functions'])} functions, {len(mapping['declarations'])} declarations, {mapping['source_counts']['comments']} comments")

if __name__ == '__main__':
    main()
