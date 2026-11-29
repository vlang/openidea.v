module pluginapi

import sync.arc
import os
import time

// The typed desktop-host boundary. Arc owns host state; HostWorkspace holds only Weak.
struct HostState {
mut:
	projects        []Project
	windows         []Window
	diagnostics     []FileProblems
	global_settings map[string]string
	git_enabled     bool = true
}

struct HostCell implements Drop {
	state    chan HostState
	services Services
}

pub struct Host implements IClone, Drop {
	cell arc.Arc[HostCell]
}

pub fn new_host(services Services) Host {
	state := chan HostState{cap: 1}
	state <- HostState{}
	return Host{ cell: arc.new(HostCell{ state: state, services: services }) }
}

pub fn (h &Host) clone() Host { return Host{ cell: h.cell.clone() } }

pub fn (mut h Host) drop() { h.cell.drop() }

pub fn (h &Host) workspace() HostWorkspace { return HostWorkspace{ host: h.cell.downgrade() } }

pub fn (h &Host) add_project(project Project) {
	mut state := <-h.cell.get().state
	state.projects << project
	h.cell.get().state <- state
}

pub fn (h &Host) add_window(window Window) {
	mut state := <-h.cell.get().state
	state.windows << window
	h.cell.get().state <- state
}

pub fn (h &Host) set_global_settings(values map[string]string) {
	mut state := <-h.cell.get().state
	state.global_settings = values
	h.cell.get().state <- state
}

pub struct HostWorkspace implements IClone, Drop {
	host arc.Weak[HostCell]
}

pub fn (w &HostWorkspace) clone() HostWorkspace { return HostWorkspace{ host: w.host.clone() } }

pub fn (mut w HostWorkspace) drop() { w.host.drop() }

fn (w &HostWorkspace) database_host() ?Host {
	strong := w.host.upgrade() or { return none }
	return Host{ cell: strong }
}

fn (w &HostWorkspace) project_snapshots() []Project {
	mut host := w.host.upgrade() or { return []Project{} }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	mut out := []Project{}
	for p in state.projects { out << p.clone() }
	return out
}

fn (w &HostWorkspace) project_for(scope &Scope, root &string) ?Project {
	mut host := w.host.upgrade() or { return none }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	if scope.present {
		for win in state.windows {
			if win.id == scope.window && win.root == *root {
				for p in state.projects { if p.root == *root { return p.clone() } }
			}
		}
	}
	for win in state.windows {
		if win.root == *root {
			for p in state.projects { if p.root == *root { return p.clone() } }
		}
	}
	for p in state.projects { if *root in p.members { return p.clone() } }
	return none
}

fn (w &HostWorkspace) project_covering(root &string) ?Project {
	for p in w.project_snapshots() { if p.root == *root || *root in p.members { return p.clone() } }
	return none
}

struct OpenDocument {
	project  Project
	document Document
}

fn (w &HostWorkspace) open_document(path &string) ?OpenDocument {
	for p in w.project_snapshots() {
		if *path in p.documents {
			return OpenDocument{ project: p.clone(), document: p.documents[*path].clone() }
		}
	}
	return none
}

pub fn (w &HostWorkspace) projects() []string {
	mut out := []string{}
	for p in w.project_snapshots() {
		out << p.root.clone()
		out << p.members.clone()
	}
	out.sort()
	mut dedup := []string{}
	for p in out { if dedup.len == 0 || dedup.last() != p { dedup << p.clone() } }
	return dedup
}

pub fn (w &HostWorkspace) member_roots(root &string) []string {
	for p in w.project_snapshots() { if p.root == *root { return p.members.clone() } }
	return []string{}
}

pub fn (w &HostWorkspace) project_of(window &string) ?string {
	mut host := w.host.upgrade() or { return none }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	for win in state.windows { if win.id == *window { return win.root.clone() } }
	return none
}

pub fn (w &HostWorkspace) project_windows(root &string) []string {
	mut host := w.host.upgrade() or { return []string{} }
	defer { host.drop() }
	mut state := <-host.get().state
	mut windows := []Window{}
	for win in state.windows { if win.root == *root { windows << win.clone() } }
	host.get().state <- state
	windows.sort(a.focused_at > b.focused_at)
	mut out := []string{}
	for win in windows { out << win.id.clone() }
	return out
}

pub fn (w &HostWorkspace) trusted(root &string) bool {
	project := w.project_covering(root) or { return false }
	return project.trusted
}

