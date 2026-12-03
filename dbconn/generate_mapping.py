#!/usr/bin/env python3
"""Regenerate exact rank-26 source mappings and the preserved comment ledger."""
from pathlib import Path
import argparse
import json
import sys
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import rust_inventory, v_symbols, comment_ledger, UPSTREAM_COMMIT

OVERRIDES = {
 'L121:new':'new_context',
 'L156:deref':'Physical.deref','L162:deref_mut':'Physical.deref_mut',
 'L168:initialize':'Manager.initialize','L185:connect':'Manager.connect',
 'L191:is_valid':'Manager.is_valid','L195:has_broken':'Manager.has_broken',
 'L334:get':'Pool.get','L357:deref':'Physical.deref','L363:deref_mut':'Physical.deref_mut',
 'L669:default':'new_reader','L902:of':'setup_with_services','L1016:connect':'connect_with_services',
 'L1530:acquire':'acquire',
}
EXTRA = {
 'L168:initialize':['Manager.initialize_with_cancel'],
 'L185:connect':['Manager.connect_with_cancel'],
 'L372:connect':['MssqlConnectionManager.connect_with_cancel'],
 'L334:get':['Pool.get_with_cancel','Pool.fresh_with_cancel','Pool.release'],
 'L1016:connect':['connection_options','setup_with_services'],
 'L1333:read_workspace_postgres':['workspace_on','CancellationToken.with_deadline'],
 'L1436:transaction':['transaction_on'],
 'L1530:acquire':['acquire_with_cancel'],
 'L1807:run_statement':['Held.signal_cancel'],
}
NOTES = {
 'L156:deref':'Both SQLx macro-generated handle dereferences borrow the live numeric resource identity. Ownership remains in Physical/Held; driver callbacks do not take ownership of that identity.',
 'L162:deref_mut':'Mutable dereference checks the same live resource as the shared handle accessor. Actual mutable connection use is serialized by the owning Held value and its driver primitive.',
 'L357:deref':'The SQL Server alias uses the same live resource accessor as SQLx handles; the identity is borrowed only for one callback, while the Physical owner retains release responsibility.',
 'L363:deref_mut':'SQL Server mutable dereference shares the guarded native accessor; the held resource remains exclusively owned across driver callbacks.',
 'L168:initialize':'The Rust sqlx_pool macro expands for PostgreSQL and MySQL. A typed Manager dispatches to their distinct initialization functions; the helper carries the connection attempt cancellation/deadline through the native primitive boundary.',
 'L185:connect':'The macro-generated connect behavior is shared by PostgreSQL/MySQL, with one deadline token for connect, verification and initialization. Protocol connection is an explicit imported native driver primitive.',
 'L334:get':'Native Arc-backed pools retain at most four physical owners and preserve physical context across checkouts, validate on checkout, wait with the configured timeout, and reject closed pools. Cancellation-aware checkout supports the source workspace read.',
 'L902:of':'Native options, property validation, driver-specific settings and startup-script ordering. The unported dialect splitter is a typed imported primitive; configured services are required only when a startup script is present.',
 'L1016:connect':'Connection option construction, server retries, TLS policy, read-only fallback and first-connection validation are native. Driver protocol and sibling Oracle/ClickHouse/Snowflake engines remain typed primitive adapters with named unavailable defaults.',
 'L1333:read_workspace_postgres':'Native transaction/read-only verification, backend identity, cancellation and rollback/discard ordering. The workspace reader is imported; all read primitives receive one absolute 30-second deadline. Cleanup gets an independent bounded token.',
 'L1436:transaction':'Native transaction control and per-statement expected-row checks for SQLx and SQL Server; Oracle/Snowflake transaction engines are explicitly imported as in the selected source. Failed SQL Server rollback discards its physical owner.',
 'L1530:acquire':'Native pooled checkout plus explicit Oracle engine acquire/release metadata; ClickHouse/Snowflake retain the shared external engine owner. Jdbc manual acquisition rejects as upstream.',
 'L1553:context':'Internal context updates use the held Physical record. This public observer returns an owned snapshot of its Context rather than exposing a mutable borrow across an engine callback.',
}
DECLARATIONS = {
 'L155:Target':'Physical','L182:Connection':'Physical','L183:Error':'NativeError',
 'L216:PG_READ_ONLY_HINT':'pg_read_only_hint',
 'L356:Target':'MssqlClient','L369:Connection':'MssqlConnection','L370:Error':'NativeError',
 'L488:DAYS_1900_01_01':'days_1900_01_01','L677:ROWS_PULLED':'Reader','L1017:MAX':'max_connections',
}

