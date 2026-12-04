module workspacesettings

import coresettings
import encoding.utf8
import os
import sync.arc
import x.json2

pub const ui_locales = ['en', 'zh', 'zh-TW', 'ko', 'fr', 'pl', 'pt', 'es', 'tr', 'ru']
pub const project_file = 'settings.toml'
pub const user_only = [['mcpServer'], ['remoteDevelopment'], ['settingsSync'],
	['editor', 'customSchemes'], ['agentSecurity', 'allowedCommands'], ['agents', 'defaults'],
	['agents', 'newTaskApprovals'], ['agents', 'resumeInterrupted'],
	['agents', 'confirmTerminateOnClose'], ['notifications', 'systemNotifications']]
pub const bundle_format = 'openidea-settings'
pub const bundle_version = u32(1)

pub enum SettingsScope {
	global
	project
}

pub enum ErrorKind {
	invalid_input
	io
}

pub struct SettingsError implements IError {
pub:
	kind   ErrorKind
	detail string
}

pub fn (e &SettingsError) msg() string { return e.detail.clone() }

pub fn (e &SettingsError) code() int { return int(e.kind) }

fn invalid(text string) IError { return SettingsError{ kind: .invalid_input, detail: text } }

// Workspace discovery is a genuine import from the unselected workspace.rs.
// Its adapter must return the already resolved container identity and IPC paths.
pub struct WorkspaceContainer {
pub:
	name     string
	projects []string
}

pub struct WorkspaceLookup {
pub:
	workspace ?WorkspaceContainer
}

pub struct Services {
pub:
	workspace fn (&string) !WorkspaceLookup = missing_workspace
}

fn missing_workspace(_ &string) !WorkspaceLookup {
	return error('workspacesettings: workspace::Workspace::load adapter is not installed')
}

struct StoreState implements Drop {
	global_file  string
	project_file ?string
	services     Services
	effective    chan coresettings.Settings
}

fn (mut s StoreState) drop() {
	_ := <-s.effective
	s.effective.close()
}

pub struct SettingsStore implements IClone, Drop {
	state arc.Arc[StoreState]
}

pub fn (s &SettingsStore) clone() SettingsStore { return SettingsStore{ state: s.state.clone() } }

pub fn (mut s SettingsStore) drop() { s.state.drop() }

pub struct GlobalChange {
pub:
	segments []string
	value    ?json2.Any
}

pub struct SettingsBundle {
pub:
	format   string
	version  u32
	settings string
	storage  map[string]string
}

pub fn ui_locale_for(language &string) string {
	normalized := rust_trim(language).to_lower()
	parts := normalized.split_any('-_.@')
	base := if parts.len > 0 { parts[0] } else { '' }
	if base == 'zh' {
		return if parts.len > 1 && parts[1] in ['tw', 'hk', 'mo', 'hant'] { 'zh-TW' } else { 'zh' }
	}
	return if base in ui_locales { base.clone() } else { 'en' }
}

fn rust_trim(text &string) string {
	return text.trim(' \t\n\v\f\r\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000')
}

pub fn initialize_global_locale(config_dir &string, system_language fn () ?string) ! {
	file := os.join_path(*config_dir, project_file)
	if path_exists(&file)! { return }
	language := system_language() or { ''.to_owned() }
	locale := ui_locale_for(&language)
	text := '[appearance]\nlocale = "${locale}"\n'
	write_atomic(&file, &text, true)!
}

fn starts_path(path &[]string, prefix &[]string) bool {
	if path.len < prefix.len { return false }
	for i in 0 .. prefix.len { if (*path)[i] != (*prefix)[i] { return false } }
	return true
}

fn json_at(value &json2.Any, path &[]string) ?json2.Any {
	if path.len == 0 { return coresettings.j_clone(value) }
	if value is map[string]json2.Any {
		if (*path)[0] !in value { return none }
		child := member(value, &(*path)[0])
		rest := (*path)[1..].clone()
		return json_at(&child, &rest)
	}
	return none
}

