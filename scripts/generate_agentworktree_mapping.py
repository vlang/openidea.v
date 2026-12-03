#!/usr/bin/env python3
"""Regenerate rank-33 provenance, exact comment ledger and reviewed native targets."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-agent/src/worktree.rs'
SNAPSHOT = ROOT / 'reference/ide_agent_worktree.rs'


def generated() -> dict[Path, str]:
    data = SNAPSHOT.read_bytes()
    if len(data) != 87285 or data.count(b'\n') != 1947:
        raise SystemExit('rank-33 snapshot no longer matches top100.txt')
    inventory = audit.rust_inventory(data.decode('utf-8'))
    assert inventory['summary']['functions'] == 89
    assert inventory['summary']['comments'] == 175
    symbols = {}
    for path in sorted((ROOT / 'agentworktree').glob('*.v')):
        for item in audit.v_symbols(path.read_text()):
            symbols[item['symbol']] = str(path.relative_to(ROOT))

    def target(symbol: str) -> list[dict]:
        if symbol not in symbols:
            raise SystemExit('native target is absent: ' + symbol)
        return [{'file': symbols[symbol], 'symbol': symbol}]

    aliases = {
        'L59:of': 'Worktrees.turn_repos', 'L67:owner': 'TurnRepos.owner',
        'L72:head_then': 'TurnRepos.head_then', 'L378:cwd': 'TaskBase.cwd',
        'L385:changes': 'TaskBase.changes', 'L396:read_changes': 'TaskBase.read_changes',
        'L464:grouped_changes': 'TaskBase.grouped_changes', 'L495:rev': 'TaskBase.rev',
        'L523:new': 'new_confined', 'L534:allows': 'Confined.allows',
        'L918:copy_name': 'TurnStart.copy_name',
    }
    methods = {
        'discover', 'nested_repos', 'spans_repos', 'nested_changes', 'repo_at', 'head_of',
        'head_commit', 'create', 'remove', 'changes', 'rename_sources', 'commits', 'accept',
        'snapshot', 'save_before', 'restore_content', 'restore', 'plan_restore', 'start_turn',
        'rewind', 'changed_in_turn', 'at_turn_start', 'line_stats', 'turn_changes', 'turn_text',
        'restore_turn', 'file_at',
    }
    helpers = {'git', 'accept_repo', 'listed'}
    extras = {
        'L551:accept': ['Worktrees.accept_target', 'accept_write', 'Worktrees.accept_apply', 'skip', 'refuse', 'unicode_lower'],
        'L985:rewind': ['unicode_lower'],
        'L523:new': ['canonical', 'resolve_real', 'simplify_windows_canonical'],
        'L534:allows': ['names_git_dir', 'reaches_git_dir', 'component_prefix', 'direct_link', 'windows_name_surrogate'],
        'L747:saved_name': ['sip_round'],
        'L1133:turn_text': ['Worktrees.selected_encoding'],
        'L1150:rel_in': ['relative_file', 'relative', 'lossy_utf8'],
    }
    notes = {
        'L20:discover': 'The typed repository-discovery primitive returns an absent/present owned record; this selected wrapper enables Git execution exactly as in Rust.',
        'L161:create': 'The unique-slug predicate is expanded into the equivalent native loop so callback captures do not retain untracked owning contexts in the pinned compiler.',
        'L210:retrying': 'A mutable typed RetryOperation replaces FnMut; native OS NotFound (code 2) remains distinct from application ErrorKind values.',
        'L378:cwd': 'Returns an owned path snapshot instead of an escaping borrowed field reference; the selected variant dispatch is unchanged.',
        'L523:new': 'The native canonical path retains dunce 1.0.5\'s exact safe-VerbatimDisk policy: unsafe disk paths and all VerbatimUNC paths keep their prefixes. Interior NUL fails before crossing the C string boundary.',
        'L534:allows': 'Direct-link checks use lstat on Unix and the Windows reparse-tag name-surrogate bit, preserving non-surrogate cloud/WOF files. The imported real-path algorithm keeps missing trailing components and verbatim-prefix path semantics.',
        'L551:accept': 'Named native helpers replace the source closures. Both rename paths are preflighted before writes; unreadable checkout files remain protected. Rust Unicode lowercase controls the case-only branch.',
        'L682:stamp': 'Native metadata supplies file length and nanosecond timestamps. Two u64 limbs retain the complete u128 value; missing metadata and times before the Unix epoch remain None.',
        'L747:saved_name': 'Native zero-key SipHash-1-3 includes Rust str Hash\'s 0xff terminator and fixed 16-digit hexadecimal output, preserving legacy saved-copy names.',
        'L903:turn_copy_name': 'Native BLAKE3 hashes the exact path/NUL/presence/length/u128 little-endian byte sequence.',
        'L985:rewind': 'All reads and restoration planning finish before any file changes. Case-colliding paths retain their writes even when current bytes compare equal.',
        'L1012:put_back': 'Two stable passes implement the source stable sort: removals precede writes. Only exact saved pre-task copies are restamped.',
        'L1133:turn_text': 'Dispatches the imported Encoding.decode primitive, which recognizes BOMs independently of the selected encoding.',
        'L1172:file_at': 'Dispatches the separate imported repository decode_raw primitive, which strips only a matching BOM and decodes without BOM override. No ASCII conversion is applied by From<&Encoding>.',
        'L1236:removing_waits_for_a_windows_file_lock_to_be_released': 'Preserves the real Windows sharing-denied file lock and delayed owned release; the body is Windows-gated and is not executed on Linux.',
        'L1764:accept_does_not_write_into_the_checkouts_git_folder_through_its_short_name': 'Preserves the Windows 8.3-name regression and its explicit skip when short-name creation is disabled.',
        'L1745:accept_leaves_a_checkout_file_it_cannot_read': 'Retains the Unix read-permission fixture and source skip when the current account can still read the chmod-protected file.',
        'L1306:attributed_changes_only_diff_the_owning_checkout': 'Fifteen real repository fixtures retain the touched-owner requirement; a typed guard refuses any diff dispatched to the other fourteen roots.',
    }
    functions = []
    for item in inventory['functions']:
        key, name = item['id'], item['name']
        if item['is_test']:
            symbol = name if name in helpers else 'test_' + name
        else:
            symbol = aliases.get(key, 'Worktrees.' + name if name in methods else name)
        row = {'rust_id': key, 'status': 'translated', 'targets': target(symbol)}
        for extra in extras.get(key, []):
            row['targets'] += target(extra)
        if key in notes:
            row['notes'] = notes[key]
        functions.append(row)

    constants = {'REMOVE_ATTEMPTS': 'remove_attempts', 'REMOVE_PAUSE': 'remove_pause', 'SAVED_MAX': 'saved_max'}
    declarations = []
    for item in inventory['declarations']:
        if item['kind'] == 'mod':
            continue
        name = item['name']
        row = {'rust_id': item['id'], 'status': 'translated', 'targets': target(constants.get(name, name))}
        if name == 'TurnStart':
            row['targets'] += target('TurnStart.to_json') + target('decode_turn_start')
            row['notes'] = 'Explicit serde-compatible JSON preserves omitted fields, changed=None versus Some(empty), Stamp=null, and exact unsigned u64/u128 JSON integers. Use this codec rather than generic V JSON for persistence.'
        if name == 'Stamp':
            row['notes'] = 'present distinguishes None from Some; modified_high/modified_low are the exact unsigned 128-bit nanosecond value. The explicit TurnStart codec emits the Rust tuple/null representation.'
        if name == 'TaskBase':
            row['targets'] += target('TaskKind') + target('worktree') + target('local')
            row['notes'] = 'A native tagged owned record and consuming constructors represent the worktree/local variants. Local start remains optional; the worktree constructor requires its base revision.'
        declarations.append(row)

    dependencies = [
        ('ide_vcs::Repos::discover', 'missing_repositories', 'Complete nested-repository discovery, including the imported repository exclusion/ownership policy.'),
        ('ide_vcs::Repo::status', 'missing_status', 'The unselected status engine, including staged/unstaged and original rename paths.'),
        ('ide_vcs::Repo::diff_with_worktree', 'missing_diff_worktree', 'The unselected worktree diff engine and its rename classification.'),
        ('ide_vcs::Repo::numstat_with_worktree', 'missing_numstat_worktree', 'The unselected worktree statistics engine.'),
        ('ide_vcs::Repo::log', 'missing_log', 'The unselected history query engine and its ordered commit records.'),
        ('ide_vcs::Repo::commit_files', 'missing_commit_files', 'The unselected per-commit file/rename engine.'),
        ('ide_vcs::Repo::diff_numstat', 'missing_diff_numstat', 'The unselected revision statistics engine.'),
        ('ide_vcs::Repo::diff_revisions', 'missing_diff_revisions', 'The unselected revision diff engine and its rename classification.'),
        ('ide_vcs::diff_hunks', 'missing_line_diff', 'The exact imported Histogram hunk algorithm; source-local byte/text conversion and count aggregation remain native.'),
        ('ide_vfs::load_text', 'missing_load_encoding', 'The imported live-document text/encoding loader.'),
        ('encoding_rs::Encoding::for_label', 'missing_encoding_for_label', 'The imported encoding-label registry, including aliases and absent labels.'),
        ('ide_vfs::detect_encoding', 'missing_detect_encoding', 'The imported text encoding detector.'),
        ('encoding_rs::Encoding::decode', 'missing_decode', 'The imported BOM-aware decoder used by turn_text.'),
        ('ide_vcs::text_encoding::decode_raw', 'missing_decode_raw', 'The imported selected-encoding decoder used by repository file_at: strip only a matching BOM and do not override the encoding from a different BOM.'),
    ]
    external = []
    for rust, native, reason in dependencies:
        external.append({'rust_symbol': rust, 'reason': reason,
                         'behavior': 'Services exposes an owning typed context and borrowed callback inputs. Missing fallible adapters return explicit errors; missing infallible adapters panic explicitly. Deterministic test adapters are confined to runtime_test.v and are not production defaults.',
                         'targets': target(native)})
    mapping = {
        'schema': 1, 'module': 'agentworktree', 'source': SOURCE,
        'upstream_commit': audit.UPSTREAM_COMMIT, 'source_sha256': audit.digest(data),
        'source_counts': inventory['summary'], 'comment_ledger': 'agentworktree/source_comments.v',
        'ownership': 'Requires v -ownership. Worktrees owns its typed Services/Context; operations borrow these owners, paths, change lists and snapshots. Task constructors consume roots/revisions; returned records own all strings, maps and byte arrays. IClone snapshots are independent. Native metadata/canonicalization FFI closes handles before returning; the Windows test lock has a Drop owner.',
        'functions': functions, 'declarations': declarations, 'external_placeholders': external,
        'native_adapters': [
            'gitcli argv execution for repository discovery, full branch identity, HEAD, merge-base, worktree add/remove and literal-path blob reads',
            'Rust-style path joining/components, exact dunce 1.0.5 Windows canonical prefixes, real ancestor resolution and name-surrogate metadata confinement',
            'OS metadata with full nanosecond timestamp arithmetic; no runtime Rust dependency',
            'SipHash-1-3 legacy names, BLAKE3 shared-copy names and exact lexical u128 JSON persistence',
            'Rust 1.96 Unicode 17 lowercase, including dotted-I expansion and contextual final sigma; table provenance/license retained in the module',
        ],
    }
    ledger = audit.comment_ledger({'module': 'agentworktree', 'source': SOURCE, **inventory})
    return {ROOT / 'agentworktree/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
            ROOT / 'agentworktree/source_comments.v': ledger}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    for path, content in generated().items():
        if args.check:
            if not path.is_file() or path.read_text() != content:
                raise SystemExit(str(path.relative_to(ROOT)) + ' is stale')
        else:
            path.write_text(content)
    print('agentworktree: 89 functions, 10 declarations, 175 comments and 14 imported boundaries are current')


if __name__ == '__main__':
    main()
