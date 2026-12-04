#!/usr/bin/env python3
"""Regenerate the rank-41 agent memory function/declaration map and comment ledger."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = 'crates/ide-agent/src/memory.rs'
SNAPSHOT = ROOT / 'reference/ide_agent_memory.rs'

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    source = SNAPSHOT.read_bytes()
    if len(source) != 81948 or source.count(b'\n') != 2039:
        raise SystemExit('rank-41 source snapshot differs from top100.txt')
    inventory = audit.rust_inventory(source.decode())
    definitions = {}
    for path in sorted((ROOT / 'agentmemory').glob('*.v')):
        for definition in audit.v_symbols(path.read_text()):
            definitions[definition['symbol']] = str(path.relative_to(ROOT))
    def target(symbol):
        if symbol not in definitions:
            raise SystemExit('absent native target: ' + symbol)
        return {'file': definitions[symbol], 'symbol': symbol}
    functions = []
    for item in inventory['functions']:
        name = item['name']
        if name == 'default': symbol = 'default_memory_policy'
        elif item['qualified_name'].startswith('Frontmatter::'):
            symbol = 'parse_frontmatter' if name == 'parse' else 'Frontmatter.' + name
        elif item['is_test'] and name != 'write': symbol = 'test_' + name
        else: symbol = name
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]}
        if name == 'discover_memories':
            entry['targets'] += [target(s) for s in ['Collector.push', 'Collector.add_file', 'Collector.add_tree']]
            entry['notes'] = 'The original push/qualify closures are explicit collector methods. Canonical dedup preserves first discovery and secondary-source order; the same file/scan sequence, base-root qualification and two-level non-symlink monorepo policy remain native.'
        if name in {'get', 'list', 'body_text', 'normalize_provider_id'}:
            entry['notes'] = 'Returns an independently owned native snapshot instead of retaining a borrowed view; content, source ordering, matching and caller lifetime remain unchanged.'
        if name in {'delete_memory', 'promote_memory', 'reset_provider_memory'}:
            entry['notes'] = 'File deletion uses the operating-system unlink/DeleteFile primitive, never C remove; only file-not-found is treated as successful absence. Selected source eligibility and error propagation remain in V.'
        if name in {'stage', 'remove_farm'}:
            entry['notes'] = 'The source directory removal is expressed by a native helper that removes a root symlink itself and never traverses its target. Provider-specific staging and delivery remain native V.'
        if name == 'modified_millis':
            entry['notes'] = 'A narrow platform metadata accessor retains millisecond precision and rejects pre-epoch timestamps; all parsing/discovery and policy remain native V.'
        functions.append(entry)
    declarations = []
    for item in inventory['declarations']:
        if item['kind'] == 'mod': continue
        symbol = item['name'].lower() if item['kind'] == 'const' else item['name']
        entry = {'rust_id': item['id'], 'status': 'translated', 'targets': [target(symbol)]}
        if symbol == 'Delivery':
            entry['targets'] += [target('Delivery.to_json'), target('delivery_from_json')]
            entry['notes'] = 'The exact camelCase, default-on-missing, skip-empty and optional-false wire contracts are explicit native codecs; unknown fields are ignored and known duplicate keys are rejected.'
        declarations.append(entry)
    mapping = {
        'source': SOURCE,
        'upstream_commit': audit.UPSTREAM_COMMIT,
        'source_sha256': audit.digest(source),
        'source_counts': inventory['summary'],
        'ownership': 'Requires v -ownership. Policy/discovery inputs are borrowed; consuming resolution APIs transfer entry vectors. Entries, policies, frontmatter, delivery and returned paths own their storage and implement explicit independent clones. No raw owner pointers, disabled move checking, retained callbacks, or unavailable selected-source bodies are used.',
        'functions': functions,
        'declarations': declarations,
        'external_placeholders': [],
        'comment_ledger': 'agentmemory/source_comments.v',
    }
    outputs = {
        ROOT / 'agentmemory/source_comments.v': audit.comment_ledger({'module': 'agentmemory', 'source': SOURCE, **inventory}),
        ROOT / 'agentmemory/translation.json': json.dumps(mapping, ensure_ascii=False, indent=2) + '\n',
    }
    if args.check:
        stale = [str(p.relative_to(ROOT)) for p, text in outputs.items() if not p.is_file() or p.read_text() != text]
        if stale: raise SystemExit('stale agentmemory output: ' + ', '.join(stale))
    else:
        for path, text in outputs.items(): path.write_text(text)
    print(f"agentmemory {'current' if args.check else 'generated'}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")

if __name__ == '__main__': main()
