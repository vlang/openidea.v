module coresettings

import os
import strconv
import x.json2

pub const removed_themes = {
	'one-light': 'light'
	'one-dark':  'dark'
}
pub const default_mcp_port = u16(26371)
pub const default_mcp_address = '127.0.0.1'
pub const target_prefix = 'target:'
pub const biome_languages = ['css', 'graphql', 'javascript', 'javascriptreact', 'typescript',
	'typescriptreact', 'json', 'jsonc']
// Imported constant from ide-core/src/ignored.rs at the same pinned revision.
pub const default_ignored_names = ['*.pyc', '*.pyo', '*.rbc', '*.yarb', '*~', '.DS_Store', '.git',
	'.hg', '.jj', '.ropeproject', '.svn', 'CVS', '__pycache__', '_svn', 'vssver.scc', 'vssver2.scc',
	'Thumbs.db', 'desktop.ini']

pub fn default_keymap() string {
	$if macos {
		return 'intellij-macos'
	}
	return 'intellij-windows'
}

pub fn default_true() bool { return true }

pub fn default_terminal_completion() string { return 'longRunning'.to_owned() }

pub fn default_terminal_threshold_seconds() u32 { return 10 }

pub fn theme_id(value &json2.Any) !string {
	id := decode_string(value) or { return err }
	return match id {
		'one-light' { 'light'.to_owned() }
		'one-dark' { 'dark'.to_owned() }
		else { id }
	}
}

// Serde's field-specific tolerant reader keeps only nested string-valued options.
pub fn agent_defaults(value &json2.Any) map[string]map[string]string {
	mut out := map[string]map[string]string{}
	if value is map[string]json2.Any {
		for agent, options in value {
			if options is map[string]json2.Any {
				mut values := map[string]string{}
				for key, item in options {
					if item is string { values[key.clone()] = item.clone() }
				}
				out[agent.clone()] = values
			}
		}
	}
	return out.clone()
}

// Supporting editor-settings deserializer; this is data normalization only.
pub fn labels(value &json2.Any) map[string]string {
	mut out := map[string]string{}
	if value is map[string]json2.Any {
		for key, item in value { if item is string { out[key.clone()] = item.clone() } }
	}
	return out.clone()
}

pub fn (window NetworkRetryWindow) minutes() u32 {
	return match window {
		.off { 0 }
		.minutes15 { 15 }
		.hour1 { 60 }
		.hours4 { 240 }
		.hours24 { 1440 }
	}
}

pub fn (settings &LanguageServerSettings) is_custom() bool { return settings.languages.len > 0 }

// The native API returns an owned trimmed string, avoiding a view into mutable settings.
pub fn (settings &Settings) tool_path(command &string) ?string {
	if tool := settings.tools[*command] {
		path := rust_trim(tool.path)
		if path.len > 0 { return path.clone() }
	}
	return none
}

// A formatter snapshot is independently owned; changing it never mutates settings.
pub fn (settings &LanguagesSettings) formatter(tool ExternalFormatter) ExternalFormatterSettings {
	return match tool {
		.prettier { settings.prettier.clone() }
		.oxfmt { settings.oxfmt.clone() }
		.biome { settings.biome.clone() }
		.dprint { settings.dprint.clone() }
		.ruff { settings.ruff.clone() }
		.black { settings.black.clone() }
	}
}

pub fn (tool ExternalFormatter) name() string {
	return match tool {
		.prettier { 'prettier' }
		.oxfmt { 'oxfmt' }
		.biome { 'biome' }
		.dprint { 'dprint' }
		.ruff { 'ruff' }
		.black { 'black' }
	}
}

pub fn (settings &PythonSettings) run_target() ?string {
	interpreter := rust_trim(settings.interpreter)
	if !interpreter.starts_with(target_prefix) { return none }
	id := rust_trim(interpreter[target_prefix.len..])
	if id.len == 0 { return none }
	return id.clone()
}

pub fn (settings &MavenSettings) profiles(choices &[]string) []string {
	mut profiles := []string{}
	for item in settings.active_profiles.split(',') {
		profile := rust_trim(item)
		if profile.len > 0 && profile !in profiles { profiles << profile.clone() }
	}
	for item in choices {
		profile := rust_trim(item)
		if profile.len > 0 && profile !in profiles { profiles << profile.clone() }
	}
	mut excluded := []string{}
	for item in profiles {
		if item.starts_with('!') || item.starts_with('-') { excluded << item[1..].clone() }
	}
	mut out := []string{}
	for item in profiles { if item !in excluded { out << item.clone() } }
	return out.clone()
}

