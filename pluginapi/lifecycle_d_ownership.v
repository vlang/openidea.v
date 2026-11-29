module pluginapi

import os

fn environment_snapshot() map[string]string { return os.environ() }

pub fn (s &Shared) clear_plugin(plugin &string, subscriptions bool) {
	s.cell.get().services.withdraw_run_targets(plugin) or {}
	s.cell.get().services.run_configurations_clear(plugin) or {}
	mut state := <-s.cell.get().state
	clear_execution_state(mut state, plugin)
	s.cell.get().state <- state
	s.kill_processes(plugin)
	s.cell.get().services.ipc_clear(plugin) or {}
	s.cell.get().services.http_stream_clear(plugin) or {}
	s.cell.get().services.websocket_clear(plugin) or {}
	s.cell.get().services.loopback_clear(plugin) or {}
	mut next := <-s.cell.get().state
	for key, entry in next.output {
		if entry.key == *plugin {
			next.output.delete(key.clone())
			emit_locked(mut next, &Scope{}, Event{ kind: .output_changed, plugin: plugin.clone(), key: decode_compound_last(&key), text: none })
		}
	}
	for key, entry in next.status {
		if entry.plugin == *plugin {
			id := entry.id.clone()
			next.status.delete(key)
			emit_locked(mut next, &Scope{}, Event{ kind: .status_item_changed, plugin: plugin.clone(), id: id, status: none })
		}
	}
	for key, entry in next.window_status {
		if entry.plugin == *plugin {
			client := entry.client.clone()
			id := entry.id.clone()
			next.window_status.delete(key)
			emit_locked(mut next, &Scope{ window: client, present: true }, Event{ kind: .window_status_item_changed, plugin: plugin.clone(), id: id, status: none })
		}
	}
	if *plugin in next.decorations {
		next.decorations.delete(*plugin)
		emit_locked(mut next, &Scope{}, Event{ kind: .decorations_changed, plugin: plugin.clone() })
	}
	if *plugin in next.console_rules {
		next.console_rules.delete(*plugin)
		emit_locked(mut next, &Scope{}, Event{ kind: .console_rules_changed, plugin: plugin.clone() })
	}
	next.net_prompts.delete(*plugin)
	next.session_net_hosts.delete(*plugin)
	next.session_setting_hosts.delete(*plugin)
	for key, entry in next.contexts {
		if entry.plugin == *plugin {
			scope := entry.scope.clone()
			name := entry.key.clone()
			next.contexts.delete(key)
			emit_locked(mut next, &scope, Event{ kind: .context_changed, plugin: plugin.clone(), key: name, text: none })
		}
	}
	mut tasks := []u64{}
	for id, entry in next.tasks { if entry.plugin == *plugin { tasks << id } }
	paths := next.diagnostics[*plugin].clone()
	next.diagnostics.delete(*plugin)
	mut changed := false
	if subscriptions {
		changed = *plugin in next.subscriptions
		next.subscriptions.delete(*plugin)
		for key, entry in next.path_subscriptions {
			if entry.plugin == *plugin {
				next.path_subscriptions.delete(key)
				changed = true
			}
		}
	}
	s.cell.get().state <- next
	s.withdraw_prompts(plugin)
	for id in tasks { s.end_task(id) }
	if workspace := s.workspace() {
		for path in paths { workspace.publish_diagnostics(plugin, &path, []Diagnostic{}) or {} }
	}
	if subscriptions { s.cell.get().services.watches_remove_plugin(plugin) or {} }
	if changed { s.emit(&Scope{}, Event{ kind: .subscriptions_changed }) }
}

fn decode_compound_last(key &string) string {
	mut offset := 0
	mut last := ''
	for offset < key.len {
		colon := key[offset..].index(':') or { return last }
		length := key[offset..offset + colon].int()
		start := offset + colon + 1
		if length < 0 || start + length > key.len { return last }
		last = key[start..start + length].clone()
		offset = start + length
	}
	return last
}

fn clear_execution_state(mut state SharedState, plugin &string) {
	for key, entry in state.operations {
		if entry.plugin == *plugin { state.operations.delete(key) }
	}
	for key, entry in state.content_tabs {
		if entry.plugin == *plugin { state.content_tabs.delete(key) }
	}
	for key, entry in state.content_requests {
		if entry.plugin == *plugin { state.content_requests.delete(key) }
	}
	for key, entry in state.setting_snapshots {
		if entry.plugin == *plugin { state.setting_snapshots.delete(key) }
	}
}
