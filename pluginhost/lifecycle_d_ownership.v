module pluginhost

import os
import pluginapi
import sync.arc
import time

fn (h &PluginHost) new_loaded(pkg Package, source PluginSource, dev_root ?string, invalid bool) LoadedPlugin {
	docs := h.cell.get().services.docs(&pkg) or { PluginDocs{ description: pkg.manifest.description.clone(), change_notes: pkg.manifest.clone().change_notes } }
	icon_reply := h.cell.get().services.icon(&pkg) or { pluginapi.MaybeString{} }
	icon := maybe_string_value(&icon_reply)
	state := chan PluginState{cap: 1}
	state <- PluginState{ meta: new_meta() }
	activating := chan bool{cap: 1}
	activating <- true
	batches := chan Batches{cap: 1}
	batches <- Batches{}
	return LoadedPlugin{
		cell: arc.new(PluginCell{
			pkg:        pkg
			docs:       docs
			icon:       icon
			invalid:    invalid
			source:     source
			dev_root:   dev_root
			serial:     h.cell.get().next_token.add(1)
			state:      state
			activating: activating
			batches:    arc.new(BatchCell{ state: batches })
		})
	}
}

fn (h &PluginHost) prepare(pkg &Package) !PreparedSet {
	_ := h.cell.get().services.icon(pkg) or { return err }
	docs := h.cell.get().services.docs(pkg) or { return err }
	mut prepared := h.cell.get().services.prepare(pkg) or { return err }
	check_setting_grants(pkg) or { return err }
	mut files := docs.files.clone()
	if icon := pkg.manifest.icon { files << icon.clone() }
	if icon := pkg.manifest.icon_dark { files << icon.clone() }
	for file in files { if file !in prepared.files { prepared.files << file.clone() } }
	return prepared
}

fn (h &PluginHost) validate_package(src &string) !(Package, PreparedSet) {
	manifest := h.cell.get().services.load_manifest(src) or { return err }
	pkg := Package{ manifest: manifest, dir: src.clone() }
	prepared := h.prepare(&pkg) or { return err }
	if wasm := pkg.manifest.wasm {
		file := os.join_path(src.clone(), wasm.clone())
		if !os.is_file(file.clone()) {
			return error('${wasm} is missing (referenced by plugin.toml); build the plugin first')
		}
		cache := h.component_cache()
		h.cell.get().services.compile(&file, &cache) or { return err }
	}
	return pkg, prepared
}

fn (h &PluginHost) register_dir(dir &string, source PluginSource, dev_root ?string) (string, ?LoadedPlugin) {
	mut problem := ?string(none)
	mut manifest := h.cell.get().services.load_manifest(dir) or {
		problem = err.msg()
		mut standin := placeholder_manifest(dir)
		if source == .installed {
			relative := dir.trim_string_left(h.cell.get().plugins_dir + os.path_separator)
			if relative != *dir { standin.id = relative.split(os.path_separator)[0].clone() }
		}
		standin
	}
	id := manifest.id.clone()
	digest := if source == .installed {
		content := os.read_file(os.join_path(dir.clone(), '.package-hash')) or { '' }
		content.trim_space().clone()
	} else {
		''.to_owned()
	}
	pkg := Package{ manifest: manifest, dir: dir.clone(), digest: digest }
	mut p := h.new_loaded(pkg, source, dev_root, problem != none)
	defer { p.drop() }
	mut state := <-h.cell.get().state
	if id in state.plugins {
		h.cell.get().state <- state
		return id, none
	}
	state.plugins[id.clone()] = p.clone()
	enabled := id !in state.persisted.disabled
	h.cell.get().state <- state
	if reason := problem {
		h.set_failed(&p, reason.clone())
		return id, none
	}
	if enabled { return id, p.clone() }
	return id, none
}

fn (h &PluginHost) load_dir(dir &string, source PluginSource, dev_root ?string) string {
	id, pending := h.register_dir(dir, source, dev_root)
	if mut p := pending {
		defer { p.drop() }
		h.start(&p)
	}
	return id
}

