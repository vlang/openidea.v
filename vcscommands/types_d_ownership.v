// Native typed DTOs for the pinned host VCS command surface.
// Imported dependency records retain their complete upstream fields.
module vcscommands

// crates/ide-vcs/src/lib.rs:442
pub struct AmendTarget implements IClone {
pub mut:
	commit             string
	head               HistoryTip
	protected_branches []string
}

// crates/ide-vcs/src/commit_message.rs:73
pub struct ApplyCommitOptions implements IClone {
pub mut:
	author      ?string
	author_date ?string
	sign_off    bool
	run_hooks   bool = true
}

// crates/ide-vcs/src/commit_message.rs:60
pub struct ApplyCommitReview implements IClone {
pub mut:
	kind        CommitApplyKind
	checkpoint  string
	message     string
	paths       []string
	author      ?string
	author_date ?string
}

// crates/ide-vcs/src/lib.rs:723
pub struct ApplyOutcome implements IClone {
pub mut:
	applied   []string
	conflicts []string
}

// crates/ide-vcs/src/lib.rs:125
pub struct BlameLine implements IClone {
pub mut:
	commit      string
	author      string
	time_ms     f64
	summary     string
	origin_path ?string
}

// crates/ide-vcs/src/lib.rs:139
pub struct BlockHistory implements IClone {
pub mut:
	head_lines ?LineRange
	head       ?string
	revisions  []BlockRevision
}

// crates/ide-vcs/src/lib.rs:151
pub struct BlockHistoryAnchor implements IClone {
pub mut:
	commit string
	lines  LineRange
}

// crates/ide-vcs/src/lib.rs:161
pub struct BlockHistorySummary implements IClone {
pub mut:
	anchor ?BlockHistoryAnchor
	head   ?string
	diffs  []BlockRevision
	rest   []BlockRevisionSummary
}

// crates/ide-vcs/src/lib.rs:209
pub struct BlockRevision implements IClone {
pub mut:
	id          string
	short_id    string
	author      string
	email       string
	time_ms     f64
	summary     string
	path        string
	before      string
	after       string
	before_line u32
	after_line  u32
}

// crates/ide-vcs/src/lib.rs:190
pub struct BlockRevisionSpot implements IClone {
pub mut:
	id     string
	ranges ?[]BlockSpotRange
}

// crates/ide-vcs/src/lib.rs:172
pub struct BlockRevisionSummary implements IClone {
pub mut:
	id       string
	short_id string
	author   string
	email    string
	time_ms  f64
	summary  string
	ranges   ?[]BlockSpotRange
}

// crates/ide-vcs/src/lib.rs:200
pub struct BlockSpotRange implements IClone {
pub mut:
	path  string
	start u32
	end   u32
}

// crates/ide-vcs/src/lib.rs:368
pub struct Branch implements IClone {
pub mut:
	name           string
	remote         bool
	current        bool
	upstream       ?string
	tracked_tip    ?TrackedTip
	ahead          u32
	behind         u32
	outgoing       ?OutgoingCommits
	last_commit_ms f64
	commit         string
}

// crates/ide-vcs/src/lib.rs:822
pub struct BranchCreation implements IClone {
pub mut:
	tip          string
	previous_tip ?string
}

// crates/ide-vcs/src/lib.rs:828
pub struct BranchCreationOutcome implements IClone {
pub mut:
	checkout CheckoutOutcome
	created  ?BranchCreation
}

// crates/ide-vcs/src/lib.rs:57
pub struct BranchInfo implements IClone {
pub mut:
	head              ?string
	head_commit       ?string
	upstream          ?string
	upstream_tracking ?UpstreamTracking
	tracked_tip       ?TrackedTip
	ahead             u32
	behind            u32
	outgoing          ?OutgoingCommits
	operation         ?string
	rebase            ?RebaseState
}

// crates/ide-vcs/src/lib.rs:854
pub struct BranchRebasePlan implements IClone {
pub mut:
	head   HistoryTip
	target string
	onto   string
}

// crates/ide-vcs/src/lib.rs:401
pub struct BranchUpdate implements IClone {
pub mut:
	branch   string
	status   BranchUpdateStatus
	message  ?string
	worktree ?string
}

// crates/ide-vcs/src/lib.rs:390
pub enum BranchUpdateStatus {
	updated
	up_to_date
	not_fast_forward
	no_upstream
	failed
}

// crates/ide-vcs/src/lib.rs:17
pub enum ChangeKind {
	added
	modified
	deleted
	renamed
	untracked
	ignored
	conflicted
}

// crates/ide-vcs/src/lib.rs:504
pub struct ChangedFile implements IClone {
pub mut:
	path     string
	kind     ChangeKind
	old_path ?string
	link     ?LinkTarget
}

// crates/ide-vcs/src/lib.rs:954
pub struct Changelist implements IClone {
pub mut:
	id             string
	name           string
	comment        string
	applied_commit ?CommitApplySource
}

// crates/ide-vcs/src/lib.rs:966
pub struct ChangelistState implements IClone {
pub mut:
	lists  []Changelist
	active string
	files  map[string]string
}

// crates/ide-vcs/src/lib.rs:734
pub enum CheckoutMode {
	normal
	smart
	force
}

// crates/ide-vcs/src/lib.rs:756
pub struct CheckoutOptions implements IClone {
pub mut:
	mode                   CheckoutMode
	diverged               ?DivergedLocal
	ignore_other_worktrees bool
}

// crates/ide-vcs/src/lib.rs:770
pub type CheckoutOutcome = CheckoutOutcomeDone
	| CheckoutOutcomeLocalChanges
	| CheckoutOutcomeUntrackedFiles
	| CheckoutOutcomeLocalBranchAhead
	| CheckoutOutcomeConflicts
	| CheckoutOutcomeRestoreFailed
	| CheckoutOutcomeCheckedOutInWorktree

pub struct CheckoutOutcomeDone implements IClone {
}

pub struct CheckoutOutcomeLocalChanges implements IClone {
pub mut:
	files []string
}

pub struct CheckoutOutcomeUntrackedFiles implements IClone {
pub mut:
	files   []string
	removed bool
}

pub struct CheckoutOutcomeLocalBranchAhead implements IClone {
pub mut:
	local  string
	remote string
}

pub struct CheckoutOutcomeConflicts implements IClone {
pub mut:
	files []string
}

pub struct CheckoutOutcomeRestoreFailed implements IClone {
pub mut:
	message string
}

pub struct CheckoutOutcomeCheckedOutInWorktree implements IClone {
pub mut:
	branch string
	path   string
}

