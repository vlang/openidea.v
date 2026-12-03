#!/usr/bin/env python3
"""Map rank 21's exact source inventory to native implementations and tests."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

SOURCE = 'crates/ide-vfs/src/watch.rs'

OVERRIDES = {
    'L49:default': 'default_watch_mode',
    'L76:start': 'start',
    'L80:start_with': 'start_with',
    'L175:start_native': 'start_native',
    'L181:start_polling': 'start_polling',
    'L187:start_queued': 'start_queued',
    'L572:update_watches': 'DirectoryData.update_watches',
    'L630:add_watch': 'DirectoryData.add_watch',
    'L662:poll_if_exhausted': 'DirectoryData.poll_if_exhausted',
    'L689:remove_watch': 'DirectoryData.remove_watch',
    'L701:watch_tree': 'DirectoryData.watch_tree',
    'L707:watch_tree_bounded': 'DirectoryData.watch_tree_bounded',
    'L711:watch_stack': 'DirectoryData.watch_stack',
    'L747:unwatch_tree': 'DirectoryData.unwatch_tree',
    'L755:resync': 'DirectoryData.resync',
    'L802:new': 'new_event_filter',
    'L815:worktree_metadata': 'worktree_metadata',
    'L827:watch_worktree_dir': 'watch_worktree_dir',
    'L833:git_internal': 'git_internal',
    'L1287:new': 'new_transient',
    'L1995:new': 'new_limited',
}

NOTES = {
    'L49:default': 'Linux defaults to per-directory, other platforms to recursive exactly as the source.',
    'L80:start_with': 'Caller supplies the genuinely imported rules/listing/encoding primitives through Dependencies. The source-local canonicalization, emission routing, native attempt and polling fallback are native V.',
    'L153:root': 'Returns an owned path snapshot instead of a borrow that could outlive the unique watcher.',
    'L158:repo_root': 'Owned optional path snapshot of the imported rules engine repository identity.',
    'L187:start_queued': 'BackendFactory replaces notify generic monomorphization. Native and polling adapters own descriptors/snapshots. Startup registration is synchronous up to the exact source budget, then transfers deferred entries to the worker.',
    'L234:drop': 'Signals a stop channel independent of the directory-state gate, wakes and joins the worker, then releases state. The joined worker is the sole native backend reader; no callback can run after this returns.',
    'L259:event_handler': 'Runs under the serialized state owner instead of notify weak callback capture. The native backend is read by the owned worker, so a callback cannot outlive its state; access events and polled directory touches are discarded here.',
    'L510:run': 'A joined native thread explicitly releases its consumed shared owners, owns the serialized data gate, checks monotonic debounce/max-delay deadlines and releases the gate before callbacks. A bounded 5ms select wait services native nonblocking reads and is interrupted by enqueue or stop.',
    'L662:poll_if_exhausted': 'Rewatch is an explicit boolean selecting the sole source-local update_watches callback. Keeps the native backend live through all polling registration. DirectoryData.drain_retiring retains it across bounded worker iterations until its complete backlog is consumed, including empty surfaced batches with unread records; the active backend already polls during this overlap.',
    'L711:watch_stack': 'Independent stop channel is checked for each directory, including while the traversal owns the data gate. Exact synchronous budget, explicit-exclude pruning and ignored-directory registration are retained.',
    'L1080:storm_coalescing_numbers': 'The originally ignored measurement test is included in the native runtime suite and asserts all 100000 events compact into 1000 single-change paths.',
    'L1190:pending_compaction_matches_uncompressed_change_sequences': 'Exhaustive triples cover all ten distinct native event branches and both final existence states for ordinary, ignored, excluded and VCS paths. Rust modify subkinds with identical source handling share one native kind.',
    'L1355:native_watch_reports_quickly_removed_files': 'Retains the source Windows conditional. Native Windows notifications remain an explicit platform adapter limitation and this test requires that adapter; it is not claimed to execute or pass on Linux. An additional Linux test executes the same assertions with the inotify backend.',
    'L1698:access_events_do_not_reload_rules_or_report_changes': 'Rust access subkinds all follow the same source branch; the native access variant is tested against every source path category and verifies cached rules do not reload.',
    'L1775:watcher_state': 'Returns a temporary shared state owner for test observations rather than an escaping borrowed reference.',
    'L1779:wait_for': 'The test wait predicate is expressed as an explicit expected path set and VCS inclusion flag; fixtures retain the source ten-second deadline.',
    'L1995:new': 'Runtime allowed count replaces the source const generic; injected backend behaviors are unchanged.',
}


def generate():
    rust = rust_inventory((ROOT / 'reference/ide_vfs_watch.rs').read_text())
    symbols = {}
    for path in sorted((ROOT / 'vfswatch').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': symbol['symbol']})

    def target(name):
        hits = symbols.get(name, [])
        if len(hits) != 1:
            raise ValueError(f'Expected exactly one native target {name}: {hits}')
        return hits[0]

    functions = []
    for function in rust['functions']:
        owners = [scope['name'] for scope in function['scope'] if scope['kind'] == 'impl']
        name = (owners[-1] + '.' if owners else '') + function['name']
        name = OVERRIDES.get(function['id'], name)
        if name not in symbols and function['is_test']:
            name = 'test_' + name
        entry = {'rust_id': function['id'], 'status': 'translated', 'targets': [target(name)]}
        if function['id'] == 'L662:poll_if_exhausted':
            entry['targets'].append(target('DirectoryData.drain_retiring'))
        if function['id'] == 'L1355:native_watch_reports_quickly_removed_files':
            entry['targets'].append(target('quick_removal_case'))
        if function['id'] == 'L497:enqueue':
            entry['targets'].append(target('DirectoryData.enqueue'))
        if function['id'] in NOTES:
            entry['notes'] = NOTES[function['id']]
        functions.append(entry)

    declarations = []
    for declaration in rust['declarations']:
        if declaration['kind'] == 'mod':
            continue
        name = declaration['name'].lower() if declaration['kind'] == 'const' else declaration['name']
        entry = {'rust_id': declaration['id'], 'status': 'translated', 'targets': [target(name)]}
        if name == 'DirState':
            entry['targets'].extend([target('DirCell'), target('DirectoryData')])
            entry['notes'] = 'Arc-backed shared identity, capacity-one data gate and independent stop/wake channels preserve synchronization and joined worker ownership.'
        declarations.append(entry)

    imports = [
        ('rules::ExcludeMatcher::{new,is_match,is_excluded}', 'missing_match_exclude'),
        ('rules::GitignoreStack::{new,is_ignored,is_ignored_self}', 'missing_is_ignored'),
        ('rules::GitignoreStack::{invalidate,invalidate_tree}', 'missing_invalidate'),
        ('rules::GitignoreStack::reload_repo_level', 'missing_reload_repo_level'),
        ('rules::GitignoreStack::repo_root', 'missing_repo_root'),
        ('encoding::is_atomic_temp', 'missing_is_atomic_temp'),
        ('crate::read_dir_with', 'missing_read_dir'),
    ]
    return {'schema': 1, 'source': SOURCE, 'upstream_commit': UPSTREAM_COMMIT, 'module': 'vfswatch',
            'comment_ledger': 'vfswatch/source_comments.v',
            'ownership': 'Unique Watcher joins its worker on Drop; Arc state and filter owners retain borrowed callback contexts. Raw events, queues and batches own their storage. Shared excludes serialize owned patterns. Native descriptors and polling snapshots close before final state release.',
            'functions': functions, 'declarations': declarations,
            'external_placeholders': [
                {'rust_symbol': imported, 'reason': 'The implementation belongs to an unselected VFS sibling module, not watch.rs.',
                 'behavior': 'Explicit unavailable error for listing; explicit panic naming an unavailable infallible imported primitive for rule/encoding operations. Hosts must supply the exact typed callbacks; the test-only matcher is never selected in production.',
                 'targets': [target(name)]} for imported, name in imports]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    path = ROOT / 'vfswatch/translation.json'
    contents = json.dumps(generate(), ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if not path.is_file() or path.read_text() != contents:
            print('vfswatch/translation.json is stale', file=sys.stderr)
            return 1
    else:
        path.write_text(contents)
    print('vfswatch translation mapping is current')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
