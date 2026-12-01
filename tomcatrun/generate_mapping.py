#!/usr/bin/env python3
"""Map the exact rank-16 inventory to executable native V definitions."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols
SOURCE = 'crates/ide-run/src/tomcat.rs'

def generate():
    source = rust_inventory((ROOT / 'reference/ide_run_tomcat.rs').read_text())
    symbols = {}
    for path in sorted((ROOT / 'tomcatrun').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file': path.relative_to(ROOT).as_posix(), 'symbol': symbol['symbol']})
    def target(name):
        matches = symbols.get(name, [])
        if len(matches) != 1:
            raise ValueError(f'expected one native definition of {name}, got {len(matches)}')
        return matches[0]
    functions = []
    for function in source['functions']:
        name = function['name']
        if name == 'hash': name = 'hash_tree'
        if function['is_test'] and name not in symbols: name = 'test_' + name
        row = {'rust_id': function['id'], 'status': 'translated', 'targets': [target(name)]}
        if name == 'detect_installations':
            row['targets'].append(target('detect_installations_in'))
            row['notes'] = 'The default entry captures the host environment once. The injectable native helper retains the complete JetBrains, Homebrew, environment and filesystem candidate ordering and canonical deduplication.'
        if name == 'deployment':
            row['targets'].extend(target(n) for n in ('artifact_war','artifact_deployment','manual_deployment'))
            row['notes'] = 'Native helpers retain complete source dispatch, archive-selection and path-validation behavior while keeping owning temporaries at function scope for the pinned compiler cleanup rules.'
        if name == 'module_dir': row['notes'] = 'Borrowed optional path is represented as a borrowed string; an absent path and an empty Path both join to the project root, preserving the source result without transferring caller storage.'
        if name == 'artifact_module_dir':
            row['targets'].extend(target(n) for n in ('artifact_gradle_dir', 'artifact_maven_dir'))
            row['notes'] = 'The Maven and Gradle selector parsers use native helpers with borrowed selector text and function-scope owned temporaries to retain cleanup correctness on the pinned compiler.'
        if name == 'web_sources':
            row['targets'].append(target('maven_web_sources'))
            row['notes'] = 'The Maven branch retains the XML source and resource loops in a native helper with function-scope owners for the pinned compiler cleanup rules.'
        if name == 'remove_stale': row['notes'] = 'The nested Rust helper is a private native top-level recursive function with explicit borrowed root, directory and expected-path map.'
        if name == 'hash_tree': row['notes'] = 'The nested test helper recursively inventories sorted names, entry kinds and contents for a SHA-256 source-tree fingerprint; the assertions compare unchanged trees rather than a Rust-specific hasher value.'
        if name == 'parse_optional_port': row['notes'] = 'A result containing OptionalPort preserves Result<Option<u16>>, which this V compiler cannot express as a combined result/option type.'
        if name in ('tag','tag_block','war_plugin'): row['notes'] = 'Returns an owned string slice while borrowing the XML input. The native callers never retain a view into temporary input.'
        if name in ('test_rejects_war_reserved_device_paths','test_prepares_plain_windows_paths_from_verbatim_root'):
            row['notes'] = 'Native Windows-only runtime assertions preserve the source platform gate; they are not reported as executed on Linux.'
        functions.append(row)
    declarations = []
    for declaration in source['declarations']:
        if declaration['kind'] == 'mod': continue
        name = declaration['name'].lower() if declaration['kind'] == 'const' else declaration['name']
        declarations.append({'rust_id': declaration['id'], 'status':'translated','targets':[target(name)]})
    return {'schema':1,'source':SOURCE,'upstream_commit':UPSTREAM_COMMIT,'module':'tomcatrun','comment_ledger':'tomcatrun/source_comments.v','ownership':'Public configuration records, installation metadata, XML and deployment paths own their storage. Policy and filesystem operations borrow inputs; prepare exclusively mutates its borrowed RunConfig. No Rust runtime or unavailable backend is involved.','functions':functions,'declarations':declarations,'external_placeholders':[]}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--check',action='store_true');args=p.parse_args()
    path=ROOT/'tomcatrun/translation.json';text=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
    if args.check:
        if not path.exists() or path.read_text()!=text: print('tomcatrun/translation.json is stale',file=sys.stderr);return 1
    else:path.write_text(text)
    print('tomcatrun translation inventory is current');return 0
if __name__=='__main__':raise SystemExit(main())