pub fn (v &CheckoutOutcome) clone() CheckoutOutcome {
	return match v {
		CheckoutOutcomeDone { CheckoutOutcome(CheckoutOutcomeDone{}) }
		CheckoutOutcomeLocalChanges {
			CheckoutOutcome(CheckoutOutcomeLocalChanges{ files: v.files.clone() })
		}
		CheckoutOutcomeUntrackedFiles {
			CheckoutOutcome(CheckoutOutcomeUntrackedFiles{ files: v.files.clone(), removed: v.removed })
		}
		CheckoutOutcomeLocalBranchAhead {
			CheckoutOutcome(CheckoutOutcomeLocalBranchAhead{ local: v.local.clone(), remote: v.remote.clone() })
		}
		CheckoutOutcomeConflicts {
			CheckoutOutcome(CheckoutOutcomeConflicts{ files: v.files.clone() })
		}
		CheckoutOutcomeRestoreFailed {
			CheckoutOutcome(CheckoutOutcomeRestoreFailed{ message: v.message.clone() })
		}
		CheckoutOutcomeCheckedOutInWorktree {
			CheckoutOutcome(CheckoutOutcomeCheckedOutInWorktree{ branch: v.branch.clone(), path: v.path.clone() })
		}
	}
}

// crates/ide-vcs/src/lib.rs:863
pub struct CheckoutRebasePlan implements IClone {
pub mut:
	base       HistoryTip
	branch     string
	branch_tip ?string
	remote     ?CheckoutRebaseRemote
}

// crates/ide-vcs/src/lib.rs:872
pub struct CheckoutRebaseRemote implements IClone {
pub mut:
	name               string
	commit             string
	drop_local_commits bool
}

// crates/ide-vcs/src/cherry_pick_plan.rs:15
pub struct CherryPickOptions implements IClone {
pub mut:
	record_origin     bool
	record_origin_for []string
	empty_action      EmptyCherryPickAction
}

// crates/ide-vcs/src/lib.rs:228
pub struct Commit implements IClone {
pub mut:
	id                     string
	short_id               string
	parents                []string
	graph_parents          ?[]string
	graph_dashed           []bool
	history_path           ?string
	log_position           ?u32
	log_total              ?u32
	log_merge_time_ms      ?f64
	graph_boundary_parents []string
	on_current_branch      ?bool
	author                 string
	email                  string
	committer              string
	committer_email        string
	time_ms                f64
	summary                string
	message                string
	message_truncated      bool
	refs                   []string
	commit_time_ms         f64
	dashed                 []bool
}

// crates/ide-vcs/src/commit_message.rs:34
pub enum CommitApplyKind {
	cherry_pick
	revert
}

// crates/ide-vcs/src/commit_message.rs:42
pub struct CommitApplySource implements IClone {
pub mut:
	kind        CommitApplyKind
	repo        string
	commit      string
	base        string
	author      ?string
	author_date ?string
}

// crates/ide-vcs/src/commit_message.rs:25
pub struct CommitMessages implements IClone {
pub mut:
	template      ?string
	prepared      ?string
	pending_apply ?PendingCommitApply
}

// crates/ide-vcs/src/lib.rs:414
pub struct CommitOptions implements IClone {
pub mut:
	amend        bool
	amend_target ?AmendTarget
	sign_off     bool
	author       ?string
	author_date  ?string
	run_hooks    bool = true
	partial      []PartialCommitFile
	stage        []string
	exclude      []string
}

// crates/ide-vcs/src/push_preview.rs:34
pub struct CommitPushTarget implements IClone {
pub mut:
	branch      ?string
	destination ?DefaultPushTarget
}

// crates/ide-vcs/src/compare.rs:42
pub struct CompareResult implements IClone {
pub mut:
	repositories  []RepositoryComparison
	skipped_paths []string
}

// crates/ide-vcs/src/compare.rs:10
pub struct CompareScope implements IClone {
pub mut:
	repositories  []string
	skipped_paths []string
	single_file   bool
}

// crates/ide-vcs/src/lib.rs:929
pub enum ConflictSide {
	ours
	theirs
}

// crates/ide-vcs/src/push_preview.rs:28
pub struct DefaultPushTarget implements IClone {
pub mut:
	selection    PushSelection
	set_upstream bool
}

// crates/ide-vcs/src/lib.rs:881
pub struct DeletedBranch implements IClone {
pub mut:
	name            string
	tip             string
	upstream        ?string
	remote_upstream ?UpstreamTracking
	unmerged_base   ?string
	unmerged        bool
}

// crates/ide-vcs/src/lib.rs:900
pub struct DeletedTag implements IClone {
pub mut:
	name   string
	target string
}

// crates/ide-vcs/src/repo.rs:11
pub struct DiffEntry implements IClone {
pub mut:
	mode    string
	gitlink ?string
}

// crates/ide-host/src/ops/vcs/commands.rs:709
pub struct DiffEntryRequest implements IClone {
pub mut:
	path string
	rev  string
}

// crates/ide-vcs/src/lib.rs:747
pub enum DivergedLocal {
	rebase
	reset
}

// crates/ide-core/src/workflow_settings.rs:89
pub enum EmptyCherryPickAction {
	skip
	create_empty
}

// crates/ide-core/src/error.rs:22
pub type ErrorData = ErrorDataTool
	| ErrorDataPushRejected
	| ErrorDataPushPartiallyApplied
	| ErrorDataAmendConflict
	| ErrorDataJavaBuildProblems
	| ErrorDataRemoteBackendBusy

pub struct ErrorDataTool implements IClone {
pub mut:
	tool    string
	missing bool
}

pub struct ErrorDataPushRejected implements IClone {
pub mut:
	source     string
	upstream   string
	divergence ?PushDivergence
	report     ?PushReport
}

pub struct ErrorDataPushPartiallyApplied implements IClone {
pub mut:
	report PushReport
}

pub struct ErrorDataAmendConflict implements IClone {
pub mut:
	commit string
}

pub struct ErrorDataJavaBuildProblems implements IClone {
pub mut:
	problems []string
}

pub struct ErrorDataRemoteBackendBusy implements IClone {
}