fn put_json(mut out map[string]json2.Any, key string, value json2.Any) { out[key] = value }

fn member(value &json2.Any, key &string) json2.Any {
	if value is map[string]json2.Any {
		for name, item in value { if name == *key { return coresettings.j_clone(&item) } }
	}
	panic('missing JSON member ${*key}')
}

fn member_map(value &map[string]json2.Any, key &string) json2.Any {
	for name, item in *value { if name == *key { return coresettings.j_clone(&item) } }
	panic('missing JSON member ${*key}')
}

fn changed_json(value &json2.Any, path &[]string, replacement &json2.Any, remove bool) json2.Any {
	if path.len == 0 { return coresettings.j_clone(replacement) }
	if remove && value !is map[string]json2.Any { return coresettings.j_clone(value) }
	mut out := map[string]json2.Any{}
	if value is map[string]json2.Any {
		for k, v in value { put_json(mut out, k.clone(), coresettings.j_clone(&v)) }
	}
	key := (*path)[0].clone()
	if path.len == 1 {
		if remove {
			out.delete(key)
		} else {
			put_json(mut out, key, coresettings.j_clone(replacement))
		}
	} else {
		if remove && key !in out { return json2.Any(out) }
		child := if key in out { member_map(&out, &key) } else { json2.Any(map[string]json2.Any{}) }
		rest := (*path)[1..].clone()
		put_json(mut out, key, changed_json(&child, &rest, replacement, remove))
	}
	return json2.Any(out)
}

fn user_only_setting(key &string, value &json2.Any) ?string {
	segments := key.split('.')
	for path in user_only {
		if starts_path(&segments, &path) { return path.join('.') }
		if starts_path(&path, &segments) {
			rest := path[segments.len..].clone()
			if _ := json_at(value, &rest) { return path.join('.') }
		}
	}
	return none
}

fn restrict_project_layer(below &json2.Any, layer &json2.Any) json2.Any {
	mut restricted := coresettings.j_clone(layer)
	null := json2.Any(json2.Null{})
	for path in user_only { restricted = changed_json(&restricted, &path, &null, true) }
	blocked_path := ['agentSecurity', 'blockedCommands']
	if inherited := json_at(below, &blocked_path) {
		if blocked := json_at(&restricted, &blocked_path) {
			if inherited is []json2.Any && blocked is []json2.Any {
				mut all := []json2.Any{}
				mut seen := []string{}
				for pattern in inherited {
					all << coresettings.j_clone(&pattern)
					seen << coresettings.j_encode(&pattern)
				}
				for pattern in blocked {
					identity := coresettings.j_encode(&pattern)
					if identity !in seen {
						all << coresettings.j_clone(&pattern)
						seen << identity
					}
				}
				replacement := json2.Any(all)
				restricted = changed_json(&restricted, &blocked_path, &replacement, false)
			}
		}
	}
	for key in ['interpreters', 'hiddenInterpreters', 'hideOtherProjectInterpreters',
		'showInterpreterPaths', 'interpreterPaths'] {
		path := ['languages', 'python', key.clone()]
		restricted = changed_json(&restricted, &path, &null, true)
	}
	return restricted
}

fn defaults_json() json2.Any {
	defaults := coresettings.default_settings()
	return coresettings.encode_settings(&defaults)
}

fn deep_merge(base &json2.Any, layer &json2.Any) json2.Any {
	if base is map[string]json2.Any && layer is map[string]json2.Any {
		mut result := map[string]json2.Any{}
		for k, v in base { put_json(mut result, k.clone(), coresettings.j_clone(&v)) }
		for k, v in layer {
			if k in base {
				existing := member(base, &k)
				put_json(mut result, k.clone(), deep_merge(&existing, &v))
			} else {
				put_json(mut result, k.clone(), coresettings.j_clone(&v))
			}
		}
		return json2.Any(result)
	}
	return coresettings.j_clone(layer)
}