pub fn (h &PluginHost) load_all() {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	h.restore_pending_uninstalls()
	dirs := package_dirs(h.plugins_dir())
	h.migrate_grants(&dirs)
	mut pending := []LoadedPlugin{}
	defer { drop_owned(pending) }
	for dir in dirs {
		if !h.is_loaded_from(&dir) {
			_, next := h.register_dir(&dir, .installed, none)
			if mut p := next {
				defer { p.drop() }
				pending << p.clone()
			}
		}
	}
	links := h.links()
	for dir in links.paths {
		if !h.is_loaded_from(&dir) && os.is_file(os.join_path(dir.clone(), 'plugin.toml')) {
			_, next := h.register_dir(&dir, .linked, none)
			if mut p := next {
				defer { p.drop() }
				pending << p.clone()
			}
		}
	}
	ordered := h.in_start_order(&pending)
	defer { drop_owned(ordered) }
	for index in 0 .. ordered.len { h.start(&ordered[index]) }
	mut state := <-h.cell.get().state
	state.initial_load = true
	h.cell.get().state <- state
	h.changed()
}

fn (h &PluginHost) in_start_order(plugins &[]LoadedPlugin) []LoadedPlugin {
	mut pending := []LoadedPlugin{}
	defer { drop_owned(pending) }
	for index in 0 .. plugins.len { pending << plugins[index].clone() }
	mut result := []LoadedPlugin{}
	for pending.len > 0 {
		mut selected := -1
		for i in 0 .. pending.len {
			mut waiting := false
			for need in pending[i].manifest().depends {
				for j in 0 .. pending.len { if *pending[j].id() == need { waiting = true } }
			}
			if !waiting {
				selected = i
				break
			}
		}
		if selected < 0 { selected = 0 }
		result << pending[selected].clone()
		pending[selected].drop()
		pending.delete(selected)
	}
	return result
}

pub fn (h &PluginHost) startup_finished() {
	mut state := <-h.cell.get().state
	if state.startup_finished {
		h.cell.get().state <- state
		return
	}
	state.startup_finished = true
	h.cell.get().state <- state
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.status() == .inactive && p.manifest().activation.any(it.kind == .startup_finished) {
			mut actor, _ := h.ensure_active(p, none) or { continue }
			defer { actor.drop() }
		}
	}
	h.changed()
}

fn (h &PluginHost) component_cache() string {
	return os.join_path(h.cell.get().plugins_dir.clone(), '.cache', 'components')
}

pub fn (h &PluginHost) warm_component_cache() {
	mut digests := []string{}
	mut files := []string{}
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.cell.get().pkg.digest.len > 0 { digests << p.cell.get().pkg.digest.clone() }
		if p.status() != .disabled {
			if wasm := p.manifest().wasm { files << os.join_path(p.dir().clone(), wasm.clone()) }
		}
	}
	h.cell.get().services.prune_index(&digests)
	cache := h.component_cache()
	mut keep := []string{}
	for file in files {
		name := h.cell.get().services.precompile(&file, &cache) or {
			h.emit(none, HostEvent{ kind: 'warning', body: err.msg() })
			continue
		}
		keep << name
	}
	entries := os.ls(cache.clone()) or { return }
	for name in entries {
		if name !in keep { os.rm(os.join_path(cache.clone(), name.clone())) or {} }
	}
}

pub fn (h &PluginHost) activation_event(event &ActivationEvent, project ?string) {
	mut changed := false
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.status() != .inactive { continue }
		if root := p.cell.get().dev_root {
			if project == none || root != (clone_optional_string(&project) or { '' }) { continue }
		}
		if p.manifest().activation.any(activation_matches(&it, event)) {
			mut actor, _ := h.ensure_active(p, none) or { continue }
			defer { actor.drop() }
			changed = true
		}
	}
	if changed { h.changed() }
}

pub fn (h &PluginHost) wait_initial_load(timeout time.Duration) bool {
	end := monotonic_now() + i64(timeout)
	for {
		state := <-h.cell.get().state
		done := state.initial_load
		h.cell.get().state <- state
		if done { return true }
		if monotonic_now() >= end { return false }
		time.sleep(time.millisecond)
	}
	return false
}

pub fn (h &PluginHost) restrict_project(root &string) {
	h.cleanup('withdraw_run_targets', root)
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.cell.get().dev_root == ?string(root.clone()) { h.unload(p.id()) }
	}
	h.changed()
}

