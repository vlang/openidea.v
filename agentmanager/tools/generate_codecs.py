#!/usr/bin/env python3
"""Generate concrete native V serde-compatible wire codecs from the pinned source.

The checked-in field metadata is the reproducible default. Pass --upstream to
refresh metadata from l0ng-ai/openidea at commit
37e2e250e935cbf0f8db9d00535bae027d5045f3 before generating.
"""
from pathlib import Path
import argparse,json,re
here=Path(__file__).resolve().parent
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--upstream',type=Path)
parser.add_argument('--output',type=Path,default=here.parent/'codecs_d_ownership.v')
args=parser.parse_args()
shapes=json.loads((here/'agent_model_shapes.json').read_text())
extra={
'KeyValue':'key string;value string',
'SkillsDelivery':'claude_add_dir ?string;claude_settings ?string;copilot_skill_directories []string;copilot_disabled_skills []string;codex_extra_roots []string;codex_off []KeyValue',
'MemoryDelivery':'auto_memory AutoMemoryMode;claude_auto_memory ?bool;claude_md_excludes []string;claude_instruction_files ?string;claude_add_dir ?string;claude_additional_dirs_claude_md bool;codex_use_memories ?bool;codex_generate_memories ?bool;codex_developer_instructions ?string;copilot_exclude_store_memory bool;copilot_enable_memory ?bool;copilot_disable_custom_instructions bool;copilot_system_message ?string',
'Stamp':'exists bool;len u64;modified_ns u64;modified_hi u64',
'Snapshot':'files map[string]Stamp',
'StringSet':'values map[string]bool',
'TurnStart':'head ?string;heads map[string]string;before map[string]Stamp;saved StringSet;changed ?StringSet;stamped bool',
'SavedSubagent':'id string;parent ?string;entries []AgentEntry',
'ForkStart':'source string;target ?string',
'PendingModel':'retained_service_tier ?AgentConfigChoice;model AgentConfigChoice;candidate ?AgentConfigValue;options []AgentConfigOption;choices []AgentConfigChoice',
'TaskFile':'task AgentTask;session_id ?string;entries []AgentEntry;wanted []AgentConfigChoice;pending_model ?string;pending_switch ?PendingModel;before map[string]Stamp;saved ?string;touched ?StringSet;turn ?TurnStart;turns []?TurnStart;subagents []SavedSubagent;pending_rollback u32;title_renamed bool;ephemeral bool;pending_native_fork ?ForkStart',
'SavedCatalog':'fingerprint string;schema u8;config []AgentConfigOption;thought_levels map[string][]AgentConfigOption;refreshed_at_ms ?f64',
'Known':'commands map[string][]AgentCommand;catalogs map[string]SavedCatalog',
}
for name,fields in extra.items():shapes.append({'kind':'struct','name':name,'fields':[x.split(' ',1) for x in fields.split(';')]})
shapes.append({'kind':'enum','name':'ChangeKind','variants':['Added','Modified','Deleted','Renamed','Copied','Untracked','Conflicted']})
byname={x['name']:x for x in shapes}
def snake(x):return re.sub(r'(?<=[a-z0-9])(?=[A-Z])','_',x).lower()
def camel(x):return re.sub(r'_([a-z])',lambda m:m[1].upper(),x)
def ident(t):
 if t.startswith('?'):return 'opt_'+ident(t[1:])
 if t.startswith('[]'):return 'array_'+ident(t[2:])
 if t.startswith('map[string]'):return 'map_'+ident(t[11:])
 return snake(t)
def balanced(s,start,left='{',right='}'):
 depth=0;quoted=False;escape=False
 for i in range(start,len(s)):
  c=s[i]
  if quoted:
   if escape:escape=False
   elif c=='\\':escape=True
   elif c=='"':quoted=False
  elif c=='"':quoted=True
  elif c==left:depth+=1
  elif c==right:
   depth-=1
   if not depth:return i
 raise ValueError(start)
def split_fields(s):
 out=[];start=0;depth=0;quoted=False;escape=False
 for i,c in enumerate(s):
  if quoted:
   if escape:escape=False
   elif c=='\\':escape=True
   elif c=='"':quoted=False
  elif c=='"':quoted=True
  elif c in '<{[(':depth+=1
  elif c in '>}])':depth-=1
  elif c==',' and depth==0:out.append(s[start:i].strip());start=i+1
 if s[start:].strip():out.append(s[start:].strip())
 return out
