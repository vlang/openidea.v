module vcscommands

import os

pub fn vcs_shelve(host &Host, window &string, name string, paths []string) !ShelvedChangeList {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	groups := group_paths(&p, &paths)
	mut count := 0
	for group in groups { count += group.paths.len }
	if groups.len == 0 || count != paths.len {
		return failure(.invalid_input, 'select files in a git repository to shelve')
	}
	shelf := shelf_dir(&p.config.root)
	if groups.len == 1 {
		keep_private(&p)
		r := p.invoke(&groups[0].repo, 'Shelve', RepoRequest{ op: .shelve, shelf: shelf, name: name, paths: groups[0].paths.clone(), recording: true }, &token, &output) or { return err }
		return r.shelved_change_list.clone()
	}
	roots := groups.map(it.repo.root.clone())
	base := common_ancestor(&p.config.root, &roots) or { return failure(.invalid_input, 'The shelf repositories have no common directory') }
	mut captures := []ShelfCapture{}
	for group in groups {
		r := p.invoke(&group.repo, none, RepoRequest{ op: .shelf_capture, base: base.clone(), paths: group.paths.clone() }, &token, &output) or { return err }
		captures << r.shelf_capture.clone()
	}
	saved := p.primitive(RepoRequest{ op: .shelf_save_combined, shelf: shelf, base: base, name: name, shelf_captures: captures.clone() }) or { return err }
	for capture in captures {
		p.call_at(capture.repository.clone(), 'Shelve', RepoRequest{ op: .shelf_capture_revert, shelf_capture: capture.clone(), recording: true }, &token, &output) or { return err }
	}
	return saved.shelved_change_list.clone()
}

pub fn vcs_shelves(host &Host, window &string) ![]ShelvedChangeList {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	r := p.primitive(RepoRequest{ op: .shelf_list, shelf: shelf_dir(&p.config.root) }) or { return err }
	mut shelves := r.shelved_change_list_list.clone()
	mut primary := ?string(none)
	if repo := p.at(none) { primary = repo.root.clone() }
	for i in 0 .. shelves.len { if shelves[i].repo == none { shelves[i].repo = primary } }
	return shelves
}

pub fn vcs_unshelve(host &Host, window &string, id string, remove bool, path ?string) !ApplyOutcome {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	shelf := shelf_dir(&p.config.root)
	r := p.primitive(RepoRequest{ op: .shelf_selections, shelf: shelf.clone(), id: id.clone(), optional_path: path }) or { return err }
	for selection in r.shelf_selections { p.at(selection.repo) or { return err } }
	mut result := ApplyOutcome{}
	for selection in r.shelf_selections {
		applied := p.call_at(selection.repo, 'Unshelve', RepoRequest{ op: .shelf_selection_apply, shelf_selection: selection.clone(), recording: true }, &token, &output) or { return err }
		if remove && applied.apply_outcome.conflicts.len == 0 {
			p.primitive(RepoRequest{ op: .shelf_delete_paths, shelf: shelf.clone(), id: id.clone(), paths: applied.apply_outcome.applied.clone() }) or { return err }
		}
		result.applied << applied.apply_outcome.applied.clone()
		result.conflicts << applied.apply_outcome.conflicts.clone()
	}
	return result
}

pub fn vcs_shelf_delete(host &Host, window &string, id string, path ?string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.primitive(RepoRequest{ op: .shelf_delete_path, shelf: shelf_dir(&p.config.root), id: id, optional_path: path }) or { return err }
}

pub fn vcs_shelf_rename(host &Host, window &string, id string, name string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	p.primitive(RepoRequest{ op: .shelf_rename, shelf: shelf_dir(&p.config.root), id: id, name: name }) or { return err }
}

pub fn vcs_shelf_patch(host &Host, window &string, id string, path ?string, base ?string) !string {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	shelf := shelf_dir(&p.config.root)
	at := base or {
		r := p.primitive(RepoRequest{ op: .shelf_selected_patch, shelf: shelf, id: id, optional_path: path }) or { return err }
		return r.text.clone()
	}
	target := patch_export_base(&p, at) or { return err }
	fallback := if repo := p.at(none) { repo.root.clone() } else { p.root() }
	r := p.primitive(RepoRequest{ op: .shelf_selections, shelf: shelf, id: id, optional_path: path }) or { return err }
	mut patch := ''.to_owned()
	for selection in r.shelf_selections {
		item := p.primitive(RepoRequest{ op: .shelf_selection_export, shelf_selection: selection.clone(), root: fallback.clone(), base: target.clone() }) or { return err }
		patch += item.text
	}
	return patch
}

pub fn vcs_shelf_diff(host &Host, window &string, id string) ![]ShelfDiffFile {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	r := p.primitive(RepoRequest{ op: .shelf_selections, shelf: shelf_dir(&p.config.root), id: id }) or { return err }
	mut files := []ShelfDiffFile{}
	for selection in r.shelf_selections {
		item := p.call_at(selection.repo, none, RepoRequest{ op: .shelf_selection_diff_files, shelf_selection: selection.clone() }, &token, &output) or { return err }
		files << item.shelf_diff_file_list.clone()
	}
	return files
}

pub fn vcs_shelf_import(host &Host, window &string, repo ?string, name string, patch string) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut root := ?string(none)
	if repo != none || p.config.repositories.len > 0 {
		selected := p.at(repo) or { return err }
		root = selected.root.clone()
	}
	p.primitive(RepoRequest{ op: .shelf_import_patch, shelf: shelf_dir(&p.config.root), name: name, patch: patch, at: root }) or { return err }
}

pub fn vcs_changelists_load(host &Host, window &string) !ChangelistState {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	r := p.primitive(RepoRequest{ op: .changelists_load, path: os.join_path(p.config.root, '.openidea', 'changelists.json') }) or { return err }
	return r.changelist_state.clone()
}

// Kept synchronous: consecutive debounced UI saves retain their original order.
pub fn vcs_changelists_save(host &Host, window &string, changelists ChangelistState) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	keep_private(&p)
	p.primitive(RepoRequest{ op: .changelists_save, path: os.join_path(p.config.root, '.openidea', 'changelists.json'), changelists: changelists }) or { return err }
}
