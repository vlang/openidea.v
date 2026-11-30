module pluginhost

import pluginapi
import sync.arc
import time

fn event_name(kind EventKind) string { return kind.str().replace('_', '-') }

fn event_capability(kind EventKind) ?string {
	if kind in [.action_performed, .input_mode_changed] { return 'input.events' }
	if kind in [.scheduled, .run_exited, .terminal_exited, .content_tab_action, .extensions_changed] {
		return none
	}
	return 'events'
}

fn capability_covers(grant &string, cap &string) bool {
	return *grant == *cap || (*grant == 'net:*' && cap.starts_with('net:'))
}

fn wants(p &LoadedPlugin, kind EventKind, runtime &[]EventKind) bool {
	name := event_name(kind)
	declared := p.manifest().activation.any(it.kind == .event && it.value == name)
	if !declared && kind !in *runtime { return false }
	data := <-p.cell.get().state
	usable := data.meta.status in [.active, .inactive]
	granted := if cap := event_capability(kind) {
		data.meta.granted.any(capability_covers(&it, &cap))
	} else {
		true
	}
	p.cell.get().state <- data
	return usable && granted
}

pub fn (h &PluginHost) event_kinds() []EventKind {
	state := <-h.cell.get().state
	subs := h.runtime_subscriptions_from(&state.subscriptions)
	h.cell.get().state <- state
	mut result := []EventKind{}
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		kinds := subs[*p.id()] or { []EventKind{} }
		for kind in all_event_kinds() {
			if kind !in result && wants(p, kind, &kinds) { result << kind }
		}
	}
	return result
}

fn all_event_kinds() []EventKind {
	return [.document_changed, .websocket_ready, .file_closed, .settings_changed, .input_mode_changed,
		.run_exited, .terminal_exited, .content_tab_action, .extensions_changed, .file_opened,
		.file_saved, .files_changed, .editor_focused, .caret_moved, .action_performed, .vcs_changed,
		.problems_changed, .project_closed, .watched_files_changed, .scheduled]
}

pub fn (h &PluginHost) set_subscriptions(id &string, kinds []EventKind, debounce ?time.Duration) {
	mut state := <-h.cell.get().state
	state.subscriptions[id.clone()] = kinds
	if duration := debounce {
		state.debounces[id.clone()] = duration
	} else {
		state.debounces.delete(*id)
	}
	h.cell.get().state <- state
}

fn (h &PluginHost) project_of(client &string) ?string {
	if root := h.cell.get().shared.project_of(client) { return root }
	state := <-h.cell.get().state
	result := if root := state.clients[*client] { ?string(root.clone()) } else { ?string(none) }
	h.cell.get().state <- state
	return result
}

fn (h &PluginHost) invocation(client ?string) Invocation {
	if label := client {
		root := h.project_of(&label)
		state := <-h.cell.get().state
		editor := if item := state.editors[label] {
			?EditorSnapshot(item.clone())
		} else {
			?EditorSnapshot(none)
		}
		h.cell.get().state <- state
		return Invocation{ client: label.clone(), workspace_root: root, editor: editor }
	}
	return Invocation{}
}

pub fn (h &PluginHost) post_window_events(client &string, events []WorkbenchEvent, editor ?EditorSnapshot) {
	mut state := <-h.cell.get().state
	if snapshot := editor {
		state.editors[client.clone()] = snapshot.clone()
	} else {
		state.editors.delete(*client)
	}
	h.cell.get().state <- state
	mut accepted := []WorkbenchEvent{}
	for event in events {
		if event.kind !in [.run_exited, .terminal_exited, .content_tab_action] {
			accepted << event.clone()
		}
	}
	h.post_events(client.clone(), accepted)
}

pub fn (h &PluginHost) post_events(client ?string, events []WorkbenchEvent) {
	h.post_events_from(client, events.clone(), none)
}

fn (h &PluginHost) retain_live(events &[]WorkbenchEvent, source ?FilesSource) []WorkbenchEvent {
	if origin := clone_optional_files_source(&source) {
		state := <-h.cell.get().state
		generation := state.project_generations[origin.project] or { origin.generation }
		h.cell.get().state <- state
		if generation != origin.generation {
			mut out := []WorkbenchEvent{}
			for event in *events { if event.kind != .files_changed { out << event.clone() } }
			return out
		}
	}
	return events.clone()
}

