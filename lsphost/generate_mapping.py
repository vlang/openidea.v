#!/usr/bin/env python3
"""Rebuild the rank-11 source-to-native-symbol inventory from its pinned snapshot.

The mapping checks coverage and real symbols; behavior is independently tested.
"""
from __future__ import annotations
import argparse
import json
import re
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

SOURCE = 'crates/ide-host/src/ops/lsp.rs'
OVERRIDES = {
    'L149:at': ['completion_word_at', 'completion_identifier_rune'],
    'L1152:plugin_code_action': ['plugin_code_action'],
    'L2527:action_stub': ['action_stub'],
    'L20:begin_position_request': ['begin_position_request', 'position_worker', 'await_position'],
    'L207:plugin_call': ['plugin_call', 'plugin_worker'],
    'L1635:lsp_rename': ['lsp_rename', 'native_rename'],
    'L1749:merge_indexed_rename': ['merge_indexed_rename', 'deduplicate_workspace'],
}
NOTES = {
    'L20:begin_position_request': 'Native worker and cancellable channel wait preserve prompt cancellation during injection refresh and remove failed requests. The worker owns its project/token and a buffered result channel, so a slow imported adapter can finish safely after caller cancellation.',
    'L149:at': 'Native UTF-16 cursor scan and reverse UTF-8 identifier scan. The Unicode predicate is generated from Rust 1.96.0 Unicode 17 tables, preserving Other_Alphabetic and numeric codepoints that V category-L helpers omit.',
    'L207:plugin_call': 'A native worker owns its request/project/token. The caller awaits its typed result and uses the source default answer on plugin failure.',
    'L1749:merge_indexed_rename': 'Local overlap/rename-path/insertion logic remains here. The imported WorkspaceEdit::deduplicate contract is implemented natively as a supporting helper for this operation.',
    'L1152:plugin_code_action': 'The cfg(test) helper maps one root to the production multi-root implementation.',
    'L2527:action_stub': 'Test-only constructor preserving the server-owned action shape.',
    'L2433:python_optimize_imports_without_a_server_runs_ruff_on_the_unsaved_text': 'Executes a real fixture Ruff process with native argv/stdin. The imported Ruff/document engines are supplied as typed fixtures; source fallback/error/staleness behavior is native.',
    'L2817:declaration_names_are_told_apart_from_uses': 'Exercises the source-local node/parent-field predicate with typed syntax-node fixtures. Tree-sitter parsing belongs to an imported syntax engine and is not claimed by this test.',
    'L2835:positions_inside_string_literals_are_told_apart': 'Exercises the source-local string-ancestor predicate with typed node fixtures; imported parsers remain adapters.',
    'L2853:indexed_names_on_code_identifiers_are_told_apart_from_strings_and_comments': 'Exercises native identifier-kind filtering against the source language cases with typed syntax nodes, without claiming imported Tree-sitter parser coverage.',
}
DEPENDENCIES = {
    'missing_document': ('Project.documents and syntax engine', 'Imported document snapshots, syntax lookup, workspace-edit preparation/application, and history', 'Explicit unavailable results until installed. The native host owns request/version/hash/UTF-16/root checks and action sequencing; adapters receive owned typed requests and a borrowed live cancellation token.'),
    'missing_plugin': ('crate::plugins::PluginHost', 'Imported plugin provider registry and engines, merge DTO helpers, language commands and visuals', 'Explicit unavailable results for configured-but-missing operations. Optional absent providers return false through the registry predicates; source-local fallback and error policies remain implemented in the V host.'),
    'missing_external': ('Imported Maven, Python/Ruff, formatting, revision and Kotlin engines', 'Sibling host operations defined outside ops/lsp.rs', 'Each enum operation receives its exact typed request/project and live token. Missing required work fails explicitly; no synthetic successful edits or downloads are returned.'),
    'missing_server': ('ide_lsp sibling methods not contained in the translated manager', 'Injection, Java refactoring/snapshot, generation and server-name operations', 'The native adapter calls the real lspmanager implementation for ported methods; absent sibling operations return an explicit unavailable error unless an application supplies them.'),
    'missing_answer_message': ('ide_lsp::handler::answer_message_request', 'Imported language-server message-request registry', 'Fails explicitly when no registry adapter is installed.'),
}

def generate() -> dict:
    rust = (ROOT / 'reference/ide_host_ops_lsp.rs').read_text()
    port = rust_inventory(rust)
    symbols: dict[str,list[dict]] = {}
    for path in sorted((ROOT / 'lsphost').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file':path.relative_to(ROOT).as_posix(), 'symbol':symbol['symbol']})
    def target(name: str) -> dict:
        found = symbols.get(name, [])
        if len(found) != 1:
            raise ValueError(f'expected one native symbol {name!r}, got {len(found)}')
        return found[0]
    functions = []
    for source in port['functions']:
        key = source['id']
        owner = [s['name'] for s in source['scope'] if s['kind']=='impl']
        default = ('test_'+source['name']) if source['is_test'] else (owner[-1]+'.' if owner else '')+source['name']
        entry = {'rust_id':key, 'status':'translated', 'targets':[target(name) for name in OVERRIDES.get(key,[default])]}
        if key in NOTES: entry['notes'] = NOTES[key]
        functions.append(entry)
    replacements = {'PLUGIN_SERVER':'plugin_server', 'ORGANIZE_IMPORTS':'organize_imports', 'RUFF_ORGANIZE_IMPORTS':'ruff_organize_imports_kind'}
    declarations = [{'rust_id':s['id'], 'status':'translated', 'targets':[target(replacements.get(s['name'],s['name']))]} for s in port['declarations'] if s['kind']!='mod']
    dependencies = [{'rust_symbol':v[0], 'reason':v[1], 'behavior':v[2], 'targets':[target(k)]} for k,v in DEPENDENCIES.items()]
    source_names = [name.strip() for name in rust.split('ide_command::domain!(',1)[1].split('lsp:',1)[1].split(');',1)[0].split(',') if name.strip()]
    source_attributes = {f['name']:f['attributes'] for f in port['functions']}
    command_entries = [{'name':name, 'trust':'trusted' if '[command(trust=trusted)]' in source_attributes[name] else 'always'} for name in source_names]
    native_entries = [{'name':name, 'trust':trust} for name,trust in re.findall(r"CommandDescriptor\s*\{\s*name:\s*'(\w+)'\s*,?\s*trust:\s*\.(\w+)", (ROOT/'lsphost/domain_d_ownership.v').read_text())]
    if command_entries != native_entries:
        raise ValueError('native command descriptors differ from the source domain/trust attributes')
    domain = {'name':'lsp', 'descriptors':target('command_descriptors'), 'authorize':target('authorize_command'), 'commands':command_entries}
    return {'schema':1, 'source':SOURCE, 'upstream_commit':UPSTREAM_COMMIT, 'module':'lsphost', 'comment_ledger':'lsphost/source_comments.v', 'functions':functions, 'declarations':declarations, 'external_placeholders':dependencies, 'command_domain':domain}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    path = ROOT / 'lsphost/translation.json'
    contents = json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
    if args.check:
        if not path.exists() or path.read_text()!=contents:
            print('lsphost/translation.json is stale',file=sys.stderr)
            return 1
    else: path.write_text(contents)
    print('lsphost translation inventory is current')
    return 0

if __name__=='__main__':
    raise SystemExit(main())
