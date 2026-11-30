module withost

import pluginapi
import time
import os

fn invalid(message string) IError { return pluginapi.HostError{ kind: .invalid, message: message } }

fn denied(message string) IError { return pluginapi.HostError{ kind: .denied, message: message } }

fn failed(message string) IError { return pluginapi.HostError{ kind: .failed, message: message } }

fn not_found(message string) IError {
	return pluginapi.HostError{ kind: .not_found, message: message }
}

pub fn to_wit(e &pluginapi.HostError) pluginapi.HostError {
	return pluginapi.HostError{ kind: if e.kind == .missing_dependency { .failed } else { e.kind }, message: e.message.clone() }
}

pub fn guest_error(e &pluginapi.HostError) pluginapi.HostError {
	return pluginapi.HostError{ kind: e.kind, message: clip(&e.message, max_title * 16) }
}

pub fn refusal_to_wit(capability &string, is_denied bool) pluginapi.HostError {
	return pluginapi.HostError{ kind: if is_denied { .denied } else { .invalid }, message: capability.clone() }
}

pub fn notification_level(level pluginapi.NotificationLevel) pluginapi.NotificationLevel {
	return level
}

pub fn pos(p pluginapi.Position) pluginapi.Position {
	return pluginapi.Position{ line: p.line, character: p.character }
}

pub fn range_to_wit(r &pluginapi.Range) pluginapi.Range {
	return pluginapi.Range{ start: pos(r.start), end: pos(r.end) }
}

pub fn core_range(r pluginapi.Range) pluginapi.Range {
	return pluginapi.Range{ start: pos(r.start), end: pos(r.end) }
}

pub fn clip(text &string, max int) string {
	if text.len <= max { return text.clone() }
	mut end := max
	for end > 0 && ((*text)[end] & 0xc0) == 0x80 { end-- }
	return text[..end].clone()
}

fn opt_clip(text ?string, max int) ?string {
	mut clipped := ?string(none)
	if value := text { clipped = clip(&value, max) }
	return clipped
}

fn opt_scope(text ?string) pluginapi.Scope {
	mut scope := pluginapi.Scope{}
	if value := text { scope = pluginapi.Scope{ present: true, window: value.clone() } }
	return scope
}

fn has_controls(text &string) bool {
	for c in text.runes() { if c < 32 || (c >= 127 && c <= 159) { return true } }
	return false
}

fn clone_grants(grants &[]pluginapi.Capability) []pluginapi.Capability {
	mut out := []pluginapi.Capability{}
	for g in grants { out << g.clone() }
	return out
}

fn native_absolute(path &string) bool { return os.is_abs_path(path.clone()) }

pub fn capability_name(cap &pluginapi.Capability) string {
	return match cap.kind {
		.net { 'net:${cap.host}' }
		.net_http { 'net.http:${cap.host}' }
		.net_ask { 'net:ask' }
		.net_setting {
			if cap.http { 'net.http:setting:${cap.key}' } else { 'net:setting:${cap.key}' }
		}
		.process { 'process:${cap.key}' }
		.other { cap.key.clone() }
	}
}

pub fn capability_covers(grant &pluginapi.Capability, cap &pluginapi.Capability) bool {
	if grant.kind != cap.kind { return false }
	if grant.kind in [.net, .net_http] { return capability_host_matches(grant, cap) }
	if grant.kind == .net_setting { return grant.key == cap.key && grant.http == cap.http }
	if grant.key == cap.key { return true }
	if grant.kind == .other {
		if grant.key.starts_with('ipc:') && cap.key.starts_with('ipc:') {
			return capability_ipc_matches(grant, cap)
		}
		if grant.key.starts_with('fs.read:') && cap.key.starts_with('fs.read:') {
			return capability_path_matches(grant, cap, 8)
		}
		if grant.key.starts_with('fs.write:') && cap.key.starts_with('fs.write:') {
			return capability_path_matches(grant, cap, 9)
		}
	}
	return false
}

fn capability_host_matches(grant &pluginapi.Capability, cap &pluginapi.Capability) bool {
	host := cap.host.trim_right('.').to_lower()
	pattern := grant.host.to_lower()
	return host == pattern || (pattern.starts_with('*.') && host.len > pattern.len - 1 && host.ends_with(pattern[1..]))
}