pub fn (h &PluginHost) sync_project(root &string) {
	if !h.trusted(root) {
		h.restrict_project(root)
		return
	}
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	base := os.join_path(root.clone(), '.openidea', 'plugins')
	dirs := package_dirs(&base)
	mut changed := false
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.cell.get().dev_root == ?string(root.clone()) && *p.dir() !in dirs {
			h.unload(p.id())
			changed = true
		}
	}
	for dir in dirs {
		if !h.is_loaded_from(&dir) {
			h.load_dir(&dir, .dev, root.clone())
			changed = true
		}
	}
	if changed { h.changed() }
}

pub fn (h &PluginHost) sync_links() {
	links := h.links()
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut changed := false
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if p.cell.get().source == .linked && *p.dir() !in links.paths {
			h.unload(p.id())
			changed = true
		}
	}
	for dir in links.paths {
		if !h.is_loaded_from(&dir) && os.is_file(os.join_path(dir.clone(), 'plugin.toml')) {
			h.load_dir(&dir, .linked, none)
			changed = true
		}
	}
	if changed {
		h.reconcile()
		h.changed()
	}
}

pub fn (h &PluginHost) link(dir &string) !PluginInfo {
	if !os.exists(dir.clone()) { return error('plugin directory does not exist') }
	canonical := os.real_path(dir.clone())
	_ := h.cell.get().services.load_manifest(&canonical) or { return err }
	mut links := h.links()
	if canonical !in links.paths {
		links.paths << canonical.clone()
		h.save_links(&links) or { return err }
	}
	h.sync_links()
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if *p.dir() == canonical { return h.info(p) }
	}
	return error("the linked plugin's id is already in use")
}

pub fn (h &PluginHost) unlink(id &string) ! {
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	if p.cell.get().source != .linked { return error('plugin ${*id} is not linked') }
	mut links := h.links()
	links.paths = links.paths.filter(it != *p.dir())
	h.save_links(&links) or { return err }
	h.sync_links()
}

pub fn (h &PluginHost) set_enabled(id &string, enabled bool) ! {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	mut state := <-h.cell.get().state
	if enabled {
		state.persisted.disabled = state.persisted.disabled.filter(it != *id)
	} else if *id !in state.persisted.disabled {
		state.persisted.disabled << id.clone()
	}
	h.cell.get().state <- state
	h.save_state()
	h.stop(&p)
	if enabled {
		h.start(&p)
	} else {
		mut data := <-p.cell.get().state
		data.meta.status = .disabled
		p.cell.get().state <- data
	}
	h.reconcile()
	if enabled { h.restart_optional_dependents(id) }
	h.changed()
}

pub fn (h &PluginHost) reload(id &string) !PluginInfo {
	_ := <-h.cell.get().lifecycle
	defer { h.cell.get().lifecycle <- true }
	mut p := h.get(id) or { return err }
	defer { p.drop() }
	h.check_not_uninstalling(&p) or { return err }
	dir := p.dir().clone()
	source := p.cell.get().source
	root := p.root()
	h.unload(id)
	next := h.load_dir(&dir, source, root)
	h.settle_dependents(&next)
	h.changed()
	return h.info_of(&next) or { return err }
}

fn (h &PluginHost) unload(id &string) {
	mut state := <-h.cell.get().state
	p := if loaded := state.plugins[*id] {
		?LoadedPlugin(loaded.clone())
	} else {
		?LoadedPlugin(none)
	}
	state.plugins.delete(*id)
	h.cell.get().state <- state
	if mut plugin := p {
		defer { plugin.drop() }
		h.stop(&plugin)
	}
}

fn (h &PluginHost) check_not_uninstalling(p &LoadedPlugin) ! {
	data := <-p.cell.get().state
	uninstalling := data.meta.uninstalling
	p.cell.get().state <- data
	if uninstalling { return error('Uninstall incomplete; retry Uninstall to finish cleanup.') }
	if p.cell.get().source == .installed { h.check_uninstall_pending(p.id()) or { return err } }
}

