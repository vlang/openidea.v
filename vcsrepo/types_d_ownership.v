// Native DTO layouts for rank 19; copied from the audited host dependency records.
module vcsrepo

pub struct AmendTarget implements IClone {
pub mut:
	commit             string
	head               HistoryTip
	protected_branches []string
}

pub struct ApplyOutcome implements IClone {
pub mut:
	applied   []string
	conflicts []string
}

pub struct BlameLine implements IClone {
pub mut:
	commit      string
	author      string
	time_ms     f64
	summary     string
	origin_path ?string
}

pub struct BlockHistory implements IClone {
pub mut:
	head_lines ?LineRange
	head       ?string
	revisions  []BlockRevision
}

pub struct BlockHistoryAnchor implements IClone {
pub mut:
	commit string
	lines  LineRange
}

pub struct BlockHistorySummary implements IClone {
pub mut:
	anchor ?BlockHistoryAnchor
	head   ?string
	diffs  []BlockRevision
	rest   []BlockRevisionSummary
}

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

pub struct BlockRevisionSpot implements IClone {
pub mut:
	id     string
	ranges ?[]BlockSpotRange
}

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

pub struct BlockSpotRange implements IClone {
pub mut:
	path  string
	start u32
	end   u32
}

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

pub struct BranchCreation implements IClone {
pub mut:
	tip          string
	previous_tip ?string
}

pub struct BranchCreationOutcome implements IClone {
pub mut:
	checkout CheckoutOutcome
	created  ?BranchCreation
}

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

pub struct BranchRebasePlan implements IClone {
pub mut:
	head   HistoryTip
	target string
	onto   string
}

pub struct BranchUpdate implements IClone {
pub mut:
	branch   string
	status   BranchUpdateStatus
	message  ?string
	worktree ?string
}

pub enum BranchUpdateStatus {
	updated
	up_to_date
	not_fast_forward
	no_upstream
	failed
}

pub enum ChangeKind {
	added
	modified
	deleted
	renamed
	untracked
	ignored
	conflicted
}

pub struct ChangedFile implements IClone {
pub mut:
	path     string
	kind     ChangeKind
	old_path ?string
	link     ?LinkTarget
}

pub struct Changelist implements IClone {
pub mut:
	id             string
	name           string
	comment        string
	applied_commit ?CommitApplySource
}

pub struct ChangelistState implements IClone {
pub mut:
	lists  []Changelist
	active string
	files  map[string]string
}

pub enum CheckoutMode {
	normal
	smart
	force
}

pub struct CheckoutOptions implements IClone {
pub mut:
	mode                   CheckoutMode
	diverged               ?DivergedLocal
	ignore_other_worktrees bool
}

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

pub struct CheckoutRebasePlan implements IClone {
pub mut:
	base       HistoryTip
	branch     string
	branch_tip ?string
	remote     ?CheckoutRebaseRemote
}

pub struct CheckoutRebaseRemote implements IClone {
pub mut:
	name               string
	commit             string
	drop_local_commits bool
}

pub struct CherryPickOptions implements IClone {
pub mut:
	record_origin     bool
	record_origin_for []string
	empty_action      EmptyCherryPickAction
}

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

pub enum CommitApplyKind {
	cherry_pick
	revert
}

pub struct CommitApplySource implements IClone {
pub mut:
	kind        CommitApplyKind
	repo        string
	commit      string
	base        string
	author      ?string
	author_date ?string
}

pub struct CommitOptions implements IClone {
pub mut:
	amend        bool
	amend_target ?AmendTarget
	sign_off     bool
	author       ?string
	author_date  ?string
	run_hooks    bool
	partial      []PartialCommitFile
	stage        []string
	exclude      []string
}

pub enum ConflictSide {
	ours
	theirs
}

pub struct DeletedBranch implements IClone {
pub mut:
	name            string
	tip             string
	upstream        ?string
	remote_upstream ?UpstreamTracking
	unmerged_base   ?string
	unmerged        bool
}

pub struct DeletedTag implements IClone {
pub mut:
	name   string
	target string
}

pub enum DivergedLocal {
	rebase
	reset
}

pub enum EmptyCherryPickAction {
	skip
	create_empty
}

pub enum FetchTagsMode {
	auto
	sync
	always
	never
}

pub struct FileLineStats implements IClone {
pub mut:
	path     string
	old_path ?string
	added    u32
	removed  u32
}

pub enum GitAnnotateMovement {
	none_
	within_file
	across_files
}

pub struct GitAnnotateSettings implements IClone {
pub mut:
	ignore_whitespace bool
	movement          GitAnnotateMovement
}

pub struct HeadChange implements IClone {
pub mut:
	before string
	after  string
}

pub struct HistoryTip implements IClone {
pub mut:
	branch ?string
	commit string
}

