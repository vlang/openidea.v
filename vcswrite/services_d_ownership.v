module vcswrite

import gitcli
import vcsrepo

pub interface ServiceContext {
	description() string
}

pub struct EmptyContext {}

pub fn (_ EmptyContext) description() string { return 'unconfigured VCS sibling services' }

pub struct ActionData implements IClone {
pub:
	args            []string
	before          string
	after           string
	branch          ?string
	checkout        ?vcsrepo.HistoryTip
	rebase          ?vcsrepo.BranchRebasePlan
	checkout_rebase ?vcsrepo.CheckoutRebasePlan
	cancel          gitcli.Cancellation = no_cancel
	output          gitcli.TextConsumer = no_output
}

pub struct ActionResult implements IClone {
pub:
	history ?vcsrepo.HistoryTip
}

pub type AroundAction = fn (&Repo, &ActionData) !ActionResult
pub type CheckoutAction = fn (&Repo, &[]string) !

pub struct RestoreResult implements IClone {
pub:
	files         []string
	error_message ?string
}

pub struct SelectedRefs implements IClone {
pub:
	source_ref ?string
	target     string
	tip        string
}

pub struct PushRejection implements IClone {
pub:
	source     string
	upstream   string
	divergence ?vcsrepo.PushDivergence
	report     ?vcsrepo.PushReport
}

pub enum PushErrorKind {
	none_
	partially_applied
	rejected
	other
}

pub struct WriteError implements IError {
pub:
	kind           gitcli.ErrorKind = .internal
	message        string
	data_kind      PushErrorKind
	partial_report ?vcsrepo.PushReport
	rejection      ?PushRejection
}

pub fn (e WriteError) msg() string { return e.message.clone() }

pub fn (e WriteError) code() int { return int(e.kind) }

// These are imported sibling engines, never substitutes for selected write.rs bodies.
pub struct Services {
pub:
	context ServiceContext = EmptyContext{}
	// This infallible optional lookup must use the in-process repository snapshot.
	// A provider maps a failed snapshot read to none, as in Rust .ok()?.
	snapshot_config       fn (&ServiceContext, &Repo, &string) ?string              = missing_snapshot_config
	line_hunks            fn (&ServiceContext, &string, &string) []vcsrepo.LineHunk = missing_line_hunks
	selected_text         fn (&ServiceContext, &string, &string, &[]int) string     = missing_selected_text
	selected_lines_text   fn (&ServiceContext, &string, &string, &[]int, &map[int]vcsrepo.PartialCommitHunk) string = missing_selected_lines_text
	replace_text          fn (&ServiceContext, &string, &string) string                       = missing_replace_text
	partial_patch         fn (&ServiceContext, &string, &string, &string, &[]int) string      = missing_partial_patch
	parse_patch_paths     fn (&ServiceContext, &string) ![]string                             = missing_parse_patch_paths
	stage_converted_patch fn (&ServiceContext, &Repo, &string, EncodingResolver) !            = missing_stage_converted_patch
	encode_text_patch     fn (&ServiceContext, &Repo, &string, EncodingResolver) ![]u8        = missing_encode_text_patch
	parse_blame           fn (&ServiceContext, &string, &string, &string) []vcsrepo.BlameLine = missing_parse_blame
	amend                 fn (&ServiceContext, &Repo, &vcsrepo.AmendTarget, &string, &[]string, &vcsrepo.CommitOptions, EncodingResolver) !string = missing_amend
	preserve_save         fn (&ServiceContext, &Repo, &string) ! = missing_preserve_save
	preserve_restore      fn (&ServiceContext, &Repo) !          = missing_preserve_restore
	preserve_around       fn (&ServiceContext, &Repo, &string, AroundAction, &ActionData) !ActionResult  = missing_preserve_around
	preserve_checkout     fn (&ServiceContext, &Repo, &string, CheckoutAction, &[]string) !RestoreResult = missing_preserve_checkout
	manual_unstash        fn (&ServiceContext, &Repo, &[]string) !vcsrepo.StashApplyOutcome              = missing_manual_unstash
	stashes               fn (&ServiceContext, &Repo) ![]vcsrepo.Stash = missing_stashes
	selection_refs        fn (&ServiceContext, &Repo, &vcsrepo.PushSelection, gitcli.Cancellation) !SelectedRefs                     = missing_selection_refs
	remote_push_urls      fn (&ServiceContext, &Repo, &string, gitcli.Cancellation) ![]string                                        = native_remote_push_urls
	push_report           fn (&ServiceContext, mut vcsrepo.PushReport, &Repo, &[]string, gitcli.Cancellation, gitcli.TextConsumer) ! = missing_push_report
}

fn missing_snapshot_config(_ &ServiceContext, _ &Repo, _ &string) ?string {
	panic('unavailable imported in-process repository config snapshot')
}

