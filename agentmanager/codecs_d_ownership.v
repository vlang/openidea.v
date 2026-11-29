module agentmanager
import x.json2
pub struct OptionalValue[T] implements IClone {pub mut: value ?T}
// Concrete native wire codecs. Required/default/skip/rename rules follow serde.

fn encode_opt_agent_command_read_only_reason(value &?AgentCommandReadOnlyReason) json2.Any {if v:=*value {return encode_agent_command_read_only_reason(&v)};return j_null()}
fn decode_opt_agent_command_read_only_reason(value &json2.Any) !OptionalValue[AgentCommandReadOnlyReason] {if value is json2.Null {return OptionalValue[AgentCommandReadOnlyReason]{}};v:=decode_agent_command_read_only_reason(value) or {return err};return OptionalValue[AgentCommandReadOnlyReason]{value:v}}

fn encode_opt_agent_config_choice(value &?AgentConfigChoice) json2.Any {if v:=*value {return encode_agent_config_choice(&v)};return j_null()}
fn decode_opt_agent_config_choice(value &json2.Any) !OptionalValue[AgentConfigChoice] {if value is json2.Null {return OptionalValue[AgentConfigChoice]{}};v:=decode_agent_config_choice(value) or {return err};return OptionalValue[AgentConfigChoice]{value:v}}

fn encode_opt_agent_config_value(value &?AgentConfigValue) json2.Any {if v:=*value {return encode_agent_config_value(&v)};return j_null()}
fn decode_opt_agent_config_value(value &json2.Any) !OptionalValue[AgentConfigValue] {if value is json2.Null {return OptionalValue[AgentConfigValue]{}};v:=decode_agent_config_value(value) or {return err};return OptionalValue[AgentConfigValue]{value:v}}

fn encode_opt_agent_cost(value &?AgentCost) json2.Any {if v:=*value {return encode_agent_cost(&v)};return j_null()}
fn decode_opt_agent_cost(value &json2.Any) !OptionalValue[AgentCost] {if value is json2.Null {return OptionalValue[AgentCost]{}};v:=decode_agent_cost(value) or {return err};return OptionalValue[AgentCost]{value:v}}

fn encode_opt_agent_form(value &?AgentForm) json2.Any {if v:=*value {return encode_agent_form(&v)};return j_null()}
fn decode_opt_agent_form(value &json2.Any) !OptionalValue[AgentForm] {if value is json2.Null {return OptionalValue[AgentForm]{}};v:=decode_agent_form(value) or {return err};return OptionalValue[AgentForm]{value:v}}

fn encode_opt_agent_interrupted(value &?AgentInterrupted) json2.Any {if v:=*value {return encode_agent_interrupted(&v)};return j_null()}
fn decode_opt_agent_interrupted(value &json2.Any) !OptionalValue[AgentInterrupted] {if value is json2.Null {return OptionalValue[AgentInterrupted]{}};v:=decode_agent_interrupted(value) or {return err};return OptionalValue[AgentInterrupted]{value:v}}

fn encode_opt_agent_memory_overrides(value &?AgentMemoryOverrides) json2.Any {if v:=*value {return encode_agent_memory_overrides(&v)};return j_null()}
fn decode_opt_agent_memory_overrides(value &json2.Any) !OptionalValue[AgentMemoryOverrides] {if value is json2.Null {return OptionalValue[AgentMemoryOverrides]{}};v:=decode_agent_memory_overrides(value) or {return err};return OptionalValue[AgentMemoryOverrides]{value:v}}

fn encode_opt_agent_model_pricing(value &?AgentModelPricing) json2.Any {if v:=*value {return encode_agent_model_pricing(&v)};return j_null()}
fn decode_opt_agent_model_pricing(value &json2.Any) !OptionalValue[AgentModelPricing] {if value is json2.Null {return OptionalValue[AgentModelPricing]{}};v:=decode_agent_model_pricing(value) or {return err};return OptionalValue[AgentModelPricing]{value:v}}

fn encode_opt_agent_retry(value &?AgentRetry) json2.Any {if v:=*value {return encode_agent_retry(&v)};return j_null()}
fn decode_opt_agent_retry(value &json2.Any) !OptionalValue[AgentRetry] {if value is json2.Null {return OptionalValue[AgentRetry]{}};v:=decode_agent_retry(value) or {return err};return OptionalValue[AgentRetry]{value:v}}

fn encode_opt_agent_tokens(value &?AgentTokens) json2.Any {if v:=*value {return encode_agent_tokens(&v)};return j_null()}
fn decode_opt_agent_tokens(value &json2.Any) !OptionalValue[AgentTokens] {if value is json2.Null {return OptionalValue[AgentTokens]{}};v:=decode_agent_tokens(value) or {return err};return OptionalValue[AgentTokens]{value:v}}

fn encode_opt_agent_usage(value &?AgentUsage) json2.Any {if v:=*value {return encode_agent_usage(&v)};return j_null()}
fn decode_opt_agent_usage(value &json2.Any) !OptionalValue[AgentUsage] {if value is json2.Null {return OptionalValue[AgentUsage]{}};v:=decode_agent_usage(value) or {return err};return OptionalValue[AgentUsage]{value:v}}

fn encode_opt_auto_memory_mode(value &?AutoMemoryMode) json2.Any {if v:=*value {return encode_auto_memory_mode(&v)};return j_null()}
fn decode_opt_auto_memory_mode(value &json2.Any) !OptionalValue[AutoMemoryMode] {if value is json2.Null {return OptionalValue[AutoMemoryMode]{}};v:=decode_auto_memory_mode(value) or {return err};return OptionalValue[AutoMemoryMode]{value:v}}

fn encode_opt_fork_start(value &?ForkStart) json2.Any {if v:=*value {return encode_fork_start(&v)};return j_null()}
fn decode_opt_fork_start(value &json2.Any) !OptionalValue[ForkStart] {if value is json2.Null {return OptionalValue[ForkStart]{}};v:=decode_fork_start(value) or {return err};return OptionalValue[ForkStart]{value:v}}

fn encode_opt_interruption_reason(value &?InterruptionReason) json2.Any {if v:=*value {return encode_interruption_reason(&v)};return j_null()}
fn decode_opt_interruption_reason(value &json2.Any) !OptionalValue[InterruptionReason] {if value is json2.Null {return OptionalValue[InterruptionReason]{}};v:=decode_interruption_reason(value) or {return err};return OptionalValue[InterruptionReason]{value:v}}

fn encode_opt_pending_model(value &?PendingModel) json2.Any {if v:=*value {return encode_pending_model(&v)};return j_null()}
fn decode_opt_pending_model(value &json2.Any) !OptionalValue[PendingModel] {if value is json2.Null {return OptionalValue[PendingModel]{}};v:=decode_pending_model(value) or {return err};return OptionalValue[PendingModel]{value:v}}

fn encode_opt_string_set(value &?StringSet) json2.Any {if v:=*value {return encode_string_set(&v)};return j_null()}
fn decode_opt_string_set(value &json2.Any) !OptionalValue[StringSet] {if value is json2.Null {return OptionalValue[StringSet]{}};v:=decode_string_set(value) or {return err};return OptionalValue[StringSet]{value:v}}

fn encode_opt_turn_start(value &?TurnStart) json2.Any {if v:=*value {return encode_turn_start(&v)};return j_null()}
fn decode_opt_turn_start(value &json2.Any) !OptionalValue[TurnStart] {if value is json2.Null {return OptionalValue[TurnStart]{}};v:=decode_turn_start(value) or {return err};return OptionalValue[TurnStart]{value:v}}

fn encode_opt_array_string(value &?[]string) json2.Any {if v:=*value {return encode_array_string(&v)};return j_null()}
fn decode_opt_array_string(value &json2.Any) !OptionalValue[[]string] {if value is json2.Null {return OptionalValue[[]string]{}};v:=decode_array_string(value) or {return err};return OptionalValue[[]string]{value:v}}

fn encode_opt_bool(value &?bool) json2.Any {if v:=*value {return encode_bool(&v)};return j_null()}
fn decode_opt_bool(value &json2.Any) !OptionalValue[bool] {if value is json2.Null {return OptionalValue[bool]{}};v:=decode_bool(value) or {return err};return OptionalValue[bool]{value:v}}

fn encode_opt_f64(value &?f64) json2.Any {if v:=*value {return encode_f64(&v)};return j_null()}
fn decode_opt_f64(value &json2.Any) !OptionalValue[f64] {if value is json2.Null {return OptionalValue[f64]{}};v:=decode_f64(value) or {return err};return OptionalValue[f64]{value:v}}

fn encode_opt_int(value &?int) json2.Any {if v:=*value {return encode_int(&v)};return j_null()}
fn decode_opt_int(value &json2.Any) !OptionalValue[int] {if value is json2.Null {return OptionalValue[int]{}};v:=decode_int(value) or {return err};return OptionalValue[int]{value:v}}

fn encode_opt_string(value &?string) json2.Any {if v:=*value {return encode_string(&v)};return j_null()}
fn decode_opt_string(value &json2.Any) !OptionalValue[string] {if value is json2.Null {return OptionalValue[string]{}};v:=decode_string(value) or {return err};return OptionalValue[string]{value:v}}

fn encode_opt_u32(value &?u32) json2.Any {if v:=*value {return encode_u32(&v)};return j_null()}
fn decode_opt_u32(value &json2.Any) !OptionalValue[u32] {if value is json2.Null {return OptionalValue[u32]{}};v:=decode_u32(value) or {return err};return OptionalValue[u32]{value:v}}

fn encode_acp_import_outcome(value &AcpImportOutcome) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"saved",encode_bool(&value.saved))
j_insert(mut out,"reason",encode_string(&value.reason))
return json2.Any(out)}
fn decode_acp_import_outcome(value &json2.Any) !AcpImportOutcome {mut out:=AcpImportOutcome{};if value !is map[string]json2.Any {return error("expected AcpImportOutcome object")}
raw_name:=j_get(value,"name") or {return error("missing AcpImportOutcome.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_id:=j_get(value,"id") or {return error("missing AcpImportOutcome.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_saved:=j_get(value,"saved") or {return error("missing AcpImportOutcome.saved")}
value_saved:=decode_bool(&raw_saved) or {return err}
out.saved=value_saved
if raw_reason:=j_get(value,"reason") {
value_reason:=decode_string(&raw_reason) or {return err}
out.reason=value_reason
}
return out}

fn encode_agent_accept_outcome(value &AgentAcceptOutcome) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"accepted",encode_array_string(&value.accepted))
j_insert(mut out,"skipped",encode_array_agent_accept_skipped(&value.skipped))
return json2.Any(out)}
fn decode_agent_accept_outcome(value &json2.Any) !AgentAcceptOutcome {mut out:=AgentAcceptOutcome{};if value !is map[string]json2.Any {return error("expected AgentAcceptOutcome object")}
raw_accepted:=j_get(value,"accepted") or {return error("missing AgentAcceptOutcome.accepted")}
value_accepted:=decode_array_string(&raw_accepted) or {return err}
out.accepted=value_accepted
raw_skipped:=j_get(value,"skipped") or {return error("missing AgentAcceptOutcome.skipped")}
value_skipped:=decode_array_agent_accept_skipped(&raw_skipped) or {return err}
out.skipped=value_skipped
return out}

fn encode_agent_accept_skipped(value &AgentAcceptSkipped) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"path",encode_string(&value.path))
j_insert(mut out,"reason",encode_string(&value.reason))
return json2.Any(out)}
fn decode_agent_accept_skipped(value &json2.Any) !AgentAcceptSkipped {mut out:=AgentAcceptSkipped{};if value !is map[string]json2.Any {return error("expected AgentAcceptSkipped object")}
raw_path:=j_get(value,"path") or {return error("missing AgentAcceptSkipped.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
raw_reason:=j_get(value,"reason") or {return error("missing AgentAcceptSkipped.reason")}
value_reason:=decode_string(&raw_reason) or {return err}
out.reason=value_reason
return out}

fn encode_agent_attention_reason(value &AgentAttentionReason) json2.Any {return json2.Any(match *value {.finished {"finished"}.input {"input"}.failed {"failed"}})}
fn decode_agent_attention_reason(value &json2.Any) !AgentAttentionReason {s:=j_string(value) or {return error("expected AgentAttentionReason")};return match s {"finished" {.finished}"input" {.input}"failed" {.failed}else{return error("unknown AgentAttentionReason: ${s}")}}}

fn encode_agent_auto_memory_status(value &AgentAutoMemoryStatus) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"provider",encode_string(&value.provider))
j_insert(mut out,"label",encode_string(&value.label))
j_insert(mut out,"mode",encode_auto_memory_mode(&value.mode))
j_insert(mut out,"origin",encode_agent_memory_origin(&value.origin))
j_insert(mut out,"noteCount",encode_u32(&value.note_count))
j_insert(mut out,"rolloutCount",encode_u32(&value.rollout_count))
j_insert(mut out,"approxTokens",encode_u32(&value.approx_tokens))
if item:=value.storage_path {j_insert(mut out,"storagePath",encode_string(&item))}
j_insert(mut out,"supportsAutoControl",encode_bool(&value.supports_auto_control))
j_insert(mut out,"supportsFileExclusion",encode_bool(&value.supports_file_exclusion))
j_insert(mut out,"supportsReset",encode_bool(&value.supports_reset))
return json2.Any(out)}
fn decode_agent_auto_memory_status(value &json2.Any) !AgentAutoMemoryStatus {mut out:=AgentAutoMemoryStatus{};if value !is map[string]json2.Any {return error("expected AgentAutoMemoryStatus object")}
raw_provider:=j_get(value,"provider") or {return error("missing AgentAutoMemoryStatus.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
raw_label:=j_get(value,"label") or {return error("missing AgentAutoMemoryStatus.label")}
value_label:=decode_string(&raw_label) or {return err}
out.label=value_label
raw_mode:=j_get(value,"mode") or {return error("missing AgentAutoMemoryStatus.mode")}
value_mode:=decode_auto_memory_mode(&raw_mode) or {return err}
out.mode=value_mode
raw_origin:=j_get(value,"origin") or {return error("missing AgentAutoMemoryStatus.origin")}
value_origin:=decode_agent_memory_origin(&raw_origin) or {return err}
out.origin=value_origin
raw_note_count:=j_get(value,"noteCount") or {return error("missing AgentAutoMemoryStatus.noteCount")}
value_note_count:=decode_u32(&raw_note_count) or {return err}
out.note_count=value_note_count
raw_rollout_count:=j_get(value,"rolloutCount") or {return error("missing AgentAutoMemoryStatus.rolloutCount")}
value_rollout_count:=decode_u32(&raw_rollout_count) or {return err}
out.rollout_count=value_rollout_count
raw_approx_tokens:=j_get(value,"approxTokens") or {return error("missing AgentAutoMemoryStatus.approxTokens")}
value_approx_tokens:=decode_u32(&raw_approx_tokens) or {return err}
out.approx_tokens=value_approx_tokens
if raw_storage_path:=j_get(value,"storagePath") {
value_storage_path:=decode_opt_string(&raw_storage_path) or {return err}
out.storage_path=value_storage_path.value
}
raw_supports_auto_control:=j_get(value,"supportsAutoControl") or {return error("missing AgentAutoMemoryStatus.supportsAutoControl")}
value_supports_auto_control:=decode_bool(&raw_supports_auto_control) or {return err}
out.supports_auto_control=value_supports_auto_control
raw_supports_file_exclusion:=j_get(value,"supportsFileExclusion") or {return error("missing AgentAutoMemoryStatus.supportsFileExclusion")}
value_supports_file_exclusion:=decode_bool(&raw_supports_file_exclusion) or {return err}
out.supports_file_exclusion=value_supports_file_exclusion
raw_supports_reset:=j_get(value,"supportsReset") or {return error("missing AgentAutoMemoryStatus.supportsReset")}
value_supports_reset:=decode_bool(&raw_supports_reset) or {return err}
out.supports_reset=value_supports_reset
return out}

fn encode_agent_background_task(value &AgentBackgroundTask) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"kind",encode_string(&value.kind))
j_insert(mut out,"description",encode_string(&value.description))
j_insert(mut out,"startedMs",encode_f64(&value.started_ms))
return json2.Any(out)}
fn decode_agent_background_task(value &json2.Any) !AgentBackgroundTask {mut out:=AgentBackgroundTask{};if value !is map[string]json2.Any {return error("expected AgentBackgroundTask object")}
raw_id:=j_get(value,"id") or {return error("missing AgentBackgroundTask.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_kind:=j_get(value,"kind") or {return error("missing AgentBackgroundTask.kind")}
value_kind:=decode_string(&raw_kind) or {return err}
out.kind=value_kind
raw_description:=j_get(value,"description") or {return error("missing AgentBackgroundTask.description")}
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
raw_started_ms:=j_get(value,"startedMs") or {return error("missing AgentBackgroundTask.startedMs")}
value_started_ms:=decode_f64(&raw_started_ms) or {return err}
out.started_ms=value_started_ms
return out}

fn encode_agent_capabilities(value &AgentCapabilities) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"images",encode_bool(&value.images))
j_insert(mut out,"fork",encode_bool(&value.fork))
j_insert(mut out,"rollback",encode_bool(&value.rollback))
j_insert(mut out,"steer",encode_bool(&value.steer))
j_insert(mut out,"backgroundTasks",encode_bool(&value.background_tasks))
j_insert(mut out,"contextUsage",encode_bool(&value.context_usage))
return json2.Any(out)}
fn decode_agent_capabilities(value &json2.Any) !AgentCapabilities {mut out:=AgentCapabilities{};if value !is map[string]json2.Any {return error("expected AgentCapabilities object")}
if raw_images:=j_get(value,"images") {
value_images:=decode_bool(&raw_images) or {return err}
out.images=value_images
}
if raw_fork:=j_get(value,"fork") {
value_fork:=decode_bool(&raw_fork) or {return err}
out.fork=value_fork
}
if raw_rollback:=j_get(value,"rollback") {
value_rollback:=decode_bool(&raw_rollback) or {return err}
out.rollback=value_rollback
}
if raw_steer:=j_get(value,"steer") {
value_steer:=decode_bool(&raw_steer) or {return err}
out.steer=value_steer
}
if raw_background_tasks:=j_get(value,"backgroundTasks") {
value_background_tasks:=decode_bool(&raw_background_tasks) or {return err}
out.background_tasks=value_background_tasks
}
if raw_context_usage:=j_get(value,"contextUsage") {
value_context_usage:=decode_bool(&raw_context_usage) or {return err}
out.context_usage=value_context_usage
}
return out}

fn encode_agent_change(value &AgentChange) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"path",encode_string(&value.path))
j_insert(mut out,"relPath",encode_string(&value.rel_path))
j_insert(mut out,"kind",encode_change_kind(&value.kind))
j_insert(mut out,"added",encode_u32(&value.added))
j_insert(mut out,"removed",encode_u32(&value.removed))
if item:=value.old_path {j_insert(mut out,"oldPath",encode_string(&item))}else{j_insert(mut out,"oldPath",j_null())}
if item:=value.repo {j_insert(mut out,"repo",encode_string(&item))}else{j_insert(mut out,"repo",j_null())}
return json2.Any(out)}
fn decode_agent_change(value &json2.Any) !AgentChange {mut out:=AgentChange{};if value !is map[string]json2.Any {return error("expected AgentChange object")}
raw_path:=j_get(value,"path") or {return error("missing AgentChange.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
raw_rel_path:=j_get(value,"relPath") or {return error("missing AgentChange.relPath")}
value_rel_path:=decode_string(&raw_rel_path) or {return err}
out.rel_path=value_rel_path
raw_kind:=j_get(value,"kind") or {return error("missing AgentChange.kind")}
value_kind:=decode_change_kind(&raw_kind) or {return err}
out.kind=value_kind
raw_added:=j_get(value,"added") or {return error("missing AgentChange.added")}
value_added:=decode_u32(&raw_added) or {return err}
out.added=value_added
raw_removed:=j_get(value,"removed") or {return error("missing AgentChange.removed")}
value_removed:=decode_u32(&raw_removed) or {return err}
out.removed=value_removed
if raw_old_path:=j_get(value,"oldPath") {
value_old_path:=decode_opt_string(&raw_old_path) or {return err}
out.old_path=value_old_path.value
}
if raw_repo:=j_get(value,"repo") {
value_repo:=decode_opt_string(&raw_repo) or {return err}
out.repo=value_repo.value
}
return out}

fn encode_agent_changes(value &AgentChanges) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"uncommitted",encode_array_agent_change(&value.uncommitted))
j_insert(mut out,"commits",encode_array_agent_commit(&value.commits))
return json2.Any(out)}
fn decode_agent_changes(value &json2.Any) !AgentChanges {mut out:=AgentChanges{};if value !is map[string]json2.Any {return error("expected AgentChanges object")}
raw_uncommitted:=j_get(value,"uncommitted") or {return error("missing AgentChanges.uncommitted")}
value_uncommitted:=decode_array_agent_change(&raw_uncommitted) or {return err}
out.uncommitted=value_uncommitted
raw_commits:=j_get(value,"commits") or {return error("missing AgentChanges.commits")}
value_commits:=decode_array_agent_commit(&raw_commits) or {return err}
out.commits=value_commits
return out}

fn encode_agent_changes_view(value &AgentChangesView) json2.Any {return json2.Any(match *value {.since_start {"sinceStart"}.group {"group"}.last_turn {"lastTurn"}})}
fn decode_agent_changes_view(value &json2.Any) !AgentChangesView {s:=j_string(value) or {return error("expected AgentChangesView")};return match s {"sinceStart" {.since_start}"group" {.group}"lastTurn" {.last_turn}else{return error("unknown AgentChangesView: ${s}")}}}

