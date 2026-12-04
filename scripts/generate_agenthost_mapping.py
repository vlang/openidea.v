#!/usr/bin/env python3
"""Regenerate rank-43 host agent source mappings, comments and command metadata."""
from __future__ import annotations
import argparse
import json
import re
from pathlib import Path
import audit_rust_ports as audit
ROOT=Path(__file__).resolve().parent.parent
SOURCE='crates/ide-host/src/ops/agent.rs'
SNAPSHOT=ROOT/'reference/ide_host_ops_agent.rs'

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--check',action='store_true');args=p.parse_args()
    raw=SNAPSHOT.read_bytes()
    if len(raw)!=80737 or raw.count(b'\n')!=2070 or audit.digest(raw)!='1f3fd0d6041cfce089d4f80d71b039cf8f55c41181417d381bb1a2fd01cbb47e':raise SystemExit('rank-43 snapshot differs from pinned source')
    inventory=audit.rust_inventory(raw.decode());definitions={}
    for path in sorted((ROOT/'agenthost').glob('*.v')):
        for item in audit.v_symbols(path.read_text()):definitions[item['symbol']]=str(path.relative_to(ROOT))
    def target(symbol):
        if symbol not in definitions:raise SystemExit('absent native target: '+symbol)
        return {'file':definitions[symbol],'symbol':symbol}
    funcs=[]
    for item in inventory['functions']:
        name=item['name'];symbol='test_'+name if item['is_test'] else name
        if item['qualified_name']=='Installing::begin':symbol='begin_installing'
        if name=='drop':symbol='Installing.drop'
        entry={'rust_id':item['id'],'status':'translated','targets':[target(symbol)]}
        if name in {'agent_subscribe','spawn_login_pty'}:entry['notes']='Typed event channels transfer owning payloads; adapter failures are ignored at the same source boundaries. PTY lifetime is the imported terminal service contract.'
        if name in {'agent_registry_install','cli_update'}:entry['notes']='Native shared installation guard, request registration, cancellation-token capture, start/progress/final task events and error cleanup. Calls into registry/CLI implementations are genuine sibling-module imports.'
        if name=='mcp_values':entry['notes']='A deterministic vector of typed map locations replaces retained mutable string references; escaped server/key identities and server/env/header/key traversal order are unchanged.'
        if name=='update_mcp_maps':entry['notes']='A typed edit enum replaces the owning FnOnce closure. Selected approval selection, change detection and workspace-before-user persistence remain native; edits call the unselected mcp.rs implementation through its typed import contract.'
        if name=='probe_http_mcp_server':entry['targets'] += [target('post_rpc'),target('probe_payloads')];entry['notes']='Native MCP initialize/notification/tools handshake, header validation, session retention, status/error text and Unicode scalar truncation. Only HTTP client construction and sending are imported primitives.'
        if name=='parse_mcp_http_response':entry['targets'] += [target('decode_json_value'),target('validate_json_unicode')];entry['notes']='Uses the native lossless JSON Value reader with full materialized-string UTF-16 validation; exact data: SSE prefix, first result/error frame, null-presence and integer/floating-point kinds are retained.'
        if name in {'persist_mcp_map','persist_skills_map','persist_memory_settings'}:entry['notes']='Uses native coresettings codecs and workspacesettings SettingsStore. Global set must succeed before each project reload, agent notification and event emission; workspace updates preserve source scope.'
        if name=='validate_project_root':entry['notes']='Native exact-window/member policy with OS canonicalization and dunce-compatible Windows path simplification. Workspace::load remains an explicit unselected-module import.'
        funcs.append(entry)
    names={'INSTALLING':'installing_state','REMOTE_SESSION_ENV_VARS':'remote_session_env_vars','USER_MCP_VALUES':'user_mcp_values'}
    declarations=[]
    for item in inventory['declarations']:
        if item['kind']=='mod':continue
        declarations.append({'rust_id':item['id'],'status':'translated','targets':[target(names.get(item['name'],item['name']))]})
    imported_groups = [
        (
            'ide_agent::registry::{list,install,remove,mark_updates}',
            'Registry discovery, downloads, installation and provider update inspection are implemented in the imported registry module.',
            'Imports retains the real registry service through Services ownership. Native selected code computes paths, excludes concurrent installs, captures cancellation, reports progress, ends requests and reloads providers. Unconnected list/install/remove fail explicitly; disconnected update marking preserves the supplied provider list.',
            ['registry_list', 'registry_install', 'registry_remove', 'mark_updates'],
        ),
        (
            'ide_agent::hermes::{root,labeled_profiles}; AgentManager::{refresh_models,preview_copilot_models,cli_update}; ide_agent::gh_login_launch',
            'Hermes discovery, provider model catalogs, CLI updating and GitHub launch discovery are imported sibling implementations.',
            'Typed calls receive owned or borrowed source DTOs and the actual manager. Host trust, optional-root handling, request cleanup and selected launch policy remain native. Disconnected Hermes discovery returns no installation/profiles; fallible catalog, update and launch operations report unavailable.',
            ['hermes_root', 'hermes_labeled_profiles', 'refresh_models', 'preview_copilot_models', 'cli_update', 'gh_login_launch'],
        ),
        (
            'crate::ops::term::apply_output_rate; host.terminals.spawn_program; ide_core::process::host_var_os_in',
            'Terminal process creation, output throttling and host environment lookup belong to imported terminal/process services.',
            'The terminal adapter consumes an owning LoginReporter and must retain it for PTY output/exit delivery. Selected native code supplies dimensions, cwd, shell arguments, environment and event variants. The disconnected terminal fails explicitly, output throttling has no sink, and environment lookup reads the current process environment.',
            ['apply_output_rate', 'terminal_spawn', 'host_var'],
        ),
        (
            'ide_workspace::workspace::Workspace::load; plugin host skill_dirs',
            'Workspace membership loading and plugin-provided skill paths are outside the selected agent operations source.',
            'The adapter returns owned exact workspace members and plugin skill paths for the requested root/trust state. Native host policy, root canonicalization, discovery and resolution consume those results. Disconnected workspace loading fails explicitly and disconnected plugin discovery returns no plugin paths.',
            ['workspace', 'plugin_skill_dirs'],
        ),
        (
            'crate::agent_secrets::AgentSecrets; crate::trust::McpServerApprovals',
            'Secret persistence and workspace MCP approval storage are imported host services.',
            'Native code owns key escaping, deterministic value traversal, file-value precedence, stale secret cleanup, approval selection and persistence ordering. Disconnected reads return no stored secrets, approval reads deny trust, writes and approval mutations fail explicitly, and deletion has no backing store to modify.',
            ['secret_get', 'secret_set', 'secret_delete', 'secret_keys', 'approved', 'approve'],
        ),
        (
            'ide_agent::mcp::{apply_save,apply_save_json,apply_set_enabled,apply_remove,apply_import,apply_import_selected,discover_external_sources,probe_stdio_server}',
            'MCP configuration editing/import and stdio probing are implemented in unselected mcp.rs.',
            'McpEdit dispatches typed imported edits against native owned setting maps. Selected approval, change detection, workspace-before-user writes and notifications remain native. Disconnected editing fails explicitly, external discovery returns no sources, and stdio probing returns an explicit disconnected-service probe error.',
            ['mcp_edit', 'mcp_discover', 'mcp_stdio'],
        ),
        (
            'reqwest::{Client,RequestBuilder,Response}; ide_http::client::describe',
            'HTTP client construction, transport and response-body reading are imported network operations.',
            'HttpClient.post returns typed status, headers and either a body or read error; read_body=false returns after headers without draining the initialized notification. Transport errors follow describe(without_url). Native selected code supplies the 12-second timeout, headers, handshake, status messages, JSON/SSE parsing and tool extraction. No production network adapter is installed by UnconnectedImports.',
            ['http_client'],
        ),
        (
            'ide_agent::skill_installer::{GitHubHttpFetcher,browse_skills,preview_skill,install_skill}',
            'Remote repository fetching and skill installation are implemented in the imported skill installer.',
            'RemoteSkillRequest carries the source repository, reference, path, scope and search path through a typed operation. Native selected code owns trust, request cancellation/cleanup, policy updates, notifications and the returned catalog. Disconnected remote operations fail explicitly.',
            ['remote_skill'],
        ),
        (
            'ide_core::{SharedSink,IdeEvent}; host event and warning sinks',
            'Window event delivery and host logging are external application sinks.',
            'Native selected code constructs source event payloads in their original order. The connected context publishes them to windows; the disconnected context has no event sink and writes warnings to stderr. Tests provide an owning typed sink and observe progress, completion and settings events.',
            ['emit', 'warning'],
        ),
    ]
    imported = []
    for rust_symbol, reason, behavior, methods in imported_groups:
        symbols = ['Imports', 'UnconnectedImports', 'Services']
        symbols += ['Imports.' + method for method in methods]
        symbols += ['UnconnectedImports.' + method for method in methods]
        if methods == ['http_client']:
            symbols += ['HttpClient', 'HttpClient.post', 'HttpRequest', 'HttpResponse']
        imported.append({'rust_symbol': rust_symbol, 'reason': reason, 'behavior': behavior,
                         'targets': [target(symbol) for symbol in symbols]})
    metadata={'source':SOURCE,'upstream_commit':audit.UPSTREAM_COMMIT,'source_sha256':audit.digest(raw),'source_counts':inventory['summary'],'ownership':'Requires -ownership. Host, Project and imported service contexts use explicit Arc owners; request and background-task cancellation retain the original token. Consuming commands own request DTOs, strings and arrays; settings/policy/HTTP helpers borrow their inputs and return independent owned snapshots. Guards release installation slots on success and every error path. No compiler changes, raw owner pointers, disabled move checks or selected-body stubs are used.','functions':funcs,'declarations':declarations,'external_placeholders':imported,'comment_ledger':'agenthost/source_comments.v'}
    commands=re.findall(r'#\[command\(trust = (\w+)\)\]\s*pub (?:async )?fn (\w+)\(',raw.decode())
    domain='''module agenthost

pub enum CommandTrust { always trusted outside_restricted }
pub struct CommandDescriptor implements IClone { pub: name string trust CommandTrust }
pub fn command_descriptors() []CommandDescriptor {
 return [
'''+''.join(f"  CommandDescriptor{{name:'{name}',trust:.{trust}}},\n" for trust,name in commands)+'''
 ]
}
pub fn authorize_command(host &Host,window &string,name &string)!{
 for descriptor in command_descriptors(){
  if descriptor.name!=*name{continue}
  match descriptor.trust{
   .always{return}
   .trusted{host.require_trust(window) or{return err};return}
   .outside_restricted{host.require_trust_if_project(window) or{return err};return}
  }
 }
 return failure(.not_found,'unknown agent command ${*name}')
}
'''
    outputs={ROOT/'agenthost/source_comments.v':audit.comment_ledger({'module':'agenthost','source':SOURCE,**inventory}),ROOT/'agenthost/translation.json':json.dumps(metadata,indent=2,ensure_ascii=False)+'\n',ROOT/'agenthost/domain_d_ownership.v':domain}
    if args.check:
        stale=[str(path.relative_to(ROOT)) for path,text in outputs.items() if not path.exists() or path.read_text()!=text]
        if stale:raise SystemExit('stale agenthost outputs: '+', '.join(stale))
    else:
        for path,text in outputs.items():path.write_text(text)
    print(f"agenthost {'current' if args.check else 'generated'}: {len(funcs)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments; {len(commands)} command contracts")
if __name__=='__main__':main()