pub fn (w &HostWorkspace) git_enabled(root &string) bool {
	if project := w.project_covering(root) { return project.git_enabled }
	mut host := w.host.upgrade() or { return true }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	return state.git_enabled
}

pub fn (w &HostWorkspace) git_executable(root &string) ?string {
	project := w.project_covering(root) or { return none }
	if exe := project.git_executable { return exe.clone() }
	return none
}

pub fn (w &HostWorkspace) buffer_text(path &string) ?string {
	for p in w.project_snapshots() {
		if *path in p.documents { return p.documents[*path].text.clone() }
	}
	return none
}

pub fn (w &HostWorkspace) buffer_text_in(scope &Scope, path &string) ?string {
	if scope.present {
		if root := w.project_of(&scope.window) {
			if p := w.project_covering(&root) {
				if *path in p.documents { return p.documents[*path].text.clone() }
			}
		}
	}
	return w.buffer_text(path)
}

pub fn (w &HostWorkspace) document(path &string) ?Document {
	found := w.open_document(path) or { return none }
	return found.document.clone()
}

pub fn (w &HostWorkspace) document_in(client &string, path &string) ?Document {
	root := w.project_of(client) or { return none }
	project := w.project_covering(&root) or { return none }
	if *path in project.documents { return project.documents[*path].clone() }
	return none
}

pub fn (w &HostWorkspace) buffer_dirty(path &string) bool {
	found := w.open_document(path) or { return false }
	return found.document.dirty
}

pub fn (w &HostWorkspace) indexed_files(root &string, matcher &GlobMatcher, limit int) ?[]string {
	project := w.project_covering(root) or { return none }
	if !project.indexed { return none }
	mut out := []string{}
	for path in project.indexed_files {
		if out.len >= limit { break }
		full := if os.is_abs_path(path.clone()) {
			path.clone()
		} else {
			os.join_path(project.root.clone(), path.clone())
		}
		if !has_path_prefix(&full, root) { continue }
		rel := full[root.len..].trim_left('/\\')
		if visible_path(&rel) && matcher.is_match(&rel) { out << full.clone() }
	}
	return out
}

pub fn (w &HostWorkspace) open_editors(client &string) ![]OpenEditor {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	root := w.project_of(client) or { return not_found('window project closed') }
	project := w.project_covering(&root) or { return not_found('window project closed') }
	mut state := <-host.get().state
	mut windows := []Window{}
	for win in state.windows { if win.id == *client { windows << win.clone() } }
	host.get().state <- state
	mut out := []OpenEditor{}
	for win in windows {
		for path in win.editors {
			mut first := Scope{}
			if doc := project.documents[path] { first = window_scope(doc.text.all_before('\n')) }
			language := host.get().services.detect_language(&project, &path, &first) or { return err }
			out << OpenEditor{
				path:     path.clone()
				language: language
				dirty:    project.documents[path].dirty
				active:   if active := win.active {
					active == path
				} else {
					false
				}
			}
		}
	}
	return out
}

pub fn (w &HostWorkspace) run_configuration(client &string, plugin &string, config_id &string) !RunConfig {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	root := w.project_of(client) or { return not_found('window project closed') }
	project := w.project_covering(&root) or { return not_found('window project closed') }
	if !project.trusted { return denied('project is not trusted') }
	prefix := 'plugin:${*plugin}:'
	id := if config_id.starts_with(prefix) { config_id.clone() } else { prefix + *config_id }
	mut matches := []RunConfig{}
	for config in project.run_configs { if config.id == id { matches << config.clone() } }
	if matches.len == 0 { return not_found('no owned run configuration with this id') }
	mut config := matches[0].clone()
	for user in project.user_run_configs {
		if user.id == id {
			config = user.clone()
			break
		}
	}
	mut adjusted := host.get().services.apply_sdk(config, &project) or { return err }
	if adjusted.debug_adapter == none {
		if language := adjusted.params['debugLanguage'] {
			candidate := host.get().services.debug_adapter(&project, &language, &literal_6f49cdbd80) or { return err }
			if adapter := candidate.value { adjusted.debug_adapter = adapter.clone() }
		}
	}
	if adjusted.debug_adapter == none && 'debugAttach' !in adjusted.params {
		cwd := adjusted.cwd or { project.root.clone() }
		for arg in adjusted.args {
			path := os.join_path(cwd.clone(), arg.clone())
			if !os.is_file(path.clone()) { continue }
			language := host.get().services.detect_language(&project, &path, &Scope{}) or { return err }
			candidate := host.get().services.debug_adapter(&project, &language, &path) or { return err }
			if adapter := candidate.value {
				adjusted.debug_adapter = adapter.clone()
				break
			}
		}
	}
	return adjusted
}

