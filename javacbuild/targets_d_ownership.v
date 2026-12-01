module javacbuild

import maven
import os

fn path_text(path &string) string {
	$if windows {
		return path.replace('\\', '/')
	} $else {
		return path.clone()
	}
}

fn child_path(root &string, path &string) string {
	if os.is_abs_path(*path) {
		return path.clone()
	}
	if *path == '' {
		return root.clone()
	}
	return os.join_path(*root, *path)
}

// Returns a component-relative spelling. The empty string represents root itself.
fn relative_under(root &string, path &string) ?string {
	base := path_text(root).trim_right('/')
	value := path_text(path)
	if value == base || (base == '' && value == '/') {
		return ''
	}
	if base == '' && *root == '' {
		if !os.is_abs_path(*path) {
			return value.clone()
		}
		return none
	}
	prefix := base + '/'
	if value.starts_with(prefix) {
		return value[prefix.len..]
	}
	return none
}

fn rel_str(root &string, path &string) string {
	if relative := relative_under(root, path) {
		return relative.replace('\\', '/')
	}
	return path.replace('\\', '/')
}

fn java_output(module_path &string, test bool) string {
	return os.join_path(*module_path, 'target', if test { 'test-classes' } else { 'classes' })
}

pub fn single_file_target(root &string, model &BuildModel, file &string) !SingleFileTarget {
	is_java_file(file) or { return err }
	if resolved := model.maven {
		relative := rel_str(root, file)
		mut best := -1
		mut length := -1
		for index, project in resolved.projects {
			if project.dir.len >= length && (project.dir == '' || relative == project.dir
				|| relative.starts_with(project.dir + '/')) {
				best = index
				length = project.dir.len
			}
		}
		if best >= 0 && resolved.projects[best].packaging != 'pom' {
			project := &resolved.projects[best]
			test := is_test_source(&relative)
			module_path := child_path(root, &project.dir)
			return make_target(root, &resolved, project, &module_path, test)
		}
	}
	return problem(.not_found, 'no linked Maven project found for module')
}

fn module_target(root &string, model &BuildModel, module_path &string, test bool) !SingleFileTarget {
	if resolved := model.maven {
		absolute := child_path(root, module_path)
		for index in 0 .. resolved.projects.len {
			project := &resolved.projects[index]
			if child_path(root, &project.dir) == absolute {
				return make_target(root, &resolved, project, &absolute, test)
			}
		}
	}
	return problem(.not_found, 'no linked Maven project found for module')
}

fn make_target(root &string, model &maven.MavenModel, project &maven.MavenProject, module_path &string, test bool) !SingleFileTarget {
	index := reactor_root(model, &project.dir) or {
		return problem(.not_found, 'no linked Maven reactor found for module')
	}
	top := &model.projects[index]
	top_path := child_path(root, &top.dir)
	relative := relative_under(&top_path, module_path) or { '' }
	return SingleFileTarget{
		module:       module_path.clone()
		test:         test
		out_dir:      java_output(module_path, test)
		pl:           relative.replace('\\', '/')
		java_version: project.java_version
		top:          top.clone()
	}
}

fn reactor_projects(model &maven.MavenModel, top int) []int {
	mut pending := [top]
	mut seen := map[string]bool{}
	mut projects := []int{}
	for pending.len != 0 {
		index := pending.pop()
		project := &model.projects[index]
		if project.pom in seen {
			continue
		}
		seen[project.pom] = true
		projects << index
		for child in 0 .. model.projects.len {
			if model.projects[child].pom in project.modules {
				pending << child
			}
		}
	}
	return projects
}

fn reactor_root(model &maven.MavenModel, module_path &string) ?int {
	for index in 0 .. model.projects.len {
		if model.projects[index].aggregated {
			continue
		}
		for member in reactor_projects(model, index) {
			if model.projects[member].dir == *module_path {
				return index
			}
		}
	}
	return none
}

fn launch_project_indices(root &string, model &maven.MavenModel, target &SingleFileTarget) []int {
	relative := rel_str(root, &target.module)
	top := reactor_root(model, &relative) or { return []int{} }
	reactor := reactor_projects(model, top)
	mut first := -1
	for i in reactor {
		if model.projects[i].dir == relative {
			first = i
			break
		}
	}
	if first < 0 {
		return []
	}
	mut pending := [first]
	mut order := []int{}
	mut seen := map[string]bool{}
	for pending.len > 0 {
		index := pending.pop()
		project := &model.projects[index]
		if project.pom in seen {
			continue
		}
		seen[project.pom] = true
		order << index
		for j in 0 .. project.dependencies.len {
			dep := &project.dependencies[j]
			if !dep.resolved() || (dep.scope == 'test' && (!target.test || index != first)) {
				continue
			}
			for entry in reactor {
				candidate := &model.projects[entry]
				if candidate.group_id != dep.group_id || candidate.artifact_id != dep.artifact_id {
					continue
				}
				if version := dep.version {
					if candidate.version != version {
						continue
					}
				}
				pending << entry
				break
			}
		}
	}
	return order
}