fn append_events(mut target []WorkbenchEvent, events &[]WorkbenchEvent) {
	for event in *events {
		if event.kind in [.files_changed, .watched_files_changed] {
			mut at := -1
			for index, old in target {
				if old.kind == event.kind && old.project == event.project {
					at = index
					break
				}
			}
			if at >= 0 {
				mut values := target[at].values.clone()
				for path in event.values { if path !in values { values << path.clone() } }
				old := target[at].clone()
				target[at] = WorkbenchEvent{ kind: old.kind, path: old.path.clone(), project: old.clone().project, plugin_id: old.plugin_id.clone(), values: values, generation: old.generation }
				continue
			}
		}
		target << event.clone()
	}
}

fn protected_event(kind EventKind) bool {
	return kind in [.files_changed, .watched_files_changed, .run_exited, .terminal_exited,
		.content_tab_action]
}

fn (h &PluginHost) post_events_from(client ?string, input []WorkbenchEvent, source ?FilesSource) {
	events := h.retain_live(&input, clone_optional_files_source(&source))
	if events.len == 0 { return }
	invocation := h.invocation(clone_optional_string(&client))
	state := <-h.cell.get().state
	subs := h.runtime_subscriptions_from(&state.subscriptions)
	owners := state.point_owners.clone()
	h.cell.get().state <- state
	mut groups := map[string][]WorkbenchEvent{}
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for plugin_index in 0 .. plugins.len {
		p := &plugins[plugin_index]
		runtime := subs[*p.id()] or { []EventKind{} }
		mut wanted := []WorkbenchEvent{}
		for event in events {
			if event.kind == .websocket_ready && event.plugin_id != *p.id() { continue }
			if !wants(p, event.kind, &runtime) { continue }
			if event.kind == .files_changed {
				if root := p.cell.get().dev_root {
					if invocation.workspace_root != ?string(root.clone()) { continue }
				}
			}
			if event.kind == .settings_changed {
				keys := h.cell.get().services.changed_settings(p.id(), &invocation)
				if keys.len > 0 {
					wanted << WorkbenchEvent{ kind: .settings_changed, values: keys }
				}
			} else if event.kind == .extensions_changed {
				mut own := []string{}
				for point in event.values { if owners[point] == *p.id() { own << point.clone() } }
				if own.len > 0 {
					wanted << WorkbenchEvent{ kind: .extensions_changed, values: own }
				}
			} else {
				wanted << event.clone()
			}
		}
		filtered := h.cell.get().services.event_filter(p.id(), &invocation, &wanted, &h.cell.get().shared) or {
			h.emit(clone_optional_string(&client), HostEvent{ kind: 'dependency_unavailable', plugin_id: p.id().clone(), body: err.msg() })
			continue
		}
		if filtered.len > 0 { groups[p.id().clone()] = filtered }
	}
	if groups.len == 0 { return }
	now := monotonic_now()
	// Never hold the catalog/queue channel while activating or invoking a runtime.
	mut current := <-h.cell.get().state
	for id, candidates in groups {
		mut wanted := candidates.clone()
		if origin := clone_optional_files_source(&source) {
			if (current.project_generations[origin.project] or { origin.generation }) != origin.generation {
				wanted = wanted.filter(it.kind != .files_changed)
			}
		}
		if wanted.len == 0 { continue }
		key := QueueKey{ plugin: id.clone(), client: clone_optional_string(&client) }
		index := key_of(&key)
		mut entry := current.queues[index] or { QueuedEvents{ key: key.clone(), queue: EventQueue{ since: now, last_event: now } } }
		entry.queue.last_event = now
		if origin := clone_optional_files_source(&source) {
			if previous := entry.queue.files_source {
				if previous.project != origin.project || previous.generation != origin.generation {
					entry.queue.events = entry.queue.events.filter(it.kind != .files_changed)
				}
			} else {
				entry.queue.events = entry.queue.events.filter(it.kind != .files_changed)
			}
			entry.queue.files_source = origin.clone()
		}
		append_events(mut entry.queue.events, &wanted)
		mut excess := entry.queue.events.len - max_queued_events
		if excess > 0 {
			mut trimmed := []WorkbenchEvent{}
			for event in entry.queue.events {
				if excess > 0 && !protected_event(event.kind) {
					excess--
					continue
				}
				trimmed << event.clone()
			}
			entry.queue.events = trimmed
		}
		current.queues[index] = entry
	}
	h.cell.get().state <- current
}