fn normalize_navigation_bar(layer &json2.Any) json2.Any {
	appearance_path := ['appearance']
	appearance := json_at(layer, &appearance_path) or { return coresettings.j_clone(layer) }
	if appearance !is map[string]json2.Any { return coresettings.j_clone(layer) }
	if 'navigationBar' in appearance || 'showNavigationBar' !in appearance {
		return coresettings.j_clone(layer)
	}
	legacy_key := 'showNavigationBar'
	legacy := member_map(&appearance, &legacy_key)
	legacy_path := ['appearance', 'showNavigationBar']
	null := json2.Any(json2.Null{})
	mut result := changed_json(layer, &legacy_path, &null, true)
	if legacy is bool {
		path := ['appearance', 'navigationBar']
		replacement := json2.Any(if legacy { 'statusBar'.to_owned() } else { 'hidden'.to_owned() })
		result = changed_json(&result, &path, &replacement, false)
	}
	return result
}

fn read_layer(file &string) ?json2.Any {
	text := os.read_file(*file) or {
		if err.code() != 2 { eprintln('cannot read ${*file}: ${err}') }
		return none
	}
	return parse_layer(&text) or {
		eprintln('${*file} is not valid TOML, ignoring it: ${err}')
		return none
	}
}

fn removed_theme_in(file &string) ?string {
	layer := read_layer(file) or { return none }
	for key in ['theme', 'preferredLightTheme', 'preferredDarkTheme'] {
		path := ['appearance', key.clone()]
		if id := json_at(&layer, &path) {
			if id is string {
				if id in coresettings.removed_themes { return id.clone() }
			}
		}
	}
	return none
}

fn try_merge(merged &json2.Any, layer &json2.Any) !json2.Any {
	normalized := normalize_navigation_bar(layer)
	mut candidate := coresettings.j_clone(merged)
	path := ['agents', 'mcpServers']
	if servers := json_at(&normalized, &path) {
		if servers is map[string]json2.Any {
			null := json2.Any(json2.Null{})
			for name, _ in servers {
				entry := ['agents', 'mcpServers', name.clone()]
				candidate = changed_json(&candidate, &entry, &null, true)
			}
		}
	}
	result := deep_merge(&candidate, &normalized)
	_ := coresettings.decode_settings(&result) or { return err }
	return result
}

pub fn load(config_dir &string, project_root ?string) SettingsStore {
	return load_with_services(config_dir, project_root, Services{})
}

pub fn load_with_services(config_dir &string, project_root ?string, services Services) SettingsStore {
	global := os.join_path(*config_dir, project_file)
	project := if root := project_root {
		?string(os.join_path(root, '.openidea', project_file))
	} else {
		?string(none)
	}
	effective := chan coresettings.Settings{cap: 1}
	effective <- coresettings.default_settings()
	store := SettingsStore{ state: arc.new(StoreState{ global_file: global, project_file: project, services: services, effective: effective }) }
	_ := store.reload()
	return store
}

pub fn (s &SettingsStore) for_project(root &string) SettingsStore {
	state := s.state.get()
	config := os.dir(state.global_file)
	return load_with_services(&config, root.clone(), state.services)
}

// Own the returned filename, avoiding a reference escaping the shared owner.
pub fn (s &SettingsStore) file(scope SettingsScope) ?string {
	state := s.state.get()
	if scope == .global { return state.global_file.clone() }
	if file := state.project_file { return file.clone() }
	return none
}

struct LayerFile {
	scope SettingsScope
	path  string
}

fn (s &SettingsStore) layers() []LayerFile {
	mut layers := []LayerFile{}
	for scope in [SettingsScope.global, SettingsScope.project] {
		if path := s.file(scope) { layers << LayerFile{ scope: scope, path: path } }
	}
	return layers
}

pub fn (s &SettingsStore) named_removed_theme() ?string {
	layers := s.layers()
	for i := layers.len - 1; i >= 0; i-- {
		if theme := removed_theme_in(&layers[i].path) { return theme }
	}
	return none
}

