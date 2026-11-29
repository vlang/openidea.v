#!/usr/bin/env node
'use strict';

// Translate the pinned generated TypeScript binding surface. TypeScript is only
// a development-time parser; the generated application and runtime are native V.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const ts = require('typescript');
const { createTypeGenerator } = require('./type_codegen.cjs');

const root = path.resolve(__dirname, '..');
const sourcePath = path.join(root, 'reference', 'bindings.ts');
const source = fs.readFileSync(sourcePath, 'utf8');
const provenance = JSON.parse(fs.readFileSync(path.join(root, 'source.json'), 'utf8'));
if (crypto.createHash('sha256').update(source).digest('hex') !== provenance.sha256) {
  throw new Error('The pinned source snapshot does not match source.json');
}
const sf = ts.createSourceFile('bindings.ts', source, ts.ScriptTarget.Latest, true);
if (sf.parseDiagnostics.length) throw new Error('Source TypeScript does not parse');
const typegen = createTypeGenerator(ts, sf);
const keywords = new Set(('as asm assert atomic bool break chan const continue defer else enum f32 f64 false fn for go goto if import in int interface is isize lock map match module mut none or pub return rlock select shared sizeof spawn static string struct sumtype true type typeof u8 u16 u32 u64 union unsafe usize volatile voidptr __global').split(' '));

function snake(name) {
  return name.replace(/([A-Z]+)([A-Z][a-z])/g, '$1_$2')
    .replace(/([a-z0-9])([A-Z])/g, '$1_$2').replace(/[^a-zA-Z0-9_]/g, '_').toLowerCase();
}
function safeName(name) {
  const result = snake(name);
  return keywords.has(result) || ['client', 'wire_args', 'host_reply'].includes(result)
    ? result + '_value' : result;
}
function pascal(name) {
  return name.split(/[^A-Za-z0-9]+/).filter(Boolean).map(x => x[0].toUpperCase() + x.slice(1)).join('');
}
function quote(text) {
  return "'" + text.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$').replace(/\n/g, '\\n').replace(/\r/g, '\\r') + "'";
}
function commentsBefore(node) {
  return (ts.getLeadingCommentRanges(source, node.pos) || []).map(r => source.slice(r.pos, r.end))
    .map(c => c.split(/\r?\n/).map(line => '// ' + line).join('\n')).join('\n');
}

const header = `// Translated from l0ng-ai/openidea src/bindings.ts at ${provenance.commit}.\n// Modified for native V; regenerate with npm run generate. Do not hand-edit.\n// Copyright 2026 OpenIDEA contributors. Apache-2.0; see LICENSE and NOTICE.\n`;
const output = [header, 'module bindings\n', 'import json2\n'];
const commands = [];
const decl = sf.statements.find(statement => ts.isVariableStatement(statement) &&
  statement.declarationList.declarations.some(d => d.name.getText(sf) === 'commands'));
if (!decl) throw new Error('Missing commands object');
const object = decl.declarationList.declarations.find(d => d.name.getText(sf) === 'commands').initializer;
if (!ts.isObjectLiteralExpression(object)) throw new Error('Commands must be an object literal');

const ideError = typegen.names.get('IdeError');
output.push(`// typed_error preserves the three source outcomes: success, typed rejection,\n// and a propagated native error (returned by Host.invoke before this helper).\nfn typed_error[T](reply InvokeReply, decode fn (&json2.Any) !T) !CallResult[T] {\n\tif reply.rejected {\n\t\traw_error := clone_json(&reply.value)\n\t\tif decoded_error := ${ideError.decoderName}(&reply.value) {\n\t\t\treturn CallResult[T]{status: .error, error: decoded_error, raw_error: raw_error}\n\t\t}\n\t\treturn CallResult[T]{status: .error, raw_error: raw_error}\n\t}\n\tvalue := decode(&reply.value) or { return err }\n\treturn CallResult[T]{status: .ok, data: value}\n}\n`);