fn (h &PluginHost) queue_watched_changes(now i64) {
	changes := h.cell.get().services.take_watches()
	state := <-h.cell.get().state
	subs := h.runtime_subscriptions_from(&state.subscriptions)
	h.cell.get().state <- state
	mut accepted := []QueuedEvents{}
	for change in changes {
		mut p := h.get(&change.plugin) or { continue }
		defer { p.drop() }
		runtime := subs[change.plugin] or { []EventKind{} }
		if h.project_of(&change.client) != ?string(change.project.clone()) || !wants(&p, .watched_files_changed, &runtime) {
			continue
		}
		mut events := []WorkbenchEvent{}
		for event in change.events {
			events << WorkbenchEvent{ kind: .watched_files_changed, path: event.path.clone(), project: change.project.clone(), plugin_id: event.plugin_id.clone(), values: event.values.clone(), generation: event.generation }
		}
		accepted << QueuedEvents{ key: QueueKey{ plugin: change.plugin.clone(), client: change.client.clone() }, queue: EventQueue{ since: now, last_event: now, events: events } }
	}
	if accepted.len == 0 { return }
	mut current := <-h.cell.get().state
	for value in accepted {
		key := key_of(&value.key)
		mut entry := current.queues[key] or { QueuedEvents{ key: value.key.clone(), queue: EventQueue{ since: now } } }
		entry.queue.last_event = now
		append_events(mut entry.queue.events, &value.queue.events)
		current.queues[key] = entry
	}
	h.cell.get().state <- current
}

pub fn (h &PluginHost) flush_events() { h.flush_events_at(monotonic_now()) }

pub fn (h &PluginHost) flush_events_at(now i64) {
	h.queue_watched_changes(now)
	mut running := []string{}
	running_plugins := h.plugins()
	defer { drop_owned(running_plugins) }
	for index in 0 .. running_plugins.len {
		p := &running_plugins[index]
		if mut actor := p.actor() {
			defer { actor.drop() }
			if actor.is_alive() { running << p.id().clone() }
		}
	}
	mut state := <-h.cell.get().state
	mut debounces := state.debounces.clone()
	for id, duration in h.cell.get().shared.file_debounces() { debounces[id.clone()] = duration }
	mut due := []QueuedEvents{}
	keys := state.queues.keys()
	for key in keys {
		mut entry := state.queues[key]
		live := entry.key.plugin in running
		has_files := entry.queue.events.any(it.kind == .files_changed)
		has_scheduled := entry.queue.events.any(it.kind == .scheduled)
		has_watched := entry.queue.events.any(it.kind == .watched_files_changed)
		mut files_due := has_files
		mut debouncing := false
		if duration := debounces[entry.key.plugin] {
			if has_files {
				files_due = now - entry.queue.last_event >= i64(duration) || now - entry.queue.since >= i64(max_debounce_wait)
				debouncing = !files_due
			}
		}
		ordinary_due := live || has_watched || now - entry.queue.since >= i64(idle_batch) || entry.queue.events.len >= max_queued_events / 2 || has_scheduled
		if debouncing {
			if ordinary_due && entry.queue.events.any(it.kind != .files_changed) {
				mut others := []WorkbenchEvent{}
				mut files := []WorkbenchEvent{}
				for event in entry.queue.events {
					if event.kind == .files_changed {
						files << event.clone()
					} else {
						others << event.clone()
					}
				}
				due << QueuedEvents{ key: entry.key.clone(), queue: EventQueue{ since: entry.queue.since, last_event: entry.queue.last_event, events: others } }
				entry.queue.events = files
				state.queues[key.clone()] = entry
			} else {
				// Indexed owned map access transfers the value out. A batch that
				// is still waiting must be returned intact to its queue slot.
				state.queues[key.clone()] = entry
			}
		} else if files_due || ordinary_due {
			due << QueuedEvents{ key: entry.key.clone(), queue: entry.queue.clone() }
			state.queues.delete(key)
		} else {
			state.queues[key.clone()] = entry
		}
	}
	h.cell.get().state <- state
	mut changed := false
	for entry in due {
		if h.deliver(&entry.key.plugin, entry.key.clone().client, entry.queue.clone()) {
			changed = true
		}
	}
	finished_plugins := h.plugins()
	defer { drop_owned(finished_plugins) }
	for index in 0 .. finished_plugins.len {
		p := &finished_plugins[index]
		if mut actor := p.actor() {
			defer { actor.drop() }
			if !actor.is_alive() { h.reap(p, &actor, none) }
		}
	}
	if changed { h.changed() }
}

