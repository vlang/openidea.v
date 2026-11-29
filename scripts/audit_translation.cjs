#!/usr/bin/env node
'use strict';

// This auditor deliberately reads TypeScript's AST independently of the
// translation generator. It checks coverage and the native/wire boundary;
// executable behavior is checked by the V tests.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
let ts;
try {
  ts = require('typescript');
} catch {
  console.error('Install the pinned development dependency with npm install, or set NODE_PATH to a TypeScript 5.9.3 installation.');
  process.exit(1);
}

const argv = process.argv.slice(2);
let root = path.resolve(__dirname, '..');
if (argv.length) {
  if (argv.length !== 2 || argv[0] !== '--root') {
    console.error('Usage: node scripts/audit_translation.cjs [--root repository]');
    process.exit(1);
  }
  root = path.resolve(argv[1]);
}
const failures = [];
function check(condition, message) {
  if (!condition) failures.push(message);
}
function requireCondition(condition, message) {
  if (!condition) throw new Error(message);
}
function read(relative) {
  return fs.readFileSync(path.join(root, relative), 'utf8');
}
function generatedPath(name) {
  const choices = [`bindings/${name}`, name];
  const found = choices.filter(relative => fs.existsSync(path.join(root, relative)));
  requireCondition(found.length === 1, `Expected exactly one generated ${name}, found ${found.length}`);
  return found[0];
}
function tsTokens(source) {
  const scanner = ts.createScanner(ts.ScriptTarget.Latest, true, ts.LanguageVariant.Standard, source);
  const result = [];
  for (let kind = scanner.scan(); kind !== ts.SyntaxKind.EndOfFileToken; kind = scanner.scan()) {
    result.push([kind, scanner.getTokenText()]);
  }
  return JSON.stringify(result);
}
function sourceComments(source) {
  const scanner = ts.createScanner(ts.ScriptTarget.Latest, false, ts.LanguageVariant.Standard, source);
  const result = [];
  for (let kind = scanner.scan(); kind !== ts.SyntaxKind.EndOfFileToken; kind = scanner.scan()) {
    if (kind === ts.SyntaxKind.SingleLineCommentTrivia || kind === ts.SyntaxKind.MultiLineCommentTrivia) {
      result.push(scanner.getTokenText());
    }
  }
  return result;
}
function normalizeComment(source) {
  let text = source;
  if (text.startsWith('//')) text = text.slice(2);
  else if (text.startsWith('/*')) text = text.replace(/^\/\*\*?/, '').replace(/\*\/$/, '');
  return text.split(/\r?\n/).map(line => line.replace(/^\s*\* ?/, '').trim()).join(' ').replace(/\s+/g, ' ').trim();
}
function counts(values) {
  const result = new Map();
  for (const value of values) result.set(value, (result.get(value) || 0) + 1);
  return result;
}
function compareInventory(actual, expected, label) {
  const got = counts(actual);
  const want = counts(expected);
  for (const [value, count] of want) check(got.get(value) === count, `${label}: expected ${count} occurrence(s) of ${value}, got ${got.get(value) || 0}`);
  for (const value of got.keys()) check(want.has(value), `${label}: unexpected ${value}`);
}

