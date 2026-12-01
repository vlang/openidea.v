module tomcatrun

import os
import strconv
import x.json2

fn joined(root &string, path &string) string {
	if os.is_abs_path(*path) { return path.clone() }
	if path.len == 0 { return root.clone() }
	return root.trim_right(os.path_separator) + os.path_separator + *path
}

// Rust Path prefix comparisons normalize separators and interior current-dir
// components only. Parent components remain lexical: they may follow symlinks.
fn lexical_path_components(path &string) []string {
	mut body := path.clone()
	mut components := []string{}
	mut normalize := true
	$if windows {
		normalize = !archive_verbatim(path)
		prefix_len := archive_prefix_length(path)
		if prefix_len > 0 {
			mut prefix := path[..prefix_len].clone()
			if normalize { prefix = prefix.replace('/', '\\') }
			if prefix.len == 2 && archive_drive_at(&prefix, 0) { prefix = prefix.to_upper() }
			if prefix.len == 6 && archive_drive_at(&prefix, 4) {
				prefix = prefix[..4] + prefix[4..].to_upper()
			}
			components << prefix.clone()
			body = path[prefix_len..].clone()
			if !(prefix_len == 2 && archive_drive_at(path, 0)) && normalize {
				components << os.path_separator
			}
		}
		if normalize { body = body.replace('/', '\\') }
	}
	if body.starts_with(os.path_separator) && (components.len == 0 || components.last() != os.path_separator) {
		components << os.path_separator
	}
	for index, component in body.split(os.path_separator) {
		if component == '' { continue }
		if component == '.' && normalize && !(index == 0 && components.len == 0) { continue }
		components << component.clone()
	}
	return components
}

fn path_within(path &string, root &string) bool {
	path_parts := lexical_path_components(path)
	root_parts := lexical_path_components(root)
	if path_parts.len < root_parts.len { return false }
	for index, part in root_parts {
		if path_parts[index] != part { return false }
	}
	return true
}

fn canonical_existing(path &string) !string {
	os.stat(*path) or { return invalid('Cannot resolve ${*path}: ${err.msg()}') }
	return os.real_path(*path)
}

pub fn base_dir(cache &string, id &string) string {
	key := id.bytes().hex()
	return os.join_path(*cache, 'tomcat', key)
}

// Resolve each existing ancestor before consuming '..'; normalizing the whole
// lexical path first would mis-handle a symlink followed by a parent component.
fn canonical_path(path &string) !string {
	mut absolute := if os.is_abs_path(*path) { path.clone() } else { joined(os.getwd(), path) }
	mut resolved := os.path_separator
	mut components := []string{}
	$if windows {
		absolute = absolute.replace('/', '\\')
		if absolute.starts_with('\\\\?\\UNC\\') {
			absolute = '\\\\' + absolute[8..]
		} else if absolute.starts_with('\\\\?\\') {
			absolute = absolute[4..].clone()
		}
		if absolute.starts_with('\\\\') {
			parts := absolute[2..].split('\\')
			if parts.len < 2 { return invalid('Invalid UNC path') }
			resolved = '\\\\' + parts[0] + '\\' + parts[1] + '\\'
			components = parts[2..].clone()
		} else if absolute.len >= 2 && absolute[1] == `:` {
			resolved = absolute[..2] + '\\'
			components = absolute[2..].split('\\')
		} else {
			resolved = os.getwd()[..2] + '\\'
			components = absolute.split('\\')
		}
	} $else {
		components = absolute.split('/')
	}
	for component in components {
		if component == '' || component == '.' { continue }
		if component == '..' {
			resolved = os.dir(resolved)
		} else {
			resolved = os.join_path(resolved, component)
		}
		os.stat(resolved.clone()) or {
			if !is_not_found(err) { return err }
			// NotFound is permitted only for a missing component, not a dangling link.
			if _ := os.lstat(resolved.clone()) { return err }
			continue
		}
		resolved = canonical_existing(&resolved)!
	}
	return resolved
}

fn source_base_dir(root &string, config &RunConfig) !string {
	mut source := config.extras.params['tomcatBase'] or { '' }
	if source.trim_space() == '' {
		source = config.extras.params['tomcatHome'] or { return invalid('Choose a Tomcat installation directory') }
	}
	return canonical_path(joined(root, source.trim_space()))
}

pub fn effective_base_dir(root &string, cache &string, config &RunConfig) !string {
	base := canonical_path(base_dir(cache, &config.id))!
	home := config.extras.params['tomcatHome'] or { return invalid('Choose a Tomcat installation directory') }
	sources := [canonical_path(joined(root, home.trim_space()))!, source_base_dir(root, config)!]
	for source in sources {
		if path_within(&base, &source) || path_within(&source, &base) {
			return invalid('IDE-managed Tomcat runtime directory must not overlap Tomcat home or base directory')
		}
	}
	return base
}

struct OptionalString {
	value ?string
}

fn optional_json_string(values &map[string]json2.Any, key string) !OptionalString {
	value := values[key] or { return OptionalString{} }
	if value is json2.Null { return OptionalString{} }
	if value is string { return OptionalString{ value: value.clone() } }
	return invalid('Invalid Tomcat deployments: ${key} must be a string or null')
}

