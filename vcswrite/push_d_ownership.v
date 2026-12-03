module vcswrite

import gitcli
import os
import strconv
import vcsrepo

pub fn delete_remote_branch(r &Repo, branch &string, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	names := remote_names(r)!
	mut remote := ''
	mut name := ''
	for candidate in names {
		prefix := candidate + '/'
		if branch.starts_with(prefix) && candidate.len > remote.len {
			remote = candidate.clone()
			name = branch[prefix.len..].clone()
		}
	}
	if remote == '' { return invalid("'${*branch}' is not a remote branch") }
	if name == '' || name.starts_with('-') || name == 'HEAD' {
		return invalid("invalid remote branch '${*branch}'")
	}
	reference := 'refs/heads/${name}'
	missing := "error: unable to delete '${reference}': remote ref does not exist"
	stream(r, ['push', '--progress', '--delete', '--', remote.clone(), reference], cancel, out) or {
		if missing in rust_lines((err.msg()).clone()) {
			stream(r, ['remote', 'prune', '--', remote.clone()], cancel, out)!
			return
		}
		return err
	}
}

pub fn push(r &Repo, options &vcsrepo.PushOptions, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.PushReport {
	mut args := ['push', '--progress', '--porcelain']
	args << force_args(options.force, options.force_with_lease, options.no_verify)
	if options.tags == ?vcsrepo.PushTags(.current_branch) { args << '--follow-tags' }
	mut remote := ''
	if options.set_upstream {
		head := r.base.head()!
		short := head.branch or { return invalid('cannot set upstream: HEAD is detached') }
		chosen := push_remote(r)!
		args << ['--set-upstream', chosen.clone(), short.clone()]
		remote = chosen.clone()
	} else {
		renamed := renamed_upstream(r)!
		if renamed.values.len > 0 {
			pair := &renamed.values[0]
			args << [pair.remote.clone(), 'HEAD:${pair.branch}']
			remote = pair.remote.clone()
		} else if !options.force && !options.force_with_lease {
			if chosen := push_remote(r) { remote = chosen.clone() }
		}
	}
	mut report_remote := remote.clone()
	if report_remote == '' {
		if chosen := push_remote(r) { report_remote = chosen.clone() }
	}
	mut report := vcsrepo.PushReport{
		remote: if report_remote != '' {
			?string(report_remote.clone())
		} else {
			?string(none)
		}
	}
	report_run(r, mut report, &args, cancel, out) or {
		original := err
		if !options.force && !options.force_with_lease {
			if remote != '' {
				if rejection := tracked_push_rejection(r, &remote, original, cancel) {
					return rejected_error(original, &rejection)
				}
			}
		}
		return original
	}
	push_all_tags(mut report, r, options.tags, options.no_verify, cancel, out)!
	return report
}

fn rejected_error(original IError, rejection &PushRejection) IError {
	kind := if original is gitcli.GitError {
		original.kind
	} else if original is WriteError {
		original.kind
	} else {
		gitcli.ErrorKind.internal
	}
	return WriteError{ kind: kind, message: original.msg(), data_kind: .rejected, rejection: rejection.clone() }
}

fn tracked_push_rejection(r &Repo, remote &string, error_ IError, cancel gitcli.Cancellation) ?PushRejection {
	mut report := ?vcsrepo.PushReport(none)
	if error_ is WriteError {
		if error_.data_kind == .partially_applied {
			value := error_.partial_report or { return none }
			if !value.refs.all(it.status == .up_to_date || it.reference.starts_with('refs/tags/')) {
				return none
			}
			report = value.clone()
		} else if error_.data_kind != .none_ {
			return none
		}
	}
	rejected := rust_lines((error_.msg()).clone()).filter(it.starts_with('!\t'))
	if rejected.len != 1 { return none }
	line := rejected[0][2..]
	tab := line.index('\t') or { return none }
	refs := line[..tab]
	reason := line[tab + 1..]
	known := reason == '[rejected] (non-fast-forward)'
	if !known && reason != '[rejected] (fetch first)' { return none }
	colon := refs.index(':') or { return none }
	source_ref := refs[..colon]
	target_ref := refs[colon + 1..]
	if !target_ref.starts_with('refs/heads/') { return none }
	target := target_ref[11..]
	head := r.base.head() or { return none }
	source := head.branch or { return none }
	head_ref := 'refs/heads/${source}'
	if source_ref != head_ref && source_ref != 'HEAD' { return none }
	upstream := branch_upstream(r, &source) or { return none }
	if upstream.remote != *remote || upstream.branch != target { return none }
	output := run(r, ['for-each-ref', '--format=%(upstream:short)%09%(upstream)', head_ref], []u8{}) or { return none }
	fields := output.stdout_str().trim_right('\r\n').split('\t')
	mut name := '${*remote}/${target}'
	mut divergence := ?vcsrepo.PushDivergence(none)
	if fields.len >= 2 && fields[0] != '' {
		name = fields[0].clone()
		if known {
			if tip := resolve(r, &fields[1]) {
				divergence = push_divergence(r, &source, remote, &target, &tip, cancel)
			}
		}
	}
	return PushRejection{ source: source.clone(), upstream: name, divergence: divergence, report: report }
}

pub fn push_selected(r &Repo, selection &vcsrepo.PushSelection, inspected ?vcsrepo.PushInspection, options &vcsrepo.PushOptions, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.PushReport {
	s := r.services.get()
	refs := s.selection_refs(&s.context, r, selection, cancel)!
	urls := s.remote_push_urls(&s.context, r, &selection.remote, cancel)!
	mut args := ['push', '--progress', '--porcelain']
	mut pinned := false
	has_review := inspected != none
	review := inspected or { vcsrepo.PushInspection{} }
	review_ref := &review
	if has_review {
		if review.local_tip != refs.tip { return push_changed() }
	}
	if options.force_with_lease {
		if has_review {
			if review.state == .fetch_required {
				return invalid('Fetch the remote commits before force pushing.')
			}
			if remote_tip := review_ref.remote_tip {
				if urls.len != 1 || (remote_tip != '' && (remote_tip.len != refs.tip.len || !is_hex(&remote_tip))) {
					return push_changed()
				}
				args << '--force-with-lease=${refs.target}:${remote_tip}'
				pinned = true
			}
		}
	}
	if !pinned && !options.force && selection.branch == none {
		if has_review {
			if review.remote_checked && review_ref.remote_tip == ?string('') {
				args << '--force-with-lease=${refs.target}:'
				pinned = true
			}
		}
	}
	force := options.force && !pinned
	if options.force_with_lease && !pinned && !force { args << '--force-with-lease=${refs.target}' }
	if options.no_verify { args << '--no-verify' }
	set_upstream := options.set_upstream && refs.source_ref != none && selection.revision == none && !selection.special_ref
	if set_upstream { args << '--set-upstream' }
	if tags := options.tags { args << push_tags_arg(tags) }
	source := if selection.revision != none || (pinned && !set_upstream) {
		refs.tip.clone()
	} else {
		refs.source_ref or { refs.tip.clone() }
	}
	prefix := if force { '+' } else { '' }
	args << ['--', selection.remote.clone(), '${prefix}${source}:${refs.target}']
	mut report := vcsrepo.PushReport{ remote: selection.remote.clone() }
	report_run(r, mut report, &args, cancel, out) or {
		original := err
		if !options.force && !options.force_with_lease && selection.revision == none {
			if rejection := tracked_push_rejection(r, &selection.remote, original, cancel) {
				return rejected_error(original, &rejection)
			}
		}
		return original
	}
	return report
}

fn push_changed() IError {
	return invalid('Push source or destination changed. Open Push again to review the current branches.')
}

fn is_hex(value &string) bool {
	return value.bytes().all((it >= `0` && it <= `9`) || (it >= `a` && it <= `f`) || (it >= `A` && it <= `F`))
}

fn push_divergence(r &Repo, source &string, remote &string, target &string, tip &string, cancel gitcli.Cancellation) ?vcsrepo.PushDivergence {
	s := r.services.get()
	urls := s.remote_push_urls(&s.context, r, remote, cancel) or { return none }
	if urls.len != 1 { return none }
	head := r.base.head() or { return none }
	local_tip := head.commit or { return none }
	range := '${local_tip}...${*tip}'
	output := cancellable(r, ['rev-list', '--left-right', '--count', range], cancel) or { return none }
	counts := rust_trim((output.stdout_str()).clone()).split('\t')
	if counts.len != 2 { return none }
	local := strconv.parse_uint(counts[0], 10, 32) or { return none }
	incoming := strconv.parse_uint(counts[1], 10, 32) or { return none }
	if local == 0 || incoming == 0 { return none }
	return vcsrepo.PushDivergence{ source: source.clone(), remote: remote.clone(), target: target.clone(), local_tip: local_tip.clone(), remote_tip: tip.clone(), remote_commits: u32(incoming) }
}

pub fn force_push_rejected(r &Repo, divergence &vcsrepo.PushDivergence, tags ?vcsrepo.PushTags, no_verify bool, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.PushReport {
	head := r.base.head()!
	s := r.services.get()
	urls := s.remote_push_urls(&s.context, r, &divergence.remote, cancel)!
	upstream := branch_upstream(r, &divergence.source) or { return push_changed() }
	if head.branch != ?string(divergence.source.clone()) || head.commit != ?string(divergence.local_tip.clone()) || upstream.remote != divergence.remote || upstream.branch != divergence.target || urls.len != 1 || divergence.remote_tip.len != divergence.local_tip.len || !is_hex(&divergence.remote_tip) {
		return push_changed()
	}
	target := 'refs/heads/${divergence.target}'
	lease := '--force-with-lease=${target}:${divergence.remote_tip}'
	refspec := '${divergence.local_tip}:${target}'
	mut args := ['push', '--progress', '--porcelain', lease]
	if no_verify { args << '--no-verify' }
	if value := tags { args << push_tags_arg(value) }
	args << ['--', divergence.remote.clone(), refspec]
	mut report := vcsrepo.PushReport{ remote: divergence.remote.clone() }
	report_run(r, mut report, &args, cancel, out)!
	return report
}

fn push_tags_arg(tags vcsrepo.PushTags) string {
	return if tags == .all { '--tags' } else { '--follow-tags' }
}

fn push_all_tags(mut report vcsrepo.PushReport, r &Repo, tags ?vcsrepo.PushTags, no_verify bool, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	if tags != ?vcsrepo.PushTags(.all) { return }
	remote := if value := report.remote {
		value.clone()
	} else {
		push_remote(r) or { return with_partial(err, report) }
	}
	mut args := ['push', '--progress', '--porcelain']
	if no_verify { args << '--no-verify' }
	args << ['--tags', '--', remote]
	report_run(r, mut report, &args, cancel, out)!
}

fn force_args(force bool, force_with_lease bool, no_verify bool) []string {
	mut args := []string{}
	if force {
		args << '--force'
	} else if force_with_lease {
		args << '--force-with-lease'
	}
	if no_verify { args << '--no-verify' }
	return args
}

pub fn has_hook(r &Repo, name &string) !bool {
	if *name == '' || name.contains('/') || name.contains('\\') {
		return invalid("invalid hook name '${*name}'")
	}
	output := run(r, ['rev-parse', '--git-path', 'hooks/${*name}'], []u8{})!
	given := rust_trim((output.stdout_str()).clone())
	path := if os.is_abs_path(given) { given.clone() } else { os.join_path(r.root(), given) }
	info := os.stat(path.clone()) or { return false }
	$if windows {
		return os.is_file(path)
	} $else {
		return os.is_file(path) && info.mode & 0o111 != 0
	}
}

pub fn branch_upstream(r &Repo, branch &string) ?vcsrepo.UpstreamTracking {
	remote_key := 'branch.${*branch}.remote'
	merge_key := 'branch.${*branch}.merge'
	remote := config_value(r, &remote_key) or { return none }
	merge := config_value(r, &merge_key) or { return none }
	if remote == '.' { return none }
	name := if merge.starts_with('refs/heads/') { merge[11..].clone() } else { merge.clone() }
	return vcsrepo.UpstreamTracking{ remote: remote.clone(), branch: name }
}

pub fn require_checked_out_branch(r &Repo, root &string, branch &string, cancel gitcli.Cancellation) ! {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	original := r.cli()
	cli := gitcli.Repository{ root: root.clone(), executable: original.executable, execution_allowed: original.execution_allowed }
	args := ['symbolic-ref', '-q', 'HEAD']
	actual := gitcli.run_cancellable_raw(&cli, &args, cancel)!
	if rust_trim((actual.stdout_str()).clone()) == 'refs/heads/${*branch}' { return }
	return invalid("Branch '${*branch}' is no longer checked out")
}

pub fn push_branch(r &Repo, branch &string, options &vcsrepo.PushBranchOptions, cancel gitcli.Cancellation, out gitcli.TextConsumer) !vcsrepo.PushReport {
	check_local_branch(r, branch)!
	mut remote_override := ?string(none)
	if value := options.remote {
		trim := rust_trim(value.clone())
		if trim != '' { remote_override = trim.clone() }
	}
	upstream := branch_upstream(r, branch)
	mut remote := ''
	mut name := branch.clone()
	mut untracked := false
	if pair := upstream {
		remote = pair.remote.clone()
		name = pair.branch.clone()
	} else {
		untracked = options.revision == none
	}
	if value := remote_override {
		remote = check_rev(&value)!
	} else if remote == '' {
		remote = push_remote(r)!
	}
	if target := options.target {
		value := rust_trim(target.clone())
		if value != '' {
			if value.starts_with('-') { return invalid("'${value}' is not a valid branch name") }
			valid := raw(r, ['check-ref-format', '--branch', value.clone()], []u8{})!
			if !valid.success() { return invalid("'${value}' is not a valid branch name") }
			name = value.clone()
		}
	}
	source := if revision := options.revision {
		check_rev(&revision)!
	} else {
		'refs/heads/${*branch}'
	}
	mut args := ['push', '--progress', '--porcelain']
	args << force_args(options.force, options.force_with_lease, options.no_verify)
	if untracked || (options.set_upstream && options.revision == none) { args << '--set-upstream' }
	mut report := vcsrepo.PushReport{ remote: remote.clone() }
	args << ['--', remote.clone(), '${source}:refs/heads/${name}']
	report_run(r, mut report, &args, cancel, out)!
	return report
}

fn renamed_upstream(r &Repo) !vcsrepo.Maybe[vcsrepo.UpstreamTracking] {
	head := r.base.head()!
	name := head.branch or { return vcsrepo.Maybe[vcsrepo.UpstreamTracking]{} }
	merge_key := 'branch.${name}.merge'
	remote_key := 'branch.${name}.remote'
	merge := config_value(r, &merge_key) or { return vcsrepo.Maybe[vcsrepo.UpstreamTracking]{} }
	if merge == 'refs/heads/${name}' { return vcsrepo.Maybe[vcsrepo.UpstreamTracking]{} }
	remote := config_value(r, &remote_key) or { return vcsrepo.Maybe[vcsrepo.UpstreamTracking]{} }
	return vcsrepo.some(vcsrepo.UpstreamTracking{ remote: remote, branch: merge })
}

fn push_remote(r &Repo) !string {
	head := r.base.head()!
	if branch := head.branch {
		push_key := 'branch.${branch}.pushRemote'
		if value := config_value(r, &push_key) { return value.clone() }
		default_key := 'remote.pushDefault'
		if value := config_value(r, &default_key) { return value.clone() }
		fetch_key := 'branch.${branch}.remote'
		if value := config_value(r, &fetch_key) { return value.clone() }
	}
	names := remote_names(r)!
	if 'origin' in names { return 'origin' }
	if names.len > 0 { return names[0].clone() }
	return invalid('no remote configured')
}