pub fn (h &PluginHost) wait_events(timeout time.Duration) bool {
	deadline := monotonic_now() + i64(timeout)
	for {
		h.flush_events()
		state := <-h.cell.get().state
		mut busy := state.queues.len > 0
		h.cell.get().state <- state
		plugins := h.plugins()
		defer { drop_owned(plugins) }
		for index in 0 .. plugins.len {
			p := &plugins[index]
			batches := <-p.cell.get().batches.get().state
			busy = busy || batches.pending > 0
			p.cell.get().batches.get().state <- batches
		}
		if !busy { return true }
		if monotonic_now() >= deadline { return false }
		time.sleep(5 * time.millisecond)
	}
	return false
}

fn (h &PluginHost) filter_delivery_events(p &LoadedPlugin, invocation &Invocation, events &[]WorkbenchEvent) []WorkbenchEvent {
	state := <-h.cell.get().state
	subscriptions := h.runtime_subscriptions_from(&state.subscriptions)
	runtime := subscriptions[*p.id()].clone()
	h.cell.get().state <- state
	filtered := h.cell.get().services.event_filter(p.id(), invocation, events, &h.cell.get().shared) or {
		h.emit(invocation.clone().client, HostEvent{ kind: 'dependency_unavailable', plugin_id: p.id().clone(), body: err.msg() })
		return []WorkbenchEvent{}
	}
	mut result := []WorkbenchEvent{}
	for event in filtered {
		if event.kind !in [.file_opened, .file_saved, .files_changed] || wants(p, event.kind, &runtime) {
			result << event.clone()
		}
	}
	return result
}

fn (h &PluginHost) deliver(id &string, client ?string, input EventQueue) bool {
	mut queue := input.clone()
	queue.events = h.retain_live(&queue.events, queue.clone().files_source)
	if queue.events.len == 0 { return false }
	if queue.events.any(it.kind == .files_changed) && queue.events.any(it.kind != .files_changed) {
		mut files := []WorkbenchEvent{}
		mut other := []WorkbenchEvent{}
		for event in queue.events {
			if event.kind == .files_changed {
				files << event.clone()
			} else {
				other << event.clone()
			}
		}
		changed := h.deliver(id, clone_optional_string(&client), EventQueue{ since: queue.since, last_event: queue.last_event, events: other })
		second := h.deliver(id, client, EventQueue{ since: queue.since, last_event: queue.last_event, events: files, files_source: queue.clone().files_source })
		return changed || second
	}
	mut p := h.get(id) or { return false }
	defer { p.drop() }
	invocation := h.invocation(clone_optional_string(&client))
	eligible := h.filter_delivery_events(&p, &invocation, &queue.events)
	if eligible.len == 0 { return false }
	data := <-p.cell.get().state
	pending := data.meta.pending.len > 0
	p.cell.get().state <- data
	if pending { return false }
	mut actor, activated := h.ensure_active(&p, clone_optional_string(&client)) or { return false }
	defer { actor.drop() }
	mut kinds := []EventKind{}
	for event in queue.events { if event.kind !in kinds { kinds << event.kind } }
	kinds.sort()
	filesystem := EventKind.files_changed in kinds
	mailbox := mailbox_key(&FilesQueueKey{ client: clone_optional_string(&client), root: invocation.clone().workspace_root })
	token := h.cell.get().next_token.add(1)
	mut batches := <-p.cell.get().batches.get().state
	queue.events = h.retain_live(&queue.events, queue.clone().files_source)
	if queue.events.len == 0 {
		p.cell.get().batches.get().state <- batches
		return activated
	}
	if batches.running == kinds && EventKind.scheduled !in kinds && EventKind.files_changed !in kinds && !kinds.any(it in [
		.run_exited,
		.terminal_exited,
		.content_tab_action,
	]) {
		actor.cancel_soft()
	}
	mut ordinary := ?EventQueue(none)
	if filesystem {
		if previous := batches.files_pending[mailbox] {
			mut same_actor := false
			if mut upgraded := previous.actor.upgrade() {
				same_actor = arc.ptr_eq(&upgraded, &actor.cell)
				upgraded.drop()
			}
			if same_actor {
				mut merged := previous.queue.clone()
				if origin := queue.files_source {
					same_source := if old := merged.files_source {
						old.project == origin.project && old.generation == origin.generation
					} else {
						false
					}
					if !same_source {
						merged.events.clear()
						merged.files_source = origin.clone()
					}
				}
				append_events(mut merged.events, &queue.events)
				batches.files_pending[mailbox.clone()] = PendingFiles{ queue: merged, actor: previous.actor.clone(), token: previous.token }
				p.cell.get().batches.get().state <- batches
				return activated
			}
		}
		batches.files_pending[mailbox.clone()] = PendingFiles{ queue: queue.clone(), actor: actor.cell.downgrade(), token: token }
	} else {
		ordinary = queue.clone()
	}
	batches.pending++
	p.cell.get().batches.get().state <- batches
	mut ticket := arc.new(BatchTicket{
		batches:   p.cell.get().batches.clone()
		files_key: if filesystem {
			?string(mailbox.clone())
		} else {
			?string(none)
		}
		token:     token
	})
	defer { ticket.drop() }
	mut delivery := EventDelivery{ host: h.clone(), plugin: p.clone(), invocation: invocation, kinds: kinds, mailbox: mailbox, ordinary: ordinary, ticket: ticket.clone() }
	defer { delivery.drop() }
	actor.post_event(&delivery)
	return activated
}