// V comments and strings are tokenized so words in documentation cannot make
// a missing declaration or an incorrect command invocation appear to pass.
function vTokens(source) {
  const result = [];
  let i = 0;
  while (i < source.length) {
    if (/\s/.test(source[i])) { i++; continue; }
    if (source.startsWith('//', i)) {
      const end = source.indexOf('\n', i);
      i = end < 0 ? source.length : end;
      continue;
    }
    if (source.startsWith('/*', i)) {
      let depth = 1;
      i += 2;
      while (i < source.length && depth) {
        if (source.startsWith('/*', i)) { depth++; i += 2; }
        else if (source.startsWith('*/', i)) { depth--; i += 2; }
        else i++;
      }
      requireCondition(depth === 0, 'Unterminated V block comment');
      continue;
    }
    if (source[i] === "'" || source[i] === '"' || source[i] === '`') {
      const quote = source[i];
      const start = i++;
      let value = '';
      let closed = false;
      while (i < source.length) {
        const c = source[i++];
        if (c === quote) { closed = true; break; }
        if (c === '\\') {
          requireCondition(i < source.length, 'Unterminated V string escape');
          const escaped = source[i++];
          value += ({ n: '\n', r: '\r', t: '\t' })[escaped] ?? escaped;
        } else value += c;
      }
      requireCondition(closed, `Unterminated V string at offset ${start}`);
      result.push({ text: source.slice(start, i), value, string: true });
      continue;
    }
    const match = /^(?:[A-Za-z_][A-Za-z_0-9]*|[0-9]+|:=|==|!=|<=|>=|&&|\|\||.)/.exec(source.slice(i));
    requireCondition(match, `Cannot tokenize V source at offset ${i}`);
    result.push({ text: match[0], string: false });
    i += match[0].length;
  }
  return result;
}
function endOfPair(tokens, start) {
  const pairs = { '(': ')', '[': ']', '{': '}' };
  const end = pairs[tokens[start]?.text];
  requireCondition(end, `Expected bracket at token ${start}`);
  const stack = [end];
  for (let i = start + 1; i < tokens.length; i++) {
    const token = tokens[i];
    if (token.string) continue;
    if (pairs[token.text]) stack.push(pairs[token.text]);
    else if (token.text === stack[stack.length - 1]) {
      stack.pop();
      if (!stack.length) return i;
    }
  }
  throw new Error(`Unbalanced V bracket at token ${start}`);
}
function tokenText(tokens) {
  return tokens.map(token => token.string ? JSON.stringify(token.value) : token.text).join(' ');
}
function splitVParameters(tokens) {
  const result = [];
  let start = 0;
  for (let i = 0; i < tokens.length; i++) {
    if (!tokens[i].string && ['(', '[', '{'].includes(tokens[i].text)) i = endOfPair(tokens, i);
    else if (tokens[i].text === ',') { result.push(tokens.slice(start, i)); start = i + 1; }
  }
  if (start < tokens.length) result.push(tokens.slice(start));
  return result;
}
function vFunctions(tokens) {
  const result = [];
  for (let i = 0; i < tokens.length; i++) {
    if (tokens[i].string || tokens[i].text !== 'fn') continue;
    let j = i + 1;
    if (tokens[j]?.text === '(') j = endOfPair(tokens, j) + 1; // Method receiver.
    const name = tokens[j]?.text;
    requireCondition(name && /^[A-Za-z_]\w*$/.test(name), `Expected V function name after token ${i}`);
    j++;
    if (tokens[j]?.text === '[') j = endOfPair(tokens, j) + 1;
    requireCondition(tokens[j]?.text === '(', `Expected V parameters for ${name}`);
    const parameterEnd = endOfPair(tokens, j);
    const parameters = splitVParameters(tokens.slice(j + 1, parameterEnd));
    const resultStart = parameterEnd + 1;
    j = resultStart;
    while (j < tokens.length && tokens[j].text !== '{') j++;
    requireCondition(j < tokens.length, `Expected V body for ${name}`);
    const bodyEnd = endOfPair(tokens, j);
    result.push({ name, public: tokens[i - 1]?.text === 'pub', parameters, returnTokens: tokens.slice(resultStart, j), body: tokens.slice(j + 1, bodyEnd) });
    i = bodyEnd;
  }
  return result;
}