fn encode_agent_command(value &AgentCommand) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"description",encode_string(&value.description))
if item:=value.hint {j_insert(mut out,"hint",encode_string(&item))}else{j_insert(mut out,"hint",j_null())}
j_insert(mut out,"source",encode_agent_command_source(&value.source))
j_insert(mut out,"choices",encode_array_agent_command_choice(&value.choices))
return json2.Any(out)}
fn decode_agent_command(value &json2.Any) !AgentCommand {mut out:=AgentCommand{};if value !is map[string]json2.Any {return error("expected AgentCommand object")}
raw_name:=j_get(value,"name") or {return error("missing AgentCommand.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_description:=j_get(value,"description") or {return error("missing AgentCommand.description")}
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
if raw_hint:=j_get(value,"hint") {
value_hint:=decode_opt_string(&raw_hint) or {return err}
out.hint=value_hint.value
}
if raw_source:=j_get(value,"source") {
value_source:=decode_agent_command_source(&raw_source) or {return err}
out.source=value_source
}
if raw_choices:=j_get(value,"choices") {
value_choices:=decode_array_agent_command_choice(&raw_choices) or {return err}
out.choices=value_choices
}
return out}

fn encode_agent_command_choice(value &AgentCommandChoice) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"description",encode_string(&value.description))
return json2.Any(out)}
fn decode_agent_command_choice(value &json2.Any) !AgentCommandChoice {mut out:=AgentCommandChoice{};if value !is map[string]json2.Any {return error("expected AgentCommandChoice object")}
raw_name:=j_get(value,"name") or {return error("missing AgentCommandChoice.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
if raw_description:=j_get(value,"description") {
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
}
return out}

fn encode_agent_command_read_only_reason(value &AgentCommandReadOnlyReason) json2.Any {return json2.Any(match *value {.package_runner {"packageRunner"}.registry {"registry"}.custom_agent {"customAgent"}})}
fn decode_agent_command_read_only_reason(value &json2.Any) !AgentCommandReadOnlyReason {s:=j_string(value) or {return error("expected AgentCommandReadOnlyReason")};return match s {"packageRunner" {.package_runner}"registry" {.registry}"customAgent" {.custom_agent}else{return error("unknown AgentCommandReadOnlyReason: ${s}")}}}

fn encode_agent_command_source(value &AgentCommandSource) json2.Any {return json2.Any(match *value {.command {"command"}.skill {"skill"}})}
fn decode_agent_command_source(value &json2.Any) !AgentCommandSource {s:=j_string(value) or {return error("expected AgentCommandSource")};return match s {"command" {.command}"skill" {.skill}else{return error("unknown AgentCommandSource: ${s}")}}}

fn encode_agent_commit(value &AgentCommit) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"shortId",encode_string(&value.short_id))
j_insert(mut out,"summary",encode_string(&value.summary))
j_insert(mut out,"message",encode_string(&value.message))
j_insert(mut out,"timeMs",encode_f64(&value.time_ms))
if item:=value.parent {j_insert(mut out,"parent",encode_string(&item))}else{j_insert(mut out,"parent",j_null())}
j_insert(mut out,"files",encode_array_agent_change(&value.files))
return json2.Any(out)}
fn decode_agent_commit(value &json2.Any) !AgentCommit {mut out:=AgentCommit{};if value !is map[string]json2.Any {return error("expected AgentCommit object")}
raw_id:=j_get(value,"id") or {return error("missing AgentCommit.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_short_id:=j_get(value,"shortId") or {return error("missing AgentCommit.shortId")}
value_short_id:=decode_string(&raw_short_id) or {return err}
out.short_id=value_short_id
raw_summary:=j_get(value,"summary") or {return error("missing AgentCommit.summary")}
value_summary:=decode_string(&raw_summary) or {return err}
out.summary=value_summary
raw_message:=j_get(value,"message") or {return error("missing AgentCommit.message")}
value_message:=decode_string(&raw_message) or {return err}
out.message=value_message
raw_time_ms:=j_get(value,"timeMs") or {return error("missing AgentCommit.timeMs")}
value_time_ms:=decode_f64(&raw_time_ms) or {return err}
out.time_ms=value_time_ms
if raw_parent:=j_get(value,"parent") {
value_parent:=decode_opt_string(&raw_parent) or {return err}
out.parent=value_parent.value
}
raw_files:=j_get(value,"files") or {return error("missing AgentCommit.files")}
value_files:=decode_array_agent_change(&raw_files) or {return err}
out.files=value_files
return out}

fn encode_agent_config_choice(value &AgentConfigChoice) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"value",encode_string(&value.value))
return json2.Any(out)}
fn decode_agent_config_choice(value &json2.Any) !AgentConfigChoice {mut out:=AgentConfigChoice{};if value !is map[string]json2.Any {return error("expected AgentConfigChoice object")}
raw_id:=j_get(value,"id") or {return error("missing AgentConfigChoice.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_value:=j_get(value,"value") or {return error("missing AgentConfigChoice.value")}
value_value:=decode_string(&raw_value) or {return err}
out.value=value_value
return out}

fn encode_agent_config_option(value &AgentConfigOption) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"name",encode_string(&value.name))
if item:=value.description {j_insert(mut out,"description",encode_string(&item))}else{j_insert(mut out,"description",j_null())}
if item:=value.category {j_insert(mut out,"category",encode_string(&item))}else{j_insert(mut out,"category",j_null())}
if item:=value.current {j_insert(mut out,"current",encode_string(&item))}else{j_insert(mut out,"current",j_null())}
if item:=value.default_value {j_insert(mut out,"defaultValue",encode_string(&item))}else{j_insert(mut out,"defaultValue",j_null())}
j_insert(mut out,"values",encode_array_agent_config_value(&value.values))
j_insert(mut out,"via",encode_agent_config_via(&value.via))
return json2.Any(out)}
fn decode_agent_config_option(value &json2.Any) !AgentConfigOption {mut out:=AgentConfigOption{};if value !is map[string]json2.Any {return error("expected AgentConfigOption object")}
raw_id:=j_get(value,"id") or {return error("missing AgentConfigOption.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_name:=j_get(value,"name") or {return error("missing AgentConfigOption.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
if raw_description:=j_get(value,"description") {
value_description:=decode_opt_string(&raw_description) or {return err}
out.description=value_description.value
}
if raw_category:=j_get(value,"category") {
value_category:=decode_opt_string(&raw_category) or {return err}
out.category=value_category.value
}
if raw_current:=j_get(value,"current") {
value_current:=decode_opt_string(&raw_current) or {return err}
out.current=value_current.value
}
if raw_default_value:=j_get(value,"defaultValue") {
value_default_value:=decode_opt_string(&raw_default_value) or {return err}
out.default_value=value_default_value.value
}
raw_values:=j_get(value,"values") or {return error("missing AgentConfigOption.values")}
value_values:=decode_array_agent_config_value(&raw_values) or {return err}
out.values=value_values
raw_via:=j_get(value,"via") or {return error("missing AgentConfigOption.via")}
value_via:=decode_agent_config_via(&raw_via) or {return err}
out.via=value_via
return out}

fn encode_agent_config_value(value &AgentConfigValue) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"value",encode_string(&value.value))
j_insert(mut out,"name",encode_string(&value.name))
if item:=value.description {j_insert(mut out,"description",encode_string(&item))}else{j_insert(mut out,"description",j_null())}
if item:=value.cost_category {j_insert(mut out,"costCategory",encode_string(&item))}else{j_insert(mut out,"costCategory",j_null())}
if item:=value.usage_multiplier {j_insert(mut out,"usageMultiplier",encode_string(&item))}else{j_insert(mut out,"usageMultiplier",j_null())}
if item:=value.pricing {j_insert(mut out,"pricing",encode_agent_model_pricing(&item))}else{j_insert(mut out,"pricing",j_null())}
return json2.Any(out)}
fn decode_agent_config_value(value &json2.Any) !AgentConfigValue {mut out:=AgentConfigValue{};if value !is map[string]json2.Any {return error("expected AgentConfigValue object")}
raw_value:=j_get(value,"value") or {return error("missing AgentConfigValue.value")}
value_value:=decode_string(&raw_value) or {return err}
out.value=value_value
raw_name:=j_get(value,"name") or {return error("missing AgentConfigValue.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
if raw_description:=j_get(value,"description") {
value_description:=decode_opt_string(&raw_description) or {return err}
out.description=value_description.value
}
if raw_cost_category:=j_get(value,"costCategory") {
value_cost_category:=decode_opt_string(&raw_cost_category) or {return err}
out.cost_category=value_cost_category.value
}
if raw_usage_multiplier:=j_get(value,"usageMultiplier") {
value_usage_multiplier:=decode_opt_string(&raw_usage_multiplier) or {return err}
out.usage_multiplier=value_usage_multiplier.value
}
if raw_pricing:=j_get(value,"pricing") {
value_pricing:=decode_opt_agent_model_pricing(&raw_pricing) or {return err}
out.pricing=value_pricing.value
}
return out}

fn encode_agent_config_via(value &AgentConfigVia) json2.Any {return json2.Any(match *value {.option {"option"}.mode {"mode"}.model {"model"}})}
fn decode_agent_config_via(value &json2.Any) !AgentConfigVia {s:=j_string(value) or {return error("expected AgentConfigVia")};return match s {"option" {.option}"mode" {.mode}"model" {.model}else{return error("unknown AgentConfigVia: ${s}")}}}

fn encode_agent_context_category(value &AgentContextCategory) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"tokens",encode_u32(&value.tokens))
if item:=value.kind {j_insert(mut out,"kind",encode_string(&item))}else{j_insert(mut out,"kind",j_null())}
if item:=value.group {j_insert(mut out,"group",encode_string(&item))}else{j_insert(mut out,"group",j_null())}
return json2.Any(out)}
fn decode_agent_context_category(value &json2.Any) !AgentContextCategory {mut out:=AgentContextCategory{};if value !is map[string]json2.Any {return error("expected AgentContextCategory object")}
raw_name:=j_get(value,"name") or {return error("missing AgentContextCategory.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_tokens:=j_get(value,"tokens") or {return error("missing AgentContextCategory.tokens")}
value_tokens:=decode_u32(&raw_tokens) or {return err}
out.tokens=value_tokens
if raw_kind:=j_get(value,"kind") {
value_kind:=decode_opt_string(&raw_kind) or {return err}
out.kind=value_kind.value
}
if raw_group:=j_get(value,"group") {
value_group:=decode_opt_string(&raw_group) or {return err}
out.group=value_group.value
}
return out}

fn encode_agent_context_usage(value &AgentContextUsage) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"categories",encode_array_agent_context_category(&value.categories))
j_insert(mut out,"totalTokens",encode_u32(&value.total_tokens))
j_insert(mut out,"maxTokens",encode_u32(&value.max_tokens))
j_insert(mut out,"model",encode_string(&value.model))
if item:=value.is_auto_compact_enabled {j_insert(mut out,"isAutoCompactEnabled",encode_bool(&item))}else{j_insert(mut out,"isAutoCompactEnabled",j_null())}
if item:=value.auto_compact_threshold {j_insert(mut out,"autoCompactThreshold",encode_u32(&item))}else{j_insert(mut out,"autoCompactThreshold",j_null())}
if item:=value.reserved_tokens {j_insert(mut out,"reservedTokens",encode_u32(&item))}else{j_insert(mut out,"reservedTokens",j_null())}
return json2.Any(out)}
fn decode_agent_context_usage(value &json2.Any) !AgentContextUsage {mut out:=AgentContextUsage{};if value !is map[string]json2.Any {return error("expected AgentContextUsage object")}
raw_categories:=j_get(value,"categories") or {return error("missing AgentContextUsage.categories")}
value_categories:=decode_array_agent_context_category(&raw_categories) or {return err}
out.categories=value_categories
raw_total_tokens:=j_get(value,"totalTokens") or {return error("missing AgentContextUsage.totalTokens")}
value_total_tokens:=decode_u32(&raw_total_tokens) or {return err}
out.total_tokens=value_total_tokens
raw_max_tokens:=j_get(value,"maxTokens") or {return error("missing AgentContextUsage.maxTokens")}
value_max_tokens:=decode_u32(&raw_max_tokens) or {return err}
out.max_tokens=value_max_tokens
raw_model:=j_get(value,"model") or {return error("missing AgentContextUsage.model")}
value_model:=decode_string(&raw_model) or {return err}
out.model=value_model
if raw_is_auto_compact_enabled:=j_get(value,"isAutoCompactEnabled") {
value_is_auto_compact_enabled:=decode_opt_bool(&raw_is_auto_compact_enabled) or {return err}
out.is_auto_compact_enabled=value_is_auto_compact_enabled.value
}
if raw_auto_compact_threshold:=j_get(value,"autoCompactThreshold") {
value_auto_compact_threshold:=decode_opt_u32(&raw_auto_compact_threshold) or {return err}
out.auto_compact_threshold=value_auto_compact_threshold.value
}
if raw_reserved_tokens:=j_get(value,"reservedTokens") {
value_reserved_tokens:=decode_opt_u32(&raw_reserved_tokens) or {return err}
out.reserved_tokens=value_reserved_tokens.value
}
return out}

fn encode_agent_cost(value &AgentCost) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"amount",encode_f64(&value.amount))
j_insert(mut out,"currency",encode_string(&value.currency))
return json2.Any(out)}
fn decode_agent_cost(value &json2.Any) !AgentCost {mut out:=AgentCost{};if value !is map[string]json2.Any {return error("expected AgentCost object")}
raw_amount:=j_get(value,"amount") or {return error("missing AgentCost.amount")}
value_amount:=decode_f64(&raw_amount) or {return err}
out.amount=value_amount
raw_currency:=j_get(value,"currency") or {return error("missing AgentCost.currency")}
value_currency:=decode_string(&raw_currency) or {return err}
out.currency=value_currency
return out}

fn encode_agent_entry(value &AgentEntry) json2.Any {return match value {
AgentEntryUser {mut out:=encode_agent_entry_user(value);j_put(mut out,"type",json2.Any("user"));out}
AgentEntryAgent {mut out:=encode_agent_entry_agent(value);j_put(mut out,"type",json2.Any("agent"));out}
AgentEntryQuestion {mut out:=encode_agent_entry_question(value);j_put(mut out,"type",json2.Any("question"));out}
AgentEntryThought {mut out:=encode_agent_entry_thought(value);j_put(mut out,"type",json2.Any("thought"));out}
AgentEntryTool {mut out:=encode_agent_entry_tool(value);j_put(mut out,"type",json2.Any("tool"));out}
AgentEntryPlan {mut out:=encode_agent_entry_plan(value);j_put(mut out,"type",json2.Any("plan"));out}
AgentEntrySubagent {mut out:=encode_agent_entry_subagent(value);j_put(mut out,"type",json2.Any("subagent"));out}
AgentEntryMessage {mut out:=encode_agent_entry_message(value);j_put(mut out,"type",json2.Any("message"));out}
AgentEntryPermission {mut out:=encode_agent_entry_permission(value);j_put(mut out,"type",json2.Any("permission"));out}
AgentEntryError {mut out:=encode_agent_entry_error(value);j_put(mut out,"type",json2.Any("error"));out}
}}
fn decode_agent_entry(value &json2.Any) !AgentEntry {tag:=j_text(value,"type") or {return error("missing AgentEntry tag")};return match tag {
"user" {result:=decode_agent_entry_user(value) or {return err};AgentEntry(result)}
"agent" {result:=decode_agent_entry_agent(value) or {return err};AgentEntry(result)}
"question" {result:=decode_agent_entry_question(value) or {return err};AgentEntry(result)}
"thought" {result:=decode_agent_entry_thought(value) or {return err};AgentEntry(result)}
"tool" {result:=decode_agent_entry_tool(value) or {return err};AgentEntry(result)}
"plan" {result:=decode_agent_entry_plan(value) or {return err};AgentEntry(result)}
"subagent" {result:=decode_agent_entry_subagent(value) or {return err};AgentEntry(result)}
"message" {result:=decode_agent_entry_message(value) or {return err};AgentEntry(result)}
"permission" {result:=decode_agent_entry_permission(value) or {return err};AgentEntry(result)}
"error" {result:=decode_agent_entry_error(value) or {return err};AgentEntry(result)}
else{return error("unknown AgentEntry tag: ${tag}")}
}}

fn encode_agent_entry_agent(value &AgentEntryAgent) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"text",encode_string(&value.text))
return json2.Any(out)}
fn decode_agent_entry_agent(value &json2.Any) !AgentEntryAgent {mut out:=AgentEntryAgent{};if value !is map[string]json2.Any {return error("expected AgentEntryAgent object")}
raw_text:=j_get(value,"text") or {return error("missing AgentEntryAgent.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
return out}

fn encode_agent_entry_error(value &AgentEntryError) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"message",encode_string(&value.message))
return json2.Any(out)}
fn decode_agent_entry_error(value &json2.Any) !AgentEntryError {mut out:=AgentEntryError{};if value !is map[string]json2.Any {return error("expected AgentEntryError object")}
raw_message:=j_get(value,"message") or {return error("missing AgentEntryError.message")}
value_message:=decode_string(&raw_message) or {return err}
out.message=value_message
return out}

fn encode_agent_entry_message(value &AgentEntryMessage) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"incoming",encode_bool(&value.incoming))
j_insert(mut out,"text",encode_string(&value.text))
return json2.Any(out)}
fn decode_agent_entry_message(value &json2.Any) !AgentEntryMessage {mut out:=AgentEntryMessage{};if value !is map[string]json2.Any {return error("expected AgentEntryMessage object")}
raw_incoming:=j_get(value,"incoming") or {return error("missing AgentEntryMessage.incoming")}
value_incoming:=decode_bool(&raw_incoming) or {return err}
out.incoming=value_incoming
raw_text:=j_get(value,"text") or {return error("missing AgentEntryMessage.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
return out}

fn encode_agent_entry_permission(value &AgentEntryPermission) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_u32(&value.id))
j_insert(mut out,"title",encode_string(&value.title))
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}else{j_insert(mut out,"command",j_null())}
j_insert(mut out,"options",encode_array_agent_permission_option(&value.options))
j_insert(mut out,"questions",encode_array_agent_question(&value.questions))
if item:=value.form {j_insert(mut out,"form",encode_agent_form(&item))}else{j_insert(mut out,"form",j_null())}
if item:=value.chosen {j_insert(mut out,"chosen",encode_string(&item))}else{j_insert(mut out,"chosen",j_null())}
return json2.Any(out)}
fn decode_agent_entry_permission(value &json2.Any) !AgentEntryPermission {mut out:=AgentEntryPermission{};if value !is map[string]json2.Any {return error("expected AgentEntryPermission object")}
raw_id:=j_get(value,"id") or {return error("missing AgentEntryPermission.id")}
value_id:=decode_u32(&raw_id) or {return err}
out.id=value_id
raw_title:=j_get(value,"title") or {return error("missing AgentEntryPermission.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
raw_options:=j_get(value,"options") or {return error("missing AgentEntryPermission.options")}
value_options:=decode_array_agent_permission_option(&raw_options) or {return err}
out.options=value_options
if raw_questions:=j_get(value,"questions") {
value_questions:=decode_array_agent_question(&raw_questions) or {return err}
out.questions=value_questions
}
if raw_form:=j_get(value,"form") {
value_form:=decode_opt_agent_form(&raw_form) or {return err}
out.form=value_form.value
}
if raw_chosen:=j_get(value,"chosen") {
value_chosen:=decode_opt_string(&raw_chosen) or {return err}
out.chosen=value_chosen.value
}
return out}

fn encode_agent_entry_plan(value &AgentEntryPlan) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"items",encode_array_agent_plan_item(&value.items))
return json2.Any(out)}
fn decode_agent_entry_plan(value &json2.Any) !AgentEntryPlan {mut out:=AgentEntryPlan{};if value !is map[string]json2.Any {return error("expected AgentEntryPlan object")}
raw_items:=j_get(value,"items") or {return error("missing AgentEntryPlan.items")}
value_items:=decode_array_agent_plan_item(&raw_items) or {return err}
out.items=value_items
return out}

fn encode_agent_entry_question(value &AgentEntryQuestion) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"title",encode_string(&value.title))
j_insert(mut out,"questions",encode_array_agent_question(&value.questions))
if item:=value.chosen {j_insert(mut out,"chosen",encode_string(&item))}else{j_insert(mut out,"chosen",j_null())}
return json2.Any(out)}
fn decode_agent_entry_question(value &json2.Any) !AgentEntryQuestion {mut out:=AgentEntryQuestion{};if value !is map[string]json2.Any {return error("expected AgentEntryQuestion object")}
raw_id:=j_get(value,"id") or {return error("missing AgentEntryQuestion.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_title:=j_get(value,"title") or {return error("missing AgentEntryQuestion.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
raw_questions:=j_get(value,"questions") or {return error("missing AgentEntryQuestion.questions")}
value_questions:=decode_array_agent_question(&raw_questions) or {return err}
out.questions=value_questions
if raw_chosen:=j_get(value,"chosen") {
value_chosen:=decode_opt_string(&raw_chosen) or {return err}
out.chosen=value_chosen.value
}
return out}

fn encode_agent_entry_subagent(value &AgentEntrySubagent) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
if item:=value.title {j_insert(mut out,"title",encode_string(&item))}else{j_insert(mut out,"title",j_null())}
if item:=value.description {j_insert(mut out,"description",encode_string(&item))}else{j_insert(mut out,"description",j_null())}
j_insert(mut out,"status",encode_agent_subagent_status(&value.status))
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
if item:=value.prompt {j_insert(mut out,"prompt",encode_string(&item))}else{j_insert(mut out,"prompt",j_null())}
if item:=value.reply {j_insert(mut out,"reply",encode_string(&item))}else{j_insert(mut out,"reply",j_null())}
j_insert(mut out,"tools",encode_u32(&value.tools))
if item:=value.activity {j_insert(mut out,"activity",encode_string(&item))}else{j_insert(mut out,"activity",j_null())}
j_insert(mut out,"startedMs",encode_f64(&value.started_ms))
if item:=value.ended_ms {j_insert(mut out,"endedMs",encode_f64(&item))}else{j_insert(mut out,"endedMs",j_null())}
j_insert(mut out,"cancellable",encode_bool(&value.cancellable))
return json2.Any(out)}
fn decode_agent_entry_subagent(value &json2.Any) !AgentEntrySubagent {mut out:=AgentEntrySubagent{};if value !is map[string]json2.Any {return error("expected AgentEntrySubagent object")}
raw_id:=j_get(value,"id") or {return error("missing AgentEntrySubagent.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
if raw_title:=j_get(value,"title") {
value_title:=decode_opt_string(&raw_title) or {return err}
out.title=value_title.value
}
if raw_description:=j_get(value,"description") {
value_description:=decode_opt_string(&raw_description) or {return err}
out.description=value_description.value
}
raw_status:=j_get(value,"status") or {return error("missing AgentEntrySubagent.status")}
value_status:=decode_agent_subagent_status(&raw_status) or {return err}
out.status=value_status
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
if raw_prompt:=j_get(value,"prompt") {
value_prompt:=decode_opt_string(&raw_prompt) or {return err}
out.prompt=value_prompt.value
}
if raw_reply:=j_get(value,"reply") {
value_reply:=decode_opt_string(&raw_reply) or {return err}
out.reply=value_reply.value
}
raw_tools:=j_get(value,"tools") or {return error("missing AgentEntrySubagent.tools")}
value_tools:=decode_u32(&raw_tools) or {return err}
out.tools=value_tools
if raw_activity:=j_get(value,"activity") {
value_activity:=decode_opt_string(&raw_activity) or {return err}
out.activity=value_activity.value
}
raw_started_ms:=j_get(value,"startedMs") or {return error("missing AgentEntrySubagent.startedMs")}
value_started_ms:=decode_f64(&raw_started_ms) or {return err}
out.started_ms=value_started_ms
if raw_ended_ms:=j_get(value,"endedMs") {
value_ended_ms:=decode_opt_f64(&raw_ended_ms) or {return err}
out.ended_ms=value_ended_ms.value
}
raw_cancellable:=j_get(value,"cancellable") or {return error("missing AgentEntrySubagent.cancellable")}
value_cancellable:=decode_bool(&raw_cancellable) or {return err}
out.cancellable=value_cancellable
return out}

fn encode_agent_entry_thought(value &AgentEntryThought) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"text",encode_string(&value.text))
if item:=value.started_ms {j_insert(mut out,"startedMs",encode_f64(&item))}else{j_insert(mut out,"startedMs",j_null())}
return json2.Any(out)}
fn decode_agent_entry_thought(value &json2.Any) !AgentEntryThought {mut out:=AgentEntryThought{};if value !is map[string]json2.Any {return error("expected AgentEntryThought object")}
raw_text:=j_get(value,"text") or {return error("missing AgentEntryThought.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
if raw_started_ms:=j_get(value,"startedMs") {
value_started_ms:=decode_opt_f64(&raw_started_ms) or {return err}
out.started_ms=value_started_ms.value
}
return out}

fn encode_agent_entry_tool(value &AgentEntryTool) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"title",encode_string(&value.title))
j_insert(mut out,"kind",encode_string(&value.kind))
j_insert(mut out,"status",encode_agent_tool_status(&value.status))
j_insert(mut out,"locations",encode_array_string(&value.locations))
j_insert(mut out,"images",encode_array_agent_image(&value.images))
if item:=value.output {j_insert(mut out,"output",encode_string(&item))}else{j_insert(mut out,"output",j_null())}
j_insert(mut out,"diffs",encode_array_agent_tool_diff(&value.diffs))
if item:=value.started_ms {j_insert(mut out,"startedMs",encode_f64(&item))}else{j_insert(mut out,"startedMs",j_null())}
if item:=value.ended_ms {j_insert(mut out,"endedMs",encode_f64(&item))}else{j_insert(mut out,"endedMs",j_null())}
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}else{j_insert(mut out,"command",j_null())}
return json2.Any(out)}
fn decode_agent_entry_tool(value &json2.Any) !AgentEntryTool {mut out:=AgentEntryTool{};if value !is map[string]json2.Any {return error("expected AgentEntryTool object")}
raw_id:=j_get(value,"id") or {return error("missing AgentEntryTool.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_title:=j_get(value,"title") or {return error("missing AgentEntryTool.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
raw_kind:=j_get(value,"kind") or {return error("missing AgentEntryTool.kind")}
value_kind:=decode_string(&raw_kind) or {return err}
out.kind=value_kind
raw_status:=j_get(value,"status") or {return error("missing AgentEntryTool.status")}
value_status:=decode_agent_tool_status(&raw_status) or {return err}
out.status=value_status
raw_locations:=j_get(value,"locations") or {return error("missing AgentEntryTool.locations")}
value_locations:=decode_array_string(&raw_locations) or {return err}
out.locations=value_locations
if raw_images:=j_get(value,"images") {
value_images:=decode_array_agent_image(&raw_images) or {return err}
out.images=value_images
}
if raw_output:=j_get(value,"output") {
value_output:=decode_opt_string(&raw_output) or {return err}
out.output=value_output.value
}
raw_diffs:=j_get(value,"diffs") or {return error("missing AgentEntryTool.diffs")}
value_diffs:=decode_array_agent_tool_diff(&raw_diffs) or {return err}
out.diffs=value_diffs
if raw_started_ms:=j_get(value,"startedMs") {
value_started_ms:=decode_opt_f64(&raw_started_ms) or {return err}
out.started_ms=value_started_ms.value
}
if raw_ended_ms:=j_get(value,"endedMs") {
value_ended_ms:=decode_opt_f64(&raw_ended_ms) or {return err}
out.ended_ms=value_ended_ms.value
}
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
return out}

fn encode_agent_entry_user(value &AgentEntryUser) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"text",encode_string(&value.text))
j_insert(mut out,"attachments",encode_array_string(&value.attachments))
j_insert(mut out,"images",encode_array_agent_image(&value.images))
if item:=value.sent_ms {j_insert(mut out,"sentMs",encode_f64(&item))}else{j_insert(mut out,"sentMs",j_null())}
if item:=value.done_ms {j_insert(mut out,"doneMs",encode_f64(&item))}else{j_insert(mut out,"doneMs",j_null())}
j_insert(mut out,"steered",encode_bool(&value.steered))
if item:=value.recovery {j_insert(mut out,"recovery",encode_interruption_reason(&item))}else{j_insert(mut out,"recovery",j_null())}
return json2.Any(out)}
fn decode_agent_entry_user(value &json2.Any) !AgentEntryUser {mut out:=AgentEntryUser{};if value !is map[string]json2.Any {return error("expected AgentEntryUser object")}
raw_text:=j_get(value,"text") or {return error("missing AgentEntryUser.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
raw_attachments:=j_get(value,"attachments") or {return error("missing AgentEntryUser.attachments")}
value_attachments:=decode_array_string(&raw_attachments) or {return err}
out.attachments=value_attachments
if raw_images:=j_get(value,"images") {
value_images:=decode_array_agent_image(&raw_images) or {return err}
out.images=value_images
}
if raw_sent_ms:=j_get(value,"sentMs") {
value_sent_ms:=decode_opt_f64(&raw_sent_ms) or {return err}
out.sent_ms=value_sent_ms.value
}
if raw_done_ms:=j_get(value,"doneMs") {
value_done_ms:=decode_opt_f64(&raw_done_ms) or {return err}
out.done_ms=value_done_ms.value
}
if raw_steered:=j_get(value,"steered") {
value_steered:=decode_bool(&raw_steered) or {return err}
out.steered=value_steered
}
if raw_recovery:=j_get(value,"recovery") {
value_recovery:=decode_opt_interruption_reason(&raw_recovery) or {return err}
out.recovery=value_recovery.value
}
return out}

fn encode_agent_event(value &AgentEvent) json2.Any {return match value {
AgentEventTask {mut out:=encode_agent_event_task(value);j_put(mut out,"type",json2.Any("task"));out}
AgentEventRemoved {mut out:=encode_agent_event_removed(value);j_put(mut out,"type",json2.Any("removed"));out}
AgentEventTruncated {mut out:=encode_agent_event_truncated(value);j_put(mut out,"type",json2.Any("truncated"));out}
AgentEventEntry {mut out:=encode_agent_event_entry(value);j_put(mut out,"type",json2.Any("entry"));out}
AgentEventAppend {mut out:=encode_agent_event_append(value);j_put(mut out,"type",json2.Any("append"));out}
AgentEventToolOutput {mut out:=encode_agent_event_tool_output(value);j_put(mut out,"type",json2.Any("toolOutput"));out}
AgentEventLimits {mut out:=encode_agent_event_limits(value);j_put(mut out,"type",json2.Any("limits"));out}
AgentEventModelCatalog {mut out:=encode_agent_event_model_catalog(value);j_put(mut out,"type",json2.Any("modelCatalog"));out}
AgentEventProviders {mut out:=encode_agent_event_providers(value);j_put(mut out,"type",json2.Any("providers"));out}
AgentEventAttention {mut out:=encode_agent_event_attention(value);j_put(mut out,"type",json2.Any("attention"));out}
}}
fn decode_agent_event(value &json2.Any) !AgentEvent {tag:=j_text(value,"type") or {return error("missing AgentEvent tag")};return match tag {
"task" {result:=decode_agent_event_task(value) or {return err};AgentEvent(result)}
"removed" {result:=decode_agent_event_removed(value) or {return err};AgentEvent(result)}
"truncated" {result:=decode_agent_event_truncated(value) or {return err};AgentEvent(result)}
"entry" {result:=decode_agent_event_entry(value) or {return err};AgentEvent(result)}
"append" {result:=decode_agent_event_append(value) or {return err};AgentEvent(result)}
"toolOutput" {result:=decode_agent_event_tool_output(value) or {return err};AgentEvent(result)}
"limits" {result:=decode_agent_event_limits(value) or {return err};AgentEvent(result)}
"modelCatalog" {result:=decode_agent_event_model_catalog(value) or {return err};AgentEvent(result)}
"providers" {result:=decode_agent_event_providers(value) or {return err};AgentEvent(result)}
"attention" {result:=decode_agent_event_attention(value) or {return err};AgentEvent(result)}
else{return error("unknown AgentEvent tag: ${tag}")}
}}

fn encode_agent_event_append(value &AgentEventAppend) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_string(&value.task))
if item:=value.subagent {j_insert(mut out,"subagent",encode_string(&item))}else{j_insert(mut out,"subagent",j_null())}
j_insert(mut out,"index",encode_u32(&value.index))
j_insert(mut out,"from",encode_u32(&value.from))
j_insert(mut out,"text",encode_string(&value.text))
return json2.Any(out)}
fn decode_agent_event_append(value &json2.Any) !AgentEventAppend {mut out:=AgentEventAppend{};if value !is map[string]json2.Any {return error("expected AgentEventAppend object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventAppend.task")}
value_task:=decode_string(&raw_task) or {return err}
out.task=value_task
if raw_subagent:=j_get(value,"subagent") {
value_subagent:=decode_opt_string(&raw_subagent) or {return err}
out.subagent=value_subagent.value
}
raw_index:=j_get(value,"index") or {return error("missing AgentEventAppend.index")}
value_index:=decode_u32(&raw_index) or {return err}
out.index=value_index
raw_from:=j_get(value,"from") or {return error("missing AgentEventAppend.from")}
value_from:=decode_u32(&raw_from) or {return err}
out.from=value_from
raw_text:=j_get(value,"text") or {return error("missing AgentEventAppend.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
return out}

fn encode_agent_event_attention(value &AgentEventAttention) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_string(&value.task))
j_insert(mut out,"eventId",encode_string(&value.event_id))
j_insert(mut out,"reason",encode_agent_attention_reason(&value.reason))
return json2.Any(out)}
fn decode_agent_event_attention(value &json2.Any) !AgentEventAttention {mut out:=AgentEventAttention{};if value !is map[string]json2.Any {return error("expected AgentEventAttention object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventAttention.task")}
value_task:=decode_string(&raw_task) or {return err}
out.task=value_task
raw_event_id:=j_get(value,"eventId") or {return error("missing AgentEventAttention.eventId")}
value_event_id:=decode_string(&raw_event_id) or {return err}
out.event_id=value_event_id
raw_reason:=j_get(value,"reason") or {return error("missing AgentEventAttention.reason")}
value_reason:=decode_agent_attention_reason(&raw_reason) or {return err}
out.reason=value_reason
return out}

