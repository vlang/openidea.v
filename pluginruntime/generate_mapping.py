#!/usr/bin/env python3
"""Generate rank-12 source coverage using exact Rust items and actual V symbols.

Coverage is structural. Behavioral equivalence is assessed by native tests and
review of the typed imported-engine boundary, not inferred from this inventory.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

SOURCE = 'crates/ide-plugin/src/runtime.rs'
OVERRIDES = {
    'L569:new': ['new_engine', 'epoch_worker'],
    'L855:missing_export': ['missing_export'],
    'L861:fmt': ['CallError.str'],
    'L891:fmt': ['GuestError.str'],
    'L904:from': ['ide_error_from'],
    'L1050:instantiate': ['instantiate', 'api_hint'],
    'L1572:anchor': ['anchor'],
    'L3100:ext': ['ext'],
    'L317:project_of': ['host_project_of'],
    'L462:subscribe_paths': ['host_subscribe_paths'],
    'L477:watch_paths': ['host_watch_paths'],
}
NOTES = {
    'L569:new': 'Native configuration, linking order, task-hook binding and weak 10 ms epoch worker; Wasmtime primitives use an explicitly owned EngineContext and borrowing callbacks.',
    'L1050:instantiate': 'Native store limits, budget arming before guest start, required plugin probe, optional probe-error tolerance, exact load order, typed API error hints and deterministic failure cleanup. StoreData owns the actual withost.StoreData and its complete HostApi context.',
    'L317:project_of': 'Default implementation chooses the innermost enclosing project using native path prefixes; concrete HostApi forwarding supports an overridden imported host implementation.',
    'L462:subscribe_paths': 'Default implementation forwards to subscribe_paths_with_options with no interval; concrete imported host implementations can override this method.',
    'L477:watch_paths': 'Preserves the source trait default unavailable error. This is a source body, not an invented success placeholder.',
}
DEPENDENCIES = {
    'missing_create_engine': ('wasmtime::Engine::new', 'Native Wasm component engine', 'Explicit unavailable error; no guest runs without an installed engine adapter.'),
    'missing_link_wasi': ('wasmtime_wasi::add_to_linker_sync', 'WASI import linker', 'Explicit unavailable error before engine publication.'),
    'missing_link_plugin': ('wit::Plugin::add_to_linker', 'Generated WIT linker', 'Explicit unavailable error; the full native withost state is retained for installed ABI callbacks.'),
    'missing_task_hooks': ('wasmtime::component::LinkerInstance::func_wrap', 'Generated tasks ABI wrappers', 'Explicit unavailable error. Native code supplies the exact shadowed imports and the live StoreData.refill_task_fuel hook.'),
    'missing_compile': ('wasmtime::component::Component::new', 'Wasm component compiler', 'Explicit unavailable; source-local byte loading, error context and caching run natively.'),
    'missing_deserialize': ('wasmtime::component::Component::deserialize_file', 'Precompiled component reader', 'Explicit error causes native cache eviction and fresh compilation.'),
    'missing_serialize': ('wasmtime::component::Component::serialize', 'Precompiled component serializer', 'Explicit unavailable skips optional cache persistence.'),
    'missing_prepare': ('wasmtime::component::Linker::instantiate_pre', 'Component linker preparation', 'Explicit unavailable; native code owns version checks and required/optional interface selection.'),
    'missing_probe': ('generated WIT ExportIndices::new', 'Generated component export type checker', 'Required plugin errors fail; optional probe errors are tolerated exactly where the source tolerates them.'),
    'missing_create_store': ('wasmtime::Store / WasiCtxBuilder', 'VM store and WASI construction', 'Explicit unavailable; receives native limits, no inherited environment/network/preopens and the actual owned host state.'),
    'missing_instantiate': ('wasmtime::component::InstancePre::instantiate', 'VM instance construction/start', 'Explicit unavailable; native code arms fuel and cancellation before this primitive.'),
    'missing_load': ('generated WIT ExportIndices::load', 'Generated typed export handles', 'Explicit unavailable; native orchestration releases each allocated resource when a selected export fails to load.'),
    'missing_set_fuel': ('wasmtime::Store::set_fuel', 'VM fuel counter', 'Explicit unavailable; per-call and task-renewal budgets are computed from the live shared native host state.'),
    'missing_invoke': ('generated WIT call_* exports', 'Canonical ABI guest invocation', 'Returns a typed unavailable trap; request/result records are typed and all clipping, conversion, invocation state and cleanup policy stay native.'),
    'absent_epoch': ('wasmtime::Engine::increment_epoch', 'VM epoch counter', 'No default engine exists; a configured engine provides this primitive called by the weak native ticker.'),
    'absent_epoch_deadline': ('wasmtime::Store::set_epoch_deadline', 'VM epoch registration', 'No default VM store exists; installed adapters register the native StoreData.epoch_check callback at the requested one-tick interval.'),
    'absent_compatibility': ('Engine::precompile_compatibility_hash / DefaultHasher', 'Engine-compatible 64-bit compiled-artifact identity', 'No default engine can compile; installed adapters supply the exact compatibility hash used by native BLAKE3 cache keys.'),
    'absent_release': ('Wasmtime resource destructors', 'Native VM handles', 'No-op only for the unconfigured engine, which cannot create handles; configured adapters must release engine/component/prepared/store/instance resources.'),
    'discard_log': ('tracing', 'Application log sink', 'Default discards diagnostics; stderr extraction and trap enrichment still run natively.'),
}

def generate() -> dict:
    inventory = rust_inventory((ROOT / 'reference/ide_plugin_runtime.rs').read_text())
    symbols: dict[str, list[dict]] = {}
    for path in sorted((ROOT / 'pluginruntime').glob('*.v')):
        for definition in v_symbols(path.read_text()):
            symbols.setdefault(definition['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': definition['symbol']})
    def target(name: str) -> dict:
        items = symbols.get(name, [])
        if len(items) != 1:
            raise ValueError(f'expected exactly one native {name!r}, found {len(items)}')
        return items[0]
    functions = []
    for source in inventory['functions']:
        owner = [scope['name'] for scope in source['scope'] if scope['kind'] in ('impl', 'trait')]
        default = ('test_' + source['name']) if source['is_test'] else ((owner[-1] + '.') if owner else '') + source['name']
        names = OVERRIDES.get(source['id'], [default])
        entry = {'rust_id': source['id'], 'status': 'translated' if source['has_body'] else 'abstract', 'targets': [target(name) for name in names]}
        if source['id'] in NOTES:
            entry['notes'] = NOTES[source['id']]
        elif not source['has_body']:
            entry['notes'] = 'Precisely typed HostApi forwarding to the owned withost host callback record; missing imported implementations return explicit operation-specific errors.'
        functions.append(entry)
    replacements = {'WRITES': 'EngineCell', 'Json': 'TableJson'}
    declarations = []
    for source in inventory['declarations']:
        if source['kind'] == 'mod':
            continue
        name = replacements.get(source['name'], source['name'].lower() if source['kind'] == 'const' else source['name'])
        entry = {'rust_id': source['id'], 'status': 'translated', 'targets': [target(name)]}
        if source['name'] == 'WRITES':
            entry['notes'] = 'Engine-owned atomic writes counter plus process ID and engine identity replaces a mutable global counter; temporary cache writes are unique per configured engine and promoted by native rename.'
        declarations.append(entry)
    dependencies = [{'rust_symbol': item[0], 'reason': item[1], 'behavior': item[2], 'targets': [target(name)]} for name, item in DEPENDENCIES.items()]
    return {'schema': 1, 'source': SOURCE, 'upstream_commit': UPSTREAM_COMMIT, 'module': 'pluginruntime', 'comment_ledger': 'pluginruntime/source_comments.v', 'functions': functions, 'declarations': declarations, 'external_placeholders': dependencies}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    target = ROOT / 'pluginruntime/translation.json'
    text = json.dumps(generate(), ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if not target.is_file() or target.read_text() != text:
            print('pluginruntime/translation.json is stale', file=sys.stderr)
            return 1
    else:
        target.write_text(text)
    print('pluginruntime translation inventory is current')
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
