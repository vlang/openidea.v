module dapmanager

import os
import encoding.utf8
import strconv
import time
import x.json2

pub enum ErrorKind {
	invalid
	not_found
	unavailable
	cancelled
	internal
	closed
	reply_dropped
	failed
}

pub struct DapError implements IClone {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &DapError) msg() string { return e.message.clone() }

pub fn (e &DapError) code() int { return int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return DapError{ kind: kind, message: message }
}

fn no_session(id u64) IError { return failure(.not_found, 'no debug session ${id}') }

fn cancelled() IError { return failure(.cancelled, 'request cancelled') }

fn j_i64(v &json2.Any) ?i64 {
	return match v {
		i64 { v }
		int { i64(v) }
		i32 { i64(v) }
		i16 { i64(v) }
		i8 { i64(v) }
		u64 {
			if v <= u64(9223372036854775807) { i64(v) } else { none }
		}
		u32 { i64(v) }
		u16 { i64(v) }
		u8 { i64(v) }
		else { none }
	}
}

fn j_integer(v &json2.Any, key string) ?i64 {
	a := j_get(v, key) or { return none }
	return j_i64(&a)
}

fn j_unsigned(v &json2.Any, key string) ?u64 {
	a := j_get(v, key) or { return none }
	return j_u64(&a)
}

fn j_list(v &json2.Any, key string) []json2.Any {
	a := j_get(v, key) or { return []json2.Any{} }
	return j_array(&a)
}

fn j_contains(v &json2.Any, key string) bool {
	if v is map[string]json2.Any { return key in v }
	return false
}

fn j_remove(mut v json2.Any, key string) ?json2.Any {
	if !j_contains(&v, key) { return none }
	out := j_get(&v, key) or { return none }
	mut object := j_object(&v)
	object.delete(key)
	v = json2.Any(object)
	return out
}

fn j_nonempty(v &json2.Any, key string) ?string {
	s := j_text(v, key) or { return none }
	if s == '' { return none }
	return s.clone()
}

fn pos(v &json2.Any, key string) ?u32 {
	n := j_unsigned(v, key) or { return none }
	a := u32(n)
	return if a == 0 { u32(0) } else { a - 1 }
}

fn obj() json2.Any { return json2.Any(map[string]json2.Any{}) }

pub fn hot_code_replace_type(v ?json2.Any) string {
	a := v or { return 'UNKNOWN' }
	if a is string { return a.clone() }
	n := j_i64(&a) or { return 'UNKNOWN' }
	return match n {
		-1 { 'ERROR' }
		-2 { 'WARNING' }
		1 { 'STARTING' }
		2 { 'END' }
		3 { 'BUILD_COMPLETE' }
		else { 'UNKNOWN' }
	}
}

pub fn hot_swap_result(body &json2.Any) HotSwapResult {
	mut changed := []string{}
	for v in j_list(body, 'changedClasses') { if s := j_string(&v) { changed << s.clone() } }
	return HotSwapResult{ changed_classes: changed, error_message: j_nonempty(body, 'errorMessage') }
}

pub fn rdbg_command_line(mut spec AdapterSpec, config &LaunchConfig, cwd string) ! {
	if config.request != 'launch' { return }
	if spec.command == 'rdbg' {
		if gemfile := bundler_gemfile(cwd, &config.env) {
			if !bundles_debug(gemfile) {
				return failure(.unavailable, 'the bundle of ${gemfile} has no `debug` gem. Add `gem "debug"` to the Gemfile and run `bundle install`')
			}
			spec.args.insert(0, ['exec', 'rdbg'])
			spec.command = 'bundle'
		}
	}
	for key, value in config.env { spec.env << EnvEntry{ key: key.clone(), value: value.clone() } }
	spec.args << '--'
	if config.program != none && config.args.len == 0 { spec.args << ['ruby', '-S', '--'] }
	if p := config.program { spec.args << p.clone() }
	for a in config.args { spec.args << a.clone() }
}

pub fn bundler_gemfile(dir string, env &map[string]string) ?string {
	mut gemfile := os.getenv('BUNDLE_GEMFILE')
	for key, value in env {
		if key == 'BUNDLE_GEMFILE' {
			gemfile = value.clone()
			break
		}
	}
	if gemfile != '' {
		return if os.is_abs_path(gemfile) { gemfile.clone() } else { os.join_path(dir, gemfile) }
	}
	mut at := dir.clone()
	for {
		for n in ['gems.rb', 'Gemfile'] {
			p := os.join_path(at, n)
			if os.is_file(p) { return p }
		}
		parent := os.dir(at.clone())
		if parent == at || at == '.' || at == '' { break }
		at = parent
	}
	return none
}

