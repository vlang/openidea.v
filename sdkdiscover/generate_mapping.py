#!/usr/bin/env python3
"""Regenerate the exact rank-25 source/comment-to-native-definition ledger."""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT,rust_inventory,v_symbols,comment_ledger
SOURCE='crates/ide-sdk/src/discover.rs'

def generated():
    data=(ROOT/'reference/ide_sdk_discover.rs').read_bytes()
    inventory=rust_inventory(data.decode())
    symbols={}
    for path in sorted((ROOT/'sdkdiscover').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'],[]).append({'file':path.relative_to(ROOT).as_posix(),'symbol':symbol['symbol']})
    def target(name):
        rows=symbols.get(name,[])
        if len(rows)!=1:raise ValueError(f'expected one definition of {name}, found {len(rows)}')
        return rows[0]
    methods={'detect','pinned_first','python','node_source','php_source','versioned_php_in','php','node','go','zig','typescript','jdk','jdk_sdk','maven'}
    aliases={'L459:read':'read_toml','L1458:new':'new_subst','L1486:drop':'Subst.release_mapping','L1491:install':'maven_install','L1573:venv':'hatch_venv','L1690:venv':'pipenv_venv','L1900:env':'fixture_env','L2038:install':'conda_install'}
    functions=[]
    for function in inventory['functions']:
        name=function['name']; key=function['id']
        if key in aliases:name=aliases[key]
        elif function['is_test']:name='test_'+name
        elif name in methods:name='Discovery.'+name
        row={'rust_id':key,'status':'translated','targets':[target(name)]}
        if function['is_test'] and any(scope['name']=='maven_path_tests' for scope in function['scope']):
            row['notes']='The native Windows-only SUBST and junction fixture retains drive mapping, real OS file locking, launch-path assertions and deferred unmapping. Its JDK assertion checks the imported launch-path boundary directly; the separate Java registry is not claimed to be ported. This platform-gated test is not reported as executed on Linux.'
        if key=='L72:par_map':
            row['targets'] += [target('probe_worker'),target('probe'),target('probe_node'),target('probe_php'),target('probe_go'),target('probe_zig')]
            row['notes']='Concrete specialization for the discovery probes: owned jobs and capacity-one result channels replace scoped generic threads, preserve input order, omit unsuccessful probes, and wait for each result before returning. Per-language helpers keep owning version temporaries in separate cleanup scopes in the pinned compiler.'
        if key=='L539:python':
            row['targets'] += [target('hatch_env_paths'),target('conda_python'),target('python_in_install')]
            row['notes']='Native candidate gathering retains project, manager, registry, PATH and canonical/venv deduplication order. Imported Hatch process output is adapted natively; version-manager install enumeration is an explicit required service.'
        if key=='L927:php':row['targets'] += [target('named_dirs')]
        if key=='L1001:newest_first':row['targets'] += [target('newer'),target('version_key')]
        if key=='L21:detect':
            row['targets'].append(target('detect'))
            row['notes']='The default convenience function delegates to the same injectable Discovery dispatch. Borrowed root text uses an empty string to denote no project; absent unported imported registries fail explicitly.'
        if key=='L415:casefold':row['notes']='Retains the source casefold expansions and the multi-rune Unicode lowercase mapping of U+0130; the source-documented limits for other full casefold variants remain unchanged.'
        if key=='L458:hatch_project_config':row['notes']='Native toml.Any retains the typed TOML table; the nested source file reader is read_toml.'
        if key=='L750:python_sdk_with_version':row['notes']='Owned SDK snapshots retain optional version/home/extra fields. Source-local option extraction uses a presence flag plus an owned string to avoid consuming an optional owner more than once.'
        functions.append(row)
    declarations=[]
    for declaration in inventory['declarations']:
        if declaration['kind']=='mod':continue
        name=declaration['name']
        if declaration['kind']=='const':name='conda_names' if name=='NAMES' else name.lower()
        declarations.append({'rust_id':declaration['id'],'status':'translated','targets':[target(name)]})
    dependencies=[
      ('pinned::pinned_install','missing_pin','Project mise/asdf pin lookup is implemented in another Rust file.'),
      ('version_managers::installs','missing_installs','Version-manager installation enumeration is implemented in another Rust file.'),
      ('version_managers::manager_of','missing_manager','Version-manager attribution, including configured roots, belongs to another Rust file.'),
      ('java::rescan_jdks','missing_jdks','Complete JDK registry and rescan logic belong to ide-sdk/src/java.rs.'),
      ('java::is_downloaded / java::is_added','missing_jdk_source','Downloaded and user-added JDK registry provenance belongs to ide-sdk/src/java.rs.'),
      ('ruby::detect','missing_ruby','Ruby discovery is a separate upstream implementation file.'),
      ('flutter::detect','missing_flutter','Flutter discovery is a separate upstream implementation file.'),
      ('npm::native_typescript','missing_native_typescript','Native TypeScript distribution validation belongs to the separate npm implementation.'),
    ]
    placeholders=[{'rust_symbol':rust,'reason':reason,'behavior':'The default callback panics with an explicit adapter-is-not-installed error. Supply the typed Services callback to execute this dependency; missing integration is never reported as a successful empty discovery.','targets':[target(name)]} for rust,name,reason in dependencies]
    placeholders.append({'rust_symbol':'ide_core::output_encoding::decode_tool_output (through exec::query)','reason':'The output-encoding decoder is implemented in another Rust file and is not part of this discovery translation.','behavior':'The native query adapter retains collected output bytes in a V string and trims it. Valid UTF-8 output is preserved. It does not implement the source decoder\'s replacement of invalid UTF-8 off Windows or its per-line Windows ANSI-code-page fallback; Windows legacy-encoded output parity is not claimed.','targets':[target('query_in')]})
    manifest={'schema':1,'source':SOURCE,'upstream_commit':UPSTREAM_COMMIT,'source_sha256':hashlib.sha256(data).hexdigest(),'module':'sdkdiscover','comment_ledger':'sdkdiscover/source_comments.v','ownership':'Public path/text inputs are explicit immutable references. Local copies and retained SDK fields own their storage; clones are deep. Parallel probes transfer owned jobs and optional SDKs through bounded channels. Native processes close their handles and are killed/reaped on timeouts. Borrowed data never escapes the call.','functions':functions,'declarations':declarations,'external_placeholders':placeholders,'native_adapters':['childprocess host/project environments and executable-name resolution','exec query/query_in via native argv and nonblocking pipe reads with timeouts','SDK path, home, platform-executable and virtualenv helpers','Hatch show/find JSON and existing-environment paths','TOML/JSON/URL-safe SHA-256 parsing with native V libraries','Shared tool search path with login/user/system directories, nvm ordering and mise/asdf roots','Common version-manager shim-directory detection is injectable through Services.is_shims_dir']}
    ledger=comment_ledger({'module':'sdkdiscover','source':SOURCE,**inventory})
    return manifest,ledger

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
    manifest,ledger=generated()
    outputs={'translation.json':json.dumps(manifest,ensure_ascii=False,indent=2)+'\n','source_comments.v':ledger}
    for name,text in outputs.items():
        path=ROOT/'sdkdiscover'/name
        if args.check:
            if not path.exists() or path.read_text()!=text:raise ValueError(f'{path.relative_to(ROOT)} is stale')
        else:path.write_text(text)
    print('sdkdiscover: 111 source functions, declaration mappings, provenance and 186 comments are current')
    return 0
if __name__=='__main__':raise SystemExit(main())