fn encode_agent_event_entry(value &AgentEventEntry) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_string(&value.task))
if item:=value.subagent {j_insert(mut out,"subagent",encode_string(&item))}else{j_insert(mut out,"subagent",j_null())}
j_insert(mut out,"index",encode_u32(&value.index))
j_insert(mut out,"entry",encode_agent_entry(&value.entry))
return json2.Any(out)}
fn decode_agent_event_entry(value &json2.Any) !AgentEventEntry {mut out:=AgentEventEntry{};if value !is map[string]json2.Any {return error("expected AgentEventEntry object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventEntry.task")}
value_task:=decode_string(&raw_task) or {return err}
out.task=value_task
if raw_subagent:=j_get(value,"subagent") {
value_subagent:=decode_opt_string(&raw_subagent) or {return err}
out.subagent=value_subagent.value
}
raw_index:=j_get(value,"index") or {return error("missing AgentEventEntry.index")}
value_index:=decode_u32(&raw_index) or {return err}
out.index=value_index
raw_entry:=j_get(value,"entry") or {return error("missing AgentEventEntry.entry")}
value_entry:=decode_agent_entry(&raw_entry) or {return err}
out.entry=value_entry
return out}

fn encode_agent_event_limits(value &AgentEventLimits) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"provider",encode_string(&value.provider))
j_insert(mut out,"limits",encode_array_agent_limit(&value.limits))
return json2.Any(out)}
fn decode_agent_event_limits(value &json2.Any) !AgentEventLimits {mut out:=AgentEventLimits{};if value !is map[string]json2.Any {return error("expected AgentEventLimits object")}
raw_provider:=j_get(value,"provider") or {return error("missing AgentEventLimits.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
raw_limits:=j_get(value,"limits") or {return error("missing AgentEventLimits.limits")}
value_limits:=decode_array_agent_limit(&raw_limits) or {return err}
out.limits=value_limits
return out}

fn encode_agent_event_model_catalog(value &AgentEventModelCatalog) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"catalog",encode_agent_model_catalog(&value.catalog))
return json2.Any(out)}
fn decode_agent_event_model_catalog(value &json2.Any) !AgentEventModelCatalog {mut out:=AgentEventModelCatalog{};if value !is map[string]json2.Any {return error("expected AgentEventModelCatalog object")}
raw_catalog:=j_get(value,"catalog") or {return error("missing AgentEventModelCatalog.catalog")}
value_catalog:=decode_agent_model_catalog(&raw_catalog) or {return err}
out.catalog=value_catalog
return out}

fn encode_agent_event_providers(value &AgentEventProviders) json2.Any {mut out:=map[string]json2.Any{}
return json2.Any(out)}
fn decode_agent_event_providers(value &json2.Any) !AgentEventProviders {mut out:=AgentEventProviders{};if value !is map[string]json2.Any {return error("expected AgentEventProviders object")}
return out}

fn encode_agent_event_removed(value &AgentEventRemoved) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
return json2.Any(out)}
fn decode_agent_event_removed(value &json2.Any) !AgentEventRemoved {mut out:=AgentEventRemoved{};if value !is map[string]json2.Any {return error("expected AgentEventRemoved object")}
raw_id:=j_get(value,"id") or {return error("missing AgentEventRemoved.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
return out}

fn encode_agent_event_task(value &AgentEventTask) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_agent_task(&value.task))
return json2.Any(out)}
fn decode_agent_event_task(value &json2.Any) !AgentEventTask {mut out:=AgentEventTask{};if value !is map[string]json2.Any {return error("expected AgentEventTask object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventTask.task")}
value_task:=decode_agent_task(&raw_task) or {return err}
out.task=value_task
return out}

fn encode_agent_event_tool_output(value &AgentEventToolOutput) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_string(&value.task))
if item:=value.subagent {j_insert(mut out,"subagent",encode_string(&item))}else{j_insert(mut out,"subagent",j_null())}
j_insert(mut out,"index",encode_u32(&value.index))
j_insert(mut out,"from",encode_u32(&value.from))
j_insert(mut out,"text",encode_string(&value.text))
return json2.Any(out)}
fn decode_agent_event_tool_output(value &json2.Any) !AgentEventToolOutput {mut out:=AgentEventToolOutput{};if value !is map[string]json2.Any {return error("expected AgentEventToolOutput object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventToolOutput.task")}
value_task:=decode_string(&raw_task) or {return err}
out.task=value_task
if raw_subagent:=j_get(value,"subagent") {
value_subagent:=decode_opt_string(&raw_subagent) or {return err}
out.subagent=value_subagent.value
}
raw_index:=j_get(value,"index") or {return error("missing AgentEventToolOutput.index")}
value_index:=decode_u32(&raw_index) or {return err}
out.index=value_index
raw_from:=j_get(value,"from") or {return error("missing AgentEventToolOutput.from")}
value_from:=decode_u32(&raw_from) or {return err}
out.from=value_from
raw_text:=j_get(value,"text") or {return error("missing AgentEventToolOutput.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
return out}

fn encode_agent_event_truncated(value &AgentEventTruncated) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_string(&value.task))
j_insert(mut out,"length",encode_u32(&value.length))
return json2.Any(out)}
fn decode_agent_event_truncated(value &json2.Any) !AgentEventTruncated {mut out:=AgentEventTruncated{};if value !is map[string]json2.Any {return error("expected AgentEventTruncated object")}
raw_task:=j_get(value,"task") or {return error("missing AgentEventTruncated.task")}
value_task:=decode_string(&raw_task) or {return err}
out.task=value_task
raw_length:=j_get(value,"length") or {return error("missing AgentEventTruncated.length")}
value_length:=decode_u32(&raw_length) or {return err}
out.length=value_length
return out}

fn encode_agent_form(value &AgentForm) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"fields",encode_array_agent_form_field(&value.fields))
return json2.Any(out)}
fn decode_agent_form(value &json2.Any) !AgentForm {mut out:=AgentForm{};if value !is map[string]json2.Any {return error("expected AgentForm object")}
raw_fields:=j_get(value,"fields") or {return error("missing AgentForm.fields")}
value_fields:=decode_array_agent_form_field(&raw_fields) or {return err}
out.fields=value_fields
return out}

fn encode_agent_form_field(value &AgentFormField) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"title",encode_string(&value.title))
j_insert(mut out,"description",encode_string(&value.description))
j_insert(mut out,"required",encode_bool(&value.required))
j_insert(mut out,"kind",encode_agent_form_field_kind(&value.kind))
j_insert(mut out,"options",encode_array_agent_form_option(&value.options))
j_insert(mut out,"default",encode_array_string(&value.default))
if item:=value.min {j_insert(mut out,"min",encode_f64(&item))}else{j_insert(mut out,"min",j_null())}
if item:=value.max {j_insert(mut out,"max",encode_f64(&item))}else{j_insert(mut out,"max",j_null())}
return json2.Any(out)}
fn decode_agent_form_field(value &json2.Any) !AgentFormField {mut out:=AgentFormField{};if value !is map[string]json2.Any {return error("expected AgentFormField object")}
raw_name:=j_get(value,"name") or {return error("missing AgentFormField.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_title:=j_get(value,"title") or {return error("missing AgentFormField.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
if raw_description:=j_get(value,"description") {
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
}
if raw_required:=j_get(value,"required") {
value_required:=decode_bool(&raw_required) or {return err}
out.required=value_required
}
raw_kind:=j_get(value,"kind") or {return error("missing AgentFormField.kind")}
value_kind:=decode_agent_form_field_kind(&raw_kind) or {return err}
out.kind=value_kind
if raw_options:=j_get(value,"options") {
value_options:=decode_array_agent_form_option(&raw_options) or {return err}
out.options=value_options
}
if raw_default:=j_get(value,"default") {
value_default:=decode_array_string(&raw_default) or {return err}
out.default=value_default
}
if raw_min:=j_get(value,"min") {
value_min:=decode_opt_f64(&raw_min) or {return err}
out.min=value_min.value
}
if raw_max:=j_get(value,"max") {
value_max:=decode_opt_f64(&raw_max) or {return err}
out.max=value_max.value
}
return out}

fn encode_agent_form_field_kind(value &AgentFormFieldKind) json2.Any {return json2.Any(match *value {.text {"text"}.number {"number"}.integer {"integer"}.boolean {"boolean"}.choice {"choice"}.choices {"choices"}})}
fn decode_agent_form_field_kind(value &json2.Any) !AgentFormFieldKind {s:=j_string(value) or {return error("expected AgentFormFieldKind")};return match s {"text" {.text}"number" {.number}"integer" {.integer}"boolean" {.boolean}"choice" {.choice}"choices" {.choices}else{return error("unknown AgentFormFieldKind: ${s}")}}}

fn encode_agent_form_option(value &AgentFormOption) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"value",encode_string(&value.value))
j_insert(mut out,"label",encode_string(&value.label))
j_insert(mut out,"description",encode_string(&value.description))
return json2.Any(out)}
fn decode_agent_form_option(value &json2.Any) !AgentFormOption {mut out:=AgentFormOption{};if value !is map[string]json2.Any {return error("expected AgentFormOption object")}
raw_value:=j_get(value,"value") or {return error("missing AgentFormOption.value")}
value_value:=decode_string(&raw_value) or {return err}
out.value=value_value
raw_label:=j_get(value,"label") or {return error("missing AgentFormOption.label")}
value_label:=decode_string(&raw_label) or {return err}
out.label=value_label
if raw_description:=j_get(value,"description") {
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
}
return out}

fn encode_agent_image(value &AgentImage) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"mimeType",encode_string(&value.mime_type))
j_insert(mut out,"data",encode_string(&value.data))
if item:=value.name {j_insert(mut out,"name",encode_string(&item))}else{j_insert(mut out,"name",j_null())}
return json2.Any(out)}
fn decode_agent_image(value &json2.Any) !AgentImage {mut out:=AgentImage{};if value !is map[string]json2.Any {return error("expected AgentImage object")}
raw_mime_type:=j_get(value,"mimeType") or {return error("missing AgentImage.mimeType")}
value_mime_type:=decode_string(&raw_mime_type) or {return err}
out.mime_type=value_mime_type
raw_data:=j_get(value,"data") or {return error("missing AgentImage.data")}
value_data:=decode_string(&raw_data) or {return err}
out.data=value_data
if raw_name:=j_get(value,"name") {
value_name:=decode_opt_string(&raw_name) or {return err}
out.name=value_name.value
}
return out}

fn encode_agent_interrupted(value &AgentInterrupted) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"reason",encode_interruption_reason(&value.reason))
j_insert(mut out,"atMs",encode_f64(&value.at_ms))
if value.was_waiting_for_input {j_insert(mut out,"wasWaitingForInput",encode_bool(&value.was_waiting_for_input))}
if item:=value.approval_mode {j_insert(mut out,"approvalMode",encode_string(&item))}
if value.auto_resume_once {j_insert(mut out,"autoResumeOnce",encode_bool(&value.auto_resume_once))}
return json2.Any(out)}
fn decode_agent_interrupted(value &json2.Any) !AgentInterrupted {mut out:=AgentInterrupted{};if value !is map[string]json2.Any {return error("expected AgentInterrupted object")}
raw_reason:=j_get(value,"reason") or {return error("missing AgentInterrupted.reason")}
value_reason:=decode_interruption_reason(&raw_reason) or {return err}
out.reason=value_reason
raw_at_ms:=j_get(value,"atMs") or {return error("missing AgentInterrupted.atMs")}
value_at_ms:=decode_f64(&raw_at_ms) or {return err}
out.at_ms=value_at_ms
if raw_was_waiting_for_input:=j_get(value,"wasWaitingForInput") {
value_was_waiting_for_input:=decode_bool(&raw_was_waiting_for_input) or {return err}
out.was_waiting_for_input=value_was_waiting_for_input
}
if raw_approval_mode:=j_get(value,"approvalMode") {
value_approval_mode:=decode_opt_string(&raw_approval_mode) or {return err}
out.approval_mode=value_approval_mode.value
}
if raw_auto_resume_once:=j_get(value,"autoResumeOnce") {
value_auto_resume_once:=decode_bool(&raw_auto_resume_once) or {return err}
out.auto_resume_once=value_auto_resume_once
}
return out}

fn encode_agent_limit(value &AgentLimit) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"window",encode_string(&value.window))
j_insert(mut out,"usedPercent",encode_f64(&value.used_percent))
if item:=value.resets_ms {j_insert(mut out,"resetsMs",encode_f64(&item))}else{j_insert(mut out,"resetsMs",j_null())}
return json2.Any(out)}
fn decode_agent_limit(value &json2.Any) !AgentLimit {mut out:=AgentLimit{};if value !is map[string]json2.Any {return error("expected AgentLimit object")}
raw_window:=j_get(value,"window") or {return error("missing AgentLimit.window")}
value_window:=decode_string(&raw_window) or {return err}
out.window=value_window
raw_used_percent:=j_get(value,"usedPercent") or {return error("missing AgentLimit.usedPercent")}
value_used_percent:=decode_f64(&raw_used_percent) or {return err}
out.used_percent=value_used_percent
if raw_resets_ms:=j_get(value,"resetsMs") {
value_resets_ms:=decode_opt_f64(&raw_resets_ms) or {return err}
out.resets_ms=value_resets_ms.value
}
return out}

fn encode_agent_login_event(value &AgentLoginEvent) json2.Any {return match value {
AgentLoginEventOutput {mut out:=encode_agent_login_event_output(value);j_put(mut out,"type",json2.Any("output"));out}
AgentLoginEventExited {mut out:=encode_agent_login_event_exited(value);j_put(mut out,"type",json2.Any("exited"));out}
}}
fn decode_agent_login_event(value &json2.Any) !AgentLoginEvent {tag:=j_text(value,"type") or {return error("missing AgentLoginEvent tag")};return match tag {
"output" {result:=decode_agent_login_event_output(value) or {return err};AgentLoginEvent(result)}
"exited" {result:=decode_agent_login_event_exited(value) or {return err};AgentLoginEvent(result)}
else{return error("unknown AgentLoginEvent tag: ${tag}")}
}}

fn encode_agent_login_event_exited(value &AgentLoginEventExited) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.code {j_insert(mut out,"code",encode_int(&item))}else{j_insert(mut out,"code",j_null())}
return json2.Any(out)}
fn decode_agent_login_event_exited(value &json2.Any) !AgentLoginEventExited {mut out:=AgentLoginEventExited{};if value !is map[string]json2.Any {return error("expected AgentLoginEventExited object")}
if raw_code:=j_get(value,"code") {
value_code:=decode_opt_int(&raw_code) or {return err}
out.code=value_code.value
}
return out}

fn encode_agent_login_event_output(value &AgentLoginEventOutput) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"data",encode_string(&value.data))
return json2.Any(out)}
fn decode_agent_login_event_output(value &json2.Any) !AgentLoginEventOutput {mut out:=AgentLoginEventOutput{};if value !is map[string]json2.Any {return error("expected AgentLoginEventOutput object")}
raw_data:=j_get(value,"data") or {return error("missing AgentLoginEventOutput.data")}
value_data:=decode_string(&raw_data) or {return err}
out.data=value_data
return out}

fn encode_agent_mcp_server(value &AgentMcpServer) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"transport",encode_mcp_transport(&value.transport))
j_insert(mut out,"enabled",encode_bool(&value.enabled))
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}
if value.args.len>0 {j_insert(mut out,"args",encode_array_string(&value.args))}
if value.env.len>0 {j_insert(mut out,"env",encode_map_string(&value.env))}
if item:=value.url {j_insert(mut out,"url",encode_string(&item))}
if value.headers.len>0 {j_insert(mut out,"headers",encode_map_string(&value.headers))}
if value.agents.len>0 {j_insert(mut out,"agents",encode_array_string(&value.agents))}
return json2.Any(out)}
fn decode_agent_mcp_server(value &json2.Any) !AgentMcpServer {mut out:=AgentMcpServer{};if value !is map[string]json2.Any {return error("expected AgentMcpServer object")}
if raw_transport:=j_get(value,"transport") {
value_transport:=decode_mcp_transport(&raw_transport) or {return err}
out.transport=value_transport
}
if raw_enabled:=j_get(value,"enabled") {
value_enabled:=decode_bool(&raw_enabled) or {return err}
out.enabled=value_enabled
}
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
if raw_args:=j_get(value,"args") {
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
}
if raw_env:=j_get(value,"env") {
value_env:=decode_map_string(&raw_env) or {return err}
out.env=value_env
}
if raw_url:=j_get(value,"url") {
value_url:=decode_opt_string(&raw_url) or {return err}
out.url=value_url.value
}
if raw_headers:=j_get(value,"headers") {
value_headers:=decode_map_string(&raw_headers) or {return err}
out.headers=value_headers
}
if raw_agents:=j_get(value,"agents") {
value_agents:=decode_array_string(&raw_agents) or {return err}
out.agents=value_agents
}
return out}

