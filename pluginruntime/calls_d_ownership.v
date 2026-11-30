module pluginruntime

import withost
import time

pub fn (mut runtime Runtime) activate() ! {
	context := Context{ plugin_id: runtime.store.host.plugin_id.clone(), plugin_version: runtime.version.clone(), api_version: api_version, capabilities: runtime.store.host.granted.map(it.name()) }
	reply := runtime.call(withost.Invocation{}, runtime.limits.timeout, CallRequest{ kind: .activate, context: context }, CallOptions{}) or { return err }
	reply.check_guest() or { return err }
}

pub fn (mut runtime Runtime) run_command(id &string, argument ?string, invocation withost.Invocation) !StringResult {
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .run_command, name: id.clone(), value: clone_optional_string(argument) }, CallOptions{ resource: true, interactive: true, user_invoked: true }) or { return err }
	reply.check_guest() or { return err }
	if value := reply.text { return StringResult{ present: true, value: value.clone() } }
	return StringResult{}
}

pub fn (mut runtime Runtime) render_view(view &string, viewport ?Viewport, invocation withost.Invocation) !View {
	runtime.require_export('view-provider') or { return err }
	limited := if value := viewport {
		?Viewport(Viewport{
			first_row: value.first_row
			rows:      if value.rows > u32(max_table_rows) {
				u32(max_table_rows)
			} else {
				value.rows
			}
		})
	} else {
		?Viewport(none)
	}
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .render_view, name: view.clone(), viewport: limited }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	return view_from_wit(reply.view.clone())
}

pub fn (mut runtime Runtime) search(category &string, query &string, limit u32, invocation withost.Invocation) !SearchPage {
	runtime.require_export('search-provider') or { return err }
	reply := runtime.call(invocation, 2 * time.second, CallRequest{ kind: .search, name: category.clone(), text: query.clone(), limit: limit }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	if u64(reply.search_items.len) > u64(limit) { return invalid_guest('too many search results') }
	mut items := []SearchItem{}
	for item in reply.search_items {
		target := match item.target.kind {
			.location {
				SearchTarget{ kind: .location, location: location_from_wit(item.target.location.clone()) }
			}
			.command {
				SearchTarget{ kind: .command, command: item.target.command.clone(), argument: clone_optional_string(item.target.argument) }
			}
		}
		items << SearchItem{ id: item.id.clone(), title: item.title.clone(), description: clone_optional_string(item.description), target: target }
	}
	return SearchPage{ has_more: reply.has_more, items: items }
}

pub fn (mut runtime Runtime) endpoints(invocation withost.Invocation, timeout time.Duration) ![]Endpoint {
	runtime.require_export('endpoints-provider') or { return err }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .endpoints }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	if reply.endpoints.len > max_provider_items { return invalid_guest('too many endpoints') }
	mut items := []Endpoint{}
	for item in reply.endpoints {
		items << Endpoint{ method: item.method.clone(), path: item.path.clone(), framework: item.framework.clone(), handler: item.handler.clone(), location: location_from_wit(item.location.clone()) }
	}
	return items
}

pub fn (mut runtime Runtime) service_detail(view &string, key &string, invocation withost.Invocation) ![]ServiceTab {
	runtime.require_export('detail-provider') or { return err }
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .service_detail, name: view.clone(), text: key.clone() }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	mut tabs := []ServiceTab{}
	for tab in reply.tabs[..min(reply.tabs.len, max_service_tabs)] {
		tabs << service_tab_from_wit(tab.clone())
	}
	return tabs
}

pub fn (mut runtime Runtime) commit_check(check &string, draft withost.CommitDraft, invocation withost.Invocation) ![]CommitProblem {
	runtime.require_export('commit-checker') or { return err }
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .commit_check, name: check.clone(), draft: draft }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	mut problems := []CommitProblem{}
	for problem in reply.problems[..min(reply.problems.len, max_commit_problems)] {
		problems << commit_problem_from_wit(problem.clone())
	}
	return problems
}

pub fn (mut runtime Runtime) view_event(view &string, event ViewEvent, invocation withost.Invocation) ! {
	runtime.require_export('view-provider') or { return err }
	user_invoked := event.kind != .message
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .view_event, name: view.clone(), view_event: event_to_wit_view(event) }, CallOptions{ resource: true, interactive: true, user_invoked: user_invoked }) or { return err }
	reply.check_guest() or { return err }
}

pub fn (mut runtime Runtime) handle_events(events []WorkbenchEvent, invocation withost.Invocation) ! {
	mut converted := []WitEvent{}
	for event in events[..min(events.len, max_batch)] { converted << event_to_wit(event.clone()) }
	_ := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .handle_events, events: converted }, CallOptions{ resource: true, interactive: true }) or { return err }
}

pub fn (mut runtime Runtime) deactivate() {
	_ := runtime.call(withost.Invocation{}, runtime.limits.timeout, CallRequest{ kind: .deactivate }, CallOptions{}) or {
		message := 'deactivate failed: ${err.msg()}'
		runtime.engine.cell.get().services.log(&runtime.engine.cell.get().services.context, &runtime.store.host.plugin_id, &message)
		return
	}
}