// serde rejects duplicate declared fields, including a first null value.
// Inspect keys before the dynamic JSON tree folds duplicate object entries.
fn validate_extra_keys(raw &string) ! {
	mut stack := []u8{}
	mut seen := map[string]bool{}
	mut index := 0
	for index < raw.len {
		ch := (*raw)[index]
		if ch == `"` {
			start := index
			index++
			for index < raw.len {
				if (*raw)[index] == `\\` {
					index += 2
					continue
				}
				if (*raw)[index] == `"` {
					index++
					break
				}
				index++
			}
			mut after := index
			for after < raw.len && (*raw)[after] in [` `, `\t`, `\r`, `\n`] { after++ }
			if stack.len == 2 && stack[0] == `[` && stack[1] == `{` && after < raw.len && (*raw)[after] == `:` {
				key := json2.decode[string](raw[start..index].clone(), strict: true)!
				if key in deployment_keys || key == 'module' {
					if key in seen {
						return invalid('Invalid Tomcat deployments: duplicate field ${key}')
					}
					seen[key] = true
				}
			}
			continue
		}
		if ch in [`[`, `{`] {
			if stack.len == 1 && stack[0] == `[` && ch == `{` { seen = map[string]bool{} }
			stack << ch
		} else if ch in [`]`, `}`] && stack.len > 0 {
			stack.delete_last()
		}
		index++
	}
}

fn decode_extra(raw &string) ![]ExtraDeployment {
	value := json2.decode[json2.Any](*raw) or { return invalid('Invalid Tomcat deployments: ${err.msg()}') }
	if value !is []json2.Any { return invalid('Invalid Tomcat deployments: expected an array') }
	validate_extra_keys(raw)!
	mut extras := []ExtraDeployment{}
	for item in value {
		if item !is map[string]json2.Any {
			return invalid('Invalid Tomcat deployments: expected an object')
		}
		extras << ExtraDeployment{
			deployment:         optional_json_string(&item, 'deployment')!.value
			artifact:           optional_json_string(&item, 'artifact')!.value
			artifact_name:      optional_json_string(&item, 'artifactName')!.value
			deployment_path:    optional_json_string(&item, 'deploymentPath')!.value
			context_path:       optional_json_string(&item, 'contextPath')!.value
			context_descriptor: optional_json_string(&item, 'contextDescriptor')!.value
			module_path:        optional_json_string(&item, 'module')!.value
		}
	}
	return extras
}

pub fn deployment_configs(config &RunConfig) ![]RunConfig {
	mut configs := [config.clone()]
	raw := config.extras.params['extraDeployments'] or { return configs }
	if raw.trim_space() == '' { return configs }
	extras := decode_extra(&raw)!
	for i, extra in extras {
		mut sub := config.clone()
		sub.extras.params.delete('extraDeployments')
		for key in deployment_keys { sub.extras.params.delete(key) }
		values := [extra.deployment, extra.artifact, extra.artifact_name, extra.deployment_path,
			extra.context_path, extra.context_descriptor]
		for n, value in values {
			if text := value {
				if text != '' { sub.extras.params[deployment_keys[n]] = text.clone() }
			}
		}
		sub.extras.params['deploymentIndex'] = (i + 1).str()
		sub.cwd = none
		if module_path := extra.module_path {
			if module_path != '' { sub.cwd = module_path.clone() }
		}
		configs << sub
	}
	return configs
}

pub fn state_dir(base &string, config &RunConfig) string {
	raw := config.extras.params['deploymentIndex'] or { return base.clone() }
	if raw != raw.trim_space() { return base.clone() }
	index := strconv.parse_uint(raw, 10, 32) or { return base.clone() }
	if index == 0 { return base.clone() }
	return os.join_path(*base, 'deployments', index.str())
}

pub fn context_name(context &string) !string {
	if context.len == 0 || *context == '/' { return 'ROOT' }
	mut valid := context.starts_with('/') && !context.ends_with('/')
	if valid {
		for component in context[1..].split('/') {
			if component == '' || component in ['.', '..'] {
				valid = false
				break
			}
			for r in component.runes() {
				if r !in [`-`, `_`] && !context_alphanumeric_rune(r) {
					valid = false
					break
				}
			}
		}
	}
	if !valid {
		return invalid('Context path must start with / and contain only letters, digits, /, - or _')
	}
	return context[1..].replace('/', '#')
}

fn module_dir(root &string, module_path &string) string {
	if module_path.len == 0 { return root.clone() }
	return joined(root, module_path)
}

fn gradle_module_dir(dir &string, path &string) string {
	rel := path.trim_left(':').replace(':', '/')
	if rel == '' { return dir.clone() }
	if dir.len == 0 { return rel }
	return joined(dir, &rel)
}

fn artifact_gradle_dir(root &string, rest &string) string {
	mut gradle_dir := ''
	mut gradle_path := ''
	value := json2.decode[json2.Any](rest.clone()) or { json2.Any(json2.Null{}) }
	if value is []json2.Any {
		if value.len == 2 && value[0] is string && value[1] is string {
			gradle_dir = value[0].str()
			gradle_path = value[1].str()
			return joined(root, gradle_module_dir(&gradle_dir, &gradle_path))
		}
	}
	if rest.trim(':') != '' { return joined(root, gradle_module_dir(''.to_owned(), rest)) }
	return root.clone()
}

fn artifact_maven_dir(root &string, pom &string) string {
	if pom.contains('/') || pom.contains(os.path_separator) { return joined(root, os.dir(*pom)) }
	return root.clone()
}

fn artifact_module_dir(root &string, config &RunConfig) string {
	if cwd := config.cwd { return module_dir(root, &cwd) }
	if 'artifact' !in config.extras.params { return root.clone() }
	id := config.extras.params['artifact'].clone()
	if id.starts_with('maven:') {
		return artifact_maven_dir(root, id['maven:'.len..])
	}
	if id.starts_with('gradle:') {
		return artifact_gradle_dir(root, id['gradle:'.len..])
	}
	return root.clone()
}