pub fn bundles_debug(gemfile string) bool {
	lockfile := if os.file_name(gemfile) == 'gems.rb' {
		os.join_path(os.dir(gemfile), 'gems.locked')
	} else {
		gemfile + '.lock'
	}
	text := os.read_file(lockfile) or { return false }
	return text.split_into_lines().any(it.starts_with('    debug ('))
}

pub fn is_flutter_project(dir string, program ?string) bool {
	mut starts := []string{}
	if p := program {
		if p != '' { starts << os.dir(p) }
	}
	starts << dir.clone()
	for start in starts {
		mut at := start.clone()
		for _ in 0 .. 6 {
			p := os.join_path(at, 'pubspec.yaml')
			if os.is_file(p) {
				text := os.read_file(p) or { break }
				if text.contains('sdk: flutter') { return true }
				break
			}
			parent := os.dir(at.clone())
			if parent == at || at == '.' || at == '' { break }
			at = parent
		}
	}
	return false
}

pub fn add_flutter_device(mut arguments json2.Any, device json2.Any) {
	if !j_is_object(&arguments) { return }
	raw := j_get(&arguments, 'toolArgs') or { json2.Any([]json2.Any{}) }
	if raw is []json2.Any {
		mut args := []json2.Any{}
		for item in raw { args << j_clone(&item) }
		args << json2.Any('-d')
		args << device
		j_put(mut arguments, 'toolArgs', json2.Any(args))
	}
}

pub fn flutter_navigation(body &json2.Any) ?DebugEvent {
	if (j_text(body, 'kind') or { '' }) != 'navigate' { return none }
	data := j_get(body, 'data') or { return none }
	uri_value := j_get(&data, 'resolvedFileUri') or { j_get(&data, 'fileUri') or { return none } }
	uri := j_string(&uri_value) or { return none }
	path := source_path(uri) or { return none }
	line := j_unsigned(&data, 'line') or { return none }
	column := j_unsigned(&data, 'column') or { u64(1) }
	return DebugEvent{
		kind:   .flutter_navigate
		path:   path
		line:   u32(if line == 0 {
			u64(0)
		} else {
			line - 1
		})
		column: u32(if column == 0 { u64(0) } else { column - 1 })
	}
}

fn source_path(uri string) ?string {
	if uri.starts_with('file:') {
		// Source URI decoding is the imported kotlin_lsp source_path boundary.
		return decode_file_uri(uri)
	}
	return none
}

fn decode_file_uri(uri string) ?string {
	mut path := uri[5..].clone()
	if path.starts_with('//') {
		authority := path[2..]
		slash := authority.index('/') or { return none }
		if authority[..slash] !in ['', 'localhost'] { return none }
		path = authority[slash..].clone()
	}
	mut result := []u8{}
	mut i := 0
	for i < path.len {
		if path[i] == `%` && i + 2 < path.len {
			digits := path[i + 1..i + 3]
			if ascii_hex_digits(&digits) {
				b := strconv.parse_uint(digits, 16, 8) or { return none }
				result << u8(b)
				i += 3
				continue
			}
		}
		result << path[i]
		i++
	}
	decoded := result.bytestr()
	if !utf8.validate_str(decoded) { return none }
	$if windows {
		if decoded.len >= 3 && decoded[0] == `/` && decoded[2] == `:` {
			return decoded[1..].clone()
		}
	}
	return decoded
}

