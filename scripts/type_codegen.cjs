/* Native V DTOs and lossless JSON codecs for the pinned Specta TypeScript source.
 * This deliberately rejects unknown syntax instead of silently weakening types.
 */
'use strict';

const reserved = new Set(('as asm assert atomic bool break chan const continue defer else enum false fn for go goto if import in int interface is lock map match module mut nil none or pub return rlock select shared sizeof spawn static string struct true type typeof u8 union unsafe voidptr __global __offsetof').split(' '));
const snake = s => s.replace(/([A-Z]+)([A-Z][a-z])/g, '$1_$2').replace(/([a-z0-9])([A-Z])/g, '$1_$2').replace(/[^a-zA-Z0-9_]+/g, '_').replace(/_+/g, '_').replace(/^_+|_+$/g, '').toLowerCase();
const pascal = s => s.split(/[^a-zA-Z0-9]+/).filter(Boolean).map(s => s[0].toUpperCase() + s.slice(1)).join('');
const ident = s => { const x = snake(s) || 'empty'; return reserved.has(x) || /^\d/.test(x) ? `field_${x}` : x; };
const quote = s => "'" + s.replace(/\\/g,'\\\\').replace(/'/g,"\\'").replace(/\$/g,'\\$').replace(/\r/g,'\\r').replace(/\n/g,'\\n').replace(/\t/g,'\\t') + "'";

function createTypeGenerator(ts, sf) {
  const defs = [], top = new Map(), cache = new Map(), names = new Set();
  let seq = 0;
  function newDesc(v, named = false) {
    const d = { id: ++seq, v, named, kind: 'pending' };
    d.encoderName = `encode_${snake(v).slice(0,180)}_${d.id}`;
    d.decoderName = `decode_${snake(v).slice(0,180)}_${d.id}`;
    d.encode = expr => `${d.encoderName}(&(${expr}))`;
    // Explicit error branches retain owned string/array/map results in the
    // pinned V checker; postfix `!` currently loses that ownership information.
    d.decode = expr => `${d.decoderName}(&(${expr})) or { return err }`;
    defs.push(d);
    return d;
  }
  function fresh(hint) {
    let base = pascal(hint) || 'AnonymousValue';
    if (/^\d/.test(base)) base = 'Value' + base;
    let x = base, n = 2;
    while (names.has(x)) x = base + n++;
    names.add(x);
    return x;
  }
  const aliases = sf.statements.filter(ts.isTypeAliasDeclaration);
  for (const n of aliases) {
    const v = fresh(n.name.text);
    const d = newDesc(v, true);
    d.node = n.type;
    d.decl = n;
    top.set(n.name.text, d);
  }
  function primitive(kind, v) {
    const key = 'primitive:' + kind;
    if (cache.has(key)) return cache.get(key);
    const d = newDesc(v); d.kind = kind; cache.set(key, d); return d;
  }
  // TypeScript aliases are transparent. Canonicalizing their scalar payloads
  // before generic specialization also avoids distinct C structs for V aliases
  // such as Nullable[IpcPath] and Nullable[string]. Named DTOs remain named.
  function canonicalGeneric(d) {
    const scalar={string:'string',number:'f64',boolean:'bool',json:'json2.Any',null:'json2.Null'};
    if(scalar[d.kind])return primitive(d.kind,scalar[d.kind]);
    if(d.kind==='pending' && d.node) {
      const n=unwrap(d.node);
      const kinds={ [ts.SyntaxKind.StringKeyword]:'string',[ts.SyntaxKind.NumberKeyword]:'number',[ts.SyntaxKind.BooleanKeyword]:'boolean',[ts.SyntaxKind.UnknownKeyword]:'json',[ts.SyntaxKind.AnyKeyword]:'json',[ts.SyntaxKind.VoidKeyword]:'null' };
      if(kinds[n.kind])return primitive(kinds[n.kind],scalar[kinds[n.kind]]);
      if(ts.isTypeReferenceNode(n)&&!n.typeArguments?.length){const ref=top.get(n.typeName.getText(sf));if(ref)return canonicalGeneric(ref);}
    }
    if(d.kind==='alias')return canonicalGeneric(d.inner);
    if(['array','map','nullable','optional','channel'].includes(d.kind)){
      const inner=canonicalGeneric(d.inner);
      const v={array:`[]${inner.v}`,map:`map[string]${inner.v}`,nullable:`Nullable[${inner.v}]`,optional:`Optional[${inner.v}]`,channel:`Channel[${inner.v}]`}[d.kind];
      if(inner!==d.inner || (d.named && !d.boxed))return composite(d.kind,inner,v);
    }
    return d;
  }
  function composite(kind, inner, v, extra = {}) {
    if(['nullable','optional','channel'].includes(kind)){
      inner=canonicalGeneric(inner);
      v={nullable:`Nullable[${inner.v}]`,optional:`Optional[${inner.v}]`,channel:`Channel[${inner.v}]`}[kind];
    }
    const key = kind + ':' + inner.id;
    if (cache.has(key)) return cache.get(key);
    const boxed=kind==='nullable'||kind==='optional';
    if(boxed){
      const label=x=>x.kind==='array'?'Array'+label(x.inner):x.kind==='map'?'Map'+label(x.inner):pascal(x.v);
      v=fresh((kind==='nullable'?'Nullable':'Optional')+label(inner));
    }
    const d = newDesc(v,boxed); Object.assign(d, { kind, inner, boxed }, extra); cache.set(key, d); return d;
  }
  function unwrap(n) { while (ts.isParenthesizedTypeNode(n)) n = n.type; return n; }
  function isNull(n) { n = unwrap(n); return ts.isLiteralTypeNode(n) && n.literal.kind === ts.SyntaxKind.NullKeyword; }
  function signature(n) {
    n = unwrap(n);
    if (ts.isUnionTypeNode(n)) return 'union:' + n.types.map(signature).join('|');
    if (ts.isTypeReferenceNode(n)) return 'ref:' + n.typeName.getText(sf) + '<' + (n.typeArguments || []).map(signature).join(',') + '>';
    if (ts.isLiteralTypeNode(n)) return 'literal:' + n.literal.getText(sf);
    if (ts.isArrayTypeNode(n)) return 'array:' + signature(n.elementType);
    return n.getText(sf).replace(/\/\*[\s\S]*?\*\//g, '').replace(/\s/g, '');
  }
  function comments(n) {
    if (!n) return '';
    return (ts.getLeadingCommentRanges(sf.text, n.pos) || []).map(r => sf.text.slice(r.pos, r.end).split('\n').map(line=>'// '+line).join('\n')).join('\n');
  }
  function objectMembers(n) {
    n = unwrap(n);
    if (ts.isTypeLiteralNode(n)) return [...n.members];
    if (ts.isIntersectionTypeNode(n)) return n.types.flatMap(objectMembers);
    if (ts.isTypeReferenceNode(n)) {
      const target=top.get(n.typeName.getText(sf));
      if(target)return objectMembers(target.node);
    }
    throw new Error(`Unsupported intersection member ${ts.SyntaxKind[n.kind]}: ${n.getText(sf)}`);
  }
  function fill(d, n, hint) {
    n = unwrap(n);
    if (ts.isTypeReferenceNode(n)) {
      const ref = n.typeName.getText(sf);
      if (ref === 'Channel' && n.typeArguments?.length === 1) {
        const inner = type(n.typeArguments[0], hint + 'Message');
        Object.assign(d, {kind:'channel',inner});
        if (!d.named) d.v = `Channel[${inner.v}]`;
      } else {
        if (n.typeArguments?.length) throw new Error(`Unsupported type reference ${n.getText(sf)}`);
        const target = top.get(ref);
        if (!target) throw new Error(`Unresolved type ${ref}`);
        Object.assign(d,{kind:'alias',inner:target});
        if (!d.named) throw new Error('Internal anonymous reference should be returned directly');
      }
    } else if (ts.isTypeLiteralNode(n) || ts.isIntersectionTypeNode(n)) {
      d.kind = 'object'; d.fields = []; d.forbidden = [];
      for (const p of objectMembers(n)) {
        if (!ts.isPropertySignature(p) || !p.type || !p.name) throw new Error(`Unsupported object member ${p.getText(sf)}`);
        const wire = p.name.text;
        if (p.type.kind === ts.SyntaxKind.NeverKeyword) { d.forbidden.push(wire); continue; }
        let child = type(p.type, hint + pascal(wire));
        const optional = Boolean(p.questionToken);
        if (optional) child = composite('optional',child,`Optional[${child.v}]`);
        const prior = d.fields.find(x=>x.wire===wire);
        if (prior) throw new Error(`Duplicate intersection field ${hint}.${wire}`);
        d.fields.push({wire,v:ident(wire),d:child,optional,comment:comments(p)});
      }
      const fs = new Set(); for (const f of d.fields) { if(fs.has(f.v)) throw new Error(`V field collision ${d.v}.${f.v}`);fs.add(f.v); }
    } else if (ts.isUnionTypeNode(n)) {
      let nodes = [...new Map(n.types.flatMap(t=>ts.isUnionTypeNode(unwrap(t))?unwrap(t).types:[t]).map(t=>[signature(t),t])).values()];
      if (nodes.some(isNull)) {
        nodes = nodes.filter(t=>!isNull(t));
        let inner;
        if (nodes.length===1) inner=type(nodes[0],hint+'Value');
        else {
          const fake=ts.factory.createUnionTypeNode(nodes);
          fake.pos=n.pos;fake.end=n.end;
          inner=type(fake,hint+'Value');
        }
        inner=canonicalGeneric(inner);
        Object.assign(d,{kind:'nullable',inner});
        if(!d.named)d.v=`Nullable[${inner.v}]`;
      } else if (nodes.every(t=>ts.isLiteralTypeNode(unwrap(t)) && ts.isStringLiteral(unwrap(t).literal))) {
        d.kind='enum';d.values=nodes.map(t=>unwrap(t).literal.text);d.members=d.values.map(ident);
        if(new Set(d.members).size!==d.members.length)d.members=d.values.map((_,i)=>`value_${i}`);
      } else if (nodes.length===1) {
        Object.assign(d,{kind:'alias',inner:type(nodes[0],hint+'Value')});
      } else {
        // TypeScript string subsumes string literal alternatives.
        if(nodes.some(t=>unwrap(t).kind===ts.SyntaxKind.StringKeyword))nodes=nodes.filter(t=>!(ts.isLiteralTypeNode(unwrap(t))&&ts.isStringLiteral(unwrap(t).literal)));
        d.kind='sum';d.variants=[];
        for(let i=0;i<nodes.length;i++) {
          const item=unwrap(nodes[i]);
          let tag='Variant'+(i+1);
          if(ts.isTypeLiteralNode(item)||ts.isIntersectionTypeNode(item)) {
            const ps=objectMembers(item);
            const discriminator=ps.find(p=>ts.isPropertySignature(p)&&['kind','type','status'].includes(p.name.text)&&p.type&&ts.isLiteralTypeNode(p.type)&&ts.isStringLiteral(p.type.literal));
            if(discriminator)tag=pascal(discriminator.type.literal.text)||tag;
          }
          const child=type(item,hint+tag);
          if(!d.variants.some(x=>x.v===child.v))d.variants.push(child);
        }
        if(d.variants.length===1){d.kind='alias';d.inner=d.variants[0];delete d.variants;}
      }
    } else if (ts.isArrayTypeNode(n)) {
      const inner=type(n.elementType,hint+'Item');Object.assign(d,{kind:'array',inner});if(!d.named)d.v=`[]${inner.v}`;
    } else if (ts.isMappedTypeNode(n)) {
      if(n.typeParameter.constraint.kind!==ts.SyntaxKind.StringKeyword||!n.type)throw new Error(`Unsupported map ${n.getText(sf)}`);
      const inner=type(n.type,hint+'Value');Object.assign(d,{kind:'map',inner});if(!d.named)d.v=`map[string]${inner.v}`;
    } else if(ts.isTupleTypeNode(n)) {
      d.kind='tuple';d.items=n.elements.map((x,i)=>type(x,hint+'Item'+i));
    } else if(ts.isLiteralTypeNode(n)) {
      if(n.literal.kind===ts.SyntaxKind.NullKeyword)d.kind='null';
      else if(ts.isStringLiteral(n.literal)){d.kind='enum';d.values=[n.literal.text];d.members=[ident(n.literal.text)];}
      else throw new Error(`Unsupported literal ${n.getText(sf)}`);
    } else {
      const kinds={ [ts.SyntaxKind.StringKeyword]:'string',[ts.SyntaxKind.NumberKeyword]:'number',[ts.SyntaxKind.BooleanKeyword]:'boolean',[ts.SyntaxKind.UnknownKeyword]:'json',[ts.SyntaxKind.AnyKeyword]:'json',[ts.SyntaxKind.VoidKeyword]:'null' };
      const kind=kinds[n.kind];if(!kind)throw new Error(`Unsupported syntax ${ts.SyntaxKind[n.kind]} ${n.getText(sf)}`);d.kind=kind;
    }
    return d;
  }
  function type(n,hint='AnonymousValue') {
    n=unwrap(n);
    if(ts.isTypeReferenceNode(n)&&!n.typeArguments?.length){const d=top.get(n.typeName.getText(sf));if(!d)throw new Error(`Unknown type ${n.typeName.getText(sf)}`);return d;}
    const prim={ [ts.SyntaxKind.StringKeyword]:['string','string'],[ts.SyntaxKind.NumberKeyword]:['number','f64'],[ts.SyntaxKind.BooleanKeyword]:['boolean','bool'],[ts.SyntaxKind.UnknownKeyword]:['json','json2.Any'],[ts.SyntaxKind.AnyKeyword]:['json','json2.Any'],[ts.SyntaxKind.VoidKeyword]:['null','json2.Null'] };
    if(prim[n.kind])return primitive(...prim[n.kind]);
    if(isNull(n))return primitive('null','json2.Null');
    // Intern anonymous containers and literal enums, preserving contextual record names.
    if(ts.isArrayTypeNode(n)){const inner=type(n.elementType,hint+'Item');return composite('array',inner,`[]${inner.v}`);}
    if(ts.isMappedTypeNode(n)){if(n.typeParameter.constraint.kind!==ts.SyntaxKind.StringKeyword)throw new Error('Non-string map');const inner=type(n.type,hint+'Value');return composite('map',inner,`map[string]${inner.v}`);}
    if(ts.isTypeReferenceNode(n)&&n.typeName.getText(sf)==='Channel'){const inner=type(n.typeArguments[0],hint+'Message');return composite('channel',inner,`Channel[${inner.v}]`);}
    if(ts.isUnionTypeNode(n)) {
      const nodes=[...new Map(n.types.map(t=>[signature(t),t])).values()];
      if(nodes.some(isNull)){
        const rest=nodes.filter(t=>!isNull(t));
        if(rest.length===1){const inner=type(rest[0],hint+'Value');return composite('nullable',inner,`Nullable[${inner.v}]`);}
      }
    }
    const key=(ts.isLiteralTypeNode(n)?'literal:':'')+signature(n);
    if(ts.isLiteralTypeNode(n)&&cache.has(key))return cache.get(key);
    const d=newDesc(fresh(hint),true);d.node=n;fill(d,n,hint);
    if(ts.isLiteralTypeNode(n))cache.set(key,d);
    return d;
  }
  for(const d of [...defs]) if(d.kind==='pending') fill(d,d.node,d.v);

  function def(d) {
    if(!d.named)return '';
    const lines=[];if(d.decl&&comments(d.decl))lines.push(comments(d.decl));
    if(d.kind==='object'){
      lines.push(`pub struct ${d.v} {`,'pub:');
      for(const f of d.fields){if(f.comment)lines.push(f.comment);lines.push(`\t${f.v} ${f.d.v}`);}
      lines.push('}');
    } else if(d.kind==='nullable'||d.kind==='optional'){
      const flag=d.kind==='nullable'?'is_null':'is_set';
      lines.push(`// ${d.kind==='nullable'?'Null or one owned payload':'Absent or one owned payload'}; a set box contains exactly one value.`,
        `pub struct ${d.v} {`,'pub:',`\t${flag} bool${d.kind==='nullable'?' = true':''}`,`\tvalue []${d.inner.v}`,'}',
        `\npub fn make_${snake(d.v)}(value ${d.inner.v}) ${d.v} {`,
        `\treturn ${d.v}{${flag}: ${d.kind==='nullable'?'false':'true'}, value: [value]}`,'}');
    } else if(d.kind==='tuple'){
      lines.push(`// Fixed-length heterogeneous JSON tuple (${d.items.length} elements).`,`pub struct ${d.v} {`,'pub:');
      d.items.forEach((x,i)=>lines.push(`\titem${i} ${x.v}`));lines.push('}');
    } else if(d.kind==='enum'){
      lines.push(`pub enum ${d.v} {`);d.members.forEach(m=>lines.push(`\t${m}`));lines.push('}');
    } else if(d.kind==='sum'){
      lines.push(`pub type ${d.v} = ${d.variants.map(x=>x.v).join(' | ')}`);
    } else {
      const base={string:'string',number:'f64',boolean:'bool',json:'json2.Any',null:'json2.Null'}[d.kind]||({alias:()=>d.inner.v,array:()=>`[]${d.inner.v}`,map:()=>`map[string]${d.inner.v}`,nullable:()=>`Nullable[${d.inner.v}]`,optional:()=>`Optional[${d.inner.v}]`,channel:()=>`Channel[${d.inner.v}]`}[d.kind]?.());
      if(!base)throw new Error('No definition '+d.kind);lines.push(`pub type ${d.v} = ${base}`);
    }
    return lines.join('\n');
  }
  function cast(d,expr){return d.named?`${d.v}(${expr})`:expr;}
  function encBody(d) {
    const child=(x,e)=>`${x.encoderName}(${e})`;
    switch(d.kind){
      case 'string':return `return json2.Any(value.clone())`;
      case 'number':return `return json2.Any(f64(*value))`;
      case 'boolean':return `return json2.Any(bool(*value))`;
      case 'null':return 'return json2.Any(json2.Null{})';
      case 'json':return 'return clone_json(value)';
      case 'enum':return `return json2.Any(match *value {\n${d.members.map((m,i)=>`\t.${m} { ${quote(d.values[i])} }`).join('\n')}\n})`;
      case 'alias':return `base := ${d.inner.v}(*value)\nreturn ${child(d.inner,'&base')}`;
      case 'nullable':return `if value.is_null { return json2.Any(json2.Null{}) }\nassert value.value.len == 1, 'non-null value must hold one owned payload'\nreturn ${child(d.inner,'&value.value[0]')}`;
      case 'optional':return `if !value.is_set { return json2.Any(json2.Null{}) }\nassert value.value.len == 1, 'present value must hold one owned payload'\nreturn ${child(d.inner,'&value.value[0]')}`;
      case 'channel':return "return json2.Any('__CHANNEL__:${value.id}')";
      case 'array':return `mut out := []json2.Any{cap: value.len}\nfor item in value { out << ${child(d.inner,'item')} }\nreturn json2.Any(out)`;
      case 'map':return `mut out := map[string]json2.Any{}\nfor key, item in value { out[key.clone()] = ${child(d.inner,'item')} }\nreturn json2.Any(out)`;
      case 'tuple':return `return json2.Any([${d.items.map((x,i)=>child(x,`&value.item${i}`)).join(', ')}])`;
      case 'object':return `mut out := map[string]json2.Any{}\n${d.fields.map(f=>f.optional?`if value.${f.v}.is_set {\n assert value.${f.v}.value.len == 1, 'present value must hold one owned payload'\n out[${quote(f.wire)}] = ${child(f.d.inner,`&value.${f.v}.value[0]`)}\n}`:`out[${quote(f.wire)}] = ${child(f.d,`&value.${f.v}`)}`).join('\n')}\nreturn json2.Any(out)`;
      case 'sum':return `match value {\n${d.variants.map(x=>`\t${x.v} { return ${child(x,'&value')} }`).join('\n')}\n}`;
      default:throw new Error('No encoder '+d.kind);
    }
  }
  function decBody(d) {
    const child=(x,e)=>`${x.decoderName}(${e}) or { return err }`;
    const result=expr=>`return ${cast(d,expr)}`;
    switch(d.kind){
      case 'string':return result('require_string(raw) or { return err }');
      case 'number':return result('require_number(raw) or { return err }');
      case 'boolean':return result('require_boolean(raw) or { return err }');
      case 'null':return `if raw !is json2.Null { return error('expected null') }\n${result('json2.Null{}')}`;
      case 'json':return result('clone_json(raw)');
      case 'enum':return `text := require_string(raw) or { return err }\nreturn match text {\n${d.values.map((s,i)=>`\t${quote(s)} { ${d.v}.${d.members[i]} }`).join('\n')}\n\telse { return error('invalid ${d.v}: \${text}') }\n}`;
      case 'alias':return result(child(d.inner,'raw'));
      case 'nullable':return `if raw is json2.Null { return ${d.v}{is_null: true} }\nreturn ${d.v}{is_null: false, value: [${child(d.inner,'raw')}]}`;
      case 'optional':return `return ${d.v}{is_set: true, value: [${child(d.inner,'raw')}]}`;
      case 'channel':return `text := require_string(raw) or { return err }\nif !text.starts_with('__CHANNEL__:') { return error('invalid channel token') }\nreturn ${d.v}{id: text.all_after('__CHANNEL__:').u64()}`;
      case 'array':return `if raw !is []json2.Any { return error('expected array') }\nmut out := []${d.inner.v}{cap: raw.len}\nfor i in 0 .. raw.len {\n decoded := ${child(d.inner,'&raw[i]')}\n out << decoded\n}\n${result('out')}`;
      case 'map':return `if raw !is map[string]json2.Any { return error('expected object') }\nmut out := map[string]${d.inner.v}{}\nfor key, item in raw {\n decoded := ${child(d.inner,'item')}\n insert_map_value_${d.id}(mut out, key.clone(), decoded)\n}\n${result('out')}`;
      case 'tuple':return `if raw !is []json2.Any { return error('expected tuple') }\nif raw.len != ${d.items.length} { return error('expected ${d.items.length}-element tuple') }\nreturn ${d.v}{\n${d.items.map((x,i)=>`\titem${i}: ${child(x,`&raw[${i}]`)}`).join('\n')}\n}`;
      case 'object':{
        const out=[`if raw !is map[string]json2.Any { return error('expected ${d.v} object') }`];
        for(const f of d.forbidden)out.push(`if ${quote(f)} in raw { return error(${quote('forbidden property '+d.v+'.'+f)}) }`);
        for(const f of d.fields){
          if(f.optional){
            out.push(`mut field_${f.v} := ${f.d.v}{}`);
            out.push(`if item := lookup_json_field(&raw, ${quote(f.wire)}) { field_${f.v} = ${f.d.v}{is_set: true, value: [${child(f.d.inner,'&item')}] } }`);
          } else {
            out.push(`raw_${f.v} := lookup_json_field(&raw, ${quote(f.wire)}) or { return error(${quote('missing property '+d.v+'.'+f.wire)}) }`);
            out.push(`field_${f.v} := ${child(f.d,'&raw_'+f.v)}`);
          }
        }
        out.push(`return ${d.v}{`,...d.fields.map(f=>`\t${f.v}: field_${f.v}`),'}');return out.join('\n');
      }
      // Each single-attempt loop preserves ownership through an explicit `or`.
      // Keep only the winning index across scopes: the pinned checker rejects
      // an optional owning accumulator moved out after early-returning loops.
      // Only a non-exact fallback winner needs one additional, pure decode.
      case 'sum':return `// Overlapping Serialize/Deserialize shapes must retain the most input fields.\nmut best_variant := -1\nmut best_score := -1\n`+d.variants.map((x,i)=>`for {\n decoded := ${x.decoderName}(raw) or { break }\n encoded := ${x.encoderName}(&decoded)\n if wire_equal(raw, &encoded) { return ${d.v}(decoded) }\n score := retained_json_score(raw, &encoded)\n if score > best_score { best_score = score; best_variant = ${i} }\n break\n}`).join('\n')+`\nmatch best_variant {\n`+d.variants.map((x,i)=>` ${i} { return ${d.v}(${child(x,'raw')}) }`).join('\n')+`\n else { return error('value does not match any ${d.v} variant') }\n}`;
      default:throw new Error('No decoder '+d.kind);
    }
  }
  const runtime = `// Codec helpers borrow input trees and return independent owned storage.
// Explicit error branches preserve ownership across fallible payload extraction.
fn require_string(raw &json2.Any) !string {
 if raw is string { return raw.clone() }
 return error('expected string')
}
fn require_boolean(raw &json2.Any) !bool {
 if raw is bool { return raw }
 return error('expected boolean')
}
fn require_number(raw &json2.Any) !f64 {
 match raw {
  f64 { return raw }
  f32 { return f64(raw) }
  i64 { return f64(raw) }
  int { return f64(raw) }
  i32 { return f64(raw) }
  i16 { return f64(raw) }
  i8 { return f64(raw) }
  u64 { return f64(raw) }
  u32 { return f64(raw) }
  u16 { return f64(raw) }
  u8 { return f64(raw) }
  else { return error('expected number') }
 }
}
pub fn clone_json(raw &json2.Any) json2.Any {
 match raw {
  string { return json2.Any(raw.clone()) }
  []json2.Any {
   mut out := []json2.Any{cap: raw.len}
   for i in 0 .. raw.len { out << clone_json(&raw[i]) }
   return json2.Any(out)
  }
  map[string]json2.Any {
   mut out := map[string]json2.Any{}
   for key, item in raw { out[key.clone()] = clone_json(item) }
   return json2.Any(out)
  }
  else { return *raw }
 }
}
// An owning map-index temporary would move the payload out of a borrowed map
// under -ownership. Borrowed iteration plus an explicit clone keeps callers'
// JSON trees reusable after both successful and unsuccessful decode attempts.
fn lookup_json_field(object &map[string]json2.Any, key string) !json2.Any {
 for name, item in object {
  if name == key { return clone_json(item) }
 }
 return error('property not found: \${key}')
}
// Count recursively retained wire fields. A successful decoder can still match
// a less specific union alternative; prefer the alternative that loses no data.
fn retained_json_score(raw &json2.Any, encoded &json2.Any) int {
 if raw is map[string]json2.Any {
  if encoded !is map[string]json2.Any { return 0 }
  mut score := 1
  for key, item in raw {
   if other := lookup_json_field(&encoded, key) { score += 1 + retained_json_score(item, &other) }
  }
  return score
 }
 if raw is []json2.Any {
  if encoded !is []json2.Any { return 0 }
  mut score := 1
  for i in 0 .. raw.len {
   if i < encoded.len { score += retained_json_score(&raw[i], &encoded[i]) }
  }
  return score
 }
 return if wire_equal(raw, encoded) { 1 } else { 0 }
}
// Object property order is irrelevant; TypeScript numbers compare as f64.
fn wire_equal(raw &json2.Any, encoded &json2.Any) bool {
 if raw is map[string]json2.Any {
  if encoded !is map[string]json2.Any { return false }
  if raw.len != encoded.len { return false }
  for key, item in raw {
   other := lookup_json_field(&encoded, key) or { return false }
   if !wire_equal(item, &other) { return false }
  }
  return true
 }
 if raw is []json2.Any {
  if encoded !is []json2.Any { return false }
  if raw.len != encoded.len { return false }
  for i in 0 .. raw.len { if !wire_equal(&raw[i], &encoded[i]) { return false } }
  return true
 }
 if raw is string {
  if encoded is string { return raw == encoded }
  return false
 }
 if raw is bool {
  if encoded is bool { return raw == encoded }
  return false
 }
 if raw is json2.Null { return encoded is json2.Null }
 if left := require_number(raw) {
  if right := require_number(encoded) { return left == right }
 }
 return false
}
`;
  function render(){
    const header='// Translated from OpenIDEA src/bindings.ts; regenerate with scripts/generate_bindings.cjs.\n// Modified from the original TypeScript: native V types and owned JSON codecs.\nmodule bindings\n\nimport json2\n\n';
    const types=header+defs.map(def).filter(Boolean).join('\n\n')+'\n';
    // Concrete helpers borrow the destination map and consume its new key and
    // value. This avoids nested dynamic-map return bookkeeping in the pinned
    // checker without extra copies or generic alias specialization problems.
    const insertionHelper=d=>d.kind==='map'?`// Borrow the destination and transfer the new key/value exactly once.\nfn insert_map_value_${d.id}(mut destination map[string]${d.inner.v}, key string, value ${d.inner.v}) {\n\tdestination[key] = value\n}\n\n`:'';
    const codecs=header+runtime+'\n'+defs.map(d=>insertionHelper(d)+`pub fn ${d.encoderName}(value &${d.v}) json2.Any {\n${encBody(d).split('\n').map(x=>'\t'+x).join('\n')}\n}\n\npub fn ${d.decoderName}(raw &json2.Any) !${d.v} {\n${decBody(d).split('\n').map(x=>'\t'+x).join('\n')}\n}`).join('\n\n')+'\n';
    return {types,codecs,stats:{exported_types:aliases.length,native_types:defs.filter(x=>x.named).length,codec_pairs:defs.length},descriptors:defs};
  }
  return {type,render,names:top,types:defs,snake,ident,quote,canonicalGeneric};
}
module.exports={createTypeGenerator,snake,pascal,ident,quote};
