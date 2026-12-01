module languageregistry

import languagemarkers
import os
import sync.arc

pub struct LanguageRegistry implements IClone, Drop {
	cell arc.Arc[RegistryCell]
}

struct RegistryCell implements Drop {
	data chan RegistryData
}

struct RegistryData {
	base []LanguageConfig
mut:
	plugins    ?PluginLanguages
	file_types FileTypes
	state      arc.Arc[State]
}

struct State {
	languages        []LanguageConfig
	tables           Tables
	plugins_revision u64
}

pub fn load(user_dir ?string) !LanguageRegistry {
	mut configs := []LanguageConfig{cap: builtin_definitions.len}
	for definition in builtin_definitions {
		cfg := parse(&definition.source) or {
			return error('languages/${definition.name}.toml: ${err}')
		}
		configs << cfg
	}
	if dir := user_dir {
		if os.is_dir(dir) {
			for name in os.ls(dir) or { return err } {
				if os.file_ext(name) != '.toml' {
					continue
				}
				path := os.join_path(dir, name)
				src := os.read_file(path) or {
					eprintln('ignoring ${path}: ${err}')
					continue
				}
				cfg := parse(&src) or {
					eprintln('ignoring ${path}: ${err}')
					continue
				}
				configs << cfg
			}
		}
	}
	return from_configs(configs)
}

// Later definitions replace earlier definitions of the same id in place.
pub fn from_configs(configs []LanguageConfig) LanguageRegistry {
	mut base := []LanguageConfig{cap: configs.len}
	mut indexes := map[string]int{}
	for config in configs {
		if index := indexes[config.id] {
			base[index] = config.clone()
		} else {
			indexes[config.id] = base.len
			base << config.clone()
		}
	}
	files := FileTypes{}
	current := build(&base, &files, &[]LanguageConfig{}, 0)
	data := chan RegistryData{cap: 1}
	data <- RegistryData{ base: base, file_types: files, state: current }
	return LanguageRegistry{ cell: arc.new(RegistryCell{ data: data }) }
}

pub fn (r &LanguageRegistry) clone() LanguageRegistry {
	return LanguageRegistry{ cell: r.cell.clone() }
}

pub fn (mut r LanguageRegistry) drop() {
	r.cell.drop()
}

fn (mut c RegistryCell) drop() {
	data := <-c.data
	drop_owned(data)
	c.data.close()
}

pub fn (r &LanguageRegistry) attach_plugins(plugins &PluginLanguages) {
	cell := r.cell.get()
	mut data := <-cell.data
	defer { cell.data <- data }
	if data.plugins != none {
		eprintln('plugin languages are already attached')
		return
	}
	data.plugins = plugins.clone()
}

// fork shares the plugin overlay and resets the project-specific associations.
pub fn (r &LanguageRegistry) fork() LanguageRegistry {
	cell := r.cell.get()
	data := <-cell.data
	defer { cell.data <- data }
	return fork_registry(&data)
}

fn fork_registry(data &RegistryData) LanguageRegistry {
	forked := from_configs(data.base.clone())
	if plugins := data.plugins {
		forked.attach_plugins(&plugins)
	}
	return forked
}

fn (r &LanguageRegistry) state() arc.Arc[State] {
	cell := r.cell.get()
	mut data := <-cell.data
	defer { cell.data <- data }
	if plugins := data.plugins {
		if overlay := plugins.snapshot_since(data.state.get().plugins_revision) {
			data.state = build(&data.base, &data.file_types, &overlay.configs, overlay.revision)
		}
	}
	return data.state.clone()
}

fn build(base &[]LanguageConfig, files &FileTypes, plugins &[]LanguageConfig, revision u64) arc.Arc[State] {
	mut languages := base.clone()
	mut ids := map[string]bool{}
	mut extensions := map[string]bool{}
	mut names := map[string]bool{}
	for cfg in base {
		ids[cfg.id] = true
		for ext in cfg.extensions {
			extensions[ext.to_lower_ascii()] = true
		}
		for name in cfg.filenames {
			names[name] = true
		}
	}
	for cfg in plugins {
		if cfg.id in ids {
			continue
		}
		mut effective := cfg.clone()
		mut accepted_extensions := []string{}
		mut accepted_names := []string{}
		for ext in cfg.extensions {
			if ext.to_lower_ascii() !in extensions {
				accepted_extensions << ext.clone()
			}
		}
		for name in cfg.filenames {
			if name !in names {
				accepted_names << name.clone()
			}
		}
		effective.extensions = accepted_extensions
		effective.filenames = accepted_names
		ids[cfg.id] = true
		languages << effective
	}
	mut tables := Tables{}
	build_tables(&languages, files, mut tables)
	return arc.new(State{ languages: languages, tables: tables, plugins_revision: revision })
}