pub fn (w &HostWorkspace) fork_agent_session(client &string, agent &string, session &string, cwd &string) !string {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	root := w.project_of(client) or { return not_found('window project closed') }
	project := w.project_covering(&root) or { return not_found('window project closed') }
	if !project.trusted { return denied('project is not trusted') }
	return host.get().services.fork_session(&project, agent, session, cwd)
}

pub fn position_to_byte(text &string, pos Position) ?int {
	mut line := u32(0)
	mut start := 0
	for line < pos.line {
		idx := text[start..].index('\n') or { return none }
		start += idx + 1
		line++
	}
	mut column := u32(0)
	mut at := start
	data := text.bytes()
	for at < data.len && data[at] != `\n` {
		if column == pos.character { return at }
		n, valid, _ := utf8_step(&data, at)
		if !valid { return none }
		width := if n == 4 { u32(2) } else { u32(1) }
		if column + width > pos.character { return none }
		column += width
		at += n
	}
	if column == pos.character { return at }
	return none
}

fn byte_to_position(text &string, offset int) Position {
	mut line := u32(0)
	mut column := u32(0)
	data := text.bytes()
	mut i := 0
	for i < offset && i < data.len {
		if data[i] == `\n` {
			line++
			column = 0
			i++
			continue
		}
		n, valid, _ := utf8_step(&data, i)
		if !valid {
			i++
			column++
			continue
		}
		column += if n == 4 { u32(2) } else { u32(1) }
		i += n
	}
	return Position{ line: line, character: column }
}

fn position_before(a Position, b Position) bool {
	return a.line < b.line || (a.line == b.line && a.character <= b.character)
}

pub fn valid_range(document &Document, range Range) bool {
	if !position_before(range.start, range.end) { return false }
	_ = position_to_byte(&document.text, range.start) or { return false }
	_ = position_to_byte(&document.text, range.end) or { return false }
	return true
}

pub fn (w &HostWorkspace) apply_edits(path &string, version u64, edits &[]TextEdit, background bool) !u64 {
	_ = w.open_document(path) or { return not_found('${*path} is not open') }
	if version > u64(~u32(0)) { return stale() }
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	for mut project in state.projects {
		if *path !in project.documents { continue }
		mut doc := project.documents[*path].clone()
		if doc.version != version { return stale() }
		if doc.read_only { return invalid('${*path} is read-only') }
		if edits.len == 0 { return version }
		before := doc.text.clone()
		mut ordered := clone_array_textedit(edits)
		ordered.sort_with_compare(fn (a &TextEdit, b &TextEdit) int {
			if a.range.start.line != b.range.start.line {
				return if a.range.start.line > b.range.start.line { -1 } else { 1 }
			}
			return if a.range.start.character > b.range.start.character {
				-1
			} else if a.range.start.character < b.range.start.character {
				1
			} else {
				0
			}
		})
		mut previous := doc.text.len + 1
		for edit in ordered {
			if !valid_range(&doc, edit.range) {
				return invalid('edit range is outside the document')
			}
			start := position_to_byte(&doc.text, edit.range.start) or { return invalid('invalid edit start') }
			end := position_to_byte(&doc.text, edit.range.end) or { return invalid('invalid edit end') }
			if end > previous { return invalid('overlapping edits') }
			doc.text = doc.text[..start] + edit.text + doc.text[end..]
			previous = start
		}
		doc.version++
		doc.dirty = true
		doc.last_background = background
		if !background {
			doc.undo << before
			doc.local_changes++
		}
		new_version := doc.version
		project.documents[path.clone()] = doc
		return new_version
	}
	return not_found('${*path} is not open')
}

