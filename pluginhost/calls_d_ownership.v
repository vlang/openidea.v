module pluginhost

import pluginapi
import sync.arc
import time

pub fn (h &PluginHost) run_command(id &string, command &string, arg ?string, invocation Invocation) !pluginapi.MaybeString {
	cancel := pluginapi.new_cancellation_token()
	return h.run_command_with_cancel(id, command, arg, invocation, &cancel) or { return err }
}

pub fn (h &PluginHost) run_command_with_cancel(id &string, command &string, arg ?string, invocation Invocation, cancel &pluginapi.CancellationToken) !pluginapi.MaybeString {
	if client := invocation.client {
		if waiting := h.cell.get().shared.waiting_elsewhere(id, &client) {
			h.emit(waiting.clone(), HostEvent{ kind: 'prompt_waiting', plugin_id: id.clone() })
			name := if mut p := h.get(id) {
				defer { p.drop() }
				p.manifest().name.clone()
			} else {
				id.clone()
			}
			return error('${name} is waiting for your answer in another window. Answer or close it there, then try again.')
		}
	}
	value := h.code_call_cancellable(id, CallRequest{ kind: .command, name: command.clone(), value: arg, invocation: invocation }, 'running the command', cancel) or { return err }
	return pluginapi.MaybeString{ value: value.clone().text }
}

fn (h &PluginHost) code_call(id &string, request CallRequest, what string) !CallValue {
	cancel := pluginapi.new_cancellation_token()
	return h.code_call_cancellable(id, request, what, &cancel) or { return err }
}

fn (h &PluginHost) code_call_cancellable(id &string, request CallRequest, what string, cancel &pluginapi.CancellationToken) !CallValue {
	return h.code_call_with_budget(id, request, what, cancel, none) or { return err }
}

fn (h &PluginHost) code_call_with_budget(id &string, request CallRequest, what string, cancel &pluginapi.CancellationToken, budget ?time.Duration) !CallValue {
	if cancel.is_cancelled() { return error('cancelled') }
	deadline := if duration := budget { monotonic_now() + i64(duration) } else { i64(0) }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	data := <-p.cell.get().state
	meta := data.meta.clone()
	p.cell.get().state <- data
	match meta.status {
		.disabled { return error('plugin ${*id} is disabled') }
		.@static { return error('plugin ${*id} has no code') }
		.needs_consent { return error('plugin ${*id} is waiting for your permission') }
		.failed, .blocked {
			return error('plugin ${*id} is not running: ${meta.error or { 'failed' }}')
		}
		.active, .inactive {}
	}
	if meta.pending.len > 0 {
		mut capabilities := []CapabilityInfo{}
		for cap in meta.pending { capabilities << CapabilityInfo{ id: cap.clone() } }
		h.emit(request.invocation.clone().client, HostEvent{ kind: 'consent_requested', plugin_id: id.clone(), capabilities: capabilities })
		return error('plugin ${*id} needs your permission first')
	}
	for attempt in 0 .. 2 {
		if cancel.is_cancelled() { return error('cancelled') }
		mut actor, activated := h.ensure_active(&p, request.invocation.clone().client) or { return err }
		defer { actor.drop() }
		if activated { h.changed() }
		started := monotonic_now()
		soft := if deadline > 0 {
			time.Duration(if deadline > started { deadline - started } else { i64(1) })
		} else {
			time.Duration(0)
		}
		result := actor.call(request.clone(), cancel, soft, h.cell.get().limits.timeout)
		if cancel.is_cancelled() {
			h.reap(&p, &actor, request.invocation.clone().client)
			return error('cancelled')
		}
		if deadline > 0 && result.failure == .soft_timeout {
			h.reap(&p, &actor, request.invocation.clone().client)
			return error('plugin ${*id} timed out while ${what}')
		}
		if result.failure == .cancelled {
			h.reap(&p, &actor, request.invocation.clone().client)
			return error('cancelled')
		}
		if result.failure !in [.stopped, .soft_timeout, .cancelled] {
			healthy := result.failure != .trap
			ok := result.failure == .none || (result.failure == .guest && !result.guest_failure)
			h.record_call(&p, time.Duration(monotonic_now() - started), ok, healthy)
		}
		match result.failure {
			.none { return result.value.clone() }
			.guest { return error(result.message.clone()) }
			.trap {
				h.reap(&p, &actor, request.invocation.clone().client)
				return error('plugin ${*id} ${result.message}')
			}
			.stopped, .soft_timeout, .cancelled {
				h.reap(&p, &actor, request.invocation.clone().client)
				if attempt == 1 { break }
			}
		}
	}
	return error('plugin ${*id} stopped before ${what}; try again')
}

