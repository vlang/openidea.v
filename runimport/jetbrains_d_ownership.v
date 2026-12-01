module runimport

import encoding.utf8
import os
import strings

pub struct SourceFile implements IClone {
pub:
	label string
	path  string
}

pub struct RunConfig implements IClone {
pub mut:
	id             string
	name           string
	kind           string
	command        string
	args           []string
	cwd            ?string
	env            map[string]string
	detected       bool
	is_test        bool
	debug_adapter  ?string
	allow_parallel bool
	extras         RunExtras
}

pub struct RunExtras implements IClone {
pub mut:
	module             ?string
	params             map[string]string
	folder             ?string
	local              bool
	include_system_env bool = true
	env_files          []string
	emulate_terminal   bool
	compound           []string
}

pub enum SkipKind {
	invalid
	invalid_file
	unsupported_type
	nothing_to_run
	path_variable
	several_modules
	missing_file
}

pub struct SkipReason implements IError, IClone {
pub:
	kind   SkipKind
	detail string
}

pub fn (r SkipReason) code() int {
	return int(r.kind)
}

pub fn (r SkipReason) msg() string {
	return r.detail.clone()
}

pub struct Found implements IClone {
pub:
	config  RunConfig
	members []string
	ignored []string
}

pub type EntryResult = Found | SkipReason

pub struct Entry implements IClone {
pub:
	name   string
	result EntryResult
}

// jetbrains_files returns project configuration files in precedence order.
pub fn jetbrains_files(root &string) []SourceFile {
	mut out := []SourceFile{}
	for dir in ['.run', '.idea/runConfigurations'] {
		suffix := if dir == '.run' { '.run.xml' } else { '.xml' }
		folder := os.join_path(*root, dir)
		mut names := os.ls(folder) or { continue }
		names.sort()
		for name in names {
			path := os.join_path(folder, name)
			if name.ends_with(suffix) && os.is_file(path) {
				out << SourceFile{ label: '${dir}/${name}', path: path }
			}
		}
	}
	workspace := os.join_path(*root, '.idea/workspace.xml')
	if raw := os.read_file(workspace) {
		if raw.contains('RunManager') && utf8.validate_str(raw.clone())
			&& workspace_has_configurations(&raw) {
			out << SourceFile{ label: '.idea/workspace.xml', path: workspace.clone() }
		}
	}
	return out
}

fn workspace_has_configurations(raw &string) bool {
	doc := parse(raw) or { return true }
	return configurations(&doc, 'RunManager').len > 0
}

fn configurations(doc &El, manager string) []El {
	mut out := []El{}
	if doc.is_component(manager.clone()) {
		append_configurations(doc, mut out)
	}
	for child in doc.children {
		if child.is_component(manager.clone()) {
			append_configurations(&child, mut out)
		}
	}
	return out
}

fn append_configurations(component &El, mut out []El) {
	for child in component.children {
		if child.name == 'configuration' && child.attribute('default') != 'true'
			&& child.attribute('temporary') != 'true' {
			out << child.clone()
		}
	}
}

// jetbrains_entries converts each file without assigning ids or resolving compound members.
pub fn jetbrains_entries(root &string, env &map[string]string) []Entry {
	mut cx := Cx{
		root:    normalize(root)
		home:    user_home(env)
		modules: module_count(root)
	}
	mut out := []Entry{}
	for file in jetbrains_files(root) {
		doc := read_document(&file.path) or {
			out << Entry{ name: file.label.clone(), result: SkipReason{ kind: .invalid_file, detail: err.msg() } }
			continue
		}
		manager := if file.label == '.idea/workspace.xml' {
			'RunManager'
		} else {
			'ProjectRunConfigurationManager'
		}
		for c in configurations(&doc, manager) {
			out << cx.entry(&c)
		}
	}
	return out
}

fn read_document(path &string) !El {
	raw := os.read_file(*path)!
	if !utf8.validate_str(raw.clone()) {
		return error('file is not valid UTF-8')
	}
	return parse(&raw)
}

const python = 'PythonConfigurationType'
const django_server = 'Python.DjangoServer'
const django_tests = 'DjangoTestsConfigurationType'
const python_tests = 'tests'
const npm = 'js.build_tools.npm'
const jest = 'JavaScriptTestRunnerJest'
const vitest = 'JavaScriptTestRunnerVitest'
const node = 'NodeJSConfigurationType'
const shell = 'ShConfigurationType'
const compound = 'CompoundRunConfigurationType'
const application = 'Application'
const jar_application = 'JarApplication'
const spring_boot = 'SpringBootApplicationConfigurationType'
const go_application = 'GoApplicationRunConfiguration'
const go_test = 'GoTestRunConfiguration'
const flutter = 'FlutterRunConfigurationType'
const docker = 'docker-deploy'

enum Unknown {
	skip
	keep
}

struct Cx {
	root    string
	home    ?string
	modules int
mut:
	machine_values bool
}

// Carries both the missing-field state and an expanded value that may be empty.
struct Field {
	value   string
	present bool
}

fn (f &Field) required() !string {
	if !f.present {
		return SkipReason{ kind: .nothing_to_run }
	}
	return f.value.clone()
}

fn (mut cx Cx) expand(s &string) !string {
	return cx.expand_with(s, .skip)!
}