fn encode_agent_memory_catalog(value &AgentMemoryCatalog) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"entries",encode_array_agent_memory_state(&value.entries))
j_insert(mut out,"providers",encode_array_agent_auto_memory_status(&value.providers))
j_insert(mut out,"autoMemory",encode_auto_memory_mode(&value.auto_memory))
j_insert(mut out,"autoMemoryOrigin",encode_agent_memory_origin(&value.auto_memory_origin))
return json2.Any(out)}
fn decode_agent_memory_catalog(value &json2.Any) !AgentMemoryCatalog {mut out:=AgentMemoryCatalog{};if value !is map[string]json2.Any {return error("expected AgentMemoryCatalog object")}
raw_entries:=j_get(value,"entries") or {return error("missing AgentMemoryCatalog.entries")}
value_entries:=decode_array_agent_memory_state(&raw_entries) or {return err}
out.entries=value_entries
raw_providers:=j_get(value,"providers") or {return error("missing AgentMemoryCatalog.providers")}
value_providers:=decode_array_agent_auto_memory_status(&raw_providers) or {return err}
out.providers=value_providers
raw_auto_memory:=j_get(value,"autoMemory") or {return error("missing AgentMemoryCatalog.autoMemory")}
value_auto_memory:=decode_auto_memory_mode(&raw_auto_memory) or {return err}
out.auto_memory=value_auto_memory
raw_auto_memory_origin:=j_get(value,"autoMemoryOrigin") or {return error("missing AgentMemoryCatalog.autoMemoryOrigin")}
value_auto_memory_origin:=decode_agent_memory_origin(&raw_auto_memory_origin) or {return err}
out.auto_memory_origin=value_auto_memory_origin
return out}

fn encode_agent_memory_create_target(value &AgentMemoryCreateTarget) json2.Any {return json2.Any(match *value {.agents_md {"agentsMd"}.claude_rule {"claudeRule"}.copilot_instruction {"copilotInstruction"}.cursor_rule {"cursorRule"}})}
fn decode_agent_memory_create_target(value &json2.Any) !AgentMemoryCreateTarget {s:=j_string(value) or {return error("expected AgentMemoryCreateTarget")};return match s {"agentsMd" {.agents_md}"claudeRule" {.claude_rule}"copilotInstruction" {.copilot_instruction}"cursorRule" {.cursor_rule}else{return error("unknown AgentMemoryCreateTarget: ${s}")}}}

fn encode_agent_memory_entry(value &AgentMemoryEntry) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"title",encode_string(&value.title))
j_insert(mut out,"description",encode_string(&value.description))
j_insert(mut out,"kind",encode_agent_memory_kind(&value.kind))
j_insert(mut out,"source",encode_agent_memory_source(&value.source))
if value.also_in.len>0 {j_insert(mut out,"alsoIn",encode_array_agent_memory_source(&value.also_in))}
j_insert(mut out,"path",encode_string(&value.path))
if value.paths.len>0 {j_insert(mut out,"paths",encode_array_string(&value.paths))}
if item:=value.category {j_insert(mut out,"category",encode_string(&item))}
j_insert(mut out,"approxTokens",encode_u32(&value.approx_tokens))
j_insert(mut out,"lineCount",encode_u32(&value.line_count))
j_insert(mut out,"byteLen",encode_u64(&value.byte_len))
if item:=value.modified_ms {j_insert(mut out,"modifiedMs",encode_f64(&item))}
j_insert(mut out,"writable",encode_bool(&value.writable))
j_insert(mut out,"valid",encode_bool(&value.valid))
if value.warnings.len>0 {j_insert(mut out,"warnings",encode_array_string(&value.warnings))}
return json2.Any(out)}
fn decode_agent_memory_entry(value &json2.Any) !AgentMemoryEntry {mut out:=AgentMemoryEntry{};if value !is map[string]json2.Any {return error("expected AgentMemoryEntry object")}
raw_id:=j_get(value,"id") or {return error("missing AgentMemoryEntry.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_title:=j_get(value,"title") or {return error("missing AgentMemoryEntry.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
raw_description:=j_get(value,"description") or {return error("missing AgentMemoryEntry.description")}
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
raw_kind:=j_get(value,"kind") or {return error("missing AgentMemoryEntry.kind")}
value_kind:=decode_agent_memory_kind(&raw_kind) or {return err}
out.kind=value_kind
raw_source:=j_get(value,"source") or {return error("missing AgentMemoryEntry.source")}
value_source:=decode_agent_memory_source(&raw_source) or {return err}
out.source=value_source
if raw_also_in:=j_get(value,"alsoIn") {
value_also_in:=decode_array_agent_memory_source(&raw_also_in) or {return err}
out.also_in=value_also_in
}
raw_path:=j_get(value,"path") or {return error("missing AgentMemoryEntry.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
if raw_paths:=j_get(value,"paths") {
value_paths:=decode_array_string(&raw_paths) or {return err}
out.paths=value_paths
}
if raw_category:=j_get(value,"category") {
value_category:=decode_opt_string(&raw_category) or {return err}
out.category=value_category.value
}
raw_approx_tokens:=j_get(value,"approxTokens") or {return error("missing AgentMemoryEntry.approxTokens")}
value_approx_tokens:=decode_u32(&raw_approx_tokens) or {return err}
out.approx_tokens=value_approx_tokens
raw_line_count:=j_get(value,"lineCount") or {return error("missing AgentMemoryEntry.lineCount")}
value_line_count:=decode_u32(&raw_line_count) or {return err}
out.line_count=value_line_count
raw_byte_len:=j_get(value,"byteLen") or {return error("missing AgentMemoryEntry.byteLen")}
value_byte_len:=decode_u64(&raw_byte_len) or {return err}
out.byte_len=value_byte_len
if raw_modified_ms:=j_get(value,"modifiedMs") {
value_modified_ms:=decode_opt_f64(&raw_modified_ms) or {return err}
out.modified_ms=value_modified_ms.value
}
raw_writable:=j_get(value,"writable") or {return error("missing AgentMemoryEntry.writable")}
value_writable:=decode_bool(&raw_writable) or {return err}
out.writable=value_writable
raw_valid:=j_get(value,"valid") or {return error("missing AgentMemoryEntry.valid")}
value_valid:=decode_bool(&raw_valid) or {return err}
out.valid=value_valid
if raw_warnings:=j_get(value,"warnings") {
value_warnings:=decode_array_string(&raw_warnings) or {return err}
out.warnings=value_warnings
}
return out}

fn encode_agent_memory_entry_policy(value &AgentMemoryEntryPolicy) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"mode",encode_agent_memory_mode(&value.mode))
if value.agents.len>0 {j_insert(mut out,"agents",encode_array_string(&value.agents))}
return json2.Any(out)}
fn decode_agent_memory_entry_policy(value &json2.Any) !AgentMemoryEntryPolicy {mut out:=AgentMemoryEntryPolicy{};if value !is map[string]json2.Any {return error("expected AgentMemoryEntryPolicy object")}
if raw_mode:=j_get(value,"mode") {
value_mode:=decode_agent_memory_mode(&raw_mode) or {return err}
out.mode=value_mode
}
if raw_agents:=j_get(value,"agents") {
value_agents:=decode_array_string(&raw_agents) or {return err}
out.agents=value_agents
}
return out}

fn encode_agent_memory_kind(value &AgentMemoryKind) json2.Any {return json2.Any(match *value {.instruction {"instruction"}.rule {"rule"}.auto_note {"autoNote"}})}
fn decode_agent_memory_kind(value &json2.Any) !AgentMemoryKind {s:=j_string(value) or {return error("expected AgentMemoryKind")};return match s {"instruction" {.instruction}"rule" {.rule}"autoNote" {.auto_note}else{return error("unknown AgentMemoryKind: ${s}")}}}

fn encode_agent_memory_mode(value &AgentMemoryMode) json2.Any {return json2.Any(match *value {.auto {"auto"}.always {"always"}.off {"off"}})}
fn decode_agent_memory_mode(value &json2.Any) !AgentMemoryMode {s:=j_string(value) or {return error("expected AgentMemoryMode")};return match s {"auto" {.auto}"always" {.always}"off" {.off}else{return error("unknown AgentMemoryMode: ${s}")}}}

fn encode_agent_memory_origin(value &AgentMemoryOrigin) json2.Any {return json2.Any(match *value {.none {"none"}.session {"session"}.workspace {"workspace"}.user {"user"}.trust {"trust"}})}
fn decode_agent_memory_origin(value &json2.Any) !AgentMemoryOrigin {s:=j_string(value) or {return error("expected AgentMemoryOrigin")};return match s {"none" {.none}"session" {.session}"workspace" {.workspace}"user" {.user}"trust" {.trust}else{return error("unknown AgentMemoryOrigin: ${s}")}}}

fn encode_agent_memory_overrides(value &AgentMemoryOverrides) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.auto_memory {j_insert(mut out,"autoMemory",encode_auto_memory_mode(&item))}
if value.entries.len>0 {j_insert(mut out,"entries",encode_map_agent_memory_mode(&value.entries))}
return json2.Any(out)}
fn decode_agent_memory_overrides(value &json2.Any) !AgentMemoryOverrides {mut out:=AgentMemoryOverrides{};if value !is map[string]json2.Any {return error("expected AgentMemoryOverrides object")}
if raw_auto_memory:=j_get(value,"autoMemory") {
value_auto_memory:=decode_opt_auto_memory_mode(&raw_auto_memory) or {return err}
out.auto_memory=value_auto_memory.value
}
if raw_entries:=j_get(value,"entries") {
value_entries:=decode_map_agent_memory_mode(&raw_entries) or {return err}
out.entries=value_entries
}
return out}

fn encode_agent_memory_settings(value &AgentMemorySettings) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"autoMemory",encode_auto_memory_mode(&value.auto_memory))
if value.providers.len>0 {j_insert(mut out,"providers",encode_map_agent_provider_memory_policy(&value.providers))}
if value.entries.len>0 {j_insert(mut out,"entries",encode_map_agent_memory_entry_policy(&value.entries))}
return json2.Any(out)}
fn decode_agent_memory_settings(value &json2.Any) !AgentMemorySettings {mut out:=AgentMemorySettings{};if value !is map[string]json2.Any {return error("expected AgentMemorySettings object")}
if raw_auto_memory:=j_get(value,"autoMemory") {
value_auto_memory:=decode_auto_memory_mode(&raw_auto_memory) or {return err}
out.auto_memory=value_auto_memory
}
if raw_providers:=j_get(value,"providers") {
value_providers:=decode_map_agent_provider_memory_policy(&raw_providers) or {return err}
out.providers=value_providers
}
if raw_entries:=j_get(value,"entries") {
value_entries:=decode_map_agent_memory_entry_policy(&raw_entries) or {return err}
out.entries=value_entries
}
return out}

fn encode_agent_memory_source(value &AgentMemorySource) json2.Any {return json2.Any(match *value {.workspace {"workspace"}.claude_workspace {"claudeWorkspace"}.claude_user {"claudeUser"}.claude_auto {"claudeAuto"}.github_workspace {"githubWorkspace"}.copilot_user {"copilotUser"}.codex_user {"codexUser"}.codex_auto {"codexAuto"}.cursor_workspace {"cursorWorkspace"}.gemini_workspace {"geminiWorkspace"}.gemini_user {"geminiUser"}.hermes_auto {"hermesAuto"}})}
fn decode_agent_memory_source(value &json2.Any) !AgentMemorySource {s:=j_string(value) or {return error("expected AgentMemorySource")};return match s {"workspace" {.workspace}"claudeWorkspace" {.claude_workspace}"claudeUser" {.claude_user}"claudeAuto" {.claude_auto}"githubWorkspace" {.github_workspace}"copilotUser" {.copilot_user}"codexUser" {.codex_user}"codexAuto" {.codex_auto}"cursorWorkspace" {.cursor_workspace}"geminiWorkspace" {.gemini_workspace}"geminiUser" {.gemini_user}"hermesAuto" {.hermes_auto}else{return error("unknown AgentMemorySource: ${s}")}}}

fn encode_agent_memory_state(value &AgentMemoryState) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"entry",encode_agent_memory_entry(&value.entry))
j_insert(mut out,"mode",encode_agent_memory_mode(&value.mode))
if value.agents.len>0 {j_insert(mut out,"agents",encode_array_string(&value.agents))}
j_insert(mut out,"origin",encode_agent_memory_origin(&value.origin))
return json2.Any(out)}
fn decode_agent_memory_state(value &json2.Any) !AgentMemoryState {mut out:=AgentMemoryState{};if value !is map[string]json2.Any {return error("expected AgentMemoryState object")}
raw_entry:=j_get(value,"entry") or {return error("missing AgentMemoryState.entry")}
value_entry:=decode_agent_memory_entry(&raw_entry) or {return err}
out.entry=value_entry
raw_mode:=j_get(value,"mode") or {return error("missing AgentMemoryState.mode")}
value_mode:=decode_agent_memory_mode(&raw_mode) or {return err}
out.mode=value_mode
if raw_agents:=j_get(value,"agents") {
value_agents:=decode_array_string(&raw_agents) or {return err}
out.agents=value_agents
}
raw_origin:=j_get(value,"origin") or {return error("missing AgentMemoryState.origin")}
value_origin:=decode_agent_memory_origin(&raw_origin) or {return err}
out.origin=value_origin
return out}

fn encode_agent_model_catalog(value &AgentModelCatalog) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"provider",encode_string(&value.provider))
j_insert(mut out,"config",encode_array_agent_config_option(&value.config))
j_insert(mut out,"thoughtLevels",encode_map_array_agent_config_option(&value.thought_levels))
j_insert(mut out,"refreshing",encode_bool(&value.refreshing))
if item:=value.refreshed_at_ms {j_insert(mut out,"refreshedAtMs",encode_f64(&item))}else{j_insert(mut out,"refreshedAtMs",j_null())}
if item:=value.retry_at_ms {j_insert(mut out,"retryAtMs",encode_f64(&item))}else{j_insert(mut out,"retryAtMs",j_null())}
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
return json2.Any(out)}
fn decode_agent_model_catalog(value &json2.Any) !AgentModelCatalog {mut out:=AgentModelCatalog{};if value !is map[string]json2.Any {return error("expected AgentModelCatalog object")}
raw_provider:=j_get(value,"provider") or {return error("missing AgentModelCatalog.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
raw_config:=j_get(value,"config") or {return error("missing AgentModelCatalog.config")}
value_config:=decode_array_agent_config_option(&raw_config) or {return err}
out.config=value_config
raw_thought_levels:=j_get(value,"thoughtLevels") or {return error("missing AgentModelCatalog.thoughtLevels")}
value_thought_levels:=decode_map_array_agent_config_option(&raw_thought_levels) or {return err}
out.thought_levels=value_thought_levels
raw_refreshing:=j_get(value,"refreshing") or {return error("missing AgentModelCatalog.refreshing")}
value_refreshing:=decode_bool(&raw_refreshing) or {return err}
out.refreshing=value_refreshing
if raw_refreshed_at_ms:=j_get(value,"refreshedAtMs") {
value_refreshed_at_ms:=decode_opt_f64(&raw_refreshed_at_ms) or {return err}
out.refreshed_at_ms=value_refreshed_at_ms.value
}
if raw_retry_at_ms:=j_get(value,"retryAtMs") {
value_retry_at_ms:=decode_opt_f64(&raw_retry_at_ms) or {return err}
out.retry_at_ms=value_retry_at_ms.value
}
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
return out}

fn encode_agent_model_pricing(value &AgentModelPricing) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.cost_tier {j_insert(mut out,"costTier",encode_string(&item))}else{j_insert(mut out,"costTier",j_null())}
if item:=value.multiplier {j_insert(mut out,"multiplier",encode_f64(&item))}else{j_insert(mut out,"multiplier",j_null())}
j_insert(mut out,"tiers",encode_map_agent_token_pricing(&value.tiers))
return json2.Any(out)}
fn decode_agent_model_pricing(value &json2.Any) !AgentModelPricing {mut out:=AgentModelPricing{};if value !is map[string]json2.Any {return error("expected AgentModelPricing object")}
if raw_cost_tier:=j_get(value,"costTier") {
value_cost_tier:=decode_opt_string(&raw_cost_tier) or {return err}
out.cost_tier=value_cost_tier.value
}
if raw_multiplier:=j_get(value,"multiplier") {
value_multiplier:=decode_opt_f64(&raw_multiplier) or {return err}
out.multiplier=value_multiplier.value
}
if raw_tiers:=j_get(value,"tiers") {
value_tiers:=decode_map_agent_token_pricing(&raw_tiers) or {return err}
out.tiers=value_tiers
}
return out}

fn encode_agent_permission_option(value &AgentPermissionOption) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"kind",encode_string(&value.kind))
return json2.Any(out)}
fn decode_agent_permission_option(value &json2.Any) !AgentPermissionOption {mut out:=AgentPermissionOption{};if value !is map[string]json2.Any {return error("expected AgentPermissionOption object")}
raw_id:=j_get(value,"id") or {return error("missing AgentPermissionOption.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_name:=j_get(value,"name") or {return error("missing AgentPermissionOption.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_kind:=j_get(value,"kind") or {return error("missing AgentPermissionOption.kind")}
value_kind:=decode_string(&raw_kind) or {return err}
out.kind=value_kind
return out}

fn encode_agent_plan_item(value &AgentPlanItem) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"content",encode_string(&value.content))
j_insert(mut out,"status",encode_string(&value.status))
return json2.Any(out)}
fn decode_agent_plan_item(value &json2.Any) !AgentPlanItem {mut out:=AgentPlanItem{};if value !is map[string]json2.Any {return error("expected AgentPlanItem object")}
raw_content:=j_get(value,"content") or {return error("missing AgentPlanItem.content")}
value_content:=decode_string(&raw_content) or {return err}
out.content=value_content
raw_status:=j_get(value,"status") or {return error("missing AgentPlanItem.status")}
value_status:=decode_string(&raw_status) or {return err}
out.status=value_status
return out}

fn encode_agent_probe(value &AgentProbe) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"provider",encode_string(&value.provider))
if item:=value.name {j_insert(mut out,"name",encode_string(&item))}else{j_insert(mut out,"name",j_null())}
if item:=value.version {j_insert(mut out,"version",encode_string(&item))}else{j_insert(mut out,"version",j_null())}
j_insert(mut out,"protocol",encode_string(&value.protocol))
j_insert(mut out,"capabilities",encode_agent_capabilities(&value.capabilities))
j_insert(mut out,"authMethods",encode_array_string(&value.auth_methods))
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
return json2.Any(out)}
fn decode_agent_probe(value &json2.Any) !AgentProbe {mut out:=AgentProbe{};if value !is map[string]json2.Any {return error("expected AgentProbe object")}
raw_provider:=j_get(value,"provider") or {return error("missing AgentProbe.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
if raw_name:=j_get(value,"name") {
value_name:=decode_opt_string(&raw_name) or {return err}
out.name=value_name.value
}
if raw_version:=j_get(value,"version") {
value_version:=decode_opt_string(&raw_version) or {return err}
out.version=value_version.value
}
raw_protocol:=j_get(value,"protocol") or {return error("missing AgentProbe.protocol")}
value_protocol:=decode_string(&raw_protocol) or {return err}
out.protocol=value_protocol
raw_capabilities:=j_get(value,"capabilities") or {return error("missing AgentProbe.capabilities")}
value_capabilities:=decode_agent_capabilities(&raw_capabilities) or {return err}
out.capabilities=value_capabilities
raw_auth_methods:=j_get(value,"authMethods") or {return error("missing AgentProbe.authMethods")}
value_auth_methods:=decode_array_string(&raw_auth_methods) or {return err}
out.auth_methods=value_auth_methods
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
return out}

fn encode_agent_prompt(value &AgentPrompt) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"text",encode_string(&value.text))
j_insert(mut out,"files",encode_array_string(&value.files))
j_insert(mut out,"images",encode_array_agent_image(&value.images))
return json2.Any(out)}
fn decode_agent_prompt(value &json2.Any) !AgentPrompt {mut out:=AgentPrompt{};if value !is map[string]json2.Any {return error("expected AgentPrompt object")}
raw_text:=j_get(value,"text") or {return error("missing AgentPrompt.text")}
value_text:=decode_string(&raw_text) or {return err}
out.text=value_text
raw_files:=j_get(value,"files") or {return error("missing AgentPrompt.files")}
value_files:=decode_array_string(&raw_files) or {return err}
out.files=value_files
raw_images:=j_get(value,"images") or {return error("missing AgentPrompt.images")}
value_images:=decode_array_agent_image(&raw_images) or {return err}
out.images=value_images
return out}

fn encode_agent_provider(value &AgentProvider) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"command",encode_string(&value.command))
j_insert(mut out,"program",encode_string(&value.program))
j_insert(mut out,"args",encode_array_string(&value.args))
if item:=value.additional_args {j_insert(mut out,"additionalArgs",encode_array_string(&item))}
if item:=value.default_program {j_insert(mut out,"defaultProgram",encode_string(&item))}else{j_insert(mut out,"defaultProgram",j_null())}
j_insert(mut out,"defaultArgs",encode_array_string(&value.default_args))
if item:=value.login_hint {j_insert(mut out,"loginHint",encode_string(&item))}else{j_insert(mut out,"loginHint",j_null())}
j_insert(mut out,"commandOverridden",encode_bool(&value.command_overridden))
j_insert(mut out,"commandEditable",encode_bool(&value.command_editable))
if item:=value.command_read_only_reason {j_insert(mut out,"commandReadOnlyReason",encode_agent_command_read_only_reason(&item))}else{j_insert(mut out,"commandReadOnlyReason",j_null())}
j_insert(mut out,"installed",encode_bool(&value.installed))
j_insert(mut out,"canSignIn",encode_bool(&value.can_sign_in))
j_insert(mut out,"canCheckCliUpdate",encode_bool(&value.can_check_cli_update))
j_insert(mut out,"env",encode_map_string(&value.env))
j_insert(mut out,"config",encode_array_agent_config_option(&value.config))
j_insert(mut out,"thoughtLevels",encode_map_array_agent_config_option(&value.thought_levels))
j_insert(mut out,"commands",encode_array_agent_command(&value.commands))
j_insert(mut out,"source",encode_agent_source(&value.source))
return json2.Any(out)}
fn decode_agent_provider(value &json2.Any) !AgentProvider {mut out:=AgentProvider{};if value !is map[string]json2.Any {return error("expected AgentProvider object")}
raw_id:=j_get(value,"id") or {return error("missing AgentProvider.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_name:=j_get(value,"name") or {return error("missing AgentProvider.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_command:=j_get(value,"command") or {return error("missing AgentProvider.command")}
value_command:=decode_string(&raw_command) or {return err}
out.command=value_command
raw_program:=j_get(value,"program") or {return error("missing AgentProvider.program")}
value_program:=decode_string(&raw_program) or {return err}
out.program=value_program
raw_args:=j_get(value,"args") or {return error("missing AgentProvider.args")}
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
if raw_additional_args:=j_get(value,"additionalArgs") {
value_additional_args:=decode_opt_array_string(&raw_additional_args) or {return err}
out.additional_args=value_additional_args.value
}
if raw_default_program:=j_get(value,"defaultProgram") {
value_default_program:=decode_opt_string(&raw_default_program) or {return err}
out.default_program=value_default_program.value
}
raw_default_args:=j_get(value,"defaultArgs") or {return error("missing AgentProvider.defaultArgs")}
value_default_args:=decode_array_string(&raw_default_args) or {return err}
out.default_args=value_default_args
if raw_login_hint:=j_get(value,"loginHint") {
value_login_hint:=decode_opt_string(&raw_login_hint) or {return err}
out.login_hint=value_login_hint.value
}
raw_command_overridden:=j_get(value,"commandOverridden") or {return error("missing AgentProvider.commandOverridden")}
value_command_overridden:=decode_bool(&raw_command_overridden) or {return err}
out.command_overridden=value_command_overridden
raw_command_editable:=j_get(value,"commandEditable") or {return error("missing AgentProvider.commandEditable")}
value_command_editable:=decode_bool(&raw_command_editable) or {return err}
out.command_editable=value_command_editable
if raw_command_read_only_reason:=j_get(value,"commandReadOnlyReason") {
value_command_read_only_reason:=decode_opt_agent_command_read_only_reason(&raw_command_read_only_reason) or {return err}
out.command_read_only_reason=value_command_read_only_reason.value
}
raw_installed:=j_get(value,"installed") or {return error("missing AgentProvider.installed")}
value_installed:=decode_bool(&raw_installed) or {return err}
out.installed=value_installed
if raw_can_sign_in:=j_get(value,"canSignIn") {
value_can_sign_in:=decode_bool(&raw_can_sign_in) or {return err}
out.can_sign_in=value_can_sign_in
}
if raw_can_check_cli_update:=j_get(value,"canCheckCliUpdate") {
value_can_check_cli_update:=decode_bool(&raw_can_check_cli_update) or {return err}
out.can_check_cli_update=value_can_check_cli_update
}
raw_env:=j_get(value,"env") or {return error("missing AgentProvider.env")}
value_env:=decode_map_string(&raw_env) or {return err}
out.env=value_env
raw_config:=j_get(value,"config") or {return error("missing AgentProvider.config")}
value_config:=decode_array_agent_config_option(&raw_config) or {return err}
out.config=value_config
if raw_thought_levels:=j_get(value,"thoughtLevels") {
value_thought_levels:=decode_map_array_agent_config_option(&raw_thought_levels) or {return err}
out.thought_levels=value_thought_levels
}
raw_commands:=j_get(value,"commands") or {return error("missing AgentProvider.commands")}
value_commands:=decode_array_agent_command(&raw_commands) or {return err}
out.commands=value_commands
raw_source:=j_get(value,"source") or {return error("missing AgentProvider.source")}
value_source:=decode_agent_source(&raw_source) or {return err}
out.source=value_source
return out}

fn encode_agent_provider_memory_policy(value &AgentProviderMemoryPolicy) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"autoMemory",encode_auto_memory_mode(&value.auto_memory))
return json2.Any(out)}
fn decode_agent_provider_memory_policy(value &json2.Any) !AgentProviderMemoryPolicy {mut out:=AgentProviderMemoryPolicy{};if value !is map[string]json2.Any {return error("expected AgentProviderMemoryPolicy object")}
if raw_auto_memory:=j_get(value,"autoMemory") {
value_auto_memory:=decode_auto_memory_mode(&raw_auto_memory) or {return err}
out.auto_memory=value_auto_memory
}
return out}