fn (s &SettingsStore) compute() coresettings.Settings {
	mut merged := defaults_json()
	for layer_file in s.layers() {
		layer := read_layer(&layer_file.path) or { continue }
		restricted := if layer_file.scope == .project {
			restrict_project_layer(&merged, &layer)
		} else {
			coresettings.j_clone(&layer)
		}
		merged = try_merge(&merged, &restricted) or {
			eprintln('${layer_file.path} has invalid settings, ignoring it: ${err}')
			continue
		}
	}
	mut settings := coresettings.decode_settings(&merged) or { coresettings.default_settings() }
	state := s.state.get()
	if project := state.project_file {
		root := os.dir(os.dir(project))
		container := state.services.workspace(&root) or { WorkspaceLookup{} }
		if workspace := container.workspace {
			settings.general.project_name = workspace.name.clone()
			settings.project_structure.content_roots = workspace.projects.clone()
		}
	}
	return settings
}

pub fn (s &SettingsStore) effective() coresettings.Settings {
	state := s.state.get()
	value := <-state.effective
	snapshot := value.clone()
	state.effective <- value
	return snapshot
}

pub fn (s &SettingsStore) read_effective[T](read fn (&coresettings.Settings) T) T {
	state := s.state.get()
	value := <-state.effective
	defer { state.effective <- value }
	return read(&value)
}

pub fn (s &SettingsStore) layer(scope SettingsScope) coresettings.Settings {
	mut merged := defaults_json()
	if file := s.file(scope) {
		if layer := read_layer(&file) {
			restricted := if scope == .project {
				restrict_project_layer(&merged, &layer)
			} else {
				coresettings.j_clone(&layer)
			}
			merged = try_merge(&merged, &restricted) or {
				eprintln('${file} has invalid settings, ignoring it: ${err}')
				defaults_json()
			}
		}
	}
	return coresettings.decode_settings(&merged) or { coresettings.default_settings() }
}

pub fn (s &SettingsStore) set(scope SettingsScope, key &string, value json2.Any) !coresettings.Settings {
	if scope == .project {
		if setting := user_only_setting(key, &value) {
			return invalid('${setting} belongs to user settings')
		}
	}
	segments := key.split('.')
	return s.set_segments(scope, key, &segments, &value)
}

pub fn (s &SettingsStore) set_map_entry(scope SettingsScope, map_key &string, entry &string, value json2.Any) !coresettings.Settings {
	if scope == .project {
		mut object := map[string]json2.Any{}
		put_json(mut object, entry.clone(), coresettings.j_clone(&value))
		wrapped := json2.Any(object)
		if setting := user_only_setting(map_key, &wrapped) {
			return invalid('${setting} belongs to user settings')
		}
	}
	mut segments := map_key.split('.')
	segments << entry.clone()
	key := '${*map_key}.${*entry}'
	return s.set_segments(scope, &key, &segments, &value)
}

fn read_or_empty(file &string) !string {
	text := os.read_file(*file) or {
		if err.code() == 2 { return ''.to_owned() }
		return err
	}
	if !utf8.validate_str(text) { return error('stream did not contain valid UTF-8') }
	return text
}