pub fn (w &HostWorkspace) search_text(scope &Scope, root &string, query TextQuery, limit u32, cancel &CancellationToken) !TextSearch {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	project := w.project_for(scope, root) or { return not_found('project closed') }
	mut roots := [root.clone()]
	roots << w.member_roots(root)
	if limit == 0 { return TextSearch{} }
	mut search := query
	search.exclude << project.search_excludes.clone()
	summary := host.get().services.search_project(&project, &search, int(if limit < 10000 {
		limit
	} else {
		10000
	}) + 1, cancel) or { return err }
	if summary.cancelled || cancel.is_cancelled() { return cancelled() }
	mut out := TextSearch{ limit_hit: summary.limit_hit }
	mut bytes := 0
	for candidate in summary.files {
		if cancel.is_cancelled() { return cancelled() }
		mut resolved := []string{}
		for r in roots {
			path := resolve_new_in_root(&r, &candidate) or { continue }
			if os.exists(path.clone()) {
				resolved << path
				break
			}
		}
		if resolved.len == 0 { continue }
		path := resolved[0].clone()
		mut text := ''
		if doc := project.documents[path] {
			text = doc.text.clone()
		} else {
			loaded := host.get().services.vfs_load_text_bounded(&path, 16 << 20) or {
				out.limit_hit = true
				continue
			}
			if loaded.binary || loaded.too_large {
				out.limit_hit = true
				continue
			}
			text = loaded.text.replace('\r\n', '\n').replace('\r', '\n')
		}
		ranges := host.get().services.match_ranges(&text, &search) or { return err }
		for hit in ranges {
			if out.matches.len >= int(limit) {
				out.limit_hit = true
				return out
			}
			if hit.start < 0 || hit.end < hit.start || hit.end > text.len {
				return failed('search dependency returned an invalid byte range')
			}
			line_start := text[..hit.start].last_index('\n') or { -1 }
			line_end_rel := text[hit.start..].index('\n') or { text.len - hit.start }
			preview := text[line_start + 1..hit.start + line_end_rel].trim_right('\r')
			mut cut := if preview.len < 4096 { preview.len } else { 4096 }
			for !string_boundary(&preview, cut) { cut-- }
			short := preview[..cut].clone()
			bytes += short.len + path.len + 64
			if bytes > 4 << 20 {
				out.limit_hit = true
				return out
			}
			out.matches << TextMatch{ location: Location{ path: path.clone(), range: Range{ start: byte_to_position(&text, hit.start), end: byte_to_position(&text, hit.end) } }, line: short }
		}
	}
	return out
}

pub fn (w &HostWorkspace) problems(client &string, path &Scope) ![]FileProblems {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	_ = w.project_of(client) or { return not_found('window project closed') }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	mut out := []FileProblems{}
	for p in state.diagnostics { if !path.present || path.window == p.path { out << p.clone() } }
	return out
}

pub fn (w &HostWorkspace) symbols(root &string, query &string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	project := w.project_covering(root) or { return not_found('the project is no longer open') }
	mut roots := [root.clone()]
	roots << w.member_roots(root)
	symbols := host.get().services.find_symbols_until(&project, query, &roots, clamp_int(limit, 0, 1000), cancel, until) or {
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { return failed('symbol search timed out') }
		return err
	}
	mut out := []SymbolInfo{}
	for s in symbols {
		if cancel.is_cancelled() { return cancelled() }
		if now() >= until { return failed('symbol search timed out') }
		mut item := s.clone()
		if item.kind.len == 0 { item.kind = 'unknown' }
		out << item
	}
	if cancel.is_cancelled() { return cancelled() }
	if now() >= until { return failed('symbol search timed out') }
	return out
}

pub fn (w &HostWorkspace) lsp_request(root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	project := w.project_covering(root) or { return not_found('the project is no longer open') }
	return host.get().services.lsp_request(&project, root, server, method, params, notify, cancel, timeout)
}

pub fn (w &HostWorkspace) build_graph(root &string) !BuildGraph {
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	project := w.project_covering(root) or { return not_found('the project is no longer open') }
	return host.get().services.build_analyze(&project, root)
}

pub fn (w &HostWorkspace) repositories(root &string) ![]Repository {
	project := w.project_covering(root) or { return not_found('the project is no longer open') }
	return clone_array_repository(&project.repositories)
}

pub fn (w &HostWorkspace) publish_diagnostics(source &string, path &string, items []Diagnostic) ! {
	projects := w.project_snapshots()
	if projects.len == 0 { return not_found('no project is open') }
	mut chosen := 0
	mut length := -1
	for i, p in projects {
		if has_path_prefix(path, &p.root) && p.root.len > length {
			chosen = i
			length = p.root.len
		}
	}
	if length < 0 {
		for i, p in projects {
			for m in p.members {
				if has_path_prefix(path, &m) {
					chosen = i
					length = m.len
					break
				}
			}
			if length >= 0 { break }
		}
	}
	_ = chosen
	mut host := w.host.upgrade() or { return cancelled() }
	defer { host.drop() }
	mut state := <-host.get().state
	defer { host.get().state <- state }
	producer := 'plugin:${*source}'
	state.diagnostics = state.diagnostics.filter(!(it.path == *path && it.source == producer))
	state.diagnostics << FileProblems{ path: path.clone(), source: producer, diagnostics: items }
}