fn (h &PluginHost) start(p &LoadedPlugin) {
	h.check_not_uninstalling(p) or {
		data := <-p.cell.get().state
		uninstalling := data.meta.uninstalling
		p.cell.get().state <- data
		if !uninstalling { h.set_failed(p, err.msg()) }
		return
	}
	if reason := h.blocked_reason(p) {
		mut data := <-p.cell.get().state
		data.meta.status = .blocked
		data.meta.error = reason.clone()
		p.cell.get().state <- data
		return
	}
	h.dispose(p.id())
	h.cleanup('clear_provider_diagnostics', p.id())
	if p.cell.get().source == .installed {
		signature := h.signature(p.id(), p.dir())
		if reason := signature.revoked {
			h.set_failed(p, 'revoked: ${reason}')
			return
		}
		if reason := signature.problem {
			h.set_failed(p, reason.clone())
			return
		}
		mut data := <-p.cell.get().state
		data.meta.publisher = signature.clone().publisher
		p.cell.get().state <- data
	}
	prepared := h.prepare(&p.cell.get().pkg) or {
		h.set_failed(p, err.msg())
		return
	}
	hash := h.package_hash_of(p)
	subject := p.subject()
	request := request_for(&subject, p.manifest(), &hash, &prepared.capabilities)
	decision := h.decide(&request)
	h.save_ledger()
	mut data := <-p.cell.get().state
	data.meta.warnings = prepared.warnings.clone()
	data.meta.declared_extra = prepared.capabilities.clone()
	data.meta.error = none
	if !decision.allowed {
		data.meta.status = .needs_consent
		data.meta.pending = decision.pending.clone()
		data.meta.granted.clear()
		p.cell.get().state <- data
		return
	}
	p.cell.get().state <- data
	h.cell.get().services.commit(&p.cell.get().pkg, &prepared) or {
		h.set_failed(p, err.msg())
		return
	}
	mut state := <-h.cell.get().state
	state.ui << prepared.items.clone()
	h.cell.get().state <- state
	h.sync_api_ui(p.id(), &prepared.items)
	mut granted := decision.granted.clone()
	for net in h.net_settings(p) {
		if host := net.host { granted << if net.http { 'net.http:${host}' } else { 'net:${host}' } }
	}
	mut ready := <-p.cell.get().state
	ready.meta.granted = granted
	ready.meta.pending = decision.pending.clone()
	ready.meta.status = if p.manifest().wasm != none { .inactive } else { .@static }
	p.cell.get().state <- ready
	snapshot := <-h.cell.get().state
	startup := snapshot.startup_finished
	h.cell.get().state <- snapshot
	if startup && p.manifest().activation.any(it.kind == .startup_finished) {
		mut actor, _ := h.ensure_active(p, none) or { return }
		defer { actor.drop() }
	}
}

fn (h &PluginHost) ensure_active(p &LoadedPlugin, client ?string) !(Actor, bool) {
	for _ in 0 .. 2 {
		h.check_not_uninstalling(p) or { return err }
		current := p.actor()
		if mut actor := current {
			defer { actor.drop() }
			if actor.is_alive() { return actor.clone(), false }
			h.reap(p, &actor, clone_optional_string(&client))
		}
		_ := <-p.cell.get().activating
		actor, activated := h.activate_locked(p) or {
			p.cell.get().activating <- true
			message := err.msg()
			if message == 'RETRY_ACTIVATION' {
				if mut stopped := p.actor() {
					defer { stopped.drop() }
					h.reap(p, &stopped, clone_optional_string(&client))
				}
				continue
			}
			if message.starts_with('UNAVAILABLE:') {
				return error(message.all_after('UNAVAILABLE:'))
			}
			if rollback := h.roll_back_failed_update(p, &message, clone_optional_string(&client)) {
				return error(rollback)
			}
			if message.starts_with('TRAP:') {
				h.crashed(p, &message, clone_optional_string(&client))
			} else {
				h.fail(p, &message, clone_optional_string(&client))
			}
			return err
		}
		p.cell.get().activating <- true
		return actor, activated
	}
	return error('plugin ${*p.id()} stopped while activating; try again')
}

fn (p &LoadedPlugin) actor() ?Actor {
	data := <-p.cell.get().state
	result := if actor := data.runtime { ?Actor(actor.clone()) } else { ?Actor(none) }
	p.cell.get().state <- data
	return result
}