fn (s &SettingsStore) set_segments(scope SettingsScope, key &string, segments &[]string, value &json2.Any) !coresettings.Settings {
	file := s.file(scope) or { return invalid('no project is open') }
	for segment in *segments {
		if segment == '' { return invalid('invalid settings key "${*key}"') }
	}
	defaults := defaults_json()
	mut cursor := coresettings.j_clone(&defaults)
	mut map_entry := false
	for i, segment in *segments {
		path := [segment.clone()]
		if next := json_at(&cursor, &path) {
			cursor = next
		} else {
			if cursor is map[string]json2.Any {
				if cursor.len == 0 {
					map_entry = i + 1 == segments.len
					break
				}
			}
			return invalid('unknown setting "${*key}"')
		}
	}
	text := read_or_empty(&file)!
	_ := parse_layer(&text) or { return invalid('${file} is not valid TOML; fix it first: ${err}') }
	new_text := set_in_document(&text, segments, value, map_entry)!
	mut merged := defaults_json()
	for layer_file in s.layers() {
		is_target := layer_file.scope == scope
		layer := if is_target {
			parse_layer(&new_text) or { return invalid('invalid settings: ${err}') }
		} else {
			read_layer(&layer_file.path) or { continue }
		}
		restricted := if layer_file.scope == .project {
			restrict_project_layer(&merged, &layer)
		} else {
			coresettings.j_clone(&layer)
		}
		merged = try_merge(&merged, &restricted) or {
			if is_target { return invalid('invalid value for ${*key}: ${err}') }
			continue
		}
	}
	os.mkdir_all(os.dir(file.clone()))!
	write_atomic(&file, &new_text, false)!
	return s.reload()
}

pub fn (s &SettingsStore) global_layer() !json2.Any {
	state := s.state.get()
	text := read_or_empty(&state.global_file)!
	return parse_layer(&text) or { return invalid('${state.global_file} is not valid TOML; fix it first: ${err}') }
}

pub fn (s &SettingsStore) apply_global_changes(changes &[]GlobalChange, write bool) ! {
	state := s.state.get()
	mut text := read_or_empty(&state.global_file)!
	_ := parse_layer(&text) or { return invalid('${state.global_file} is not valid TOML; fix it first: ${err}') }
	for change in changes {
		if change.segments.len == 0 { continue }
		value := if value := change.value {
			coresettings.j_clone(&value)
		} else {
			json2.Any(json2.Null{})
		}
		text = set_in_document(&text, &change.segments, &value, true)!
	}
	defaults := defaults_json()
	layer := parse_layer(&text) or { return invalid('invalid settings: ${err}') }
	_ := try_merge(&defaults, &layer) or { return invalid('invalid settings: ${err}') }
	if write {
		os.mkdir_all(os.dir(state.global_file))!
		write_atomic(&state.global_file, &text, false)!
		_ := s.reload()
	}
}

pub fn (s &SettingsStore) reload() coresettings.Settings {
	settings := s.compute()
	state := s.state.get()
	_ := <-state.effective
	state.effective <- settings.clone()
	return settings
}

pub fn (s &SettingsStore) export_bundle(path &string, storage map[string]string) ! {
	state := s.state.get()
	settings := read_or_empty(&state.global_file)!
	mut values := map[string]json2.Any{}
	for key, value in storage { put_json(mut values, key.clone(), json2.Any(value.clone())) }
	mut bundle := map[string]json2.Any{}
	put_json(mut bundle, 'format', json2.Any(bundle_format.clone()))
	put_json(mut bundle, 'version', json2.Any(u64(bundle_version)))
	put_json(mut bundle, 'settings', json2.Any(settings))
	put_json(mut bundle, 'storage', json2.Any(values))
	value := json2.Any(bundle)
	text := pretty_json(&value, 0)
	write_atomic(path, &text, false)!
}

pub fn (s &SettingsStore) import_bundle(path &string) !(coresettings.Settings, map[string]string) {
	text := os.read_file(*path)!
	bundle := decode_bundle(&text) or { return invalid('not an OpenIDEA settings file: ${err}') }
	if bundle.format != bundle_format || bundle.version > bundle_version {
		return invalid('not an OpenIDEA settings file, or one from a newer version')
	}
	layer := parse_layer(&bundle.settings) or { return invalid('invalid settings: ${err}') }
	defaults := defaults_json()
	_ := try_merge(&defaults, &layer) or { return invalid('invalid settings: ${err}') }
	state := s.state.get()
	os.mkdir_all(os.dir(state.global_file))!
	write_atomic(&state.global_file, &bundle.settings, false)!
	return s.reload(), bundle.storage.clone()
}
