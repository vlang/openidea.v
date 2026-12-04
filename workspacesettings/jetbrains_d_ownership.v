module workspacesettings

import os

pub const jetbrains_marker = 'IntelliJ IDEA Global Settings'
pub const jetbrains_options = ['options/editor-font.xml', 'options/terminal-font.xml',
	'options/colors.scheme.xml', 'options/code.style.schemes.xml', 'options/editor.xml',
	'options/ide.general.xml', 'options/mac/keymap.xml', 'options/windows/keymap.xml',
	'options/linux/keymap.xml']
pub const jetbrains_read_dirs = [['colors/', '.icls'], ['keymaps/', '.xml'], ['codestyles/', '.xml'],
	['templates/', '.xml'], ['inspection/', '.xml']]
pub const jetbrains_max_text = 4 << 20
pub const jetbrains_plugin_lists = ['installed.txt', 'disabled_plugins.txt']
pub const jetbrains_max_plugins = 500
pub const jetbrains_listed_dirs = ['options', 'options/mac', 'options/windows', 'options/linux',
	'colors', 'keymaps', 'codestyles', 'templates', 'inspection']

pub struct JetBrainsSettings {
pub:
	entries []string
	files   map[string]string
}

pub fn read_jetbrains_settings(path &string) !JetBrainsSettings {
	return if os.is_dir(*path) {
		read_jetbrains_folder(path)!
	} else {
		read_jetbrains_archive(path)!
	}
}

fn is_mapped_jetbrains_file(name &string) bool {
	if *name in jetbrains_options || *name in jetbrains_plugin_lists { return true }
	for pair in jetbrains_read_dirs {
		if name.starts_with(pair[0]) {
			rest := name[pair[0].len..]
			if !rest.contains('/') && rest.ends_with(pair[1]) { return true }
		}
	}
	return false
}

fn real_dir(path &string) bool { return !os.is_link(*path) && os.is_dir(*path) }

fn real_file(path &string) bool { return !os.is_link(*path) && os.is_file(*path) }

fn process_environment(key &string) ?string {
	value := os.getenv(*key)
	return if value.len == 0 { none } else { ?string(value) }
}

fn read_jetbrains_folder(dir &string) !JetBrainsSettings {
	options := os.join_path(*dir, 'options')
	if !real_dir(dir) || !real_dir(&options) { return invalid('not a JetBrains settings folder') }
	mut entries := []string{}
	mut files := map[string]string{}
	for sub in jetbrains_listed_dirs {
		folder := os.join_path(*dir, sub)
		if !real_dir(&folder) { continue }
		mut names := os.ls(folder) or { []string{} }
		names.sort()
		for file in names {
			path := os.join_path(folder, file)
			if !real_file(&path) { continue }
			name := '${sub}/${file}'
			if is_mapped_jetbrains_file(&name) {
				text := bounded_text(&path, true) or { return invalid('${name}: ${err}') }
				files[name.clone()] = text
			}
			entries << name
		}
	}
	disabled := os.join_path(*dir, 'disabled_plugins.txt')
	if real_file(&disabled) {
		text := bounded_text(&disabled, false)!
		files['disabled_plugins.txt'] = text
		entries << 'disabled_plugins.txt'
	}
	mut xdg := true
	$if windows {
		xdg = false
	}
	$if macos {
		xdg = false
	}
	plugins := jetbrains_plugins_dir(dir, xdg, process_environment)
	if real_dir(&plugins) {
		ids := installed_plugin_ids(&plugins)
		if ids.len > 0 {
			files['installed.txt'] = ids.join('\n')
			entries << 'installed.txt'
		}
	}
	return JetBrainsSettings{ entries: entries, files: files }
}

fn jetbrains_plugins_dir(config &string, xdg bool, env fn (&string) ?string) string {
	own := os.join_path(*config, 'plugins')
	if !xdg || os.is_dir(own) { return own }
	home_key := 'HOME'
	config_key := 'XDG_CONFIG_HOME'
	data_key := 'XDG_DATA_HOME'
	home := env(&home_key) or { ''.to_owned() }
	config_env := env(&config_key) or { ''.to_owned() }
	data_env := env(&data_key) or { ''.to_owned() }
	config_root := if config_env != '' {
		config_env.clone()
	} else if home != '' {
		os.join_path(home, '.config')
	} else {
		''.to_owned()
	}
	data_root := if data_env != '' {
		data_env.clone()
	} else if home != '' {
		os.join_path(home, '.local', 'share')
	} else {
		''.to_owned()
	}
	if config_root == '' || data_root == '' { return own }
	vendor := os.dir(*config)
	if vendor == '.' || os.dir(vendor.clone()) != config_root { return own }
	name := os.base(*config)
	if name in ['', '.', '..', '/'] { return own }
	return os.join_path(data_root, os.base(vendor), name)
}

fn jar_files(dir &string) []string {
	mut jars := []string{}
	for name in os.ls(*dir) or { []string{} } {
		path := os.join_path(*dir, name)
		if real_file(&path) && name.ends_with('.jar') { jars << path }
	}
	jars.sort()
	return jars
}

fn installed_plugin_ids(plugins &string) []string {
	mut ids := []string{}
	names := os.ls(*plugins) or { return ids }
	for index, name in names {
		if index >= jetbrains_max_plugins { break }
		path := os.join_path(*plugins, name)
		lib := os.join_path(path, 'lib')
		mut jars := []string{}
		if real_dir(&path) && real_dir(&lib) {
			jars = jar_files(&lib)
		} else if real_file(&path) && name.ends_with('.jar') {
			jars << path.clone()
		} else {
			continue
		}
		for jar in jars {
			if id := plugin_id(&jar) {
				ids << id
				break
			}
		}
	}
	ids.sort()
	mut unique := []string{}
	for id in ids { if unique.len == 0 || unique[unique.len - 1] != id { unique << id.clone() } }
	return unique
}

fn plugin_id(jar &string) ?string {
	mut archive := open_zip(jar) or { return none }
	defer { archive.drop() }
	entry := 'META-INF/plugin.xml'
	archive.open_entry(&entry) or { return none }
	mut text := archive.read_prefix(archive.current) or { return none }
	for {
		start := text.index('<!--') or { break }
		rest := text[start..]
		end := if end := rest.index('-->') { start + end + 3 } else { text.len }
		text = text[..start] + text[end..]
	}
	for name in ['id', 'name'] {
		open := '<${name}>'
		close := '</${name}>'
		start := (text.index(open) or { continue }) + open.len
		rest := text[start..]
		end := (rest.index(close) or { continue }) + start
		body := text[start..end].clone()
		id := rust_trim(&body)
		if id != '' && !id.contains('\n') { return id.clone() }
	}
	return none
}

fn read_jetbrains_archive(path &string) !JetBrainsSettings {
	// Retain filesystem errors independently of an invalid ZIP format.
	mut file := os.open(*path)!
	file.close()
	mut archive := open_zip(path) or { return invalid('not a JetBrains settings archive') }
	defer { archive.drop() }
	mut entries := []string{}
	mut files := map[string]string{}
	for index in 0 .. archive.entries.len {
		name := archive.entries[index].decoded_name.clone()
		if is_mapped_jetbrains_file(&name) {
			text := archive.read_prefix(index) or { return invalid('${name}: ${err}') }
			files[name.clone()] = text
		}
		entries << name
	}
	if jetbrains_marker !in entries { return invalid('not a JetBrains settings archive') }
	return JetBrainsSettings{ entries: entries, files: files }
}