fn (mut cx Cx) expand_with(s &string, unknown Unknown) !string {
	mut out := strings.new_builder(s.len)
	mut at := 0
	for at < s.len {
		start := s.index_after('$', at) or { break }
		end := s.index_after('$', start + 1) or { break }
		name := s[start + 1..end]
		if name.len == 0 || !name.bytes().all(it.is_alnum() || it == `_`) {
			out.write_string(s[at..start + 1])
			at = start + 1
			continue
		}
		out.write_string(s[at..start])
		match name {
			'PROJECT_DIR', 'ContentRoot', 'ProjectFileDir' {
				out.write_string(cx.root)
			}
			'MODULE_DIR', 'MODULE_WORKING_DIR' {
				if cx.modules > 1 {
					return SkipReason{ kind: .several_modules, detail: s[start..end + 1] }
				}
				out.write_string(cx.root)
			}
			'USER_HOME' {
				cx.machine_values = true
				home := cx.home or {
					return SkipReason{ kind: .path_variable, detail: s[start..end + 1] }
				}
				out.write_string(home)
			}
			else {
				if unknown == .skip {
					return SkipReason{ kind: .path_variable, detail: s[start..end + 1] }
				}
				out.write_string(s[start..end + 1])
			}
		}
		at = end + 1
	}
	out.write_string(s[at..])
	return out.str()
}

fn (mut cx Cx) text(value string) !Field {
	trimmed := value.trim(import_whitespace)
	if trimmed == '' {
		return Field{}
	}
	return Field{ value: cx.expand(&trimmed)!, present: true }
}

fn (mut cx Cx) path(value string) !Field {
	field := cx.text(value)!
	if field.present {
		return Field{ value: file_url_path(&field.value), present: true }
	}
	return field
}

fn (mut cx Cx) words(value string) ![]string {
	return cx.words_quoted(value, .double)!
}

fn (mut cx Cx) words_quoted(value string, quotes Quotes) ![]string {
	field := cx.text(value)!
	return parse_params(&field.value, quotes)
}

fn (mut cx Cx) args(value string, dir &string) ![]string {
	return cx.args_quoted(value, .double, dir)!
}

fn (mut cx Cx) args_quoted(value string, quotes Quotes, dir &string) ![]string {
	fields := cx.words_quoted(value, quotes)!
	mut out := []string{cap: fields.len}
	for field in fields {
		out << path_from(&cx.root, file_url_path(&field), dir)
	}
	return out
}

fn (mut cx Cx) cwd(value string) !(string, ?string) {
	field := cx.path(value)!
	if field.present {
		return working_dir(&cx.root, &field.value)
	}
	return cx.root.clone(), none
}

fn (mut cx Cx) entry(c &El) Entry {
	name := c.attribute('name').trim(import_whitespace)
	cx.machine_values = false
	if name == '' {
		return Entry{ name: name, result: SkipReason{ kind: .invalid } }
	}
	mut ignored := []string{}
	mut members := []string{}
	mut rc := cx.convert(&name, c, mut ignored, mut members) or {
		if err is SkipReason {
			return Entry{ name: name.clone(), result: SkipReason{ kind: err.kind, detail: err.detail.clone() } }
		}
		return Entry{ name: name.clone(), result: SkipReason{ kind: .invalid, detail: err.msg() } }
	}
	rc.extras.local = cx.machine_values
	folder := c.attribute('folderName').trim(import_whitespace)
	if folder != '' {
		rc.extras.folder = folder.clone()
	}
	rc.allow_parallel = c.attribute('singleton') == 'false'
	if c.has_children('method') {
		ignored << 'before launch'
	}
	ignored.sort()
	return Entry{ name: name, result: Found{ config: rc, members: members, ignored: ignored } }
}

fn (mut cx Cx) convert(name &string, c &El, mut ignored []string, mut members []string) !RunConfig {
	kind := c.attribute('type')
	factory := c.attribute('factoryName')
	match kind {
		python { return cx.python(name, c, mut ignored)! }
		django_server { return cx.django_server(name, c, mut ignored)! }
		django_tests { return cx.django_tests(name, c, mut ignored)! }
		python_tests {
			match factory {
				'py.test', 'pytest' { return cx.pytest(name, c, mut ignored)! }
				'Unittests' { return cx.unittest(name, c, mut ignored)! }
				'Doctests' { return cx.doctest(name, c, mut ignored)! }
				else {
					return SkipReason{ kind: .unsupported_type, detail: '${kind} (${factory})' }
				}
			}
		}
		npm { return cx.npm(name, c, mut ignored)! }
		jest, vitest { return cx.js_tests(name, c, kind == vitest, mut ignored)! }
		node { return cx.node(name, c, mut ignored)! }
		shell { return cx.shell(name, c)! }
		application, spring_boot { return cx.java_app(name, c, kind == spring_boot, mut ignored)! }
		jar_application { return cx.jar_app(name, c, mut ignored)! }
		go_application, go_test { return cx.go_config(name, c, kind == go_test)! }
		flutter { return cx.flutter(name, c)! }
		docker { return cx.dockerfile(name, c, mut ignored)! }
		compound {
			for t in c.children_named('toRun') {
				if member := t.attr('name') {
					members << member
				}
			}
			return config(name, 'compound', '', []string{}, none)
		}
		else { return SkipReason{ kind: .unsupported_type, detail: kind.clone() } }
	}
}

fn config(name &string, kind string, command string, args []string, debug ?string) RunConfig {
	return RunConfig{
		name:          name.clone()
		kind:          kind
		command:       command
		args:          args
		debug_adapter: debug
	}
}