fn (h &PluginHost) activate_locked(p &LoadedPlugin) !(Actor, bool) {
	h.check_not_uninstalling(p) or { return err }
	state := <-h.cell.get().state
	present := if existing := state.plugins[*p.id()] {
		existing.cell.get().serial == p.cell.get().serial
	} else {
		false
	}
	h.cell.get().state <- state
	if !present { return error('UNAVAILABLE:no plugin ${*p.id()}') }
	if mut actor := p.actor() {
		defer { actor.drop() }
		if actor.is_alive() { return actor.clone(), false }
		return error('RETRY_ACTIVATION')
	}
	data := <-p.cell.get().state
	meta := data.meta.clone()
	p.cell.get().state <- data
	if meta.status != .inactive {
		return error('UNAVAILABLE:plugin ${*p.id()} cannot be activated')
	}
	if at := meta.retry_at {
		if at > monotonic_now() {
			return error('UNAVAILABLE:plugin ${*p.id()} crashed and restarts in ${f64(at - monotonic_now()) / f64(time.second):.1}s')
		}
	}
	wasm := p.manifest().wasm or { return error('UNAVAILABLE:plugin ${*p.id()} has no code') }
	started := monotonic_now()
	file := os.join_path(p.dir().clone(), wasm.clone())
	cache := h.component_cache()
	h.cell.get().services.compile(&file, &cache) or { return err }
	instance := h.cell.get().services.activate(&p.cell.get().pkg, &meta.granted, &h.cell.get().limits, h.api_for(p)) or { return err }
	actor := new_actor(instance, &h.cell.get().services)
	mut host := <-h.cell.get().state
	host.updates.delete(*p.id())
	h.cell.get().state <- host
	mut active := <-p.cell.get().state
	active.runtime = actor.clone()
	active.meta.status = .active
	active.meta.has_syntax = instance.has_syntax
	active.meta.has_run_target_validation = instance.has_run_target_validation
	active.meta.stats.activations++
	active.meta.stats.activation_ms = f64(monotonic_now() - started) / f64(time.millisecond)
	p.cell.get().state <- active
	h.cell.get().shared.allow_prompts(p.id())
	return actor, true
}

fn (h &PluginHost) record_call(p &LoadedPlugin, elapsed time.Duration, ok bool, healthy bool) {
	p.record_call(elapsed, ok, healthy)
}

fn (h &PluginHost) reap(p &LoadedPlugin, actor &Actor, client ?string) {
	if actor.is_alive() { return }
	mut data := <-p.cell.get().state
	if current := data.runtime {
		if arc.ptr_eq(&current.cell, &actor.cell) { data.runtime = none }
	}
	p.cell.get().state <- data
	message := actor.take_crash() or { return }
	h.cleanup('clear_navigation', p.id())
	h.cleanup('clear_endpoints', p.id())
	if message.starts_with('CANCELLED') {
		mut reset := <-p.cell.get().state
		if reset.meta.status == .active { reset.meta.status = .inactive }
		p.cell.get().state <- reset
		h.changed()
		return
	}
	h.crashed(p, &message, client)
}

fn (h &PluginHost) crashed(p &LoadedPlugin, message &string, client ?string) {
	h.cleanup('clear_provider_diagnostics', p.id())
	mut data := <-p.cell.get().state
	data.meta.failures++
	data.meta.stats.crashes++
	failures := data.meta.failures
	p.cell.get().state <- data
	maximum := if h.cell.get().limits.max_failures < 1 {
		u32(1)
	} else {
		h.cell.get().limits.max_failures
	}
	if failures >= maximum {
		reason := if failures > 1 {
			'${*message} (crashed ${failures} times in a row)'
		} else {
			message.clone()
		}
		h.fail(p, &reason, client)
		return
	}
	mut retry := <-p.cell.get().state
	if retry.meta.status == .active { retry.meta.status = .inactive }
	retry.meta.error = message.clone()
	retry.meta.retry_at = monotonic_now() + i64(h.cell.get().limits.backoff(failures))
	p.cell.get().state <- retry
	if failures == 1 {
		h.emit(clone_optional_string(&client), HostEvent{ kind: 'notification', plugin_id: p.id().clone(), level: 'warning', title: 'Plugin “${p.manifest().name}” crashed', body: '${*message}\nIt restarts the next time it is needed.' })
	}
	h.changed()
}

fn (h &PluginHost) reclaim(p &LoadedPlugin, actor &Actor) bool {
	mut locked := false
	select {
		_ := <-p.cell.get().activating {
			locked = true
		}
		else {
		}
	}
	if !locked { return false }
	defer { p.cell.get().activating <- true }
	mut data := <-p.cell.get().state
	matches := if current := data.runtime {
		arc.ptr_eq(&current.cell, &actor.cell)
	} else {
		false
	}
	if !matches || actor.is_busy() {
		p.cell.get().state <- data
		return false
	}
	data.runtime = none
	if data.meta.status == .active { data.meta.status = .inactive }
	data.meta.stats.reclaims++
	p.cell.get().state <- data
	actor.stop(false)
	h.cell.get().shared.kill_processes(p.id())
	return true
}

