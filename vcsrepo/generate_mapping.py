#!/usr/bin/env python3
"""Map the exact rank 19 inventory to independently auditable native definitions.

Coverage is structural evidence, not proof of semantic equivalence. Runtime
checks separately cover source-local decisions and typed imported calls.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

OVERRIDES = {
    'L1098:builds_full_and_shallow_clone_commands': 'test_builds_full_and_shallow_clone_commands',
    'L1172:discover': 'discover',
    'L2656:enter': 'enter',
    'L2660:enter_with': 'enter_with',
}
NOTES = {
    'L1131:diff_hunks': 'The imported imara Histogram engine is an explicit LineDiffer argument. No approximate grouping algorithm or successful empty fallback replaces that imported implementation.',
    'L1172:discover': 'Associated Rust constructor is a named native constructor. The default adapter discovers via the existing restricted gitcli runner, reports absent/bare repositories distinctly and retains the project-opening Git setting.',
    'L1176:root': 'The native getter returns an owned path snapshot; this preserves the selected root without exporting a borrow through an Arc dereference that could outlive a dropped caller handle.',
    'L1432:enable_log_index': 'The BLAKE3 key is native and exact. The default imported index adapter computes directly without a persistent cache; hosts can install the actual imported cache primitives.',
    'L1475:log_details_batch_cancellable': 'Native cancellation per item, signed-header detection including gpgsig-sha256, E/N defaults, permission gating, unique verification ids, ordered output, signature TTL/generation guards and containing-branch assignment. Imported object/index/signature primitives have separate typed callbacks.',
    'L1762:preview_partial_commit': 'Native relative-path validation precedes the imported partial-text operation; the tuple is represented by PartialText and the public result selects its text.',
    'L2010:stash_push': 'Native scope and shared-reflog lock enclose the imported operation. The lock file is persistent and the common Git directory is used for linked worktrees.',
    'L2022:stash_apply': 'Native scope and shared-reflog lock enclose the imported operation; the displayed index becomes the exact stash@{N} revision.',
    'L2029:stash_branch': 'Native scope and shared-reflog lock enclose the imported operation; the displayed index becomes the exact stash@{N} revision.',
    'L2046:stash_drop': 'Native scope and shared-reflog lock enclose the imported operation.',
    'L2057:stash_clear': 'Native scope and shared-reflog lock surround the existing gitcli runner.',
    'L2141:pull_with_options': 'Source-local tag arguments, project-update submodule policy, before/after-saving branch checks, command invocation and error precedence are native. The imported preservation operation is split into typed acquisition and restoration primitives to keep the source-local action visible.',
    'L2323:continue_operation_with': 'The imported ops operation receives a typed resume callback with explicit argument context; its implementation can retain preparation and post-resume cleanup while native code preserves the source callback handoff and empty-pick action.',
    'L2365:skip_operation_with': 'The imported ops operation receives a typed resume callback with explicit argument context; its implementation can retain preparation and post-resume cleanup while native code preserves the source callback handoff and empty-pick action.',
    'L2640:decode_conflict_blobs': 'The three ordered optional results use named base/ours/theirs members. None remains distinct from a present empty text, and the supplied document codec performs decoding.',
    'L2660:enter_with': 'A mutex-protected map keyed by sync.thread_id implements the source thread-local grant. The outer executable wins and nested scopes can only restrict its permission.',
    'L2690:with_git_executable': 'Generic callback invocation uses an explicit restore guard and runs exactly once; the opening setting does not grant execution. V has separate ordinary and fallible callback entry points, both sharing the same restore guard.',
}


def generate():
    rust = rust_inventory((ROOT / 'reference/ide_vcs_lib.rs').read_text())
    symbols = {}
    for path in sorted((ROOT / 'vcsrepo').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file':path.relative_to(ROOT).as_posix(),'symbol':symbol['symbol']})
    def target(name):
        hits = symbols.get(name, [])
        if len(hits) != 1:
            raise ValueError(f'Expected exactly one target {name}: {hits}')
        return hits[0]
    functions=[]
    for source in rust['functions']:
        owners=[scope['name'] for scope in source['scope'] if scope['kind']=='impl']
        symbol=(owners[-1]+'.' if owners else '')+source['name']
        key=source['id']
        entry={'rust_id':key,'status':'translated','targets':[target(OVERRIDES.get(key,symbol))]}
        if key == 'L2690:with_git_executable':
            entry['targets'] += [target('with_git_executable_result'), target('enter_opening')]
        if key in NOTES: entry['notes']=NOTES[key]
        functions.append(entry)
    declarations=[]
    for source in rust['declarations']:
        if source['kind']=='mod':continue
        symbol=source['name']
        entry={'rust_id':source['id'],'status':'translated'}
        if symbol in {'EXECUTION','OPENING_GIT'}:
            entry['targets']=[target('execution'),target('ThreadScopes')]
            entry['notes']='Independent execution/opening maps are protected by one mutex and keyed by thread id; scope Drop restores the previous record and removes outermost records.'
        else:entry['targets']=[target(symbol)]
        declarations.append(entry)
    imported=json.loads((ROOT/'vcsrepo/imported_dependencies.json').read_text())
    external=[]
    for dependency in imported:
        name='missing_'+dependency['name']
        if name not in symbols:continue
        external.append({'rust_symbol':'; '.join(dependency['imported']),
                         'reason':'Implementation belongs to a sibling module outside the selected crates/ide-vcs/src/lib.rs; the source facade only delegates to it.',
                         'behavior':('Explicit unavailable error; no repository mutation or successful synthetic result.' if dependency['return'].startswith('!') else 'Explicit panic naming the unavailable infallible imported engine. Install the exact Histogram/partial-patch provider; absence never becomes an empty no-difference answer.'),
                         'targets':[target(name)]})
    return {'schema':1,'source':'crates/ide-vcs/src/lib.rs','upstream_commit':UPSTREAM_COMMIT,
            'module':'vcsrepo','comment_ledger':'vcsrepo/source_comments.v',
            'ownership':'Requires v -ownership. Repo is an Arc owner; dependencies own their context and calls borrow it. Shared mutable data uses an owned state channel. Returned DTOs are owned snapshots; scopes and locks restore/release through Drop.',
            'functions':functions,'declarations':declarations,'external_placeholders':external}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    content=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
    path=ROOT/'vcsrepo/translation.json'
    if args.check:
        if not path.is_file() or path.read_text()!=content:
            print('vcsrepo/translation.json is stale',file=sys.stderr)
            return 1
    else:path.write_text(content)
    print('vcsrepo translation mapping is current')
    return 0

if __name__=='__main__':raise SystemExit(main())