fn encode_agent_question(value &AgentQuestion) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.answer_key {j_insert(mut out,"answerKey",encode_string(&item))}else{j_insert(mut out,"answerKey",j_null())}
j_insert(mut out,"header",encode_string(&value.header))
j_insert(mut out,"question",encode_string(&value.question))
j_insert(mut out,"multiSelect",encode_bool(&value.multi_select))
j_insert(mut out,"options",encode_array_agent_question_option(&value.options))
return json2.Any(out)}
fn decode_agent_question(value &json2.Any) !AgentQuestion {mut out:=AgentQuestion{};if value !is map[string]json2.Any {return error("expected AgentQuestion object")}
if raw_answer_key:=j_get(value,"answerKey") {
value_answer_key:=decode_opt_string(&raw_answer_key) or {return err}
out.answer_key=value_answer_key.value
}
if raw_header:=j_get(value,"header") {
value_header:=decode_string(&raw_header) or {return err}
out.header=value_header
}
raw_question:=j_get(value,"question") or {return error("missing AgentQuestion.question")}
value_question:=decode_string(&raw_question) or {return err}
out.question=value_question
if raw_multi_select:=j_get(value,"multiSelect") {
value_multi_select:=decode_bool(&raw_multi_select) or {return err}
out.multi_select=value_multi_select
}
raw_options:=j_get(value,"options") or {return error("missing AgentQuestion.options")}
value_options:=decode_array_agent_question_option(&raw_options) or {return err}
out.options=value_options
return out}

fn encode_agent_question_option(value &AgentQuestionOption) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"label",encode_string(&value.label))
j_insert(mut out,"description",encode_string(&value.description))
if item:=value.preview {j_insert(mut out,"preview",encode_string(&item))}else{j_insert(mut out,"preview",j_null())}
return json2.Any(out)}
fn decode_agent_question_option(value &json2.Any) !AgentQuestionOption {mut out:=AgentQuestionOption{};if value !is map[string]json2.Any {return error("expected AgentQuestionOption object")}
raw_label:=j_get(value,"label") or {return error("missing AgentQuestionOption.label")}
value_label:=decode_string(&raw_label) or {return err}
out.label=value_label
if raw_description:=j_get(value,"description") {
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
}
if raw_preview:=j_get(value,"preview") {
value_preview:=decode_opt_string(&raw_preview) or {return err}
out.preview=value_preview.value
}
return out}

fn encode_agent_queued(value &AgentQueued) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"prompt",encode_agent_prompt(&value.prompt))
return json2.Any(out)}
fn decode_agent_queued(value &json2.Any) !AgentQueued {mut out:=AgentQueued{};if value !is map[string]json2.Any {return error("expected AgentQueued object")}
raw_id:=j_get(value,"id") or {return error("missing AgentQueued.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_prompt:=j_get(value,"prompt") or {return error("missing AgentQueued.prompt")}
value_prompt:=decode_agent_prompt(&raw_prompt) or {return err}
out.prompt=value_prompt
return out}

fn encode_agent_recovery_report(value &AgentRecoveryReport) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"instanceId",encode_string(&value.instance_id))
j_insert(mut out,"firstReconcile",encode_bool(&value.first_reconcile))
j_insert(mut out,"autoResumed",encode_array_string(&value.auto_resumed))
j_insert(mut out,"interrupted",encode_array_string(&value.interrupted))
return json2.Any(out)}
fn decode_agent_recovery_report(value &json2.Any) !AgentRecoveryReport {mut out:=AgentRecoveryReport{};if value !is map[string]json2.Any {return error("expected AgentRecoveryReport object")}
raw_instance_id:=j_get(value,"instanceId") or {return error("missing AgentRecoveryReport.instanceId")}
value_instance_id:=decode_string(&raw_instance_id) or {return err}
out.instance_id=value_instance_id
raw_first_reconcile:=j_get(value,"firstReconcile") or {return error("missing AgentRecoveryReport.firstReconcile")}
value_first_reconcile:=decode_bool(&raw_first_reconcile) or {return err}
out.first_reconcile=value_first_reconcile
raw_auto_resumed:=j_get(value,"autoResumed") or {return error("missing AgentRecoveryReport.autoResumed")}
value_auto_resumed:=decode_array_string(&raw_auto_resumed) or {return err}
out.auto_resumed=value_auto_resumed
raw_interrupted:=j_get(value,"interrupted") or {return error("missing AgentRecoveryReport.interrupted")}
value_interrupted:=decode_array_string(&raw_interrupted) or {return err}
out.interrupted=value_interrupted
return out}

fn encode_agent_retry(value &AgentRetry) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"attempt",encode_u32(&value.attempt))
if item:=value.max_retries {j_insert(mut out,"maxRetries",encode_u32(&item))}else{j_insert(mut out,"maxRetries",j_null())}
j_insert(mut out,"retryAtMs",encode_f64(&value.retry_at_ms))
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
if item:=value.deadline_ms {j_insert(mut out,"deadlineMs",encode_f64(&item))}
return json2.Any(out)}
fn decode_agent_retry(value &json2.Any) !AgentRetry {mut out:=AgentRetry{};if value !is map[string]json2.Any {return error("expected AgentRetry object")}
raw_attempt:=j_get(value,"attempt") or {return error("missing AgentRetry.attempt")}
value_attempt:=decode_u32(&raw_attempt) or {return err}
out.attempt=value_attempt
if raw_max_retries:=j_get(value,"maxRetries") {
value_max_retries:=decode_opt_u32(&raw_max_retries) or {return err}
out.max_retries=value_max_retries.value
}
raw_retry_at_ms:=j_get(value,"retryAtMs") or {return error("missing AgentRetry.retryAtMs")}
value_retry_at_ms:=decode_f64(&raw_retry_at_ms) or {return err}
out.retry_at_ms=value_retry_at_ms
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
if raw_deadline_ms:=j_get(value,"deadlineMs") {
value_deadline_ms:=decode_opt_f64(&raw_deadline_ms) or {return err}
out.deadline_ms=value_deadline_ms.value
}
return out}

fn encode_agent_session_stats(value &AgentSessionStats) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.tokens {j_insert(mut out,"tokens",encode_agent_tokens(&item))}else{j_insert(mut out,"tokens",j_null())}
j_insert(mut out,"compressions",encode_u32(&value.compressions))
return json2.Any(out)}
fn decode_agent_session_stats(value &json2.Any) !AgentSessionStats {mut out:=AgentSessionStats{};if value !is map[string]json2.Any {return error("expected AgentSessionStats object")}
if raw_tokens:=j_get(value,"tokens") {
value_tokens:=decode_opt_agent_tokens(&raw_tokens) or {return err}
out.tokens=value_tokens.value
}
if raw_compressions:=j_get(value,"compressions") {
value_compressions:=decode_u32(&raw_compressions) or {return err}
out.compressions=value_compressions
}
return out}

fn encode_agent_shutdown_reason(value &AgentShutdownReason) json2.Any {return json2.Any(match *value {.window_close {"windowClose"}.quit {"quit"}.restart {"restart"}.backend_upgrade {"backendUpgrade"}.backend_stop {"backendStop"}})}
fn decode_agent_shutdown_reason(value &json2.Any) !AgentShutdownReason {s:=j_string(value) or {return error("expected AgentShutdownReason")};return match s {"windowClose" {.window_close}"quit" {.quit}"restart" {.restart}"backendUpgrade" {.backend_upgrade}"backendStop" {.backend_stop}else{return error("unknown AgentShutdownReason: ${s}")}}}

fn encode_agent_skill(value &AgentSkill) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"description",encode_string(&value.description))
if item:=value.hint {j_insert(mut out,"hint",encode_string(&item))}
j_insert(mut out,"path",encode_string(&value.path))
j_insert(mut out,"source",encode_agent_skill_source(&value.source))
if value.also_in.len>0 {j_insert(mut out,"alsoIn",encode_array_agent_skill_source(&value.also_in))}
j_insert(mut out,"userInvocable",encode_bool(&value.user_invocable))
j_insert(mut out,"disableModelInvocation",encode_bool(&value.disable_model_invocation))
j_insert(mut out,"contextFork",encode_bool(&value.context_fork))
if value.paths.len>0 {j_insert(mut out,"paths",encode_array_string(&value.paths))}
j_insert(mut out,"valid",encode_bool(&value.valid))
j_insert(mut out,"warnings",encode_array_string(&value.warnings))
return json2.Any(out)}
fn decode_agent_skill(value &json2.Any) !AgentSkill {mut out:=AgentSkill{};if value !is map[string]json2.Any {return error("expected AgentSkill object")}
raw_name:=j_get(value,"name") or {return error("missing AgentSkill.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_description:=j_get(value,"description") or {return error("missing AgentSkill.description")}
value_description:=decode_string(&raw_description) or {return err}
out.description=value_description
if raw_hint:=j_get(value,"hint") {
value_hint:=decode_opt_string(&raw_hint) or {return err}
out.hint=value_hint.value
}
raw_path:=j_get(value,"path") or {return error("missing AgentSkill.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
raw_source:=j_get(value,"source") or {return error("missing AgentSkill.source")}
value_source:=decode_agent_skill_source(&raw_source) or {return err}
out.source=value_source
if raw_also_in:=j_get(value,"alsoIn") {
value_also_in:=decode_array_agent_skill_source(&raw_also_in) or {return err}
out.also_in=value_also_in
}
if raw_user_invocable:=j_get(value,"userInvocable") {
value_user_invocable:=decode_bool(&raw_user_invocable) or {return err}
out.user_invocable=value_user_invocable
}
if raw_disable_model_invocation:=j_get(value,"disableModelInvocation") {
value_disable_model_invocation:=decode_bool(&raw_disable_model_invocation) or {return err}
out.disable_model_invocation=value_disable_model_invocation
}
if raw_context_fork:=j_get(value,"contextFork") {
value_context_fork:=decode_bool(&raw_context_fork) or {return err}
out.context_fork=value_context_fork
}
if raw_paths:=j_get(value,"paths") {
value_paths:=decode_array_string(&raw_paths) or {return err}
out.paths=value_paths
}
raw_valid:=j_get(value,"valid") or {return error("missing AgentSkill.valid")}
value_valid:=decode_bool(&raw_valid) or {return err}
out.valid=value_valid
raw_warnings:=j_get(value,"warnings") or {return error("missing AgentSkill.warnings")}
value_warnings:=decode_array_string(&raw_warnings) or {return err}
out.warnings=value_warnings
return out}

fn encode_agent_skill_mode(value &AgentSkillMode) json2.Any {return json2.Any(match *value {.auto {"auto"}.slash_only {"slashOnly"}.off {"off"}})}
fn decode_agent_skill_mode(value &json2.Any) !AgentSkillMode {s:=j_string(value) or {return error("expected AgentSkillMode")};return match s {"auto" {.auto}"slashOnly" {.slash_only}"off" {.off}else{return error("unknown AgentSkillMode: ${s}")}}}

fn encode_agent_skill_origin(value &AgentSkillOrigin) json2.Any {return json2.Any(match *value {.none {"none"}.session {"session"}.workspace {"workspace"}.user {"user"}.trust {"trust"}})}
fn decode_agent_skill_origin(value &json2.Any) !AgentSkillOrigin {s:=j_string(value) or {return error("expected AgentSkillOrigin")};return match s {"none" {.none}"session" {.session}"workspace" {.workspace}"user" {.user}"trust" {.trust}else{return error("unknown AgentSkillOrigin: ${s}")}}}

fn encode_agent_skill_policy(value &AgentSkillPolicy) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"mode",encode_agent_skill_mode(&value.mode))
return json2.Any(out)}
fn decode_agent_skill_policy(value &json2.Any) !AgentSkillPolicy {mut out:=AgentSkillPolicy{};if value !is map[string]json2.Any {return error("expected AgentSkillPolicy object")}
if raw_mode:=j_get(value,"mode") {
value_mode:=decode_agent_skill_mode(&raw_mode) or {return err}
out.mode=value_mode
}
return out}

fn encode_agent_skill_source(value &AgentSkillSource) json2.Any {return json2.Any(match *value {.workspace {"workspace"}.user {"user"}.plugin {"plugin"}.claude_workspace {"claudeWorkspace"}.claude_user {"claudeUser"}.github_workspace {"githubWorkspace"}.copilot_user {"copilotUser"}.codex_workspace {"codexWorkspace"}.codex_user {"codexUser"}.cursor_workspace {"cursorWorkspace"}.cursor_user {"cursorUser"}})}
fn decode_agent_skill_source(value &json2.Any) !AgentSkillSource {s:=j_string(value) or {return error("expected AgentSkillSource")};return match s {"workspace" {.workspace}"user" {.user}"plugin" {.plugin}"claudeWorkspace" {.claude_workspace}"claudeUser" {.claude_user}"githubWorkspace" {.github_workspace}"copilotUser" {.copilot_user}"codexWorkspace" {.codex_workspace}"codexUser" {.codex_user}"cursorWorkspace" {.cursor_workspace}"cursorUser" {.cursor_user}else{return error("unknown AgentSkillSource: ${s}")}}}

fn encode_agent_skill_state(value &AgentSkillState) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"skill",encode_agent_skill(&value.skill))
j_insert(mut out,"mode",encode_agent_skill_mode(&value.mode))
j_insert(mut out,"origin",encode_agent_skill_origin(&value.origin))
return json2.Any(out)}
fn decode_agent_skill_state(value &json2.Any) !AgentSkillState {mut out:=AgentSkillState{};if value !is map[string]json2.Any {return error("expected AgentSkillState object")}
raw_skill:=j_get(value,"skill") or {return error("missing AgentSkillState.skill")}
value_skill:=decode_agent_skill(&raw_skill) or {return err}
out.skill=value_skill
raw_mode:=j_get(value,"mode") or {return error("missing AgentSkillState.mode")}
value_mode:=decode_agent_skill_mode(&raw_mode) or {return err}
out.mode=value_mode
raw_origin:=j_get(value,"origin") or {return error("missing AgentSkillState.origin")}
value_origin:=decode_agent_skill_origin(&raw_origin) or {return err}
out.origin=value_origin
return out}

fn encode_agent_source(value &AgentSource) json2.Any {return match value {
AgentSourceBuiltin {mut out:=encode_agent_source_builtin(value);j_put(mut out,"kind",json2.Any("builtin"));out}
AgentSourceCustom {mut out:=encode_agent_source_custom(value);j_put(mut out,"kind",json2.Any("custom"));out}
AgentSourceRegistry {mut out:=encode_agent_source_registry(value);j_put(mut out,"kind",json2.Any("registry"));out}
}}
fn decode_agent_source(value &json2.Any) !AgentSource {tag:=j_text(value,"kind") or {return error("missing AgentSource tag")};return match tag {
"builtin" {result:=decode_agent_source_builtin(value) or {return err};AgentSource(result)}
"custom" {result:=decode_agent_source_custom(value) or {return err};AgentSource(result)}
"registry" {result:=decode_agent_source_registry(value) or {return err};AgentSource(result)}
else{return error("unknown AgentSource tag: ${tag}")}
}}

fn encode_agent_source_builtin(value &AgentSourceBuiltin) json2.Any {mut out:=map[string]json2.Any{}
return json2.Any(out)}
fn decode_agent_source_builtin(value &json2.Any) !AgentSourceBuiltin {mut out:=AgentSourceBuiltin{};if value !is map[string]json2.Any {return error("expected AgentSourceBuiltin object")}
return out}

fn encode_agent_source_custom(value &AgentSourceCustom) json2.Any {mut out:=map[string]json2.Any{}
return json2.Any(out)}
fn decode_agent_source_custom(value &json2.Any) !AgentSourceCustom {mut out:=AgentSourceCustom{};if value !is map[string]json2.Any {return error("expected AgentSourceCustom object")}
return out}

fn encode_agent_source_registry(value &AgentSourceRegistry) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"version",encode_string(&value.version))
if item:=value.update {j_insert(mut out,"update",encode_string(&item))}else{j_insert(mut out,"update",j_null())}
return json2.Any(out)}
fn decode_agent_source_registry(value &json2.Any) !AgentSourceRegistry {mut out:=AgentSourceRegistry{};if value !is map[string]json2.Any {return error("expected AgentSourceRegistry object")}
raw_version:=j_get(value,"version") or {return error("missing AgentSourceRegistry.version")}
value_version:=decode_string(&raw_version) or {return err}
out.version=value_version
if raw_update:=j_get(value,"update") {
value_update:=decode_opt_string(&raw_update) or {return err}
out.update=value_update.value
}
return out}

fn encode_agent_status(value &AgentStatus) json2.Any {return json2.Any(match *value {.starting {"starting"}.running {"running"}.needs_input {"needsInput"}.ready {"ready"}.failed {"failed"}.limited {"limited"}.archived {"archived"}})}
fn decode_agent_status(value &json2.Any) !AgentStatus {s:=j_string(value) or {return error("expected AgentStatus")};return match s {"starting" {.starting}"running" {.running}"needsInput" {.needs_input}"ready" {.ready}"failed" {.failed}"limited" {.limited}"archived" {.archived}else{return error("unknown AgentStatus: ${s}")}}}

fn encode_agent_subagent_status(value &AgentSubagentStatus) json2.Any {return json2.Any(match *value {.running {"running"}.needs_input {"needsInput"}.done {"done"}.cancelled {"cancelled"}.failed {"failed"}})}
fn decode_agent_subagent_status(value &json2.Any) !AgentSubagentStatus {s:=j_string(value) or {return error("expected AgentSubagentStatus")};return match s {"running" {.running}"needsInput" {.needs_input}"done" {.done}"cancelled" {.cancelled}"failed" {.failed}else{return error("unknown AgentSubagentStatus: ${s}")}}}

fn encode_agent_task(value &AgentTask) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.project_root {j_insert(mut out,"projectRoot",encode_string(&item))}else{j_insert(mut out,"projectRoot",j_null())}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"title",encode_string(&value.title))
j_insert(mut out,"provider",encode_string(&value.provider))
if item:=value.model {j_insert(mut out,"model",encode_string(&item))}else{j_insert(mut out,"model",j_null())}
j_insert(mut out,"status",encode_agent_status(&value.status))
j_insert(mut out,"isolation",encode_isolation(&value.isolation))
j_insert(mut out,"cwd",encode_string(&value.cwd))
if item:=value.branch {j_insert(mut out,"branch",encode_string(&item))}else{j_insert(mut out,"branch",j_null())}
if item:=value.base {j_insert(mut out,"base",encode_string(&item))}else{j_insert(mut out,"base",j_null())}
if item:=value.base_commit {j_insert(mut out,"baseCommit",encode_string(&item))}else{j_insert(mut out,"baseCommit",j_null())}
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
j_insert(mut out,"createdMs",encode_f64(&value.created_ms))
j_insert(mut out,"updatedMs",encode_f64(&value.updated_ms))
j_insert(mut out,"config",encode_array_agent_config_option(&value.config))
j_insert(mut out,"commands",encode_array_agent_command(&value.commands))
if item:=value.usage {j_insert(mut out,"usage",encode_agent_usage(&item))}else{j_insert(mut out,"usage",j_null())}
j_insert(mut out,"queue",encode_array_agent_queued(&value.queue))
j_insert(mut out,"capabilities",encode_agent_capabilities(&value.capabilities))
if item:=value.resets_ms {j_insert(mut out,"resetsMs",encode_f64(&item))}else{j_insert(mut out,"resetsMs",j_null())}
if item:=value.retry {j_insert(mut out,"retry",encode_agent_retry(&item))}else{j_insert(mut out,"retry",j_null())}
j_insert(mut out,"background",encode_array_agent_background_task(&value.background))
if value.mcp_overrides.len>0 {j_insert(mut out,"mcpOverrides",encode_map_bool(&value.mcp_overrides))}
if value.skill_overrides.len>0 {j_insert(mut out,"skillOverrides",encode_map_agent_skill_mode(&value.skill_overrides))}
if item:=value.memory_overrides {j_insert(mut out,"memoryOverrides",encode_agent_memory_overrides(&item))}
j_insert(mut out,"stats",encode_agent_session_stats(&value.stats))
if item:=value.interrupted {j_insert(mut out,"interrupted",encode_agent_interrupted(&item))}
if value.unread {j_insert(mut out,"unread",encode_bool(&value.unread))}
if item:=value.recovery_window_mins {j_insert(mut out,"recoveryWindowMins",encode_u32(&item))}
return json2.Any(out)}
fn decode_agent_task(value &json2.Any) !AgentTask {mut out:=AgentTask{};if value !is map[string]json2.Any {return error("expected AgentTask object")}
if raw_project_root:=j_get(value,"projectRoot") {
value_project_root:=decode_opt_string(&raw_project_root) or {return err}
out.project_root=value_project_root.value
}
raw_id:=j_get(value,"id") or {return error("missing AgentTask.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_title:=j_get(value,"title") or {return error("missing AgentTask.title")}
value_title:=decode_string(&raw_title) or {return err}
out.title=value_title
raw_provider:=j_get(value,"provider") or {return error("missing AgentTask.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
if raw_model:=j_get(value,"model") {
value_model:=decode_opt_string(&raw_model) or {return err}
out.model=value_model.value
}
raw_status:=j_get(value,"status") or {return error("missing AgentTask.status")}
value_status:=decode_agent_status(&raw_status) or {return err}
out.status=value_status
raw_isolation:=j_get(value,"isolation") or {return error("missing AgentTask.isolation")}
value_isolation:=decode_isolation(&raw_isolation) or {return err}
out.isolation=value_isolation
raw_cwd:=j_get(value,"cwd") or {return error("missing AgentTask.cwd")}
value_cwd:=decode_string(&raw_cwd) or {return err}
out.cwd=value_cwd
if raw_branch:=j_get(value,"branch") {
value_branch:=decode_opt_string(&raw_branch) or {return err}
out.branch=value_branch.value
}
if raw_base:=j_get(value,"base") {
value_base:=decode_opt_string(&raw_base) or {return err}
out.base=value_base.value
}
if raw_base_commit:=j_get(value,"baseCommit") {
value_base_commit:=decode_opt_string(&raw_base_commit) or {return err}
out.base_commit=value_base_commit.value
}
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
raw_created_ms:=j_get(value,"createdMs") or {return error("missing AgentTask.createdMs")}
value_created_ms:=decode_f64(&raw_created_ms) or {return err}
out.created_ms=value_created_ms
raw_updated_ms:=j_get(value,"updatedMs") or {return error("missing AgentTask.updatedMs")}
value_updated_ms:=decode_f64(&raw_updated_ms) or {return err}
out.updated_ms=value_updated_ms
raw_config:=j_get(value,"config") or {return error("missing AgentTask.config")}
value_config:=decode_array_agent_config_option(&raw_config) or {return err}
out.config=value_config
raw_commands:=j_get(value,"commands") or {return error("missing AgentTask.commands")}
value_commands:=decode_array_agent_command(&raw_commands) or {return err}
out.commands=value_commands
if raw_usage:=j_get(value,"usage") {
value_usage:=decode_opt_agent_usage(&raw_usage) or {return err}
out.usage=value_usage.value
}
raw_queue:=j_get(value,"queue") or {return error("missing AgentTask.queue")}
value_queue:=decode_array_agent_queued(&raw_queue) or {return err}
out.queue=value_queue
if raw_capabilities:=j_get(value,"capabilities") {
value_capabilities:=decode_agent_capabilities(&raw_capabilities) or {return err}
out.capabilities=value_capabilities
}
if raw_resets_ms:=j_get(value,"resetsMs") {
value_resets_ms:=decode_opt_f64(&raw_resets_ms) or {return err}
out.resets_ms=value_resets_ms.value
}
if raw_retry:=j_get(value,"retry") {
value_retry:=decode_opt_agent_retry(&raw_retry) or {return err}
out.retry=value_retry.value
}
if raw_background:=j_get(value,"background") {
value_background:=decode_array_agent_background_task(&raw_background) or {return err}
out.background=value_background
}
if raw_mcp_overrides:=j_get(value,"mcpOverrides") {
value_mcp_overrides:=decode_map_bool(&raw_mcp_overrides) or {return err}
out.mcp_overrides=value_mcp_overrides
}
if raw_skill_overrides:=j_get(value,"skillOverrides") {
value_skill_overrides:=decode_map_agent_skill_mode(&raw_skill_overrides) or {return err}
out.skill_overrides=value_skill_overrides
}
if raw_memory_overrides:=j_get(value,"memoryOverrides") {
value_memory_overrides:=decode_opt_agent_memory_overrides(&raw_memory_overrides) or {return err}
out.memory_overrides=value_memory_overrides.value
}
if raw_stats:=j_get(value,"stats") {
value_stats:=decode_agent_session_stats(&raw_stats) or {return err}
out.stats=value_stats
}
if raw_interrupted:=j_get(value,"interrupted") {
value_interrupted:=decode_opt_agent_interrupted(&raw_interrupted) or {return err}
out.interrupted=value_interrupted.value
}
if raw_unread:=j_get(value,"unread") {
value_unread:=decode_bool(&raw_unread) or {return err}
out.unread=value_unread
}
if raw_recovery_window_mins:=j_get(value,"recoveryWindowMins") {
value_recovery_window_mins:=decode_opt_u32(&raw_recovery_window_mins) or {return err}
out.recovery_window_mins=value_recovery_window_mins.value
}
return out}

fn encode_agent_token_pricing(value &AgentTokenPricing) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"input",encode_f64(&value.input))
j_insert(mut out,"output",encode_f64(&value.output))
if item:=value.cache_read {j_insert(mut out,"cacheRead",encode_f64(&item))}else{j_insert(mut out,"cacheRead",j_null())}
if item:=value.cache_write {j_insert(mut out,"cacheWrite",encode_f64(&item))}else{j_insert(mut out,"cacheWrite",j_null())}
if item:=value.context_tokens {j_insert(mut out,"contextTokens",encode_u32(&item))}else{j_insert(mut out,"contextTokens",j_null())}
return json2.Any(out)}
fn decode_agent_token_pricing(value &json2.Any) !AgentTokenPricing {mut out:=AgentTokenPricing{};if value !is map[string]json2.Any {return error("expected AgentTokenPricing object")}
raw_input:=j_get(value,"input") or {return error("missing AgentTokenPricing.input")}
value_input:=decode_f64(&raw_input) or {return err}
out.input=value_input
raw_output:=j_get(value,"output") or {return error("missing AgentTokenPricing.output")}
value_output:=decode_f64(&raw_output) or {return err}
out.output=value_output
if raw_cache_read:=j_get(value,"cacheRead") {
value_cache_read:=decode_opt_f64(&raw_cache_read) or {return err}
out.cache_read=value_cache_read.value
}
if raw_cache_write:=j_get(value,"cacheWrite") {
value_cache_write:=decode_opt_f64(&raw_cache_write) or {return err}
out.cache_write=value_cache_write.value
}
if raw_context_tokens:=j_get(value,"contextTokens") {
value_context_tokens:=decode_opt_u32(&raw_context_tokens) or {return err}
out.context_tokens=value_context_tokens.value
}
return out}

fn encode_agent_tokens(value &AgentTokens) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"input",encode_u32(&value.input))
j_insert(mut out,"cached",encode_u32(&value.cached))
j_insert(mut out,"output",encode_u32(&value.output))
return json2.Any(out)}
fn decode_agent_tokens(value &json2.Any) !AgentTokens {mut out:=AgentTokens{};if value !is map[string]json2.Any {return error("expected AgentTokens object")}
raw_input:=j_get(value,"input") or {return error("missing AgentTokens.input")}
value_input:=decode_u32(&raw_input) or {return err}
out.input=value_input
raw_cached:=j_get(value,"cached") or {return error("missing AgentTokens.cached")}
value_cached:=decode_u32(&raw_cached) or {return err}
out.cached=value_cached
raw_output:=j_get(value,"output") or {return error("missing AgentTokens.output")}
value_output:=decode_u32(&raw_output) or {return err}
out.output=value_output
return out}

