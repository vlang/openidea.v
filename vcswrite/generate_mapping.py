#!/usr/bin/env python3
"""Inventory and map the pinned rank-22 write.rs implementation to native V."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT,rust_inventory,v_symbols

NOTES={
 'L58:configured_ignore_revs':'The explicit snapshot_config primitive reads in-process configuration and preserves the source no-subprocess contract; trimming and path resolution remain native.',
 'L24:rel_paths':'Uses native source-equivalent given-relative path/canonical ancestor handling and optional ASCII index spelling; root itself becomes a literal dot pathspec.',
 'L116:blame':'Retains read/encoding/BOM/EOL decisions, Restricted Mode omission of --contents/textconv, old-Git fallback, uncommitted metadata normalization and exact line-count repair. Imported porcelain and Histogram engines have explicit callbacks.',
 'L239:converted_blame':'Expands physical ASCII-encoded blame metadata into logical display lines, then projects unchanged spans using imported exact Histogram hunks.',
 'L498:commit':'Retains paused-operation guards, amend-target routing, metadata flags, empty-message policy, temporary index selection, best-effort restoration and resulting HEAD.',
 'L587:select_into':'Native file copying retains index permissions and subsecond modification time using a narrow filesystem metadata bridge. Selection and command orchestration remain in V.',
 'L660:select_partial_commit_text':'Keeps source-local stale-range/text checks, duplicate/whole-line overlap validation, binary checks and BOM selection; exact imported Histogram/text-selection engines are separately typed callbacks.',
 'L717:commit_file_sources':'Stores the partial-file index into borrowed CommitOptions, preserving the Rust borrowed enum without owning or moving caller payloads. Partial selection overrides the same path staged from the worktree.',
 'L831:pending_changes':'The source-local temporary index, rename/status pairing, binary omission and shared whole-line UTF-8 byte budget are native. A mutex-protected monotonically increasing u64 supplies the source atomic sequence.',
 'L985:switch_plan':'Uses structural full references, remote-name matching, revision-expression validation and branch-ahead choices. Native Git query primitives replace the imported gitoxide reader.',
 'L1179:switch_with':'Maps Git refusal text in source order. Smart-checkout passes a native CheckoutAction and exact switch arguments to the imported preservation coordinator, and distinguishes switch failure from restoration outcomes.',
 'L1344:restore_head':'Expected-HEAD checks run before and inside the imported preservation action. Same-tree rewinds use expected-old update-ref; changed-tree rewinds preserve local changes around reset --keep.',
 'L1372:restore_rebase_checkout':'The source-local revalidation, return checkout and expected-tip update execute in a typed action inside the imported preservation coordinator.',
 'L1621:merge_attempt':'Native attempt classification, conflict retention, preservation restoration and original-error precedence are separated into a helper for the source closure.',
 'L1698:rebase_branch':'The typed preservation action retains both preflight and in-action branch checks, cancellation, streaming command and completion validation.',
 'L1742:checkout_rebase':'The typed preservation action retains original checkout/reference checks, optional remote branch replacement, streaming rebase and completion validation.',
 'L1869:lock_stashes':'Acquires a persistent common-Git-directory stash lock. POSIX uses flock; Windows uses the existing native filelock abstraction. The owner releases without unlinking the shared lock file.',
 'L1965:push':'Native force/tag/upstream/ref arguments and rejection classification surround the explicitly imported push-report engine; successful synthetic reports are never provided by the default implementation.',
 'L2019:tracked_push_rejection':'Preserves partially applied report restrictions, exactly one recognized rejected branch, matching checked-out source/upstream and optional divergence data.',
 'L2062:push_selected':'Retains reviewed source/destination validation, explicit per-target leases, concurrent new-branch protection, scoped forced refspecs, upstream and tag policy.',
 'L2173:force_push_rejected':'Revalidates current branch, expected local tip, upstream, one push URL and hexadecimal remote tip before issuing an explicit target/tip lease.',
 'L2353:update_branches':'Retains one fetch per remote and source error precedence. Cached failure text and per-branch results own independent strings; tagged cache fields preserve the optional message without shallow aliasing.',
 'L2393:fast_forward':'Native holder uniqueness/prunability and common-repository checks precede checked-out worktree merges; unheld refs update via fetch from the same repository.',
 'L2574:decode_diff':'Headers retain UTF-8 decoding while hunk lines use the supplied raw charset decoder; every diff --git header resets that distinction.',
}
EXTERNAL={
 'missing_snapshot_config':'Repo::gix / gix::Repository::config_snapshot().string (in-process optional configuration lookup)',
 'missing_line_hunks':'crate::diff::line_hunks (imara Histogram)',
 'missing_selected_text':'crate::diff::selected_text',
 'missing_selected_lines_text':'crate::diff::selected_lines_text',
 'missing_replace_text':'crate::diff::replace_text',
 'missing_partial_patch':'crate::diff::build_partial_patch',
 'missing_parse_patch_paths':'crate::patch::parse_patch',
 'missing_stage_converted_patch':'crate::patch::stage_converted_patch',
 'missing_encode_text_patch':'crate::patch::encode_text_patch',
 'missing_parse_blame':'crate::blame::parse_porcelain',
 'missing_amend':'crate::commit_rewrite::amend',
 'missing_preserve_save':'crate::preserve::save',
 'missing_preserve_restore':'crate::preserve::restore',
 'missing_preserve_around':'crate::preserve::around',
 'missing_preserve_checkout':'crate::preserve::checkout',
 'missing_manual_unstash':'crate::conflict_resolution::run_manual_unstash',
 'missing_stashes':'Repo::stashes / crate::refs::stashes',
 'missing_selection_refs':'PushSelection::refs',
 'missing_push_report':'crate::push_report::run',
}
EXTRA_TARGETS={
 'L116:blame':['blame_hunks','converted_blame','uncommitted_lines'],
 'L985:switch_plan':['detached_plan'],
 'L1179:switch_with':['checkout_action'],
 'L1344:restore_head':['check_restore_head','restore_head_action'],
 'L1372:restore_rebase_checkout':['check_restore_checkout','restore_checkout_action'],
 'L1621:merge_attempt':['merge_attempt_once'],
 'L1698:rebase_branch':['check_branch_rebase','rebase_branch_action'],
 'L1742:checkout_rebase':['checkout_rebase_action'],
}

def generate():
 rust=rust_inventory((ROOT/'reference/ide_vcs_write.rs').read_text())
 symbols={}
 for path in sorted((ROOT/'vcswrite').glob('*.v')):
  for symbol in v_symbols(path.read_text()):
   symbols.setdefault(symbol['symbol'],[]).append({'file':path.relative_to(ROOT).as_posix(),'symbol':symbol['symbol']})
 def target(name):
  hits=symbols.get(name,[])
  if len(hits)!=1:raise ValueError(f'Expected one definition of {name}, found {hits}')
  return hits[0]
 functions=[]
 for source in rust['functions']:
  name=source['name'];owners=[s['name'] for s in source['scope'] if s['kind']=='impl']
  if source['is_test']:name='test_'+name
  if owners:name=owners[-1]+'.'+name
  row={'rust_id':source['id'],'status':'translated','targets':[target(name)]}
  # Helpers that are also selected functions retain their own explicit mappings.
  extra=[name for name in EXTRA_TARGETS.get(source['id'],[]) if name not in {'blame_hunks','converted_blame','uncommitted_lines'}]
  row['targets'].extend(target(name) for name in extra)
  if source['id'] in NOTES:row['notes']=NOTES[source['id']]
  functions.append(row)
 declarations=[]
 for source in rust['declarations']:
  if source['kind']=='mod':continue
  name=source['name']
  if name=='NEXT':name='pending_sequence'
  elif source['kind']=='const':name=name.lower()
  row={'rust_id':source['id'],'status':'translated','targets':[target(name)]}
  if name=='CommitFileSource':row['notes']='The borrowed Partial variant is an index into the options owner; Worktree is the false discriminator. No caller data is transferred.'
  if name=='pending_sequence':row['targets'].append(target('PendingSequence'));row['notes']='A native mutex serializes the same process-local u64 fetch-and-increment operation.'
  if name=='SwitchPlan':row['targets'].append(target('SwitchKind'));row['notes']='A discriminated native record preserves Switch/Rebase/Ahead payloads.'
  declarations.append(row)
 external=[{'rust_symbol':source,'reason':'This engine is imported from an unselected sibling implementation, not a body defined by selected write.rs.','behavior':'Explicit unavailable error for fallible imported operations, or explicit panic for infallible imported algorithms. The caller must supply the original engine contract; absence never yields a successful synthetic operation.','targets':[target(name)]}for name,source in EXTERNAL.items()]
 return {'schema':1,'source':'crates/ide-vcs/src/write.rs','upstream_commit':UPSTREAM_COMMIT,'module':'vcswrite','comment_ledger':'vcswrite/source_comments.v','ownership':'Requires v -ownership. The writer owns a cloned/native repository handle and an Arc-owned Services context. Operations borrow all caller records and return owned snapshots. Temporary index and stash lock owners explicitly clean resources. Native callbacks receive borrowed service context and typed operation arguments.','functions':functions,'declarations':declarations,'external_placeholders':external}

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 content=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n';path=ROOT/'vcswrite/translation.json'
 if args.check:
  if not path.is_file() or path.read_text()!=content:print('vcswrite translation mapping is stale',file=sys.stderr);return 1
 else:path.write_text(content)
 print('vcswrite translation mapping is current');return 0
if __name__=='__main__':raise SystemExit(main())
