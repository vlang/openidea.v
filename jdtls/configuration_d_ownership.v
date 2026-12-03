module jdtls

import os
import x.json2

pub fn configure_source_paths(mut config LanguageServerConfig, paths ?[]string) {
	if config.name != server_name { return }
	if values := paths {
		config.settings = set_json_path(&config.settings, ['java', 'project', 'sourcePaths'], strings_json(&values))
	}
}

pub fn configure_project_structure(mut config LanguageServerConfig, root &string, server_root &string, structure &ProjectStructureSettings) {
	if config.name != server_name { return }
	mut output_path := ?string(none)
	mut module_output := ''
	mut module_keys := structure.modules.keys()
	module_keys.sort()
	for module in module_keys {
		settings := structure.modules[module] or { continue }
		if path_join(root, &module) == normalize_path(server_root) {
			module_output = settings.compiler_output.trim_space()
			break
		}
	}
	if module_output != '' {
		path := path_join(root, &module_output)
		if relative := strip_path_prefix(&path, server_root) {
			output_path = relative
		} else {
			config.launch_error = 'Java compiler output must be inside its module: ${path}'
		}
	} else {
		output := structure.compiler_output.trim_space()
		if output != '' {
			if is_absolute(&output) {
				if relative := strip_path_prefix(&output, server_root) {
					output_path = relative
				} else {
					config.launch_error = 'Java compiler output must be inside its module: ${output}'
				}
			} else {
				output_path = output.replace('\\', '/')
			}
		}
	}
	mut include := []string{}
	mut sources := map[string]json2.Any{}
	for library in structure.libraries {
		mut classes := []string{}
		mut attachments := []string{}
		for item in library.classes {
			if path := normalize_library(root, &item) { classes << path }
		}
		for item in library.sources {
			if path := normalize_library(root, &item) { attachments << path }
		}
		for class in classes {
			if class !in include { include << class.clone() }
		}
		for i in 0 .. classes.len {
			if i < attachments.len {
				put_json(mut sources, classes[i].clone(), json2.Any(attachments[i].clone()))
			}
		}
	}
	for facet in structure.facets {
		if facet.kind != 'web' || path_join(root, &facet.module) != normalize_path(server_root) {
			continue
		}
		web_root := if facet.web_root.trim_space() == '' {
			'src/main/webapp'
		} else {
			facet.web_root.trim_space()
		}
		if path := normalize_library(root, &web_root) {
			glob := '${path.trim_right('/')}/WEB-INF/lib/**/*.jar'
			if glob !in include { include << glob }
		}
	}
	if output_path == none && include.len == 0 { return }
	mut settings := clone_json(&config.settings)
	if output := output_path {
		settings = set_json_path(&settings, ['java', 'project', 'outputPath'], json2.Any(output.clone()))
	}
	if include.len > 0 {
		existing := json_at(&settings, '/java/project/referencedLibraries') or { json2.Any(json2.Null{}) }
		existing_copy := clone_json(&existing)
		mut libraries := if existing is map[string]json2.Any {
			existing_copy
		} else if existing is []json2.Any {
			object({
				'include': existing_copy
			})
		} else {
			object({
				'include': json2.Any([json2.Any('lib/**/*.jar')])
			})
		}
		previous := get_json(&libraries, 'include') or { json2.Any([]json2.Any{}) }
		mut entries := as_array(&previous)
		for path in include {
			value := json2.Any(path.clone())
			if value !in entries { entries << clone_json(&value) }
		}
		libraries = set_json_path(&libraries, ['include'], json2.Any(entries))
		if sources.len > 0 {
			previous_sources := get_json(&libraries, 'sources') or { object({}) }
			mut attachments := as_object(&previous_sources)
			for class, source in sources {
				put_json(mut attachments, class.clone(), clone_json(&source))
			}
			libraries = set_json_path(&libraries, ['sources'], object(attachments))
		}
		settings = set_json_path(&settings, ['java', 'project', 'referencedLibraries'], libraries)
	}
	config.settings = settings
}

fn normalize_library(root &string, entry &string) ?string {
	trimmed := entry.trim_space()
	if trimmed == '' { return none }
	return path_join(root, &trimmed)
}

pub fn source_paths_removed(current &LanguageServerConfig, next &LanguageServerConfig) bool {
	if current.name != server_name { return false }
	before := all_settings(current)
	after := all_settings(next)
	return json_at(&before, '/java/project/sourcePaths') != none && json_at(&after, '/java/project/sourcePaths') == none
}

pub fn source_trigger(root &string, paths &[]json2.Any) ?string {
	for item in paths {
		path := as_string(item) or { continue }
		start := path_join(root, &path)
		mut budget := WalkBudget{ remaining: 4000 }
		if found := walk_java(&start, 0, mut budget) { return found }
	}
	return none
}

struct WalkBudget {
mut:
	remaining int
}

fn walk_java(path &string, depth int, mut budget WalkBudget) ?string {
	if budget.remaining <= 0 || depth > 32 { return none }
	budget.remaining--
	if os.is_link(*path) { return none }
	if os.is_file(*path) {
		if os.file_ext(*path) == '.java' { return path.clone() }
		return none
	}
	if !os.is_dir(*path) { return none }
	entries := os.ls(*path) or { return none }
	for entry in entries {
		child := path_join(path, &entry)
		if found := walk_java(&child, depth + 1, mut budget) { return found }
		if budget.remaining <= 0 { break }
	}
	return none
}

pub fn compiler_defaults(config &LanguageServerConfig) json2.Any {
	mut metadata := ''
	for argument in config.args {
		arg := argument.trim_string_left('--jvm-arg=')
		prefix := '-Djava.import.generatesMetadataFilesAtProjectRoot='
		if arg.starts_with(prefix) { metadata = arg[prefix.len..].clone() }
	}
	if metadata != 'false' { return object({}) }
	settings := all_settings(config)
	url_value := json_at(&settings, '/java/settings/url') or {
		json_at(&settings, '/settings/java/settings/url') or { return object({}) }
	}
	url := as_string(&url_value) or { return object({}) }
	path := project_path(&url) or { url.clone() }
	prefs := os.read_file(path) or { return object({}) }
	mut options := map[string]json2.Any{}
	for line in prefs.split_into_lines() {
		index := line.index('=') or { continue }
		key := line[..index].trim_space()
		value := line[index + 1..].trim_space()
		if (key in access_options && value in ['error', 'warning', 'info', 'ignore'])
			|| (key in level_options && value in ['1.8', '11', '17', '21', '25']) {
			put_json(mut options, key.clone(), json2.Any(value.clone()))
		}
	}
	return object(options)
}

pub fn cache_owned_maven_settings(root &string) bool {
	pom_name := 'pom.xml'
	settings_name := '.settings'
	pom := path_join(root, &pom_name)
	settings := path_join(root, &settings_name)
	if !os.is_file(pom) { return false }
	// Match Path::try_exists: follow symlinks, permit only a missing path,
	// and suppress updates on permission or other filesystem errors.
	os.stat(settings) or { return err.code() == 2 }
	return false
}
