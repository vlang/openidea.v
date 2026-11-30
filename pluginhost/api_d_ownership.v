module pluginhost

import os
import pluginapi
import strconv
import time

pub fn (h &PluginHost) decoration_sets() map[string][]pluginapi.DecorationSet {
	return h.cell.get().shared.decoration_sets()
}

pub fn (h &PluginHost) console_rules() map[string][]pluginapi.ConsoleRule {
	return h.cell.get().shared.console_rule_snapshot()
}

pub fn (h &PluginHost) list(project ?string) PluginsSnapshot {
	mut plugins := []PluginInfo{}
	mut ids := []string{}
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if root := p.cell.get().dev_root {
			if project != ?string(root.clone()) { continue }
		}
		ids << p.id().clone()
		plugins << h.info(p)
	}
	plugins.sort(a.name.to_lower() < b.name.to_lower())
	mut ui := []UiContribution{}
	for item in h.ui_snapshot() { if item.plugin_id in ids { ui << item.clone() } }
	return PluginsSnapshot{ plugins: plugins, active_theme: h.active_theme(), ui: ui }
}

pub fn (h &PluginHost) info_of(id &string) !PluginInfo {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	return h.info(&p)
}

pub fn (h &PluginHost) ui_items(point string) []UiContribution {
	state := <-h.cell.get().state
	mut result := []UiContribution{}
	for item in state.ui { if item.point == point { result << item.clone() } }
	h.cell.get().state <- state
	return result
}

fn (h &PluginHost) ui_items_for(point string, id &string) []UiContribution {
	mut result := []UiContribution{}
	for item in h.ui_items(point) { if item.plugin_id == *id { result << item.clone() } }
	return result
}

pub fn (h &PluginHost) assets(id &string, prefix &string) !map[string]string {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	if !p.status().is_live() { return error('plugin ${*id} is not enabled') }
	mut result := map[string]string{}
	for item in h.ui_items_for('assets', id) {
		if item.key.starts_with(prefix.clone()) {
			result[item.key.clone()] = item.declaration.payload.clone()
		}
	}
	return result
}

pub fn (h &PluginHost) set_net_hosts_session_only() {
	mut state := <-h.cell.get().state
	state.session_hosts_only = true
	h.cell.get().state <- state
	h.cell.get().shared.set_session_hosts_only(true)
}

pub fn (h &PluginHost) set_ui_locale(tag &string) { h.cell.get().shared.set_locale(tag) }

pub fn (h &PluginHost) ui_locale() string { return h.cell.get().shared.locale() }

pub fn (h &PluginHost) set_active_file(client &string, path ?string, editor ?EditorSnapshot) {
	h.post_window_events(client, [WorkbenchEvent{ kind: .editor_focused, path: path or { '' } }], editor)
}

pub fn (h &PluginHost) set_secret_store(store pluginapi.SecretHandle) {
	h.cell.get().shared.set_secret_store(store)
}

pub fn (h &PluginHost) use_credential_store() {
	store := pluginapi.new_credential_secret_store(os.join_path(h.cell.get().plugins_dir.clone(), '.data'), h.cell.get().services.shared)
	h.set_secret_store(pluginapi.secret_store(store))
}

pub fn (h &PluginHost) set_secret(id &string, name &string, value ?string) ! {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	declared := h.ui_items_for('secrets', p.id())
	if !declared.any(it.key == *name) { return error('plugin ${*id} declares no secret ${*name}') }
	mut scope := pluginapi.Scope{}
	if text := value {
		trimmed := text.trim_space()
		if trimmed.len > 0 { scope = pluginapi.Scope{ present: true, window: trimmed.clone() } }
	}
	store := h.cell.get().shared.secrets()
	store.set(id, name, &scope) or { return err }
}

pub fn (h &PluginHost) secrets(id &string) ![]SecretState {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	store := h.cell.get().shared.secrets()
	mut result := []SecretState{}
	for item in h.ui_items_for('secrets', p.id()) {
		result << SecretState{ name: item.key.clone(), set: store.get(id, &item.key) != none }
	}
	return result
}

pub fn (h &PluginHost) set_workspace(workspace ?pluginapi.WorkspaceHandle) {
	if handle := workspace {
		h.cell.get().shared.set_plugin_workspace(handle.clone())
	} else {
		h.cell.get().shared.clear_workspace()
	}
}