fn encode_agent_tool_diff(value &AgentToolDiff) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"path",encode_string(&value.path))
j_insert(mut out,"added",encode_u32(&value.added))
j_insert(mut out,"removed",encode_u32(&value.removed))
return json2.Any(out)}
fn decode_agent_tool_diff(value &json2.Any) !AgentToolDiff {mut out:=AgentToolDiff{};if value !is map[string]json2.Any {return error("expected AgentToolDiff object")}
raw_path:=j_get(value,"path") or {return error("missing AgentToolDiff.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
raw_added:=j_get(value,"added") or {return error("missing AgentToolDiff.added")}
value_added:=decode_u32(&raw_added) or {return err}
out.added=value_added
raw_removed:=j_get(value,"removed") or {return error("missing AgentToolDiff.removed")}
value_removed:=decode_u32(&raw_removed) or {return err}
out.removed=value_removed
return out}

fn encode_agent_tool_status(value &AgentToolStatus) json2.Any {return json2.Any(match *value {.pending {"pending"}.running {"running"}.completed {"completed"}.failed {"failed"}})}
fn decode_agent_tool_status(value &json2.Any) !AgentToolStatus {s:=j_string(value) or {return error("expected AgentToolStatus")};return match s {"pending" {.pending}"running" {.running}"completed" {.completed}"failed" {.failed}else{return error("unknown AgentToolStatus: ${s}")}}}

fn encode_agent_usage(value &AgentUsage) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"used",encode_u32(&value.used))
j_insert(mut out,"size",encode_u32(&value.size))
if item:=value.cost {j_insert(mut out,"cost",encode_agent_cost(&item))}else{j_insert(mut out,"cost",j_null())}
return json2.Any(out)}
fn decode_agent_usage(value &json2.Any) !AgentUsage {mut out:=AgentUsage{};if value !is map[string]json2.Any {return error("expected AgentUsage object")}
raw_used:=j_get(value,"used") or {return error("missing AgentUsage.used")}
value_used:=decode_u32(&raw_used) or {return err}
out.used=value_used
raw_size:=j_get(value,"size") or {return error("missing AgentUsage.size")}
value_size:=decode_u32(&raw_size) or {return err}
out.size=value_size
if raw_cost:=j_get(value,"cost") {
value_cost:=decode_opt_agent_cost(&raw_cost) or {return err}
out.cost=value_cost.value
}
return out}

fn encode_auto_memory_mode(value &AutoMemoryMode) json2.Any {return json2.Any(match *value {.inherit {"inherit"}.read_write {"readWrite"}.read_only {"readOnly"}.off {"off"}})}
fn decode_auto_memory_mode(value &json2.Any) !AutoMemoryMode {s:=j_string(value) or {return error("expected AutoMemoryMode")};return match s {"inherit" {.inherit}"readWrite" {.read_write}"readOnly" {.read_only}"off" {.off}else{return error("unknown AutoMemoryMode: ${s}")}}}

fn encode_change_kind(value &ChangeKind) json2.Any {return json2.Any(match *value {.added {"added"}.modified {"modified"}.deleted {"deleted"}.renamed {"renamed"}.copied {"copied"}.untracked {"untracked"}.conflicted {"conflicted"}})}
fn decode_change_kind(value &json2.Any) !ChangeKind {s:=j_string(value) or {return error("expected ChangeKind")};return match s {"added" {.added}"modified" {.modified}"deleted" {.deleted}"renamed" {.renamed}"copied" {.copied}"untracked" {.untracked}"conflicted" {.conflicted}else{return error("unknown ChangeKind: ${s}")}}}

fn encode_copilot_auth_status(value &CopilotAuthStatus) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"authenticated",encode_bool(&value.authenticated))
if item:=value.login {j_insert(mut out,"login",encode_string(&item))}else{j_insert(mut out,"login",j_null())}
if item:=value.auth_type {j_insert(mut out,"authType",encode_string(&item))}else{j_insert(mut out,"authType",j_null())}
if item:=value.status_message {j_insert(mut out,"statusMessage",encode_string(&item))}else{j_insert(mut out,"statusMessage",j_null())}
j_insert(mut out,"ghInstalled",encode_bool(&value.gh_installed))
j_insert(mut out,"ghAccounts",encode_array_gh_auth_account(&value.gh_accounts))
return json2.Any(out)}
fn decode_copilot_auth_status(value &json2.Any) !CopilotAuthStatus {mut out:=CopilotAuthStatus{};if value !is map[string]json2.Any {return error("expected CopilotAuthStatus object")}
raw_authenticated:=j_get(value,"authenticated") or {return error("missing CopilotAuthStatus.authenticated")}
value_authenticated:=decode_bool(&raw_authenticated) or {return err}
out.authenticated=value_authenticated
if raw_login:=j_get(value,"login") {
value_login:=decode_opt_string(&raw_login) or {return err}
out.login=value_login.value
}
if raw_auth_type:=j_get(value,"authType") {
value_auth_type:=decode_opt_string(&raw_auth_type) or {return err}
out.auth_type=value_auth_type.value
}
if raw_status_message:=j_get(value,"statusMessage") {
value_status_message:=decode_opt_string(&raw_status_message) or {return err}
out.status_message=value_status_message.value
}
raw_gh_installed:=j_get(value,"ghInstalled") or {return error("missing CopilotAuthStatus.ghInstalled")}
value_gh_installed:=decode_bool(&raw_gh_installed) or {return err}
out.gh_installed=value_gh_installed
raw_gh_accounts:=j_get(value,"ghAccounts") or {return error("missing CopilotAuthStatus.ghAccounts")}
value_gh_accounts:=decode_array_gh_auth_account(&raw_gh_accounts) or {return err}
out.gh_accounts=value_gh_accounts
return out}

fn encode_create_agent_memory_input(value &CreateAgentMemoryInput) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"scope",encode_mcp_scope(&value.scope))
j_insert(mut out,"target",encode_agent_memory_create_target(&value.target))
j_insert(mut out,"name",encode_string(&value.name))
if item:=value.description {j_insert(mut out,"description",encode_string(&item))}else{j_insert(mut out,"description",j_null())}
j_insert(mut out,"paths",encode_array_string(&value.paths))
j_insert(mut out,"content",encode_string(&value.content))
return json2.Any(out)}
fn decode_create_agent_memory_input(value &json2.Any) !CreateAgentMemoryInput {mut out:=CreateAgentMemoryInput{};if value !is map[string]json2.Any {return error("expected CreateAgentMemoryInput object")}
raw_scope:=j_get(value,"scope") or {return error("missing CreateAgentMemoryInput.scope")}
value_scope:=decode_mcp_scope(&raw_scope) or {return err}
out.scope=value_scope
raw_target:=j_get(value,"target") or {return error("missing CreateAgentMemoryInput.target")}
value_target:=decode_agent_memory_create_target(&raw_target) or {return err}
out.target=value_target
if raw_name:=j_get(value,"name") {
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
}
if raw_description:=j_get(value,"description") {
value_description:=decode_opt_string(&raw_description) or {return err}
out.description=value_description.value
}
if raw_paths:=j_get(value,"paths") {
value_paths:=decode_array_string(&raw_paths) or {return err}
out.paths=value_paths
}
raw_content:=j_get(value,"content") or {return error("missing CreateAgentMemoryInput.content")}
value_content:=decode_string(&raw_content) or {return err}
out.content=value_content
return out}

fn encode_custom_agent_input(value &CustomAgentInput) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"command",encode_string(&value.command))
j_insert(mut out,"args",encode_array_string(&value.args))
j_insert(mut out,"env",encode_map_string(&value.env))
return json2.Any(out)}
fn decode_custom_agent_input(value &json2.Any) !CustomAgentInput {mut out:=CustomAgentInput{};if value !is map[string]json2.Any {return error("expected CustomAgentInput object")}
raw_id:=j_get(value,"id") or {return error("missing CustomAgentInput.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_name:=j_get(value,"name") or {return error("missing CustomAgentInput.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_command:=j_get(value,"command") or {return error("missing CustomAgentInput.command")}
value_command:=decode_string(&raw_command) or {return err}
out.command=value_command
if raw_args:=j_get(value,"args") {
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
}
if raw_env:=j_get(value,"env") {
value_env:=decode_map_string(&raw_env) or {return err}
out.env=value_env
}
return out}

fn encode_fork_start(value &ForkStart) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"source",encode_string(&value.source))
if item:=value.target {j_insert(mut out,"target",encode_string(&item))}
return json2.Any(out)}
fn decode_fork_start(value &json2.Any) !ForkStart {mut out:=ForkStart{};if value !is map[string]json2.Any {return error("expected ForkStart object")}
raw_source:=j_get(value,"source") or {return error("missing ForkStart.source")}
value_source:=decode_string(&raw_source) or {return err}
out.source=value_source
if raw_target:=j_get(value,"target") {
value_target:=decode_opt_string(&raw_target) or {return err}
out.target=value_target.value
}
return out}

fn encode_gh_auth_account(value &GhAuthAccount) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"login",encode_string(&value.login))
j_insert(mut out,"active",encode_bool(&value.active))
return json2.Any(out)}
fn decode_gh_auth_account(value &json2.Any) !GhAuthAccount {mut out:=GhAuthAccount{};if value !is map[string]json2.Any {return error("expected GhAuthAccount object")}
raw_login:=j_get(value,"login") or {return error("missing GhAuthAccount.login")}
value_login:=decode_string(&raw_login) or {return err}
out.login=value_login
raw_active:=j_get(value,"active") or {return error("missing GhAuthAccount.active")}
value_active:=decode_bool(&raw_active) or {return err}
out.active=value_active
return out}

fn encode_interruption_reason(value &InterruptionReason) json2.Any {return json2.Any(match *value {.window_close {"windowClose"}.quit {"quit"}.restart {"restart"}.backend_upgrade {"backendUpgrade"}.backend_stop {"backendStop"}.unexpected_exit {"unexpectedExit"}.network_timeout {"networkTimeout"}})}
fn decode_interruption_reason(value &json2.Any) !InterruptionReason {s:=j_string(value) or {return error("expected InterruptionReason")};return match s {"windowClose" {.window_close}"quit" {.quit}"restart" {.restart}"backendUpgrade" {.backend_upgrade}"backendStop" {.backend_stop}"unexpectedExit" {.unexpected_exit}"networkTimeout" {.network_timeout}else{return error("unknown InterruptionReason: ${s}")}}}

fn encode_isolation(value &Isolation) json2.Any {return json2.Any(match *value {.worktree {"worktree"}.local {"local"}})}
fn decode_isolation(value &json2.Any) !Isolation {s:=j_string(value) or {return error("expected Isolation")};return match s {"worktree" {.worktree}"local" {.local}else{return error("unknown Isolation: ${s}")}}}

fn encode_key_value(value &KeyValue) json2.Any {return json2.Any([json2.Any(value.key.clone()),json2.Any(value.value.clone())])}
fn decode_key_value(value &json2.Any) !KeyValue {if value !is []json2.Any{return error('expected pair')};if value.len!=2{return error('expected two pair elements')};first:=value[0];second:=value[1];key:=decode_string(&first) or {return err};item:=decode_string(&second) or {return err};return KeyValue{key:key,value:item}}

fn encode_known(value &Known) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"projectCommands",encode_map_array_agent_command(&value.commands))
j_insert(mut out,"projectCatalogs",encode_map_saved_catalog(&value.catalogs))
return json2.Any(out)}
fn decode_known(value &json2.Any) !Known {mut out:=Known{};if value !is map[string]json2.Any {return error("expected Known object")}
if raw_commands:=j_get(value,"projectCommands") {
value_commands:=decode_map_array_agent_command(&raw_commands) or {return err}
out.commands=value_commands
}
if raw_catalogs:=j_get(value,"projectCatalogs") {
value_catalogs:=decode_map_saved_catalog(&raw_catalogs) or {return err}
out.catalogs=value_catalogs
}
return out}

fn encode_mcp_discovered_server(value &McpDiscoveredServer) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"transport",encode_mcp_transport(&value.transport))
j_insert(mut out,"enabled",encode_bool(&value.enabled))
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}else{j_insert(mut out,"command",j_null())}
j_insert(mut out,"args",encode_array_string(&value.args))
if item:=value.url {j_insert(mut out,"url",encode_string(&item))}else{j_insert(mut out,"url",j_null())}
j_insert(mut out,"envKeys",encode_array_string(&value.env_keys))
j_insert(mut out,"headerKeys",encode_array_string(&value.header_keys))
return json2.Any(out)}
fn decode_mcp_discovered_server(value &json2.Any) !McpDiscoveredServer {mut out:=McpDiscoveredServer{};if value !is map[string]json2.Any {return error("expected McpDiscoveredServer object")}
raw_name:=j_get(value,"name") or {return error("missing McpDiscoveredServer.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_transport:=j_get(value,"transport") or {return error("missing McpDiscoveredServer.transport")}
value_transport:=decode_mcp_transport(&raw_transport) or {return err}
out.transport=value_transport
raw_enabled:=j_get(value,"enabled") or {return error("missing McpDiscoveredServer.enabled")}
value_enabled:=decode_bool(&raw_enabled) or {return err}
out.enabled=value_enabled
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
raw_args:=j_get(value,"args") or {return error("missing McpDiscoveredServer.args")}
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
if raw_url:=j_get(value,"url") {
value_url:=decode_opt_string(&raw_url) or {return err}
out.url=value_url.value
}
raw_env_keys:=j_get(value,"envKeys") or {return error("missing McpDiscoveredServer.envKeys")}
value_env_keys:=decode_array_string(&raw_env_keys) or {return err}
out.env_keys=value_env_keys
raw_header_keys:=j_get(value,"headerKeys") or {return error("missing McpDiscoveredServer.headerKeys")}
value_header_keys:=decode_array_string(&raw_header_keys) or {return err}
out.header_keys=value_header_keys
return out}

fn encode_mcp_external_source(value &McpExternalSource) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"label",encode_string(&value.label))
j_insert(mut out,"path",encode_string(&value.path))
j_insert(mut out,"suggestedScope",encode_mcp_scope(&value.suggested_scope))
if item:=value.native_provider {j_insert(mut out,"nativeProvider",encode_string(&item))}else{j_insert(mut out,"nativeProvider",j_null())}
j_insert(mut out,"servers",encode_array_mcp_discovered_server(&value.servers))
return json2.Any(out)}
fn decode_mcp_external_source(value &json2.Any) !McpExternalSource {mut out:=McpExternalSource{};if value !is map[string]json2.Any {return error("expected McpExternalSource object")}
raw_id:=j_get(value,"id") or {return error("missing McpExternalSource.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_label:=j_get(value,"label") or {return error("missing McpExternalSource.label")}
value_label:=decode_string(&raw_label) or {return err}
out.label=value_label
raw_path:=j_get(value,"path") or {return error("missing McpExternalSource.path")}
value_path:=decode_string(&raw_path) or {return err}
out.path=value_path
raw_suggested_scope:=j_get(value,"suggestedScope") or {return error("missing McpExternalSource.suggestedScope")}
value_suggested_scope:=decode_mcp_scope(&raw_suggested_scope) or {return err}
out.suggested_scope=value_suggested_scope
if raw_native_provider:=j_get(value,"nativeProvider") {
value_native_provider:=decode_opt_string(&raw_native_provider) or {return err}
out.native_provider=value_native_provider.value
}
raw_servers:=j_get(value,"servers") or {return error("missing McpExternalSource.servers")}
value_servers:=decode_array_mcp_discovered_server(&raw_servers) or {return err}
out.servers=value_servers
return out}

fn encode_mcp_import_selection(value &McpImportSelection) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"sourceId",encode_string(&value.source_id))
j_insert(mut out,"name",encode_string(&value.name))
return json2.Any(out)}
fn decode_mcp_import_selection(value &json2.Any) !McpImportSelection {mut out:=McpImportSelection{};if value !is map[string]json2.Any {return error("expected McpImportSelection object")}
raw_source_id:=j_get(value,"sourceId") or {return error("missing McpImportSelection.sourceId")}
value_source_id:=decode_string(&raw_source_id) or {return err}
out.source_id=value_source_id
raw_name:=j_get(value,"name") or {return error("missing McpImportSelection.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
return out}

fn encode_mcp_key_value(value &McpKeyValue) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"value",encode_string(&value.value))
return json2.Any(out)}
fn decode_mcp_key_value(value &json2.Any) !McpKeyValue {mut out:=McpKeyValue{};if value !is map[string]json2.Any {return error("expected McpKeyValue object")}
raw_name:=j_get(value,"name") or {return error("missing McpKeyValue.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_value:=j_get(value,"value") or {return error("missing McpKeyValue.value")}
value_value:=decode_string(&raw_value) or {return err}
out.value=value_value
return out}

fn encode_mcp_probe_result(value &McpProbeResult) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"ok",encode_bool(&value.ok))
if item:=value.server_name {j_insert(mut out,"serverName",encode_string(&item))}else{j_insert(mut out,"serverName",j_null())}
if item:=value.server_version {j_insert(mut out,"serverVersion",encode_string(&item))}else{j_insert(mut out,"serverVersion",j_null())}
if item:=value.protocol_version {j_insert(mut out,"protocolVersion",encode_string(&item))}else{j_insert(mut out,"protocolVersion",j_null())}
j_insert(mut out,"tools",encode_array_mcp_tool_summary(&value.tools))
j_insert(mut out,"durationMs",encode_u32(&value.duration_ms))
if item:=value.error {j_insert(mut out,"error",encode_string(&item))}else{j_insert(mut out,"error",j_null())}
return json2.Any(out)}
fn decode_mcp_probe_result(value &json2.Any) !McpProbeResult {mut out:=McpProbeResult{};if value !is map[string]json2.Any {return error("expected McpProbeResult object")}
raw_ok:=j_get(value,"ok") or {return error("missing McpProbeResult.ok")}
value_ok:=decode_bool(&raw_ok) or {return err}
out.ok=value_ok
if raw_server_name:=j_get(value,"serverName") {
value_server_name:=decode_opt_string(&raw_server_name) or {return err}
out.server_name=value_server_name.value
}
if raw_server_version:=j_get(value,"serverVersion") {
value_server_version:=decode_opt_string(&raw_server_version) or {return err}
out.server_version=value_server_version.value
}
if raw_protocol_version:=j_get(value,"protocolVersion") {
value_protocol_version:=decode_opt_string(&raw_protocol_version) or {return err}
out.protocol_version=value_protocol_version.value
}
raw_tools:=j_get(value,"tools") or {return error("missing McpProbeResult.tools")}
value_tools:=decode_array_mcp_tool_summary(&raw_tools) or {return err}
out.tools=value_tools
raw_duration_ms:=j_get(value,"durationMs") or {return error("missing McpProbeResult.durationMs")}
value_duration_ms:=decode_u32(&raw_duration_ms) or {return err}
out.duration_ms=value_duration_ms
if raw_error:=j_get(value,"error") {
value_error:=decode_opt_string(&raw_error) or {return err}
out.error=value_error.value
}
return out}

fn encode_mcp_scope(value &McpScope) json2.Any {return json2.Any(match *value {.user {"user"}.workspace {"workspace"}})}
fn decode_mcp_scope(value &json2.Any) !McpScope {s:=j_string(value) or {return error("expected McpScope")};return match s {"user" {.user}"workspace" {.workspace}else{return error("unknown McpScope: ${s}")}}}