struct EventDelivery implements IClone, Drop {
mut:
	host       PluginHost
	plugin     LoadedPlugin
	invocation Invocation
	kinds      []EventKind
	mailbox    string
	ordinary   ?EventQueue
	ticket     arc.Arc[BatchTicket]
}

fn (delivery &EventDelivery) clone() EventDelivery {
	ordinary := if queue := delivery.ordinary {
		?EventQueue(queue.clone())
	} else {
		?EventQueue(none)
	}
	return EventDelivery{ host: delivery.host.clone(), plugin: delivery.plugin.clone(), invocation: delivery.invocation.clone(), kinds: delivery.kinds.clone(), mailbox: delivery.mailbox.clone(), ordinary: ordinary, ticket: delivery.ticket.clone() }
}

fn (mut delivery EventDelivery) drop() {
	delivery.ticket.drop()
	delivery.plugin.drop()
	delivery.invocation = Invocation{}
	delivery.kinds = []EventKind{}
	delivery.mailbox = ''.to_owned()
	delivery.ordinary = none
	delivery.host.drop()
}

fn execute_event_delivery(actor &Actor, delivery &EventDelivery, cancel &pluginapi.CancellationToken, budget time.Duration) ActorReply {
	host := &delivery.host
	plugin := &delivery.plugin
	invocation := &delivery.invocation
	filesystem := EventKind.files_changed in delivery.kinds
	mut batches := <-plugin.cell.get().batches.get().state
	mut queue := EventQueue{}
	if filesystem {
		if delivery.mailbox !in batches.files_pending {
			plugin.cell.get().batches.get().state <- batches
			return ActorReply{}
		}
		pending := batches.files_pending[delivery.mailbox].clone()
		if pending.token != delivery.ticket.get().token {
			plugin.cell.get().batches.get().state <- batches
			return ActorReply{}
		}
		queue = pending.queue.clone()
		batches.files_pending.delete(delivery.mailbox)
	} else {
		queue = delivery.ordinary or {
			plugin.cell.get().batches.get().state <- batches
			return ActorReply{}
		}
	}
	batches.running = delivery.kinds.clone()
	batches.running_token = delivery.ticket.get().token
	plugin.cell.get().batches.get().state <- batches
	queue.events = host.retain_live(&queue.events, queue.clone().files_source)
	if filesystem {
		if client := invocation.client {
			if host.project_of(&client) != invocation.workspace_root { return ActorReply{} }
		}
	}
	filtered := host.filter_delivery_events(plugin, invocation, &queue.events)
	if filtered.len == 0 { return ActorReply{} }
	events := host.cell.get().services.relative_events(invocation, filtered)
	request := CallRequest{ kind: .events, invocation: invocation.clone(), events: events }
	started := monotonic_now()
	result := actor.cell.get().invoke(actor.cell.get().id, &request, cancel, budget)
	if result.failure != .stopped {
		plugin.record_call(time.Duration(monotonic_now() - started), result.failure == .none, result.failure != .trap)
	}
	if result.failure in [.guest, .trap] {
		host.emit(none, HostEvent{ kind: 'runtime_error', plugin_id: plugin.id().clone(), body: result.message.clone() })
	}
	return result
}

fn (h &PluginHost) runtime_subscriptions_from(native &map[string][]EventKind) map[string][]EventKind {
	mut result := (*native).clone()
	for id, kinds in h.cell.get().shared.subscription_kinds() {
		mut translated := []EventKind{}
		for source in kinds {
			for kind in all_event_kinds() {
				if source.str() == kind.str() {
					translated << kind
					break
				}
			}
		}
		result[id.clone()] = translated
	}
	return result
}