fn capability_ipc_matches(grant &pluginapi.Capability, cap &pluginapi.Capability) bool {
	pattern := grant.key[4..].clone()
	name := cap.key[4..].clone()
	return ipc_matches(&pattern, &name)
}

fn capability_path_matches(grant &pluginapi.Capability, cap &pluginapi.Capability, prefix_length int) bool {
	base := grant.key[prefix_length..].clone()
	path := cap.key[prefix_length..].clone()
	return path_prefix(&path, &base)
}

pub fn (s &StoreData) require(cap &pluginapi.Capability) ! {
	for g in s.granted { if capability_covers(&g, cap) { return } }
	return denied(capability_name(cap))
}

fn (s &StoreData) require_named(name string) ! {
	cap := pluginapi.Capability{ kind: .other, key: name }
	s.require(&cap) or { return err }
}

fn (s &StoreData) require_program(program &string) ! {
	cap := pluginapi.Capability{ kind: .process, key: program.clone() }
	s.require(&cap) or { return err }
}

fn (s &StoreData) require_api(what string, minor int) ! {
	if s.host().pkg.manifest.api_minor < minor {
		return invalid('${what} requires OpenIDEA API 1.${minor}')
	}
}

pub fn (s &StoreData) require_interactive() ! {
	if !s.interactive { return invalid('can only ask the user from a command or event') }
}

pub fn (s &StoreData) require_window() ! {
	s.require_interactive() or { return err }
	if !s.invocation.client.present { return invalid('requires an invoking window') }
}

pub fn (s &StoreData) builtin_read_roots() []pluginapi.Capability {
	mut out := []pluginapi.Capability{}
	if dir := s.host().plugin_dir() {
		out << pluginapi.Capability{ kind: .other, key: 'fs.read:${dir}' }
	}
	if dir := s.host().install_dir() {
		out << pluginapi.Capability{ kind: .other, key: 'fs.read:${dir}' }
	}
	return out
}

pub fn (s &StoreData) granted_file(path &string) !string {
	mut granted := clone_grants(&s.granted)
	granted << s.builtin_read_roots()
	request := SandboxRequest{ mode: .read, grants: granted, path: path.clone(), grant_mode: true }
	return s.services.resolve(&request) or { return err }
}

pub fn (s &StoreData) writable_file(path &string) !string {
	mut granted := clone_grants(&s.granted)
	if dir := s.host().plugin_dir() {
		granted << pluginapi.Capability{ kind: .other, key: 'fs.write:${dir}' }
	}
	request := SandboxRequest{ mode: .write, grants: granted, path: path.clone(), grant_mode: true }
	return s.services.resolve(&request) or { return err }
}

fn (s &StoreData) resolve_roots(root &string, path &string, mode ResolveMode) !string {
	request := SandboxRequest{ mode: mode, roots: [root.clone()], path: path.clone() }
	resolved := s.services.resolve(&request) or {
		original := err
		members := s.host().member_roots(root)
		fallback := SandboxRequest{ mode: mode, roots: members, path: path.clone() }
		return s.services.resolve(&fallback) or { return original }
	}
	return resolved
}

pub fn (s &StoreData) resolve_in_project(root &string, path &string) !string {
	return s.resolve_roots(root, path, .read) or { return err }
}

pub fn (s &StoreData) resolve_writable_in_project(root &string, path &string) !string {
	return s.resolve_roots(root, path, .write) or { return err }
}

pub fn (s &StoreData) resolve_background_document_in_project(root &string, path &string) !string {
	return s.resolve_roots(root, path, .background) or { return err }
}

pub fn (s &StoreData) inside_project(root &string, path &string) !bool {
	request := SandboxRequest{ mode: .inside, roots: [root.clone()], path: path.clone() }
	result := s.services.inside(&request) or {
		original := err
		fallback := SandboxRequest{ mode: .inside, roots: s.host().member_roots(root), path: path.clone() }
		return s.services.inside(&fallback) or { return original }
	}
	return result
}