pub fn (h &PluginHost) status_items() []pluginapi.StatusSnapshot {
	return h.cell.get().shared.status_items()
}

pub fn (h &PluginHost) status_snapshot(client &string) []pluginapi.StatusSnapshot {
	return h.cell.get().shared.status_snapshot(client, true)
}

pub fn (h &PluginHost) context_keys(client ?string) []pluginapi.PluginContextKey {
	scope := if label := client {
		pluginapi.Scope{ present: true, window: label.clone() }
	} else {
		pluginapi.Scope{}
	}
	return h.cell.get().shared.context_keys(&scope)
}

pub fn (h &PluginHost) reopen_client(label &string) {
	mut state := <-h.cell.get().state
	state.closed_clients = state.closed_clients.filter(it != *label)
	h.cell.get().state <- state
	h.cell.get().shared.reopen_client(label)
}

pub fn (h &PluginHost) forget_client(label &string) {
	mut state := <-h.cell.get().state
	for key, queue in state.queues {
		if queue.key.client == ?string(label.clone()) { state.queues.delete(key) }
	}
	if *label !in state.closed_clients { state.closed_clients << label.clone() }
	state.clients.delete(*label)
	state.editors.delete(*label)
	h.cell.get().state <- state
	h.cleanup('remove_client_watches', label)
	h.cell.get().shared.forget_client(label)
	h.cleanup('forget_native_terminals', label)
}

pub fn (h &PluginHost) project_closed(root &string, window &string) {
	h.cell.get().shared.close_project(root)
	h.cleanup('remove_project_watches', root)
	h.cleanup('withdraw_project_run_targets', root)
	h.cleanup('remove_project_run_configurations', root)
	mut state := <-h.cell.get().state
	state.project_generations[root.clone()] = (state.project_generations[*root] or { u64(1) }) + 1
	for key in state.queues.keys() {
		mut entry := state.queues[key]
		if entry.key.client == ?string(window.clone()) {
			state.queues.delete(key)
			continue
		}
		entry.queue.events = entry.queue.events.filter(!(it.kind in [.files_changed,
			.watched_files_changed] && it.project == ?string(root.clone())))
		if entry.queue.events.len == 0 {
			state.queues.delete(key)
		} else {
			state.queues[key.clone()] = entry
		}
	}
	h.cell.get().state <- state
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		mut batches := <-p.cell.get().batches.get().state
		for key, pending in batches.files_pending {
			matching := pending.queue.events.any(it.project == ?string(root.clone()))
			prefix := compound([window.clone()])
			if matching || key.starts_with(prefix) { batches.files_pending.delete(key) }
		}
		p.cell.get().batches.get().state <- batches
	}
	h.post_events(none, [WorkbenchEvent{ kind: .project_closed, path: root.clone() }])
	h.flush_events()
}

pub fn (h &PluginHost) cancel_task(task_id &string) bool {
	id := strconv.parse_uint(task_id.clone(), 10, 64) or { return false }
	return h.cell.get().shared.cancel_task(id)
}

pub fn (h &PluginHost) answer_prompt(prompt_id &string, answer ?[]string) bool {
	id := strconv.parse_uint(prompt_id.clone(), 10, 64) or { return false }
	return h.cell.get().shared.answer_prompt(id, pluginapi.PromptAnswer{ keys: answer })
}

pub fn (h &PluginHost) answer_command(client &string, request &string, answer pluginapi.CommandAnswer) bool {
	id := strconv.parse_uint(request.clone(), 10, 64) or { return false }
	return h.cell.get().shared.answer_command(client, id, answer)
}

pub fn (h &PluginHost) answer_clipboard(client &string, request &string, answer pluginapi.ClipboardAnswer) bool {
	id := strconv.parse_uint(request.clone(), 10, 64) or { return false }
	return h.cell.get().shared.answer_clipboard(client, id, answer)
}

pub fn (h &PluginHost) answer_commit(request &string, answer pluginapi.CommitAnswer) bool {
	id := strconv.parse_uint(request.clone(), 10, 64) or { return false }
	return h.cell.get().shared.answer_commit(id, answer)
}

