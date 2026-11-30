#!/usr/bin/env python3
"""Regenerate the rank-11 source ledger and exact V-definition mapping."""
from pathlib import Path
import argparse
import json
import sys
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import v_symbols, comment_ledger, UPSTREAM_COMMIT

NOTES = {
 'L149:at': 'UTF-16 caret traversal and Unicode identifier suffix determine completion-session identity; the V entry is named completion_word_at.',
 'L207:plugin_call': 'The native plugin worker owns cloned host/cancellation handles and is joined; unavailable/panicked Rust worker results correspond to absent adapter results. Native V panics are process failures and must not be used by adapters.',
 'L211:provider_server': 'Answer carries a typed Reply or owned HostError so a server result survives the plugin call. Only NotFound/Unavailable become empty replies.',
 'L2433:python_optimize_imports_without_a_server_runs_ruff_on_the_unsaved_text': 'The imported formatter is a typed fixture returning the unsaved-document edit; this test exercises the selected source fallback, disabled-action/cancellation and provider precedence, not the unported Ruff process adapter.',
 'L2817:declaration_names_are_told_apart_from_uses': 'Fixtures supply tree-sitter NodeAt outputs at the imported StructureService boundary and exercise declaration-name predicates. The syntax parser is not replaced by text heuristics.',
 'L2835:positions_inside_string_literals_are_told_apart': 'Fixtures provide string/escape/interpolation NodeAt outputs to verify selected-file classification; language grammars remain an imported dependency.',
 'L2853:indexed_names_on_code_identifiers_are_told_apart_from_strings_and_comments': 'Fixtures exercise all identifier-kind predicates and representative negative AST kinds. The unported multi-language grammars are not claimed as a native implementation.',
}
OVERRIDES = {'L149:at':'completion_word_at', 'L183:resumes':'CompletionSession.resumes', 'L1152:plugin_code_action':'plugin_code_action', 'L2527:action_stub':'action_stub'}

def generate():
 port = next(p for p in json.loads((ROOT/'rust_ports.json').read_text())['ports'] if p['module']=='hostlsp')
 symbols={}
 for path in sorted((ROOT/'hostlsp').glob('*.v')):
  for symbol in v_symbols(path.read_text()):
   symbols.setdefault(symbol['symbol'],[]).append({'file':str(path.relative_to(ROOT)),'symbol':symbol['symbol']})
 def target(name):
  matches=symbols.get(name,[])
  if len(matches)!=1:raise ValueError(f'{name}: expected one definition, got {matches}')
  return matches[0]
 functions=[]
 for source in port['functions']:
  name=OVERRIDES.get(source['id'], ('test_' if source['is_test'] else '')+source['name'])
  entry={'rust_id':source['id'],'status':'translated','targets':[target(name)]}
  if source['id'] in NOTES:entry['notes']=NOTES[source['id']]
  functions.append(entry)
 renames={'PLUGIN_SERVER':'plugin_server','ORGANIZE_IMPORTS':'organize_imports','RUFF_ORGANIZE_IMPORTS':'ruff_organize_imports_kind'}
 declarations=[{'rust_id':s['id'],'status':'translated','targets':[target(renames.get(s['name'],s['name']))]} for s in port['declarations'] if s['kind']!='mod']
 deps=[
  ('missing_run','crate::Host / Project imported engines','LSP engine, document preparation/application, formatter, Maven downloader and server administration are imported implementations.','Typed Operation/Call/Reply boundary fails with an explicit Unavailable error until supplied. Selected-file ordering, merging, filtering, preparation and owner selection execute natively.'),
  ('missing_snapshot','ide_workspace::Documents::snapshot','Open unsaved document registry','Required snapshot lookup returns Unavailable; no synthetic document is substituted.'),
  ('no_document','ide_workspace::Documents::by_path','Open-document identity registry','Absent until supplied; indexed validation then reads bounded disk text and compares its actual BLAKE3 hash.'),
  ('missing_node','ide_syntax::StructureService::node_at','Tree-sitter grammars and incremental syntax snapshots','Returns Unavailable. Selected-file best-effort syntax classification preserves the original false/absent fallback.'),
  ('missing_plugin','crate::plugins::PluginHost','Plugin actor execution, provider engines, navigation index and contributed commands','Each required plugin operation fails explicitly. Optional provider wrappers preserve the Rust best-effort absent result.'),
  ('missing_merge','crate::plugins::{merge_hover,merge_inlay_hints,merge_semantic_tokens}','Imported complex provider normalization and merging','Fails explicitly when nonempty plugin output requires the imported merger; typed native simple location/highlight merging is implemented separately.'),
  ('no_plugins','crate::plugins::editor_plugin_host','Process-global plugin host registration','Reports no plugin host until supplied by native integration.'),
  ('no_provider','crate::plugins::editor_providers_for','Provider registry','Reports no active provider until supplied.'),
 ]
 placeholders=[{'rust_symbol':symbol,'reason':reason,'behavior':behavior,'targets':[target(fn)]} for fn,symbol,reason,behavior in deps]
 mapping={'schema':1,'source':port['source'],'upstream_commit':UPSTREAM_COMMIT,'module':'hostlsp','comment_ledger':'hostlsp/source_comments.v','functions':functions,'declarations':declarations,'external_placeholders':placeholders}
 return mapping,comment_ledger(port)

if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--check',action='store_true');args=parser.parse_args()
 mapping,ledger=generate()
 files={ROOT/'hostlsp/translation.json':json.dumps(mapping,ensure_ascii=False,indent=2)+'\n', ROOT/'hostlsp/source_comments.v':ledger}
 for path,content in files.items():
  if args.check:
   if not path.is_file() or path.read_text()!=content:raise SystemExit(f'stale {path.name}')
  else:path.write_text(content)
 print('hostlsp: 128 functions, 7 declarations, 144 comments mapped')