pub fn (v &ErrorData) clone() ErrorData {
	return match v {
		ErrorDataTool { ErrorData(ErrorDataTool{ tool: v.tool.clone(), missing: v.missing }) }
		ErrorDataPushRejected {
			ErrorData(ErrorDataPushRejected{
				source:     v.source.clone()
				upstream:   v.upstream.clone()
				divergence: if value := v.divergence {
					?PushDivergence(value.clone())
				} else {
					?PushDivergence(none)
				}
				report:     if value := v.report {
					?PushReport(value.clone())
				} else {
					?PushReport(none)
				}
			})
		}
		ErrorDataPushPartiallyApplied {
			ErrorData(ErrorDataPushPartiallyApplied{ report: v.report.clone() })
		}
		ErrorDataAmendConflict { ErrorData(ErrorDataAmendConflict{ commit: v.commit.clone() }) }
		ErrorDataJavaBuildProblems {
			ErrorData(ErrorDataJavaBuildProblems{ problems: v.problems.clone() })
		}
		ErrorDataRemoteBackendBusy { ErrorData(ErrorDataRemoteBackendBusy{}) }
	}
}

// crates/ide-core/src/error.rs:100
pub enum ErrorKind {
	not_found
	already_exists
	permission_denied
	invalid_input
	out_of_sync
	cancelled
	timed_out
	unavailable
	io
	protocol
	internal
}

// crates/ide-vcs/src/remotes.rs:31
pub struct FetchRemoteResult implements IClone {
pub mut:
	remote string
	pruned []string
	error  ?IdeError
}

// crates/ide-vcs/src/remotes.rs:26
pub struct FetchReport implements IClone {
pub mut:
	remotes []FetchRemoteResult
}

// crates/ide-core/src/workflow_settings.rs:113
pub enum FetchTagsMode {
	auto
	sync
	always
	never
}

// crates/ide-vcs/src/lib.rs:528
pub struct FileLineStats implements IClone {
pub mut:
	path     string
	old_path ?string
	added    u32
	removed  u32
}

// crates/ide-core/src/workflow_settings.rs:123
pub enum GitAnnotateMovement {
	none_
	within_file
	across_files
}

// crates/ide-core/src/workflow_settings.rs:132
pub struct GitAnnotateSettings implements IClone {
pub mut:
	ignore_whitespace bool
	movement          GitAnnotateMovement
}

// crates/ide-host/src/ops/vcs/commands.rs:321
pub struct GitExecutableInfo implements IClone {
pub mut:
	version string
	path    string
}

// crates/ide-host/src/ops/vcs/commands.rs:332
pub type GitOperation = GitOperationContinue
	| GitOperationContinueReviewedApply
	| GitOperationFinishMerge
	| GitOperationStageAndContinue
	| GitOperationAbort
	| GitOperationSkip
	| GitOperationCherryPick
	| GitOperationRevert
	| GitOperationReset
	| GitOperationInteractiveRebase
	| GitOperationCheckoutRebase
	| GitOperationRebaseBranch
	| GitOperationDropCommitChanges

pub struct GitOperationContinue implements IClone {
}

pub struct GitOperationContinueReviewedApply implements IClone {
pub mut:
	checkpoint string
	message    string
	options    ApplyCommitOptions
}

pub struct GitOperationFinishMerge implements IClone {
pub mut:
	branch ?string
	head   string
	target string
}

pub struct GitOperationStageAndContinue implements IClone {
}

pub struct GitOperationAbort implements IClone {
pub mut:
	expected        ?string
	expected_rebase ?RebaseState
}

pub struct GitOperationSkip implements IClone {
}

pub struct GitOperationCherryPick implements IClone {
pub mut:
	commits           []string
	record_origin     bool
	record_origin_for []string
}

pub struct GitOperationRevert implements IClone {
pub mut:
	commits []string
}

pub struct GitOperationReset implements IClone {
pub mut:
	commit string
	mode   ResetMode
}

pub struct GitOperationInteractiveRebase implements IClone {
pub mut:
	base    ?string
	entries []RebaseEntry
}

pub struct GitOperationCheckoutRebase implements IClone {
pub mut:
	plan        CheckoutRebasePlan
	shelf_batch ?string
}

pub struct GitOperationRebaseBranch implements IClone {
pub mut:
	plan        BranchRebasePlan
	shelf_batch ?string
}

pub struct GitOperationDropCommitChanges implements IClone {
pub mut:
	commit        string
	expected_head HistoryTip
	paths         []string
}

pub fn (v &GitOperation) clone() GitOperation {
	return match v {
		GitOperationContinue { GitOperation(GitOperationContinue{}) }
		GitOperationContinueReviewedApply {
			GitOperation(GitOperationContinueReviewedApply{ checkpoint: v.checkpoint.clone(), message: v.message.clone(), options: v.options.clone() })
		}
		GitOperationFinishMerge {
			GitOperation(GitOperationFinishMerge{
				branch: if value := v.branch {
					?string(value.clone())
				} else {
					?string(none)
				}
				head:   v.head.clone()
				target: v.target.clone()
			})
		}
		GitOperationStageAndContinue { GitOperation(GitOperationStageAndContinue{}) }
		GitOperationAbort {
			GitOperation(GitOperationAbort{
				expected:        if value := v.expected {
					?string(value.clone())
				} else {
					?string(none)
				}
				expected_rebase: if value := v.expected_rebase {
					?RebaseState(value.clone())
				} else {
					?RebaseState(none)
				}
			})
		}
		GitOperationSkip { GitOperation(GitOperationSkip{}) }
		GitOperationCherryPick {
			GitOperation(GitOperationCherryPick{ commits: v.commits.clone(), record_origin: v.record_origin, record_origin_for: v.record_origin_for.clone() })
		}
		GitOperationRevert { GitOperation(GitOperationRevert{ commits: v.commits.clone() }) }
		GitOperationReset {
			GitOperation(GitOperationReset{ commit: v.commit.clone(), mode: v.mode })
		}
		GitOperationInteractiveRebase {
			GitOperation(GitOperationInteractiveRebase{
				base:    if value := v.base {
					?string(value.clone())
				} else {
					?string(none)
				}
				entries: v.entries.clone()
			})
		}
		GitOperationCheckoutRebase {
			GitOperation(GitOperationCheckoutRebase{
				plan:        v.plan.clone()
				shelf_batch: if value := v.shelf_batch {
					?string(value.clone())
				} else {
					?string(none)
				}
			})
		}
		GitOperationRebaseBranch {
			GitOperation(GitOperationRebaseBranch{
				plan:        v.plan.clone()
				shelf_batch: if value := v.shelf_batch {
					?string(value.clone())
				} else {
					?string(none)
				}
			})
		}
		GitOperationDropCommitChanges {
			GitOperation(GitOperationDropCommitChanges{ commit: v.commit.clone(), expected_head: v.expected_head.clone(), paths: v.paths.clone() })
		}
	}
}

// crates/ide-host/src/ops/vcs/commands.rs:396
pub type GitOperationResult = GitOperationResultRewritten
	| GitOperationResultRebased
	| GitOperationResultEmptyCherryPicks

