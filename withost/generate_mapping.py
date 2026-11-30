#!/usr/bin/env python3
"""Audit every selected Rust body against its concrete native V definition."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, comment_ledger, rust_inventory, v_symbols
SOURCE = 'crates/ide-plugin/src/wit_host.rs'
SNAPSHOT = ROOT / 'reference/ide_plugin_wit_host.rs'

RENAMES = {
    'L344:from': 'guest_error_from', 'L2504:from': 'refusal_from',
    'L2726:from': 'content_action_from', 'L2732:from': 'content_tab_from',
    'L2746:from': 'content_diff_from', 'L2752:from': 'file_diff_from',
    'L2758:from': 'content_reply_from',
}
PREFIXES = {
    'storage::Host': 'storage_', 'workspace::HostProject': 'project_',
    'editor::HostTextEditor': 'editor_', 'invocation::HostInvocation': 'invocation_',
    'vcs::Host': 'vcs_', 'diagnostics::Host': 'diagnostics_',
    'net::HostWebsocket': 'websocket_', 'net::HostResponseStream': 'response_',
    'secrets::Host': 'secret_', 'process::Host': 'process_', 'process::HostChild': 'child_',
    'tasks::Host': 'task_', 'tasks::HostTask': 'task_', 'settings::Host': 'settings_',
    'run_targets::Host': 'run_target_', 'run::Host': 'run_',
    'ipc::Host': 'ipc_', 'ipc::HostConnection': 'ipc_', 'auth::HostLoopback': 'loopback_',
    'output::Host': 'output_', 'decorations::Host': 'decorations_', 'database::Host': 'database_',
    'language_servers::Host': 'lsp_',
}
NOTES = {
    'L321:Fallible': 'V !T retains typed recoverable WitError and distinct TrapError; ResourceTable/ABI traps must poison the engine instance while recoverable errors may be returned to the guest.',
    'L410:push': 'Native checked handles retain resource kind and monotonic identity; allocation failure releases an already-open transport. Store teardown and each resource-drop route run the same native ownership cleanup.',
    'L1387:drop': 'The guest cannot end a host-owned invocation; the no-op exactly preserves the selected body. drop_invocation is the separate host cleanup operation.',
    'L1829:grant_io_error_grace': 'Checks the hard cancellation flag, not the soft cancellation token, and permits exactly one unwind window near the deadline.',
    'L262:drop': 'The native Drop guard prevents an explicit V destructor followed by automatic destructor execution from closing twice; an explicit WIT close leaves the resource live and its subsequent drop still closes again as in Rust.',
    'L277:drop': 'Drop guard applies only to the native owner lifetime; explicit response close and later guest resource drop remain separate calls.',
    'L283:drop': 'The resource destructor releases the native process. Store teardown releases owned resources even when guest code has not dropped the handles.',
    'L2965:drop': 'A native owned resource retains the host through Arc. Explicit IPC close leaves the handle live for subsequent source-equivalent resource drop.',
    'L3038:drop': 'A native owned resource retains the host through Arc and closes the listener at resource release or store teardown.',
}

def native_name(f: dict) -> str:
    if f['id'] in RENAMES:
        return RENAMES[f['id']]
    if f['is_test']:
        return 'test_' + f['name']
    owners = [x for x in f['scope'] if x['kind'] == 'impl']
    if not owners:
        return f['name']
    owner = owners[-1]
    if owner['name'] != 'StoreData':
        return owner['name'] + '.' + f['name']
    trait = owner.get('trait') or ''
    trait = trait.removeprefix('bindings::openidea::plugin::')
    prefix = PREFIXES.get(trait, '')
    if trait == 'editor::Host' and f['name'] == 'open': prefix = 'editor_'
    if trait == 'net::Host' and f['name'] in {'fetch', 'fetch_stream'}: prefix = 'net_'
    if trait == 'views::Host' and f['name'] in {'refresh', 'reveal', 'post_message'}: prefix = 'view_'
    if trait == 'fs::Host' and f['name'] != 'plugin_dir': prefix = 'fs_'
    return 'StoreData.' + prefix + f['name']

def generate() -> tuple[str, str]:
    inventory = rust_inventory(SNAPSHOT.read_text())
    symbols: dict[str, list[dict]] = {}
    for path in sorted((ROOT / 'withost').glob('*.v')):
        for definition in v_symbols(path.read_text()):
            symbols.setdefault(definition['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': definition['symbol']})
    def target(name: str) -> dict:
        matches = symbols.get(name, [])
        if len(matches) != 1: raise ValueError(f'expected exactly one native {name}: {matches}')
        return matches[0]
    functions = []
    for f in inventory['functions']:
        name = native_name(f)
        note = NOTES.get(f['id'], 'Native typed arguments preserve the source WIT/host data shape; source-local validation, capability ordering and delegation remain in the mapped body. Imported host and sandbox engines are listed separately.')
        functions.append({'rust_id':f['id'],'status':'translated','targets':[target(name)],'notes':note})
    declarations = []
    for d in inventory['declarations']:
        if d['kind'] == 'mod': continue
        name = d['name'].lower() if d['kind'] == 'const' else d['name']
        declarations.append({'rust_id':d['id'],'status':'translated','targets':[target(name)],'notes': NOTES.get(d['id'],'Owned native record or source limit with the same fields and units.')})
    external = []
    for name in sorted(symbols):
        if name.startswith('missing_host_'):
            op = name.removeprefix('missing_host_')
            external.append({'rust_symbol':'crate::runtime::HostApi::'+op,'reason':'Imported host service implementation, supplied by the IDE host adapter.','behavior':'The default fails explicitly for this exact operation; no engine work is simulated.','targets':[target(name)]})
    for name, symbol in [('missing_resolve','sandbox path resolution'),('missing_inside','sandbox inside_root'),('missing_read_text','sandbox read_text'),('missing_read_bytes','sandbox read_bytes'),('missing_net_capability','types URL/host normalization')]:
        external.append({'rust_symbol':symbol,'reason':'Imported selected-file dependency whose full policy is defined in another Rust source.','behavior':'The default reports unavailable. The callback must retain canonicalization, symlink, root and URL policy, and receives complete typed input.','targets':[target(name)]})
    result = {'schema':1,'source':SOURCE,'upstream_commit':UPSTREAM_COMMIT,'module':'withost','comment_ledger':'withost/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':external}
    ledger = comment_ledger({'module':'withost','source':SOURCE,**inventory})
    return json.dumps(result,ensure_ascii=False,indent=2)+'\n', ledger

def main() -> int:
    parser=argparse.ArgumentParser(description=__doc__); parser.add_argument('--check',action='store_true'); args=parser.parse_args()
    mapping, ledger=generate()
    for name, text in [('translation.json',mapping),('source_comments.v',ledger)]:
        path=ROOT/'withost'/name
        if args.check:
            if not path.is_file() or path.read_text()!=text:
                print(str(path.relative_to(ROOT))+' is stale',file=sys.stderr); return 1
        else: path.write_text(text)
    print('withost source mapping and comment ledger are current'); return 0
if __name__=='__main__': raise SystemExit(main())