pub fn (mut runtime Runtime) mcp_call(tool &string, arguments &string, invocation withost.Invocation) !string {
	runtime.require_export('mcp-provider') or { return err }
	reply := runtime.call(invocation, runtime.limits.timeout, CallRequest{ kind: .mcp_call, name: tool.clone(), text: arguments.clone() }, CallOptions{ resource: true }) or { return err }
	reply.check_guest() or { return err }
	if reply.string_value.len > 4 << 20 { return invalid_guest('MCP result exceeds 4 MiB') }
	return reply.string_value.clone()
}

fn invalid_guest(message string) CallError {
	return CallError{ guest: GuestError{ kind: .invalid, detail: message } }
}

pub fn (mut runtime Runtime) run_anything_suggest(prefix &string, text &string, invocation withost.Invocation, timeout time.Duration) ![]RunAnythingItem {
	if !runtime.has_run_anything() { return []RunAnythingItem{} }
	root := invocation_root(&invocation)
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .run_anything_suggest, root: root, prefix: prefix.clone(), text: text.clone() }, CallOptions{}) or { return err }
	mut items := []RunAnythingItem{}
	for item in reply.run_anything[..min(reply.run_anything.len, 100)] {
		items << RunAnythingItem{ label: clip(item.label.clone(), max_title), detail: opt_clip(clone_optional_string(item.detail), max_title), line: opt_clip(clone_optional_string(item.line), 4096) }
	}
	return items
}

pub fn (mut runtime Runtime) run_anything_run(prefix &string, line &string, invocation withost.Invocation, timeout time.Duration) !bool {
	if !runtime.has_run_anything() { return false }
	root := invocation_root(&invocation)
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .run_anything_run, root: root, prefix: prefix.clone(), text: line.clone() }, CallOptions{}) or { return err }
	return reply.claimed
}

pub fn (mut runtime Runtime) run_configuration_complete(config &string, field &string, text &string, caret u32, invocation withost.Invocation, timeout time.Duration) ![]RunConfigCompletion {
	if !runtime.exports.has('run-configuration-completion') { return []RunConfigCompletion{} }
	root := invocation_root(&invocation)
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .run_configuration_complete, root: root, config: config.clone(), field: field.clone(), text: text.clone(), caret: caret }, CallOptions{}) or { return err }
	mut length := u64(0)
	for character in text.runes() { length += if character > 0xffff { u64(2) } else { u64(1) } }
	mut items := []RunConfigCompletion{}
	for item in reply.run_completions {
		if item.replace_start > item.replace_end || u64(item.replace_end) > length { continue }
		if items.len >= 200 { break }
		insert := item.insert or { item.label.clone() }
		items << RunConfigCompletion{ label: clip(item.label.clone(), max_title), detail: opt_clip(clone_optional_string(item.detail), max_title), insert: clip(insert.clone(), 4096), replace_start: item.replace_start, replace_end: item.replace_end }
	}
	return items
}

fn invocation_root(invocation &withost.Invocation) string {
	if root := invocation.workspace_root { return to_ipc(&root) }
	return ''
}

pub fn (mut runtime Runtime) validate_run_target(root string, target string, launch RunTargetLaunch, timeout time.Duration) !ValidationResult {
	if !runtime.has_run_target_validation() { return ValidationResult{ valid: true } }
	invocation := withost.Invocation{ workspace_root: root.clone() }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .validate_run_target, root: root, name: target, launch: launch }, CallOptions{}) or { return err }
	if message := reply.invalid_message {
		return ValidationResult{ valid: false, message: clip(message.clone(), 4096) }
	}
	return ValidationResult{ valid: true }
}

pub fn (mut runtime Runtime) run_configurations(root string, timeout time.Duration) ![]RunConfiguration {
	kind := if runtime.exports.has('execution-configurations') {
		CallKind.execution_configurations
	} else if runtime.exports.has('launch-configurations') {
		CallKind.launch_configurations
	} else if runtime.exports.has('run-configurations') {
		CallKind.run_configurations
	} else {
		return missing_export('run-configurations')
	}
	invocation := withost.Invocation{ workspace_root: root.clone() }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: kind, root: root }, CallOptions{}) or { return err }
	if reply.run_configurations.len > 1000 { return invalid_guest('too many run configurations') }
	mut configurations := []RunConfiguration{}
	for config in reply.run_configurations {
		mut item := config.clone()
		if kind == .run_configurations {
			item.env = map[string]string{}
			item.debugger = none
		} else if debugger := config.debugger {
			if debugger.kind == .other { item.debugger = none }
		}
		if kind != .execution_configurations { item.output_mode = .pipes }
		configurations << item
	}
	return configurations
}

pub fn (mut runtime Runtime) select_tests(config string, tests [][]string, invocation withost.Invocation, timeout time.Duration) !StringsResult {
	runtime.require_export('test-results') or { return err }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .select_tests, config: config, tests: tests }, CallOptions{}) or { return err }
	if strings := reply.strings { return StringsResult{ present: true, value: strings.clone() } }
	return StringsResult{}
}

pub fn (mut runtime Runtime) parse_test_results(config string, chunk string, invocation withost.Invocation, timeout time.Duration) ![]PluginTestEvent {
	runtime.require_export('test-results') or { return err }
	reply := runtime.call(invocation, timeout, CallRequest{ kind: .parse_test_results, config: config, text: chunk }, CallOptions{}) or { return err }
	if reply.test_events.len > 10000 { return invalid_guest('too many test events') }
	mut events := []PluginTestEvent{}
	for event in reply.test_events { events << test_event_from_wit(event.clone()) }
	return events
}