pub struct GitOperationResultRewritten implements IClone {
pub mut:
	value RewrittenCommit
}

pub struct GitOperationResultRebased implements IClone {
pub mut:
	rebased HistoryTip
}

pub struct GitOperationResultEmptyCherryPicks implements IClone {
pub mut:
	empty_cherry_picks u32
	action             EmptyCherryPickAction
}

pub fn (v &GitOperationResult) clone() GitOperationResult {
	return match v {
		GitOperationResultRewritten {
			GitOperationResult(GitOperationResultRewritten{ value: v.value.clone() })
		}
		GitOperationResultRebased {
			GitOperationResult(GitOperationResultRebased{ rebased: v.rebased.clone() })
		}
		GitOperationResultEmptyCherryPicks {
			GitOperationResult(GitOperationResultEmptyCherryPicks{ empty_cherry_picks: v.empty_cherry_picks, action: v.action })
		}
	}
}

// crates/ide-vcs/src/signing.rs:12
pub struct GitSigningConfig implements IClone {
pub mut:
	format  string
	enabled bool
	key     ?string
}

// crates/ide-vcs/src/signing.rs:27
pub struct GitSigningEdit implements IClone {
pub mut:
	enabled ?bool
	key     ?string
	format  ?string
}

// crates/ide-vcs/src/signing.rs:20
pub struct GpgSigningKey implements IClone {
pub mut:
	fingerprint string
	user_id     ?string
}

// crates/ide-vcs/src/lib.rs:814
pub struct HeadChange implements IClone {
pub mut:
	before string
	after  string
}

// crates/ide-vcs/src/lib.rs:842
pub struct HistoryTip implements IClone {
pub mut:
	branch ?string
	commit string
}

// crates/ide-vcs/src/lib.rs:103
pub enum HunkKind {
	added
	modified
	deleted
}

// crates/ide-vcs/src/lib.rs:495
pub struct HunkRange implements IClone {
pub mut:
	start     u32
	lines     u32
	old_start u32
	old_lines u32
}

// crates/ide-vcs/src/ignore.rs:13
pub enum IgnoreDestination {
	gitignore
	local_exclude
}

// crates/ide-vcs/src/incoming.rs:26
pub struct IncomingRefsReport implements IClone {
pub mut:
	branches []UnfetchedBranch
	errors   []IncomingRemoteError
}

// crates/ide-vcs/src/incoming.rs:20
pub struct IncomingRemoteError implements IClone {
pub mut:
	remote string
	error  IdeError
}

// crates/ide-vcs/src/lib.rs:487
pub struct LargeCommitFile implements IClone {
pub mut:
	path string
	size u64
}

// crates/ide-vcs/src/lfs.rs:17
pub struct LfsStatus implements IClone {
pub mut:
	installed bool
	pointers  []string
}

// crates/ide-vcs/src/lib.rs:112
pub struct LineHunk implements IClone {
pub mut:
	kind      HunkKind
	start     u32
	lines     u32
	old_start u32
	old_lines u32
	old_text  string
}

// crates/ide-vcs/src/lib.rs:517
pub enum LinkTarget {
	dir
	file
	unresolved
}

// crates/ide-vcs/src/lib.rs:275
pub struct LogDetails implements IClone {
pub mut:
	message             string
	containing_branches []string
	signature           string
	signer              string
	key                 string
	fingerprint         string
}

// crates/ide-vcs/src/lib.rs:288
pub enum LogOrder {
	topo
	date
	standard
}

// crates/ide-vcs/src/lib.rs:300
pub struct LogQuery implements IClone {
pub mut:
	speed_search    ?string
	search_fields   []string
	seek            ?string
	retain_until    ?string
	branch          ?string
	path            ?string
	paths           []string
	follow          bool
	author          ?string
	text            ?string
	skip            u32
	limit           u32
	range           ?string
	ranges          []string
	text_regex      bool
	text_match_case bool
	branches        []string
	authors         []string
	authors_exact   bool
	order           LogOrder
	first_parent    bool
	no_merges       bool
	since_ms        ?f64
	until_ms        ?f64
	request         ?u64
	summary_only    bool
	stop_at         ?string
}

// crates/ide-vcs/src/manage.rs:13
pub struct MergeOptions implements IClone {
pub mut:
	no_ff                     bool
	ff_only                   bool
	squash                    bool
	no_commit                 bool
	no_verify                 bool
	allow_unrelated_histories bool
	message                   ?string
}

// crates/ide-vcs/src/manage.rs:34
pub type MergeOutcome = MergeOutcomeDone
	| MergeOutcomeLocalChanges
	| MergeOutcomeConflicts
	| MergeOutcomeAlreadyUpToDate
	| MergeOutcomeReadyToCommit
	| MergeOutcomeSquashed

pub struct MergeOutcomeDone implements IClone {
}

pub struct MergeOutcomeLocalChanges implements IClone {
pub mut:
	files []string
}

pub struct MergeOutcomeConflicts implements IClone {
}

pub struct MergeOutcomeAlreadyUpToDate implements IClone {
}

pub struct MergeOutcomeReadyToCommit implements IClone {
}

pub struct MergeOutcomeSquashed implements IClone {
}

pub fn (v &MergeOutcome) clone() MergeOutcome {
	return match v {
		MergeOutcomeDone { MergeOutcome(MergeOutcomeDone{}) }
		MergeOutcomeLocalChanges {
			MergeOutcome(MergeOutcomeLocalChanges{ files: v.files.clone() })
		}
		MergeOutcomeConflicts { MergeOutcome(MergeOutcomeConflicts{}) }
		MergeOutcomeAlreadyUpToDate { MergeOutcome(MergeOutcomeAlreadyUpToDate{}) }
		MergeOutcomeReadyToCommit { MergeOutcome(MergeOutcomeReadyToCommit{}) }
		MergeOutcomeSquashed { MergeOutcome(MergeOutcomeSquashed{}) }
	}
}

// crates/ide-vcs/src/lib.rs:910
pub struct MergeSides implements IClone {
pub mut:
	operation    ?string
	reversed     bool
	branch       ?string
	commit       ?string
	other_branch ?string
}

// crates/ide-vcs/src/lib.rs:937
pub struct MergeVersions implements IClone {
pub mut:
	binary bool
	base   ?string
	ours   ?string
	theirs ?string
	sides  MergeSides
	merged ?string
}

// crates/ide-vcs/src/lib.rs:93
pub struct OutgoingCommits implements IClone {
pub mut:
	remote    string
	branch    string
	reference string
	count     u32
}

// crates/ide-vcs/src/lib.rs:453
pub struct PartialCommitFile implements IClone {
pub mut:
	path       string
	hunks      []HunkRange
	line_hunks []PartialCommitHunk
	prepared   ?PreparedPartialCommit
}