fn encode_mcp_server(value &McpServer) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"scope",encode_mcp_scope(&value.scope))
j_insert(mut out,"transport",encode_mcp_transport(&value.transport))
j_insert(mut out,"enabled",encode_bool(&value.enabled))
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}else{j_insert(mut out,"command",j_null())}
j_insert(mut out,"args",encode_array_string(&value.args))
j_insert(mut out,"env",encode_array_mcp_key_value(&value.env))
if item:=value.url {j_insert(mut out,"url",encode_string(&item))}else{j_insert(mut out,"url",j_null())}
j_insert(mut out,"headers",encode_array_mcp_key_value(&value.headers))
j_insert(mut out,"agents",encode_array_string(&value.agents))
j_insert(mut out,"unapproved",encode_bool(&value.unapproved))
return json2.Any(out)}
fn decode_mcp_server(value &json2.Any) !McpServer {mut out:=McpServer{};if value !is map[string]json2.Any {return error("expected McpServer object")}
raw_id:=j_get(value,"id") or {return error("missing McpServer.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
raw_name:=j_get(value,"name") or {return error("missing McpServer.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_scope:=j_get(value,"scope") or {return error("missing McpServer.scope")}
value_scope:=decode_mcp_scope(&raw_scope) or {return err}
out.scope=value_scope
raw_transport:=j_get(value,"transport") or {return error("missing McpServer.transport")}
value_transport:=decode_mcp_transport(&raw_transport) or {return err}
out.transport=value_transport
raw_enabled:=j_get(value,"enabled") or {return error("missing McpServer.enabled")}
value_enabled:=decode_bool(&raw_enabled) or {return err}
out.enabled=value_enabled
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
raw_args:=j_get(value,"args") or {return error("missing McpServer.args")}
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
raw_env:=j_get(value,"env") or {return error("missing McpServer.env")}
value_env:=decode_array_mcp_key_value(&raw_env) or {return err}
out.env=value_env
if raw_url:=j_get(value,"url") {
value_url:=decode_opt_string(&raw_url) or {return err}
out.url=value_url.value
}
raw_headers:=j_get(value,"headers") or {return error("missing McpServer.headers")}
value_headers:=decode_array_mcp_key_value(&raw_headers) or {return err}
out.headers=value_headers
if raw_agents:=j_get(value,"agents") {
value_agents:=decode_array_string(&raw_agents) or {return err}
out.agents=value_agents
}
if raw_unapproved:=j_get(value,"unapproved") {
value_unapproved:=decode_bool(&raw_unapproved) or {return err}
out.unapproved=value_unapproved
}
return out}

fn encode_mcp_server_input(value &McpServerInput) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.id {j_insert(mut out,"id",encode_string(&item))}else{j_insert(mut out,"id",j_null())}
j_insert(mut out,"name",encode_string(&value.name))
j_insert(mut out,"scope",encode_mcp_scope(&value.scope))
j_insert(mut out,"transport",encode_mcp_transport(&value.transport))
j_insert(mut out,"enabled",encode_bool(&value.enabled))
if item:=value.command {j_insert(mut out,"command",encode_string(&item))}else{j_insert(mut out,"command",j_null())}
j_insert(mut out,"args",encode_array_string(&value.args))
j_insert(mut out,"env",encode_array_mcp_key_value(&value.env))
if item:=value.url {j_insert(mut out,"url",encode_string(&item))}else{j_insert(mut out,"url",j_null())}
j_insert(mut out,"headers",encode_array_mcp_key_value(&value.headers))
j_insert(mut out,"agents",encode_array_string(&value.agents))
return json2.Any(out)}
fn decode_mcp_server_input(value &json2.Any) !McpServerInput {mut out:=McpServerInput{};if value !is map[string]json2.Any {return error("expected McpServerInput object")}
if raw_id:=j_get(value,"id") {
value_id:=decode_opt_string(&raw_id) or {return err}
out.id=value_id.value
}
raw_name:=j_get(value,"name") or {return error("missing McpServerInput.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
raw_scope:=j_get(value,"scope") or {return error("missing McpServerInput.scope")}
value_scope:=decode_mcp_scope(&raw_scope) or {return err}
out.scope=value_scope
raw_transport:=j_get(value,"transport") or {return error("missing McpServerInput.transport")}
value_transport:=decode_mcp_transport(&raw_transport) or {return err}
out.transport=value_transport
if raw_enabled:=j_get(value,"enabled") {
value_enabled:=decode_bool(&raw_enabled) or {return err}
out.enabled=value_enabled
}
if raw_command:=j_get(value,"command") {
value_command:=decode_opt_string(&raw_command) or {return err}
out.command=value_command.value
}
if raw_args:=j_get(value,"args") {
value_args:=decode_array_string(&raw_args) or {return err}
out.args=value_args
}
if raw_env:=j_get(value,"env") {
value_env:=decode_array_mcp_key_value(&raw_env) or {return err}
out.env=value_env
}
if raw_url:=j_get(value,"url") {
value_url:=decode_opt_string(&raw_url) or {return err}
out.url=value_url.value
}
if raw_headers:=j_get(value,"headers") {
value_headers:=decode_array_mcp_key_value(&raw_headers) or {return err}
out.headers=value_headers
}
if raw_agents:=j_get(value,"agents") {
value_agents:=decode_array_string(&raw_agents) or {return err}
out.agents=value_agents
}
return out}

fn encode_mcp_tool_summary(value &McpToolSummary) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"name",encode_string(&value.name))
if item:=value.description {j_insert(mut out,"description",encode_string(&item))}else{j_insert(mut out,"description",j_null())}
return json2.Any(out)}
fn decode_mcp_tool_summary(value &json2.Any) !McpToolSummary {mut out:=McpToolSummary{};if value !is map[string]json2.Any {return error("expected McpToolSummary object")}
raw_name:=j_get(value,"name") or {return error("missing McpToolSummary.name")}
value_name:=decode_string(&raw_name) or {return err}
out.name=value_name
if raw_description:=j_get(value,"description") {
value_description:=decode_opt_string(&raw_description) or {return err}
out.description=value_description.value
}
return out}

fn encode_mcp_transport(value &McpTransport) json2.Any {return json2.Any(match *value {.stdio {"stdio"}.http {"http"}.sse {"sse"}})}
fn decode_mcp_transport(value &json2.Any) !McpTransport {s:=j_string(value) or {return error("expected McpTransport")};return match s {"stdio" {.stdio}"http" {.http}"sse" {.sse}else{return error("unknown McpTransport: ${s}")}}}

fn encode_memory_delivery(value &MemoryDelivery) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"autoMemory",encode_auto_memory_mode(&value.auto_memory))
if item:=value.claude_auto_memory {j_insert(mut out,"claudeAutoMemory",encode_bool(&item))}
if value.claude_md_excludes.len>0 {j_insert(mut out,"claudeMdExcludes",encode_array_string(&value.claude_md_excludes))}
if item:=value.claude_instruction_files {j_insert(mut out,"claudeInstructionFiles",encode_string(&item))}
if item:=value.claude_add_dir {j_insert(mut out,"claudeAddDir",encode_string(&item))}
if value.claude_additional_dirs_claude_md {j_insert(mut out,"claudeAdditionalDirsClaudeMd",encode_bool(&value.claude_additional_dirs_claude_md))}
if item:=value.codex_use_memories {j_insert(mut out,"codexUseMemories",encode_bool(&item))}
if item:=value.codex_generate_memories {j_insert(mut out,"codexGenerateMemories",encode_bool(&item))}
if item:=value.codex_developer_instructions {j_insert(mut out,"codexDeveloperInstructions",encode_string(&item))}
if value.copilot_exclude_store_memory {j_insert(mut out,"copilotExcludeStoreMemory",encode_bool(&value.copilot_exclude_store_memory))}
if item:=value.copilot_enable_memory {j_insert(mut out,"copilotEnableMemory",encode_bool(&item))}
if value.copilot_disable_custom_instructions {j_insert(mut out,"copilotDisableCustomInstructions",encode_bool(&value.copilot_disable_custom_instructions))}
if item:=value.copilot_system_message {j_insert(mut out,"copilotSystemMessage",encode_string(&item))}
return json2.Any(out)}
fn decode_memory_delivery(value &json2.Any) !MemoryDelivery {mut out:=MemoryDelivery{};if value !is map[string]json2.Any {return error("expected MemoryDelivery object")}
if raw_auto_memory:=j_get(value,"autoMemory") {
value_auto_memory:=decode_auto_memory_mode(&raw_auto_memory) or {return err}
out.auto_memory=value_auto_memory
}
if raw_claude_auto_memory:=j_get(value,"claudeAutoMemory") {
value_claude_auto_memory:=decode_opt_bool(&raw_claude_auto_memory) or {return err}
out.claude_auto_memory=value_claude_auto_memory.value
}
if raw_claude_md_excludes:=j_get(value,"claudeMdExcludes") {
value_claude_md_excludes:=decode_array_string(&raw_claude_md_excludes) or {return err}
out.claude_md_excludes=value_claude_md_excludes
}
if raw_claude_instruction_files:=j_get(value,"claudeInstructionFiles") {
value_claude_instruction_files:=decode_opt_string(&raw_claude_instruction_files) or {return err}
out.claude_instruction_files=value_claude_instruction_files.value
}
if raw_claude_add_dir:=j_get(value,"claudeAddDir") {
value_claude_add_dir:=decode_opt_string(&raw_claude_add_dir) or {return err}
out.claude_add_dir=value_claude_add_dir.value
}
if raw_claude_additional_dirs_claude_md:=j_get(value,"claudeAdditionalDirsClaudeMd") {
value_claude_additional_dirs_claude_md:=decode_bool(&raw_claude_additional_dirs_claude_md) or {return err}
out.claude_additional_dirs_claude_md=value_claude_additional_dirs_claude_md
}
if raw_codex_use_memories:=j_get(value,"codexUseMemories") {
value_codex_use_memories:=decode_opt_bool(&raw_codex_use_memories) or {return err}
out.codex_use_memories=value_codex_use_memories.value
}
if raw_codex_generate_memories:=j_get(value,"codexGenerateMemories") {
value_codex_generate_memories:=decode_opt_bool(&raw_codex_generate_memories) or {return err}
out.codex_generate_memories=value_codex_generate_memories.value
}
if raw_codex_developer_instructions:=j_get(value,"codexDeveloperInstructions") {
value_codex_developer_instructions:=decode_opt_string(&raw_codex_developer_instructions) or {return err}
out.codex_developer_instructions=value_codex_developer_instructions.value
}
if raw_copilot_exclude_store_memory:=j_get(value,"copilotExcludeStoreMemory") {
value_copilot_exclude_store_memory:=decode_bool(&raw_copilot_exclude_store_memory) or {return err}
out.copilot_exclude_store_memory=value_copilot_exclude_store_memory
}
if raw_copilot_enable_memory:=j_get(value,"copilotEnableMemory") {
value_copilot_enable_memory:=decode_opt_bool(&raw_copilot_enable_memory) or {return err}
out.copilot_enable_memory=value_copilot_enable_memory.value
}
if raw_copilot_disable_custom_instructions:=j_get(value,"copilotDisableCustomInstructions") {
value_copilot_disable_custom_instructions:=decode_bool(&raw_copilot_disable_custom_instructions) or {return err}
out.copilot_disable_custom_instructions=value_copilot_disable_custom_instructions
}
if raw_copilot_system_message:=j_get(value,"copilotSystemMessage") {
value_copilot_system_message:=decode_opt_string(&raw_copilot_system_message) or {return err}
out.copilot_system_message=value_copilot_system_message.value
}
return out}

fn encode_network_retry_window(value &NetworkRetryWindow) json2.Any {return json2.Any(match *value {.off {"off"}.minutes15 {"15m"}.hour1 {"1h"}.hours4 {"4h"}.hours24 {"24h"}})}
fn decode_network_retry_window(value &json2.Any) !NetworkRetryWindow {s:=j_string(value) or {return error("expected NetworkRetryWindow")};return match s {"off" {.off}"15m" {.minutes15}"1h" {.hour1}"4h" {.hours4}"24h" {.hours24}else{return error("unknown NetworkRetryWindow: ${s}")}}}

fn encode_new_agent_task(value &NewAgentTask) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.project_root {j_insert(mut out,"projectRoot",encode_string(&item))}else{j_insert(mut out,"projectRoot",j_null())}
j_insert(mut out,"prompt",encode_agent_prompt(&value.prompt))
j_insert(mut out,"provider",encode_string(&value.provider))
j_insert(mut out,"config",encode_array_agent_config_choice(&value.config))
j_insert(mut out,"isolation",encode_isolation(&value.isolation))
if item:=value.base {j_insert(mut out,"base",encode_string(&item))}else{j_insert(mut out,"base",j_null())}
j_insert(mut out,"mcpOverrides",encode_map_bool(&value.mcp_overrides))
j_insert(mut out,"skillOverrides",encode_map_agent_skill_mode(&value.skill_overrides))
if item:=value.memory_overrides {j_insert(mut out,"memoryOverrides",encode_agent_memory_overrides(&item))}else{j_insert(mut out,"memoryOverrides",j_null())}
j_insert(mut out,"idle",encode_bool(&value.idle))
j_insert(mut out,"ephemeral",encode_bool(&value.ephemeral))
return json2.Any(out)}
fn decode_new_agent_task(value &json2.Any) !NewAgentTask {mut out:=NewAgentTask{};if value !is map[string]json2.Any {return error("expected NewAgentTask object")}
if raw_project_root:=j_get(value,"projectRoot") {
value_project_root:=decode_opt_string(&raw_project_root) or {return err}
out.project_root=value_project_root.value
}
raw_prompt:=j_get(value,"prompt") or {return error("missing NewAgentTask.prompt")}
value_prompt:=decode_agent_prompt(&raw_prompt) or {return err}
out.prompt=value_prompt
raw_provider:=j_get(value,"provider") or {return error("missing NewAgentTask.provider")}
value_provider:=decode_string(&raw_provider) or {return err}
out.provider=value_provider
raw_config:=j_get(value,"config") or {return error("missing NewAgentTask.config")}
value_config:=decode_array_agent_config_choice(&raw_config) or {return err}
out.config=value_config
raw_isolation:=j_get(value,"isolation") or {return error("missing NewAgentTask.isolation")}
value_isolation:=decode_isolation(&raw_isolation) or {return err}
out.isolation=value_isolation
if raw_base:=j_get(value,"base") {
value_base:=decode_opt_string(&raw_base) or {return err}
out.base=value_base.value
}
if raw_mcp_overrides:=j_get(value,"mcpOverrides") {
value_mcp_overrides:=decode_map_bool(&raw_mcp_overrides) or {return err}
out.mcp_overrides=value_mcp_overrides
}
if raw_skill_overrides:=j_get(value,"skillOverrides") {
value_skill_overrides:=decode_map_agent_skill_mode(&raw_skill_overrides) or {return err}
out.skill_overrides=value_skill_overrides
}
if raw_memory_overrides:=j_get(value,"memoryOverrides") {
value_memory_overrides:=decode_opt_agent_memory_overrides(&raw_memory_overrides) or {return err}
out.memory_overrides=value_memory_overrides.value
}
if raw_idle:=j_get(value,"idle") {
value_idle:=decode_bool(&raw_idle) or {return err}
out.idle=value_idle
}
if raw_ephemeral:=j_get(value,"ephemeral") {
value_ephemeral:=decode_bool(&raw_ephemeral) or {return err}
out.ephemeral=value_ephemeral
}
return out}

fn encode_new_task_approvals(value &NewTaskApprovals) json2.Any {return json2.Any(match *value {.bypass {"bypass"}.ask {"ask"}})}
fn decode_new_task_approvals(value &json2.Any) !NewTaskApprovals {s:=j_string(value) or {return error("expected NewTaskApprovals")};return match s {"bypass" {.bypass}"ask" {.ask}else{return error("unknown NewTaskApprovals: ${s}")}}}

fn encode_pending_model(value &PendingModel) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.retained_service_tier {j_insert(mut out,"retainedServiceTier",encode_agent_config_choice(&item))}
j_insert(mut out,"model",encode_agent_config_choice(&value.model))
if item:=value.candidate {j_insert(mut out,"candidate",encode_agent_config_value(&item))}else{j_insert(mut out,"candidate",j_null())}
j_insert(mut out,"options",encode_array_agent_config_option(&value.options))
j_insert(mut out,"choices",encode_array_agent_config_choice(&value.choices))
return json2.Any(out)}
fn decode_pending_model(value &json2.Any) !PendingModel {mut out:=PendingModel{};if value !is map[string]json2.Any {return error("expected PendingModel object")}
if raw_retained_service_tier:=j_get(value,"retainedServiceTier") {
value_retained_service_tier:=decode_opt_agent_config_choice(&raw_retained_service_tier) or {return err}
out.retained_service_tier=value_retained_service_tier.value
}
raw_model:=j_get(value,"model") or {return error("missing PendingModel.model")}
value_model:=decode_agent_config_choice(&raw_model) or {return err}
out.model=value_model
if raw_candidate:=j_get(value,"candidate") {
value_candidate:=decode_opt_agent_config_value(&raw_candidate) or {return err}
out.candidate=value_candidate.value
}
raw_options:=j_get(value,"options") or {return error("missing PendingModel.options")}
value_options:=decode_array_agent_config_option(&raw_options) or {return err}
out.options=value_options
raw_choices:=j_get(value,"choices") or {return error("missing PendingModel.choices")}
value_choices:=decode_array_agent_config_choice(&raw_choices) or {return err}
out.choices=value_choices
return out}

fn encode_promote_agent_memory_input(value &PromoteAgentMemoryInput) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"sourceId",encode_string(&value.source_id))
if item:=value.heading {j_insert(mut out,"heading",encode_string(&item))}else{j_insert(mut out,"heading",j_null())}
j_insert(mut out,"removeSource",encode_bool(&value.remove_source))
return json2.Any(out)}
fn decode_promote_agent_memory_input(value &json2.Any) !PromoteAgentMemoryInput {mut out:=PromoteAgentMemoryInput{};if value !is map[string]json2.Any {return error("expected PromoteAgentMemoryInput object")}
raw_source_id:=j_get(value,"sourceId") or {return error("missing PromoteAgentMemoryInput.sourceId")}
value_source_id:=decode_string(&raw_source_id) or {return err}
out.source_id=value_source_id
if raw_heading:=j_get(value,"heading") {
value_heading:=decode_opt_string(&raw_heading) or {return err}
out.heading=value_heading.value
}
if raw_remove_source:=j_get(value,"removeSource") {
value_remove_source:=decode_bool(&raw_remove_source) or {return err}
out.remove_source=value_remove_source
}
return out}

fn encode_resume_interrupted_policy(value &ResumeInterruptedPolicy) json2.Any {return json2.Any(match *value {.ask {"ask"}.restart {"restart"}.window {"window"}.off {"off"}})}
fn decode_resume_interrupted_policy(value &json2.Any) !ResumeInterruptedPolicy {s:=j_string(value) or {return error("expected ResumeInterruptedPolicy")};return match s {"ask" {.ask}"restart" {.restart}"window" {.window}"off" {.off}else{return error("unknown ResumeInterruptedPolicy: ${s}")}}}

fn encode_saved_catalog(value &SavedCatalog) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"fingerprint",encode_string(&value.fingerprint))
j_insert(mut out,"schema",encode_u8(&value.schema))
j_insert(mut out,"config",encode_array_agent_config_option(&value.config))
j_insert(mut out,"thoughtLevels",encode_map_array_agent_config_option(&value.thought_levels))
if item:=value.refreshed_at_ms {j_insert(mut out,"refreshedAtMs",encode_f64(&item))}else{j_insert(mut out,"refreshedAtMs",j_null())}
return json2.Any(out)}
fn decode_saved_catalog(value &json2.Any) !SavedCatalog {mut out:=SavedCatalog{};if value !is map[string]json2.Any {return error("expected SavedCatalog object")}
raw_fingerprint:=j_get(value,"fingerprint") or {return error("missing SavedCatalog.fingerprint")}
value_fingerprint:=decode_string(&raw_fingerprint) or {return err}
out.fingerprint=value_fingerprint
if raw_schema:=j_get(value,"schema") {
value_schema:=decode_u8(&raw_schema) or {return err}
out.schema=value_schema
}
raw_config:=j_get(value,"config") or {return error("missing SavedCatalog.config")}
value_config:=decode_array_agent_config_option(&raw_config) or {return err}
out.config=value_config
raw_thought_levels:=j_get(value,"thoughtLevels") or {return error("missing SavedCatalog.thoughtLevels")}
value_thought_levels:=decode_map_array_agent_config_option(&raw_thought_levels) or {return err}
out.thought_levels=value_thought_levels
if raw_refreshed_at_ms:=j_get(value,"refreshedAtMs") {
value_refreshed_at_ms:=decode_opt_f64(&raw_refreshed_at_ms) or {return err}
out.refreshed_at_ms=value_refreshed_at_ms.value
}
return out}

fn encode_saved_subagent(value &SavedSubagent) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"id",encode_string(&value.id))
if item:=value.parent {j_insert(mut out,"parent",encode_string(&item))}else{j_insert(mut out,"parent",j_null())}
j_insert(mut out,"entries",encode_array_agent_entry(&value.entries))
return json2.Any(out)}
fn decode_saved_subagent(value &json2.Any) !SavedSubagent {mut out:=SavedSubagent{};if value !is map[string]json2.Any {return error("expected SavedSubagent object")}
raw_id:=j_get(value,"id") or {return error("missing SavedSubagent.id")}
value_id:=decode_string(&raw_id) or {return err}
out.id=value_id
if raw_parent:=j_get(value,"parent") {
value_parent:=decode_opt_string(&raw_parent) or {return err}
out.parent=value_parent.value
}
raw_entries:=j_get(value,"entries") or {return error("missing SavedSubagent.entries")}
value_entries:=decode_array_agent_entry(&raw_entries) or {return err}
out.entries=value_entries
return out}

fn encode_skills_delivery(value &SkillsDelivery) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.claude_add_dir {j_insert(mut out,"claudeAddDir",encode_string(&item))}
if item:=value.claude_settings {j_insert(mut out,"claudeSettings",encode_string(&item))}
if value.copilot_skill_directories.len>0 {j_insert(mut out,"copilotSkillDirectories",encode_array_string(&value.copilot_skill_directories))}
if value.copilot_disabled_skills.len>0 {j_insert(mut out,"copilotDisabledSkills",encode_array_string(&value.copilot_disabled_skills))}
if value.codex_extra_roots.len>0 {j_insert(mut out,"codexExtraRoots",encode_array_string(&value.codex_extra_roots))}
if value.codex_off.len>0 {j_insert(mut out,"codexOff",encode_array_key_value(&value.codex_off))}
return json2.Any(out)}
fn decode_skills_delivery(value &json2.Any) !SkillsDelivery {mut out:=SkillsDelivery{};if value !is map[string]json2.Any {return error("expected SkillsDelivery object")}
if raw_claude_add_dir:=j_get(value,"claudeAddDir") {
value_claude_add_dir:=decode_opt_string(&raw_claude_add_dir) or {return err}
out.claude_add_dir=value_claude_add_dir.value
}
if raw_claude_settings:=j_get(value,"claudeSettings") {
value_claude_settings:=decode_opt_string(&raw_claude_settings) or {return err}
out.claude_settings=value_claude_settings.value
}
if raw_copilot_skill_directories:=j_get(value,"copilotSkillDirectories") {
value_copilot_skill_directories:=decode_array_string(&raw_copilot_skill_directories) or {return err}
out.copilot_skill_directories=value_copilot_skill_directories
}
if raw_copilot_disabled_skills:=j_get(value,"copilotDisabledSkills") {
value_copilot_disabled_skills:=decode_array_string(&raw_copilot_disabled_skills) or {return err}
out.copilot_disabled_skills=value_copilot_disabled_skills
}
if raw_codex_extra_roots:=j_get(value,"codexExtraRoots") {
value_codex_extra_roots:=decode_array_string(&raw_codex_extra_roots) or {return err}
out.codex_extra_roots=value_codex_extra_roots
}
if raw_codex_off:=j_get(value,"codexOff") {
value_codex_off:=decode_array_key_value(&raw_codex_off) or {return err}
out.codex_off=value_codex_off
}
return out}

fn encode_snapshot(value &Snapshot) json2.Any {return encode_map_stamp(&value.files)}
fn decode_snapshot(value &json2.Any) !Snapshot {files:=decode_map_stamp(value) or {return err};return Snapshot{files:files}}

