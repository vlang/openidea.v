module vcscommands

import time

pub struct WatchSignal {
	events chan bool
}

pub fn (s &WatchSignal) notify() {
	select {
		s.events <- true {
		}
		else {
		}
	}
}

pub fn vcs_watch_commit_messages(host &Host, window &string, repo ?string, request u64, on_messages MessageSink) ! {
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_read_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	watch_commit_messages(&p, repo, &token, &on_messages) or { return err }
}

fn watch_commit_messages(p &Project, repo ?string, token &CancellationToken, on_messages &MessageSink) ! {
	events := WatchSignal{ events: chan bool{cap: 1} }
	output := Output(DiscardOutput{})
	opened := p.call_at(repo, none, RepoRequest{ op: .watch_commit_messages, watch_signal: events }, token, &output) or {
		events.events.close()
		return err
	}
	defer {
		p.primitive(RepoRequest{ op: .watch_close, watch_id: opened.watch_id }) or {}
		events.events.close()
	}
	mut last := []CommitMessages{}
	for {
		if token.is_cancelled() { return }
		if r := p.call_at(repo, none, RepoRequest{ op: .commit_messages, watch_id: opened.watch_id }, token, &output) {
			if last.len == 0 || last[0] != r.commit_messages {
				on_messages.send(r.commit_messages.clone()) or { return err }
				last = [r.commit_messages.clone()]
			}
		}
		mut changed := false
		for !changed {
			if token.is_cancelled() { return }
			select {
				_ := <-events.events {
					changed = true
				}
				5 * time.millisecond {
				}
			}
		}
		if pause_cancelled(token, 150) { return }
		select {
			_ := <-events.events {
			}
			else {
			}
		}
	}
}

// The imported rebase engine exposes a cooperative native operation handle.
// Polls yield edits while the engine runs; native code numbers prompts, owns
// cancellation and performs the exact source state checks and final-head policy.
pub fn vcs_rebase_with_editor(host &Host, window &string, repo ?string, operation RebaseEditorOperation, request u64, on_output Output, on_edit EditorSink, expected_rebase ?RebaseState) !Maybe[HistoryTip] {
	host.require_trust(window) or { return err }
	mut p := host.project(window) or { return err }
	defer { p.drop() }
	mut token := host.begin_project_request(window, request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(IgnoreOutputErrors{ inner: on_output })
	target := p.at(repo) or { return err }
	p.raw(RepoRequest{ op: .begin_recorded, root: target.root.clone(), recorded: 'Git rebase' }, &token, &output) or { return err }
	defer { p.primitive(RepoRequest{ op: .end_recorded, root: target.root.clone(), recorded: 'Git rebase' }) or {} }
	check_rebase_state(&p, &target, expected_rebase, &token, &output) or { return err }
	started := p.invoke(&target, none, RepoRequest{ op: .rebase_editor_start, operation: operation }, &token, &output) or { return err }
	defer { p.primitive(RepoRequest{ op: .rebase_editor_finish, handle: started.handle }) or {} }
	mut index := u32(0)
	for {
		if token.is_cancelled() { return failure(.cancelled, 'request cancelled') }
		step := p.raw(RepoRequest{ op: .rebase_editor_poll, handle: started.handle }, &token, &output) or { return err }
		if step.wait_finished { break }
		if step.found {
			index++
			// Register before sending: a synchronous UI reply must find a live slot.
			host.raw(RepoRequest{ op: .editor_register, window: window.clone(), token_id: request, editor_index: index }, &token, &output) or { return err }
			on_edit.send(RebaseEditorPrompt{ index: index, edit: step.rebase_edit.clone() }) or { return err }
			reply := host.raw(RepoRequest{ op: .editor_wait, window: window.clone(), token_id: request, editor_index: index }, &token, &output) or { return err }
			p.raw(RepoRequest{ op: .rebase_editor_answer, handle: started.handle, editor_reply: reply.editor_reply }, &token, &output) or { return err }
		}
	}
	if expected_rebase == none { return Maybe[HistoryTip]{} }
	current := p.invoke(&target, none, RepoRequest{ op: .operation }, &token, &output) or { return err }
	if current.operation != none { return Maybe[HistoryTip]{} }
	head := p.invoke(&target, none, RepoRequest{ op: .head }, &token, &output) or { return err }
	if commit := head.head_commit { return some(HistoryTip{ branch: head.head, commit: commit }) }
	return Maybe[HistoryTip]{}
}

pub fn vcs_rebase_editor_reply(host &Host, window &string, request u64, index u32, reply ?RebaseEditorReply) ! {
	host.require_trust(window) or { return err }
	host.primitive(RepoRequest{ op: .editor_reply, window: window.clone(), token_id: request, editor_index: index, editor_reply: reply }) or { return err }
}