// crates/ide-vcs/src/lib.rs:476
pub struct PartialCommitHunk implements IClone {
pub mut:
	range     HunkRange
	old_text  string
	new_text  string
	deletions []u32
	additions []u32
}

// crates/ide-vcs/src/lib.rs:714
pub type PatchDiffContent = PatchDiffContentText
	| PatchDiffContentConflict
	| PatchDiffContentRaw
	| PatchDiffContentBinary

pub struct PatchDiffContentText implements IClone {
pub mut:
	before ?string
	after  ?string
}

pub struct PatchDiffContentConflict implements IClone {
pub mut:
	local   ?string
	base    ?string
	patched ?string
}

pub struct PatchDiffContentRaw implements IClone {
pub mut:
	local   ?string
	patch   string
	applies bool
}

pub struct PatchDiffContentBinary implements IClone {
}

pub fn (v &PatchDiffContent) clone() PatchDiffContent {
	return match v {
		PatchDiffContentText {
			PatchDiffContent(PatchDiffContentText{
				before: if value := v.before {
					?string(value.clone())
				} else {
					?string(none)
				}
				after:  if value := v.after { ?string(value.clone()) } else { ?string(none) }
			})
		}
		PatchDiffContentConflict {
			PatchDiffContent(PatchDiffContentConflict{
				local:   if value := v.local {
					?string(value.clone())
				} else {
					?string(none)
				}
				base:    if value := v.base { ?string(value.clone()) } else { ?string(none) }
				patched: if value := v.patched {
					?string(value.clone())
				} else {
					?string(none)
				}
			})
		}
		PatchDiffContentRaw {
			PatchDiffContent(PatchDiffContentRaw{
				local:   if value := v.local {
					?string(value.clone())
				} else {
					?string(none)
				}
				patch:   v.patch.clone()
				applies: v.applies
			})
		}
		PatchDiffContentBinary { PatchDiffContent(PatchDiffContentBinary{}) }
	}
}

// crates/ide-vcs/src/patch/mapping/candidates.rs:18
pub struct PatchDirectoryCandidate implements IClone {
pub mut:
	directory string
	source    string
	strip     u32
	applies   ?bool
}

// crates/ide-vcs/src/patch/mapping/candidates.rs:27
pub struct PatchDirectoryMatches implements IClone {
pub mut:
	path       string
	candidates []PatchDirectoryCandidate
}

// crates/ide-vcs/src/lib.rs:690
pub struct PatchFile implements IClone {
pub mut:
	path         string
	old_path     ?string
	kind         ChangeKind
	added        u32
	removed      u32
	binary       bool
	applies      bool
	missing_base bool
}

// crates/ide-vcs/src/lib.rs:706
pub struct PatchFileDiff implements IClone {
pub mut:
	path     string
	old_path ?string
	content  PatchDiffContent
}

// crates/ide-vcs/src/patch/mapping.rs:17
pub struct PatchPathMapping implements IClone {
pub mut:
	path      string
	directory ?string
	strip     u32
	file      ?string
}

// crates/ide-vcs/src/patch/mapping.rs:26
pub struct PatchPlacement implements IClone {
pub mut:
	path   string
	target ?string
	error  ?string
}

// crates/ide-host/src/ops/vcs/commands.rs:2847
pub struct PatchPreview implements IClone {
pub mut:
	files              []PatchFile
	base               ?string
	placements         ?[]PatchPlacement
	directory_matches  []PatchDirectoryMatches
	automatic_mappings []PatchPathMapping
}

// crates/ide-host/src/ops/vcs/commands.rs:449
pub type PatchSource = PatchSourceChanges
	| PatchSourceStaging
	| PatchSourceCommits
	| PatchSourceRevisions

pub struct PatchSourceChanges implements IClone {
pub mut:
	paths   []string
	reverse bool
}

pub struct PatchSourceStaging implements IClone {
pub mut:
	entries []StagingPatchEntry
	reverse bool
}

pub struct PatchSourceCommits implements IClone {
pub mut:
	commits []string
	reverse bool
}

pub struct PatchSourceRevisions implements IClone {
pub mut:
	before string
	after  string
	paths  []string
}

pub fn (v &PatchSource) clone() PatchSource {
	return match v {
		PatchSourceChanges {
			PatchSource(PatchSourceChanges{ paths: v.paths.clone(), reverse: v.reverse })
		}
		PatchSourceStaging {
			PatchSource(PatchSourceStaging{ entries: v.entries.clone(), reverse: v.reverse })
		}
		PatchSourceCommits {
			PatchSource(PatchSourceCommits{ commits: v.commits.clone(), reverse: v.reverse })
		}
		PatchSourceRevisions {
			PatchSource(PatchSourceRevisions{ before: v.before.clone(), after: v.after.clone(), paths: v.paths.clone() })
		}
	}
}

// crates/ide-host/src/ops/vcs/commands.rs:2840
pub enum PatchTarget {
	project
	repository
}

// crates/ide-vcs/src/write.rs:885
pub struct PendingChange implements IClone {
pub mut:
	path      string
	old_path  ?string
	status    string
	diff      ?string
	truncated bool
}

// crates/ide-vcs/src/commit_message.rs:53
pub struct PendingCommitApply implements IClone {
pub mut:
	source CommitApplySource
	paths  []string
}

// crates/ide-vcs/src/lib.rs:468
pub struct PreparedPartialCommit implements IClone {
pub mut:
	before string
	text   string
}

// crates/ide-host/src/ops/vcs/commands.rs:3007
pub struct ProjectPatchFailure implements IClone {
pub mut:
	root  string
	error IdeError
}

// crates/ide-host/src/ops/vcs/commands.rs:3014
pub struct ProjectPatchOutcome implements IClone {
pub mut:
	outcome                 ApplyOutcome
	conflicted_repositories []string
	failures                []ProjectPatchFailure
}

// crates/ide-vcs/src/roots.rs:27
pub struct ProjectUpdateTarget implements IClone {
pub mut:
	root               string
	parent             ?string
	detached_submodule bool
}

// crates/ide-vcs/src/lib.rs:601
pub struct PushBranchOptions implements IClone {
pub mut:
	revision         ?string
	target           ?string
	remote           ?string
	force_with_lease bool
	force            bool
	set_upstream     bool
	no_verify        bool
}

// crates/ide-core/src/error.rs:89
pub struct PushDivergence implements IClone {
pub mut:
	source         string
	remote         string
	target         string
	local_tip      string
	remote_tip     string
	remote_commits u32
}

