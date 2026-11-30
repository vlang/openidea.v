module lspmanager

import os
import x.json2

pub fn sample_files(dir string, limit int) []string {
	mut out := []string{}
	mut stack := [dir]
	for stack.len > 0 {
		path := stack.pop()
		entries := os.ls(path) or { continue }
		for name in entries {
			if out.len >= limit { return out }
			entry := os.join_path(path, name)
			if os.is_link(entry) { continue }
			if os.is_dir(entry) {
				if !name.starts_with('.') && name !in ['node_modules', 'target'] { stack << entry }
			} else if os.is_file(entry) {
				out << entry
			}
		}
	}
	return out
}

fn (m &LspManager) servers_for_paths(paths []PathKind) []u64 {
	mut out := []u64{}
	for item in paths {
		files := if item.is_dir {
			sample_files(item.path.clone(), file_op_sample)
		} else {
			[item.path.clone()]
		}
		mut languages := []string{}
		for file in files {
			language := m.detect(file.clone())
			if language !in languages { languages << language }
		}
		for language in languages {
			for id in m.servers_for(language.clone(), item.path.clone()) {
				if id !in out { out << id }
			}
		}
	}
	for server in m.all_servers() { if server.running() && server.id !in out { out << server.id } }
	return out
}

fn (m &LspManager) file_op_params(t &Target, op string, moves &[]FileMove) ?json2.Any {
	spec := j_ptr(&t.server.caps.raw, '/workspace/fileOperations/${op}') or { return none }
	filters := j_get(&spec, 'filters') or { return none }
	mut files := []json2.Any{}
	for item in moves {
		matched := m.external('file_ops::any_match', obj({
			'filters': j_clone(&filters)
			'path':    json2.Any(item.from.clone())
			'isDir':   json2.Any(item.is_dir)
		})) or { continue }
		if !(j_bool(&matched) or { false }) { continue }
		files << obj({
			'oldUri': json2.Any(path_uri(item.from.clone()))
			'newUri': json2.Any(path_uri(item.to.clone()))
		})
	}
	return if files.len == 0 {
		none
	} else {
		?json2.Any(obj({
			'files': arr(files)
		}))
	}
}

fn (m &LspManager) open_for_file_op(t &Target, moves &[]FileMove) []string {
	if !t.server.caps.open_close { return []string{} }
	for _, d in m.doc_states() {
		if d.servers.any(it.server == t.server.id && it.opened_gen == ?u64(t.server.generation)) {
			return []string{}
		}
	}
	for item in moves {
		files := if item.is_dir {
			sample_files(item.from.clone(), file_op_sample)
		} else {
			[item.from.clone()]
		}
		for file in files {
			if !os.is_file(file) { continue }
			language := m.detect(file.clone())
			if language !in t.server.languages { continue }
			text := os.read_file(file) or { continue }
			uri := path_uri(file.clone())
			mut server := m.server(t.server.id) or { return []string{} }
			server.transient[file.clone()] = t.server.generation
			m.save_server(server)
			m.notify(t, 'textDocument/didOpen', obj({
				'textDocument': obj({
					'uri':        json2.Any(uri)
					'languageId': json2.Any(language)
					'version':    json2.Any(0)
					'text':       json2.Any(text)
				})
			}))
			return [file.clone()]
		}
	}
	return []string{}
}

fn (m &LspManager) close_transient(t &Target, paths []string) {
	for path in paths {
		mut server := m.server(t.server.id) or { continue }
		if (server.transient[path] or { u64(0) }) != t.server.generation { continue }
		server.transient.delete(path.clone())
		m.save_server(server)
		m.notify(t, 'textDocument/didClose', obj({
			'textDocument': obj({
				'uri': json2.Any(path_uri(path.clone()))
			})
		}))
	}
}

pub fn (m &LspManager) will_rename_files(moves &[]FileMove, cancel &CancellationToken) !FileRenameEdits {
	mut paths := []PathKind{}
	mut typed := []FileMove{}
	for item in moves {
		is_dir := os.is_dir(item.from)
		paths << PathKind{ path: item.from.clone(), is_dir: is_dir }
		typed << FileMove{ from: item.from.clone(), to: item.to.clone(), is_dir: is_dir }
	}
	servers := m.servers_for_paths(paths)
	for id in servers { m.ensure_started(id) }
	mut targets := []Target{}
	for id in servers { if t := m.wait_ready(id, file_op_start_wait) { targets << t } }
	mut out := FileRenameEdits{ edit: obj({
		'files': arr([]json2.Any{})
	}) }
	snap := DocSnap{}
	for t in targets {
		params := m.file_op_params(&t, 'willRename', &typed)
		if value := params {
			out.servers << t.server.name.clone()
			opened := m.open_for_file_op(&t, &typed)
			result := m.call(&t, 'workspace/willRenameFiles', j_clone(&value), cancel, long_timeout) or {
				m.close_transient(&t, opened)
				if is_cancelled(err) && cancel.is_cancelled() { return err }
				out.errors << err.msg()
				continue
			}
			m.close_transient(&t, opened)
			if result !is json2.Null {
				edit := m.convert('workspace_edit', &snap, &t, result) or {
					out.errors << err.msg()
					continue
				}
				out.edit = merge_workspace_edits(out.edit, edit)
			}
		} else if t.server.config.tsserver_project && 'typescript.tsserverRequest' in t.server.caps.commands {
			out.servers << t.server.name.clone()
			opened := m.open_for_file_op(&t, &typed)
			for item in typed {
				request := m.external('ts_file_moves::request', obj({
					'from': json2.Any(item.from.clone())
					'to':   json2.Any(item.to.clone())
				})) or {
					out.errors << err.msg()
					continue
				}
				result := m.call(&t, 'workspace/executeCommand', request, cancel, long_timeout) or {
					if is_cancelled(err) && cancel.is_cancelled() {
						m.close_transient(&t, opened.clone())
						return err
					}
					out.errors << err.msg()
					continue
				}
				edit := m.external('ts_file_moves::edit', result) or {
					out.errors << err.msg()
					continue
				}
				out.edit = merge_workspace_edits(out.edit, edit)
			}
			m.close_transient(&t, opened)
		}
	}
	return out
}