// Rust Stamp is Option<(u64,u128)>: null for no file, a two-element tuple otherwise.
// The upstream dynamic task-head JSON path has a u64 integer limit. Reject an
// externally supplied higher word explicitly instead of narrowing or changing shape.
fn encode_stamp_checked(value &Stamp) !json2.Any {if !value.exists{return j_null()};if value.modified_hi!=0{return error('stamp timestamp exceeds the supported JSON integer range')};return json2.Any([json2.Any(value.len),json2.Any(value.modified_ns)])}
fn encode_stamp(value &Stamp) json2.Any {return encode_stamp_checked(value) or {panic(err)}}
fn decode_stamp(value &json2.Any) !Stamp {if value is json2.Null{return Stamp{}};if value !is []json2.Any{return error('expected stamp tuple')};if value.len!=2{return error('expected two stamp elements')};length:=value[0];modified:=value[1];return Stamp{exists:true,len:decode_u64(&length) or {return err},modified_ns:decode_u64(&modified) or {return err}}}

fn encode_string_set(value &StringSet) json2.Any {mut keys:=value.values.keys();keys.sort();return encode_array_string(&keys)}
fn decode_string_set(value &json2.Any) !StringSet {keys:=decode_array_string(value) or {return err};mut result:=StringSet{};for key in keys{result.values[key.clone()]=true};return result}

fn encode_task_file(value &TaskFile) json2.Any {mut out:=map[string]json2.Any{}
j_insert(mut out,"task",encode_agent_task(&value.task))
if item:=value.session_id {j_insert(mut out,"sessionId",encode_string(&item))}else{j_insert(mut out,"sessionId",j_null())}
j_insert(mut out,"entries",encode_array_agent_entry(&value.entries))
j_insert(mut out,"wanted",encode_array_agent_config_choice(&value.wanted))
if item:=value.pending_switch {j_insert(mut out,"pendingSwitch",encode_pending_model(&item))}
if value.before.len>0 {j_insert(mut out,"before",encode_map_stamp(&value.before))}
if item:=value.saved {j_insert(mut out,"saved",encode_string(&item))}
if item:=value.touched {j_insert(mut out,"touched",encode_string_set(&item))}
if value.turns.len>0 {j_insert(mut out,"turns",encode_array_opt_turn_start(&value.turns))}
if value.subagents.len>0 {j_insert(mut out,"subagents",encode_array_saved_subagent(&value.subagents))}
if value.pending_rollback!=0 {j_insert(mut out,"pendingRollback",encode_u32(&value.pending_rollback))}
if value.title_renamed {j_insert(mut out,"titleRenamed",encode_bool(&value.title_renamed))}
if value.ephemeral {j_insert(mut out,"ephemeral",encode_bool(&value.ephemeral))}
if item:=value.pending_native_fork {j_insert(mut out,"pendingNativeFork",encode_fork_start(&item))}
return json2.Any(out)}
fn decode_task_file(value &json2.Any) !TaskFile {mut out:=TaskFile{};if value !is map[string]json2.Any {return error("expected TaskFile object")}
raw_task:=j_get(value,"task") or {return error("missing TaskFile.task")}
value_task:=decode_agent_task(&raw_task) or {return err}
out.task=value_task
if raw_session_id:=j_get(value,"sessionId") {
value_session_id:=decode_opt_string(&raw_session_id) or {return err}
out.session_id=value_session_id.value
}
raw_entries:=j_get(value,"entries") or {return error("missing TaskFile.entries")}
value_entries:=decode_array_agent_entry(&raw_entries) or {return err}
out.entries=value_entries
if raw_wanted:=j_get(value,"wanted") {
value_wanted:=decode_array_agent_config_choice(&raw_wanted) or {return err}
out.wanted=value_wanted
}
if raw_pending_model:=j_get(value,"pendingModel") {
value_pending_model:=decode_opt_string(&raw_pending_model) or {return err}
out.pending_model=value_pending_model.value
}
if raw_pending_switch:=j_get(value,"pendingSwitch") {
value_pending_switch:=decode_opt_pending_model(&raw_pending_switch) or {return err}
out.pending_switch=value_pending_switch.value
}
if raw_before:=j_get(value,"before") {
value_before:=decode_map_stamp(&raw_before) or {return err}
out.before=value_before
}
if raw_saved:=j_get(value,"saved") {
value_saved:=decode_opt_string(&raw_saved) or {return err}
out.saved=value_saved.value
}
if raw_touched:=j_get(value,"touched") {
value_touched:=decode_opt_string_set(&raw_touched) or {return err}
out.touched=value_touched.value
}
if raw_turn:=j_get(value,"turn") {
value_turn:=decode_opt_turn_start(&raw_turn) or {return err}
out.turn=value_turn.value
}
if raw_turns:=j_get(value,"turns") {
value_turns:=decode_array_opt_turn_start(&raw_turns) or {return err}
out.turns=value_turns
}
if raw_subagents:=j_get(value,"subagents") {
value_subagents:=decode_array_saved_subagent(&raw_subagents) or {return err}
out.subagents=value_subagents
}
if raw_pending_rollback:=j_get(value,"pendingRollback") {
value_pending_rollback:=decode_u32(&raw_pending_rollback) or {return err}
out.pending_rollback=value_pending_rollback
}
if raw_title_renamed:=j_get(value,"titleRenamed") {
value_title_renamed:=decode_bool(&raw_title_renamed) or {return err}
out.title_renamed=value_title_renamed
}
if raw_ephemeral:=j_get(value,"ephemeral") {
value_ephemeral:=decode_bool(&raw_ephemeral) or {return err}
out.ephemeral=value_ephemeral
}
if raw_pending_native_fork:=j_get(value,"pendingNativeFork") {
value_pending_native_fork:=decode_opt_fork_start(&raw_pending_native_fork) or {return err}
out.pending_native_fork=value_pending_native_fork.value
}
return out}

fn encode_turn_start(value &TurnStart) json2.Any {mut out:=map[string]json2.Any{}
if item:=value.head {j_insert(mut out,"head",encode_string(&item))}
if value.heads.len>0 {j_insert(mut out,"heads",encode_map_string(&value.heads))}
if value.before.len>0 {j_insert(mut out,"before",encode_map_stamp(&value.before))}
if value.saved.values.len>0 {j_insert(mut out,"saved",encode_string_set(&value.saved))}
if item:=value.changed {j_insert(mut out,"changed",encode_string_set(&item))}
if value.stamped {j_insert(mut out,"stamped",encode_bool(&value.stamped))}
return json2.Any(out)}
fn decode_turn_start(value &json2.Any) !TurnStart {mut out:=TurnStart{};if value !is map[string]json2.Any {return error("expected TurnStart object")}
if raw_head:=j_get(value,"head") {
value_head:=decode_opt_string(&raw_head) or {return err}
out.head=value_head.value
}
if raw_heads:=j_get(value,"heads") {
value_heads:=decode_map_string(&raw_heads) or {return err}
out.heads=value_heads
}
if raw_before:=j_get(value,"before") {
value_before:=decode_map_stamp(&raw_before) or {return err}
out.before=value_before
}
if raw_saved:=j_get(value,"saved") {
value_saved:=decode_string_set(&raw_saved) or {return err}
out.saved=value_saved
}
if raw_changed:=j_get(value,"changed") {
value_changed:=decode_opt_string_set(&raw_changed) or {return err}
out.changed=value_changed.value
}
if raw_stamped:=j_get(value,"stamped") {
value_stamped:=decode_bool(&raw_stamped) or {return err}
out.stamped=value_stamped
}
return out}

fn encode_array_opt_turn_start(value &[]?TurnStart) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_opt_turn_start(item)};return json2.Any(out)}
fn decode_array_opt_turn_start(value &json2.Any) ![]?TurnStart {mut out:=[]?TurnStart{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_opt_turn_start(&item) or {return err};out<<v.value};return out}

fn encode_array_agent_accept_skipped(value &[]AgentAcceptSkipped) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_accept_skipped(item)};return json2.Any(out)}
fn decode_array_agent_accept_skipped(value &json2.Any) ![]AgentAcceptSkipped {mut out:=[]AgentAcceptSkipped{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_accept_skipped(&item) or {return err};out<<v};return out}

fn encode_array_agent_auto_memory_status(value &[]AgentAutoMemoryStatus) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_auto_memory_status(item)};return json2.Any(out)}
fn decode_array_agent_auto_memory_status(value &json2.Any) ![]AgentAutoMemoryStatus {mut out:=[]AgentAutoMemoryStatus{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_auto_memory_status(&item) or {return err};out<<v};return out}

fn encode_array_agent_background_task(value &[]AgentBackgroundTask) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_background_task(item)};return json2.Any(out)}
fn decode_array_agent_background_task(value &json2.Any) ![]AgentBackgroundTask {mut out:=[]AgentBackgroundTask{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_background_task(&item) or {return err};out<<v};return out}

fn encode_array_agent_change(value &[]AgentChange) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_change(item)};return json2.Any(out)}
fn decode_array_agent_change(value &json2.Any) ![]AgentChange {mut out:=[]AgentChange{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_change(&item) or {return err};out<<v};return out}

fn encode_array_agent_command(value &[]AgentCommand) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_command(item)};return json2.Any(out)}
fn decode_array_agent_command(value &json2.Any) ![]AgentCommand {mut out:=[]AgentCommand{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_command(&item) or {return err};out<<v};return out}

fn encode_array_agent_command_choice(value &[]AgentCommandChoice) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_command_choice(item)};return json2.Any(out)}
fn decode_array_agent_command_choice(value &json2.Any) ![]AgentCommandChoice {mut out:=[]AgentCommandChoice{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_command_choice(&item) or {return err};out<<v};return out}

fn encode_array_agent_commit(value &[]AgentCommit) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_commit(item)};return json2.Any(out)}
fn decode_array_agent_commit(value &json2.Any) ![]AgentCommit {mut out:=[]AgentCommit{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_commit(&item) or {return err};out<<v};return out}

fn encode_array_agent_config_choice(value &[]AgentConfigChoice) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_config_choice(item)};return json2.Any(out)}
fn decode_array_agent_config_choice(value &json2.Any) ![]AgentConfigChoice {mut out:=[]AgentConfigChoice{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_config_choice(&item) or {return err};out<<v};return out}

fn encode_array_agent_config_option(value &[]AgentConfigOption) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_config_option(item)};return json2.Any(out)}
fn decode_array_agent_config_option(value &json2.Any) ![]AgentConfigOption {mut out:=[]AgentConfigOption{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_config_option(&item) or {return err};out<<v};return out}

fn encode_array_agent_config_value(value &[]AgentConfigValue) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_config_value(item)};return json2.Any(out)}
fn decode_array_agent_config_value(value &json2.Any) ![]AgentConfigValue {mut out:=[]AgentConfigValue{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_config_value(&item) or {return err};out<<v};return out}

fn encode_array_agent_context_category(value &[]AgentContextCategory) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_context_category(item)};return json2.Any(out)}
fn decode_array_agent_context_category(value &json2.Any) ![]AgentContextCategory {mut out:=[]AgentContextCategory{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_context_category(&item) or {return err};out<<v};return out}

fn encode_array_agent_entry(value &[]AgentEntry) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_entry(item)};return json2.Any(out)}
fn decode_array_agent_entry(value &json2.Any) ![]AgentEntry {mut out:=[]AgentEntry{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_entry(&item) or {return err};out<<v};return out}

fn encode_array_agent_form_field(value &[]AgentFormField) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_form_field(item)};return json2.Any(out)}
fn decode_array_agent_form_field(value &json2.Any) ![]AgentFormField {mut out:=[]AgentFormField{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_form_field(&item) or {return err};out<<v};return out}

fn encode_array_agent_form_option(value &[]AgentFormOption) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_form_option(item)};return json2.Any(out)}
fn decode_array_agent_form_option(value &json2.Any) ![]AgentFormOption {mut out:=[]AgentFormOption{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_form_option(&item) or {return err};out<<v};return out}

fn encode_array_agent_image(value &[]AgentImage) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_image(item)};return json2.Any(out)}
fn decode_array_agent_image(value &json2.Any) ![]AgentImage {mut out:=[]AgentImage{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_image(&item) or {return err};out<<v};return out}

fn encode_array_agent_limit(value &[]AgentLimit) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_limit(item)};return json2.Any(out)}
fn decode_array_agent_limit(value &json2.Any) ![]AgentLimit {mut out:=[]AgentLimit{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_limit(&item) or {return err};out<<v};return out}

fn encode_array_agent_memory_source(value &[]AgentMemorySource) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_memory_source(item)};return json2.Any(out)}
fn decode_array_agent_memory_source(value &json2.Any) ![]AgentMemorySource {mut out:=[]AgentMemorySource{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_memory_source(&item) or {return err};out<<v};return out}

fn encode_array_agent_memory_state(value &[]AgentMemoryState) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_memory_state(item)};return json2.Any(out)}
fn decode_array_agent_memory_state(value &json2.Any) ![]AgentMemoryState {mut out:=[]AgentMemoryState{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_memory_state(&item) or {return err};out<<v};return out}

fn encode_array_agent_permission_option(value &[]AgentPermissionOption) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_permission_option(item)};return json2.Any(out)}
fn decode_array_agent_permission_option(value &json2.Any) ![]AgentPermissionOption {mut out:=[]AgentPermissionOption{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_permission_option(&item) or {return err};out<<v};return out}

fn encode_array_agent_plan_item(value &[]AgentPlanItem) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_plan_item(item)};return json2.Any(out)}
fn decode_array_agent_plan_item(value &json2.Any) ![]AgentPlanItem {mut out:=[]AgentPlanItem{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_plan_item(&item) or {return err};out<<v};return out}

fn encode_array_agent_question(value &[]AgentQuestion) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_question(item)};return json2.Any(out)}
fn decode_array_agent_question(value &json2.Any) ![]AgentQuestion {mut out:=[]AgentQuestion{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_question(&item) or {return err};out<<v};return out}

fn encode_array_agent_question_option(value &[]AgentQuestionOption) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_question_option(item)};return json2.Any(out)}
fn decode_array_agent_question_option(value &json2.Any) ![]AgentQuestionOption {mut out:=[]AgentQuestionOption{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_question_option(&item) or {return err};out<<v};return out}

fn encode_array_agent_queued(value &[]AgentQueued) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_queued(item)};return json2.Any(out)}
fn decode_array_agent_queued(value &json2.Any) ![]AgentQueued {mut out:=[]AgentQueued{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_queued(&item) or {return err};out<<v};return out}

fn encode_array_agent_skill_source(value &[]AgentSkillSource) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_skill_source(item)};return json2.Any(out)}
fn decode_array_agent_skill_source(value &json2.Any) ![]AgentSkillSource {mut out:=[]AgentSkillSource{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_skill_source(&item) or {return err};out<<v};return out}

fn encode_array_agent_tool_diff(value &[]AgentToolDiff) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_agent_tool_diff(item)};return json2.Any(out)}
fn decode_array_agent_tool_diff(value &json2.Any) ![]AgentToolDiff {mut out:=[]AgentToolDiff{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_agent_tool_diff(&item) or {return err};out<<v};return out}

fn encode_array_gh_auth_account(value &[]GhAuthAccount) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_gh_auth_account(item)};return json2.Any(out)}
fn decode_array_gh_auth_account(value &json2.Any) ![]GhAuthAccount {mut out:=[]GhAuthAccount{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_gh_auth_account(&item) or {return err};out<<v};return out}

fn encode_array_key_value(value &[]KeyValue) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_key_value(item)};return json2.Any(out)}
fn decode_array_key_value(value &json2.Any) ![]KeyValue {mut out:=[]KeyValue{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_key_value(&item) or {return err};out<<v};return out}

fn encode_array_mcp_discovered_server(value &[]McpDiscoveredServer) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_mcp_discovered_server(item)};return json2.Any(out)}
fn decode_array_mcp_discovered_server(value &json2.Any) ![]McpDiscoveredServer {mut out:=[]McpDiscoveredServer{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_mcp_discovered_server(&item) or {return err};out<<v};return out}

fn encode_array_mcp_key_value(value &[]McpKeyValue) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_mcp_key_value(item)};return json2.Any(out)}
fn decode_array_mcp_key_value(value &json2.Any) ![]McpKeyValue {mut out:=[]McpKeyValue{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_mcp_key_value(&item) or {return err};out<<v};return out}

fn encode_array_mcp_tool_summary(value &[]McpToolSummary) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_mcp_tool_summary(item)};return json2.Any(out)}
fn decode_array_mcp_tool_summary(value &json2.Any) ![]McpToolSummary {mut out:=[]McpToolSummary{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_mcp_tool_summary(&item) or {return err};out<<v};return out}

fn encode_array_saved_subagent(value &[]SavedSubagent) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_saved_subagent(item)};return json2.Any(out)}
fn decode_array_saved_subagent(value &json2.Any) ![]SavedSubagent {mut out:=[]SavedSubagent{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_saved_subagent(&item) or {return err};out<<v};return out}

fn encode_array_string(value &[]string) json2.Any {mut out:=[]json2.Any{};for item in value {out<<encode_string(item)};return json2.Any(out)}
fn decode_array_string(value &json2.Any) ![]string {mut out:=[]string{};if value !is []json2.Any {return error("expected array")};for item in value {v:=decode_string(&item) or {return err};out<<v};return out}

fn encode_bool(value &bool) json2.Any {return json2.Any(*value)}
fn decode_bool(value &json2.Any) !bool {return j_bool(value) or {return error("expected boolean")}}

fn encode_f64(value &f64) json2.Any {return json2.Any(*value)}
fn decode_f64(value &json2.Any) !f64 {n:=j_number(value) or {return error("expected number")};return f64(n)}

fn encode_int(value &int) json2.Any {return json2.Any(*value)}
fn decode_int(value &json2.Any) !int {n:=codec_signed_integer(value) or {return err};if n<i64(-2147483648)||n>i64(2147483647){return error("int out of range")};return int(n)}

fn encode_map_agent_memory_entry_policy(value &map[string]AgentMemoryEntryPolicy) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_agent_memory_entry_policy(item))};return json2.Any(out)}
fn decode_map_agent_memory_entry_policy(value &json2.Any) !map[string]AgentMemoryEntryPolicy {mut out:=map[string]AgentMemoryEntryPolicy{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_agent_memory_entry_policy(&item) or {return err};insert_map_agent_memory_entry_policy(mut out,key.clone(),v)};return out}
fn insert_map_agent_memory_entry_policy(mut out map[string]AgentMemoryEntryPolicy,key string,value AgentMemoryEntryPolicy) {out[key]=value}

fn encode_map_agent_memory_mode(value &map[string]AgentMemoryMode) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_agent_memory_mode(item))};return json2.Any(out)}
fn decode_map_agent_memory_mode(value &json2.Any) !map[string]AgentMemoryMode {mut out:=map[string]AgentMemoryMode{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_agent_memory_mode(&item) or {return err};insert_map_agent_memory_mode(mut out,key.clone(),v)};return out}
fn insert_map_agent_memory_mode(mut out map[string]AgentMemoryMode,key string,value AgentMemoryMode) {out[key]=value}

fn encode_map_agent_provider_memory_policy(value &map[string]AgentProviderMemoryPolicy) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_agent_provider_memory_policy(item))};return json2.Any(out)}
fn decode_map_agent_provider_memory_policy(value &json2.Any) !map[string]AgentProviderMemoryPolicy {mut out:=map[string]AgentProviderMemoryPolicy{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_agent_provider_memory_policy(&item) or {return err};insert_map_agent_provider_memory_policy(mut out,key.clone(),v)};return out}
fn insert_map_agent_provider_memory_policy(mut out map[string]AgentProviderMemoryPolicy,key string,value AgentProviderMemoryPolicy) {out[key]=value}

fn encode_map_agent_skill_mode(value &map[string]AgentSkillMode) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_agent_skill_mode(item))};return json2.Any(out)}
fn decode_map_agent_skill_mode(value &json2.Any) !map[string]AgentSkillMode {mut out:=map[string]AgentSkillMode{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_agent_skill_mode(&item) or {return err};insert_map_agent_skill_mode(mut out,key.clone(),v)};return out}
fn insert_map_agent_skill_mode(mut out map[string]AgentSkillMode,key string,value AgentSkillMode) {out[key]=value}

fn encode_map_agent_token_pricing(value &map[string]AgentTokenPricing) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_agent_token_pricing(item))};return json2.Any(out)}
fn decode_map_agent_token_pricing(value &json2.Any) !map[string]AgentTokenPricing {mut out:=map[string]AgentTokenPricing{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_agent_token_pricing(&item) or {return err};insert_map_agent_token_pricing(mut out,key.clone(),v)};return out}
fn insert_map_agent_token_pricing(mut out map[string]AgentTokenPricing,key string,value AgentTokenPricing) {out[key]=value}

fn encode_map_saved_catalog(value &map[string]SavedCatalog) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_saved_catalog(item))};return json2.Any(out)}
fn decode_map_saved_catalog(value &json2.Any) !map[string]SavedCatalog {mut out:=map[string]SavedCatalog{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_saved_catalog(&item) or {return err};insert_map_saved_catalog(mut out,key.clone(),v)};return out}
fn insert_map_saved_catalog(mut out map[string]SavedCatalog,key string,value SavedCatalog) {out[key]=value}

fn encode_map_stamp(value &map[string]Stamp) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_stamp(item))};return json2.Any(out)}
fn decode_map_stamp(value &json2.Any) !map[string]Stamp {mut out:=map[string]Stamp{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_stamp(&item) or {return err};insert_map_stamp(mut out,key.clone(),v)};return out}
fn insert_map_stamp(mut out map[string]Stamp,key string,value Stamp) {out[key]=value}

fn encode_map_array_agent_command(value &map[string][]AgentCommand) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_array_agent_command(item))};return json2.Any(out)}
fn decode_map_array_agent_command(value &json2.Any) !map[string][]AgentCommand {mut out:=map[string][]AgentCommand{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_array_agent_command(&item) or {return err};insert_map_array_agent_command(mut out,key.clone(),v)};return out}
fn insert_map_array_agent_command(mut out map[string][]AgentCommand,key string,value []AgentCommand) {out[key]=value}

fn encode_map_array_agent_config_option(value &map[string][]AgentConfigOption) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_array_agent_config_option(item))};return json2.Any(out)}
fn decode_map_array_agent_config_option(value &json2.Any) !map[string][]AgentConfigOption {mut out:=map[string][]AgentConfigOption{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_array_agent_config_option(&item) or {return err};insert_map_array_agent_config_option(mut out,key.clone(),v)};return out}
fn insert_map_array_agent_config_option(mut out map[string][]AgentConfigOption,key string,value []AgentConfigOption) {out[key]=value}

fn encode_map_bool(value &map[string]bool) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_bool(item))};return json2.Any(out)}
fn decode_map_bool(value &json2.Any) !map[string]bool {mut out:=map[string]bool{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_bool(&item) or {return err};insert_map_bool(mut out,key.clone(),v)};return out}
fn insert_map_bool(mut out map[string]bool,key string,value bool) {out[key]=value}

fn encode_map_string(value &map[string]string) json2.Any {mut out:=map[string]json2.Any{};for key,item in value {j_insert(mut out,key.clone(),encode_string(item))};return json2.Any(out)}
fn decode_map_string(value &json2.Any) !map[string]string {mut out:=map[string]string{};if value !is map[string]json2.Any {return error("expected object")};for key,item in value {v:=decode_string(&item) or {return err};insert_map_string(mut out,key.clone(),v)};return out}
fn insert_map_string(mut out map[string]string,key string,value string) {out[key]=value}

fn encode_string(value &string) json2.Any {return json2.Any(value.clone())}
fn decode_string(value &json2.Any) !string {return j_string(value) or {return error("expected string")}}

fn encode_u32(value &u32) json2.Any {return json2.Any(*value)}
fn decode_u32(value &json2.Any) !u32 {n:=j_u64(value) or {return error("expected nonnegative integer")};if n>u64(4294967295){return error("u32 out of range")};return u32(n)}

fn encode_u64(value &u64) json2.Any {return json2.Any(*value)}
fn decode_u64(value &json2.Any) !u64 {n:=j_u64(value) or {return error("expected nonnegative integer")};if n>u64(18446744073709551615){return error("u64 out of range")};return u64(n)}

fn encode_u8(value &u8) json2.Any {return json2.Any(*value)}
fn decode_u8(value &json2.Any) !u8 {n:=j_u64(value) or {return error("expected nonnegative integer")};if n>u64(255){return error("u8 out of range")};return u8(n)}

fn codec_signed_integer(value &json2.Any) !i64 {return match value {i64{value}int{i64(value)}i32{i64(value)}i16{i64(value)}i8{i64(value)}u64{if value>u64(9223372036854775807){return error("signed integer out of range")};i64(value)}u32{i64(value)}u16{i64(value)}u8{i64(value)}else{return error("expected integer")}}}