// crates/ide-vcs/src/push_preview.rs:48
pub struct PushInspection implements IClone {
pub mut:
	state          PushTargetState
	local_tip      string
	remote_tip     ?string
	remote_commits u32
	remote_checked bool
}

// crates/ide-vcs/src/lib.rs:620
pub struct PushOptions implements IClone {
pub mut:
	force_with_lease bool
	force            bool
	set_upstream     bool
	tags             ?PushTags
	no_verify        bool
}

// crates/ide-core/src/error.rs:68
pub struct PushRefResult implements IClone {
pub mut:
	reference string
	status    PushRefStatus
	commits   ?u32
}

// crates/ide-core/src/error.rs:77
pub enum PushRefStatus {
	fast_forward
	forced
	created
	up_to_date
	deleted
}

// crates/ide-core/src/error.rs:56
pub struct PushReport implements IClone {
pub mut:
	remote ?string
	refs   []PushRefResult
}

// crates/ide-vcs/src/push_preview.rs:15
pub struct PushSelection implements IClone {
pub mut:
	branch      ?string
	revision    ?string
	remote      string
	target      string
	special_ref bool
}

// crates/ide-vcs/src/lib.rs:594
pub enum PushTags {
	all
	current_branch
}

// crates/ide-vcs/src/push_preview.rs:40
pub struct PushTargetChoices implements IClone {
pub mut:
	branch       ?string
	destination  ?DefaultPushTarget
	destinations []DefaultPushTarget
}

// crates/ide-vcs/src/push_preview.rs:59
pub enum PushTargetState {
	ready
	diverged
	fetch_required
}

// crates/ide-vcs/src/lib.rs:636
pub enum RebaseAction {
	pick
	reword
	edit
	squash
	fixup
	drop
}

// crates/ide-vcs/src/rebase_editor.rs:27
pub struct RebaseEdit implements IClone {
pub mut:
	kind RebaseEditKind
	text string
	plan ?[]RebaseTodoRow
}

// crates/ide-vcs/src/rebase_editor.rs:21
pub enum RebaseEditKind {
	plan
	message
}

// crates/ide-vcs/src/rebase_editor.rs:13
pub type RebaseEditorOperation = RebaseEditorOperationStart
	| RebaseEditorOperationContinue
	| RebaseEditorOperationSkip

pub struct RebaseEditorOperationStart implements IClone {
pub mut:
	upstream ?string
	options  RebaseOptions
}

pub struct RebaseEditorOperationContinue implements IClone {
pub mut:
	stage bool
}

pub struct RebaseEditorOperationSkip implements IClone {
}

pub fn (v &RebaseEditorOperation) clone() RebaseEditorOperation {
	return match v {
		RebaseEditorOperationStart {
			RebaseEditorOperation(RebaseEditorOperationStart{
				upstream: if value := v.upstream {
					?string(value.clone())
				} else {
					?string(none)
				}
				options:  v.options.clone()
			})
		}
		RebaseEditorOperationContinue {
			RebaseEditorOperation(RebaseEditorOperationContinue{ stage: v.stage })
		}
		RebaseEditorOperationSkip { RebaseEditorOperation(RebaseEditorOperationSkip{}) }
	}
}

// crates/ide-host/src/ops/vcs/rebase_editor.rs:12
pub struct RebaseEditorPrompt implements IClone {
pub mut:
	index u32
	edit  RebaseEdit
}

// crates/ide-vcs/src/rebase_editor.rs:34
pub struct RebaseEditorReply implements IClone {
pub mut:
	text    string
	rewords map[string]string
}

// crates/ide-vcs/src/lib.rs:652
pub struct RebaseEntry implements IClone {
pub mut:
	commit  string
	action  RebaseAction
	message ?string
}

// crates/ide-vcs/src/rebase_editor.rs:48
pub enum RebaseFixupMessage {
	replace
	edit
}

// crates/ide-vcs/src/manage.rs:46
pub struct RebaseOptions implements IClone {
pub mut:
	onto          ?string
	branch        ?string
	rebase_merges bool
	keep_empty    bool
	update_refs   bool
	autosquash    ?bool
}

// crates/ide-vcs/src/lib.rs:848
pub struct RebaseState implements IClone {
pub mut:
	original HistoryTip
	onto     string
}

// crates/ide-vcs/src/rebase_editor.rs:55
pub type RebaseTodoRow = RebaseTodoRowCommit | RebaseTodoRowUpdateRef

pub struct RebaseTodoRowCommit implements IClone {
pub mut:
	line          int
	action        RebaseAction
	fixup_message ?RebaseFixupMessage
	id            string
	revision      string
	author        string
	summary       string
	message       string
}

pub struct RebaseTodoRowUpdateRef implements IClone {
pub mut:
	line      int
	reference string
}

pub fn (v &RebaseTodoRow) clone() RebaseTodoRow {
	return match v {
		RebaseTodoRowCommit {
			RebaseTodoRow(RebaseTodoRowCommit{ line: v.line, action: v.action, fixup_message: v.fixup_message, id: v.id.clone(), revision: v.revision.clone(), author: v.author.clone(), summary: v.summary.clone(), message: v.message.clone() })
		}
		RebaseTodoRowUpdateRef {
			RebaseTodoRow(RebaseTodoRowUpdateRef{ line: v.line, reference: v.reference.clone() })
		}
	}
}

// crates/ide-vcs/src/remotes.rs:16
pub struct Remote implements IClone {
pub mut:
	name         string
	url          string
	resolved_url ?string
}

// crates/ide-vcs/src/manage.rs:84
pub type RemoteEdit = RemoteEditAdd | RemoteEditRemove | RemoteEditEdit

pub struct RemoteEditAdd implements IClone {
pub mut:
	name string
	url  string
}

pub struct RemoteEditRemove implements IClone {
pub mut:
	name string
}

pub struct RemoteEditEdit implements IClone {
pub mut:
	name     string
	new_name string
	url      string
}

pub fn (v &RemoteEdit) clone() RemoteEdit {
	return match v {
		RemoteEditAdd { RemoteEdit(RemoteEditAdd{ name: v.name.clone(), url: v.url.clone() }) }
		RemoteEditRemove { RemoteEdit(RemoteEditRemove{ name: v.name.clone() }) }
		RemoteEditEdit {
			RemoteEdit(RemoteEditEdit{ name: v.name.clone(), new_name: v.new_name.clone(), url: v.url.clone() })
		}
	}
}