fn loopback(host string) bool {
	if host == 'localhost' { return true }
	if host.contains('.') {
		parts := host.split('.')
		if parts.len != 4 { return false }
		for p in parts {
			if p == '' || p.len > 3 || !ascii_decimal_digits(&p) || (p.len > 1 && p[0] == `0`) || p.int() > 255 {
				return false
			}
		}
		return parts[0] == '127'
	}
	if !host.contains(':') { return false }
	compressed := host.split('::')
	if compressed.len > 2 { return false }
	mut groups := []string{}
	if compressed.len == 2 {
		left := if compressed[0] == '' { []string{} } else { compressed[0].split(':') }
		right := if compressed[1] == '' { []string{} } else { compressed[1].split(':') }
		if left.len + right.len >= 8 { return false }
		groups << left
		for _ in 0 .. 8 - left.len - right.len { groups << '0' }
		groups << right
	} else {
		groups = host.split(':')
	}
	if groups.len != 8 { return false }
	for i, g in groups {
		if g == '' || g.len > 4 || !ascii_hex_digits(&g) {
			return false
		}
		n := strconv.parse_uint(g, 16, 16) or { return false }
		if n != u64(if i == 7 { 1 } else { 0 }) { return false }
	}
	return true
}

pub fn subprocess_connection(configuration &json2.Any, spec &AdapterSpec) ?SubprocessConnection {
	if !j_contains(configuration, 'subProcessId') { return none }
	connect := j_get(configuration, 'connect') or { return none }
	port := j_unsigned(&connect, 'port') or { return none }
	if port > 65535 { return none }
	mut copied_spec := spec.clone()
	if host := j_text(&connect, 'host') {
		copied_spec.server_host = if loopback(host) { none } else { ?string(host.clone()) }
	}
	return SubprocessConnection{ spec: copied_spec, port: u16(port) }
}

pub fn child_name(configuration &json2.Any, parent string) string {
	if name := j_text(configuration, 'name') {
		if name.trim_space() != '' && name != 'about:blank' { return name.clone() }
	}
	return parent.clone()
}

pub fn take_run_link(mut arguments json2.Any) ?u64 {
	v := j_remove(mut arguments, run_link) or { return none }
	return j_u64(&v)
}

fn default_type(adapter string) ?string {
	return match adapter {
		'codelldb' { 'lldb' }
		'debugpy' { 'debugpy' }
		'js-debug' { 'pwa-node' }
		'delve' { 'go' }
		'netcoredbg' { 'coreclr' }
		'lldb-dap' { 'lldb-dap' }
		'gdb' { 'gdb' }
		'java-debug' { 'java' }
		else { none }
	}
}

pub fn launch_arguments(config &LaunchConfig) !json2.Any {
	mut args := json2.Any({
		'name':    json2.Any(config.name.clone())
		'request': json2.Any(config.request.clone())
	})
	if t := default_type(config.adapter) { j_put(mut args, 'type', json2.Any(t)) }
	if p := config.program { j_put(mut args, 'program', json2.Any(p.clone())) }
	if config.args.len > 0 { j_put(mut args, 'args', j_values_strings(&config.args)) }
	if cwd := config.cwd { j_put(mut args, 'cwd', json2.Any(cwd.clone())) }
	if config.env.len > 0 {
		mut env := map[string]json2.Any{}
		for k, v in config.env { j_insert(mut env, k.clone(), json2.Any(v.clone())) }
		j_put(mut args, 'env', json2.Any(env))
	}
	if extra := config.extra_json {
		if extra.trim_space() != '' {
			raw := j_decode(extra) or { return failure(.invalid, 'invalid launch JSON: ${err.msg()}') }
			if !j_is_object(&raw) { return failure(.invalid, 'launch JSON must be an object') }
			for k, v in j_object(&raw) { j_put(mut args, k.clone(), j_clone(&v)) }
		}
	}
	return args
}

pub fn substitute_free_port(mut value json2.Any, port fn () !u16) ! {
	mut chosen := PortChoice{}
	value = walk(&value, '', port, mut chosen) or { return err }
}

struct PortChoice {
mut:
	present bool
	port    u16
}

fn walk(value &json2.Any, key string, port fn () !u16, mut chosen PortChoice) !json2.Any {
	match value {
		string {
			if !value.contains(free_port_placeholder) { return json2.Any(value.clone()) }
			if !chosen.present {
				chosen.port = port() or { return err }
				chosen.present = true
			}
			if value == free_port_placeholder && (key == 'port' || key.ends_with('Port')) {
				return json2.Any(chosen.port)
			}
			return json2.Any(value.replace(free_port_placeholder, chosen.port.str()))
		}
		[]json2.Any {
			mut out := []json2.Any{}
			for v in value { out << walk(&v, key, port, mut chosen) or { return err } }
			return json2.Any(out)
		}
		map[string]json2.Any {
			mut out := map[string]json2.Any{}
			for k, v in value {
				j_insert(mut out, k.clone(), walk(&v, k, port, mut chosen) or { return err })
			}
			return json2.Any(out)
		}
		else { return *value }
	}
}