def clear_attrs(s):
 while '#[' in s:
  a=s.index('#[');b=balanced(s,a+1,'[',']');s=s[:a]+s[b+1:]
 return s
wire={}
def field_metadata(name,body,default):
 result={}
 for chunk in split_fields(body):
  attributes=' '.join(re.findall(r'#\[serde\((.*?)\)\]',chunk,re.S))
  plain=clear_attrs(chunk).strip();m=re.match(r'(?:pub(?:\([^)]*\))?\s+)?(\w+)\s*:',plain)
  if not m:continue
  key=m[1];renamed=re.search(r'\brename\s*=\s*"([^"]+)"',attributes)
  result[key]={'wire':renamed[1] if renamed else camel(key),'default':default or bool(re.search(r'\bdefault\b',attributes)),'skip':bool(re.search(r'\bskip_serializing\b',attributes)),'skip_if':(re.search(r'skip_serializing_if\s*=\s*"([^"]+)"',attributes) or [None,None])[1]}
 wire[name]=result
if args.upstream:
 for path in ['crates/ide-agent/src/model.rs','crates/ide-core/src/settings.rs','crates/ide-agent/src/lib.rs','crates/ide-agent/src/worktree.rs','crates/ide-agent/src/conversation.rs','crates/ide-agent/src/skills.rs','crates/ide-agent/src/memory.rs','crates/ide-agent/src/catalogs.rs']:
  source=(args.upstream/path).read_text();source=re.sub(r'//[^\n]*','',source)
  for m in re.finditer(r'\b(struct|enum)\s+(\w+)\s*\{',source):
   kind,name=m[1],m[2];end=balanced(source,m.end()-1);body=source[m.end():end]
   attrs=source[:m.start()].rsplit('\n\n',1)[-1];default=any('default' in a for a in re.findall(r'#\[serde\((.*?)\)\]',attrs,re.S))
   if name=='Delivery':name='SkillsDelivery' if path.endswith('/skills.rs') else 'MemoryDelivery'
   if kind=='struct':field_metadata(name,body,default)
   elif name in byname and byname[name]['kind']=='sum':
    for chunk in split_fields(body):
     brace=chunk.find('{')
     if brace>=0:
      variant=clear_attrs(chunk[:brace]).strip()
      if re.fullmatch(r'\w+',variant):field_metadata(name+variant,chunk[brace+1:chunk.rindex('}')],False)
 # SavedCatalog flattens CatalogData.
 wire['SavedCatalog'].update(wire['CatalogData'])
else:
 wire=json.loads((here/'agent_wire_metadata.json').read_text())
alltypes=set(byname)
for shape in shapes:
 if shape['kind']=='struct':alltypes.update(t for _,t in shape['fields'])
 if shape['kind']=='sum':
  for name,fields in shape['variants']:
   byname[shape['name']+name]={'kind':'struct','name':shape['name']+name,'fields':fields}
   alltypes.add(shape['name']+name);alltypes.update(t for _,t in fields)
while True:
 more=set()
 for t in alltypes:
  if t.startswith('?'):more.add(t[1:])
  if t.startswith('[]'):more.add(t[2:])
  if t.startswith('map[string]'):more.add(t[11:])
 if more<=alltypes:break
 alltypes|=more
