module pluginapi

import time
import json2
import os

struct Pending {
	id    u64
	reply chan Answer
}

fn (api &PluginApi) register_prompt(client &string, kind WaiterKind) !Pending {
	id := api.shared.cell.get().next_prompt.add(1)
	reply := chan Answer{cap: 1}
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if state.closed_clients[*client] || state.prompts_blocked[*api.id()] { return cancelled() }
	state.prompts[id] = PromptEntry{ plugin: api.id().clone(), client: client.clone(), kind: kind, reply: reply }
	return Pending{ id: id, reply: reply }
}

fn (api &PluginApi) forget_prompt(id u64, close_event bool) {
	mut state := <-api.shared.cell.get().state
	state.prompts.delete(id)
	if close_event {
		emit_locked(mut state, &Scope{}, Event{ kind: .prompt_closed, plugin: api.id().clone(), id: id.str() })
	}
	api.shared.cell.get().state <- state
}

fn (api &PluginApi) wait_answer(pending Pending, cancel &CancellationToken, timeout ?time.Duration, tick time.Duration, close_event bool, timeout_failed bool) !Answer {
	until := if duration := timeout { deadline(duration) } else { ~i64(0) >> 1 }
	for {
		select {
			answer := <-pending.reply {
				if answer.kind == .cancelled {
					api.forget_prompt(pending.id, close_event)
					return cancelled()
				}
				return answer
			}
			tick {
			}
		}
		if cancel.is_cancelled() || now() >= until {
			api.forget_prompt(pending.id, close_event)
			if timeout_failed && !cancel.is_cancelled() {
				return failed('the window did not answer')
			}
			return cancelled()
		}
	}
	return cancelled()
}

pub fn (api &PluginApi) ask(scope &Scope, prompt Prompt, cancel &CancellationToken) !PromptAnswer {
	client := from_window(scope, &literal_b98a65a2d1) or { return err }
	pending := api.register_prompt(client, .prompt) or { return err }
	api.shared.emit(scope, Event{ kind: .prompt_requested, plugin: api.id().clone(), id: pending.id.str(), prompt: prompt })
	answer := api.wait_answer(pending, cancel, none, 100 * time.millisecond, true, false) or { return err }
	return answer.prompt.clone()
}

fn (api &PluginApi) ask_commit(client &string, request CommitRequest, cancel &CancellationToken, timeout time.Duration) !CommitAnswer {
	pending := api.register_prompt(client, .commit) or { return err }
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{ kind: .commit_requested, plugin: api.id().clone(), id: pending.id.str(), commit: request })
	answer := api.wait_answer(pending, cancel, timeout, 100 * time.millisecond, true, true) or { return err }
	return answer.commit.clone()
}

pub fn (api &PluginApi) read_clipboard(scope &Scope, cancel &CancellationToken) !ClipboardContent {
	client := from_window(scope, &literal_8892ff798d) or { return err }
	pending := api.register_prompt(client, .clipboard) or { return err }
	api.shared.emit(scope, Event{ kind: .clipboard_requested, plugin: api.id().clone(), id: pending.id.str() })
	answer := api.wait_answer(pending, cancel, none, 100 * time.millisecond, true, false) or { return err }
	return clipboard_content(answer.clipboard.clone())
}

pub fn (api &PluginApi) execute_command(invocation &Invocation, id &string, arg &Scope, cancel &CancellationToken, timeout time.Duration) !MaybeString {
	client := from_window(&invocation.scope, &literal_a20cf49147) or { return err }
	mut chain := invocation.chain.clone()
	chain << api.id().clone()
	if chain.len > 8 { return invalid('command nesting exceeds 8') }
	commands := api.shared.ui_items(&literal_a34f6fd489, &literal_6f49cdbd80)
	for command in commands {
		if 'plugin.${command.plugin}.${command.key}' == *id && command.plugin in chain {
			return invalid('recursive plugin command')
		}
	}
	pending := api.register_prompt(client, .command) or { return err }
	api.shared.emit(&invocation.scope, Event{
		kind:   .execute_command
		plugin: api.id().clone()
		id:     pending.id.str()
		key:    id.clone()
		text:   if arg.present {
			arg.window.clone()
		} else {
			none
		}
		chain:  chain
	})
	answer := api.wait_answer(pending, cancel, timeout, 20 * time.millisecond, false, false) or { return err }
	match answer.command.kind {
		.value {
			if value := answer.command.value { return MaybeString{ value: value.clone() } }
			return MaybeString{}
		}
		.not_found { return not_found(id.clone()) }
		.failed { return failed(answer.command.message.clone()) }
	}
}

