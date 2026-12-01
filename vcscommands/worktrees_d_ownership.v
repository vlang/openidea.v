module vcscommands

import os

pub fn vcs_add_worktree(host &Host, window &string, repo ?string, path string, commitish string, new_branch ?string, copy_config ?bool, setup ?WorktreeSetup) !WorktreeCreation {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	setups := if config := setup { [config] } else { []WorktreeSetup{} }
	request := if setups.len > 0 { ?u64(setups[0].request) } else { ?u64(none) }
	mut token := if id := request {
		host.begin_project_request(window, id)
	} else {
		new_cancellation_token()
	}
	defer {
		if id := request { host.end_request(id) }
		token.drop()
	}
	output := Output(DiscardOutput{})
	if setups.len > 0 {
		config := &setups[0]
		if !os.is_abs_path(config.script) || !os.is_file(config.script) {
			return failure(.invalid_input, 'Choose an absolute path to an existing setup script')
		}
	}
	target := p.at(repo) or {
		p.refresh()
		return err
	}
	p.raw(RepoRequest{ op: .begin_recorded, root: target.root.clone() }, &token, &output) or {
		p.refresh()
		return err
	}
	defer {
		p.primitive(RepoRequest{ op: .end_recorded, root: target.root.clone() }) or {}
		p.refresh()
	}
	p.invoke(&target, none, RepoRequest{ op: .add_worktree, path: path.clone(), commitish: commitish, new_branch: new_branch }, &token, &output) or { return err }
	mut outcome := WorktreeCreation{}
	if copy_config or { false } {
		p.invoke(&target, none, RepoRequest{ op: .copy_worktree_config, path: path.clone() }, &token, &output) or { outcome.copy_warning = err.msg() }
	}
	if setups.len > 0 {
		config := &setups[0]
		destination := join_native(&target.root, &path)
		r := p.raw(RepoRequest{ op: .worktree_setup, path: config.script.clone(), dir: destination }, &token, &output) or {
			outcome.setup_warning = err.msg()
			return outcome
		}
		outcome.setup_warning = r.setup_warning
	}
	return outcome
}

pub fn vcs_remove_worktree(host &Host, window &string, repo ?string, path string, force bool) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut resolved := path.clone()
	if !os.is_abs_path(path) {
		r := p.at(repo) or { return err }
		resolved = join_native(&r.root, &path)
	}
	p.primitive(RepoRequest{ op: .check_worktree_away_from_project, path: resolved.clone(), message: 'Cannot remove a worktree containing the open project.' }) or { return err }
	p.call_at(repo, none, RepoRequest{ op: .remove_worktree, path: resolved, force: force }, &token, &output) or {
		p.refresh()
		return err
	}
	p.refresh()
}

pub fn vcs_move_worktree(host &Host, window &string, repo ?string, path string, to string) ! {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	p.primitive(RepoRequest{ op: .check_worktree_away_from_project, path: path.clone(), message: 'Cannot move a worktree containing the open project.' }) or { return err }
	p.call_at(repo, none, RepoRequest{ op: .move_worktree, path: path, to: to }, &token, &output) or {
		p.refresh()
		return err
	}
	p.refresh()
}