out=['module agentmanager','import x.json2','pub struct OptionalValue[T] implements IClone {pub mut: value ?T}','// Concrete native wire codecs. Required/default/skip/rename rules follow serde.','']
custom={
'StringSet':'''fn encode_string_set(value &StringSet) json2.Any {mut keys:=value.values.keys();keys.sort();return encode_array_string(&keys)}
fn decode_string_set(value &json2.Any) !StringSet {keys:=decode_array_string(value) or {return err};mut result:=StringSet{};for key in keys{result.values[key.clone()]=true};return result}''',
'Snapshot':'''fn encode_snapshot(value &Snapshot) json2.Any {return encode_map_stamp(&value.files)}
fn decode_snapshot(value &json2.Any) !Snapshot {files:=decode_map_stamp(value) or {return err};return Snapshot{files:files}}''',
 'Stamp':'''// Rust Stamp is Option<(u64,u128)>: null for no file, a two-element tuple otherwise.
// The upstream dynamic task-head JSON path has a u64 integer limit. Reject an
// externally supplied higher word explicitly instead of narrowing or changing shape.
fn encode_stamp_checked(value &Stamp) !json2.Any {if !value.exists{return j_null()};if value.modified_hi!=0{return error('stamp timestamp exceeds the supported JSON integer range')};return json2.Any([json2.Any(value.len),json2.Any(value.modified_ns)])}
fn encode_stamp(value &Stamp) json2.Any {return encode_stamp_checked(value) or {panic(err)}}
fn decode_stamp(value &json2.Any) !Stamp {if value is json2.Null{return Stamp{}};if value !is []json2.Any{return error('expected stamp tuple')};if value.len!=2{return error('expected two stamp elements')};length:=value[0];modified:=value[1];return Stamp{exists:true,len:decode_u64(&length) or {return err},modified_ns:decode_u64(&modified) or {return err}}}''',

'KeyValue':'''fn encode_key_value(value &KeyValue) json2.Any {return json2.Any([json2.Any(value.key.clone()),json2.Any(value.value.clone())])}
fn decode_key_value(value &json2.Any) !KeyValue {if value !is []json2.Any{return error('expected pair')};if value.len!=2{return error('expected two pair elements')};first:=value[0];second:=value[1];key:=decode_string(&first) or {return err};item:=decode_string(&second) or {return err};return KeyValue{key:key,value:item}}''',
}
for t in sorted(alltypes):
 name=ident(t);enc=f'encode_{name}';dec=f'decode_{name}';lines=[]
 if t in custom:lines=[custom[t]]
 elif t.startswith('?'):
  inner=t[1:];n=ident(inner)
  lines=[f'fn {enc}(value &{t}) json2.Any {{if v:=*value {{return encode_{n}(&v)}};return j_null()}}',f'fn {dec}(value &json2.Any) !OptionalValue[{inner}] {{if value is json2.Null {{return OptionalValue[{inner}]{{}}}};v:=decode_{n}(value) or {{return err}};return OptionalValue[{inner}]{{value:v}}}}']
 elif t.startswith('[]'):
  inner=t[2:];n=ident(inner)
  lines=[f'fn {enc}(value &{t}) json2.Any {{mut out:=[]json2.Any{{}};for item in value {{out<<encode_{n}(item)}};return json2.Any(out)}}',f'fn {dec}(value &json2.Any) !{t} {{mut out:={t}{{}};if value !is []json2.Any {{return error("expected array")}};for item in value {{v:=decode_{n}(&item) or {{return err}};out<<v{ ".value" if inner.startswith("?") else ""}}};return out}}']
 elif t.startswith('map[string]'):
  inner=t[11:];n=ident(inner)
  lines=[f'fn {enc}(value &{t}) json2.Any {{mut out:=map[string]json2.Any{{}};for key,item in value {{j_insert(mut out,key.clone(),encode_{n}(item))}};return json2.Any(out)}}',f'fn {dec}(value &json2.Any) !{t} {{mut out:={t}{{}};if value !is map[string]json2.Any {{return error("expected object")}};for key,item in value {{v:=decode_{n}(&item) or {{return err}};insert_{name}(mut out,key.clone(),v)}};return out}}',f'fn insert_{name}(mut out {t},key string,value {inner}) {{out[key]=value}}']
 elif t=='string':lines=[f'fn {enc}(value &string) json2.Any {{return json2.Any(value.clone())}}',f'fn {dec}(value &json2.Any) !string {{return j_string(value) or {{return error("expected string")}}}}']
 elif t=='bool':lines=[f'fn {enc}(value &bool) json2.Any {{return json2.Any(*value)}}',f'fn {dec}(value &json2.Any) !bool {{return j_bool(value) or {{return error("expected boolean")}}}}']
 elif t in ['u8','u16','u32','u64']:
  maximum={'u8':255,'u16':65535,'u32':4294967295,'u64':18446744073709551615}[t]
  lines=[f'fn {enc}(value &{t}) json2.Any {{return json2.Any(*value)}}',f'fn {dec}(value &json2.Any) !{t} {{n:=j_u64(value) or {{return error("expected nonnegative integer")}};if n>u64({maximum}){{return error("{t} out of range")}};return {t}(n)}}']
 elif t in ['int','i32','i64']:
  maximum=9223372036854775807 if t=='i64' else 2147483647;minimum=-maximum-1
  lines=[f'fn {enc}(value &{t}) json2.Any {{return json2.Any(*value)}}',f'fn {dec}(value &json2.Any) !{t} {{n:=codec_signed_integer(value) or {{return err}};if n<i64({minimum})||n>i64({maximum}){{return error("{t} out of range")}};return {t}(n)}}']
 elif t in ['f64','f32']:lines=[f'fn {enc}(value &{t}) json2.Any {{return json2.Any(*value)}}',f'fn {dec}(value &json2.Any) !{t} {{n:=j_number(value) or {{return error("expected number")}};return {t}(n)}}']
 elif t in byname:
  s=byname[t]
  if s['kind']=='enum':
   vs=s['variants'];label=lambda v:v[0].lower()+v[1:]
   if t=='NetworkRetryWindow':label=lambda v:{'Off':'off','Minutes15':'15m','Hour1':'1h','Hours4':'4h','Hours24':'24h'}[v]
   lines=[f'fn {enc}(value &{t}) json2.Any {{return json2.Any(match *value {{'+''.join(f'.{snake(v)} {{"{label(v)}"}}' for v in vs)+'})}',f'fn {dec}(value &json2.Any) !{t} {{s:=j_string(value) or {{return error("expected {t}")}};return match s {{'+''.join(f'"{label(v)}" {{.{snake(v)}}}' for v in vs)+f'else{{return error("unknown {t}: ${{s}}")}}'+'}}']
  elif s['kind']=='sum':
   tag='kind' if t=='AgentSource' else 'type'
   lines=[f'fn {enc}(value &{t}) json2.Any {{return match value {{']+[f'{t}{v} {{mut out:=encode_{ident(t+v)}(value);j_put(mut out,"{tag}",json2.Any("{v[0].lower()+v[1:]}"));out}}' for v,fs in s['variants']]+['}}',f'fn {dec}(value &json2.Any) !{t} {{tag:=j_text(value,"{tag}") or {{return error("missing {t} tag")}};return match tag {{']+[f'"{v[0].lower()+v[1:]}" {{result:=decode_{ident(t+v)}(value) or {{return err}};{t}(result)}}' for v,fs in s['variants']]+[f'else{{return error("unknown {t} tag: ${{tag}}")}}','}}']
  else:
   lines=[f'fn {enc}(value &{t}) json2.Any {{mut out:=map[string]json2.Any{{}}']
   for f,tp in s['fields']:
    meta=wire.get(t,{}).get(f,{});key=meta.get('wire',camel(f));skip=meta.get('skip_if')
    if meta.get('skip'):continue
    if tp.startswith('?'):
     lines += [f'if item:=value.{f} {{j_insert(mut out,"{key}",encode_{ident(tp[1:])}(&item))}}'+('' if skip else f'else{{j_insert(mut out,"{key}",j_null())}}')]
    else:
     call=f'j_insert(mut out,"{key}",encode_{ident(tp)}(&value.{f}))'
     condition=None
     if skip:
      if 'is_empty' in skip:condition=f'value.{f}.values.len>0' if tp=='StringSet' else f'value.{f}.len>0'
      elif skip=='is_false':condition=f'value.{f}'
      elif skip=='is_zero':condition=f'value.{f}!=0'
     lines += [f'if {condition} {{{call}}}' if condition else call]
   lines += ['return json2.Any(out)}',f'fn {dec}(value &json2.Any) !{t} {{mut out:={t}{{}};if value !is map[string]json2.Any {{return error("expected {t} object")}}']
   for f,tp in s['fields']:
    meta=wire.get(t,{}).get(f,{});key=meta.get('wire',camel(f));default=meta.get('default',False) or tp.startswith('?')
    if default:lines += [f'if raw_{f}:=j_get(value,"{key}") {{']
    else:lines += [f'raw_{f}:=j_get(value,"{key}") or {{return error("missing {t}.{key}")}}']
    lines += [f'value_{f}:=decode_{ident(tp)}(&raw_{f}) or {{return err}}',f'out.{f}=value_{f}'+('.value' if tp.startswith('?') else '')]
    if default:lines += ['}']
   lines+=['return out}']
 else:raise ValueError(t)
 out.extend(lines+[''])
out += ['fn codec_signed_integer(value &json2.Any) !i64 {return match value {i64{value}int{i64(value)}i32{i64(value)}i16{i64(value)}i8{i64(value)}u64{if value>u64(9223372036854775807){return error("signed integer out of range")};i64(value)}u32{i64(value)}u16{i64(value)}u8{i64(value)}else{return error("expected integer")}}}']
args.output.write_text('\n'.join(out))
if args.upstream:(here/'agent_wire_metadata.json').write_text(json.dumps(wire,indent=2))
print('generated',len(alltypes),'concrete codecs, strict serde field rules for',len(wire),'records')