pub fn (api &PluginApi) owns_command(id &string) bool {
	commands := api.shared.ui_items(&literal_a34f6fd489, &literal_6f49cdbd80)
	mut found := false
	for c in commands {
		if 'plugin.${c.plugin}.${c.key}' == *id {
			found = true
			if c.plugin != *api.id() { return false }
		}
	}
	return found
}

fn check_actions(api &PluginApi, actions &[]NotificationAction) ! {
	if actions.len == 0 { return }
	commands := api.shared.ui_items(&literal_a34f6fd489, api.id())
	for action in *actions {
		mut found := false
		for command in commands {
			if command.key == action.command {
				found = true
				break
			}
		}
		if !found { return not_found('the plugin declares no command ${action.command}') }
	}
}

pub fn (api &PluginApi) notify(scope &Scope, level NotificationLevel, title string, message string, actions []NotificationAction) ! {
	check_actions(api, &actions) or { return err }
	api.shared.emit(scope, Event{ kind: .notification, plugin: api.id().clone(), level: level, title: title, message: message, actions: actions })
}

pub fn (api &PluginApi) notify_project(root &string, level NotificationLevel, title string, message string, actions []NotificationAction) ! {
	check_actions(api, &actions) or { return err }
	mut windows := []string{}
	if workspace := api.shared.workspace() { windows = workspace.project_windows(root) }
	mut chosen := []string{}
	for w in windows {
		if !api.shared.client_closed(&w) {
			chosen << w.clone()
			break
		}
	}
	if chosen.len == 0 { return not_found('project is not open: ${*root}') }
	api.shared.emit(&Scope{ window: chosen[0].clone(), present: true }, Event{ kind: .notification, plugin: api.id().clone(), level: level, title: title, message: message, actions: actions })
}

pub fn (api &PluginApi) copy_to_clipboard(scope &Scope, text string) ! {
	_ = from_window(scope, &literal_23288aa09f) or { return err }
	api.shared.emit(scope, Event{ kind: .copy_to_clipboard, plugin: api.id().clone(), text: text })
}

pub fn (api &PluginApi) open_url(scope &Scope, url string) ! {
	_ = from_window(scope, &literal_9859f07c30) or { return err }
	api.shared.emit(scope, Event{ kind: .open_url, plugin: api.id().clone(), url: url })
}

pub fn (api &PluginApi) open_project(scope &Scope, path string, new_window bool) ! {
	_ = from_window(scope, &literal_a9f8a9f9a5) or { return err }
	api.shared.emit(scope, Event{ kind: .open_project, plugin: api.id().clone(), path: path, flag: new_window })
}

pub fn (api &PluginApi) reveal_view(scope &Scope, view &string) ! {
	_ = from_window(scope, &literal_8eff64f1d6) or { return err }
	mut found := false
	for point in ['views', 'dialogs'] {
		for item in api.shared.ui_items(&point, api.id()) { if item.key == *view { found = true } }
	}
	if !found { return not_found('the plugin declares no view ${*view}') }
	api.shared.emit(scope, Event{ kind: .reveal_view, plugin: api.id().clone(), key: view.clone() })
}

fn settings_page_copy(target &OpenSettings) ?string {
	if page := target.page { return page.clone() }
	return none
}