pub struct DebugServerResult implements IClone {
pub:
	server ?DebugServer
}

pub fn take_debug_server(mut arguments json2.Any) !DebugServerResult {
	v := j_remove(mut arguments, 'debugServer') or { return DebugServerResult{} }
	if p := j_u64(&v) {
		if p > 0 && p <= 65535 { return DebugServerResult{ server: DebugServer{ port: u16(p) } } }
		return failure(.invalid, 'invalid debugServer address: ${j_encode(&v)}')
	}
	raw := j_string(&v) or { return failure(.invalid, 'invalid debugServer address: ${j_encode(&v)}') }
	s := raw.trim_space()
	mut host := ?string(none)
	mut port := s.clone()
	if s.contains(':') {
		index := s.last_index(':') or { 0 }
		h := s[..index].trim_space().trim_left('[').trim_right(']')
		if h != '' { host = h.clone() }
		port = s[index + 1..].trim_space()
	}
	numeric := port.trim_string_left('+')
	if numeric == '' || !ascii_decimal_digits(&numeric) {
		return failure(.invalid, 'invalid debugServer address: ${j_encode(&v)}')
	}
	n := strconv.parse_uint(numeric, 10, 64) or { return failure(.invalid, 'invalid debugServer address: ${j_encode(&v)}') }
	if n == 0 || n > 65535 {
		return failure(.invalid, 'invalid debugServer address: ${j_encode(&v)}')
	}
	return DebugServerResult{ server: DebugServer{ host: host, port: u16(n) } }
}

pub fn frame_from(f &json2.Any) StackFrame {
	source := j_get(f, 'source') or { j_null() }
	mut hint := j_text(f, 'presentationHint')
	if hint == none && (j_text(&source, 'presentationHint') or { '' }) == 'deemphasize' {
		hint = 'subtle'
	}
	return StackFrame{ id: j_integer(f, 'id') or { 0 }, name: j_text(f, 'name') or { '' }, path: j_text(&source, 'path'), line: pos(f, 'line') or { 0 }, column: pos(f, 'column') or { 0 }, presentation_hint: hint, instruction_pointer_reference: j_nonempty(f, 'instructionPointerReference') }
}

pub fn exception_filters_from(caps &json2.Any) []ExceptionFilter {
	mut filters := []ExceptionFilter{}
	for f in j_list(caps, 'exceptionBreakpointFilters') {
		filter := j_text(&f, 'filter') or { continue }
		filters << ExceptionFilter{ filter: filter.clone(), label: j_text(&f, 'label') or { filter.clone() }, description: j_text(&f, 'description'), default_enabled: j_flag(&f, 'default'), supports_condition: j_flag(&f, 'supportsCondition') }
	}
	return filters
}

pub fn enabled_filters(filters &[]ExceptionFilter, choices &map[string]bool, adapter string) []string {
	mut enabled := []string{}
	for f in filters {
		flag := choices['${adapter}:${f.filter}'] or { choices[f.filter] or { f.default_enabled } }
		if flag { enabled << f.filter.clone() }
	}
	return enabled
}

pub fn step_in_target_from(t &json2.Any) StepInTarget {
	return StepInTarget{ id: j_integer(t, 'id') or { 0 }, label: j_text(t, 'label') or { '' }, line: pos(t, 'line'), column: pos(t, 'column'), end_column: pos(t, 'endColumn') }
}

pub fn capabilities_from(caps &json2.Any) DebugCapabilities {
	return DebugCapabilities{ restart_frame: j_flag(caps, 'supportsRestartFrame'), step_in_targets: j_flag(caps, 'supportsStepInTargetsRequest'), function_breakpoints: j_flag(caps, 'supportsFunctionBreakpoints'), data_breakpoints: j_flag(caps, 'supportsDataBreakpoints'), set_value: j_flag(caps, 'supportsSetVariable') || j_flag(caps, 'supportsSetExpression'), conditional_breakpoints: j_flag(caps, 'supportsConditionalBreakpoints'), hit_conditional_breakpoints: j_flag(caps, 'supportsHitConditionalBreakpoints'), log_points: j_flag(caps, 'supportsLogPoints'), read_memory: j_flag(caps, 'supportsReadMemoryRequest'), disassemble: j_flag(caps, 'supportsDisassembleRequest'), instruction_stepping: j_flag(caps, 'supportsSteppingGranularity') }
}

