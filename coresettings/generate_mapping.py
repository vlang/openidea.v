#!/usr/bin/env python3
"""Check source identity and map every selected Rust item to real native symbols."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import rust_inventory,v_symbols,UPSTREAM_COMMIT
sys.path.insert(0,str(ROOT/'coresettings'))
from generate_types import snake,TYPES,selected

def generate():
 source=(ROOT/'reference/ide_core_settings.rs').read_text()
 inventory=rust_inventory(source)
 symbols={}
 for file in sorted((ROOT/'coresettings').glob('*.v')):
  for sym in v_symbols(file.read_text()):
   symbols.setdefault(sym['symbol'],[]).append({'file':file.relative_to(ROOT).as_posix(),'symbol':sym['symbol']})
 def target(name):
  found=symbols.get(name,[])
  if len(found)!=1:raise ValueError(f'expected one native target for {name}: {found}')
  return found[0]
 functions=[]
 for f in inventory['functions']:
  name=f['name'];owner=next((s['name'] for s in f['scope'] if s['kind']=='impl'),None)
  entry={'rust_id':f['id'],'status':'translated'}
  if f['is_test']:names=['test_'+name]
  elif name=='default':
   names=['default_'+snake(owner),owner]
   entry['notes']='The native constructor initializes this complete typed record; its declaration contains the exact Rust field defaults, including recursively initialized supporting DTOs.'
  elif name=='or_default':
   names=['decode_'+snake(name) for name,d in TYPES.items() if d['kind']=='struct' and any('deserialize_with="or_default"' in a for field in d['fields'] for a in field['attrs'])]
   entry['status']='inlined'
   entry['notes']='Each field with serde(deserialize_with="or_default") invokes its strict typed decoder and substitutes that field type’s Default on failure. An invalid entry resets the whole typed collection, as the source generic helper does.'
  else:names=[(owner+'.' if owner else '')+name]
  if name in ('tool_path','run_target','thread_count','module_settings','formatter'):
   entry['notes']='The native API returns an independently owned string/record snapshot instead of a borrowed Rust view; lookup, trimming, filtering and ordering remain source-equivalent.'
  if name=='ignored_names':
   entry['notes']='The selected body delegates its configured patterns to the explicit typed IgnoredNamesFactory; the separately defined matcher is not claimed by this port and its missing adapter returns an explicit error.'
  entry['targets']=[target(n) for n in names]
  functions.append(entry)
 declarations=[{'rust_id':d['id'],'status':'translated','targets':[target(snake(d['name']) if d['kind']=='const' else d['name'])]} for d in inventory['declarations'] if d['kind']!='mod']
 external=[
 {'rust_symbol':'crate::{editor_settings,inspection_settings,proxy_settings,remote_settings,workflow_settings} DTOs', 'reason':'Settings fields and their Serde defaults depend on data definitions outside settings.rs.', 'behavior':'The exact reachable DTO, enum, default and codec closure is supplied natively and independently inventoried in dependencies.json; sibling runtime functions and tests are not translated or counted as ranked progress.', 'targets':[target(n) for n in sorted(set(TYPES)-selected)]},
 {'rust_symbol':'crate::ignored::DEFAULT_IGNORED_NAMES','reason':'FileSettings::default imports this immutable name list.','behavior':'The exact pinned constant is retained as owned copies when constructing FileSettings.','targets':[target('default_ignored_names')]},
 {'rust_symbol':'crate::ignored::IgnoredNames::new','reason':'The matcher implementation lives in another source file.','behavior':'An application supplies a typed IgnoredNamesFactory. MissingIgnoredNamesFactory fails explicitly and never reports a successful matcher.','targets':[target('IgnoredNamesFactory'),target('MissingIgnoredNamesFactory.create')]},
 ]
 return {'schema':1,'source':'crates/ide-core/src/settings.rs','upstream_commit':UPSTREAM_COMMIT,'module':'coresettings','comment_ledger':'coresettings/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':external,'supporting_data_inventory':'coresettings/dependencies.json'}
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--check',action='store_true');args=p.parse_args()
 path=ROOT/'coresettings/translation.json';contents=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
 if args.check:
  if not path.exists() or path.read_text()!=contents:print('coresettings/translation.json is stale',file=sys.stderr);return 1
 else:path.write_text(contents)
 print('coresettings source-to-native inventory is current');return 0
if __name__=='__main__':raise SystemExit(main())