pub fn (m &LspManager) did_rename_files(moves &[]FileMove) {
	if moves.len > 0 {
		m.side_effect('jdtls::configuration::ConfigurationCache::invalidate_paths', j_null())
	}
	mut typed := []FileMove{}
	for item in moves {
		typed << FileMove{ from: item.from.clone(), to: item.to.clone(), is_dir: os.is_dir(item.to) }
	}
	for server in m.all_servers() {
		if !server.running() { continue }
		t := Target{ server: server.clone() }
		params := m.file_op_params(&t, 'didRename', &typed) or { continue }
		m.notify(&t, 'workspace/didRenameFiles', params)
	}
}

struct FileChange {
	path string
	kind int
}

pub fn (m &LspManager) watched_files_changed(created &[]string, modified &[]string, removed &[]string, excluded_dirs &[]string) {
	if created.len > 0 || removed.len > 0 || excluded_dirs.len > 0 {
		m.side_effect('jdtls::configuration::ConfigurationCache::invalidate_paths', j_null())
	}
	docs := m.doc_states()
	mut changes := []FileChange{}
	for path in created { changes << FileChange{ path: path.clone(), kind: 1 } }
	for path in modified { changes << FileChange{ path: path.clone(), kind: 2 } }
	for path in removed { changes << FileChange{ path: path.clone(), kind: 3 } }
	for server in m.all_servers() {
		if !server.running() { continue }
		watchers := j_array(&server.watchers)
		if watchers.len == 0 && server.name == 'dart' { continue }
		mut open := []string{}
		if server.caps.sync_kind != .none {
			for _, d in docs {
				if d.servers.any(it.server == server.id && it.opened_gen == ?u64(server.generation)) {
					open << d.path.clone()
					open << d.canonical.clone()
				}
			}
		}
		roots := m.server_workspace_roots(&server)
		mut candidates := changes.clone()
		if watchers.len > 0 {
			for path in excluded_dirs { candidates << FileChange{ path: path.clone(), kind: 1 } }
		}
		mut outgoing := []json2.Any{}
		for change in candidates {
			if server.name == 'jdtls' {
				excluded := m.external('jdtls::is_processor_output', json2.Any(change.path.clone())) or { json2.Any(false) }
				if j_bool(&excluded) or { false } { continue }
			}
			if change.kind != 3 && (change.path in open || canonical(change.path.clone()) in open) {
				continue
			}
			mut wanted := false
			if watchers.len == 0 {
				wanted = roots.any(path_under(change.path.clone(), it)) && m.detect(change.path.clone()) in server.languages
			} else {
				for root in roots {
					value := m.external('file_watch::wants', obj({
						'watchers': arr(watchers.clone())
						'root':     json2.Any(root.clone())
						'path':     json2.Any(change.path.clone())
						'change':   json2.Any(change.kind)
					})) or { json2.Any(false) }
					if j_bool(&value) or { false } {
						wanted = true
						break
					}
				}
			}
			if wanted {
				outgoing << obj({
					'uri':  json2.Any(path_uri(change.path.clone()))
					'type': json2.Any(change.kind)
				})
			}
		}
		if outgoing.len > 0 {
			m.notify(&Target{ server: server.clone() }, 'workspace/didChangeWatchedFiles', obj({
				'changes': arr(outgoing)
			}))
		}
	}
}

pub fn (m &LspManager) set_file_watch_roots_hook(hook WatchRootsFn) {
	mut state := <-m.cell.get().state
	state.watch_hook = hook
	m.cell.get().state <- state
	m.file_watch_roots_changed()
}

pub fn (m &LspManager) file_watch_roots_changed() {
	mut state := <-m.cell.get().state
	callback := state.watch_hook
	mut context := state.hook_context.clone()
	defer { context.drop() }
	m.cell.get().state <- state
	if !context.present() && callback == none { return }
	mut roots := []string{}
	for server in m.all_servers() {
		if !server.running() && server.status != .starting { continue }
		for root in server.watch_roots {
			if !path_under(root, m.cell.get().project_root) && root !in roots {
				roots << root.clone()
			}
		}
	}
	roots.sort()
	mut outer := []string{}
	for root in roots {
		if outer.len == 0 || !path_under(root, outer.last()) { outer << root.clone() }
	}
	if context.present() { context.watch_roots(outer) }
	else if hook := callback { hook(outer) }
}
