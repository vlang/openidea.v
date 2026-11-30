#!/usr/bin/env python3
"""Regenerate the reviewed source-to-native definition inventory and comment ledger."""
from pathlib import Path
import json,sys
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'scripts'))
import audit_rust_ports as audit
MODULE='pluginruntime'
source=audit.rust_inventory((ROOT/'reference/ide_plugin_runtime.rs').read_text())
port=dict(module=MODULE,source='crates/ide-plugin/src/runtime.rs',**source)
(ROOT/MODULE/'source_comments.v').write_text(audit.comment_ledger(port))
symbols={}
for path in sorted((ROOT/MODULE).glob('*.v')):
 for definition in audit.v_symbols(path.read_text()):symbols.setdefault(definition['symbol'],[]).append(str(path.relative_to(ROOT)))

def target(symbol):
 files=symbols.get(symbol,[])
 assert len(files)==1,(symbol,files)
 return {'file':files[0],'symbol':symbol}
remap={
 'HostApi::project_of':'host_project_of','HostApi::subscribe_paths':'host_subscribe_paths','HostApi::watch_paths':'host_watch_paths',
 'PluginEngine::new':'new_plugin_engine','store_precompiled':'PluginEngine.store_precompiled','CallError::missing_export':'missing_export',
 'CallError::fmt':'CallError.str','GuestError::fmt':'GuestError.str','ide_core::from':'guest_error_to_ide',
 'Runtime::instantiate':'instantiate','Runtime::index_document::anchor':'anchor_from_wit','arm':'Runtime.arm','tests::ext':'extension_fixture'
}
functions=[]
for fn in source['functions']:
 q=fn['qualified_name']
 symbol=remap.get(q, ('test_'+fn['name'] if fn['is_test'] else q.replace('::','.')))
 targets=[target(symbol)]
 notes='Native implementation retains source control flow and typed results; generated component ABI operations are supplied through EngineBackend/GuestInstance.'
 if not fn['has_body']:notes='Typed native HostApi contract, preserving an imported abstract operation rather than claiming an implementation.'
 if fn['name']=='bind_task_fuel_refill':
  targets += [target(x) for x in ['StoreData.task_begin_refill','StoreData.task_report_refill','StoreData.task_cancelled_refill']]
  notes='Registers the three shadowed task imports; native wrappers execute the real withost operation and set guest fuel from the same StoreData.active_fuel after it returns.'
 if fn['name']=='new' and q.startswith('PluginEngine'):
  targets += [target('epoch_loop'),target('PluginEngine.drop')]
  notes='Configure imported component engine, link native task refill adapters, tick shared engine every 10 ms; owned ticker has explicit stop and join on engine drop.'
 if q=='Runtime::call':notes='Arms fuel/deadline, shares withost invocation/resource/task state, clears flags and ends tasks on success/trap, drains stderr and keeps its filtered four-line tail; traps poison the native instance.'
 if fn['name']=='ctx':notes='The imported WASI backend receives StoreData directly; this accessor borrows the WASI configuration while imports owns the single resource table and exposes typed resource operations.'
 if fn['name']=='cache_key':notes='Native BLAKE3 prefix plus 16-digit compatibility hash supplied by the engine adapter, matching the source cache key inputs.'
 if fn['name']=='store_precompiled':notes='Native best-effort atomic cache replacement; engine-local atomic sequence with monotonic stamp and process id keeps concurrent writers distinct.'
 if fn['name']=='provide_diagnostics':notes='Calls the native withost diagnostics conversion, preserving source attribution, tags and bounds on the complete diagnostic DTO.'
 if fn['is_test']:notes='Executable regression translated from the embedded Rust test; Windows IPC normalization is additionally exercised on every platform.'
 functions.append({'rust_id':fn['id'],'targets':targets,'status':'translated' if fn['has_body'] else 'abstract','notes':notes})
declarations=[]
for dec in source['declarations']:
 if dec['kind']=='mod':continue
 name=dec['name']
 symbol=name.lower() if dec['kind']=='const' else {'WRITES':'EngineState','Json':'JsonTable'}.get(name,name)
 status='inlined' if name=='WRITES' else 'translated'
 declarations.append({'rust_id':dec['id'],'targets':[target(symbol)],'status':status,'notes':'The write sequence lives in the owned EngineState; process id and monotonic timestamp also distinguish independent engine writers.' if name=='WRITES' else 'Native typed declaration corresponding to the selected source.'})
manifest={'source':port['source'],'upstream_commit':audit.UPSTREAM_COMMIT,'source_counts':source['summary'],'ownership':'Mandatory v -ownership; owned engine/ticker, Arc cancellation state, actual shared withost store, typed owned requests/results, explicit clones and deterministic cleanup.','functions':functions,'declarations':declarations,'comment_ledger':MODULE+'/source_comments.v','external_placeholders':[{'rust_symbol':'wasmtime::{Engine,Component,Linker,Store} and generated component ABI','reason':'Imported component-model compiler, JIT and ABI bindings originate outside the selected Rust file.','behavior':'A supplied native EngineBackend and GuestInstance enforce engine memory/fuel/epoch guarantees. MissingEngine fails explicitly at configuration/compilation/link/instantiate boundaries; no Wasm execution is simulated.','targets':[target('MissingEngine.configure'),target('MissingEngine.compile'),target('MissingEngine.deserialize'),target('MissingEngine.serialize'),target('MissingEngine.check_link'),target('MissingEngine.instantiate')]}]}
manifest['external_placeholders'].append({'rust_symbol':'ide_sandbox::innermost_project_root','reason':'Imported sandbox path resolution policy lives outside the selected Rust file.','behavior':'The native project_of default calls the required typed ProjectsHost resolver with every host project root and the path. Integrations must retain canonical path/symlink handling; no lexical or permissive fallback is provided.','targets':[target('ProjectsHost.innermost_project_root')]})
(ROOT/MODULE/'translation.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({'functions':len(functions),'declarations':len(declarations),'comments':source['summary']['comments']}))
