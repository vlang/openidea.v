module lspmanager

import term
import time
import x.json2

const stable_uptime = 180 * time.second
const max_restarts = 3
const stderr_lines = 50
const transient_grace = 3 * time.second

pub enum Conn {
	idle
	starting
	ready
	stopping
	missing
	failed
}

pub enum Phase {
	down
	starting
	ready
}

pub struct Running implements IClone {
pub:
	generation u64
	peer       u64
	pid        ?int
	caps       ServerCaps
	watchers   json2.Any = json2.Any([]json2.Any{})
}

pub struct Progress implements IClone {
pub mut:
	task     u64
	title    string
	message  ?string
	cancel   ?CancellationToken
	last     u64
	fraction ?f32
	stalled  bool
}

pub fn (p &Progress) silent(stale time.Duration) bool {
	return p.silent_at(stale, time.sys_mono_now())
}

fn (p &Progress) silent_at(stale time.Duration, now u64) bool {
	return !p.stalled && elapsed_since(now, p.last) >= stale
}

fn elapsed_since(now u64, since u64) time.Duration {
	return if now >= since { time.Duration(now - since) } else { time.Duration(0) }
}

fn new_server(id u64, config &LanguageServerConfig, root string, language string) Server {
	return Server{
		id:        id
		name:      config.name.clone()
		root:      root
		config:    config.clone()
		effective: config.clone()
		languages: [language]
	}
}

// Server values are snapshots. The manager applies transitions under its state
// channel before running transport operations or publishing queued events.
pub fn (s &Server) connection() Conn {
	return s.conn or {
		match s.status {
			.starting { Conn.starting }
			.ready, .busy { Conn.ready }
			.missing { Conn.missing }
			.misconfigured, .crashed { Conn.failed }
			else { Conn.idle }
		}
	}
}

pub fn (s &Server) current_phase() Phase {
	if s.conn != none {
		return s.phase
	}
	return match s.connection() {
		.ready { .ready }
		.starting { .starting }
		else { .down }
	}
}

pub fn (s &Server) effective_config() LanguageServerConfig {
	mut config := s.effective.clone()
	if s.java_autobuild_suspended {
		mut settings := all_settings(&config)
		mut java := field(&settings, 'java')
		mut autobuild := field(&java, 'autobuild')
		j_put(mut autobuild, 'enabled', json2.Any(false))
		j_put(mut java, 'autobuild', autobuild)
		j_put(mut settings, 'java', java)
		config.settings = j_clone(&settings)
	}
	return config
}

pub fn (s &Server) display_name() ?string {
	if !s.has_effective {
		return none
	}
	return s.effective.display_name
}

fn (mut s Server) set_effective_config(generation u64, config &LanguageServerConfig) {
	if s.is_live(generation) {
		s.effective = config.clone()
		s.has_effective = true
	}
}

pub fn (mut s Server) set_resolved_binary(generation u64, binary ?string) bool {
	if s.generation != generation || !s.is_starting() {
		return false
	}
	s.resolved_binary = binary
	return true
}

fn (mut s Server) add_language(language &string) {
	if *language !in s.languages {
		s.languages << language.clone()
	}
}

pub fn (s &Server) get_languages() []string {
	return s.languages.clone()
}

fn (mut s Server) begin_start() ?u64 {
	if s.connection() != .idle {
		return none
	}
	s.generation++
	s.conn = .starting
	s.restarting = false
	s.start_token = new_cancellation_token()
	s.ready_since = none
	s.launch_error = ''
	s.launch_error_generation = none
	s.stderr.clear()
	s.watch_roots.clear()
	s.watchers = arr([]json2.Any{})
	s.import_state = none
	s.phase = .starting
	s.phase_ended()
	return s.generation
}

pub fn (mut s Server) set_import_state(generation u64, state &json2.Any) {
	if s.generation == generation {
		s.import_state = j_clone(state)
	}
}

fn (mut s Server) fail_start(generation u64, conn Conn) bool {
	if s.generation != generation || !s.is_starting() {
		return false
	}
	s.conn = conn
	s.phase = .down
	s.phase_ended()
	return true
}