pub fn (r &LanguageRegistry) snapshot() LanguageRegistry {
	cell := r.cell.get()
	data := <-cell.data
	defer { cell.data <- data }
	snapshot := fork_registry(&data)
	snapshot.set_file_types(data.file_types.clone())
	return snapshot
}

pub fn (r &LanguageRegistry) set_file_types(files FileTypes) bool {
	cell := r.cell.get()
	mut data := <-cell.data
	defer { cell.data <- data }
	if files.equal(&data.file_types) {
		return false
	}
	mut overlay := PluginSnapshot{}
	if plugins := data.plugins {
		if current := plugins.snapshot_since(0) {
			overlay = current
		}
	}
	data.state = build(&data.base, &files, &overlay.configs, overlay.revision)
	data.file_types = files
	return true
}

pub fn (r &LanguageRegistry) all() []LanguageConfig {
	mut owner := r.state()
	defer { owner.drop() }
	return owner.get().languages.clone()
}

pub fn (r &LanguageRegistry) get(id &string) ?LanguageConfig {
	mut owner := r.state()
	defer { owner.drop() }
	state := owner.get()
	for i in 0 .. state.languages.len {
		cfg := &state.languages[i]
		if cfg.id == *id {
			return cfg.clone()
		}
	}
	return none
}

pub fn (r &LanguageRegistry) framework_ui_mode(language &string, path &string, project ?string) ?string {
	mut owner := r.state()
	defer { owner.drop() }
	bounded := project != none
	root := project or { '' }
	spelling := languagemarkers.project_spelling(path, optional_project(bounded, &root))
	state := owner.get()
	for i in 0 .. state.languages.len {
		cfg := &state.languages[i]
		if cfg.id != *language {
			continue
		}
		for j in 0 .. cfg.framework_ui_modes.len {
			framework := &cfg.framework_ui_modes[j]
			if languagemarkers.marked_root(optional_project(bounded, &root), &spelling, &framework.root_markers) != none {
				return framework.ui_mode.clone()
			}
		}
		break
	}
	return none
}

fn optional_project(bounded bool, root &string) ?string {
	if bounded {
		return root.clone()
	}
	return none
}

pub fn (r &LanguageRegistry) is_framework_marker(path &string) bool {
	mut owner := r.state()
	defer { owner.drop() }
	state := owner.get()
	for i in 0 .. state.languages.len {
		cfg := &state.languages[i]
		for mode in cfg.framework_ui_modes {
			for marker in mode.root_markers {
				if languagemarkers.is_marker_path(path, &marker) {
					return true
				}
			}
		}
		for files in cfg.framework_files {
			for marker in files.root_markers {
				if languagemarkers.is_marker_path(path, &marker) {
					return true
				}
			}
		}
	}
	return false
}

pub fn (r &LanguageRegistry) detect(path &string, first_line ?string) string {
	mut owner := r.state()
	defer { owner.drop() }
	state := owner.get()
	tables := &state.tables
	if index := tables.overrides[*path] {
		return state.languages[index].id.clone()
	}
	name := os.base(*path)
	if index := tables.by_name[name] {
		return state.languages[index].id.clone()
	}
	for glob in tables.name_globs {
		if wildcard_match(&glob.text, &name) {
			return state.languages[glob.index].id.clone()
		}
	}
	for strict in [true, false] {
		for i in 0 .. state.languages.len {
			cfg := &state.languages[i]
			for j in 0 .. cfg.framework_files.len {
				framework := &cfg.framework_files[j]
				if framework.root_marker_in_parent == strict && is_framework_file(framework, path) {
					return cfg.id.clone()
				}
			}
		}
	}
	lowered := name.to_lower_ascii()
	for i, ch in lowered {
		if ch == `.` {
			if index := tables.by_ext[lowered[i + 1..]] {
				return state.languages[index].id.clone()
			}
		}
	}
	if line := first_line {
		for entry in tables.hashbangs {
			if hashbang_runs(&line, &entry.text) {
				return state.languages[entry.index].id.clone()
			}
		}
		for entry in tables.first_line {
			if entry.expression.find(line.clone()) != none {
				return state.languages[entry.index].id.clone()
			}
		}
	}
	return 'plaintext'
}

fn is_framework_file(files &FrameworkFiles, path &string) bool {
	ext := os.file_ext(*path).trim_left('.').to_lower_ascii()
	if ext == '' {
		return false
	}
	mut supported := false
	for candidate in files.extensions {
		if candidate.to_lower_ascii() == ext {
			supported = true
			break
		}
	}
	if !supported {
		return false
	}
	mut dir := languagemarkers.parent(path)
	for {
		next := languagemarkers.parent(&dir)
		if os.base(dir.clone()) == files.folder {
			if !files.root_marker_in_parent {
				return languagemarkers.marked_root(none, &dir, &files.root_markers) != none
			}
			if next != dir && languagemarkers.marked_root(next.clone(), &next, &files.root_markers) != none {
				return true
			}
		}
		if next == dir {
			break
		}
		dir = next
	}
	return false
}