def generate():
 source = (ROOT / 'reference/ide_db_conn.rs').read_text()
 inventory = rust_inventory(source)
 symbols = {}
 for path in sorted((ROOT / 'dbconn').glob('*.v')):
  for definition in v_symbols(path.read_text()):
   symbols.setdefault(definition['symbol'], []).append({'file':path.relative_to(ROOT).as_posix(),'symbol':definition['symbol']})
 def target(name):
  matches = symbols.get(name, [])
  if len(matches) != 1: raise ValueError(f'expected one native definition for {name}: {matches}')
  return matches[0]
 functions = []
 for item in inventory['functions']:
  owners = [scope['name'] for scope in item['scope'] if scope['kind'] == 'impl']
  name = (owners[-1]+'.' if owners else '') + item['name']
  if item['is_test']:
   name = item['name'] if item['name'] in {'rows','sqlserver_debug','prop'} else 'test_'+item['name']
  name = OVERRIDES.get(item['id'],name)
  row = {'rust_id':item['id'],'status':'translated','targets':[target(name),*[target(extra) for extra in EXTRA.get(item['id'],[])]]}
  if item['id'] in NOTES: row['notes']=NOTES[item['id']]
  if item['is_test'] and item['name'] in {'postgres_options_become_runtime_parameters','sqlserver_connect_reports_io_errors'}:
   row['notes'] = 'Translated source regression. Startup splitting is exercised through an explicit deterministic sibling-parser fixture; SQL Server I/O failure uses a real closed local TCP port with a minimal native connect primitive, and does not claim a TDS handshake implementation.'
  functions.append(row)
 declarations=[]
 for item in inventory['declarations']:
  if item['kind']=='mod': continue
  name=DECLARATIONS.get(item['id'],item['name'])
  row={'rust_id':item['id'],'status':'translated','targets':[target(name)]}
  if item['id']=='L677:ROWS_PULLED':
   row['status']='inlined';row['notes']='The instrumentation counter is reader-local, so concurrent streams do not share mutable global/test state. drain increments only for newly pulled rows, never its carried row.'
  if item['id'] in {'L155:Target','L182:Connection','L183:Error','L356:Target','L369:Connection','L370:Error'}:
   row['status']='inlined';row['notes']='Associated concrete resource/error types are expressed by the typed native handle or error record instead of Rust generic associated types.'
  declarations.append(row)
 placeholders=[]
 for name in sorted(symbols):
  if not name.startswith('missing_'): continue
  placeholders.append({'rust_symbol':'imported database primitive: '+name[8:],'reason':'Driver protocols (sqlx/bb8/Tiberius) and sibling oracle/clickhouse/snowflake/jdbc, split, ide_ssh, pg_read_only and workspace_input implementations live outside conn.rs. Only primitive transport/driver/sibling operations are delegated; selected-source policy and state remain native.','behavior':'Unconfigured fallible primitives return a named unavailable error. Missing release callbacks cannot have allocated a resource; missing closed-state lookup reports closed. Adapters must retain numeric identities until explicit release and honor cancellation plus the minimum of per-call timeout and token absolute deadline.','targets':[target(name)]})
 mapping={'schema':1,'source':'crates/ide-db/src/conn.rs','upstream_commit':UPSTREAM_COMMIT,'module':'dbconn','comment_ledger':'dbconn/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':placeholders}
 ledger=comment_ledger({'module':'dbconn','source':'crates/ide-db/src/conn.rs','comments':inventory['comments']})
 return mapping,ledger

if __name__=='__main__':
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 mapping,ledger=generate()
 outputs={ROOT/'dbconn/translation.json':json.dumps(mapping,ensure_ascii=False,indent=2)+'\n',ROOT/'dbconn/source_comments.v':ledger}
 for path,text in outputs.items():
  if args.check:
   if not path.exists() or path.read_text()!=text: raise SystemExit(f'{path.relative_to(ROOT)} is stale')
  else:path.write_text(text)
 print('dbconn source mappings and comment ledger are current')