pub fn (h &PluginHost) set_theme(selection ?ThemeRef) !MaybeTheme {
	if selected := clone_optional_theme_ref(&selection) {
		mut selected_plugin := h.get(&selected.plugin) or { return err }
		defer { selected_plugin.drop() }
		themes := h.ui_items_for('themes', &selected.plugin)
		if !themes.any(it.key == selected.theme) {
			return error('plugin ${selected.plugin} has no theme ${selected.theme}')
		}
	}
	mut state := <-h.cell.get().state
	if selected := clone_optional_theme_ref(&selection) {
		state.persisted.theme = ThemeRef{ plugin: selected.plugin.clone(), theme: selected.theme.clone() }
	} else {
		state.persisted.theme = none
	}
	h.cell.get().state <- state
	h.save_state()
	active := h.active_theme()
	mut next := <-h.cell.get().state
	next.announced_theme = clone_optional_active_theme(&active)
	h.cell.get().state <- next
	h.emit(none, HostEvent{ kind: 'theme_changed', theme: clone_optional_active_theme(&active) })
	return MaybeTheme{ value: active }
}

pub fn (h &PluginHost) set_theme_frame(frame ?string) ! {
	if color := frame {
		if !is_hex_color(&color) { return error('not a hex colour: ${color}') }
	}
	mut state := <-h.cell.get().state
	mut changed := false
	if old := state.persisted.theme {
		if old.frame != frame {
			state.persisted.theme = ThemeRef{ plugin: old.plugin.clone(), theme: old.theme.clone(), frame: clone_optional_string(&frame) }
			changed = true
		}
	}
	h.cell.get().state <- state
	if changed { h.save_state() }
}

pub fn (h &PluginHost) startup_frame() ?string {
	state := <-h.cell.get().state
	mut frame := ?string(none)
	if selected := state.persisted.theme {
		if selected.plugin !in state.persisted.disabled {
			if color := selected.frame { frame = color.clone() }
		}
	}
	h.cell.get().state <- state
	return frame
}

pub fn (h &PluginHost) active_theme() ?ActiveTheme {
	state := <-h.cell.get().state
	selection := state.persisted.clone().theme
	h.cell.get().state <- state
	selected := selection or { return none }
	for item in h.ui_items_for('themes', &selected.plugin) {
		if item.key == selected.theme {
			return ActiveTheme{ plugin_id: selected.plugin.clone(), key: item.key.clone(), declaration: item.declaration.clone() }
		}
	}
	return none
}

pub fn (h &PluginHost) languages() []LanguageConfig {
	state := <-h.cell.get().state
	result := state.languages.clone()
	h.cell.get().state <- state
	return result
}

pub fn (h &PluginHost) remote_languages() []RemoteLanguage {
	mut subjects := map[string]string{}
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		subjects[p.id().clone()] = p.subject()
	}
	mut result := []RemoteLanguage{}
	for language in h.languages() {
		subject := subjects[language.plugin] or { '' }
		grant := h.grant_for(&subject) or { Grant{} }
		mut allowed := []string{}
		for program in language.programs {
			if grant.confirmed && 'process:${program}' in grant.granted {
				allowed << program.clone()
			}
		}
		result << RemoteLanguage{ plugin: language.plugin.clone(), language: language.clone(), granted: allowed }
	}
	return result
}

pub struct LanguageStore implements IClone {
	host PluginHost
}

pub fn (h &PluginHost) language_store() LanguageStore { return LanguageStore{ host: h.clone() } }

pub fn (s &LanguageStore) all() []LanguageConfig { return s.host.languages() }

pub struct RunDetection implements IClone {
	host PluginHost
}

pub fn (h &PluginHost) run_detection() RunDetection { return RunDetection{ host: h.clone() } }

pub fn (r &RunDetection) detect(root &string) ![]RunConfiguration {
	return r.host.cell.get().services.run_configurations(root) or { return err }
}

pub struct JavaAgentSource implements IClone {
	host PluginHost
}

pub fn (h &PluginHost) java_agents() JavaAgentSource { return JavaAgentSource{ host: h.clone() } }