pub fn unsent(breakpoints &[]Breakpoint) []BreakpointState {
	mut states := []BreakpointState{}
	for b in breakpoints {
		states << BreakpointState{
			line:    b.line
			message: if b.enabled {
				none
			} else {
				?string('Disabled')
			}
		}
	}
	return states
}

pub fn unverified(enabled &[]bool) []BreakpointState {
	mut states := []BreakpointState{}
	for e in enabled {
		states << BreakpointState{ message: if *e { none } else { ?string('Disabled') } }
	}
	return states
}

pub fn remove_delve_binaries(cwd string) {
	entries := os.ls(cwd) or { return }
	for name in entries {
		if !name.starts_with('__debug_bin') { continue }
		suffix := name[11..].trim_string_left('.exe')
		if !ascii_decimal_digits(&suffix) { continue }
		path := os.join_path(cwd, name)
		// Rust file_type excludes directories and symbolic links.
		if os.is_link(path) || !os.is_file(path) { continue }
		for attempt in 0 .. 5 {
			os.rm(path) or {
				if attempt < 4 { time.sleep(50 * (attempt + 1) * time.millisecond) }
				continue
			}
			break
		}
	}
}

pub fn variable_from(v &json2.Any) Variable {
	hint := j_get(v, 'presentationHint') or { j_null() }
	return Variable{ name: j_text(v, 'name') or { '' }, value: j_text(v, 'value') or { '' }, type_name: j_nonempty(v, 'type'), variables_reference: j_integer(v, 'variablesReference') or { 0 }, evaluate_name: j_text(v, 'evaluateName'), lazy: j_flag(&hint, 'lazy'), memory_reference: memory_reference(v) }
}

pub fn memory_reference(v &json2.Any) ?string { return j_nonempty(v, 'memoryReference') }

// std::path::Path::starts_with compares components, without resolving '..'.
// A leading relative '.' is a component; interior '.' and repeated separators
// are discarded. Windows drive/UNC prefixes retain their distinct component.
fn native_path_components(path string) []string {
	mut native := path.clone()
	mut components := []string{}
	mut verbatim := false
	$if windows {
		verbatim = native.starts_with('\\\\?\\')
		native = native.replace('\\', '/')
		if native.starts_with('//?/') || native.starts_with('//./') {
			prefix_kind := native[..4].clone()
			mut rest := native[4..].clone()
			mut count := 1
			if prefix_kind == '//?/' && rest.starts_with('UNC/') { count = 3 }
			parts := rest.split('/')
			if parts.len >= count {
				prefix := parts[..count].join('/')
				components << '\x00prefix:' + prefix_kind + prefix
				rest = rest[prefix.len..].clone()
				native = rest
			}
		} else if native.len >= 2 && native[1] == `:` && ((native[0] >= `a` && native[0] <= `z`) || (native[0] >= `A` && native[0] <= `Z`)) {
			components << '\x00prefix:' + native[..2].to_upper()
			native = native[2..].clone()
		} else if native.starts_with('//') {
			parts := native[2..].split('/')
			if parts.len >= 2 && parts[0] != '' && parts[1] != '' {
				prefix := parts[..2].join('/')
				components << '\x00prefix://' + prefix
				native = native[2 + prefix.len..].clone()
				if !native.starts_with('/') { native = '/' + native }
			}
		}
	}
	rooted := native.starts_with('/')
	if rooted { components << '\x00root' }
	mut first := true
	for part in native.split('/') {
		if part == '' { continue }
		if part == '.' && !verbatim {
			if first && !rooted { components << part.clone() }
		} else {
			components << part.clone()
		}
		first = false
	}
	return components
}

fn ascii_decimal_digits(value &string) bool {
	for i in 0 .. value.len { if (*value)[i] < `0` || (*value)[i] > `9` { return false } }
	return true
}

fn ascii_hex_digits(value &string) bool {
	for i in 0 .. value.len {
		c := (*value)[i]
		if !((c >= `0` && c <= `9`) || (c >= `a` && c <= `f`) || (c >= `A` && c <= `F`)) {
			return false
		}
	}
	return true
}