pub fn (api &PluginApi) open_settings(scope &Scope, target OpenSettings) ! {
	_ = from_window(scope, &literal_18fefe6531) or { return err }
	if !target.permissions {
		items := api.shared.ui_items(&literal_7c6ffffbc1, api.id())
		if items.len == 0 { return not_found('the plugin declares no settings') }
		if page := settings_page_copy(&target) {
			if page !in items[0].pages {
				return not_found('the plugin declares no settings page ${page}')
			}
		}
	}
	api.shared.emit(scope, Event{
		kind:   .open_settings
		plugin: api.id().clone()
		flag:   target.permissions
		text:   if page := target.page {
			page.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) output_write(channel &string, text &Scope) ! {
	if channel.len == 0 || channel.len > 128 {
		return invalid('output channel must be 1-128 bytes')
	}
	for c in channel.bytes() {
		if c < 32 || c == 127 { return invalid('output channel contains a control character') }
	}
	key := compound([api.id().clone(), channel.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if key !in state.output {
		mut count := 0
		for _, entry in state.output { if entry.key == *api.id() { count++ } }
		if count >= 32 { return invalid('at most 32 output channels per plugin') }
	}
	mut buffer := if entry := state.output[key] { entry.value.clone() } else { '' }
	if text.present {
		mut start := if text.window.len > max_pending { text.window.len - max_pending } else { 0 }
		for !string_boundary(&text.window, start) { start++ }
		buffer += text.window[start..]
	} else {
		buffer = ''
	}
	if buffer.len > max_pending {
		mut start := buffer.len - max_pending
		for !string_boundary(&buffer, start) { start++ }
		buffer = buffer[start..].clone()
	}
	state.output[key] = Pair{ key: api.id().clone(), value: buffer.clone() }
	emit_locked(mut state, &Scope{}, Event{ kind: .output_changed, plugin: api.id().clone(), key: channel.clone(), text: buffer })
}

pub fn (api &PluginApi) output_reveal(client &string, channel &string) ! {
	key := compound([api.id().clone(), channel.clone()])
	mut state := <-api.shared.cell.get().state
	exists := key in state.output
	api.shared.cell.get().state <- state
	if !exists { api.output_write(channel, &Scope{}) or { return err } }
	if api.shared.client_closed(client) { return cancelled() }
	mut latest := <-api.shared.cell.get().state
	text := latest.output[key].value.clone()
	api.shared.cell.get().state <- latest
	api.shared.emit(&Scope{ window: client.clone(), present: true }, Event{ kind: .reveal_output, plugin: api.id().clone(), key: channel.clone(), text: text })
}

pub fn (api &PluginApi) status_item(id &string, item ?StatusItem) {
	key := compound([api.id().clone(), id.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if value := item {
		if key !in state.status {
			mut count := 0
			for _, e in state.status { if e.plugin == *api.id() { count++ } }
			if count >= max_status_items { return }
		}
		if old := state.status[key] {
			if old.item == value { return }
		}
		state.status[key] = StatusEntry{ plugin: api.id().clone(), id: id.clone(), item: value.clone() }
	} else {
		if key !in state.status { return }
		state.status.delete(key)
	}
	emit_locked(mut state, &Scope{}, Event{
		kind:   .status_item_changed
		plugin: api.id().clone()
		id:     id.clone()
		status: if entry := state.status[key] {
			entry.item.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) check_status_menu(item &StatusItem) ! {
	mut actions := []NotificationAction{}
	for entry in item.menu {
		if entry.kind == .action {
			actions << NotificationAction{
				label:    entry.label.clone()
				command:  entry.command.clone()
				argument: if arg := entry.argument {
					arg.clone()
				} else {
					none
				}
			}
		}
	}
	check_actions(api, &actions) or { return err }
}

pub fn (api &PluginApi) window_status_item(client &string, id &string, item ?StatusItem) ! {
	key := compound([client.clone(), api.id().clone(), id.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if state.closed_clients[*client] || state.prompts_blocked[*api.id()] { return cancelled() }
	if value := item {
		if key !in state.window_status {
			mut count := 0
			for _, e in state.window_status {
				if e.client == *client && e.plugin == *api.id() { count++ }
			}
			if count >= max_status_items {
				return invalid('at most 8 status items per plugin window')
			}
		}
		state.window_status[key] = WindowStatusEntry{ client: client.clone(), plugin: api.id().clone(), id: id.clone(), item: value.clone() }
	} else {
		state.window_status.delete(key)
	}
	emit_locked(mut state, &Scope{ window: client.clone(), present: true }, Event{
		kind:   .window_status_item_changed
		plugin: api.id().clone()
		id:     id.clone()
		status: if entry := state.window_status[key] {
			entry.item.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) set_context(scope &Scope, key &string, value &Scope) ! {
	index := compound([if scope.present { scope.window.clone() } else { '' },
		if scope.present { 'window' } else { 'global' }, api.id().clone(), key.clone()])
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if scope.present && state.closed_clients[scope.window] { return }
	if value.present {
		if old := state.contexts[index] {
			if old.value == value.window { return }
		} else {
			mut count := 0
			for _, e in state.contexts { if e.plugin == *api.id() { count++ } }
			if count >= max_context_keys { return invalid('at most 100 context keys per plugin') }
		}
		state.contexts[index] = ContextEntry{ scope: scope.clone(), plugin: api.id().clone(), key: key.clone(), value: value.window.clone() }
	} else {
		if index !in state.contexts { return }
		state.contexts.delete(index)
	}
	emit_locked(mut state, scope, Event{
		kind:   .context_changed
		plugin: api.id().clone()
		key:    key.clone()
		text:   if value.present {
			value.window.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) task_begin(scope &Scope, title string, cancellable bool, cancel CancellationToken) u64 {
	id := api.shared.cell.get().next_task.add(1)
	mut state := <-api.shared.cell.get().state
	state.tasks[id] = TaskEntry{ plugin: api.id().clone(), cancel: cancel }
	emit_locked(mut state, scope, Event{ kind: .task_started, plugin: api.id().clone(), id: id.str(), title: title, flag: cancellable })
	api.shared.cell.get().state <- state
	return id
}

pub fn (api &PluginApi) task_report(id u64, done u32, total ?u32, message ?string) {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if id !in state.tasks { return }
	emit_locked(mut state, &Scope{}, Event{
		kind:   .task_progress
		plugin: api.id().clone()
		id:     id.str()
		done:   done
		total:  total
		text:   if m := message {
			m.clone()
		} else {
			none
		}
	})
}

pub fn (api &PluginApi) task_cancelled(id u64) bool {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	return state.tasks[id].cancelled
}

pub fn (api &PluginApi) task_end(id u64) { api.shared.end_task(id) }

pub fn (api &PluginApi) refresh_view(view &string) {
	api.shared.emit(&Scope{}, Event{ kind: .view_changed, plugin: api.id().clone(), key: view.clone() })
}

pub fn (api &PluginApi) post_view_message(view &string, message string) ! {
	mut declared := false
	// This remains a native view message boundary. The consumer must be ui2, never a web view.
	for point in ['views', 'customEditors', 'editorPanels', 'overlays', 'dialogs'] {
		for item in api.shared.ui_items(&point, api.id()) {
			if item.key == *view { declared = true }
		}
	}
	if !declared { return not_found('the plugin declares no view ${*view}') }
	api.shared.emit(&Scope{}, Event{ kind: .view_message, plugin: api.id().clone(), key: view.clone(), message: message })
}

pub fn (api &PluginApi) open_terminal(scope &Scope, title string, program &string, args []string, cwd &Scope) ! {
	binary := api.approved_program_in_project(program, cwd) or { return err }
	directory := api.spawn_dir(cwd)
	api.shared.emit(scope, Event{ kind: .open_terminal, plugin: api.id().clone(), title: title, command: ProcessCommand{ program: binary, args: args }, path: directory })
}

pub fn (api &PluginApi) open_location(scope &Scope, path &string, line u32, column u32) ! {
	api.shared.emit(scope, Event{ kind: .open_location, plugin: api.id().clone(), path: path.clone(), line: line, column: column })
}

pub fn (api &PluginApi) open_log_tab(client &string, key string, title string, log ServiceLog) ! {
	root := if p := api.shared.project_of(client) { window_scope(p.clone()) } else { Scope{} }
	_ = api.approved_program_in_project(&log.program, &root) or { return err }
	index := compound([api.id().clone(), client.clone()])
	mut state := <-api.shared.cell.get().state
	mut tabs := []LogTab{}
	if old := state.log_tabs[index] {
		for t in old.tabs {
			if t.key != key { tabs << LogTab{ key: t.key.clone(), log: t.log.clone() } }
		}
	}
	tabs << LogTab{ key: key.clone(), log: log.clone() }
	if tabs.len > max_log_tabs { tabs.delete(0) }
	state.log_tabs[index] = LogEntry{ plugin: api.id().clone(), window: client.clone(), tabs: tabs }
	emit_locked(mut state, &Scope{ window: client.clone(), present: true }, Event{ kind: .open_log_tab, plugin: api.id().clone(), key: key, title: title, log: log })
	api.shared.cell.get().state <- state
}

pub fn (api &PluginApi) locale() string {
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	return state.locale.clone()
}

fn setting_accepts(schema &SettingSchema, value &string) bool {
	decoded := json2.decode[json2.Any](value.clone()) or { return false }
	return match schema.kind {
		.any { true }
		.string { decoded is string }
		.boolean { decoded is bool }
		.number { decoded is f64 || decoded is int || decoded is i64 || decoded is u64 }
		.object { decoded is map[string]json2.Any }
		.array { decoded is []json2.Any }
	}
}

pub fn (api &PluginApi) setting(root &Scope, key &string) ?string {
	items := api.shared.ui_items(&literal_7c6ffffbc1, api.id())
	if items.len == 0 { return none }
	mut user := map[string]string{}
	if w := api.shared.workspace() { user = w.plugin_settings(api.id(), root) }
	for schema in items[0].settings {
		if schema.key == *key {
			if value := user[*key] {
				if setting_accepts(&schema, &value) { return value.clone() }
			}
			return schema.default_value.clone()
		}
	}
	return none
}

pub fn (s &Shared) changed_settings(pkg &Package, scope &Scope) []string {
	root := if scope.present {
		if p := s.project_of(&scope.window) { window_scope(p.clone()) } else { Scope{} }
	} else {
		Scope{}
	}
	api := PluginApi{ pkg: pkg.clone(), shared: s.clone() }
	mut current := map[string]string{}
	for item in s.ui_items(&literal_7c6ffffbc1, &pkg.manifest.id) {
		for schema in item.settings {
			if value := api.setting(&root, &schema.key) {
				current[schema.key.clone()] = value.clone()
			}
		}
	}
	index := compound([scope.window.clone(), scope.present.str(), pkg.manifest.id.clone()])
	mut state := <-s.cell.get().state
	defer { s.cell.get().state <- state }
	mut changed := []string{}
	if previous := state.setting_snapshots[index] {
		for key, value in current {
			if key !in previous.values || previous.values[key] != value { changed << key.clone() }
		}
	} else {
		changed = current.keys()
	}
	state.setting_snapshots[index] = SettingSnapshot{ scope: scope.clone(), plugin: pkg.manifest.id.clone(), values: current }
	changed.sort()
	return changed
}

pub fn decoration_color(color &string) ?string {
	if !color.starts_with('#') { return none }
	hex := color[1..]
	if hex.len !in [6, 8] { return none }
	for c in hex.bytes() {
		if !((c >= `0` && c <= `9`) || (c >= `a` && c <= `f`) || (c >= `A` && c <= `F`)) {
			return none
		}
	}
	return color.to_lower()
}

pub fn decoration_style(style &string) bool {
	return *style in ['highlight', 'search', 'added', 'modified', 'removed', 'warning', 'error',
		'info', 'typo', 'weak', 'underline', 'strikethrough', 'muted']
}

fn (api &PluginApi) decoration_root(path &string) string {
	mut best := ''
	if workspace := api.shared.workspace() {
		for root in workspace.projects() {
			if has_path_prefix(path, &root) && root.len > best.len { best = root.clone() }
		}
	}
	return if best.len > 0 { best } else { os.dir(path.clone()) }
}

pub fn (api &PluginApi) decorations(path &Scope, set &string, items []Decoration) ! {
	api.set_decorations(path, set, clone_array_decoration(&items), none, false) or { return err }
}

pub fn (api &PluginApi) file_decorations(path &Scope, set &string, file ?FileDecoration) ! {
	api.set_decorations(path, set, []Decoration{}, file, true) or { return err }
}

pub fn (api &PluginApi) file_icon_decorations(set &string, items []FileIcon) ! {
	api.set_file_icon_decorations(set, items) or { return err }
}

fn (api &PluginApi) set_decorations(path &Scope, set &string, items []Decoration, file ?FileDecoration, tree bool) ! {
	if set.len == 0 || set.len > 128 { return invalid('set id must be 1-128 bytes') }
	if items.len > 10000 { return invalid('decoration limit exceeded') }
	mut retained_file := ?FileDecoration(none)
	if f := file {
		retained_file = f.clone()
		if badge := f.badge {
			if badge.runes().len > 2 { return invalid('decoration limit exceeded') }
		}
		if note := f.note {
			if note.trim_space().len == 0 || note.runes().len > 200 || note.contains_any('\n\r') {
				return invalid('a file note is one non-empty line of at most 200 characters')
			}
		}
		if icon := f.icon { validate_id(&icon, &literal_e3d41d7cdb) or { return err } }
	}
	mut kept := []Decoration{}
	for item in items {
		mut d := item.clone()
		if original := d.colors {
			mut colors := original.clone()
			if color := colors.foreground {
				colors.foreground = decoration_color(&color) or { return invalid('decoration color ${color} is not #rrggbb or #rrggbbaa') }
			}
			if color := colors.background {
				colors.background = decoration_color(&color) or { return invalid('decoration color ${color} is not #rrggbb or #rrggbbaa') }
			}
			d.colors = if colors.foreground != none || colors.background != none {
				colors.clone()
			} else {
				none
			}
		}
		if !decoration_style(&d.style) && !(d.style.len == 0 && d.colors != none) { continue }
		if !position_before(d.range.start, d.range.end) {
			return invalid('reversed decoration range')
		}
		kept << d
	}
	mut replacement := []DecorationSet{}
	if path.present {
		mut keep_file := ?FileDecoration(none)
		if f := retained_file {
			if f.note != none || f.icon != none || decoration_style(&f.style) {
				keep_file = f.clone()
			}
		}
		replacement << DecorationSet{ root: api.decoration_root(&path.window), path: path.window.clone(), set_id: set.clone(), tree: tree, items: kept, file: keep_file }
	}
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	mut sets := []DecorationSet{}
	for old in state.decorations[*api.id()] {
		if !(old.tree == tree && old.set_id == *set && (!path.present || old.path == path.window)) {
			sets << old.clone()
		}
	}
	for replacement_set in replacement { sets << replacement_set.clone() }
	validate_decoration_limits(&sets, tree) or { return err }
	mut counts := map[string]int{}
	for s in sets { counts[s.path.clone()] += s.items.len }
	for _, count in counts {
		if count > 10000 { return invalid('at most 10000 decorations per file') }
	}
	state.decorations[api.id().clone()] = clone_array_decorationset(&sets)
	emit_locked(mut state, &Scope{}, Event{ kind: .decorations_changed, plugin: api.id().clone(), decorations: sets })
}

fn validate_decoration_limits(sets &[]DecorationSet, tree bool) ! {
	mut names := map[string]bool{}
	for set in *sets { if set.tree == tree { names[set.set_id.clone()] = true } }
	if names.len > 50 || json2.encode(sets).len > 4 << 20 {
		return invalid('decoration sets exceed plugin limits')
	}
}

fn (api &PluginApi) set_file_icon_decorations(set &string, items []FileIcon) ! {
	if set.len == 0 || set.len > 128 { return invalid('set id must be 1-128 bytes') }
	if items.len > 10000 { return invalid('at most 10000 file icons per set') }
	mut by_path := map[string]string{}
	for item in items {
		validate_id(&item.icon, &literal_e3d41d7cdb) or { return err }
		by_path[item.path.clone()] = item.icon.clone()
	}
	mut replacements := []DecorationSet{}
	mut paths := by_path.keys()
	paths.sort()
	for path in paths {
		replacements << DecorationSet{ root: api.decoration_root(&path), path: path.clone(), set_id: set.clone(), tree: true, file: FileDecoration{ icon: by_path[path].clone() } }
	}
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	mut sets := []DecorationSet{}
	for old in state.decorations[*api.id()] {
		if !(old.tree && old.set_id == *set) { sets << old.clone() }
	}
	sets << replacements
	validate_decoration_limits(&sets, true) or { return err }
	state.decorations[api.id().clone()] = clone_array_decorationset(&sets)
	emit_locked(mut state, &Scope{}, Event{ kind: .decorations_changed, plugin: api.id().clone(), decorations: sets })
}

pub fn (api &PluginApi) console_rules(rules []ConsoleRule) ! {
	normalized := api.shared.cell.get().services.normalize_console_rules(rules) or { return invalid(err.msg()) }
	mut state := <-api.shared.cell.get().state
	defer { api.shared.cell.get().state <- state }
	if normalized.len == 0 {
		state.console_rules.delete(*api.id())
	} else {
		state.console_rules[api.id().clone()] = clone_array_consolerule(&normalized)
	}
	emit_locked(mut state, &Scope{}, Event{ kind: .console_rules_changed, plugin: api.id().clone(), rules: normalized })
}