pub fn (h &PluginHost) cancel(id &string) {
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if *p.id() == *id {
			if mut actor := p.actor() {
				defer { actor.drop() }
				actor.cancel()
			}
			return
		}
	}
}

fn (h &PluginHost) declared_run_anything(id &string, prefix &string) ! {
	for item in h.ui_items_for('runAnything', id) { if item.key == *prefix { return } }
	return error('plugin ${*id} declares no Run Anything prefix ${*prefix}')
}

pub fn (h &PluginHost) run_anything_suggest(id &string, window &string, root ?string, prefix &string, text &string) ![]RunAnythingItem {
	h.declared_run_anything(id, prefix) or { return err }
	if text.len > 4096 || !(prefix.starts_with(text.clone()) || text.starts_with(prefix.clone())) {
		return error("the text doesn't start with the plugin's prefix")
	}
	cancel := pluginapi.new_cancellation_token()
	value := h.code_call_with_budget(id, CallRequest{ kind: .run_anything_suggest, name: prefix.clone(), text: text.clone(), invocation: Invocation{ client: window.clone(), workspace_root: root } }, 'suggesting Run Anything entries', &cancel, 300 * time.millisecond) or { return err }
	return value.items.clone()
}

pub fn (h &PluginHost) run_anything_run(id &string, window &string, root ?string, prefix &string, line &string) !bool {
	h.declared_run_anything(id, prefix) or { return err }
	words := line.fields()
	if line.len > 4096 || words.len == 0 || words[0] != *prefix {
		return error("the line doesn't start with the plugin's prefix")
	}
	value := h.code_call(id, CallRequest{ kind: .run_anything_run, name: prefix.clone(), text: line.clone(), invocation: Invocation{ client: window.clone(), workspace_root: root } }, 'running a Run Anything line') or { return err }
	return value.claimed
}

pub fn (h &PluginHost) run_configuration_complete(window &string, root &string, config_id &string, field &string, text &string, caret u32) ![]RunConfigCompletion {
	mut utf16_len := 0
	for r in text.runes() { utf16_len += if r > 0xffff { 2 } else { 1 } }
	if text.len > 16 * 1024 || caret > u32(utf16_len) || field.len > 64 {
		return error('the field text or caret is out of range')
	}
	configurations := h.cell.get().services.run_configurations(root) or { return err }
	if !configurations.any(it.id == *config_id && it.kind == 'plugin') {
		return error('this plugin configuration is no longer provided')
	}
	mut owner := ''
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if config_id.starts_with('plugin:${*p.id()}:') && p.id().len > owner.len {
			owner = p.id().clone()
		}
	}
	if owner.len == 0 { return error('the plugin owning this configuration is not loaded') }
	own := config_id['plugin:'.len + owner.len + 1..].clone()
	cancel := pluginapi.new_cancellation_token()
	value := h.code_call_with_budget(&owner, CallRequest{ kind: .run_configuration_complete, name: own, text: text.clone(), field: field.clone(), caret: caret, invocation: Invocation{ client: window.clone(), workspace_root: root.clone() } }, 'completing a run configuration field', &cancel, 300 * time.millisecond) or { return err }
	return value.completions.clone()
}