pub fn (w &HostWorkspace) vcs_encoding(path &string) string {
	projects := w.project_snapshots()
	mut best := -1
	mut length := -1
	for i, p in projects {
		if has_path_prefix(path, &p.root) && p.root.len > length {
			best = i
			length = p.root.len
		}
	}
	if best < 0 {
		for i, p in projects {
			for m in p.members {
				if has_path_prefix(path, &m) {
					best = i
					break
				}
			}
			if best >= 0 { break }
		}
	}
	if best >= 0 {
		if encoding := projects[best].encodings[*path] { return encoding.clone() }
	}
	return 'utf-8'
}

pub fn (w &HostWorkspace) plugin_settings(plugin &string, root &Scope) map[string]string {
	mut host := w.host.upgrade() or { return map[string]string{} }
	defer { host.drop() }
	mut values := map[string]string{}
	if root.present {
		if p := w.project_covering(&root.window) {
			values = p.settings.clone()
		} else {
			mut state := <-host.get().state
			values = state.global_settings.clone()
			host.get().state <- state
		}
	} else {
		mut state := <-host.get().state
		values = state.global_settings.clone()
		host.get().state <- state
	}
	prefix := '${*plugin}:'
	mut out := map[string]string{}
	for key, value in values {
		if key.starts_with(prefix) { out[key[prefix.len..].clone()] = value.clone() }
	}
	return out
}

// Default trait methods preserve the upstream absent-workspace behavior.
pub struct WorkspaceDefaults {}

pub fn (w &WorkspaceDefaults) database_host() ?Host { return none }

pub fn (w &WorkspaceDefaults) run_configuration(client &string, plugin &string, config &string) !RunConfig {
	return not_found('run configuration unavailable')
}

pub fn (w &WorkspaceDefaults) open_editors(client &string) ![]OpenEditor { return []OpenEditor{} }

pub fn (w &WorkspaceDefaults) search_text(scope &Scope, root &string, query TextQuery, limit u32, cancel &CancellationToken) !TextSearch {
	return failed('search unavailable')
}

pub fn (w &WorkspaceDefaults) problems(client &string, path &Scope) ![]FileProblems {
	return []FileProblems{}
}

pub fn (w &WorkspaceDefaults) fork_agent_session(client &string, agent &string, session &string, cwd &string) !string {
	return failed('agent fork unavailable')
}

pub fn (w &WorkspaceDefaults) member_roots(root &string) []string { return []string{} }

pub fn (w &WorkspaceDefaults) buffer_dirty(path &string) bool { return false }

pub fn (w &WorkspaceDefaults) indexed_files(root &string, matcher &GlobMatcher, limit int) ?[]string {
	return none
}

pub fn (w &WorkspaceDefaults) lsp_request(root &string, server &string, method &string, params &Scope, notify bool, cancel &CancellationToken, timeout time.Duration) !string {
	return not_found('no language server `${*server}` is running for this project')
}

pub fn (w &WorkspaceDefaults) build_graph(root &string) !BuildGraph { return BuildGraph{} }

pub fn (w &WorkspaceDefaults) symbols(root &string, query &string, limit int, cancel &CancellationToken, until i64) ![]SymbolInfo {
	return not_found('no project index is available')
}

pub fn (w &WorkspaceDefaults) repositories(root &string) ![]Repository {
	return not_found('no open project repositories')
}

pub fn (w &WorkspaceDefaults) git_executable(root &string) ?string { return none }

pub fn (w &WorkspaceDefaults) git_enabled(root &string) bool { return true }

pub fn (w &WorkspaceDefaults) project_windows(root &string) []string { return []string{} }

pub fn (w &WorkspaceDefaults) vcs_encoding(path &string) string { return 'utf-8' }

pub fn (w &WorkspaceDefaults) plugin_settings(plugin &string, root &Scope) map[string]string {
	return map[string]string{}
}

fn (mut cell HostCell) drop() {
	mut value := <-cell.state
	_ = value
	cell.state.close()
}