try {
  check(ts.version === '5.9.3', `Expected pinned TypeScript 5.9.3, got ${ts.version}`);
  const source = read('reference/bindings.ts');
  const sourceInfo = JSON.parse(read('source.json'));
  const sourceBytes = Buffer.from(source);
  const sourceHash = crypto.createHash('sha256').update(sourceBytes).digest('hex');
  check(sourceHash === sourceInfo.sha256, 'Source snapshot SHA-256 differs from source.json');
  check(sourceBytes.length === sourceInfo.bytes, 'Source snapshot byte size differs from source.json');
  const sourceLines = (source.match(/\n/g) || []).length + Number(source.length > 0 && !source.endsWith('\n'));
  check(sourceLines === sourceInfo.lines, 'Source snapshot line count differs from source.json');

  const sourceFile = ts.createSourceFile('bindings.ts', source, ts.ScriptTarget.Latest, true);
  requireCondition(sourceFile.parseDiagnostics.length === 0, 'Source snapshot has TypeScript syntax diagnostics');
  const commandDeclarations = sourceFile.statements.filter(ts.isVariableStatement)
    .flatMap(statement => [...statement.declarationList.declarations])
    .filter(declaration => ts.isIdentifier(declaration.name) && declaration.name.text === 'commands');
  requireCondition(commandDeclarations.length === 1 && ts.isObjectLiteralExpression(commandDeclarations[0].initializer), 'Expected one commands object in the source');
  const expectedCommands = commandDeclarations[0].initializer.properties.map(property => {
    requireCondition(ts.isPropertyAssignment(property) && ts.isArrowFunction(property.initializer), 'Unexpected source command syntax');
    const arrow = property.initializer;
    const name = property.name.getText(sourceFile);
    requireCondition(ts.isCallExpression(arrow.body), `Expected invocation body for ${name}`);
    const typed = arrow.body.expression.getText(sourceFile) === 'typedError';
    const invocation = typed ? arrow.body.arguments[0] : arrow.body;
    requireCondition(ts.isCallExpression(invocation) && invocation.expression.getText(sourceFile) === '__TAURI_INVOKE', `Unexpected invocation in ${name}`);
    requireCondition(ts.isStringLiteral(invocation.arguments[0]), `Expected literal command ID in ${name}`);
    const parameters = arrow.parameters.map(parameter => {
      requireCondition(ts.isIdentifier(parameter.name) && parameter.type, `Unexpected parameter syntax in ${name}`);
      return { name: parameter.name.text, source_type: parameter.type.getText(sourceFile) };
    });
    const wireArgs = invocation.arguments[1];
    requireCondition(!wireArgs || ts.isObjectLiteralExpression(wireArgs), `Expected literal arguments in ${name}`);
    const keys = wireArgs ? wireArgs.properties.map(prop => {
      requireCondition(ts.isShorthandPropertyAssignment(prop), `Expected shorthand argument in ${name}`);
      return prop.name.text;
    }) : [];
    compareInventory(keys, parameters.map(parameter => parameter.name), `Source parameters for ${name}`);
    const resultNode = (typed ? arrow.body : invocation).typeArguments?.[0];
    requireCondition(resultNode, `Missing source return type for ${name}`);
    if (typed) check(arrow.body.typeArguments?.[1]?.getText(sourceFile) === 'IdeError', `${name}: expected IdeError type`);
    return { name, wire_name: invocation.arguments[0].text, typed_error: typed, parameters, source_return_type: resultNode.getText(sourceFile) };
  });
  const expectedTypes = sourceFile.statements.filter(ts.isTypeAliasDeclaration).map(declaration => declaration.name.text);
  const originalComments = sourceComments(source);
  check(expectedCommands.length === 963, `Expected 963 source commands, got ${expectedCommands.length}`);
  check(expectedTypes.length === 1304, `Expected 1304 source types, got ${expectedTypes.length}`);
  check(originalComments.length === 4011, `Expected 4011 source comments, got ${originalComments.length}`);
  const helperNames = sourceFile.statements.filter(ts.isFunctionDeclaration).map(declaration => declaration.name?.text);
  compareInventory(helperNames, ['typedError'], 'Runtime helper inventory');

  const metadata = JSON.parse(read('translation.json'));
  check(JSON.stringify(metadata.source) === JSON.stringify(sourceInfo), 'Translation manifest source/ranking policy differs from source.json');
  requireCondition(Array.isArray(metadata.commands) && Array.isArray(metadata.types), 'translation.json must contain commands/types arrays');
  compareInventory(metadata.commands.map(command => command.name), expectedCommands.map(command => command.name), 'Command manifest');
  compareInventory(metadata.types.map(type => type.name), expectedTypes, 'Type manifest');
  check(metadata.comments === originalComments.length, 'translation.json comment count differs from source');
  const commandMap = new Map(metadata.commands.map(command => [command.name, command]));
  const allFunctions = vFunctions(vTokens(read(generatedPath('commands.v'))));
  const functions = allFunctions.filter(fn => fn.public);
  compareInventory(allFunctions.filter(fn => !fn.public).map(fn => fn.name), ['typed_error'], 'V runtime helper inventory');
  compareInventory(functions.map(fn => fn.name), metadata.commands.map(command => command.v_name), 'V command functions');
  const functionMap = new Map(functions.map(fn => [fn.name, fn]));
  for (const expected of expectedCommands) {
    const command = commandMap.get(expected.name);
    if (!command) continue;
    check(command.wire_name === expected.wire_name, `${expected.name}: manifest wire ID mismatch`);
    check(command.typed_error === expected.typed_error, `${expected.name}: typed/direct manifest mismatch`);
    check(typeof command.source_return_type === 'string' && tsTokens(command.source_return_type) === tsTokens(expected.source_return_type), `${expected.name}: source return type mismatch`);
    requireCondition(Array.isArray(command.parameters), `${expected.name}: missing manifest parameters`);
    compareInventory(command.parameters.map(parameter => parameter.name), expected.parameters.map(parameter => parameter.name), `${expected.name} parameter manifest`);
    const expectedParameterMap = new Map(expected.parameters.map(parameter => [parameter.name, parameter]));
    for (const parameter of command.parameters) {
      const original = expectedParameterMap.get(parameter.name);
      if (!original) continue;
      check(typeof parameter.source_type === 'string' && tsTokens(parameter.source_type) === tsTokens(original.source_type), `${expected.name}.${parameter.name}: source parameter type mismatch`);
    }
    const fn = functionMap.get(command.v_name);
    if (!fn) continue;
    const expectedReturn = expected.typed_error ? `!CallResult[${command.return_type}]` : `!${command.return_type}`;
    check(tokenText(fn.returnTokens) === tokenText(vTokens(expectedReturn)), `${expected.name}: V return type does not preserve typed/direct behavior`);
    check(fn.parameters.length === command.parameters.length, `${expected.name}: V parameter count mismatch`);
    for (let i = 0; i < Math.min(fn.parameters.length, command.parameters.length); i++) {
      const parameter = command.parameters[i];
      check(tokenText(fn.parameters[i]) === tokenText(vTokens(`${parameter.v_name} ${parameter.type}`)), `${expected.name}.${parameter.name}: V parameter signature mismatch`);
      check(parameter.name === expected.parameters[i]?.name, `${expected.name}: parameter order mismatch`);
    }
    const keys = [];
    const invoked = [];
    const registeredChannels = [];
    let wireVariable;
    for (let i = 0; i < fn.body.length; i++) {
      const b = fn.body;
      if (b[i].text === 'invoke' && b[i + 1]?.text === '(' && b[i + 2]?.string) {
        invoked.push(b[i + 2].value);
        check(b[i + 3]?.text === ',' && /^[A-Za-z_]\w*$/.test(b[i + 4]?.text || ''), `${expected.name}: invocation must receive the encoded argument map`);
        wireVariable = b[i + 4]?.text;
        const last = endOfPair(b, i + 1);
        check(b[last + 1]?.text === '!', `${expected.name}: native invocation errors must propagate`);
      }
      if (b[i].text === 'register' && b[i + 1]?.text === '[') {
        const typeEnd = endOfPair(b, i + 1);
        requireCondition(b[typeEnd + 1]?.text === '(', `${expected.name}: malformed channel registration`);
        registeredChannels.push({ parameter: b[typeEnd + 2]?.text, payload: tokenText(b.slice(i + 2, typeEnd)) });
      }
    }
    for (let i = 0; i < fn.body.length; i++) {
      const b = fn.body;
      if (b[i].text !== wireVariable || b[i + 1]?.text !== '[' || !b[i + 2]?.string || b[i + 3]?.text !== ']' || b[i + 4]?.text !== '=') continue;
      const key = b[i + 2].value;
      keys.push(key);
      const parameter = command.parameters.find(parameter => parameter.name === key);
      if (parameter) {
        check(/^encode_/.test(b[i + 5]?.text || '') && b[i + 6]?.text === '(', `${expected.name}.${key}: argument must use its native codec`);
        if (b[i + 6]?.text === '(') {
          const last = endOfPair(b, i + 6);
          const encodedValue = b.slice(i + 7, last).filter(token => !['(', ')', '&'].includes(token.text));
          check(encodedValue.length === 1 && encodedValue[0].text === parameter.v_name, `${expected.name}.${key}: wire key encodes the wrong parameter`);
        }
      }
    }
    compareInventory(invoked, [expected.wire_name], `${expected.name} invocation`);
    compareInventory(keys, expected.parameters.map(parameter => parameter.name), `${expected.name} wire argument keys`);
    const channelParameters = command.parameters.filter(parameter => /^Channel\s*</.test(parameter.source_type));
    compareInventory(registeredChannels.map(channel => channel.parameter), channelParameters.map(parameter => parameter.v_name), `${expected.name} channel registrations`);
    for (const parameter of channelParameters) {
      const typeTokens = vTokens(parameter.type);
      check(typeTokens[0]?.text === 'Channel' && typeTokens[1]?.text === '[', `${expected.name}.${parameter.name}: native channel type missing`);
      const registration = registeredChannels.find(channel => channel.parameter === parameter.v_name);
      if (registration) check(registration.payload === tokenText(typeTokens.slice(2, -1)), `${expected.name}.${parameter.name}: registered channel payload type mismatch`);
    }
    const typedCalls = fn.body.filter(token => !token.string && token.text === 'typed_error').length;
    check(typedCalls === Number(expected.typed_error), `${expected.name}: typed_error helper call mismatch`);
    const rawRejections = fn.body.filter(token => !token.string && token.text === 'RejectedValueError').length;
    check(rawRejections === Number(!expected.typed_error), `${expected.name}: direct rejected payload handling mismatch`);
  }

  // On the validated V compiler, explicit error branches retain ownership of
  // fallible string/array/map payloads. Enforce that contract in the emitted
  // code independently of the generator, including indirect decoder callbacks.
  let checkedOwnedExtractions = 0;
  for (const file of ['commands.v', 'types_codec.v', 'runtime.v']) {
    const tokens = vTokens(read(generatedPath(file)));
    for (let i = 0; i < tokens.length - 1; i++) {
      if (tokens[i].string || !/^(decode(?:_\w+)?|require_string)$/.test(tokens[i].text)
          || tokens[i + 1].text !== '(' || tokens[i - 1]?.text === 'fn') continue;
      const last = endOfPair(tokens, i + 1);
      // This one conditional binding returns an inferred-owning IdeError record.
      const owningErrorRecord = file === 'commands.v' && /^decode_ide_error_\d+$/.test(tokens[i].text)
        && tokenText(tokens.slice(i - 3, i)) === 'if decoded_error :=';
      check(tokens[last + 1]?.text === 'or' || owningErrorRecord,
        `${file}: ${tokens[i].text} must extract its owned result through an explicit or branch`);
      if (tokens[last + 1]?.text === 'or') {
        requireCondition(tokens[last + 2]?.text === '{', `${file}: missing decoder error branch`);
        const branchEnd = endOfPair(tokens, last + 2);
        const branch = tokenText(tokens.slice(last + 3, branchEnd));
        check(branch === 'return err' || (file === 'types_codec.v' && branch === 'break'),
          `${file}: ${tokens[i].text} must propagate its original error or skip a union candidate`);
      }
      checkedOwnedExtractions++;
    }
  }

  const typeTokens = vTokens(read(generatedPath('types.v')));
  const declarations = [];
  for (let i = 0; i < typeTokens.length - 2; i++) {
    if (typeTokens[i].text === 'pub' && ['struct', 'enum', 'type'].includes(typeTokens[i + 1].text)) declarations.push(typeTokens[i + 2].text);
  }
  const declaredTypes = counts(declarations);
  for (const type of metadata.types) check(declaredTypes.get(type.v_name) === 1, `${type.name}: expected exactly one V declaration ${type.v_name}`);
  check(new Set(metadata.types.map(type => type.v_name)).size === metadata.types.length, 'Two source types map to the same V name');

  const commentFile = read(generatedPath('source_comments.v'));
  const startMarker = '// BEGIN UPSTREAM COMMENT AUDIT';
  const endMarker = '// END UPSTREAM COMMENT AUDIT';
  const start = commentFile.indexOf(startMarker);
  const end = commentFile.indexOf(endMarker);
  requireCondition(start >= 0 && end > start, 'Missing source comment audit delimiters');
  const auditLines = commentFile.slice(start + startMarker.length, end).split(/\r?\n/);
  const translatedComments = [];
  let current;
  for (const line of auditLines) {
    const marker = /^\/\/ @upstream-comment (\d+)\s*$/.exec(line);
    if (marker) {
      if (current) translatedComments.push(current);
      current = { id: Number(marker[1]), lines: [] };
    } else if (current && line.startsWith('// ')) current.lines.push(line.slice(3));
    else requireCondition(!line.trim(), `Unexpected line in source comment audit: ${line.slice(0, 80)}`);
  }
  if (current) translatedComments.push(current);
  check(translatedComments.length === originalComments.length, 'Copied source comment count differs');
  for (let i = 0; i < translatedComments.length; i++) check(translatedComments[i].id === i + 1, `Source comment audit numbering mismatch at ${i + 1}`);
  const translatedNormalized = translatedComments.map(comment => normalizeComment(comment.lines.join('\n')));
  const originalNormalized = originalComments.map(normalizeComment);
  compareInventory(translatedNormalized, originalNormalized, 'Original comment multiplicity');
  for (let i = 0; i < Math.min(translatedNormalized.length, originalNormalized.length); i++) check(translatedNormalized[i] === originalNormalized[i], `Original comment order/content mismatch at ${i + 1}`);

  const ranking = read('top100.txt').trimEnd().split('\n').map(line => line.split('\t'));
  check(sourceInfo.ranking.tests_included === false, 'The ranking must exclude tests');
  const exclusionPolicy = sourceInfo.ranking.test_exclusions;
  requireCondition(exclusionPolicy && ['directory_segments', 'root_directories', 'filename_patterns', 'paths', 'production_exceptions']
    .every(key => Array.isArray(exclusionPolicy[key])), 'Missing test-exclusion policy');
  // Implement matching independently of the Python ranker. The policy uses
  // basename globs with '*'; directory and full-path rules are exact matches.
  const testNamePatterns = exclusionPolicy.filename_patterns.map(pattern => new RegExp('^' + pattern
    .split('*').map(part => part.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('.*') + '$'));
  const isTestSource = relativePath => {
    if (exclusionPolicy.production_exceptions.includes(relativePath)) return false;
    const parts = relativePath.split('/');
    return exclusionPolicy.paths.includes(relativePath)
      || exclusionPolicy.root_directories.includes(parts[0])
      || parts.slice(0, -1).some(part => exclusionPolicy.directory_segments.includes(part))
      || testNamePatterns.some(pattern => pattern.test(parts.at(-1)));
  };
  check(ranking.length === 100, `Expected exactly 100 ranking records, got ${ranking.length}`);
  check(new Set(ranking.map(row => row[3])).size === ranking.length, 'Ranking contains duplicate paths');
  ranking.forEach((row, i) => {
    check(row.length === 4 && Number(row[0]) === i + 1, `Invalid ranking row ${i + 1}`);
    check(/\.(rs|ts|tsx|mts|cts)$/.test(row[3] || ''), `Non-Rust/TypeScript source in ranking row ${i + 1}`);
    check(!isTestSource(row[3] || ''), `Test or test-support source in ranking row ${i + 1}: ${row[3]}`);
    if (i) check(Number(ranking[i - 1][1]) > Number(row[1]) || (Number(ranking[i - 1][1]) === Number(row[1]) && ranking[i - 1][3] <= row[3]), `Ranking is out of order at row ${i + 1}`);
  });
  check(ranking[0]?.[3] === sourceInfo.source && Number(ranking[0]?.[1]) === sourceBytes.length && Number(ranking[0]?.[2]) === sourceLines, 'First ranked file does not match the translated snapshot');

  if (failures.length) {
    console.error(`Translation audit failed (${failures.length} issue(s)):`);
    for (const failure of failures.slice(0, 60)) console.error(`- ${failure}`);
    if (failures.length > 60) console.error(`- ... ${failures.length - 60} additional issue(s)`);
    process.exitCode = 1;
  } else {
    console.log(JSON.stringify({
      status: 'passed', source_sha256: sourceHash, command_wrappers: functions.length,
      typed_error_wrappers: expectedCommands.filter(command => command.typed_error).length,
      direct_wrappers: expectedCommands.filter(command => !command.typed_error).length,
      registered_channels: expectedCommands.flatMap(command => command.parameters).filter(parameter => /^Channel\s*</.test(parameter.source_type)).length,
      source_types: expectedTypes.length, preserved_comments: originalComments.length,
      ranking_records: ranking.length, tests_excluded: true,
      ownership_safe_result_extractions: checkedOwnedExtractions,
      checks: ['snapshot provenance', 'independent TypeScript API inventory', 'original parameter/return types',
        'V declaration inventory and signatures', 'wire command IDs and argument keys',
        'typed/direct errors and native error propagation', 'typed channel registrations',
        'ownership-preserving decoder result extraction',
        'exact normalized comment multiplicity and order', 'ranking shape, order and test exclusions'],
    }, null, 2));
  }
} catch (error) {
  console.error(`Translation audit could not complete: ${error.message}`);
  process.exitCode = 1;
}