fn (h &PluginHost) declared_view(id &string, view &string) ! {
	// Imported browser-specific view points are deliberately represented only as
	// native declarations. Rendering belongs to ui2, outside this backend port.
	for point in ['views', 'customEditors', 'services', 'detailViews'] {
		for item in h.ui_items_for(point.clone(), id) { if item.key == *view { return } }
	}
	return error('plugin ${*id} declares no view ${*view}')
}

fn (h &PluginHost) detail_view(id &string, view &string) ! {
	for item in h.ui_items_for('views', id) {
		if item.key == *view && (item.declaration.location == 'services' || item.declaration.detail) {
			return
		}
	}
	return error('plugin ${*id} declares no detail view ${*view}')
}

pub fn (h &PluginHost) render_view(id &string, view &string, viewport ?string, invocation Invocation) !string {
	h.declared_view(id, view) or { return err }
	result := h.code_call(id, CallRequest{ kind: .render_view, name: view.clone(), value: viewport, invocation: invocation }, 'rendering the view') or { return err }
	return result.native_view.clone()
}

pub fn (h &PluginHost) view_event(id &string, view &string, event string, invocation Invocation) ! {
	h.declared_view(id, view) or { return err }
	_ := h.code_call(id, CallRequest{ kind: .view_event, name: view.clone(), text: event, invocation: invocation }, "handling the view's event") or { return err }
}

pub fn (h &PluginHost) service_detail(id &string, view &string, key &string, invocation Invocation) ![]ServiceTab {
	h.detail_view(id, view) or { return err }
	result := h.code_call(id, CallRequest{ kind: .service_detail, name: view.clone(), text: key.clone(), invocation: invocation }, "rendering the item's detail pane") or { return err }
	return result.tabs.clone()
}

pub fn (h &PluginHost) stream_service_log(id &string, view &string, key &string, tab &string, on &[]string, invocation Invocation, cancel &pluginapi.CancellationToken, on_line fn (pluginapi.OutputLine)) !pluginapi.MaybeInt {
	if cancel.is_cancelled() { return error('cancelled') }
	cwd := invocation.clone().workspace_root
	tabs := h.service_detail(id, view, key, invocation) or { return err }
	mut selected := ?pluginapi.ServiceLog(none)
	for item in tabs {
		if item.id == *tab {
			if log := item.log { selected = log.clone() }
			break
		}
	}
	log := selected or { return error('the pane of ${*key} has no log tab ${*tab}') }
	mut args := log.args.clone()
	for toggle in log.toggles { if toggle.id in *on { args << toggle.args.clone() } }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	cap := 'process:${log.program}'
	data := <-p.cell.get().state
	permitted := data.meta.granted.any(capability_covers(&it, &cap))
	p.cell.get().state <- data
	if !permitted { return error('permission denied: ${cap}') }
	api := h.api_for(&p)
	scope := if root := cwd {
		pluginapi.Scope{ present: true, window: root.clone() }
	} else {
		pluginapi.Scope{}
	}
	return api.stream_process(&log.program, &args, &scope, cancel, on_line) or { return err }
}

fn (h &PluginHost) syntax_call(language &string, request CallRequest) ?CallValue {
	state := <-h.cell.get().state
	mut owner := ''
	for entry in state.languages {
		if entry.id == *language {
			owner = entry.plugin.clone()
			break
		}
	}
	h.cell.get().state <- state
	if owner.len == 0 { return none }
	mut p := h.get(&owner) or { return none }
	defer { p.drop() }
	data := <-p.cell.get().state
	usable := data.meta.status in [.active, .inactive] && data.meta.pending.len == 0 && !(data.meta.stats.activations > 0 && !data.meta.has_syntax)
	p.cell.get().state <- data
	if !usable || p.manifest().wasm == none { return none }
	mut actor, activated := h.ensure_active(&p, none) or { return none }
	defer { actor.drop() }
	if activated { h.changed() }
	active := <-p.cell.get().state
	has_syntax := active.meta.has_syntax
	p.cell.get().state <- active
	if !has_syntax { return none }
	started := monotonic_now()
	cancel := pluginapi.new_cancellation_token()
	reply := actor.call(request, &cancel, h.cell.get().limits.edit_soft, h.cell.get().limits.edit_hard)
	if reply.failure == .soft_timeout {
		mut slow := <-p.cell.get().state
		slow.meta.stats.slow_calls++
		p.cell.get().state <- slow
		return none
	}
	h.record_call(&p, time.Duration(monotonic_now() - started), reply.failure == .none, reply.failure != .trap)
	if reply.failure != .none {
		h.reap(&p, &actor, none)
		return none
	}
	return reply.value.clone()
}

