#!/usr/bin/env python3
"""Generate typed settings data and strict codecs from pinned Rust declarations.

Only reachable sibling DTOs, their default constructors and serialization rules
are imported. No sibling runtime functions are marked as translated here.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path
ROOT=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(ROOT/'scripts'))
from audit_rust_ports import scan,pairs,rust_inventory,comment_ledger,UPSTREAM_COMMIT
MODULE=ROOT/'coresettings'
SOURCE=ROOT/'reference/ide_core_settings.rs'
KEYWORDS={'as','assert','atomic','break','const','continue','defer','else','enum','false','fn','for','go','goto','if','import','in','interface','is','lock','map','match','module','mut','none','or','pub','return','rlock','select','shared','sizeof','static','struct','true','type','typeof','union','unsafe','volatile','__global'}
RENAMES={'module':'module_name','global':'global_encoding','default':'default_profile','go':'go_settings','none':'none_','error':'error_'}
def snake(name):
 return re.sub(r'([a-z0-9])([A-Z])',r'\1_\2',re.sub(r'([A-Z]+)([A-Z][a-z])',r'\1_\2',name)).lower()
def ident(name):
 return RENAMES.get(name,name+'_value' if name in KEYWORDS else name)
def camel(name):
 parts=name.split('_');return parts[0]+''.join(p[:1].upper()+p[1:] for p in parts[1:])
def quote(value):
 return "'"+value.replace('\\','\\\\').replace("'","\\'").replace('$','\\$').replace('\n','\\n').replace('\r','\\r').replace('\t','\\t')+"'"
def split_top(ts):
 result=[];start=0;stack=[];angle=0
 for i,t in enumerate(ts):
  if t.text in ('(','[','{'):stack.append(t.text)
  elif t.text in (')',']','}'):stack.pop()
  elif not stack and t.text=='<':angle+=1
  elif not stack and t.text=='>':angle-=1
  elif not stack and not angle and t.text==',':result.append(ts[start:i]);start=i+1
 if start<len(ts):result.append(ts[start:])
 return [x for x in result if x]
def token_text(ts):return ''.join(t.text for t in ts)
def strip_attrs(ts):
 attrs=[]
 while ts and ts[0].text=='#':
  p=pairs(ts);end=p[1];attrs.append(token_text(ts[:end+1]));ts=ts[end+1:]
 return ts,attrs
TYPES={};DEFAULTS={};FILES={}
for path in [SOURCE,*sorted((MODULE/'dependencies').glob('*settings.rs'))]:
 source=path.read_text();tokens,_=scan(source);paired=pairs(tokens);inv=rust_inventory(source)
 FILES[path.name]={'source':source,'inventory':inv,'path':path}
 for d in inv['declarations']:
  if d['is_test'] or d['kind'] not in ('struct','enum'):continue
  i=next(i for i,t in enumerate(tokens) if t.line==d['line'] and t.text==d['kind'])
  b=next(j for j in range(i,len(tokens)) if tokens[j].text=='{');e=paired[b]
  attrs=d['attributes'];body=tokens[b+1:e]
  if d['kind']=='struct':
   fields=[]
   for part in split_top(body):
    rest,attr=strip_attrs(part)
    if rest[0].text=='pub':rest=rest[1:]
    if len(rest)<3 or rest[1].text!=':':raise ValueError((d['name'],token_text(rest)))
    fname=rest[0].text
    fields.append({'name':fname,'vname':ident(fname),'type':token_text(rest[2:]),'attrs':attr,'wire':camel(fname)})
   TYPES[d['name']]={'kind':'struct','name':d['name'],'fields':fields,'attrs':attrs,'file':path.name,'line':d['line'],'default_decode':any('serde(default' in a for a in attrs)}
  else:
   variants=[]
   for part in split_top(body):
    rest,attr=strip_attrs(part)
    if len(rest)>1:continue # non-data enums outside the reachable closure
    name=rest[0].text
    renamed=next((re.search(r'rename="([^"]+)"',a).group(1) for a in attr if 'rename=' in a),None)
    mode=next((re.search(r'rename_all="([^"]+)"',a).group(1) for a in attrs if 'rename_all=' in a),None)
    wire=renamed or (name.lower() if mode=='lowercase' else name[:1].lower()+name[1:] if mode=='camelCase' else name)
    variants.append({'name':name,'vname':ident(snake(name)),'wire':wire,'default':'#[default]' in attr,'attrs':attr})
   TYPES[d['name']]={'kind':'enum','name':d['name'],'variants':variants,'attrs':attrs,'file':path.name,'line':d['line']}
 for f in inv['functions']:
  if f['is_test'] or f['name']!='default':continue
  owner=next(s['name'] for s in f['scope'] if s['kind']=='impl')
  ft=[t for t in tokens if f['line']<=t.line<=f['end_line']]
  b=max(j+1 for j,t in enumerate(ft[:-1]) if t.text=='Self' and ft[j+1].text=='{');e=pairs(ft)[b]
  fields={}
  for part in split_top(ft[b+1:e]):
   if len(part)>2 and part[1].text==':':fields[part[0].text]=part[2:]
   else:raise ValueError(('default field',owner,token_text(part)))
  DEFAULTS[owner]=fields
PRIMS={'String':'string','bool':'bool','u8':'u8','u16':'u16','u32':'u32','u64':'u64','i32':'int','i64':'i64','f32':'f32','f64':'f64','serde_json::Value':'json2.Any'}
def parse_type(raw):
 raw=raw.replace('std::collections::','')
 for prefix,kind in [('Vec<','array'),('Option<','option'),('BTreeMap<String,','map'),('serde_json::Map<String,','map')]:
  if raw.startswith(prefix) and raw.endswith('>'):return (kind,parse_type(raw[len(prefix):-1]))
 if raw in PRIMS:return ('primitive',PRIMS[raw])
 if raw in TYPES:return ('named',raw)
 raise ValueError(('unknown type',raw))
def referenced(t):return {t[1]} if t[0]=='named' else referenced(t[1]) if isinstance(t[1],tuple) else set()
selected={name for name,d in TYPES.items() if d['file']==SOURCE.name}
reachable=set(selected);pending=list(selected)
while pending:
 name=pending.pop();d=TYPES[name]
 if d['kind']=='struct':
  for field in d['fields']:
   field['parsed']=parse_type(field['type'])
   for ref in referenced(field['parsed']):
    if ref not in reachable:reachable.add(ref);pending.append(ref)
TYPES={k:v for k,v in TYPES.items() if k in reachable}
for d in TYPES.values():
 if d['kind']=='struct':
  for f in d['fields']:f['parsed']=parse_type(f['type'])

def serde_options(attrs):
 result={}
 for attr in attrs:
  attr=attr.lstrip('#')
  if not attr.startswith('[serde('):continue
  body=attr[len('[serde('):-2]
  for part in re.split(r',(?=(?:[^"]*"[^"]*")*[^"]*$)',body):
   key,sep,val=part.partition('=')
   if key in result:raise ValueError(('duplicate serde option',key,attrs))
   result[key]=json.loads(val) if sep else True
 return result
for d in TYPES.values():
 opts=serde_options(d['attrs'])
 if set(opts)-{'default','rename_all'}:raise ValueError(('unhandled type serde',d['name'],opts))
 mode=opts.get('rename_all')
 if mode not in (None,'camelCase','lowercase'):raise ValueError(('unhandled rename mode',mode))
 if d['kind']=='enum':
  for variant in d['variants']:
   vs=serde_options(variant['attrs'])
   if set(vs)-{'rename'}:raise ValueError(('unhandled variant serde',d['name'],variant['name'],vs))
 if d['kind']=='struct':
  for f in d['fields']:
   fs=serde_options(f['attrs'])
   if set(fs)-{'default','rename','skip_serializing_if','deserialize_with'}:raise ValueError(('unhandled field serde',d['name'],f['name'],fs))
   if fs.get('skip_serializing_if') not in (None,'Option::is_none','Vec::is_empty','BTreeMap::is_empty'):raise ValueError(('skip predicate',fs))
   if fs.get('deserialize_with') not in (None,'or_default','theme_id','agent_defaults','labels'):raise ValueError(('field decoder',fs))
   if fs.get('default') not in (None,True,'default_true'):raise ValueError(('field default',fs))
   if fs.get('default')=='default_true' and (d['name']!='NotificationSettings' or f['name']!='system_notifications'):raise ValueError(('unexpected nonzero field default',fs))
   f['wire']=fs.get('rename',camel(f['name']) if mode=='camelCase' else f['name'].lower() if mode=='lowercase' else f['name'])
def typename(t):
 kind,value=t
 if kind in ('primitive','named'):return value
 if kind=='array':return '[]'+typename(value)
 if kind=='map':return 'map[string]'+typename(value)
 if kind=='option':return 'Optional'+tag(value)
def tag(t):
 kind,value=t
 if kind in ('primitive','named'):return {'string':'String','bool':'Bool','int':'Int','json2.Any':'Json'}.get(value,value[:1].upper()+value[1:])
 return {'array':'Array','map':'Map','option':'Optional'}[kind]+tag(value)
def helper(t):return snake(tag(t))
def zero(t):
 kind,value=t
 if kind=='primitive':
  return "''" if value=='string' else 'false' if value=='bool' else 'json2.Any(json2.Null{})' if value=='json2.Any' else '0.0' if value in ('f32','f64') else '0'
 if kind=='named' and TYPES[value]['kind']=='enum':
  variants=TYPES[value]['variants'];v=next((x for x in variants if x['default']),variants[0]);return f'{value}.{v["vname"]}'
 return typename(t)+'{}'
IGNORED=re.search(r'DEFAULT_IGNORED_NAMES.*?=\s*&\[(.*?)\];',(MODULE/'dependencies/ignored.rs').read_text(),re.S).group(1)
IGNORED_NAMES=re.findall(r'"([^"]*)"',IGNORED)
BIOME=['css','graphql','javascript','javascriptreact','typescript','typescriptreact','json','jsonc']
def arrstrings(values):return '['+', '.join(quote(v) for v in values)+']'
def expr(ts,t,owner='',field=''):
 s=token_text(ts);kind,value=t
 if owner=='FileColorSettings' and field=='colors':return "[FileColor{scope: 'Non-Project Files', color: 'yellow'}, FileColor{scope: 'Tests', color: 'green'}]"
 if owner=='FileSettings' and field=='ignored_names':return 'default_ignored_names.clone()'
 if s=='default_keymap().into()':return 'default_keymap()'
 if s=='DEFAULT_MCP_ADDRESS.to_owned()':return 'default_mcp_address'
 if s=='DEFAULT_MCP_PORT':return 'default_mcp_port'
 if s=='ProxyKind::Http.default_port()':return 'u16(80)'
 if s=='default_terminal_completion()':return 'default_terminal_completion()'
 if s=='default_terminal_threshold_seconds()':return 'default_terminal_threshold_seconds()'
 if s in ('String::new()','Vec::new()','BTreeMap::new()','None') or s.endswith('::default()'):return zero(t)
 if s in ('true','false') or re.fullmatch(r'[0-9]+(?:\.[0-9]+)?',s):return s
 if ts[0].kind=='literal' and ts[0].text.startswith('"'):
  return quote(json.loads(ts[0].text))
 if kind=='named' and TYPES[value]['kind']=='enum':
  v=next(v for v in TYPES[value]['variants'] if s==value+'::'+v['name']);return value+'.'+v['vname']
 if kind=='array':
  if s.startswith('BIOME_LANGUAGES'):return 'biome_languages.clone()'
  if s.startswith('vec!['):b=2
  elif s.startswith('['):b=0
  else:raise ValueError(('array expr',owner,field,s))
  e=pairs(ts)[b]
  return '['+', '.join(expr(part,value) for part in split_top(ts[b+1:e]))+']'
 if kind=='named' and len(ts)>1 and ts[1].text=='{':
  e=pairs(ts)[1];fields={f['name']:f for f in TYPES[value]['fields']};parts=[]
  for part in split_top(ts[2:e]):
   if part[0].text=='..':continue
   fname=part[0].text;parts.append(ident(fname)+': '+expr(part[2:],fields[fname]['parsed'],value,fname))
  return value+'{'+', '.join(parts)+'}'
 raise ValueError(('expression',owner,field,s,t))
for name,d in TYPES.items():
 if d['kind']=='struct':
  for f in d['fields']:
   f['default']=expr(DEFAULTS[name][f['name']],f['parsed'],name,f['name']) if name in DEFAULTS else zero(f['parsed'])
POOL={}
def collect(t):
 POOL[helper(t)]=t
 if t[0] in ('array','map','option'):collect(t[1])
for d in TYPES.values():
 collect(('named',d['name']))
 if d['kind']=='struct':
  for f in d['fields']:collect(f['parsed'])
HEADER='// Native data translation from OpenIDEA '+UPSTREAM_COMMIT+'.\n// Generated by coresettings/generate_types.py; edit the pinned inputs or generator.\nmodule coresettings\n'
def generate():
 outputs={};groups={'types_d_ownership.v':[],'dependencies_d_ownership.v':[]}
 for name,d in TYPES.items():
  lines=groups['types_d_ownership.v' if name in selected else 'dependencies_d_ownership.v']
  lines += [f'// {d["file"]}:{d["line"]}',f'pub {d["kind"]} {name} {{']
  if d['kind']=='enum':
   for variant in d['variants']:lines.append('\t'+variant['vname'])
  else:
   lines.append('pub mut:')
   for f in d['fields']:
    t=f['parsed'];default=f['default'];init=' = '+default if default!=zero(t) or (t[0]=='named' and TYPES[t[1]]['kind']=='enum') else ''
    # Nested nonzero struct defaults are supplied by their declaration initializers.
    lines.append('\t'+f['vname']+' '+typename(t)+init)
  lines+=['}','']
 for name,lines in groups.items():outputs[name]=HEADER+('\nimport x.json2\n' if any('json2.' in l for l in lines) else '')+'\n'+'\n'.join(lines)
 option=[]
 for t in POOL.values():
  if t[0]!='option':continue
  inner=t[1];name=typename(t)
  option += [f'pub struct {name} {{','pub mut:',f'\tvalues []{typename(inner)}','}',f'pub fn some_{helper(inner)}(value {typename(inner)}) {name} {{',f'\treturn {name}{{values: [value]}}','}',f'pub fn (value &{name}) is_some() bool {{ return value.values.len > 0 }}','']
 outputs['options_d_ownership.v']=HEADER+'\nimport x.json2\n\n'+'\n'.join(option)
 defaults=[]
 for name,d in TYPES.items():
  if d['kind']=='struct':defaults += [f'pub fn default_{snake(name)}() {name} {{ return {name}{{}} }}','']
 outputs['defaults_d_ownership.v']=HEADER+'\n'+'\n'.join(defaults)
 codecs=[];clones=[]
 for name,t in sorted(POOL.items()):
  kind,value=t;vtype=typename(t)
  # Primitives have handwritten strict codecs.
  if kind=='primitive':continue
  codecs += [f'pub fn encode_{name}(value &{vtype}) json2.Any {{']
  clones += [f'pub fn clone_{name}(value &{vtype}) {vtype} {{']
  if kind=='named' and TYPES[value]['kind']=='enum':
   codecs += ['\treturn json2.Any(match *value {']+[f'\t\t.{x["vname"]} {{ {quote(x["wire"])} }}' for x in TYPES[value]['variants']]+['\t})']
   clones+=['\treturn *value']
  elif kind=='named':
   codecs += ['\tmut out := map[string]json2.Any{}'];clones += [f'\treturn {vtype}{{']
   for f in TYPES[value]['fields']:
    n=f['vname'];ft=f['parsed'];call=f'encode_{helper(ft)}(&value.{n})';skip=next((re.search(r'skip_serializing_if="([^"]+)"',a).group(1) for a in f['attrs'] if 'skip_serializing_if=' in a),None)
    line=f'j_insert(mut out, {quote(f["wire"])}, {call})'
    if skip:
     check=f'value.{n}.values.len > 0' if skip=='Option::is_none' else f'value.{n}.len > 0'
     codecs += [f'\tif {check} {{ {line} }}']
    else:codecs += ['\t'+line]
    clones += [f'\t\t{n}: clone_{helper(ft)}(&value.{n})']
   codecs += ['\treturn json2.Any(out)'];clones+=['\t}']
  elif kind=='option':
   codecs += [f'\tif value.values.len == 0 {{ return json2.Any(json2.Null{{}}) }}',f'\treturn encode_{helper(value)}(&value.values[0])']
   clones += [f'\tif value.values.len == 0 {{ return {vtype}{{}} }}',f'\treturn some_{helper(value)}(clone_{helper(value)}(&value.values[0]))']
  elif kind=='array':
   codecs+=['\tmut out := []json2.Any{}',f'\tfor item in value {{ out << encode_{helper(value)}(item) }}','\treturn json2.Any(out)']
   clones += [f'\tmut out := {vtype}{{}}',f'\tfor item in value {{ out << clone_{helper(value)}(item) }}','\treturn out.clone()']
  elif kind=='map':
   codecs += ['\tmut out := map[string]json2.Any{}',f'\tfor key, item in value {{ j_insert(mut out, key.clone(), encode_{helper(value)}(item)) }}','\treturn json2.Any(out)']
   clones += [f'\tmut out := {vtype}{{}}',f'\tfor key, item in value {{ out[key.clone()] = clone_{helper(value)}(item) }}','\treturn out.clone()']
  codecs+=['}','',f'pub fn decode_{name}(raw &json2.Any) !{vtype} {{'];clones+=['}','']
  if kind=='named' and TYPES[value]['kind']=='enum':
   codecs+=['\tif raw is string {','\t\treturn match raw {']+[f'\t\t\t{quote(x["wire"])} {{ {vtype}.{x["vname"]} }}' for x in TYPES[value]['variants']]+[f"\t\t\telse {{ return error('unknown {vtype} value') }}",'\t\t}','\t}',f"\treturn error('expected {vtype} string')"]
  elif kind=='named':
   d=TYPES[value];codecs += [f"\tif raw !is map[string]json2.Any {{ return error('expected {vtype} object') }}",f'\tmut out := {vtype}{{}}']
   required=[f for f in d['fields'] if not d['default_decode'] and not any('default' in a for a in f['attrs']) and f['parsed'][0]!='option']
   if required:codecs += ['\tmut seen := map[string]bool{}']
   codecs += ['\tfor key, item in raw {','\t\tmatch key {']
   for f in d['fields']:
    ft=f['parsed'];custom=next((re.search(r'deserialize_with="([^"]+)"',a).group(1) for a in f['attrs'] if 'deserialize_with=' in a),None)
    call=f'decode_{helper(ft)}(&item)'
    if custom=='theme_id':call='theme_id(&item)'
    elif custom=='agent_defaults':call='agent_defaults(&item)'
    elif custom=='labels':call='labels(&item)'
    elif custom and custom!='or_default':raise ValueError(custom)
    if custom in ('agent_defaults','labels'):pass
    elif custom=='or_default':call+=' or { '+zero(ft)+' }'
    else:call+=' or { return err }'
    codecs += [f'\t\t\t{quote(f["wire"])} {{',f'\t\t\t\tout.{f["vname"]} = {call}']
    if f in required:codecs += [f'\t\t\t\tseen[{quote(f["wire"])}] = true']
    codecs += ['\t\t\t}']
   codecs += ['\t\t\telse {}','\t\t}','\t}']
   for f in required:codecs += [f'\tif {quote(f["wire"])} !in seen {{ return error({quote("missing "+vtype+"."+f["wire"])}) }}']
   codecs += ['\treturn out']
  elif kind=='option':
   codecs += [f'\tif raw is json2.Null {{ return {vtype}{{}} }}',f'\tvalue := decode_{helper(value)}(raw) or {{ return err }}',f'\treturn some_{helper(value)}(value)']
  elif kind=='array':
   codecs += [f"\tif raw !is []json2.Any {{ return error('expected array') }}",f'\tmut out := {vtype}{{}}',f'\tfor item in raw {{ out << decode_{helper(value)}(&item) or {{ return err }} }}','\treturn out.clone()']
  elif kind=='map':
   codecs += [f"\tif raw !is map[string]json2.Any {{ return error('expected object') }}",f'\tmut out := {vtype}{{}}',f'\tfor key, item in raw {{ out[key.clone()] = decode_{helper(value)}(&item) or {{ return err }} }}','\treturn out.clone()']
  codecs+=['}','']
  if kind=='named' and TYPES[value]['kind']=='struct':
   codecs += [f'pub fn {snake(value)}_from_json(source string) !{value} {{', f'\tvalue := j_decode_typed(source, {quote(name)}) or {{ return err }}',f'\treturn decode_{name}(&value) or {{ return err }}','}',f'pub fn (value &{value}) to_json() string {{',f'\tencoded := encode_{name}(value)','\treturn j_encode(&encoded)','}','']
   clones += [f'pub fn (value &{value}) clone() {value} {{ return clone_{name}(value) }}','']

 route=['fn json_is_record(expected &string) bool {', '\tif *expected in [']
 route += ['\t\t'+quote(helper(('named',n)))+',' for n,d in TYPES.items() if d['kind']=='struct']
 route += ['\t] { return true }']
 for n,t in sorted(POOL.items()):
  if t[0]=='option':route += ['\tif *expected == '+quote(n)+' { kind := '+quote(helper(t[1]))+'; return json_is_record(&kind) }']
 route += ['\treturn false', '}', '', 'fn json_child_type(expected &string, key &string) string {', "\tif *expected == '@ignored' { return '@ignored' }", '\treturn match *expected {']
 for n,t in sorted(POOL.items()):
  kind,value=t
  if kind=='named' and TYPES[value]['kind']=='struct':
   route += ['\t\t'+quote(n)+' { match *key {']
   for f in TYPES[value]['fields']:
    custom=any('deserialize_with="'+c+'"' in a for c in ('or_default','agent_defaults','labels') for a in f['attrs'])
    route += ['\t\t\t'+quote(f['wire'])+' { '+quote('' if custom else helper(f['parsed']))+' }']
   route += ["\t\t\telse { '@ignored' }", '\t\t} }']
  elif kind=='map':route += ['\t\t'+quote(n)+' { '+quote(helper(value))+' }']
  elif kind=='option':route += ['\t\t'+quote(n)+' { kind := '+quote(helper(value))+'; json_child_type(&kind, key) }']
 route += ["\t\telse { '' }", '\t}', '}', '', 'fn json_array_type(expected &string) string {', "\tif *expected == '@ignored' { return '@ignored' }", '\treturn match *expected {']
 for n,t in sorted(POOL.items()):
  if t[0]=='array':route += ['\t\t'+quote(n)+' { '+quote(helper(t[1]))+' }']
  elif t[0]=='option':route += ['\t\t'+quote(n)+' { kind := '+quote(helper(t[1]))+'; json_array_type(&kind) }']
 route += ["\t\telse { '' }", '\t}', '}', '']
 outputs['json_routes_d_ownership.v']=HEADER+'\n'+'\n'.join(route)
 outputs['codec_d_ownership.v']=HEADER+'\nimport x.json2\n\n'+'\n'.join(codecs)
 outputs['clones_d_ownership.v']=HEADER+'\nimport x.json2\n\n'+'\n'.join(clones)
 manifest=[]
 for filename in sorted({TYPES[n]['file'] for n in reachable-selected}|{'ignored.rs'}):
  p=MODULE/'dependencies'/filename;data=p.read_bytes()
  manifest.append({'source':'crates/ide-core/src/'+filename,'snapshot':p.relative_to(ROOT).as_posix(),'sha256':hashlib.sha256(data).hexdigest(),'bytes':len(data),'supporting_types':[n for n in TYPES if TYPES[n]['file']==filename],'scope':'Required DTO/enum/default/serialization definitions only; runtime methods and tests in the snapshot remain outside this selected-file port.'})
 outputs['dependencies.json']=json.dumps({'upstream_commit':UPSTREAM_COMMIT,'dependencies':manifest},indent=2)+'\n'
 outputs['schema.json']=json.dumps({'types':TYPES,'selected':sorted(selected)},indent=2)+'\n'
 port=rust_inventory(SOURCE.read_text());outputs['source_comments.v']=comment_ledger({'module':'coresettings','source':'crates/ide-core/src/settings.rs',**port})
 return outputs

def main():
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 failed=False
 for name,text in generate().items():
  path=MODULE/name
  if args.check:
   if not path.exists():print(name+' missing');failed=True;continue
   # V source is committed in canonical vfmt form, so compare formatter output.
   if path.suffix=='.v':continue
   if path.read_text()!=text:print(name+' stale');failed=True
  else:path.write_text(text)
 print(f'Generated {len(selected)} selected and {len(reachable-selected)} supporting settings types; {sum(len(d.get("fields",[])) for d in TYPES.values())} fields.')
 return int(failed)
if __name__=='__main__':raise SystemExit(main())
