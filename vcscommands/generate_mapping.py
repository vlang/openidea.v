#!/usr/bin/env python3
"""Verify source identity, complete native mappings and the command trust domain."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import re
import sys
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT,rust_inventory,v_symbols
SOURCE='crates/ide-host/src/ops/vcs/commands.rs'
OVERRIDES={'L130:new':'new_log_access','L93:with_repo':'with_revision_repo'}

def generate():
 source=(ROOT/'reference/ide_host_ops_vcs_commands.rs').read_text()
 inventory=rust_inventory(source)
 symbols={}
 for path in sorted((ROOT/'vcscommands').glob('*.v')):
  for item in v_symbols(path.read_text()):
   symbols.setdefault(item['symbol'],[]).append({'file':path.relative_to(ROOT).as_posix(),'symbol':item['symbol']})
 def target(symbol):
  found=symbols.get(symbol,[])
  if len(found)!=1:raise ValueError(f'Expected one native definition for {symbol!r}, found {len(found)}')
  return found[0]
 functions=[]
 for function in inventory['functions']:
  owners=[s['name'] for s in function['scope'] if s['kind']=='impl']
  default=(owners[-1]+'.' if owners else '')+function['name']
  name=OVERRIDES.get(function['id'],default)
  if function['name']=='with_repo' and function['scope']:name='with_revision_repo'
  entry={'rust_id':function['id'],'status':'translated','targets':[target(name)]}
  if function['name']=='vcs_diff_hunks':entry['notes']='The imported Histogram diff engine is an explicit borrowed Services dependency. Native callers receive an error when absent; no different diff algorithm is substituted.'
  if function['name']=='vcs_rebase_with_editor':entry['notes']='The imported blocking rebase engine is exposed as an owned cooperative native operation handle. Native code retains state validation, recording scope, monotonically numbered prompts, reply registration before delivery, cancellation, cleanup and final-head policy.'
  functions.append(entry)
 replacements={'PRIVATE_ENTRIES':'private_entries','MAX_PATCH':'max_patch'}
 declarations=[{'rust_id':item['id'],'status':'translated','targets':[target(replacements.get(item['name'],item['name']))]} for item in inventory['declarations'] if item['kind']!='mod']
 names=[name.strip() for name in source.split('ide_command::domain!(',1)[1].split('vcs_commands:',1)[1].split(');',1)[0].split(',') if name.strip()]
 attributes={f['name']:f['attributes'] for f in inventory['functions']}
 domain=[{'name':name,'trust':'trusted' if '[command(trust=trusted)]' in attributes[name] else 'always'} for name in names]
 native=[{'name':name,'trust':trust} for name,trust in re.findall(r"CommandDescriptor\s*\{\s*name:\s*'(\w+)'\s*,?\s*trust:\s*\.(\w+)",(ROOT/'vcscommands/domain_d_ownership.v').read_text())]
 if domain!=native:raise ValueError('Native command registrations/trust policies differ from Rust domain')
 return {'schema':1,'source':SOURCE,'upstream_commit':UPSTREAM_COMMIT,'module':'vcscommands','comment_ledger':'vcscommands/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':[{'rust_symbol':'Imported ide_vcs Repo/Backend, Project, VFS/encoding, patch/shelf, SSH, worktree setup and rebase-editor services','reason':'These implementations are declared outside the selected host command file. The native command module preserves their typed data and source-local orchestration.','behavior':'An explicit Arc-owned ServiceContext receives typed primitive operations and borrowed live cancellation/output endpoints. Missing integrations return an unavailable error. No native command handler is delegated wholesale.','targets':[target('missing_dependency')]}],'command_domain':{'name':'vcs_commands','descriptors':target('command_descriptors'),'authorize':target('authorize_command'),'commands':domain}}

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 path=ROOT/'vcscommands/translation.json';contents=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
 if args.check:
  if not path.exists() or path.read_text()!=contents:print('vcscommands/translation.json is stale',file=sys.stderr);return 1
 else:path.write_text(contents)
 print('vcscommands translation inventory is current');return 0
if __name__=='__main__':raise SystemExit(main())