pub fn (settings &MavenSettings) thread_count() ?string {
	value := rust_trim(settings.threads)
	number := if value.ends_with('C') { value[..value.len - 1] } else { value }
	pieces := number.split('.')
	if pieces.len > 2 { return none }
	for part in pieces {
		if part.len == 0 { return none }
		for c in part { if c < `0` || c > `9` { return none } }
	}
	numeric := strconv.atof64(number) or { return none }
	if numeric <= 0 { return none }
	return value.clone()
}

// Rust Path comparison removes empty and interior '.' components but does not
// resolve '..', touch disk, canonicalize symlinks or compare only basenames.
fn comparable_path(path &string) string {
	mut text := path.clone()
	$if windows {
		text = text.replace('\\', '/')
	}
	absolute := text.starts_with('/')
	mut parts := []string{}
	for part in text.split('/') {
		if part.len == 0 { continue }
		if part == '.' && (absolute || parts.len > 0) { continue }
		parts << part.clone()
	}
	return (if absolute { '/' } else { '' }) + parts.join('/')
}

fn joined_module(root &string, key &string) string {
	if os.is_abs_path(*key) { return comparable_path(key) }
	mut prefix := root.clone()
	$if windows {
		prefix = prefix.trim_right('/\\')
	} $else {
		prefix = prefix.trim_right('/')
	}
	joined := if root.len == 0 { key.clone() } else { prefix + '/' + *key }
	return comparable_path(&joined)
}

pub fn (settings &ProjectStructureSettings) module_settings(root &string, module_path &string) ?ModuleStructureSettings {
	wanted := comparable_path(module_path)
	mut keys := settings.modules.keys()
	keys.sort()
	for key in keys {
		if joined_module(root, &key) == wanted { return settings.modules[key].clone() }
	}
	return none
}

pub fn (settings &ProjectStructureSettings) exclude_file_patterns() []string {
	mut out := []string{}
	for pattern in settings.exclude_files.split(';') {
		trimmed := rust_trim(pattern)
		if trimmed.len > 0 { out << trimmed.clone() }
	}
	return out.clone()
}

pub fn (settings &Settings) file_excludes() []string {
	mut out := settings.files.exclude.clone()
	for name in settings.files.ignored_names {
		if rust_trim(name).len > 0 { out << name.clone() }
	}
	for pattern in settings.project_structure.exclude_file_patterns() {
		if !pattern.contains('/') { out << pattern.clone() }
	}
	return out.clone()
}

pub fn (settings &Settings) exclude_globs() []string {
	mut out := settings.file_excludes()
	for directory in settings.project_structure.excluded {
		trimmed := rust_trim(directory).trim('/')
		if trimmed.len > 0 { out << '/' + trimmed }
	}
	return out.clone()
}

pub interface IgnoredNames {
	is_ignored_name(name &string) bool
	is_ignored_path(path &string) bool
}

pub interface IgnoredNamesFactory {
	create(patterns &[]string) !IgnoredNames
}

pub struct MissingIgnoredNamesFactory {}

pub fn (factory MissingIgnoredNamesFactory) create(patterns &[]string) !IgnoredNames {
	return error('ide_core::ignored::IgnoredNames matcher is unavailable; install a native IgnoredNamesFactory')
}

pub fn (settings &Settings) ignored_names(factory &IgnoredNamesFactory) !IgnoredNames {
	return factory.create(&settings.files.ignored_names) or { return err }
}

// Rust str::trim follows Unicode White_Space, broader than V trim_space.
fn rust_whitespace(c rune) bool {
	return (c >= 0x09 && c <= 0x0d) || c == 0x20 || c == 0x85 || c == 0xa0 || c == 0x1680 || (c >= 0x2000 && c <= 0x200a) || c == 0x2028 || c == 0x2029 || c == 0x202f || c == 0x205f || c == 0x3000
}

fn rust_trim(value &string) string {
	runes := value.runes()
	mut first := 0
	mut last := runes.len
	for first < last && rust_whitespace(runes[first]) { first++ }
	for last > first && rust_whitespace(runes[last - 1]) { last-- }
	return runes[first..last].string()
}
