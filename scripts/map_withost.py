#!/usr/bin/env python3
"""Record reviewed source-to-native symbols for the rank-10 host import port."""
from pathlib import Path
import json
import audit_rust_ports as audit
ROOT=Path(__file__).resolve().parent.parent
MODULE='withost'
source='crates/ide-plugin/src/wit_host.rs'
inv=audit.rust_inventory((ROOT/'reference/ide_plugin_wit_host.rs').read_text())
symbols={}
for path in (ROOT/MODULE).glob('*.v'):
    for symbol in audit.v_symbols(path.read_text()):
        symbols.setdefault(symbol['symbol'], []).append(str(path.relative_to(ROOT)))
explicit={344:'guest_error',2504:'refusal_to_wit',2726:'content_action_from_wit',2732:'content_tab_from_wit',2746:'content_diff_from_wit',2752:'file_diff_from_wit',2758:'content_reply_from_wit',2916:'test_validates_ui_paths_without_using_the_plugin_hosts_os'}
trait_prefix={'storage::Host':'storage_','workspace::HostProject':'project_','editor::HostTextEditor':'editor_','invocation::HostInvocation':'invocation_','vcs::Host':'vcs_','tasks::HostTask':'task_','net::HostWebsocket':'websocket_','net::HostResponseStream':'response_','secrets::Host':'secret_','process::Host':'process_','process::HostChild':'child_','fs::Host':'fs_','ipc::HostConnection':'ipc_'}
renames={('workspace::HostProject','root'):'project_root_path',('editor::Host','open'):'editor_open',('build::Host','dependencies'):'build_dependencies',('tasks::Host','begin'):'task_begin',('net::Host','fetch'):'net_fetch',('net::Host','fetch_stream'):'net_fetch_stream',('views::Host','refresh'):'refresh_view',('views::Host','reveal'):'reveal_view',('settings::Host','get'):'setting_get',('settings::Host','open'):'settings_open',('settings::Host','open_permissions'):'settings_open_permissions',('ipc::Host','connect'):'ipc_connect'}
functions=[]
for function in inv['functions']:
    line=function['line'];name=function['name'];scope=function['scope'];trait=(scope[-1].get('trait') or '') if scope else '';owner=scope[-1]['name'] if scope else ''
    if line in explicit: target=explicit[line]
    elif trait=='Drop':target=owner+'.drop'
    else:
        if trait.startswith('bindings::openidea::plugin::'):
            short=trait[len('bindings::openidea::plugin::'):]
            prefixes={'run_targets::Host':'run_target_','run::Host':'run_','auth::HostLoopback':'loopback_','output::Host':'output_','decorations::Host':'decorations_','database::Host':'database_','language_servers::Host':'lsp_'}
            if short=='command_runner::Host':name='execute_command'
            elif short in prefixes:name=prefixes[short]+name
        elif (trait,name) in renames:name=renames[(trait,name)]
        elif trait in trait_prefix:name=trait_prefix[trait]+name
        target=('StoreData.' if owner=='StoreData' else '')+name
    if target not in symbols:raise RuntimeError(f"Missing source {function['id']}: target {target}, scope {scope}")
    functions.append({'rust_id':function['id'],'targets':[{'file':symbols[target][0],'symbol':target}],'status':'translated','notes':'Native host-import control flow; equivalent domain records are shared with pluginapi, and imported engines retain explicit typed boundaries.'})
const_names={'MAX_ENTRIES':'max_menu_entries'}
declarations=[]
for declaration in inv['declarations']:
    if declaration['kind']=='mod':continue
    name=declaration['name'];target=const_names.get(name,name.lower() if declaration['kind']=='const' else name)
    if target not in symbols:raise RuntimeError(f"Missing declaration {declaration['id']}: {target}")
    declarations.append({'rust_id':declaration['id'],'status':'translated','targets':[{'file':symbols[target][0],'symbol':target}],'notes':'Native resource record, constant, or typed native error contract.'})
external=[]
for symbol,rust in [('missing_editor_open','HostApi::editor_open'),('missing_resolver','sandbox::{resolve_granted,resolve_writable,resolve_in_root,resolve_in_roots,resolve_background_document_in_root}'),('missing_inside','sandbox::{inside_root,inside_roots}'),('missing_read_text','sandbox::read_text'),('missing_read_bytes','sandbox::read_bytes'),('missing_project_of','HostApi::project_of'),('missing_problems','HostApi::problems'),('missing_publish','HostApi::publish_diagnostics'),('missing_dependencies','HostApi::build_dependencies'),('missing_register_target','HostApi::register_run_target'),('missing_database_upsert','HostApi::database_upsert')]:
    external.append({'rust_symbol':rust,'reason':'Imported implementation lies outside this selected source; full typed fields and refusal behavior must be supplied by the integration.','behavior':'Returns a named missing-dependency error; never silently succeeds or permits a path.','targets':[{'file':symbols[symbol][0],'symbol':symbol}]})
manifest={'source':source,'upstream_commit':audit.UPSTREAM_COMMIT,'source_counts':inv['summary'],'ownership':'Mandatory v -ownership; StoreData owns PluginApi, native resources, invocation and cancellation state. pluginruntime holds this same StoreData throughout guest calls. All cleanup is explicit.','functions':functions,'declarations':declarations,'external_placeholders':external,'comment_ledger':'withost/source_comments.v'}
(ROOT/MODULE/'translation.json').write_text(json.dumps(manifest,indent=2)+'\n')
port={'module':MODULE,'source':source,**inv}
(ROOT/MODULE/'source_comments.v').write_text(audit.comment_ledger(port))
print(json.dumps({'functions':len(functions),'declarations':len(declarations),'comments':len(inv['comments'])}))
