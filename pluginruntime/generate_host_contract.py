#!/usr/bin/env python3
"""Regenerate the typed HostApi contract from the pinned Rust signatures."""
from pathlib import Path
import sys,re
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'scripts'))
import audit_rust_ports as audit
inventory=audit.rust_inventory((root/'reference/ide_plugin_runtime.rs').read_text())
rename={'PluginDataSource':'DatabaseSource','PluginRunTarget':'RunTargetSpec','PluginRunStartOptions':'RunStartOptions','ContentTabReply':'ContentReply','Pos':'Position'}
own={'SettingsTarget','ServiceLog'}
rich={'PluginDataSource':'DataSource','PluginRunTarget':'RunTarget','DependencyNode':'DependencyNode','Diagnostic':'CoreDiagnostic','FileProblems':'FileProblems','Invocation':'Invocation'}
primitive={'String':'string','str':'string','Path':'string','PathBuf':'string','u64':'u64','u32':'u32','u8':'u8','bool':'bool','usize':'int','Duration':'time.Duration','Instant':'i64','()':''}
def split(s):
 out=[]; start=0; depth=0
 for i,c in enumerate(s):
  if c in '<([':depth+=1
  elif c in '>)]':depth-=1
  elif c==',' and not depth:out.append(s[start:i].strip());start=i+1
 if s[start:].strip():out.append(s[start:].strip())
 return out

def typ(t,result=False):
 t=t.strip()
 if t in primitive:return primitive[t]
 if t.startswith('Result<'):
  a=split(t[7:-1])[0]
  if a.startswith('Option<'):return '!Optional['+typ(a[7:-1])+']'
  return '!'+typ(a)
 if t.startswith('Option<'):return '?'+typ(t[7:-1]).lstrip('&')
 if t.startswith('Vec<'):return '[]'+typ(t[4:-1])
 if t.startswith('&['):return '&[]'+typ(t[2:-1])
 if t.startswith('&'):return '&'+typ(t[1:])
 if t.startswith('('):
  return {'(String, String)':'Pair','(PathBuf, String)':'Pair','(u64, String)':'VersionedText','(Vec<u8>, bool)':'ByteRead'}[t]
 t=t.split('::')[-1]
 if t in primitive:return primitive[t]
 if t=='Subject':return 'GrantSubject'
 if t in rich:return 'withost.'+rich[t]
 if t in own:return t
 return 'pluginapi.'+rename.get(t,t)

out=['// Typed contract for all source HostApi methods. Imported DTOs reuse the existing native plugin API.','module pluginruntime','', 'import pluginapi','import withost','import time','', 'pub enum SubjectKind { installed linked project }','pub struct GrantSubject implements IClone {','pub:', '\tkind SubjectKind','\tidentity string','}', 'pub struct VersionedText implements IClone {','pub:', '\tversion u64','\ttext string','}','pub struct ByteRead implements IClone {','pub:','\tbytes []u8','\teof bool','}', '', 'pub interface HostApi {']
for f in inventory['functions']:
 if not f['qualified_name'].startswith('HostApi::') or f['has_body']:continue
 s=f['signature'][f['signature'].index('fn '):]
 m=re.match(r'fn (\w+)\((.*)\)(?: -> (.*))?$',s,re.S);assert m,s
 name,args,ret=m.groups();pars=[]
 for arg in split(args):
  if arg=='&self':continue
  an,at=arg.split(':',1)
  an={'module':'module_name','type':'kind','match':'matcher'}.get(an,an)
  pars.append(an+' '+typ(at))
 out.append('\t'+name+'('+', '.join(pars)+')'+(' '+typ(ret) if ret else ''))
out+=['}', '', 'pub interface ProjectsHost { projects() []string\n innermost_project_root(roots []string, path &string) ?string }', 'pub interface PathSubscriptionHost { subscribe_paths_with_options(kind &string, globs []string, debounce_ms ?u32) ! }', 'pub interface RuntimeHost { task_end(id u64) }', '''
// The source's trait defaults remain executable policies.
pub fn host_project_of(host ProjectsHost, path &string) ?string {
 roots := host.projects()
 // The imported sandbox helper must resolve real roots and reject paths whose
 // lexical form is unsafe to resolve, including outside network paths.
 return host.innermost_project_root(roots,path)
}
pub fn host_subscribe_paths(host PathSubscriptionHost, kind &string, globs []string) ! {
 host.subscribe_paths_with_options(kind, globs, none) or { return err }
}
pub fn host_watch_paths(_client &string, _project &string, _paths []string) ! {
 return error('watching paths is unavailable here')
}
''']
(root/'pluginruntime/host_contract_d_ownership.v').write_text('\n'.join(out))