fn (mut s Server) mark_ready(generation u64, run &Running) bool {
	if s.generation != generation || !s.is_starting() || run.generation != generation {
		return false
	}
	s.conn = .ready
	s.peer = run.peer
	s.pid = run.pid
	s.caps = run.caps.clone()
	s.watchers = j_clone(&run.watchers)
	s.initialized = none
	s.ready_since = time.sys_mono_now()
	return true
}

fn (mut s Server) set_start_error(generation u64, reason string) {
	if s.generation == generation {
		s.launch_error_generation = generation
		s.launch_error = reason
	}
}

fn (mut s Server) announce_ready(generation u64) {
	if s.generation == generation && s.running() {
		s.phase = .ready
		s.phase_ended()
	}
}

fn (s &Server) running() bool {
	return s.connection() == .ready
}

pub fn (s &Server) is_starting() bool {
	return s.connection() == .starting
}

fn (s &Server) gave_up() bool {
	return s.connection() in [.missing, .failed]
}

pub fn (s &Server) instance() ?Running {
	if s.running() {
		return s.running_snapshot()
	}
	return s.initialized
}

fn (s &Server) running_snapshot() Running {
	return Running{ generation: s.generation, peer: s.peer, pid: s.pid, caps: s.caps.clone(), watchers: j_clone(&s.watchers) }
}

pub fn (s &Server) initialized_gen(generation u64) ?Running {
	run := s.instance() or { return none }
	if run.generation != generation {
		return none
	}
	return run
}

fn (mut s Server) set_initializing(run &Running) bool {
	if s.generation != run.generation || !s.is_starting() {
		return false
	}
	s.initialized = run.clone()
	return true
}

pub fn (s &Server) running_gen(generation u64) ?Running {
	if s.generation == generation && s.running() {
		return s.running_snapshot()
	}
	return none
}

pub fn (s &Server) is_live(generation u64) bool {
	return s.generation == generation && s.connection() in [.starting, .ready]
}

pub fn (s &Server) start_cancel_token() CancellationToken {
	return s.start_token.clone()
}

fn (s &Server) is_idle_gen(generation u64) bool {
	return s.generation == generation && s.connection() == .idle
}

fn (mut s Server) record_crash() ?time.Duration {
	return s.record_crash_at(time.sys_mono_now())
}

fn (mut s Server) record_crash_at(now u64) ?time.Duration {
	if started := s.ready_since {
		if elapsed_since(now, started) >= stable_uptime {
			s.restarts = 0
		}
	}
	s.restarts++
	if s.restarts > max_restarts {
		return none
	}
	return 500 * time.millisecond * (1 << (s.restarts - 1))
}

fn (mut s Server) reset_for_restart() {
	s.restarts = 0
	if s.gave_up() {
		s.conn = .idle
	}
}

pub fn (s &Server) status_message() ?string {
	if s.start_error == '' {
		return none
	}
	return s.start_error.clone()
}

fn (mut s Server) push_stderr(generation u64, line string) bool {
	if s.generation != generation {
		return false
	}
	if s.stderr.len == stderr_lines {
		s.stderr.delete(0)
	}
	s.stderr << term.strip_ansi(line)
	return true
}

pub fn (s &Server) stderr_tail(n int) string {
	return crash_excerpt(&s.stderr, n)
}

fn (s &Server) reported_expired_build() bool {
	for line in s.stderr {
		if is_expired_build_line(&line) {
			return true
		}
	}
	return false
}

fn crash_excerpt(lines &[]string, n int) string {
	start := if n <= 0 {
		lines.len
	} else if n >= lines.len {
		0
	} else {
		lines.len - n
	}
	for i := lines.len - 1; i >= 0; i-- {
		line := (*lines)[i]
		if !is_error_headline(&line) { continue }
		if i >= start { break }
		if lines.len - i <= 12 {
			return lines[i..].join('\n')
		}
		if start == lines.len {
			return '${line}\n…'
		}
		return '${line}\n…\n${lines[start..].join('\n')}'
	}
	return lines[start..].join('\n')
}

fn is_error_headline(line &string) bool {
	text := line.trim_space_left()
	head := text.all_before(':')
	named := (head.ends_with('Error') || head.ends_with('Exception')) && !head.contains(' ') && head.len < text.len
	return named || text.starts_with('Exception in thread') || (text.starts_with("thread '") && text.contains('panicked'))
}

fn is_expired_build_line(line &string) bool {
	return line.contains('This build of ') && line.contains(' has expired')
}