fn (h &PluginHost) stop(p &LoadedPlugin) {
	h.cleanup('stop_native_terminals', p.id())
	h.cleanup('clear_navigation', p.id())
	h.cleanup('clear_endpoints', p.id())
	h.cell.get().shared.block_prompts(p.id())
	_ := <-p.cell.get().activating
	h.cell.get().shared.block_prompts(p.id())
	mut data := <-p.cell.get().state
	if data.meta.status in [.active, .inactive] { data.meta.status = .disabled }
	actor := if current := data.runtime { ?Actor(current.clone()) } else { ?Actor(none) }
	data.runtime = none
	p.cell.get().state <- data
	p.cell.get().activating <- true
	if mut running := actor {
		defer { running.drop() }
		running.stop(true)
	}
	h.dispose(p.id())
	h.cleanup('clear_provider_diagnostics', p.id())
	h.cell.get().shared.clear_plugin(p.id(), true)
	mut state := <-h.cell.get().state
	for key, queued in state.queues { if queued.key.plugin == *p.id() { state.queues.delete(key) } }
	h.cell.get().state <- state
}

fn (h &PluginHost) set_failed(p &LoadedPlugin, message string) {
	h.cleanup('clear_navigation', p.id())
	h.cleanup('clear_endpoints', p.id())
	h.dispose(p.id())
	h.cleanup('clear_provider_diagnostics', p.id())
	mut data := <-p.cell.get().state
	data.meta.status = .failed
	data.meta.error = message
	p.cell.get().state <- data
	h.cleanup('stop_native_terminals', p.id())
}

fn (h &PluginHost) fail(p &LoadedPlugin, message &string, client ?string) {
	mut data := <-p.cell.get().state
	actor := if a := data.runtime { ?Actor(a.clone()) } else { ?Actor(none) }
	data.runtime = none
	p.cell.get().state <- data
	if mut a := actor {
		defer { a.drop() }
		a.stop(false)
	}
	h.cell.get().shared.clear_plugin(p.id(), true)
	h.set_failed(p, message.clone())
	h.emit(client, HostEvent{ kind: 'notification', plugin_id: p.id().clone(), level: 'error', title: 'Plugin “${p.manifest().name}” was disabled', body: message.clone() })
	h.changed()
}

fn (h &PluginHost) cleanup(operation string, id &string) {
	h.cell.get().services.cleanup(&operation, id) or { h.emit(none, HostEvent{ kind: 'dependency_unavailable', plugin_id: id.clone(), body: err.msg() }) }
}

fn (h &PluginHost) dispose(id &string) {
	h.cell.get().services.dispose(id)
	h.cell.get().shared.replace_plugin_ui(id, []pluginapi.UiContribution{})
	mut state := <-h.cell.get().state
	state.ui = state.ui.filter(it.plugin_id != *id)
	h.cell.get().state <- state
}

fn (h &PluginHost) blocked_reason(p &LoadedPlugin) ?string {
	if p.manifest().depends.len == 0 { return none }
	mut snapshots := []PluginInfo{}
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		candidate := &plugins[index]
		snapshots << PluginInfo{ id: candidate.id().clone(), status: candidate.status() }
	}
	relation := h.cell.get().services.dependencies(p.id(), &snapshots) or { return err.msg() }
	return relation.clone().blocked
}

fn (h &PluginHost) reconcile() {
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if h.is_disabled(p.id()) || p.cell.get().invalid { continue }
		reason := h.blocked_reason(p)
		if reason != none && p.status().is_live() {
			h.stop(p)
			h.start(p)
		} else if reason == none && p.status() == .blocked {
			h.start(p)
		}
	}
}

fn (h &PluginHost) settle_dependents(_ &string) { h.reconcile() }

fn (h &PluginHost) restart_optional_dependents(id &string) {
	plugins := h.plugins()
	defer { drop_owned(plugins) }
	for index in 0 .. plugins.len {
		p := &plugins[index]
		if *id in p.manifest().depends && p.status().is_live() {
			h.stop(p)
			h.start(p)
		}
	}
}