// crates/ide-host/src/ops/vcs/commands.rs:197
pub type RemoteOp = RemoteOpFetch
	| RemoteOpFetchRemote
	| RemoteOpFetchPushTarget
	| RemoteOpUnshallow
	| RemoteOpPull
	| RemoteOpUpdateProjectBranch
	| RemoteOpUpdateSubmodule
	| RemoteOpPullLfs
	| RemoteOpInitSubmodules
	| RemoteOpSyncSubmodules
	| RemoteOpResetToUpstream
	| RemoteOpPush
	| RemoteOpPushSelected
	| RemoteOpForcePushRejected
	| RemoteOpDeleteBranch
	| RemoteOpPushBranch
	| RemoteOpPushTag
	| RemoteOpDeleteRemoteTag
	| RemoteOpDeleteTagOnRemotes
	| RemoteOpPullFrom

pub struct RemoteOpFetch implements IClone {
pub mut:
	background   bool
	report       bool
	skip_remotes []string
}

pub struct RemoteOpFetchRemote implements IClone {
pub mut:
	remote string
	report bool
}

pub struct RemoteOpFetchPushTarget implements IClone {
pub mut:
	selection PushSelection
}

pub struct RemoteOpUnshallow implements IClone {
}

pub struct RemoteOpPull implements IClone {
pub mut:
	rebase          bool
	expected_branch ?string
}

pub struct RemoteOpUpdateProjectBranch implements IClone {
pub mut:
	rebase bool
}

pub struct RemoteOpUpdateSubmodule implements IClone {
pub mut:
	parent string
}

pub struct RemoteOpPullLfs implements IClone {
}

pub struct RemoteOpInitSubmodules implements IClone {
}

pub struct RemoteOpSyncSubmodules implements IClone {
}

pub struct RemoteOpResetToUpstream implements IClone {
}

pub struct RemoteOpPush implements IClone {
pub mut:
	force_with_lease bool
	set_upstream     bool
	tags             ?PushTags
	force            bool
	no_verify        bool
}

pub struct RemoteOpPushSelected implements IClone {
pub mut:
	selection        PushSelection
	force_with_lease bool
	set_upstream     bool
	tags             ?PushTags
	no_verify        bool
	inspected        ?PushInspection
}

pub struct RemoteOpForcePushRejected implements IClone {
pub mut:
	divergence PushDivergence
	tags       ?PushTags
	no_verify  bool
}

pub struct RemoteOpDeleteBranch implements IClone {
pub mut:
	branch string
}

pub struct RemoteOpPushBranch implements IClone {
pub mut:
	branch           string
	revision         ?string
	force_with_lease bool
	target           ?string
	remote           ?string
	force            bool
	set_upstream     bool
	no_verify        bool
}

pub struct RemoteOpPushTag implements IClone {
pub mut:
	tag    string
	remote string
}

pub struct RemoteOpDeleteRemoteTag implements IClone {
pub mut:
	tag    string
	remote string
}

pub struct RemoteOpDeleteTagOnRemotes implements IClone {
pub mut:
	deleted DeletedTag
}

pub struct RemoteOpPullFrom implements IClone {
pub mut:
	remote   string
	branches []string
	rebase   ?bool
	options  MergeOptions
}

pub fn (v &RemoteOp) clone() RemoteOp {
	return match v {
		RemoteOpFetch {
			RemoteOp(RemoteOpFetch{ background: v.background, report: v.report, skip_remotes: v.skip_remotes.clone() })
		}
		RemoteOpFetchRemote {
			RemoteOp(RemoteOpFetchRemote{ remote: v.remote.clone(), report: v.report })
		}
		RemoteOpFetchPushTarget {
			RemoteOp(RemoteOpFetchPushTarget{ selection: v.selection.clone() })
		}
		RemoteOpUnshallow { RemoteOp(RemoteOpUnshallow{}) }
		RemoteOpPull {
			RemoteOp(RemoteOpPull{
				rebase:          v.rebase
				expected_branch: if value := v.expected_branch {
					?string(value.clone())
				} else {
					?string(none)
				}
			})
		}
		RemoteOpUpdateProjectBranch { RemoteOp(RemoteOpUpdateProjectBranch{ rebase: v.rebase }) }
		RemoteOpUpdateSubmodule { RemoteOp(RemoteOpUpdateSubmodule{ parent: v.parent.clone() }) }
		RemoteOpPullLfs { RemoteOp(RemoteOpPullLfs{}) }
		RemoteOpInitSubmodules { RemoteOp(RemoteOpInitSubmodules{}) }
		RemoteOpSyncSubmodules { RemoteOp(RemoteOpSyncSubmodules{}) }
		RemoteOpResetToUpstream { RemoteOp(RemoteOpResetToUpstream{}) }
		RemoteOpPush {
			RemoteOp(RemoteOpPush{ force_with_lease: v.force_with_lease, set_upstream: v.set_upstream, tags: v.tags, force: v.force, no_verify: v.no_verify })
		}
		RemoteOpPushSelected {
			RemoteOp(RemoteOpPushSelected{
				selection:        v.selection.clone()
				force_with_lease: v.force_with_lease
				set_upstream:     v.set_upstream
				tags:             v.tags
				no_verify:        v.no_verify
				inspected:        if value := v.inspected {
					?PushInspection(value.clone())
				} else {
					?PushInspection(none)
				}
			})
		}
		RemoteOpForcePushRejected {
			RemoteOp(RemoteOpForcePushRejected{ divergence: v.divergence.clone(), tags: v.tags, no_verify: v.no_verify })
		}
		RemoteOpDeleteBranch { RemoteOp(RemoteOpDeleteBranch{ branch: v.branch.clone() }) }
		RemoteOpPushBranch {
			RemoteOp(RemoteOpPushBranch{
				branch:           v.branch.clone()
				revision:         if value := v.revision {
					?string(value.clone())
				} else {
					?string(none)
				}
				force_with_lease: v.force_with_lease
				target:           if value := v.target {
					?string(value.clone())
				} else {
					?string(none)
				}
				remote:           if value := v.remote {
					?string(value.clone())
				} else {
					?string(none)
				}
				force:            v.force
				set_upstream:     v.set_upstream
				no_verify:        v.no_verify
			})
		}
		RemoteOpPushTag {
			RemoteOp(RemoteOpPushTag{ tag: v.tag.clone(), remote: v.remote.clone() })
		}
		RemoteOpDeleteRemoteTag {
			RemoteOp(RemoteOpDeleteRemoteTag{ tag: v.tag.clone(), remote: v.remote.clone() })
		}
		RemoteOpDeleteTagOnRemotes {
			RemoteOp(RemoteOpDeleteTagOnRemotes{ deleted: v.deleted.clone() })
		}
		RemoteOpPullFrom {
			RemoteOp(RemoteOpPullFrom{ remote: v.remote.clone(), branches: v.branches.clone(), rebase: v.rebase, options: v.options.clone() })
		}
	}
}