pub enum HunkKind {
	added
	modified
	deleted
}

pub struct HunkRange implements IClone {
pub mut:
	start     u32
	lines     u32
	old_start u32
	old_lines u32
}

pub struct LargeCommitFile implements IClone {
pub mut:
	path string
	size u64
}

pub struct LineHunk implements IClone {
pub mut:
	kind      HunkKind
	start     u32
	lines     u32
	old_start u32
	old_lines u32
	old_text  string
}

pub enum LinkTarget {
	dir
	file
	unresolved
}

pub struct LogDetails implements IClone {
pub mut:
	message             string
	containing_branches []string
	signature           string
	signer              string
	key                 string
	fingerprint         string
}

pub enum LogOrder {
	topo
	date
	standard
}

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

pub struct MergeSides implements IClone {
pub mut:
	operation    ?string
	reversed     bool
	branch       ?string
	commit       ?string
	other_branch ?string
}

pub struct MergeVersions implements IClone {
pub mut:
	binary bool
	base   ?string
	ours   ?string
	theirs ?string
	sides  MergeSides
	merged ?string
}

pub struct OutgoingCommits implements IClone {
pub mut:
	remote    string
	branch    string
	reference string
	count     u32
}

pub struct PartialCommitFile implements IClone {
pub mut:
	path       string
	hunks      []HunkRange
	line_hunks []PartialCommitHunk
	prepared   ?PreparedPartialCommit
}

pub struct PartialCommitHunk implements IClone {
pub mut:
	range     HunkRange
	old_text  string
	new_text  string
	deletions []u32
	additions []u32
}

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

pub struct PatchFileDiff implements IClone {
pub mut:
	path     string
	old_path ?string
	content  PatchDiffContent
}

pub struct PendingChange implements IClone {
pub mut:
	path      string
	old_path  ?string
	status    string
	diff      ?string
	truncated bool
}

pub struct PreparedPartialCommit implements IClone {
pub mut:
	before string
	text   string
}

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

pub struct PushDivergence implements IClone {
pub mut:
	source         string
	remote         string
	target         string
	local_tip      string
	remote_tip     string
	remote_commits u32
}

pub struct PushInspection implements IClone {
pub mut:
	state          PushTargetState
	local_tip      string
	remote_tip     ?string
	remote_commits u32
	remote_checked bool
}

pub struct PushOptions implements IClone {
pub mut:
	force_with_lease bool
	force            bool
	set_upstream     bool
	tags             ?PushTags
	no_verify        bool
}

pub struct PushRefResult implements IClone {
pub mut:
	reference string
	status    PushRefStatus
	commits   ?u32
}

pub enum PushRefStatus {
	fast_forward
	forced
	created
	up_to_date
	deleted
}

pub struct PushReport implements IClone {
pub mut:
	remote ?string
	refs   []PushRefResult
}

pub struct PushSelection implements IClone {
pub mut:
	branch      ?string
	revision    ?string
	remote      string
	target      string
	special_ref bool
}

pub enum PushTags {
	all
	current_branch
}

pub enum PushTargetState {
	ready
	diverged
	fetch_required
}

pub enum RebaseAction {
	pick
	reword
	edit
	squash
	fixup
	drop
}

pub struct RebaseEntry implements IClone {
pub mut:
	commit  string
	action  RebaseAction
	message ?string
}

pub struct RebaseState implements IClone {
pub mut:
	original HistoryTip
	onto     string
}

pub enum ResetMode {
	soft
	mixed
	hard
	keep
}

pub struct RevisionChange implements IClone {
pub mut:
	path     string
	kind     ChangeKind
	old_path ?string
	before   ?string
	after    ?string
	link     ?LinkTarget
}

pub struct RewrittenCommit implements IClone {
pub mut:
	head   HeadChange
	commit string
}

pub struct ShelvedChangeList implements IClone {
pub mut:
	id      string
	name    string
	time_ms f64
	branch  ?string
	repo    ?string
	files   []ChangedFile
}

pub struct StagingPatchEntry implements IClone {
pub mut:
	path         string
	renamed_from ?string
	side         StagingPatchSide
}

pub enum StagingPatchSide {
	staged
	unstaged
	both
}

pub struct Stash implements IClone {
pub mut:
	index     u32
	message   string
	time_ms   f64
	id        string
	base      ?string
	untracked ?string
}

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

pub struct StashApplyResult implements IClone {
pub mut:
	index   u32
	outcome StashApplyOutcome
}

pub struct TrackedTip implements IClone {
pub mut:
	tracking UpstreamTracking
	commit   string
}

pub struct UpstreamTracking implements IClone {
pub mut:
	remote string
	branch string
}

pub struct LineRange implements IClone {
pub mut:
	start u32
	end   u32
}