for (const property of object.properties) {
  if (!ts.isPropertyAssignment(property) || !ts.isArrowFunction(property.initializer)) {
    throw new Error('Unsupported command property: ' + property.getText(sf));
  }
  const name = property.name.getText(sf);
  const fn = property.initializer;
  const outer = fn.body;
  if (!ts.isCallExpression(outer)) throw new Error('Command body is not a call: ' + name);
  const typed = outer.expression.getText(sf) === 'typedError';
  const invoke = typed ? outer.arguments[0] : outer;
  if (!ts.isCallExpression(invoke) || invoke.expression.getText(sf) !== '__TAURI_INVOKE') {
    throw new Error('Unexpected transport: ' + name);
  }
  if (!ts.isStringLiteral(invoke.arguments[0])) throw new Error('Nonliteral wire command');
  const wire = invoke.arguments[0].text;
  const resultNode = outer.typeArguments?.[0];
  if (!resultNode) throw new Error('Missing result type: ' + name);
  if (typed && outer.typeArguments[1]?.getText(sf) !== 'IdeError') {
    throw new Error('Unsupported typed error: ' + name);
  }
  const declaredResult = typegen.type(resultNode, pascal(name) + 'Result');
  // TypeScript aliases are transparent. Canonicalize primitive aliases inside
  // V generic result envelopes to avoid duplicate incompatible specializations.
  const result = typed ? typegen.canonicalGeneric(declaredResult) : declaredResult;
  const parameters = fn.parameters.map(parameter => {
    const paramName = parameter.name.getText(sf);
    if (!ts.isIdentifier(parameter.name) || !parameter.type || parameter.questionToken || parameter.dotDotDotToken) {
      throw new Error('Unsupported parameter: ' + parameter.getText(sf));
    }
    return {node: parameter.type, name: paramName, v_name: safeName(paramName),
      descriptor: typegen.type(parameter.type, pascal(name) + pascal(paramName)),
      source_type: parameter.type.getText(sf)};
  });
  const expectedArgs = parameters.map(p => p.name);
  const actualArgs = invoke.arguments.length > 1 ? invoke.arguments[1].properties.map(p => {
    if (!ts.isShorthandPropertyAssignment(p)) throw new Error('Transformed wire parameter');
    return p.name.getText(sf);
  }) : [];
  if (JSON.stringify(expectedArgs) !== JSON.stringify(actualArgs)) throw new Error('Argument mismatch: ' + name);

  const comment = commentsBefore(property);
  if (comment) output.push(comment);
  output.push(`// Upstream command: ${name}; wire: ${wire}; ${typed ? 'typedError' : 'direct'} invocation.`);
  const returnType = typed ? `CallResult[${result.v}]` : result.v;
  output.push(`pub fn (mut client Commands) ${snake(name)}(${parameters.map(p => `${p.v_name} ${p.descriptor.v}`).join(', ')}) !${returnType} {`);
  output.push('\tmut wire_args := map[string]json2.Any{}');
  for (const parameter of parameters) {
    output.push(`\twire_args[${quote(parameter.name)}] = ${parameter.descriptor.encode(parameter.v_name)}`);
  }
  for (const parameter of parameters) {
    if (ts.isTypeReferenceNode(parameter.node) && parameter.node.typeName.getText(sf) === 'Channel') {
      const payload = typegen.type(parameter.node.typeArguments[0], pascal(name) + pascal(parameter.name) + 'Event');
      output.push(`\tclient.channels.register[${payload.v}](${parameter.v_name}, ${payload.decoderName})`);
    }
  }
  output.push(`\thost_reply := client.host.invoke(${quote(wire)}, wire_args)!`);
  if (typed) {
    output.push(`\treturn typed_error[${result.v}](host_reply, ${result.decoderName})`);
  } else {
    output.push('\tif host_reply.rejected {');
    output.push('\t\treturn RejectedValueError{value: host_reply.value}');
    output.push('\t}');
    output.push(`\treturn ${result.decode('host_reply.value')}`);
  }
  output.push('}\n');
  commands.push({name, v_name: snake(name), wire_name: wire, typed_error: typed,
    parameters: parameters.map(p => ({name:p.name, v_name:p.v_name, type:p.descriptor.v, source_type:p.source_type})),
    return_type: result.v, source_return_type: resultNode.getText(sf)});
}

const comments = [];
const scanner = ts.createScanner(ts.ScriptTarget.Latest, false, ts.LanguageVariant.Standard, source);
for (let token = scanner.scan(); token !== ts.SyntaxKind.EndOfFileToken; token = scanner.scan()) {
  if (token === ts.SyntaxKind.SingleLineCommentTrivia || token === ts.SyntaxKind.MultiLineCommentTrivia) {
    comments.push(scanner.getTokenText());
  }
}
const commentOutput = [header, 'module bindings\n',
  '// This documentary ledger preserves every upstream comment, including source',
  '// generation directives. V regeneration uses the command in the header above.',
  '// Line-comment quoting prevents source globs from opening nested V comments.',
  '// BEGIN UPSTREAM COMMENT AUDIT'];
comments.forEach((comment, i) => {
  commentOutput.push(`// @upstream-comment ${i + 1}`);
  commentOutput.push(...comment.split(/\r?\n/).map(line => '// ' + line));
});
commentOutput.push('// END UPSTREAM COMMENT AUDIT\n');

const generated = typegen.render();
// Preserve comment text while normalizing insignificant trailing whitespace.
const cleanLines = text => text.replace(/[\t ]+$/gm, '');
fs.writeFileSync(path.join(root, 'bindings', 'commands.v'), cleanLines(output.join('\n') + '\n'));
fs.writeFileSync(path.join(root, 'bindings', 'source_comments.v'), cleanLines(commentOutput.join('\n')));
fs.writeFileSync(path.join(root, 'bindings', 'types.v'), cleanLines(header + generated.types));
fs.writeFileSync(path.join(root, 'bindings', 'types_codec.v'), cleanLines(header + generated.codecs));
const types = sf.statements.filter(ts.isTypeAliasDeclaration).map(node => ({
  name: node.name.text,
  v_name: typegen.names.get(node.name.text).v
}));
const counts = {commands: commands.length, typed_commands: commands.filter(c => c.typed_error).length,
  direct_commands: commands.filter(c => !c.typed_error).length, types: types.length, comments: comments.length,
  channel_parameters: commands.flatMap(c => c.parameters).filter(p => p.source_type.startsWith('Channel<')).length};
fs.writeFileSync(path.join(root, 'translation.json'), JSON.stringify({source: provenance, counts, commands, types,
  comments: comments.length, generator: {typescript: ts.version, ...generated.stats}}, null, 2) + '\n');
console.log(JSON.stringify(counts));