// crates/ide-host/src/ops/vcs/commands.rs:314
pub type RemoteOpReport = RemoteOpReportPush | RemoteOpReportFetch

pub struct RemoteOpReportPush implements IClone {
pub mut:
	value PushReport
}

pub struct RemoteOpReportFetch implements IClone {
pub mut:
	value FetchReport
}

pub fn (v &RemoteOpReport) clone() RemoteOpReport {
	return match v {
		RemoteOpReportPush { RemoteOpReport(RemoteOpReportPush{ value: v.value.clone() }) }
		RemoteOpReportFetch { RemoteOpReport(RemoteOpReportFetch{ value: v.value.clone() }) }
	}
}

// crates/ide-vcs/src/compare.rs:29
pub struct RepositoryComparison implements IClone {
pub mut:
	root             string
	revision         ?string
	files            []WorkingTreeChange
	error            ?string
	missing_revision bool
}

// crates/ide-vcs/src/lib.rs:663
pub enum ResetMode {
	soft
	mixed
	hard
	keep
}

// crates/ide-vcs/src/lib.rs:539
pub struct RevisionChange implements IClone {
pub mut:
	path     string
	kind     ChangeKind
	old_path ?string
	before   ?string
	after    ?string
	link     ?LinkTarget
}

// crates/ide-vcs/src/lib.rs:835
pub struct RewrittenCommit implements IClone {
pub mut:
	head   HeadChange
	commit string
}

// crates/ide-vcs/src/shelf.rs:736
pub struct ShelfDiffFile implements IClone {
pub mut:
	path   string
	patch  string
	before ?string
	after  ?string
}

// crates/ide-vcs/src/lib.rs:673
pub struct ShelvedChangeList implements IClone {
pub mut:
	id      string
	name    string
	time_ms f64
	branch  ?string
	repo    ?string
	files   []ChangedFile
}

// crates/ide-vcs/src/signing.rs:36
pub struct SshSigningKey implements IClone {
pub mut:
	key      string
	comment  ?string
	in_agent bool
}

// crates/ide-vcs/src/staged_text.rs:19
pub struct StagedText implements IClone {
pub mut:
	text    string
	version string
}

// crates/ide-vcs/src/staged_text.rs:26
pub struct StagedTextEdit implements IClone {
pub mut:
	path    string
	version string
	text    string
}

// crates/ide-vcs/src/staged_text.rs:34
pub struct StagingLineHunk implements IClone {
pub mut:
	kind        HunkKind
	start       u32
	lines       u32
	head_start  u32
	head_lines  u32
	head_text   string
	index_start u32
	index_lines u32
	index_text  string
	staged      bool
	unstaged    bool
}

// crates/ide-vcs/src/staged_text.rs:50
pub struct StagingLineHunks implements IClone {
pub mut:
	index_version string
	hunks         []StagingLineHunk
}

// crates/ide-vcs/src/lib.rs:49
pub struct StagingPatchEntry implements IClone {
pub mut:
	path         string
	renamed_from ?string
	side         StagingPatchSide
}

// crates/ide-vcs/src/lib.rs:41
pub enum StagingPatchSide {
	staged
	unstaged
	both
}

// crates/ide-vcs/src/lib.rs:557
pub struct Stash implements IClone {
pub mut:
	index     u32
	message   string
	time_ms   f64
	id        string
	base      ?string
	untracked ?string
}

// crates/ide-vcs/src/lib.rs:579
pub type StashApplyOutcome = StashApplyOutcomeDone | StashApplyOutcomeConflicts

pub struct StashApplyOutcomeDone implements IClone {
}

pub struct StashApplyOutcomeConflicts implements IClone {
pub mut:
	repository string
}

pub fn (v &StashApplyOutcome) clone() StashApplyOutcome {
	return match v {
		StashApplyOutcomeDone { StashApplyOutcome(StashApplyOutcomeDone{}) }
		StashApplyOutcomeConflicts {
			StashApplyOutcome(StashApplyOutcomeConflicts{ repository: v.repository.clone() })
		}
	}
}

// crates/ide-vcs/src/lib.rs:585
pub struct StashApplyResult implements IClone {
pub mut:
	index   u32
	outcome StashApplyOutcome
}

// crates/ide-vcs/src/submodules.rs:11
pub enum SubmoduleRollbackSource {
	head
	index
}

// crates/ide-host/src/ops/vcs/commands.rs:43
pub struct Target implements IClone {
pub mut:
	repo     string
	revision string
	path     string
}

// crates/ide-vcs/src/lib.rs:87
pub struct TrackedTip implements IClone {
pub mut:
	tracking UpstreamTracking
	commit   string
}

// crates/ide-vcs/src/incoming.rs:13
pub struct UnfetchedBranch implements IClone {
pub mut:
	branch            string
	tracked_tip       TrackedTip
	advertised_commit string
}

// crates/ide-vcs/src/lib.rs:81
pub struct UpstreamTracking implements IClone {
pub mut:
	remote string
	branch string
}

// crates/ide-host/src/ops/vcs/commands.rs:160
pub struct VcsRoot implements IClone {
pub mut:
	root                     string
	branch_root              string
	operation                ?string
	interactive_rebase       bool
	head                     ?string
	head_commit              ?string
	shallow                  bool
	lfs                      bool
	uninitialized_submodules []string
	has_remotes              ?bool
	resolved_conflicts       []string
}

// crates/ide-vcs/src/compare.rs:19
pub struct WorkingTreeChange implements IClone {
pub mut:
	path     string
	kind     ChangeKind
	old_path ?string
	added    u32
	removed  u32
}

// crates/ide-vcs/src/manage.rs:65
pub struct Worktree implements IClone {
pub mut:
	path      string
	head      ?string
	branch    ?string
	main      bool
	locked    bool
	prunable  bool
	submodule bool
}

// crates/ide-host/src/ops/vcs/commands.rs:2589
pub struct WorktreeCreation implements IClone {
pub mut:
	copy_warning  ?string
	setup_warning ?string
}

// crates/ide-host/src/ops/vcs/commands.rs:2538
pub struct WorktreeInclude implements IClone {
pub mut:
	path   string
	exists bool
}

// crates/ide-host/src/ops/vcs/commands.rs:2582
pub struct WorktreeSetup implements IClone {
pub mut:
	script  string
	request u64
}

pub struct LineRange implements IClone {
pub mut:
	start u32
	end   u32
}

pub struct RepoFiles implements IClone {
pub mut:
	root  string
	files []string
}