pub struct PluginSyntax implements IClone, Drop {
	host arc.Weak[HostCell]
}

pub fn (s &PluginSyntax) clone() PluginSyntax { return PluginSyntax{ host: s.host.clone() } }

pub fn (mut s PluginSyntax) drop() { s.host.drop() }

pub fn (h &PluginHost) syntax_provider() PluginSyntax {
	return PluginSyntax{ host: h.cell.downgrade() }
}

fn owned(language &string, text &string, kind SyntaxFn) CallRequest {
	return CallRequest{ kind: kind, name: language.clone(), text: text.clone() }
}

pub fn (s &PluginSyntax) highlights(language &string, text &string) ?[]NativeToken {
	owner := s.host.upgrade() or { return none }
	mut host := PluginHost{ cell: owner }
	defer { host.drop() }
	result := host.syntax_call(language, owned(language, text, .syntax_highlights)) or { return none }
	return result.tokens.clone()
}

pub fn (s &PluginSyntax) outline(language &string, text &string) ?[]NativeSymbol {
	owner := s.host.upgrade() or { return none }
	mut host := PluginHost{ cell: owner }
	defer { host.drop() }
	result := host.syntax_call(language, owned(language, text, .syntax_outline)) or { return none }
	return result.symbols.clone()
}

pub fn (s &PluginSyntax) folding(language &string, text &string) ?[]NativeFold {
	owner := s.host.upgrade() or { return none }
	mut host := PluginHost{ cell: owner }
	defer { host.drop() }
	result := host.syntax_call(language, owned(language, text, .syntax_folding)) or { return none }
	return result.folds.clone()
}

pub fn (h &PluginHost) commit_checks(invocation Invocation, selection &string, checks []CommitCheckRef, cancel &pluginapi.CancellationToken) ![]CommitCheckResult {
	declared := h.ui_items('commitChecks')
	mut wanted := []CommitCheckRef{}
	mut titles := []string{}
	for check in checks {
		for item in declared {
			if item.plugin_id == check.plugin_id && item.key == check.check {
				wanted << check.clone()
				titles << item.declaration.title.clone()
				break
			}
		}
	}
	if wanted.len == 0 { return []CommitCheckResult{} }
	if h.cell.get().shared.workspace() == none { return error('no workspace') }
	draft := h.cell.get().services.commit_draft(selection, cancel) or { return err }
	mut result := []CommitCheckResult{}
	for i, check in wanted {
		if cancel.is_cancelled() { return error('cancelled') }
		mut permitted := false
		if mut p := h.get(&check.plugin_id) {
			defer { p.drop() }
			data := <-p.cell.get().state
			permitted = 'vcs.read' in data.meta.granted
			p.cell.get().state <- data
		}
		mut problems := []string{}
		mut failure := ?string(none)
		if permitted {
			value := h.code_call(&check.plugin_id, CallRequest{ kind: .commit_check, name: check.check.clone(), text: draft.clone(), invocation: invocation.clone() }, 'checking the commit') or {
				failure = err.msg()
				CallValue{}
			}
			problems = value.problems.clone()
		} else {
			failure = 'permission denied: vcs.read'
		}
		result << CommitCheckResult{ plugin_id: check.plugin_id.clone(), check: check.check.clone(), title: titles[i].clone(), problems: problems, error: failure }
	}
	return result
}
