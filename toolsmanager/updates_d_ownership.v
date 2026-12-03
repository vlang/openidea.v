module toolsmanager

import time
import toolregistry

struct UpdateTask {
	name    string
	method  toolregistry.Method
	current string
}

struct UpdateResult {
	values []ToolUpdate
}

pub fn (t &Tools) updates(cancel &CancellationToken) ![]ToolUpdate {
	mut jobs := []UpdateTask{}
	for i in 0 .. toolregistry.tools.len {
		spec := &toolregistry.tools[i]
		method := t.install_method(spec)
		if current := t.installed_version(spec, &method) {
			jobs << UpdateTask{ name: spec.name.clone(), method: clone_method(&method), current: current.clone() }
		}
	}
	tasks := jobs
	mut replies := []chan UpdateResult{}
	for i in 0 .. tasks.len {
		reply := chan UpdateResult{cap: 1}
		replies << reply
		job := &tasks[i]
		spawn update_worker(t.for_method(&job.method), UpdateTask{ name: job.name.clone(), method: clone_method(&job.method), current: job.current.clone() }, cancel.clone(), reply)
	}
	mut out := []ToolUpdate{}
	for reply in replies {
		result := <-reply
		for i in 0 .. result.values.len { out << result.values[i].clone() }
	}
	if cancel.is_cancelled() { return cancelled() }
	return out
}

fn update_worker(tools Tools, job UpdateTask, cancellation CancellationToken, reply chan UpdateResult) {
	mut t := tools
	defer { t.drop() }
	mut cancel := cancellation
	defer { cancel.drop() }
	mut values := []ToolUpdate{}
	if latest := t.latest_version(&job.method, &cancel) {
		if version := latest.value {
			if version != job.current {
				values << ToolUpdate{ name: job.name.clone(), current: job.current.clone(), latest: version.clone() }
			}
		}
	}
	reply <- UpdateResult{ values: values }
}

fn (t &Tools) installed_version(spec &toolregistry.ToolSpec, method &toolregistry.Method) ?string {
	match method {
		toolregistry.Release {
			dir := managed_bin_dir(&t.root_path, spec, t.platform) or { return none }
			t.exe_in(&dir, &spec.commands[0]) or { return none }
			manifest := t.manifest(&spec.name) or { return none }
			if manifest.version != none { return manifest.version.clone() }
			return none
		}
		toolregistry.Npm {
			if method.packages.len > 0 && npm_name(&method.packages[0]) == method.packages[0] {
				return t.npm_package_version(&method.packages[0])
			}
		}
		else {}
	}
	return none
}

fn (t &Tools) npm_view(manager &NpmManager, package &string, extra &[]string) ?RunResult {
	mut c := t.command(&manager.program)
	c.args = ['view', package.clone(), 'version']
	c.args << extra.clone()
	c.cwd = t.root_path.clone()
	return t.quiet(&c, 60 * time.second)
}

fn (t &Tools) latest_version(method &toolregistry.Method, cancel &CancellationToken) !StringOption {
	match method {
		toolregistry.Release {
			http := t.http()!
			latest := t.resolve_release(&http, &method.source, &method.assets, cancel)!
			return StringOption{ value: latest.version.clone() }
		}
		toolregistry.Npm {
			manager := t.npm_manager()!
			result := t.npm_view(&manager, &method.packages[0], []string{}) or { return latest_npm_error(&method.packages[0]) }
			mut output := ?string(none)
			if result.ok {
				output = result.output.clone()
			} else if !t.downloads.configured_registries_only && t.host().npm_registry_miss(&result.output) {
				extra := t.host().npm_public_registry_args([method.packages[0].clone()], manager.pnpm)
				if retry := t.npm_view(&manager, &method.packages[0], &extra) {
					if retry.ok { output = retry.output.clone() }
				}
			}
			if text := output {
				rows := text.split_into_lines()
				for i := rows.len - 1; i >= 0; i-- {
					if rows[i].trim_space() != '' {
						return StringOption{ value: rows[i].trim_space().clone() }
					}
				}
				return StringOption{}
			}
			return latest_npm_error(&method.packages[0])
		}
		else { return StringOption{} }
	}
}

fn latest_npm_error(package &string) IError {
	return failure(.unavailable, 'cannot look up the latest ${*package} with npm (it uses the registry of the npm configuration: `npm config get registry`)')
}