fn missing_line_hunks(_ &ServiceContext, _ &string, _ &string) []vcsrepo.LineHunk {
	panic('unavailable imported Histogram line diff')
}

fn missing_selected_text(_ &ServiceContext, _ &string, _ &string, _ &[]int) string {
	panic('unavailable imported partial text selector')
}

fn missing_selected_lines_text(_ &ServiceContext, _ &string, _ &string, _ &[]int, _ &map[int]vcsrepo.PartialCommitHunk) string {
	panic('unavailable imported partial line selector')
}

fn missing_replace_text(_ &ServiceContext, _ &string, _ &string) string {
	panic('unavailable imported text replacement')
}

fn missing_partial_patch(_ &ServiceContext, _ &string, _ &string, _ &string, _ &[]int) string {
	panic('unavailable imported partial patch builder')
}

fn missing_parse_patch_paths(_ &ServiceContext, _ &string) ![]string {
	return error('unavailable imported patch parser')
}

fn missing_stage_converted_patch(_ &ServiceContext, _ &Repo, _ &string, _ EncodingResolver) ! {
	return error('unavailable imported ASCII-converted patch staging')
}

fn missing_encode_text_patch(_ &ServiceContext, _ &Repo, _ &string, _ EncodingResolver) ![]u8 {
	return error('unavailable imported patch encoding')
}

fn missing_parse_blame(_ &ServiceContext, _ &string, _ &string, _ &string) []vcsrepo.BlameLine {
	panic('unavailable imported blame porcelain parser')
}

fn missing_amend(_ &ServiceContext, _ &Repo, _ &vcsrepo.AmendTarget, _ &string, _ &[]string, _ &vcsrepo.CommitOptions, _ EncodingResolver) !string {
	return error('unavailable imported commit rewrite engine')
}

fn missing_preserve_save(_ &ServiceContext, _ &Repo, _ &string) ! {
	return error('unavailable imported local-change preservation')
}

fn missing_preserve_restore(_ &ServiceContext, _ &Repo) ! {
	return error('unavailable imported local-change restoration')
}

fn missing_preserve_around(_ &ServiceContext, _ &Repo, _ &string, _ AroundAction, _ &ActionData) !ActionResult {
	return error('unavailable imported preservation transaction')
}

fn missing_preserve_checkout(_ &ServiceContext, _ &Repo, _ &string, _ CheckoutAction, _ &[]string) !RestoreResult {
	return error('unavailable imported checkout preservation')
}

fn missing_manual_unstash(_ &ServiceContext, _ &Repo, _ &[]string) !vcsrepo.StashApplyOutcome {
	return error('unavailable imported manual unstash conflict coordinator')
}

fn missing_stashes(_ &ServiceContext, _ &Repo) ![]vcsrepo.Stash {
	return error('unavailable imported stash identity inventory')
}

fn missing_selection_refs(_ &ServiceContext, _ &Repo, _ &vcsrepo.PushSelection, _ gitcli.Cancellation) !SelectedRefs {
	return error('unavailable imported push selection resolver')
}

fn missing_push_report(_ &ServiceContext, mut _ vcsrepo.PushReport, _ &Repo, _ &[]string, _ gitcli.Cancellation, _ gitcli.TextConsumer) ! {
	return error('unavailable imported push report engine')
}

fn native_remote_push_urls(_ &ServiceContext, r &Repo, remote &string, cancel gitcli.Cancellation) ![]string {
	output := cancellable(r, ['remote', 'get-url', '--push', '--all', '--', remote.clone()], cancel)!
	return rust_lines((output.stdout_str()).clone()).filter(it != '')
}

fn preserve_save(r &Repo, message &string) ! {
	s := r.services.get()
	s.preserve_save(&s.context, r, message)!
}

fn preserve_restore(r &Repo) ! {
	s := r.services.get()
	s.preserve_restore(&s.context, r)!
}

fn preserve_around(r &Repo, message &string, action AroundAction, data &ActionData) !ActionResult {
	s := r.services.get()
	return s.preserve_around(&s.context, r, message, action, data) or { return err }
}

fn report_run(r &Repo, mut report vcsrepo.PushReport, args &[]string, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	s := r.services.get()
	s.push_report(&s.context, mut report, r, args, cancel, out)!
}

fn with_partial(error_ IError, report &vcsrepo.PushReport) IError {
	if is_cancelled(&error_) || !report.refs.any(it.status != .up_to_date) { return error_ }
	kind := if error_ is gitcli.GitError {
		error_.kind
	} else if error_ is WriteError {
		error_.kind
	} else {
		gitcli.ErrorKind.internal
	}
	return WriteError{ kind: kind, message: error_.msg(), data_kind: .partially_applied, partial_report: report.clone() }
}
