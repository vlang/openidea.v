#!/usr/bin/env python3
"""Rebuild exact rank-20 function/declaration mappings to native definitions."""
from pathlib import Path
import argparse,json,sys
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import rust_inventory,v_symbols,UPSTREAM_COMMIT
OVERRIDES={
 'L63:from_catalog':'table_kind_from_catalog','L198:from_catalog':'key_kind_from_catalog',
 'L258:from_catalog':'persistence_from_catalog','L400:new':'new_console','L594:new':'with_dependencies',
 'L587:end_session':'DbManager.end_session','L1248:sso_credential':'sso_credential',
 'L1354:table_details_on':'table_details_on','L2207:table_page_on':'table_page_on',
}
NOTES={
 'L400:new':'The native constructor borrows and snapshots the two identity strings. An owned ConsoleId can safely cross synchronous native callback/worker boundaries; callers are never required to extend an input borrow.',
 'L594:new':'Initializes native Arc-backed state, project-scoped store identities and the ordered history worker. Driver, keychain, source-file and history primitives come from explicit typed sibling-engine adapters.',
 'L711:save_sources':'Native save_sources plus write_sources preserve edit serialization, validation, source partitioning, credential migration/deletion, folder cleanup, visibility-only connection retention and watcher snapshots.',
 'L570:keep_alive':'Native worker retains only Weak[PoolCell] between delayed ticks, upgrades for one ping and releases the strong owner before waiting again.',
 'L2029:run_paged':'Driver dispatch, expected manual mode, scoped session selection, cursor release/resume/start, stale protected page rejection and cancelled held-connection discard are native. Only driver/cursor/held/session primitives are imported.',
 'L2250:apply_edits':'Permission and driver checks precede connection acquisition; dbsql translates each edit and native sequencing delegates only the imported pool transaction primitive.',
 'L1587:ddl':'Vendor dispatch and all selected-source catalog row conversions are native; the PostgreSQL branch is factored into postgres_ddl and reuses the independently translated dbsql DDL generator.',
 'L2207:table_page_on':'Native metadata, JDBC identifier safety, driver quoting, page selection and empty-result column fallback. JDBC table-select construction duplicates dbsql table_select without retaining an owning callback capture.',
}
EXTRA={
 'L594:new':['record_history'], 'L711:save_sources':['DbManager.write_sources'],
 'L570:keep_alive':['keep_alive_worker'], 'L1587:ddl':['postgres_ddl'],
}
def generate():
 inv=rust_inventory((ROOT/'reference/ide_db_lib.rs').read_text())
 symbols={}
 for path in sorted((ROOT/'dbmanager').glob('*.v')):
  for definition in v_symbols(path.read_text()):
   symbols.setdefault(definition['symbol'],[]).append({'file':path.relative_to(ROOT).as_posix(),'symbol':definition['symbol']})
 def target(name):
  matches=symbols.get(name,[])
  if len(matches)!=1:raise ValueError(f'expected exactly one target {name}: {matches}')
  return matches[0]
 functions=[]
 for item in inv['functions']:
  owners=[scope['name'] for scope in item['scope'] if scope['kind']=='impl']
  name=(owners[-1]+'.' if owners else '')+item['name']
  if item['is_test']:
   name='manager' if item['name']=='manager' else 'test_'+item['name']
  name=OVERRIDES.get(item['id'],name)
  entry={'rust_id':item['id'],'status':'translated','targets':[target(name),*[target(v) for v in EXTRA.get(item['id'],[])]]}
  if item['id'] in NOTES:entry['notes']=NOTES[item['id']]
  if item['is_test']:
   entry['notes']='Translated regression against deterministic typed imported primitives. Source/keychain/SSH/JDBC approval implementations belong to sibling files, so their fixture contracts are explicit and do not claim native driver, credential-store or external-process integration.'
  functions.append(entry)
 declarations=[]
 for item in inv['declarations']:
  if item['kind']=='mod':continue
  name=item['name'].lower() if item['kind']=='const' else item['name']
  if name=='prefix':name='duckdb_prefix'
  declarations.append({'rust_id':item['id'],'status':'translated','targets':[target(name)]})
 external=[]
 for name in sorted(symbols):
  if not name.startswith('missing_'):continue
  external.append({'rust_symbol':'ide_db sibling engine primitive: '+name[8:],
    'reason':'Implemented outside crates/ide-db/src/lib.rs in source, conn, route, manual_session, secrets, history, catalog, watch, jdbc, snowflake, tools, plan or ide_ssh. Dependencies owns a typed callback context; selected-source policy remains in dbmanager.',
    'behavior':'Unconfigured fallible operations return a named unavailable error. Optional credential/token lookups return none; unallocated resource release callbacks are no-ops; a missing pool reports closed. Install a native adapter to access the corresponding external engine.',
    'targets':[target(name)]})
 return {'schema':1,'source':'crates/ide-db/src/lib.rs','upstream_commit':UPSTREAM_COMMIT,'module':'dbmanager','comment_ledger':'dbmanager/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':external}
if __name__=='__main__':
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 output=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n';path=ROOT/'dbmanager/translation.json'
 if args.check:
  if not path.exists() or path.read_text()!=output:raise SystemExit('dbmanager/translation.json is stale')
 else:path.write_text(output)
 print('dbmanager translation inventory is current')