pub fn (s &JavaAgentSource) all() []PluginJavaAgent {
	mut result := []PluginJavaAgent{}
	loaded_plugins := s.host.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if agent := s.host.info(p).java_agent { result << agent.clone() }
	}
	return result
}

pub fn (h &PluginHost) shutdown() {
	mut actors := []Actor{}
	defer { drop_owned(actors) }
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		h.cell.get().shared.block_prompts(p.id())
		h.cleanup('stop_native_terminals', p.id())
		mut data := <-p.cell.get().state
		if actor := data.runtime {
			actors << actor.clone()
			data.runtime = none
		}
		p.cell.get().state <- data
	}
	for actor_index in 0 .. actors.len { actors[actor_index].stop(false) }
	for actor_index in 0 .. actors.len { actors[actor_index].stop(true) }
	h.cell.get().shared.finish_process_shutdowns()
}

pub fn (h &PluginHost) tick() { h.tick_at(monotonic_now()) }

pub fn (h &PluginHost) tick_at(now i64) {
	mut changed := false
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if mut actor := p.actor() {
			defer { actor.drop() }
			if !actor.is_alive() {
				h.reap(p, &actor, none)
				continue
			}
			if idle := h.cell.get().limits.idle_timeout {
				if !actor.is_busy() && actor.idle_for() >= idle {
					if h.reclaim(p, &actor) { changed = true }
				}
			}
		}
		mut seconds := u32(0)
		for event in p.manifest().activation {
			if event.kind == .schedule {
				value := if event.seconds < 1 { u32(1) } else { event.seconds }
				if seconds == 0 || value < seconds { seconds = value }
			}
		}
		if seconds == 0 { continue }
		every := i64(seconds) * i64(time.second)
		mut data := <-p.cell.get().state
		next := data.meta.next_schedule or { now + every }
		mut due := false
		if next <= now {
			data.meta.next_schedule = now + every
			due = data.meta.status == .inactive && data.meta.pending.len == 0
		} else {
			data.meta.next_schedule = next
		}
		p.cell.get().state <- data
		restricted := if root := p.cell.get().dev_root { !h.trusted(&root) } else { false }
		mut state := <-h.cell.get().state
		if due && !restricted && state.startup_finished {
			key := QueueKey{ plugin: p.id().clone() }
			index := key_of(&key)
			mut entry := state.queues[index] or { QueuedEvents{ key: key.clone(), queue: EventQueue{ since: now, last_event: now } } }
			entry.queue.last_event = now
			entry.queue.events << WorkbenchEvent{ kind: .scheduled }
			state.queues[index] = entry
		}
		h.cell.get().state <- state
	}
	if changed { h.changed() }
	h.flush_events_at(now)
}

pub fn (h &PluginHost) instances() int {
	mut count := 0
	loaded_plugins := h.plugins()
	defer { drop_owned(loaded_plugins) }
	for plugin_index in 0 .. loaded_plugins.len {
		p := &loaded_plugins[plugin_index]
		if mut actor := p.actor() {
			defer { actor.drop() }
			if actor.is_alive() { count++ }
		}
	}
	return count
}

fn (h &PluginHost) changed() {
	h.refresh_pins()
	h.emit(none, HostEvent{ kind: 'commands_changed' })
	mut state := <-h.cell.get().state
	changes := state.extension_changes.clone()
	state.extension_changes.clear()
	language_changed := state.announced_languages != state.language_revision
	state.announced_languages = state.language_revision
	skills_changed := state.announced_skills != state.skills_revision
	state.announced_skills = state.skills_revision
	h.cell.get().state <- state
	if changes.len > 0 {
		h.post_events(none, [WorkbenchEvent{ kind: .extensions_changed, values: changes }])
	}
	if language_changed { h.emit(none, HostEvent{ kind: 'languages_changed' }) }
	if skills_changed {
		h.cell.get().services.notify_skills() or { h.emit(none, HostEvent{ kind: 'dependency_unavailable', body: err.msg() }) }
	}
	active := h.active_theme()
	mut current := <-h.cell.get().state
	theme_changed := current.announced_theme != active
	current.announced_theme = clone_optional_active_theme(&active)
	h.cell.get().state <- current
	if theme_changed { h.emit(none, HostEvent{ kind: 'theme_changed', theme: active }) }
}