pub fn (s &StoreData) decoration_path(path &string) !string {
	if native_absolute(path) { return path.clone() }
	if !s.invocation.workspace_root.present {
		return invalid('relative decorations need an invoking project')
	}
	request := SandboxRequest{ mode: .read, roots: [s.invocation.workspace_root.window.clone()], path: path.clone() }
	return s.services.resolve(&request) or { return err }
}

fn (s &StoreData) builtin_openable(path &string) !string {
	request := SandboxRequest{ mode: .read, grants: s.builtin_read_roots(), path: path.clone(), grant_mode: true }
	return s.services.resolve(&request) or { return err }
}

pub fn (s &StoreData) openable_path(path &string) !string {
	if real := s.builtin_openable(path) { return real }
	s.require_named('project.read') or { return err }
	if !s.invocation.workspace_root.present { return invalid('no project is open in this window') }
	request := SandboxRequest{ mode: .read, roots: [s.invocation.workspace_root.window.clone()], path: path.clone() }
	return s.services.resolve(&request) or { return err }
}

pub fn validate_ui_path(path &string) ! {
	drive := path.len >= 3 && (((*path)[0] >= `a` && (*path)[0] <= `z`) || ((*path)[0] >= `A` && (*path)[0] <= `Z`)) && (*path)[1] == `:` && (*path)[2] in [
		`/`,
		`\\`,
	]
	absolute := path.starts_with('/') || path.starts_with('\\\\') || drive
	if !absolute || path.len > 8192 || has_controls(path) {
		return invalid('expected an absolute UI directory path of at most 8192 bytes')
	}
}

pub fn (mut s StoreData) renew_background(from i64) {
	extended := from + i64(s.limits.background)
	if extended > s.deadline {
		s.deadline = extended
		s.timeout = s.limits.background
	}
	scale := u64(max(i64(1), s.limits.background.milliseconds() / max(i64(1), s.limits.timeout.milliseconds())))
	s.active_fuel = if s.limits.fuel > ~u64(0) / scale { ~u64(0) } else { s.limits.fuel * scale }
}

pub fn (s &StoreData) remaining() time.Duration {
	return time.Duration(max(i64(0), s.deadline - time.sys_mono_now()))
}

pub fn (s &StoreData) io_timeout() time.Duration {
	rem := s.remaining()
	return if !s.host_io_grace_used && rem > host_io_unwind_grace * 2 {
		rem - host_io_unwind_grace
	} else {
		rem
	}
}

pub fn (mut s StoreData) grant_io_error_grace() {
	if s.host_io_grace_used || s.hard_cancel.is_cancelled() { return }
	minimum := time.sys_mono_now() + i64(host_io_unwind_grace)
	if minimum > s.deadline {
		s.deadline = minimum
		s.host_io_grace_used = true
	}
}

fn (mut s StoreData) exclude_wait(started i64) {
	waited := time.sys_mono_now() - started
	s.deadline += waited
	s.call_started += waited
}

// Runtime and import dispatch share this exact object throughout a guest call.
pub fn (mut s StoreData) arm_call(invocation Invocation, token pluginapi.CancellationToken, timeout time.Duration) {
	s.invocation = invocation
	s.cancel = token
	now := time.sys_mono_now()
	s.call_started = now
	s.deadline = now + i64(timeout)
	s.timeout = timeout
	s.last_report = 0
	s.host_io_grace_used = false
	s.active_fuel = s.limits.fuel
}

pub fn (mut s StoreData) set_call_context(interactive bool, user_invoked bool, client pluginapi.Scope) {
	s.interactive = interactive
	s.user_invoked = user_invoked
	s.action_prompt_client = client
}

pub fn (mut s StoreData) finish_call() {
	for id in s.open_tasks { s.host().task_end(id) }
	s.open_tasks = []u64{}
	s.invocation = Invocation{}
	s.interactive = false
	s.user_invoked = false
	s.action_prompt_client = pluginapi.Scope{}
}

pub fn (s &StoreData) active_task_count() int { return s.open_tasks.len }

fn min[T](a T, b T) T { return if a < b { a } else { b } }

fn max[T](a T, b T) T { return if a > b { a } else { b } }

pub fn (mut s StoreData) set_hard_cancel(token pluginapi.CancellationToken) {
	s.hard_cancel = token
}
