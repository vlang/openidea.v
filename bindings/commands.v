// Translated from l0ng-ai/openidea src/bindings.ts at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Modified for native V; regenerate with npm run generate. Do not hand-edit.
// Copyright 2026 OpenIDEA contributors. Apache-2.0; see LICENSE and NOTICE.

module bindings

import json2

// typed_error preserves the three source outcomes: success, typed rejection,
// and a propagated native error (returned by Host.invoke before this helper).
fn typed_error[T](reply InvokeReply, decode fn (&json2.Any) !T) !CallResult[T] {
	if reply.rejected {
		raw_error := clone_json(&reply.value)
		if decoded_error := decode_ide_error_631(&reply.value) {
			return CallResult[T]{ status: .error, error: decoded_error, raw_error: raw_error }
		}
		return CallResult[T]{ status: .error, raw_error: raw_error }
	}
	value := decode(&reply.value) or { return err }
	return CallResult[T]{ status: .ok, data: value }
}

// /**
// 	 *  Accept: copies a worktree task's changed files among `paths` (all without) into the
// 	 *  local checkout, uncommitted; files the checkout changed itself are left alone and reported.
// 	 */
// Upstream command: agentAcceptChanges; wire: agent_accept_changes; typedError invocation.
pub fn (mut client Commands) agent_accept_changes(task string, paths NullableArrayString) !CallResult[AgentAcceptOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	host_reply := client.host.invoke('agent_accept_changes', wire_args)!
	return typed_error[AgentAcceptOutcome](host_reply, decode_agent_accept_outcome_7)
}

// /**  Answers a non-blocking question, without cancelling the current turn. */
// Upstream command: agentAnswerQuestion; wire: agent_answer_question; typedError invocation.
pub fn (mut client Commands) agent_answer_question(task string, question string, answer NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['question'] = encode_string_1313(&question)
	wire_args['answer'] = encode_nullable_string_1321(&answer)
	host_reply := client.host.invoke('agent_answer_question', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: agentArchive; wire: agent_archive; typedError invocation.
pub fn (mut client Commands) agent_archive(task string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_archive', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Content of `path` as `view` compares it (without: when the task started), the left side of its diff. */
// Upstream command: agentBaseText; wire: agent_base_text; typedError invocation.
pub fn (mut client Commands) agent_base_text(task string, path IpcPath, view AgentBaseTextView) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['view'] = encode_agent_base_text_view_3092(&view)
	host_reply := client.host.invoke('agent_base_text', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Stops the task's current turn, or with `subagent` only that subagent's work. */
// Upstream command: agentCancel; wire: agent_cancel; typedError invocation.
pub fn (mut client Commands) agent_cancel(task string, subagent NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['subagent'] = encode_nullable_string_1321(&subagent)
	host_reply := client.host.invoke('agent_cancel', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The task's changed files as `view` compares them (without: since it started). */
// Upstream command: agentChanges; wire: agent_changes; typedError invocation.
pub fn (mut client Commands) agent_changes(task string, view AgentChangesView2) !CallResult[[]AgentChange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['view'] = encode_agent_changes_view2_3094(&view)
	host_reply := client.host.invoke('agent_changes', wire_args)!
	return typed_error[[]AgentChange](host_reply, decode_agent_change_1327)
}

// /**  Installs the exact version offered if the selected installation still matches. */
// Upstream command: agentCliUpdate; wire: agent_cli_update; typedError invocation.
pub fn (mut client Commands) agent_cli_update(provider string, offer AgentCliOffer, request RequestId) !CallResult[AgentCliUpdateResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['offer'] = encode_agent_cli_offer_18(&offer)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_cli_update', wire_args)!
	return typed_error[AgentCliUpdateResult](host_reply, decode_agent_cli_update_result_19)
}

// /**  Checks the selected installation without modifying it. */
// Upstream command: agentCliUpdateCheck; wire: agent_cli_update_check; typedError invocation.
pub fn (mut client Commands) agent_cli_update_check(provider string, request RequestId) !CallResult[AgentCliUpdateResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_cli_update_check', wire_args)!
	return typed_error[AgentCliUpdateResult](host_reply, decode_agent_cli_update_result_19)
}

// /**
// 	 *  Slash commands to complete for `provider` in `task`'s directory, or in the project
// 	 *  before a task exists (skills and custom commands on disk included).
// 	 */
// Upstream command: agentCommands; wire: agent_commands; typedError invocation.
pub fn (mut client Commands) agent_commands(provider string, task NullableString) !CallResult[[]AgentCommand] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['task'] = encode_nullable_string_1321(&task)
	host_reply := client.host.invoke('agent_commands', wire_args)!
	return typed_error[[]AgentCommand](host_reply, decode_agent_command_1452)
}

// /**  Reads the running session's context categories without sending a prompt. */
// Upstream command: agentContextUsage; wire: agent_context_usage; typedError invocation.
pub fn (mut client Commands) agent_context_usage(task string) !CallResult[AgentContextUsage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_context_usage', wire_args)!
	return typed_error[AgentContextUsage](host_reply, decode_agent_context_usage_30)
}

// /**  Default Copilot CLI sign-in status alongside authenticated `github.com` accounts in `gh`. */
// Upstream command: agentCopilotAuthStatus; wire: agent_copilot_auth_status; typedError invocation.
pub fn (mut client Commands) agent_copilot_auth_status() !CallResult[CopilotAuthStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_copilot_auth_status', wire_args)!
	return typed_error[CopilotAuthStatus](host_reply, decode_copilot_auth_status_270)
}

// Upstream command: agentCreate; wire: agent_create; typedError invocation.
pub fn (mut client Commands) agent_create(request NewAgentTaskDeserialize) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_new_agent_task_deserialize_821(&request)
	host_reply := client.host.invoke('agent_create', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**  Imports a JetBrains `acp.json` file's `agent_servers` entries as custom agents. */
// Upstream command: agentCustomImport; wire: agent_custom_import; typedError invocation.
pub fn (mut client Commands) agent_custom_import(text string) !CallResult[[]AcpImportOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('agent_custom_import', wire_args)!
	return typed_error[[]AcpImportOutcome](host_reply, decode_acp_import_outcome_3096)
}

// /**  Removes a custom agent's file (registry installs go through `agent_registry_remove`). */
// Upstream command: agentCustomRemove; wire: agent_custom_remove; typedError invocation.
pub fn (mut client Commands) agent_custom_remove(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('agent_custom_remove', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Saves a new custom ACP agent through its agent file; refuses built-in and
// 	 *  ACP Registry ids and taken ids.
// 	 */
// Upstream command: agentCustomSave; wire: agent_custom_save; typedError invocation.
pub fn (mut client Commands) agent_custom_save(input CustomAgentInput) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['input'] = encode_custom_agent_input_280(&input)
	host_reply := client.host.invoke('agent_custom_save', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: agentDelete; wire: agent_delete; typedError invocation.
pub fn (mut client Commands) agent_delete(task string, remove_worktree bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['removeWorktree'] = encode_bool_1319(&remove_worktree)
	host_reply := client.host.invoke('agent_delete', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Clears a task's interrupted state without sending a continuation prompt. */
// Upstream command: agentDismissInterrupted; wire: agent_dismiss_interrupted; typedError invocation.
pub fn (mut client Commands) agent_dismiss_interrupted(task string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_dismiss_interrupted', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Entries of `task`'s conversation, or of its subagent `subagent`'s. On the blocking pool:
// 	 *  the first read of a saved conversation parses its task file, and a long one is cloned
// 	 *  and serialised.
// 	 */
// Upstream command: agentEntries; wire: agent_entries; typedError invocation.
pub fn (mut client Commands) agent_entries(task string, subagent NullableString) !CallResult[[]AgentEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['subagent'] = encode_nullable_string_1321(&subagent)
	host_reply := client.host.invoke('agent_entries', wire_args)!
	return typed_error[[]AgentEntry](host_reply, decode_agent_entry_3097)
}

// /**  Sessions of the project on this machine that no task holds yet, newest first. */
// Upstream command: agentExternalSessions; wire: agent_external_sessions; typedError invocation.
pub fn (mut client Commands) agent_external_sessions() !CallResult[[]ExternalSession] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_external_sessions', wire_args)!
	return typed_error[[]ExternalSession](host_reply, decode_external_session_3098)
}

// /**  Copies the task's conversation into a new task, up to its first `turns` turns (all when `None`). */
// Upstream command: agentFork; wire: agent_fork; typedError invocation.
pub fn (mut client Commands) agent_fork(task string, turns NullableF64) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['turns'] = encode_nullable_f64_1326(&turns)
	host_reply := client.host.invoke('agent_fork', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**
// 	 *  Forks a recorded external session into a new task: its first turn continues the recording
// 	 *  as the agent's own fork, under an id the host chooses. `cwd` must be where it was recorded.
// 	 */
// Upstream command: agentForkSession; wire: agent_fork_session; typedError invocation.
pub fn (mut client Commands) agent_fork_session(provider string, session_id string, cwd string) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['sessionId'] = encode_string_1313(&session_id)
	wire_args['cwd'] = encode_string_1313(&cwd)
	host_reply := client.host.invoke('agent_fork_session', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**
// 	 *  Starts `gh auth login --hostname github.com` in an IDE-managed PTY (with ambient token
// 	 *  variables cleared) and streams its output and exit code.
// 	 */
// Upstream command: agentGhLoginSpawn; wire: agent_gh_login_spawn; typedError invocation.
pub fn (mut client Commands) agent_gh_login_spawn(cols f64, rows f64, on_event Channel[AgentLoginEvent]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onEvent'] = encode_channel_agent_login_event_3099(&on_event)
	client.channels.register[AgentLoginEvent](on_event, decode_agent_login_event_45)
	host_reply := client.host.invoke('agent_gh_login_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// /**  The task's uncommitted changes and the commits made since it started. */
// Upstream command: agentGroupedChanges; wire: agent_grouped_changes; typedError invocation.
pub fn (mut client Commands) agent_grouped_changes(task string) !CallResult[AgentChanges] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_grouped_changes', wire_args)!
	return typed_error[AgentChanges](host_reply, decode_agent_changes_16)
}

// /**  Hermes Agent profiles on this machine (`default` first); empty without Hermes. */
// Upstream command: agentHermesProfiles; wire: agent_hermes_profiles; typedError invocation.
pub fn (mut client Commands) agent_hermes_profiles() !CallResult[[]HermesProfile] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_hermes_profiles', wire_args)!
	return typed_error[[]HermesProfile](host_reply, decode_hermes_profile_3100)
}

// /**  Imports an external session as a task: its first turn loads and replays it. */
// Upstream command: agentImportSession; wire: agent_import_session; typedError invocation.
pub fn (mut client Commands) agent_import_session(provider string, session_id string) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['sessionId'] = encode_string_1313(&session_id)
	host_reply := client.host.invoke('agent_import_session', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**  Starts agent `id`'s interactive sign-in flow in an IDE-managed PTY and streams its output and exit code. */
// Upstream command: agentLoginSpawn; wire: agent_login_spawn; typedError invocation.
pub fn (mut client Commands) agent_login_spawn(id string, cols f64, rows f64, on_event Channel[AgentLoginEvent]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onEvent'] = encode_channel_agent_login_event_3099(&on_event)
	client.channels.register[AgentLoginEvent](on_event, decode_agent_login_event_45)
	host_reply := client.host.invoke('agent_login_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// /**  Marks a task as read (`unread = false`) when viewed by the user. */
// Upstream command: agentMarkRead; wire: agent_mark_read; typedError invocation.
pub fn (mut client Commands) agent_mark_read(task string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_mark_read', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Discovers external MCP configuration files on disk (CLI user configs + workspace `.mcp.json`). */
// Upstream command: agentMcpDiscoverSources; wire: agent_mcp_discover_sources; typedError invocation.
pub fn (mut client Commands) agent_mcp_discover_sources() !CallResult[[]McpExternalSource] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_mcp_discover_sources', wire_args)!
	return typed_error[[]McpExternalSource](host_reply, decode_mcp_external_source_3101)
}

// /**  Copies MCP servers from `.mcp.json` and `.vscode/mcp.json` into the workspace settings once. */
// Upstream command: agentMcpImport; wire: agent_mcp_import; typedError invocation.
pub fn (mut client Commands) agent_mcp_import() !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_mcp_import', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Imports selected servers from discovered external MCP configuration files into User or Workspace scope. */
// Upstream command: agentMcpImportSelected; wire: agent_mcp_import_selected; typedError invocation.
pub fn (mut client Commands) agent_mcp_import_selected(scope McpScope, selections []McpImportSelection, overwrite bool) !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['scope'] = encode_mcp_scope_790(&scope)
	wire_args['selections'] = encode_mcp_import_selection_3103(&selections)
	wire_args['overwrite'] = encode_bool_1319(&overwrite)
	host_reply := client.host.invoke('agent_mcp_import_selected', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Lists configured and discovered MCP servers across User, Workspace, Plugin, and Built-In scopes. */
// Upstream command: agentMcpList; wire: agent_mcp_list; typedError invocation.
pub fn (mut client Commands) agent_mcp_list() !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_mcp_list', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Removes a User or Workspace MCP server and returns the updated list. */
// Upstream command: agentMcpRemove; wire: agent_mcp_remove; typedError invocation.
pub fn (mut client Commands) agent_mcp_remove(id string) !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('agent_mcp_remove', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Creates or updates a User or Workspace MCP server and returns the updated list. */
// Upstream command: agentMcpSave; wire: agent_mcp_save; typedError invocation.
pub fn (mut client Commands) agent_mcp_save(input McpServerInput) !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['input'] = encode_mcp_server_input_792(&input)
	host_reply := client.host.invoke('agent_mcp_save', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**
// 	 *  Parses and saves one or more MCP servers from a pasted JSON snippet (`{"mcpServers": {...}}` or
// 	 *  single server object).
// 	 */
// Upstream command: agentMcpSaveJson; wire: agent_mcp_save_json; typedError invocation.
pub fn (mut client Commands) agent_mcp_save_json(scope McpScope, raw_json string, fallback_name NullableString, agents []string) !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['scope'] = encode_mcp_scope_790(&scope)
	wire_args['rawJson'] = encode_string_1313(&raw_json)
	wire_args['fallbackName'] = encode_nullable_string_1321(&fallback_name)
	wire_args['agents'] = encode_string_1323(&agents)
	host_reply := client.host.invoke('agent_mcp_save_json', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Enables or disables an MCP server and returns the updated list. */
// Upstream command: agentMcpSetEnabled; wire: agent_mcp_set_enabled; typedError invocation.
pub fn (mut client Commands) agent_mcp_set_enabled(id string, enabled bool) !CallResult[[]McpServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['enabled'] = encode_bool_1319(&enabled)
	host_reply := client.host.invoke('agent_mcp_set_enabled', wire_args)!
	return typed_error[[]McpServer](host_reply, decode_mcp_server_3102)
}

// /**  Tests an MCP server by connecting (`initialize`) and listing its tools (`tools/list`). */
// Upstream command: agentMcpTest; wire: agent_mcp_test; typedError invocation.
pub fn (mut client Commands) agent_mcp_test(id string) !CallResult[McpProbeResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('agent_mcp_test', wire_args)!
	return typed_error[McpProbeResult](host_reply, decode_mcp_probe_result_789)
}

// /**  Creates a new instruction or path-scoped rule file on disk. */
// Upstream command: agentMemoryCreate; wire: agent_memory_create; typedError invocation.
pub fn (mut client Commands) agent_memory_create(input CreateAgentMemoryInput) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['input'] = encode_create_agent_memory_input_276(&input)
	host_reply := client.host.invoke('agent_memory_create', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**  Deletes a writable memory entry (learned auto-memory note or OpenIDEA shared memory file). */
// Upstream command: agentMemoryDelete; wire: agent_memory_delete; typedError invocation.
pub fn (mut client Commands) agent_memory_delete(id string) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('agent_memory_delete', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**
// 	 *  Discovers every agent instruction file, path-scoped rule, and learned auto-memory note
// 	 *  with resolved modes and per-provider auto-memory statuses.
// 	 */
// Upstream command: agentMemoryList; wire: agent_memory_list; typedError invocation.
pub fn (mut client Commands) agent_memory_list() !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_memory_list', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**  Promotes a learned auto-memory note into `<workspace>/AGENTS.md`. */
// Upstream command: agentMemoryPromote; wire: agent_memory_promote; typedError invocation.
pub fn (mut client Commands) agent_memory_promote(input PromoteAgentMemoryInput) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['input'] = encode_promote_agent_memory_input_943(&input)
	host_reply := client.host.invoke('agent_memory_promote', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**  Clears local auto-memory files for `provider` (`claude`, `codex`, or `hermes`). */
// Upstream command: agentMemoryResetProvider; wire: agent_memory_reset_provider; typedError invocation.
pub fn (mut client Commands) agent_memory_reset_provider(provider string) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	host_reply := client.host.invoke('agent_memory_reset_provider', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**
// 	 *  Sets the cross-session auto-memory policy (`Inherit`, `ReadWrite`, `ReadOnly`, `Off`)
// 	 *  globally or for one `provider` in `scope`.
// 	 */
// Upstream command: agentMemorySetAuto; wire: agent_memory_set_auto; typedError invocation.
pub fn (mut client Commands) agent_memory_set_auto(scope McpScope, provider NullableString, mode AutoMemoryMode) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['scope'] = encode_mcp_scope_790(&scope)
	wire_args['provider'] = encode_nullable_string_1321(&provider)
	wire_args['mode'] = encode_auto_memory_mode_139(&mode)
	host_reply := client.host.invoke('agent_memory_set_auto', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**
// 	 *  Sets how memory entry `id` runs in `scope` (`settings.toml` vs `.openidea/settings.toml`),
// 	 *  never modifying the file on disk.
// 	 */
// Upstream command: agentMemorySetMode; wire: agent_memory_set_mode; typedError invocation.
pub fn (mut client Commands) agent_memory_set_mode(id string, scope McpScope, mode AgentMemoryMode, agents []string) !CallResult[AgentMemoryCatalogSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['scope'] = encode_mcp_scope_790(&scope)
	wire_args['mode'] = encode_agent_memory_mode_60(&mode)
	wire_args['agents'] = encode_string_1323(&agents)
	host_reply := client.host.invoke('agent_memory_set_mode', wire_args)!
	return typed_error[AgentMemoryCatalogSerialize](host_reply, decode_agent_memory_catalog_serialize_51)
}

// /**  Wakes any task waiting in the transient network outage loop so reachability is probed now. */
// Upstream command: agentPokeNetwork; wire: agent_poke_network; typedError invocation.
pub fn (mut client Commands) agent_poke_network() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_poke_network', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Probes Copilot's model catalog for a staged GitHub account without persisting until Apply. */
// Upstream command: agentPreviewCopilotModels; wire: agent_preview_copilot_models; typedError invocation.
pub fn (mut client Commands) agent_preview_copilot_models(account string, model NullableString) !CallResult[AgentModelCatalog] {
	mut wire_args := map[string]json2.Any{}
	wire_args['account'] = encode_string_1313(&account)
	wire_args['model'] = encode_nullable_string_1321(&model)
	host_reply := client.host.invoke('agent_preview_copilot_models', wire_args)!
	return typed_error[AgentModelCatalog](host_reply, decode_agent_model_catalog_72)
}

// /**
// 	 *  What the agent reports about itself when it starts (no session: no MCP servers, hooks
// 	 *  or sign-in run). Remembered until `refresh`.
// 	 */
// Upstream command: agentProbe; wire: agent_probe; typedError invocation.
pub fn (mut client Commands) agent_probe(provider string, refresh bool) !CallResult[AgentProbe] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['refresh'] = encode_bool_1319(&refresh)
	host_reply := client.host.invoke('agent_probe', wire_args)!
	return typed_error[AgentProbe](host_reply, decode_agent_probe_76)
}

// /**  Sends a message; while the agent works it is queued, or with `now` it interrupts the turn. */
// Upstream command: agentPrompt; wire: agent_prompt; typedError invocation.
pub fn (mut client Commands) agent_prompt(task string, prompt AgentPrompt, now bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['prompt'] = encode_agent_prompt_77(&prompt)
	wire_args['now'] = encode_bool_1319(&now)
	host_reply := client.host.invoke('agent_prompt', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Reads the ACP registry's install state for every provider from disk, so it runs on the
// 	 *  blocking pool.
// 	 */
// Upstream command: agentProviders; wire: agent_providers; typedError invocation.
pub fn (mut client Commands) agent_providers() !CallResult[[]AgentProviderSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_providers', wire_args)!
	return typed_error[[]AgentProviderSerialize](host_reply, decode_agent_provider_serialize_3104)
}

// /**
// 	 *  Reconciles interrupted tasks once per `AgentManager` incarnation according to the user's
// 	 *  recovery policy and safety guardrails.
// 	 */
// Upstream command: agentReconcileInterrupted; wire: agent_reconcile_interrupted; typedError invocation.
pub fn (mut client Commands) agent_reconcile_interrupted() !CallResult[AgentRecoveryReport] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_reconcile_interrupted', wire_args)!
	return typed_error[AgentRecoveryReport](host_reply, decode_agent_recovery_report_87)
}

// /**  Refreshes the model catalog; force bypasses freshness, not the cooldown. */
// Upstream command: agentRefreshModels; wire: agent_refresh_models; typedError invocation.
pub fn (mut client Commands) agent_refresh_models(provider string, force bool, model NullableString) !CallResult[AgentModelCatalog] {
	mut wire_args := map[string]json2.Any{}
	wire_args['provider'] = encode_string_1313(&provider)
	wire_args['force'] = encode_bool_1319(&force)
	wire_args['model'] = encode_nullable_string_1321(&model)
	host_reply := client.host.invoke('agent_refresh_models', wire_args)!
	return typed_error[AgentModelCatalog](host_reply, decode_agent_model_catalog_72)
}

// /**
// 	 *  Installs the registry's current version of agent `id` (also to update it), streaming
// 	 *  progress through `on_event`. Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: agentRegistryInstall; wire: agent_registry_install; typedError invocation.
pub fn (mut client Commands) agent_registry_install(id string, request RequestId, on_event Channel[InstallEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onEvent'] = encode_channel_install_event_3105(&on_event)
	client.channels.register[InstallEvent](on_event, decode_install_event_665)
	host_reply := client.host.invoke('agent_registry_install', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Agents of the ACP Registry this machine can run, with what is installed; the list
// 	 *  saved earlier when the registry is unreachable. Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: agentRegistryList; wire: agent_registry_list; typedError invocation.
pub fn (mut client Commands) agent_registry_list(request RequestId) !CallResult[AgentRegistry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_registry_list', wire_args)!
	return typed_error[AgentRegistry](host_reply, decode_agent_registry_88)
}

// /**  Removes a registry agent: its agent file and installed files. */
// Upstream command: agentRegistryRemove; wire: agent_registry_remove; typedError invocation.
pub fn (mut client Commands) agent_registry_remove(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('agent_registry_remove', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: agentRename; wire: agent_rename; typedError invocation.
pub fn (mut client Commands) agent_rename(task string, title string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['title'] = encode_string_1313(&title)
	host_reply := client.host.invoke('agent_rename', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Answers a permission request; `option: null` cancels it. */
// Upstream command: agentRespond; wire: agent_respond; typedError invocation.
pub fn (mut client Commands) agent_respond(task string, permission f64, option NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['permission'] = encode_f64_1312(&permission)
	wire_args['option'] = encode_nullable_string_1321(&option)
	host_reply := client.host.invoke('agent_respond', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Resumes all interrupted tasks in the project and returns their IDs. */
// Upstream command: agentResumeAllInterrupted; wire: agent_resume_all_interrupted; typedError invocation.
pub fn (mut client Commands) agent_resume_all_interrupted() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_resume_all_interrupted', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Resumes an interrupted task with a continuation turn (or immediately wakes a task waiting
// 	 *  in the transient network outage retry loop).
// 	 */
// Upstream command: agentResumeTask; wire: agent_resume_task; typedError invocation.
pub fn (mut client Commands) agent_resume_task(task string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_resume_task', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Drops the task's turns after its first `turns`; returns the message of the first dropped one.
// 	 *  With `files`, the files those turns changed go back as they were before them.
// 	 */
// Upstream command: agentRollback; wire: agent_rollback; typedError invocation.
pub fn (mut client Commands) agent_rollback(task string, turns f64, files bool) !CallResult[NullableAgentRollbackResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['turns'] = encode_f64_1312(&turns)
	wire_args['files'] = encode_bool_1319(&files)
	host_reply := client.host.invoke('agent_rollback', wire_args)!
	return typed_error[NullableAgentRollbackResultValue](host_reply, decode_nullable_agent_rollback_result_value_3107)
}

// /**  Rollback: the task's changed files among `paths` (all without) back as `view` compares them. */
// Upstream command: agentRollbackChanges; wire: agent_rollback_changes; typedError invocation.
pub fn (mut client Commands) agent_rollback_changes(task string, paths NullableArrayString, view AgentRollbackChangesView) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	wire_args['view'] = encode_agent_rollback_changes_view_3108(&view)
	host_reply := client.host.invoke('agent_rollback_changes', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Sends a queued message now, interrupting the current turn. */
// Upstream command: agentSendQueuedNow; wire: agent_send_queued_now; typedError invocation.
pub fn (mut client Commands) agent_send_queued_now(task string, queued string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['queued'] = encode_string_1313(&queued)
	host_reply := client.host.invoke('agent_send_queued_now', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Sets additional launch arguments for a built-in ACP agent; an empty list resets them. */
// Upstream command: agentSetAdditionalArgs; wire: agent_set_additional_args; typedError invocation.
pub fn (mut client Commands) agent_set_additional_args(id string, args []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['args'] = encode_string_1323(&args)
	host_reply := client.host.invoke('agent_set_additional_args', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Arms or clears the one-shot auto-resume flag on active/interrupted tasks before window close. */
// Upstream command: agentSetAutoResumeOnce; wire: agent_set_auto_resume_once; typedError invocation.
pub fn (mut client Commands) agent_set_auto_resume_once(tasks []string, enabled bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tasks'] = encode_string_1323(&tasks)
	wire_args['enabled'] = encode_bool_1319(&enabled)
	host_reply := client.host.invoke('agent_set_auto_resume_once', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Overrides built-in agent `id`'s command with `command` (its agent file keeps the
// 	 *  built-in's driver and arguments), or returns it to auto-detection with `None`.
// 	 */
// Upstream command: agentSetCommand; wire: agent_set_command; typedError invocation.
pub fn (mut client Commands) agent_set_command(id string, command NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['command'] = encode_nullable_string_1321(&command)
	host_reply := client.host.invoke('agent_set_command', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Changes a session setting (model, mode, thinking effort…). */
// Upstream command: agentSetConfig; wire: agent_set_config; typedError invocation.
pub fn (mut client Commands) agent_set_config(task string, option string, value string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['option'] = encode_string_1313(&option)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('agent_set_config', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Environment variables built-in agent `id` starts with (saved in its agent file);
// 	 *  an empty map clears them.
// 	 */
// Upstream command: agentSetEnv; wire: agent_set_env; typedError invocation.
pub fn (mut client Commands) agent_set_env(id string, env map[string]string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['env'] = encode_map_string_string_1422(&env)
	host_reply := client.host.invoke('agent_set_env', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Updates per-session MCP server enable/disable overrides on `task`. */
// Upstream command: agentSetMcpOverrides; wire: agent_set_mcp_overrides; typedError invocation.
pub fn (mut client Commands) agent_set_mcp_overrides(task string, overrides map[string]bool) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['overrides'] = encode_map_string_bool_1490(&overrides)
	host_reply := client.host.invoke('agent_set_mcp_overrides', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**  Updates per-session memory overrides (auto-memory mode and per-entry modes) on `task`. */
// Upstream command: agentSetMemoryOverrides; wire: agent_set_memory_overrides; typedError invocation.
pub fn (mut client Commands) agent_set_memory_overrides(task string, overrides AgentMemoryOverridesDeserialize) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['overrides'] = encode_agent_memory_overrides_deserialize_63(&overrides)
	host_reply := client.host.invoke('agent_set_memory_overrides', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**
// 	 *  Overrides the recovery / network auto-retry window (`None` = global default,
// 	 *  `Some(0)` = Off / Ask, `Some(minutes)` = override) for `task`.
// 	 */
// Upstream command: agentSetRecoveryWindow; wire: agent_set_recovery_window; typedError invocation.
pub fn (mut client Commands) agent_set_recovery_window(task string, minutes NullableF64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['minutes'] = encode_nullable_f64_1326(&minutes)
	host_reply := client.host.invoke('agent_set_recovery_window', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Updates per-session skill modes on `task`. */
// Upstream command: agentSetSkillOverrides; wire: agent_set_skill_overrides; typedError invocation.
pub fn (mut client Commands) agent_set_skill_overrides(task string, overrides map[string]AgentSkillMode) !CallResult[AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['overrides'] = encode_map_string_agent_skill_mode_1492(&overrides)
	host_reply := client.host.invoke('agent_set_skill_overrides', wire_args)!
	return typed_error[AgentTaskSerialize](host_reply, decode_agent_task_serialize_114)
}

// /**
// 	 *  Runs a `!` line of the composer in the task's folder with the user's shell, without
// 	 *  starting a turn; its output goes to the agent with the next message.
// 	 */
// Upstream command: agentShell; wire: agent_shell; typedError invocation.
pub fn (mut client Commands) agent_shell(task string, command string, request RequestId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['command'] = encode_string_1313(&command)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_shell', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Resolves a GitHub `owner/repo[/path][@ref]` source and lists the `SKILL.md` skills in it. */
// Upstream command: agentSkillsBrowse; wire: agent_skills_browse; typedError invocation.
pub fn (mut client Commands) agent_skills_browse(source string, request RequestId) !CallResult[RemoteSkillBrowseResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_string_1313(&source)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_skills_browse', wire_args)!
	return typed_error[RemoteSkillBrowseResult](host_reply, decode_remote_skill_browse_result_1025)
}

// /**  Installs the selected skill subtree into `~/.agents/skills` (User) or `<workspace>/.agents/skills` (Workspace). */
// Upstream command: agentSkillsInstall; wire: agent_skills_install; typedError invocation.
pub fn (mut client Commands) agent_skills_install(input InstallRemoteSkillRequest, request RequestId) !CallResult[[]AgentSkillStateSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['input'] = encode_install_remote_skill_request_667(&input)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_skills_install', wire_args)!
	return typed_error[[]AgentSkillStateSerialize](host_reply, decode_agent_skill_state_serialize_3110)
}

// /**
// 	 *  Every skill discovered in the project, the user's folders and enabled plugins, with
// 	 *  the mode a session runs it with (without any session's own overrides).
// 	 */
// Upstream command: agentSkillsList; wire: agent_skills_list; typedError invocation.
pub fn (mut client Commands) agent_skills_list() !CallResult[[]AgentSkillStateSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('agent_skills_list', wire_args)!
	return typed_error[[]AgentSkillStateSerialize](host_reply, decode_agent_skill_state_serialize_3110)
}

// /**  Fetches one skill's `SKILL.md`, file list, and static security scan warnings before installation. */
// Upstream command: agentSkillsPreview; wire: agent_skills_preview; typedError invocation.
pub fn (mut client Commands) agent_skills_preview(owner string, repo string, git_ref string, subpath string, request RequestId) !CallResult[RemoteSkillPreview] {
	mut wire_args := map[string]json2.Any{}
	wire_args['owner'] = encode_string_1313(&owner)
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['gitRef'] = encode_string_1313(&git_ref)
	wire_args['subpath'] = encode_string_1313(&subpath)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('agent_skills_preview', wire_args)!
	return typed_error[RemoteSkillPreview](host_reply, decode_remote_skill_preview_1028)
}

// /**
// 	 *  Sets how `name` may run in `scope`, in the settings file of that scope, and returns the
// 	 *  updated list. `SKILL.md` files are never touched; the default `auto` removes the entry.
// 	 */
// Upstream command: agentSkillsSetMode; wire: agent_skills_set_mode; typedError invocation.
pub fn (mut client Commands) agent_skills_set_mode(name string, scope McpScope, mode AgentSkillMode) !CallResult[[]AgentSkillStateSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['scope'] = encode_mcp_scope_790(&scope)
	wire_args['mode'] = encode_agent_skill_mode_98(&mode)
	host_reply := client.host.invoke('agent_skills_set_mode', wire_args)!
	return typed_error[[]AgentSkillStateSerialize](host_reply, decode_agent_skill_state_serialize_3110)
}

// /**  Stops one of the task's background tasks. */
// Upstream command: agentStopBackground; wire: agent_stop_background; typedError invocation.
pub fn (mut client Commands) agent_stop_background(task string, background string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['background'] = encode_string_1313(&background)
	host_reply := client.host.invoke('agent_stop_background', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Streams the project's agent events to `subscriber`, one of the project's windows (a remote
// 	 *  host sees them all as one `window`); returns every task.
// 	 */
// Upstream command: agentSubscribe; wire: agent_subscribe; typedError invocation.
pub fn (mut client Commands) agent_subscribe(on_event Channel[AgentEventDeserialize], subscriber string) !CallResult[[]AgentTaskSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['onEvent'] = encode_channel_agent_event_deserialize_3112(&on_event)
	wire_args['subscriber'] = encode_string_1313(&subscriber)
	client.channels.register[AgentEventDeserialize](on_event, decode_agent_event_deserialize_34)
	host_reply := client.host.invoke('agent_subscribe', wire_args)!
	return typed_error[[]AgentTaskSerialize](host_reply, decode_agent_task_serialize_3111)
}

// Upstream command: agentUnarchive; wire: agent_unarchive; typedError invocation.
pub fn (mut client Commands) agent_unarchive(task string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	host_reply := client.host.invoke('agent_unarchive', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Drops a queued message and returns it (to edit it). */
// Upstream command: agentUnqueue; wire: agent_unqueue; typedError invocation.
pub fn (mut client Commands) agent_unqueue(task string, queued string) !CallResult[AgentQueued] {
	mut wire_args := map[string]json2.Any{}
	wire_args['task'] = encode_string_1313(&task)
	wire_args['queued'] = encode_string_1313(&queued)
	host_reply := client.host.invoke('agent_unqueue', wire_args)!
	return typed_error[AgentQueued](host_reply, decode_agent_queued_86)
}

// /**  Stops the events of a window that closed. */
// Upstream command: agentUnsubscribe; wire: agent_unsubscribe; typedError invocation.
pub fn (mut client Commands) agent_unsubscribe(subscriber string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['subscriber'] = encode_string_1313(&subscriber)
	host_reply := client.host.invoke('agent_unsubscribe', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Locate Duplicates over the files of `scope`. */
// Upstream command: analysisLocateDuplicates; wire: analysis_locate_duplicates; typedError invocation.
pub fn (mut client Commands) analysis_locate_duplicates(request RequestId, scope SearchScope, options DuplicateOptions) !CallResult[DuplicatesReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['scope'] = encode_search_scope_1081(&scope)
	wire_args['options'] = encode_duplicate_options_456(&options)
	host_reply := client.host.invoke('analysis_locate_duplicates', wire_args)!
	return typed_error[DuplicatesReport](host_reply, decode_duplicates_report_457)
}

// /**  Devices `adb` knows about, online ones first. */
// Upstream command: androidDevices; wire: android_devices; typedError invocation.
pub fn (mut client Commands) android_devices() !CallResult[[]AndroidDevice] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('android_devices', wire_args)!
	return typed_error[[]AndroidDevice](host_reply, decode_android_device_3113)
}

// /**
// 	 *  Follows `serial`'s log until the request is cancelled, in batches of lines.
// 	 *  `clear` empties the device's buffers first.
// 	 */
// Upstream command: androidLogcat; wire: android_logcat; typedError invocation.
pub fn (mut client Commands) android_logcat(request RequestId, serial string, clear bool, on_lines Channel[[]LogcatLine]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['serial'] = encode_string_1313(&serial)
	wire_args['clear'] = encode_bool_1319(&clear)
	wire_args['onLines'] = encode_channel_logcat_line_3115(&on_lines)
	client.channels.register[[]LogcatLine](on_lines, decode_logcat_line_3114)
	host_reply := client.host.invoke('android_logcat', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: appBuildInfo; wire: app_build_info; direct invocation.
pub fn (mut client Commands) app_build_info() !BuildInfo {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_build_info', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_build_info_170(&(host_reply.value)) or { return err }
}

// /**  A window vetoed the quit (user cancelled its unsaved-changes prompt). */
// Upstream command: appCancelQuit; wire: app_cancel_quit; direct invocation.
pub fn (mut client Commands) app_cancel_quit() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_cancel_quit', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// Upstream command: appCheckUpdate; wire: app_check_update; typedError invocation.
pub fn (mut client Commands) app_check_update(source UpdateSource) !CallResult[UpdateCheck] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_update_source_1250(&source)
	host_reply := client.host.invoke('app_check_update', wire_args)!
	return typed_error[UpdateCheck](host_reply, decode_update_check_1247)
}

// /**  Installs the `openidea` command for this user. */
// Upstream command: appCliInstall; wire: app_cli_install; typedError invocation.
pub fn (mut client Commands) app_cli_install() !CallResult[CliInstallation] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_cli_install', wire_args)!
	return typed_error[CliInstallation](host_reply, decode_cli_installation_206)
}

// /**  Removes the installed `openidea` command; returns the links removed. */
// Upstream command: appCliUninstall; wire: app_cli_uninstall; typedError invocation.
pub fn (mut client Commands) app_cli_uninstall() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_cli_uninstall', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: appInfo; wire: app_info; direct invocation.
pub fn (mut client Commands) app_info() !AppInfo {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_info', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_app_info_122(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Downloads and installs the available update, streaming progress to `on_progress`.
// 	 *  Cancellable through `request` until the download completes; the UI then restarts
// 	 *  with `app_restart`. One install runs at a time.
// 	 */
// Upstream command: appInstallUpdate; wire: app_install_update; typedError invocation.
pub fn (mut client Commands) app_install_update(source UpdateSource, request RequestId, on_progress Channel[UpdateProgress]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_update_source_1250(&source)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_update_progress_3116(&on_progress)
	client.channels.register[UpdateProgress](on_progress, decode_update_progress_1249)
	host_reply := client.host.invoke('app_install_update', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: appLogLocation; wire: app_log_location; typedError invocation.
pub fn (mut client Commands) app_log_location() !CallResult[LogLocation] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_log_location', wire_args)!
	return typed_error[LogLocation](host_reply, decode_log_location_757)
}

// /**
// 	 *  Snapshot of process memory and subsystem sizes, summed over all projects.
// 	 *  Async: the process walk runs on the blocking pool, not the main thread.
// 	 */
// Upstream command: appMetrics; wire: app_metrics; typedError invocation.
pub fn (mut client Commands) app_metrics() !CallResult[AppMetrics] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_metrics', wire_args)!
	return typed_error[AppMetrics](host_reply, decode_app_metrics_123)
}

// /**  Quits: closes every window in parallel, each of which runs its own unsaved-changes check. */
// Upstream command: appQuit; wire: app_quit; direct invocation.
pub fn (mut client Commands) app_quit() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_quit', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Release notes of `version` from the update manifest (`latest.json`), read
// 	 *  through the configured source: the `notes` text under `"en"` plus any
// 	 *  `notes.<lang>` translations keyed by their base language code, so the page
// 	 *  can show the UI's language and fall back to English. An install records the
// 	 *  notes it saw, so this is only for an update installed outside the app.
// 	 *  `Ok(None)` when the manifest covers another version or carries no notes.
// 	 *  Reads only the public manifest, like the update check: the page usually opens
// 	 *  in a window without a project.
// 	 */
// Upstream command: appReleaseNotes; wire: app_release_notes; typedError invocation.
pub fn (mut client Commands) app_release_notes(version string, source UpdateSource) !CallResult[NullableMapString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['version'] = encode_string_1313(&version)
	wire_args['source'] = encode_update_source_1250(&source)
	host_reply := client.host.invoke('app_release_notes', wire_args)!
	return typed_error[NullableMapString](host_reply, decode_nullable_map_string_3117)
}

// /**  Quits through every window's unsaved-changes check, then starts again. */
// Upstream command: appRestart; wire: app_restart; direct invocation.
pub fn (mut client Commands) app_restart() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_restart', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// Upstream command: appUpdateAnnouncement; wire: app_update_announcement; typedError invocation.
pub fn (mut client Commands) app_update_announcement(version string, automatic bool) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['version'] = encode_string_1313(&version)
	wire_args['automatic'] = encode_bool_1319(&automatic)
	host_reply := client.host.invoke('app_update_announcement', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: appUpdateStatus; wire: app_update_status; typedError invocation.
pub fn (mut client Commands) app_update_status() !CallResult[UpdateStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('app_update_status', wire_args)!
	return typed_error[UpdateStatus](host_reply, decode_update_status_1251)
}

// Upstream command: appUpdateWindowReady; wire: app_update_window_ready; typedError invocation.
pub fn (mut client Commands) app_update_window_ready(ready bool, system_locale string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['ready'] = encode_bool_1319(&ready)
	wire_args['systemLocale'] = encode_string_1313(&system_locale)
	host_reply := client.host.invoke('app_update_window_ready', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Applies a (previewed) workspace edit, e.g. after rename confirmation. */
// Upstream command: applyWorkspaceEdit; wire: apply_workspace_edit; typedError invocation.
pub fn (mut client Commands) apply_workspace_edit(edit WorkspaceEdit) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['edit'] = encode_workspace_edit_1293(&edit)
	host_reply := client.host.invoke('apply_workspace_edit', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Build › Recompile: compiles one Java source file with `javac`, streaming the
// 	 *  console and messages on `on_event`; cancellable with `cancel_request(request)`.
// 	 *  Diagnostics of `clear` (the files of the previous build) are cleared first;
// 	 *  the new messages are published as `build` diagnostics.
// 	 */
// Upstream command: buildCompileFile; wire: build_compile_file; typedError invocation.
pub fn (mut client Commands) build_compile_file(file string, request RequestId, clear []string, on_event Channel[BuildEvent]) !CallResult[BuildResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['file'] = encode_string_1313(&file)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['clear'] = encode_string_1323(&clear)
	wire_args['onEvent'] = encode_channel_build_event_3118(&on_event)
	client.channels.register[BuildEvent](on_event, decode_build_event_169)
	host_reply := client.host.invoke('build_compile_file', wire_args)!
	return typed_error[BuildResult](host_reply, decode_build_result_175)
}

// /**  Maven and Gradle projects of the window's project, from the build files plus the last sync. */
// Upstream command: buildModel; wire: build_model; typedError invocation.
pub fn (mut client Commands) build_model() !CallResult[BuildModel] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('build_model', wire_args)!
	return typed_error[BuildModel](host_reply, decode_build_model_173)
}

// /**
// 	 *  Build › Build Project / Rebuild Project / Build Module (`file`: a file or folder of the
// 	 *  module) / Build Artifacts, streaming the console and messages on `on_event`; cancellable
// 	 *  with `cancel_request(request)`. Diagnostics of `clear` (the files of the previous build)
// 	 *  are cleared first; the new messages are published as `build` diagnostics.
// 	 */
// Upstream command: buildRun; wire: build_run; typedError invocation.
pub fn (mut client Commands) build_run(kind BuildKind, file NullableString, cmake NullableString, request RequestId, clear []string, on_event Channel[BuildEvent]) !CallResult[BuildResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['kind'] = encode_build_kind_171(&kind)
	wire_args['file'] = encode_nullable_string_1321(&file)
	wire_args['cmake'] = encode_nullable_string_1321(&cmake)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['clear'] = encode_string_1323(&clear)
	wire_args['onEvent'] = encode_channel_build_event_3118(&on_event)
	client.channels.register[BuildEvent](on_event, decode_build_event_169)
	host_reply := client.host.invoke('build_run', wire_args)!
	return typed_error[BuildResult](host_reply, decode_build_result_175)
}

// /**
// 	 *  Runs Maven (`help:effective-pom dependency:tree`) or Gradle (`tasks --all`) in the
// 	 *  background, reporting progress on `on_progress`; cancellable with `cancel_request(request)`.
// 	 *  Returns the refreshed model; a failed build is reported in its `syncError`.
// 	 */
// Upstream command: buildSync; wire: build_sync; typedError invocation.
pub fn (mut client Commands) build_sync(tool BuildTool, request RequestId, offline bool, profiles []string, build_dir NullableString, on_progress Channel[SyncProgress]) !CallResult[BuildModel] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tool'] = encode_build_tool_178(&tool)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['offline'] = encode_bool_1319(&offline)
	wire_args['profiles'] = encode_string_1323(&profiles)
	wire_args['buildDir'] = encode_nullable_string_1321(&build_dir)
	wire_args['onProgress'] = encode_channel_sync_progress_3119(&on_progress)
	client.channels.register[SyncProgress](on_progress, decode_sync_progress_1178)
	host_reply := client.host.invoke('build_sync', wire_args)!
	return typed_error[BuildModel](host_reply, decode_build_model_173)
}

// Upstream command: cachesLocalDataInfo; wire: caches_local_data_info; typedError invocation.
pub fn (mut client Commands) caches_local_data_info() !CallResult[LocalDataInfo] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('caches_local_data_info', wire_args)!
	return typed_error[LocalDataInfo](host_reply, decode_local_data_info_747)
}

// /**  Schedules the invalidation for the next start (`None` cancels a pending one). */
// Upstream command: cachesScheduleInvalidation; wire: caches_schedule_invalidation; typedError invocation.
pub fn (mut client Commands) caches_schedule_invalidation(options NullableCachesScheduleInvalidationOptionsValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['options'] = encode_nullable_caches_schedule_invalidation_options_value_3121(&options)
	host_reply := client.host.invoke('caches_schedule_invalidation', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Stores (`Some`) or clears (`None`, an empty string counts) the custom
// 	 *  local-data root; with `migrate`, the current tree moves at the next start.
// 	 *  Returns the directory that takes effect after a restart. The caller
// 	 *  restarts the IDE (see `app_restart`).
// 	 */
// Upstream command: cachesSetLocalDataDir; wire: caches_set_local_data_dir; typedError invocation.
pub fn (mut client Commands) caches_set_local_data_dir(path NullableString, migrate bool) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_nullable_string_1321(&path)
	wire_args['migrate'] = encode_bool_1319(&migrate)
	host_reply := client.host.invoke('caches_set_local_data_dir', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: cancelRequest; wire: cancel_request; direct invocation.
pub fn (mut client Commands) cancel_request(id RequestId) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_request_id_1037(&id)
	host_reply := client.host.invoke('cancel_request', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Stops a background task the backend reported with `cancellable` set; false when it
// 	 *  has ended or can't be cancelled.
// 	 */
// Upstream command: cancelTask; wire: cancel_task; direct invocation.
pub fn (mut client Commands) cancel_task(id TaskId) !bool {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_task_id_1189(&id)
	host_reply := client.host.invoke('cancel_task', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// Upstream command: clearCaches; wire: clear_caches; typedError invocation.
pub fn (mut client Commands) clear_caches() !CallResult[ClearCachesResult] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clear_caches', wire_args)!
	return typed_error[ClearCachesResult](host_reply, decode_clear_caches_result_205)
}

// /**  Absolute paths on the clipboard, empty when it holds no file list. */
// Upstream command: clipboardFileList; wire: clipboard_file_list; typedError invocation.
pub fn (mut client Commands) clipboard_file_list() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clipboard_file_list', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  Whether the clipboard holds files: cheap, for the Paste item's enabled state. */
// Upstream command: clipboardHasFiles; wire: clipboard_has_files; direct invocation.
pub fn (mut client Commands) clipboard_has_files() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clipboard_has_files', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Whether the clipboard holds an image (a screenshot): cheap, for the Paste item's
// 	 *  enabled state.
// 	 */
// Upstream command: clipboardHasImage; wire: clipboard_has_image; direct invocation.
pub fn (mut client Commands) clipboard_has_image() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clipboard_has_image', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**
// 	 *  The clipboard's image as a PNG data URL: for a paste whose event carried no files
// 	 *  (WebKitGTK leaves `clipboardData` empty for a raw image, a screenshot), and for
// 	 *  the project view's Paste, which has no paste event. None when it holds no image.
// 	 */
// Upstream command: clipboardImage; wire: clipboard_image; typedError invocation.
pub fn (mut client Commands) clipboard_image() !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clipboard_image', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**
// 	 *  Replaces the clipboard with `paths`, so Explorer can paste them. Best-effort:
// 	 *  false when the clipboard stayed busy; the caller keeps working either way.
// 	 */
// Upstream command: clipboardSetFileList; wire: clipboard_set_file_list; typedError invocation.
pub fn (mut client Commands) clipboard_set_file_list(paths []string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('clipboard_set_file_list', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  The clipboard's plain text, read natively as [`clipboard_write_text`] writes it: a Paste
// 	 *  from a menu has no paste event, and WebKitGTK gives `navigator.clipboard.readText()` no
// 	 *  text there (#3041); WebView2 asks the user before letting the page read it.
// 	 */
// Upstream command: clipboardText; wire: clipboard_text; typedError invocation.
pub fn (mut client Commands) clipboard_text() !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('clipboard_text', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Copies image pixels to this computer's clipboard, including from remote project windows. */
// Upstream command: clipboardWriteImage; wire: clipboard_write_image; typedError invocation.
pub fn (mut client Commands) clipboard_write_image(png string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['png'] = encode_string_1313(&png)
	host_reply := client.host.invoke('clipboard_write_image', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Writes text locally, without WebView user-activation requirements. */
// Upstream command: clipboardWriteText; wire: clipboard_write_text; typedError invocation.
pub fn (mut client Commands) clipboard_write_text(text string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('clipboard_write_text', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: closeProject; wire: close_project; direct invocation.
pub fn (mut client Commands) close_project() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('close_project', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Reads the report a coverage run left behind. */
// Upstream command: coverageCollect; wire: coverage_collect; typedError invocation.
pub fn (mut client Commands) coverage_collect(report CoverageReportSpec) !CallResult[CoverageSuite] {
	mut wire_args := map[string]json2.Any{}
	wire_args['report'] = encode_coverage_report_spec_274(&report)
	host_reply := client.host.invoke('coverage_collect', wire_args)!
	return typed_error[CoverageSuite](host_reply, decode_coverage_suite_275)
}

// /**
// 	 *  Reads a report collected elsewhere (CI): lcov, a Go cover profile or JaCoCo XML,
// 	 *  with paths mapped into this project.
// 	 */
// Upstream command: coverageImport; wire: coverage_import; typedError invocation.
pub fn (mut client Commands) coverage_import(path IpcPath) !CallResult[CoverageSuite] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	host_reply := client.host.invoke('coverage_import', wire_args)!
	return typed_error[CoverageSuite](host_reply, decode_coverage_suite_275)
}

// /**
// 	 *  How to run `config` with coverage: the command to launch and where its report will be,
// 	 *  or which tool is missing.
// 	 */
// Upstream command: coveragePrepare; wire: coverage_prepare; typedError invocation.
pub fn (mut client Commands) coverage_prepare(config RunConfigDeserialize) !CallResult[CoveragePreparedSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	host_reply := client.host.invoke('coverage_prepare', wire_args)!
	return typed_error[CoveragePreparedSerialize](host_reply, decode_coverage_prepared_serialize_273)
}

// /**  Cucumber feature files and step definition files, for step navigation. */
// Upstream command: cucumberSources; wire: cucumber_sources; typedError invocation.
pub fn (mut client Commands) cucumber_sources() !CallResult[[]StepSource] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('cucumber_sources', wire_args)!
	return typed_error[[]StepSource](host_reply, decode_step_source_3122)
}

// Upstream command: dbApplyEdits; wire: db_apply_edits; typedError invocation.
pub fn (mut client Commands) db_apply_edits(id string, schema string, table string, edits []DbRowEdit) !CallResult[NullableF64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	wire_args['edits'] = encode_db_row_edit_3123(&edits)
	host_reply := client.host.invoke('db_apply_edits', wire_args)!
	return typed_error[NullableF64](host_reply, decode_nullable_f64_1326)
}

// Upstream command: dbApproveDucklakeSource; wire: db_approve_ducklake_source; typedError invocation.
pub fn (mut client Commands) db_approve_ducklake_source(source DataSourceDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	host_reply := client.host.invoke('db_approve_ducklake_source', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Records the exact helper and destination reviewed in the local data-source dialog. */
// Upstream command: dbApproveExternalTunnel; wire: db_approve_external_tunnel; typedError invocation.
pub fn (mut client Commands) db_approve_external_tunnel(source DataSourceDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	host_reply := client.host.invoke('db_approve_external_tunnel', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbApproveJdbcSource; wire: db_approve_jdbc_source; typedError invocation.
pub fn (mut client Commands) db_approve_jdbc_source(source DataSourceDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	host_reply := client.host.invoke('db_approve_jdbc_source', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbCatalogTableDetails; wire: db_catalog_table_details; typedError invocation.
pub fn (mut client Commands) db_catalog_table_details(id string, catalog string, schema string, table string) !CallResult[DbTableDetails] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['catalog'] = encode_string_1313(&catalog)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	host_reply := client.host.invoke('db_catalog_table_details', wire_args)!
	return typed_error[DbTableDetails](host_reply, decode_db_table_details_355)
}

// Upstream command: dbCatalogTablePage; wire: db_catalog_table_page; typedError invocation.
pub fn (mut client Commands) db_catalog_table_page(request RequestId, id string, catalog string, schema string, table string, filter NullableString, sort []DbSortKey, offset f64, limit f64) !CallResult[DbTablePage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['catalog'] = encode_string_1313(&catalog)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	wire_args['filter'] = encode_nullable_string_1321(&filter)
	wire_args['sort'] = encode_db_sort_key_3124(&sort)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('db_catalog_table_page', wire_args)!
	return typed_error[DbTablePage](host_reply, decode_db_table_page_359)
}

// Upstream command: dbCompletion; wire: db_completion; typedError invocation.
pub fn (mut client Commands) db_completion(id string) !CallResult[DbCompletion] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_completion', wire_args)!
	return typed_error[DbCompletion](host_reply, decode_db_completion_299)
}

// Upstream command: dbConnect; wire: db_connect; typedError invocation.
pub fn (mut client Commands) db_connect(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_connect', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbConnected; wire: db_connected; typedError invocation.
pub fn (mut client Commands) db_connected() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('db_connected', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: dbConsolePath; wire: db_console_path; typedError invocation.
pub fn (mut client Commands) db_console_path(id string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_console_path', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  The query consoles of data source `id`; `create` adds the next one first. */
// Upstream command: dbConsoles; wire: db_consoles; typedError invocation.
pub fn (mut client Commands) db_consoles(id string, create bool) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['create'] = encode_bool_1319(&create)
	host_reply := client.host.invoke('db_consoles', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  The project view root for every data source's query consoles (`<dataDir>/consoles/db`). */
// Upstream command: dbConsolesDir; wire: db_consoles_dir; typedError invocation.
pub fn (mut client Commands) db_consoles_dir() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('db_consoles_dir', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: dbCreateDatabase; wire: db_create_database; typedError invocation.
pub fn (mut client Commands) db_create_database(id string, template string, statement string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['template'] = encode_string_1313(&template)
	wire_args['statement'] = encode_string_1313(&statement)
	host_reply := client.host.invoke('db_create_database', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbCreateDucklake; wire: db_create_ducklake; typedError invocation.
pub fn (mut client Commands) db_create_ducklake(jdbc_driver string, directory string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['jdbcDriver'] = encode_string_1313(&jdbc_driver)
	wire_args['directory'] = encode_string_1313(&directory)
	host_reply := client.host.invoke('db_create_ducklake', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbDatabaseCatalog; wire: db_database_catalog; typedError invocation.
pub fn (mut client Commands) db_database_catalog(id string, database string) !CallResult[[]DbCatalogSchema] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['database'] = encode_string_1313(&database)
	host_reply := client.host.invoke('db_database_catalog', wire_args)!
	return typed_error[[]DbCatalogSchema](host_reply, decode_db_catalog_schema_1714)
}

// Upstream command: dbDatabases; wire: db_databases; typedError invocation.
pub fn (mut client Commands) db_databases(id string) !CallResult[DbDatabases] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_databases', wire_args)!
	return typed_error[DbDatabases](host_reply, decode_db_databases_302)
}

// Upstream command: dbDdl; wire: db_ddl; typedError invocation.
pub fn (mut client Commands) db_ddl(id string, schema string, table string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	host_reply := client.host.invoke('db_ddl', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: dbDisconnect; wire: db_disconnect; typedError invocation.
pub fn (mut client Commands) db_disconnect(id string, whole_source NullableBool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['wholeSource'] = encode_nullable_bool_1350(&whole_source)
	host_reply := client.host.invoke('db_disconnect', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbDropDatabase; wire: db_drop_database; typedError invocation.
pub fn (mut client Commands) db_drop_database(id string, database string, statement string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['database'] = encode_string_1313(&database)
	wire_args['statement'] = encode_string_1313(&statement)
	host_reply := client.host.invoke('db_drop_database', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  What made the dump at `path` and whether it creates its own database (from its first bytes). */
// Upstream command: dbDumpInfo; wire: db_dump_info; typedError invocation.
pub fn (mut client Commands) db_dump_info(path string) !CallResult[DbDumpInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('db_dump_info', wire_args)!
	return typed_error[DbDumpInfo](host_reply, decode_db_dump_info_310)
}

// Upstream command: dbExecute; wire: db_execute; typedError invocation.
pub fn (mut client Commands) db_execute(request RequestId, id string, statements []SqlStatement, skip f64, max_rows f64, schema NullableString, cell_limit NullableF64, console NullableString, console_manual NullableBool) !CallResult[[]DbStatementOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['statements'] = encode_sql_statement_3126(&statements)
	wire_args['skip'] = encode_f64_1312(&skip)
	wire_args['maxRows'] = encode_f64_1312(&max_rows)
	wire_args['schema'] = encode_nullable_string_1321(&schema)
	wire_args['cellLimit'] = encode_nullable_f64_1326(&cell_limit)
	wire_args['console'] = encode_nullable_string_1321(&console)
	wire_args['consoleManual'] = encode_nullable_bool_1350(&console_manual)
	host_reply := client.host.invoke('db_execute', wire_args)!
	return typed_error[[]DbStatementOutcome](host_reply, decode_db_statement_outcome_3125)
}

// Upstream command: dbExecuteStream; wire: db_execute_stream; typedError invocation.
pub fn (mut client Commands) db_execute_stream(request RequestId, id string, statements []SqlStatement, max_rows f64, schema NullableString, cell_limit NullableF64, on_progress Channel[ExecutionEvent], console NullableString, console_manual NullableBool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['statements'] = encode_sql_statement_3126(&statements)
	wire_args['maxRows'] = encode_f64_1312(&max_rows)
	wire_args['schema'] = encode_nullable_string_1321(&schema)
	wire_args['cellLimit'] = encode_nullable_f64_1326(&cell_limit)
	wire_args['onProgress'] = encode_channel_execution_event_3127(&on_progress)
	wire_args['console'] = encode_nullable_string_1321(&console)
	wire_args['consoleManual'] = encode_nullable_bool_1350(&console_manual)
	client.channels.register[ExecutionEvent](on_progress, decode_execution_event_484)
	host_reply := client.host.invoke('db_execute_stream', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbExplain; wire: db_explain; typedError invocation.
pub fn (mut client Commands) db_explain(request RequestId, id string, statement string, schema NullableString, console NullableString, console_manual NullableBool) !CallResult[[]DbPlanNode] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['statement'] = encode_string_1313(&statement)
	wire_args['schema'] = encode_nullable_string_1321(&schema)
	wire_args['console'] = encode_nullable_string_1321(&console)
	wire_args['consoleManual'] = encode_nullable_bool_1350(&console_manual)
	host_reply := client.host.invoke('db_explain', wire_args)!
	return typed_error[[]DbPlanNode](host_reply, decode_db_plan_node_3128)
}

// /**
// 	 *  Writes exported result data (CSV, JSON, SQL…) to `path`. Stays in the
// 	 *  desktop shell: the path comes from a local save dialog, and a remote
// 	 *  window exports through its local fs commands instead.
// 	 */
// Upstream command: dbExportFile; wire: db_export_file; typedError invocation.
pub fn (mut client Commands) db_export_file(path string, text string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('db_export_file', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbFinishConsoleTransaction; wire: db_finish_console_transaction; typedError invocation.
pub fn (mut client Commands) db_finish_console_transaction(id string, console string, commit bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['console'] = encode_string_1313(&console)
	wire_args['commit'] = encode_bool_1319(&commit)
	host_reply := client.host.invoke('db_finish_console_transaction', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbFinishTransaction; wire: db_finish_transaction; typedError invocation.
pub fn (mut client Commands) db_finish_transaction(id string, commit bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['commit'] = encode_bool_1319(&commit)
	host_reply := client.host.invoke('db_finish_transaction', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbHistory; wire: db_history; typedError invocation.
pub fn (mut client Commands) db_history(id string) !CallResult[[]DbHistoryEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_history', wire_args)!
	return typed_error[[]DbHistoryEntry](host_reply, decode_db_history_entry_3129)
}

// Upstream command: dbJdbcDriverClasses; wire: db_jdbc_driver_classes; typedError invocation.
pub fn (mut client Commands) db_jdbc_driver_classes(jars []string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['jars'] = encode_string_1323(&jars)
	host_reply := client.host.invoke('db_jdbc_driver_classes', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: dbJdbcDrivers; wire: db_jdbc_drivers; typedError invocation.
pub fn (mut client Commands) db_jdbc_drivers() !CallResult[[]DbJdbcDriverSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('db_jdbc_drivers', wire_args)!
	return typed_error[[]DbJdbcDriverSerialize](host_reply, decode_db_jdbc_driver_serialize_3130)
}

// Upstream command: dbObjectDdl; wire: db_object_ddl; typedError invocation.
pub fn (mut client Commands) db_object_ddl(id string, schema string, kind DbObjectKind, name string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['kind'] = encode_db_object_kind_326(&kind)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('db_object_ddl', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: dbReleaseConsole; wire: db_release_console; typedError invocation.
pub fn (mut client Commands) db_release_console(console string, id NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['console'] = encode_string_1313(&console)
	wire_args['id'] = encode_nullable_string_1321(&id)
	host_reply := client.host.invoke('db_release_console', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Closes what the pages of a result keep open on the server (its result tab was closed). */
// Upstream command: dbReleaseResult; wire: db_release_result; typedError invocation.
pub fn (mut client Commands) db_release_result(id string, statement string, schema NullableString, console NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['statement'] = encode_string_1313(&statement)
	wire_args['schema'] = encode_nullable_string_1321(&schema)
	wire_args['console'] = encode_nullable_string_1321(&console)
	host_reply := client.host.invoke('db_release_result', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbRemoveHistory; wire: db_remove_history; typedError invocation.
pub fn (mut client Commands) db_remove_history(id string, texts NullableArrayString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['texts'] = encode_nullable_array_string_1448(&texts)
	host_reply := client.host.invoke('db_remove_history', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbRemoveJdbcDriver; wire: db_remove_jdbc_driver; typedError invocation.
pub fn (mut client Commands) db_remove_jdbc_driver(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_remove_jdbc_driver', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Row `row` (from 0) of the result of `statement`, whole: what a page of a run with a
// 	 *  `cell_limit` shows cut short.
// 	 */
// Upstream command: dbResultRow; wire: db_result_row; typedError invocation.
pub fn (mut client Commands) db_result_row(request RequestId, id string, statement SqlStatement, row f64, schema NullableString, console NullableString, console_manual NullableBool) !CallResult[DbQueryResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['statement'] = encode_sql_statement_1129(&statement)
	wire_args['row'] = encode_f64_1312(&row)
	wire_args['schema'] = encode_nullable_string_1321(&schema)
	wire_args['console'] = encode_nullable_string_1321(&console)
	wire_args['consoleManual'] = encode_nullable_bool_1350(&console_manual)
	host_reply := client.host.invoke('db_result_row', wire_args)!
	return typed_error[DbQueryResult](host_reply, decode_db_query_result_336)
}

// Upstream command: dbRetainCatalog; wire: db_retain_catalog; typedError invocation.
pub fn (mut client Commands) db_retain_catalog(id string, databases []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['databases'] = encode_string_1323(&databases)
	host_reply := client.host.invoke('db_retain_catalog', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Runs `job` against target `id` and streams the tool's output; returns its exit code. Stays
// 	 *  in the desktop shell like [`db_export_file`]: the paths in `job` are local.
// 	 */
// Upstream command: dbRunTool; wire: db_run_tool; typedError invocation.
pub fn (mut client Commands) db_run_tool(request RequestId, id string, executable string, job DbToolJob, on_output Channel[[]DbToolLine]) !CallResult[NullableF64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['executable'] = encode_string_1313(&executable)
	wire_args['job'] = encode_db_tool_job_362(&job)
	wire_args['onOutput'] = encode_channel_db_tool_line_3132(&on_output)
	client.channels.register[[]DbToolLine](on_output, decode_db_tool_line_3131)
	host_reply := client.host.invoke('db_run_tool', wire_args)!
	return typed_error[NullableF64](host_reply, decode_nullable_f64_1326)
}

// Upstream command: dbSaveJdbcDriver; wire: db_save_jdbc_driver; typedError invocation.
pub fn (mut client Commands) db_save_jdbc_driver(driver DbJdbcDriverDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['driver'] = encode_db_jdbc_driver_deserialize_321(&driver)
	host_reply := client.host.invoke('db_save_jdbc_driver', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSaveSourceFolders; wire: db_save_source_folders; typedError invocation.
pub fn (mut client Commands) db_save_source_folders(folders []DbSourceFolderDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['folders'] = encode_db_source_folder_deserialize_3133(&folders)
	host_reply := client.host.invoke('db_save_source_folders', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSaveSourceVisibility; wire: db_save_source_visibility; typedError invocation.
pub fn (mut client Commands) db_save_source_visibility(id string, available []string, change DbVisibilityChange) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['available'] = encode_string_1323(&available)
	wire_args['change'] = encode_db_visibility_change_367(&change)
	host_reply := client.host.invoke('db_save_source_visibility', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSaveSources; wire: db_save_sources; typedError invocation.
pub fn (mut client Commands) db_save_sources(sources []DataSourceDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['sources'] = encode_data_source_deserialize_3134(&sources)
	host_reply := client.host.invoke('db_save_sources', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSavedCatalog; wire: db_saved_catalog; typedError invocation.
pub fn (mut client Commands) db_saved_catalog(id string) !CallResult[NullableDbSavedCatalogResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_saved_catalog', wire_args)!
	return typed_error[NullableDbSavedCatalogResultValue](host_reply, decode_nullable_db_saved_catalog_result_value_3136)
}

// Upstream command: dbSchemaObjects; wire: db_schema_objects; typedError invocation.
pub fn (mut client Commands) db_schema_objects(id string, schema string) !CallResult[DbSchemaObjects] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	host_reply := client.host.invoke('db_schema_objects', wire_args)!
	return typed_error[DbSchemaObjects](host_reply, decode_db_schema_objects_341)
}

// Upstream command: dbSchemas; wire: db_schemas; typedError invocation.
pub fn (mut client Commands) db_schemas(id string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_schemas', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  `server_version_num` of the PostgreSQL server of target `id` (connects first). */
// Upstream command: dbServerVersion; wire: db_server_version; typedError invocation.
pub fn (mut client Commands) db_server_version(id string) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_server_version', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// Upstream command: dbSessionContext; wire: db_session_context; typedError invocation.
pub fn (mut client Commands) db_session_context(id string) !CallResult[DbSessionContext] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_session_context', wire_args)!
	return typed_error[DbSessionContext](host_reply, decode_db_session_context_344)
}

// Upstream command: dbSetConsoleManualCommit; wire: db_set_console_manual_commit; typedError invocation.
pub fn (mut client Commands) db_set_console_manual_commit(id string, console string, manual bool) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['console'] = encode_string_1313(&console)
	wire_args['manual'] = encode_bool_1319(&manual)
	host_reply := client.host.invoke('db_set_console_manual_commit', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: dbSetManualCommit; wire: db_set_manual_commit; typedError invocation.
pub fn (mut client Commands) db_set_manual_commit(id string, manual bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['manual'] = encode_bool_1319(&manual)
	host_reply := client.host.invoke('db_set_manual_commit', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSetPassword; wire: db_set_password; typedError invocation.
pub fn (mut client Commands) db_set_password(id string, password NullableString, save bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['password'] = encode_nullable_string_1321(&password)
	wire_args['save'] = encode_bool_1319(&save)
	host_reply := client.host.invoke('db_set_password', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSetSshSecret; wire: db_set_ssh_secret; typedError invocation.
pub fn (mut client Commands) db_set_ssh_secret(id string, secret NullableString, save bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['secret'] = encode_nullable_string_1321(&secret)
	wire_args['save'] = encode_bool_1319(&save)
	host_reply := client.host.invoke('db_set_ssh_secret', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbSourceFolders; wire: db_source_folders; typedError invocation.
pub fn (mut client Commands) db_source_folders() !CallResult[[]DbSourceFolderSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('db_source_folders', wire_args)!
	return typed_error[[]DbSourceFolderSerialize](host_reply, decode_db_source_folder_serialize_3137)
}

// Upstream command: dbSources; wire: db_sources; typedError invocation.
pub fn (mut client Commands) db_sources() !CallResult[[]DataSourceSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('db_sources', wire_args)!
	return typed_error[[]DataSourceSerialize](host_reply, decode_data_source_serialize_3138)
}

// Upstream command: dbStatements; wire: db_statements; typedError invocation.
pub fn (mut client Commands) db_statements(id string, text string, from f64, to f64) !CallResult[[]SqlStatement] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['from'] = encode_f64_1312(&from)
	wire_args['to'] = encode_f64_1312(&to)
	host_reply := client.host.invoke('db_statements', wire_args)!
	return typed_error[[]SqlStatement](host_reply, decode_sql_statement_3126)
}

// Upstream command: dbTableDetails; wire: db_table_details; typedError invocation.
pub fn (mut client Commands) db_table_details(id string, schema string, table string) !CallResult[DbTableDetails] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	host_reply := client.host.invoke('db_table_details', wire_args)!
	return typed_error[DbTableDetails](host_reply, decode_db_table_details_355)
}

// Upstream command: dbTableGrants; wire: db_table_grants; typedError invocation.
pub fn (mut client Commands) db_table_grants(id string, schema string, table string) !CallResult[[]DbTableGrant] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	host_reply := client.host.invoke('db_table_grants', wire_args)!
	return typed_error[[]DbTableGrant](host_reply, decode_db_table_grant_3139)
}

// Upstream command: dbTablePage; wire: db_table_page; typedError invocation.
pub fn (mut client Commands) db_table_page(request RequestId, id string, schema string, table string, filter NullableString, sort []DbSortKey, offset f64, limit f64) !CallResult[DbTablePage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	wire_args['table'] = encode_string_1313(&table)
	wire_args['filter'] = encode_nullable_string_1321(&filter)
	wire_args['sort'] = encode_db_sort_key_3124(&sort)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('db_table_page', wire_args)!
	return typed_error[DbTablePage](host_reply, decode_db_table_page_359)
}

// Upstream command: dbTables; wire: db_tables; typedError invocation.
pub fn (mut client Commands) db_tables(id string, schema string) !CallResult[[]DbTableInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['schema'] = encode_string_1313(&schema)
	host_reply := client.host.invoke('db_tables', wire_args)!
	return typed_error[[]DbTableInfo](host_reply, decode_db_table_info_1715)
}

// Upstream command: dbTest; wire: db_test; typedError invocation.
pub fn (mut client Commands) db_test(source DataSourceDeserialize, password NullableString, ssh_secret NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	wire_args['password'] = encode_nullable_string_1321(&password)
	wire_args['sshSecret'] = encode_nullable_string_1321(&ssh_secret)
	host_reply := client.host.invoke('db_test', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Tests the reviewed helper once, without persisting approval for subsequent connections. */
// Upstream command: dbTestExternalTunnel; wire: db_test_external_tunnel; typedError invocation.
pub fn (mut client Commands) db_test_external_tunnel(request RequestId, source DataSourceDeserialize, password NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	wire_args['password'] = encode_nullable_string_1321(&password)
	host_reply := client.host.invoke('db_test_external_tunnel', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Data Source › SSH/SSL › Test SSH Tunnel. */
// Upstream command: dbTestTunnel; wire: db_test_tunnel; typedError invocation.
pub fn (mut client Commands) db_test_tunnel(source DataSourceDeserialize, ssh_secret NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_data_source_deserialize_289(&source)
	wire_args['sshSecret'] = encode_nullable_string_1321(&ssh_secret)
	host_reply := client.host.invoke('db_test_tunnel', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Installed copies of `tool`, newest first. */
// Upstream command: dbToolInstalls; wire: db_tool_installs; typedError invocation.
pub fn (mut client Commands) db_tool_installs(tool DbTool) !CallResult[[]DbToolInstall] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tool'] = encode_db_tool_360(&tool)
	host_reply := client.host.invoke('db_tool_installs', wire_args)!
	return typed_error[[]DbToolInstall](host_reply, decode_db_tool_install_3140)
}

// /**  The long options the executable at `path` lists in its `--help` (`masking-policies`…). */
// Upstream command: dbToolOptions; wire: db_tool_options; typedError invocation.
pub fn (mut client Commands) db_tool_options(path string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('db_tool_options', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  The command line `db_run_tool` would run, without the password. */
// Upstream command: dbToolPreview; wire: db_tool_preview; typedError invocation.
pub fn (mut client Commands) db_tool_preview(id string, executable string, job DbToolJob) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['executable'] = encode_string_1313(&executable)
	wire_args['job'] = encode_db_tool_job_362(&job)
	host_reply := client.host.invoke('db_tool_preview', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  The version line of the executable at `path`. */
// Upstream command: dbToolVersion; wire: db_tool_version; typedError invocation.
pub fn (mut client Commands) db_tool_version(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('db_tool_version', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: dbTrustSshHost; wire: db_trust_ssh_host; typedError invocation.
pub fn (mut client Commands) db_trust_ssh_host(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('db_trust_ssh_host', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dbWorkspaceJoin; wire: db_workspace_join; typedError invocation.
pub fn (mut client Commands) db_workspace_join(request RequestId, driver string, plan DbWorkspaceJoinPlan) !CallResult[DbQueryResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['driver'] = encode_string_1313(&driver)
	wire_args['plan'] = encode_db_workspace_join_plan_370(&plan)
	host_reply := client.host.invoke('db_workspace_join', wire_args)!
	return typed_error[DbQueryResult](host_reply, decode_db_query_result_336)
}

// /**  Attach to Process: the user's processes a debugger can attach to. */
// Upstream command: debugAttachableProcesses; wire: debug_attachable_processes; typedError invocation.
pub fn (mut client Commands) debug_attachable_processes() !CallResult[[]AttachableProcess] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('debug_attachable_processes', wire_args)!
	return typed_error[[]AttachableProcess](host_reply, decode_attachable_process_3141)
}

// /**  Last known verification states of a file's breakpoints (refetch on `breakpointsChanged`). */
// Upstream command: debugBreakpointStates; wire: debug_breakpoint_states; typedError invocation.
pub fn (mut client Commands) debug_breakpoint_states(path string) !CallResult[[]BreakpointState] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('debug_breakpoint_states', wire_args)!
	return typed_error[[]BreakpointState](host_reply, decode_breakpoint_state_3142)
}

// Upstream command: debugCapabilities; wire: debug_capabilities; typedError invocation.
pub fn (mut client Commands) debug_capabilities(session DebugSessionId) !CallResult[DebugCapabilities] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_capabilities', wire_args)!
	return typed_error[DebugCapabilities](host_reply, decode_debug_capabilities_373)
}

// /**  Completions for an expression typed in Evaluate (`line` / `column` 0-based, UTF-16). */
// Upstream command: debugCompletions; wire: debug_completions; typedError invocation.
pub fn (mut client Commands) debug_completions(session DebugSessionId, frame_id NullableF64, text string, line f64, column f64) !CallResult[[]DebugCompletion] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_nullable_f64_1326(&frame_id)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['line'] = encode_f64_1312(&line)
	wire_args['column'] = encode_f64_1312(&column)
	host_reply := client.host.invoke('debug_completions', wire_args)!
	return typed_error[[]DebugCompletion](host_reply, decode_debug_completion_3143)
}

// Upstream command: debugDataBreakpointInfo; wire: debug_data_breakpoint_info; typedError invocation.
pub fn (mut client Commands) debug_data_breakpoint_info(session DebugSessionId, container f64, name string, frame_id NullableF64) !CallResult[DataBreakpointInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['container'] = encode_f64_1312(&container)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['frameId'] = encode_nullable_f64_1326(&frame_id)
	host_reply := client.host.invoke('debug_data_breakpoint_info', wire_args)!
	return typed_error[DataBreakpointInfo](host_reply, decode_data_breakpoint_info_287)
}

// /**
// 	 *  Disassembly view: `count` instructions from `before` instructions ahead of `memory_reference`
// 	 *  (a frame's instruction pointer or an instruction's address).
// 	 */
// Upstream command: debugDisassemble; wire: debug_disassemble; typedError invocation.
pub fn (mut client Commands) debug_disassemble(session DebugSessionId, memory_reference string, before f64, count f64) !CallResult[[]InstructionSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['memoryReference'] = encode_string_1313(&memory_reference)
	wire_args['before'] = encode_f64_1312(&before)
	wire_args['count'] = encode_f64_1312(&count)
	host_reply := client.host.invoke('debug_disassemble', wire_args)!
	return typed_error[[]InstructionSerialize](host_reply, decode_instruction_serialize_3144)
}

// Upstream command: debugEvaluate; wire: debug_evaluate; typedError invocation.
pub fn (mut client Commands) debug_evaluate(session DebugSessionId, frame_id NullableF64, expression string) !CallResult[VariableSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_nullable_f64_1326(&frame_id)
	wire_args['expression'] = encode_string_1313(&expression)
	host_reply := client.host.invoke('debug_evaluate', wire_args)!
	return typed_error[VariableSerialize](host_reply, decode_variable_serialize_1256)
}

// /**  Evaluate with an explicit DAP context: `repl`, `watch`, `hover` or `clipboard`. */
// Upstream command: debugEvaluateIn; wire: debug_evaluate_in; typedError invocation.
pub fn (mut client Commands) debug_evaluate_in(session DebugSessionId, frame_id NullableF64, expression string, context NullableString) !CallResult[VariableSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_nullable_f64_1326(&frame_id)
	wire_args['expression'] = encode_string_1313(&expression)
	wire_args['context'] = encode_nullable_string_1321(&context)
	host_reply := client.host.invoke('debug_evaluate_in', wire_args)!
	return typed_error[VariableSerialize](host_reply, decode_variable_serialize_1256)
}

// Upstream command: debugExceptionFilters; wire: debug_exception_filters; typedError invocation.
pub fn (mut client Commands) debug_exception_filters() !CallResult[[]SessionExceptionFilters] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('debug_exception_filters', wire_args)!
	return typed_error[[]SessionExceptionFilters](host_reply, decode_session_exception_filters_3145)
}

// /**  Force Step Over: step over with every breakpoint suspended until the step ends. */
// Upstream command: debugForceStepOver; wire: debug_force_step_over; typedError invocation.
pub fn (mut client Commands) debug_force_step_over(session DebugSessionId, thread_id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	host_reply := client.host.invoke('debug_force_step_over', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  A loopback port that is free right now, for a debug agent the launch line starts. */
// Upstream command: debugFreePort; wire: debug_free_port; typedError invocation.
pub fn (mut client Commands) debug_free_port() !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('debug_free_port', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**  Dumps the session's JVM and analyzes the dump; cancel with `request`. */
// Upstream command: debugHeapCapture; wire: debug_heap_capture; typedError invocation.
pub fn (mut client Commands) debug_heap_capture(session DebugSessionId, request RequestId, on_progress Channel[HeapProgress]) !CallResult[HeapCaptureResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_heap_progress_3146(&on_progress)
	client.channels.register[HeapProgress](on_progress, decode_heap_progress_595)
	host_reply := client.host.invoke('debug_heap_capture', wire_args)!
	return typed_error[HeapCaptureResult](host_reply, decode_heap_capture_result_584)
}

// Upstream command: debugHeapClasses; wire: debug_heap_classes; typedError invocation.
pub fn (mut client Commands) debug_heap_classes(snapshot HeapSnapshotId) !CallResult[[]HeapClassRow] {
	mut wire_args := map[string]json2.Any{}
	wire_args['snapshot'] = encode_heap_snapshot_id_598(&snapshot)
	host_reply := client.host.invoke('debug_heap_classes', wire_args)!
	return typed_error[[]HeapClassRow](host_reply, decode_heap_class_row_3147)
}

// Upstream command: debugHeapClose; wire: debug_heap_close; typedError invocation.
pub fn (mut client Commands) debug_heap_close(snapshot HeapSnapshotId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['snapshot'] = encode_heap_snapshot_id_598(&snapshot)
	host_reply := client.host.invoke('debug_heap_close', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugHeapCompare; wire: debug_heap_compare; typedError invocation.
pub fn (mut client Commands) debug_heap_compare(base HeapSnapshotId, current HeapSnapshotId) !CallResult[[]HeapClassDiff] {
	mut wire_args := map[string]json2.Any{}
	wire_args['base'] = encode_heap_snapshot_id_598(&base)
	wire_args['current'] = encode_heap_snapshot_id_598(&current)
	host_reply := client.host.invoke('debug_heap_compare', wire_args)!
	return typed_error[[]HeapClassDiff](host_reply, decode_heap_class_diff_3148)
}

// /**  A page of the dominator tree: under `parent`, of type `classIndex`, or both. */
// Upstream command: debugHeapDominators; wire: debug_heap_dominators; typedError invocation.
pub fn (mut client Commands) debug_heap_dominators(snapshot HeapSnapshotId, parent NullableF64, class_index NullableF64, offset f64, limit f64) !CallResult[HeapObjectPage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['snapshot'] = encode_heap_snapshot_id_598(&snapshot)
	wire_args['parent'] = encode_nullable_f64_1326(&parent)
	wire_args['classIndex'] = encode_nullable_f64_1326(&class_index)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('debug_heap_dominators', wire_args)!
	return typed_error[HeapObjectPage](host_reply, decode_heap_object_page_588)
}

// /**  Analyzes an `.hprof` file; cancel with `request`. */
// Upstream command: debugHeapOpen; wire: debug_heap_open; typedError invocation.
pub fn (mut client Commands) debug_heap_open(path IpcPath, request RequestId, on_progress Channel[HeapProgress]) !CallResult[HeapOpenResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_heap_progress_3146(&on_progress)
	client.channels.register[HeapProgress](on_progress, decode_heap_progress_595)
	host_reply := client.host.invoke('debug_heap_open', wire_args)!
	return typed_error[HeapOpenResult](host_reply, decode_heap_open_result_591)
}

// /**  The shortest path from `object` to a GC root; `null` when it is unreachable. */
// Upstream command: debugHeapPath; wire: debug_heap_path; typedError invocation.
pub fn (mut client Commands) debug_heap_path(snapshot HeapSnapshotId, object HeapObjectRef) !CallResult[NullableDebugHeapPathResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['snapshot'] = encode_heap_snapshot_id_598(&snapshot)
	wire_args['object'] = encode_heap_object_ref_589(&object)
	host_reply := client.host.invoke('debug_heap_path', wire_args)!
	return typed_error[NullableDebugHeapPathResultValue](host_reply, decode_nullable_debug_heap_path_result_value_3150)
}

// /**  Copies the snapshot's dump to `path`, replacing a file there. */
// Upstream command: debugHeapSave; wire: debug_heap_save; typedError invocation.
pub fn (mut client Commands) debug_heap_save(snapshot HeapSnapshotId, path IpcPath) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['snapshot'] = encode_heap_snapshot_id_598(&snapshot)
	wire_args['path'] = encode_ipc_path_680(&path)
	host_reply := client.host.invoke('debug_heap_save', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugHotReload; wire: debug_hot_reload; typedError invocation.
pub fn (mut client Commands) debug_hot_reload(session DebugSessionId, reason HotReloadReason) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['reason'] = encode_hot_reload_reason_620(&reason)
	host_reply := client.host.invoke('debug_hot_reload', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugHotRestart; wire: debug_hot_restart; typedError invocation.
pub fn (mut client Commands) debug_hot_restart(session DebugSessionId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_hot_restart', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Breakpoints of a debugged page on DOM events and on requests (js-debug). */
// Upstream command: debugJsCustomBreakpoints; wire: debug_js_custom_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_js_custom_breakpoints(session DebugSessionId, ids []string, xhr []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['ids'] = encode_string_1323(&ids)
	wire_args['xhr'] = encode_string_1323(&xhr)
	host_reply := client.host.invoke('debug_js_custom_breakpoints', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The body of a response a debugged page received. */
// Upstream command: debugJsResponseBody; wire: debug_js_response_body; typedError invocation.
pub fn (mut client Commands) debug_js_response_body(session DebugSessionId, request_id string) !CallResult[JsResponseBody] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['requestId'] = encode_string_1313(&request_id)
	host_reply := client.host.invoke('debug_js_response_body', wire_args)!
	return typed_error[JsResponseBody](host_reply, decode_js_response_body_693)
}

// /**
// 	 *  The responses a debugged page gets in place of the server's, by a part of the URL; none
// 	 *  switches the replacing off.
// 	 */
// Upstream command: debugJsResponseOverrides; wire: debug_js_response_overrides; typedError invocation.
pub fn (mut client Commands) debug_js_response_overrides(session DebugSessionId, rules []JsResponseRule) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['rules'] = encode_js_response_rule_3151(&rules)
	host_reply := client.host.invoke('debug_js_response_overrides', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Starts recording a debugged page's CPU profile. */
// Upstream command: debugJsStartProfile; wire: debug_js_start_profile; typedError invocation.
pub fn (mut client Commands) debug_js_start_profile(session DebugSessionId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_js_start_profile', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Ends the recording: a directory holding the profile as `page.cpuprofile`. */
// Upstream command: debugJsStopProfile; wire: debug_js_stop_profile; typedError invocation.
pub fn (mut client Commands) debug_js_stop_profile(session DebugSessionId) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_js_stop_profile', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  The debuggee JVM's loaded classes (instances and shallow bytes), or why they cannot be read. */
// Upstream command: debugJvmMemoryClasses; wire: debug_jvm_memory_classes; typedError invocation.
pub fn (mut client Commands) debug_jvm_memory_classes(session DebugSessionId) !CallResult[JvmMemoryResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_jvm_memory_classes', wire_args)!
	return typed_error[JvmMemoryResult](host_reply, decode_jvm_memory_result_706)
}

// /**  The fields (or array elements) of an instance in the stopped JVM. */
// Upstream command: debugJvmMemoryFields; wire: debug_jvm_memory_fields; typedError invocation.
pub fn (mut client Commands) debug_jvm_memory_fields(session DebugSessionId, object JvmObjectRef) !CallResult[JvmFieldsResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['object'] = encode_jvm_object_ref_710(&object)
	host_reply := client.host.invoke('debug_jvm_memory_fields', wire_args)!
	return typed_error[JvmFieldsResult](host_reply, decode_jvm_fields_result_701)
}

// /**  Up to `limit` live instances of the class in the stopped JVM. */
// Upstream command: debugJvmMemoryInstances; wire: debug_jvm_memory_instances; typedError invocation.
pub fn (mut client Commands) debug_jvm_memory_instances(session DebugSessionId, class_name string, limit f64) !CallResult[JvmInstancesResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['className'] = encode_string_1313(&class_name)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('debug_jvm_memory_instances', wire_args)!
	return typed_error[JvmInstancesResult](host_reply, decode_jvm_instances_result_705)
}

// /**  The objects that hold a reference to `object`; `limit` 0 selects the default. */
// Upstream command: debugJvmMemoryReferrers; wire: debug_jvm_memory_referrers; typedError invocation.
pub fn (mut client Commands) debug_jvm_memory_referrers(session DebugSessionId, object JvmObjectRef, limit f64) !CallResult[JvmReferrersResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['object'] = encode_jvm_object_ref_710(&object)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('debug_jvm_memory_referrers', wire_args)!
	return typed_error[JvmReferrersResult](host_reply, decode_jvm_referrers_result_713)
}

// /**
// 	 *  A `Thread.print -l` of the debuggee JVM (with the JSON dump on JDK 21+), or why it cannot be
// 	 *  taken.
// 	 */
// Upstream command: debugJvmThreadDump; wire: debug_jvm_thread_dump; typedError invocation.
pub fn (mut client Commands) debug_jvm_thread_dump(session DebugSessionId) !CallResult[JvmThreadsResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_jvm_thread_dump', wire_args)!
	return typed_error[JvmThreadsResult](host_reply, decode_jvm_threads_result_715)
}

// /**
// 	 *  Remote JVM Debug in listen mode: waits (cancellable through `request`) for the remote
// 	 *  JVM to connect to `host:port`; returns the loopback port java-debug attaches to.
// 	 */
// Upstream command: debugListenForJvm; wire: debug_listen_for_jvm; typedError invocation.
pub fn (mut client Commands) debug_listen_for_jvm(request RequestId, host string, port f64) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['host'] = encode_string_1313(&host)
	wire_args['port'] = encode_f64_1312(&port)
	host_reply := client.host.invoke('debug_listen_for_jvm', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// Upstream command: debugPause; wire: debug_pause; typedError invocation.
pub fn (mut client Commands) debug_pause(session DebugSessionId, thread_id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	host_reply := client.host.invoke('debug_pause', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Memory View: `count` bytes from `offset` bytes after `memory_reference` (a variable's,
// 	 *  an evaluation result's or an earlier read's address).
// 	 */
// Upstream command: debugReadMemory; wire: debug_read_memory; typedError invocation.
pub fn (mut client Commands) debug_read_memory(session DebugSessionId, memory_reference string, offset f64, count f64) !CallResult[MemoryBlock] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['memoryReference'] = encode_string_1313(&memory_reference)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['count'] = encode_f64_1312(&count)
	host_reply := client.host.invoke('debug_read_memory', wire_args)!
	return typed_error[MemoryBlock](host_reply, decode_memory_block_800)
}

// /**  HotSwap (Reload Changed Classes) in a java-debug session. */
// Upstream command: debugRedefineClasses; wire: debug_redefine_classes; typedError invocation.
pub fn (mut client Commands) debug_redefine_classes(session DebugSessionId) !CallResult[HotSwapResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_redefine_classes', wire_args)!
	return typed_error[HotSwapResult](host_reply, decode_hot_swap_result_622)
}

// /**  Replaces all of this window's line breakpoints with `files`. */
// Upstream command: debugReplaceBreakpoints; wire: debug_replace_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_replace_breakpoints(files map[string][]Breakpoint) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['files'] = encode_map_string_breakpoint_3153(&files)
	host_reply := client.host.invoke('debug_replace_breakpoints', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugResolveVariable; wire: debug_resolve_variable; typedError invocation.
pub fn (mut client Commands) debug_resolve_variable(session DebugSessionId, variable VariableDeserialize) !CallResult[VariableSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['variable'] = encode_variable_deserialize_1255(&variable)
	host_reply := client.host.invoke('debug_resolve_variable', wire_args)!
	return typed_error[VariableSerialize](host_reply, decode_variable_serialize_1256)
}

// /**  Reset Frame (Drop Frame). */
// Upstream command: debugRestartFrame; wire: debug_restart_frame; typedError invocation.
pub fn (mut client Commands) debug_restart_frame(session DebugSessionId, frame_id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_f64_1312(&frame_id)
	host_reply := client.host.invoke('debug_restart_frame', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugResume; wire: debug_resume; typedError invocation.
pub fn (mut client Commands) debug_resume(session DebugSessionId, thread_id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	host_reply := client.host.invoke('debug_resume', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugRunTo; wire: debug_run_to; typedError invocation.
pub fn (mut client Commands) debug_run_to(session DebugSessionId, thread_id f64, path string, line f64, force bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['line'] = encode_f64_1312(&line)
	wire_args['force'] = encode_bool_1319(&force)
	host_reply := client.host.invoke('debug_run_to', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugScopes; wire: debug_scopes; typedError invocation.
pub fn (mut client Commands) debug_scopes(session DebugSessionId, frame_id f64) !CallResult[[]Scope] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_f64_1312(&frame_id)
	host_reply := client.host.invoke('debug_scopes', wire_args)!
	return typed_error[[]Scope](host_reply, decode_scope_3154)
}

// /**  Types `text` into the session's program (a `runInTerminal` program). */
// Upstream command: debugSendInput; wire: debug_send_input; typedError invocation.
pub fn (mut client Commands) debug_send_input(session DebugSessionId, text string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('debug_send_input', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  This window's live sessions, including adapter-started child sessions. */
// Upstream command: debugSessions; wire: debug_sessions; typedError invocation.
pub fn (mut client Commands) debug_sessions() !CallResult[[]SessionInfo] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('debug_sessions', wire_args)!
	return typed_error[[]SessionInfo](host_reply, decode_session_info_3155)
}

// /**  This window's breakpoints of `path`. */
// Upstream command: debugSetBreakpoints; wire: debug_set_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_set_breakpoints(path string, breakpoints []Breakpoint) !CallResult[[]BreakpointState] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['breakpoints'] = encode_breakpoint_3152(&breakpoints)
	host_reply := client.host.invoke('debug_set_breakpoints', wire_args)!
	return typed_error[[]BreakpointState](host_reply, decode_breakpoint_state_3142)
}

// /**  Field watchpoints; states aligned with `breakpoints`. */
// Upstream command: debugSetDataBreakpoints; wire: debug_set_data_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_set_data_breakpoints(breakpoints []DataBreakpoint) !CallResult[[]BreakpointState] {
	mut wire_args := map[string]json2.Any{}
	wire_args['breakpoints'] = encode_data_breakpoint_3156(&breakpoints)
	host_reply := client.host.invoke('debug_set_data_breakpoints', wire_args)!
	return typed_error[[]BreakpointState](host_reply, decode_breakpoint_state_3142)
}

// Upstream command: debugSetExceptionBreakpoints; wire: debug_set_exception_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_set_exception_breakpoints(choices map[string]bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['choices'] = encode_map_string_bool_1490(&choices)
	host_reply := client.host.invoke('debug_set_exception_breakpoints', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Exception breakpoints on chosen classes (all sessions that take them, and later ones). */
// Upstream command: debugSetExceptionClassBreakpoints; wire: debug_set_exception_class_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_set_exception_class_breakpoints(breakpoints []ExceptionClassBreakpoint) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['breakpoints'] = encode_exception_class_breakpoint_3157(&breakpoints)
	host_reply := client.host.invoke('debug_set_exception_class_breakpoints', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Method breakpoints (all files); states aligned with `breakpoints`. */
// Upstream command: debugSetFunctionBreakpoints; wire: debug_set_function_breakpoints; typedError invocation.
pub fn (mut client Commands) debug_set_function_breakpoints(breakpoints []FunctionBreakpoint) !CallResult[[]BreakpointState] {
	mut wire_args := map[string]json2.Any{}
	wire_args['breakpoints'] = encode_function_breakpoint_3158(&breakpoints)
	host_reply := client.host.invoke('debug_set_function_breakpoints', wire_args)!
	return typed_error[[]BreakpointState](host_reply, decode_breakpoint_state_3142)
}

// Upstream command: debugSetVariable; wire: debug_set_variable; typedError invocation.
pub fn (mut client Commands) debug_set_variable(session DebugSessionId, container f64, name string, evaluate_name NullableString, frame_id NullableF64, value string) !CallResult[VariableSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['container'] = encode_f64_1312(&container)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['evaluateName'] = encode_nullable_string_1321(&evaluate_name)
	wire_args['frameId'] = encode_nullable_f64_1326(&frame_id)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('debug_set_variable', wire_args)!
	return typed_error[VariableSerialize](host_reply, decode_variable_serialize_1256)
}

// Upstream command: debugStackTrace; wire: debug_stack_trace; typedError invocation.
pub fn (mut client Commands) debug_stack_trace(session DebugSessionId, thread_id f64) !CallResult[[]StackFrameSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	host_reply := client.host.invoke('debug_stack_trace', wire_args)!
	return typed_error[[]StackFrameSerialize](host_reply, decode_stack_frame_serialize_3159)
}

// /**  Starts a session owned by this window: its events (and those of child sessions) go here only. */
// Upstream command: debugStart; wire: debug_start; typedError invocation.
pub fn (mut client Commands) debug_start(config LaunchConfig) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_launch_config_733(&config)
	host_reply := client.host.invoke('debug_start', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// Upstream command: debugStep; wire: debug_step; typedError invocation.
pub fn (mut client Commands) debug_step(session DebugSessionId, thread_id f64, kind StepKind) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	wire_args['kind'] = encode_step_kind_1155(&kind)
	host_reply := client.host.invoke('debug_step', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugStepInTarget; wire: debug_step_in_target; typedError invocation.
pub fn (mut client Commands) debug_step_in_target(session DebugSessionId, thread_id f64, target_id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	wire_args['targetId'] = encode_f64_1312(&target_id)
	host_reply := client.host.invoke('debug_step_in_target', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Smart Step Into: the calls on the current line of `frame_id`. */
// Upstream command: debugStepInTargets; wire: debug_step_in_targets; typedError invocation.
pub fn (mut client Commands) debug_step_in_targets(session DebugSessionId, frame_id f64) !CallResult[[]StepInTarget] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frameId'] = encode_f64_1312(&frame_id)
	host_reply := client.host.invoke('debug_step_in_targets', wire_args)!
	return typed_error[[]StepInTarget](host_reply, decode_step_in_target_3160)
}

// /**  Step Over / Into Instruction: a step by one machine instruction. */
// Upstream command: debugStepInstruction; wire: debug_step_instruction; typedError invocation.
pub fn (mut client Commands) debug_step_instruction(session DebugSessionId, thread_id f64, kind StepKind) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	wire_args['kind'] = encode_step_kind_1155(&kind)
	host_reply := client.host.invoke('debug_step_instruction', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: debugStop; wire: debug_stop; typedError invocation.
pub fn (mut client Commands) debug_stop(session DebugSessionId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_stop', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The stream chains around `frame`'s line; `top`: it is the thread's top frame. */
// Upstream command: debugStreamChains; wire: debug_stream_chains; typedError invocation.
pub fn (mut client Commands) debug_stream_chains(session DebugSessionId, frame StackFrameDeserialize, top bool) !CallResult[[]StreamChainInfoSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['frame'] = encode_stack_frame_deserialize_1135(&frame)
	wire_args['top'] = encode_bool_1319(&top)
	host_reply := client.host.invoke('debug_stream_chains', wire_args)!
	return typed_error[[]StreamChainInfoSerialize](host_reply, decode_stream_chain_info_serialize_3161)
}

// /**
// 	 *  Traces chain `chain_index` of [`debug_stream_chains`], whose `range` the UI showed, while the
// 	 *  program runs it; cancelling `request` stops recording.
// 	 */
// Upstream command: debugStreamTrace; wire: debug_stream_trace; typedError invocation.
pub fn (mut client Commands) debug_stream_trace(session DebugSessionId, request RequestId, thread_id f64, frame StackFrameDeserialize, chain_index f64, range Range, on_progress Channel[TraceProgress]) !CallResult[StreamTraceResultSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['threadId'] = encode_f64_1312(&thread_id)
	wire_args['frame'] = encode_stack_frame_deserialize_1135(&frame)
	wire_args['chainIndex'] = encode_f64_1312(&chain_index)
	wire_args['range'] = encode_range_980(&range)
	wire_args['onProgress'] = encode_channel_trace_progress_3162(&on_progress)
	client.channels.register[TraceProgress](on_progress, decode_trace_progress_1229)
	host_reply := client.host.invoke('debug_stream_trace', wire_args)!
	return typed_error[StreamTraceResultSerialize](host_reply, decode_stream_trace_result_serialize_1162)
}

// /**  Ends the running trace's terminal operation; `None` when no trace runs. */
// Upstream command: debugStreamTraceAbort; wire: debug_stream_trace_abort; typedError invocation.
pub fn (mut client Commands) debug_stream_trace_abort(session DebugSessionId) !CallResult[NullableDebugStreamTraceAbortResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_stream_trace_abort', wire_args)!
	return typed_error[NullableDebugStreamTraceAbortResultValue](host_reply, decode_nullable_debug_stream_trace_abort_result_value_3172)
}

// Upstream command: debugThreads; wire: debug_threads; typedError invocation.
pub fn (mut client Commands) debug_threads(session DebugSessionId) !CallResult[[]ThreadInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	host_reply := client.host.invoke('debug_threads', wire_args)!
	return typed_error[[]ThreadInfo](host_reply, decode_thread_info_3173)
}

// Upstream command: debugUnityProcesses; wire: debug_unity_processes; typedError invocation.
pub fn (mut client Commands) debug_unity_processes() !CallResult[[]AttachableProcess] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('debug_unity_processes', wire_args)!
	return typed_error[[]AttachableProcess](host_reply, decode_attachable_process_3141)
}

// Upstream command: debugVariables; wire: debug_variables; typedError invocation.
pub fn (mut client Commands) debug_variables(session DebugSessionId, reference f64) !CallResult[[]VariableSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['session'] = encode_debug_session_id_376(&session)
	wire_args['reference'] = encode_f64_1312(&reference)
	host_reply := client.host.invoke('debug_variables', wire_args)!
	return typed_error[[]VariableSerialize](host_reply, decode_variable_serialize_3174)
}

// Upstream command: dependencyVersions; wire: dependency_versions; typedError invocation.
pub fn (mut client Commands) dependency_versions(doc DocId, offset NullableF64, request RequestId) !CallResult[[]DependencyVersions] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['offset'] = encode_nullable_f64_1326(&offset)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('dependency_versions', wire_args)!
	return typed_error[[]DependencyVersions](host_reply, decode_dependency_versions_3175)
}

// Upstream command: deployCompare; wire: deploy_compare; typedError invocation.
pub fn (mut client Commands) deploy_compare(path IpcPath, server NullableString, request RequestId) !CallResult[[]SyncEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['server'] = encode_nullable_string_1321(&server)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('deploy_compare', wire_args)!
	return typed_error[[]SyncEntry](host_reply, decode_sync_entry_3176)
}

// Upstream command: deployCoverage; wire: deploy_coverage; typedError invocation.
pub fn (mut client Commands) deploy_coverage(paths []IpcPath) !CallResult[[]DeploymentCoverage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	host_reply := client.host.invoke('deploy_coverage', wire_args)!
	return typed_error[[]DeploymentCoverage](host_reply, decode_deployment_coverage_3177)
}

// Upstream command: deployDeleteRemote; wire: deploy_delete_remote; typedError invocation.
pub fn (mut client Commands) deploy_delete_remote(paths []IpcPath, server NullableString) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	wire_args['server'] = encode_nullable_string_1321(&server)
	host_reply := client.host.invoke('deploy_delete_remote', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// Upstream command: deployDownload; wire: deploy_download; typedError invocation.
pub fn (mut client Commands) deploy_download(paths []IpcPath, server NullableString, request RequestId) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	wire_args['server'] = encode_nullable_string_1321(&server)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('deploy_download', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// Upstream command: deployInfo; wire: deploy_info; typedError invocation.
pub fn (mut client Commands) deploy_info(path IpcPath, server NullableString) !CallResult[NullableDeployInfoResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['server'] = encode_nullable_string_1321(&server)
	host_reply := client.host.invoke('deploy_info', wire_args)!
	return typed_error[NullableDeployInfoResultValue](host_reply, decode_nullable_deploy_info_result_value_3179)
}

// Upstream command: deployServerRoot; wire: deploy_server_root; typedError invocation.
pub fn (mut client Commands) deploy_server_root(server string) !CallResult[DeploymentRoot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['server'] = encode_string_1313(&server)
	host_reply := client.host.invoke('deploy_server_root', wire_args)!
	return typed_error[DeploymentRoot](host_reply, decode_deployment_root_401)
}

// Upstream command: deploySync; wire: deploy_sync; typedError invocation.
pub fn (mut client Commands) deploy_sync(steps []SyncStep, server NullableString, request RequestId) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['steps'] = encode_sync_step_3180(&steps)
	wire_args['server'] = encode_nullable_string_1321(&server)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('deploy_sync', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// Upstream command: deployTestConnection; wire: deploy_test_connection; typedError invocation.
pub fn (mut client Commands) deploy_test_connection(connection FsConnection, path string, password NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['password'] = encode_nullable_string_1321(&password)
	host_reply := client.host.invoke('deploy_test_connection', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: deployUpload; wire: deploy_upload; typedError invocation.
pub fn (mut client Commands) deploy_upload(paths []IpcPath, server NullableString, request RequestId) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	wire_args['server'] = encode_nullable_string_1321(&server)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('deploy_upload', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// /**
// 	 *  Show Diff in External Tool: starts the tool set in the global settings (never a
// 	 *  project's, which a cloned repository could carry) on the two sides, on this machine
// 	 *  (a remote window passes the sides as text).
// 	 */
// Upstream command: diffExternalTool; wire: diff_external_tool; typedError invocation.
pub fn (mut client Commands) diff_external_tool(left ExternalDiffSide, right ExternalDiffSide, title string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['left'] = encode_external_diff_side_489(&left)
	wire_args['right'] = encode_external_diff_side_489(&right)
	wire_args['title'] = encode_string_1313(&title)
	host_reply := client.host.invoke('diff_external_tool', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  An automatic save: `false` (nothing written) when the file changed on disk after the
// 	 *  buffer was edited, which only an explicit save overwrites.
// 	 */
// Upstream command: docAutosave; wire: doc_autosave; typedError invocation.
pub fn (mut client Commands) doc_autosave(doc DocId) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_autosave', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: docClose; wire: doc_close; typedError invocation.
pub fn (mut client Commands) doc_close(doc DocId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_close', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Copies the current buffer, including unsaved edits, without changing the source; false for the source itself. */
// Upstream command: docCopyAs; wire: doc_copy_as; typedError invocation.
pub fn (mut client Commands) doc_copy_as(doc DocId, path string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('doc_copy_as', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Applies a CodeMirror change set; returns the new version. Rejects with
// 	 *  `outOfSync` when `base_version` is stale; the UI then calls `doc_snapshot`.
// 	 */
// Upstream command: docEdit; wire: doc_edit; typedError invocation.
pub fn (mut client Commands) doc_edit(doc DocId, base_version f64, changes ChangeSet) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['baseVersion'] = encode_f64_1312(&base_version)
	wire_args['changes'] = encode_change_set_191(&changes)
	host_reply := client.host.invoke('doc_edit', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**
// 	 *  Structure view of a Flutter file: its declarations with the widgets they build. `None`
// 	 *  when the Dart server published no widgets for it; `doc_outline` then applies.
// 	 */
// Upstream command: docFlutterOutline; wire: doc_flutter_outline; typedError invocation.
pub fn (mut client Commands) doc_flutter_outline(doc DocId) !CallResult[NullableArrayOutlineItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_flutter_outline', wire_args)!
	return typed_error[NullableArrayOutlineItem](host_reply, decode_nullable_array_outline_item_3181)
}

// Upstream command: docFolding; wire: doc_folding; typedError invocation.
pub fn (mut client Commands) doc_folding(doc DocId) !CallResult[[]FoldRange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_folding', wire_args)!
	return typed_error[[]FoldRange](host_reply, decode_fold_range_3182)
}

// /**
// 	 *  Tree-sitter highlighting for languages the UI has no CodeMirror mode for;
// 	 *  empty when the grammar has no highlights query or the document is large.
// 	 */
// Upstream command: docHighlights; wire: doc_highlights; typedError invocation.
pub fn (mut client Commands) doc_highlights(doc DocId) !CallResult[SyntaxHighlights] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_highlights', wire_args)!
	return typed_error[SyntaxHighlights](host_reply, decode_syntax_highlights_1186)
}

// /**
// 	 *  The language and CodeMirror mode `path` is shown with in an editor, without opening
// 	 *  it: previews of closed files and diffs. `first_line` is the shown text's (a revision's)
// 	 *  for hashbang detection; without it the file's on disk counts.
// 	 */
// Upstream command: docLanguage; wire: doc_language; typedError invocation.
pub fn (mut client Commands) doc_language(path string, first_line NullableString) !CallResult[DocumentLanguage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['firstLine'] = encode_nullable_string_1321(&first_line)
	host_reply := client.host.invoke('doc_language', wire_args)!
	return typed_error[DocumentLanguage](host_reply, decode_document_language_451)
}

// /**
// 	 *  Opens a document. Async: reading and decoding a large file must not block
// 	 *  the main thread (synchronous commands run on it).
// 	 */
// Upstream command: docOpen; wire: doc_open; typedError invocation.
pub fn (mut client Commands) doc_open(path string) !CallResult[DocumentInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('doc_open', wire_args)!
	return typed_error[DocumentInfo](host_reply, decode_document_info_450)
}

// /**
// 	 *  Opens an editable untitled buffer (a new-file tab); it reaches the disk
// 	 *  through `doc_save_as`, which turns it into a regular file document.
// 	 */
// Upstream command: docOpenUntitled; wire: doc_open_untitled; typedError invocation.
pub fn (mut client Commands) doc_open_untitled(name NullableString) !CallResult[DocumentInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_nullable_string_1321(&name)
	host_reply := client.host.invoke('doc_open_untitled', wire_args)!
	return typed_error[DocumentInfo](host_reply, decode_document_info_450)
}

// /**
// 	 *  Opens a read-only virtual document (see `lsp_virtual_document`) as an
// 	 *  editor buffer, so syntax features and language-server requests work in it.
// 	 */
// Upstream command: docOpenVirtual; wire: doc_open_virtual; typedError invocation.
pub fn (mut client Commands) doc_open_virtual(uri string) !CallResult[DocumentInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['uri'] = encode_string_1313(&uri)
	host_reply := client.host.invoke('doc_open_virtual', wire_args)!
	return typed_error[DocumentInfo](host_reply, decode_document_info_450)
}

// /**
// 	 *  Structure view: LSP document symbols when available (with tree-sitter
// 	 *  visibility and type-alias kinds), tree-sitter otherwise.
// 	 *  Normal files reuse the per-document tree cache. Large Markdown files use
// 	 *  the syntax parser's size limit for heading outlines.
// 	 */
// Upstream command: docOutline; wire: doc_outline; typedError invocation.
pub fn (mut client Commands) doc_outline(doc DocId) !CallResult[[]OutlineItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_outline', wire_args)!
	return typed_error[[]OutlineItem](host_reply, decode_outline_item_2448)
}

// /**  Python class facts for the inheritance inspections: tree-sitter, no language server. */
// Upstream command: docPythonFacts; wire: doc_python_facts; typedError invocation.
pub fn (mut client Commands) doc_python_facts(doc DocId) !CallResult[PythonFacts] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_python_facts', wire_args)!
	return typed_error[PythonFacts](host_reply, decode_python_facts_970)
}

// /**
// 	 *  Rearrange Code: the edits that put the document's class members in arrangement order (Python
// 	 *  for now); none when they already are or the language has no arrangement.
// 	 */
// Upstream command: docRearrange; wire: doc_rearrange; typedError invocation.
pub fn (mut client Commands) doc_rearrange(doc DocId) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_rearrange', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// /**  Load Changes from Disk: discards the buffer's unsaved changes and reads its file again. */
// Upstream command: docReloadFromDisk; wire: doc_reload_from_disk; typedError invocation.
pub fn (mut client Commands) doc_reload_from_disk(doc DocId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_reload_from_disk', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Keeps the encoding the user chose for a project file in the project's File Encodings
// 	 *  mappings, so the file opens in it again. A converted document is kept once it is saved:
// 	 *  until then its file is still in the old encoding. Nothing is kept for a document without
// 	 *  a file in the project.
// 	 */
// Upstream command: docRememberEncoding; wire: doc_remember_encoding; typedError invocation.
pub fn (mut client Commands) doc_remember_encoding(doc DocId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_remember_encoding', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: docSave; wire: doc_save; typedError invocation.
pub fn (mut client Commands) doc_save(doc DocId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_save', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: docSaveAll; wire: doc_save_all; typedError invocation.
pub fn (mut client Commands) doc_save_all() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('doc_save_all', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Save As for an untitled buffer: writes it to `path` and re-keys the buffer
// 	 *  (undo history and version are kept; the language is re-detected).
// 	 */
// Upstream command: docSaveAs; wire: doc_save_as; typedError invocation.
pub fn (mut client Commands) doc_save_as(doc DocId, path string) !CallResult[DocumentInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('doc_save_as', wire_args)!
	return typed_error[DocumentInfo](host_reply, decode_document_info_450)
}

// /**
// 	 *  Extend Selection (⌥↑): syntax ranges around `offset`, innermost first.
// 	 *  Large documents fall back to word / line / document ranges.
// 	 */
// Upstream command: docSelectionRanges; wire: doc_selection_ranges; typedError invocation.
pub fn (mut client Commands) doc_selection_ranges(doc DocId, offset f64) !CallResult[[]Range] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['offset'] = encode_f64_1312(&offset)
	host_reply := client.host.invoke('doc_selection_ranges', wire_args)!
	return typed_error[[]Range](host_reply, decode_range_2104)
}

// Upstream command: docSetBom; wire: doc_set_bom; typedError invocation.
pub fn (mut client Commands) doc_set_bom(doc DocId, has_bom bool) !CallResult[DocumentEncoding] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['hasBom'] = encode_bool_1319(&has_bom)
	host_reply := client.host.invoke('doc_set_bom', wire_args)!
	return typed_error[DocumentEncoding](host_reply, decode_document_encoding_449)
}

// /**  "Reload with Encoding" (`reload`) or "Convert to Encoding"; returns the new encoding and BOM state. */
// Upstream command: docSetEncoding; wire: doc_set_encoding; typedError invocation.
pub fn (mut client Commands) doc_set_encoding(doc DocId, encoding string, reload bool) !CallResult[DocumentEncoding] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['encoding'] = encode_string_1313(&encoding)
	wire_args['reload'] = encode_bool_1319(&reload)
	host_reply := client.host.invoke('doc_set_encoding', wire_args)!
	return typed_error[DocumentEncoding](host_reply, decode_document_encoding_449)
}

// Upstream command: docSetLineEnding; wire: doc_set_line_ending; typedError invocation.
pub fn (mut client Commands) doc_set_line_ending(doc DocId, line_ending LineEnding) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['lineEnding'] = encode_line_ending_741(&line_ending)
	host_reply := client.host.invoke('doc_set_line_ending', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: docSnapshot; wire: doc_snapshot; typedError invocation.
pub fn (mut client Commands) doc_snapshot(doc DocId) !CallResult[DocumentInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('doc_snapshot', wire_args)!
	return typed_error[DocumentInfo](host_reply, decode_document_info_450)
}

// Upstream command: docSyncFromDisk; wire: doc_sync_from_disk; typedError invocation.
pub fn (mut client Commands) doc_sync_from_disk() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('doc_sync_from_disk', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  `docker compose` start / stop / restart / down of a project found through labels. */
// Upstream command: dockerComposeOp; wire: docker_compose_op; typedError invocation.
pub fn (mut client Commands) docker_compose_op(request RequestId, endpoint DockerEndpoint, project string, files []string, working_dir NullableString, op ComposeOp, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['project'] = encode_string_1313(&project)
	wire_args['files'] = encode_string_1323(&files)
	wire_args['workingDir'] = encode_nullable_string_1321(&working_dir)
	wire_args['op'] = encode_compose_op_254(&op)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('docker_compose_op', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dockerContainerOp; wire: docker_container_op; typedError invocation.
pub fn (mut client Commands) docker_container_op(endpoint DockerEndpoint, ids []string, op ContainerOp) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['ids'] = encode_string_1323(&ids)
	wire_args['op'] = encode_container_op_261(&op)
	host_reply := client.host.invoke('docker_container_op', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  One-shot resource usage snapshot of a running container (`docker stats --no-stream`). */
// Upstream command: dockerContainerStats; wire: docker_container_stats; typedError invocation.
pub fn (mut client Commands) docker_container_stats(endpoint DockerEndpoint, id string) !CallResult[DockerContainerStats] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('docker_container_stats', wire_args)!
	return typed_error[DockerContainerStats](host_reply, decode_docker_container_stats_434)
}

// /**  Processes running inside a container (`docker top`). */
// Upstream command: dockerContainerTop; wire: docker_container_top; typedError invocation.
pub fn (mut client Commands) docker_container_top(endpoint DockerEndpoint, id string) !CallResult[DockerProcessList] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('docker_container_top', wire_args)!
	return typed_error[DockerProcessList](host_reply, decode_docker_process_list_442)
}

// /**
// 	 *  Closes the connection's SSH tunnel and, when nothing else uses it, its SSH connection
// 	 *  (Services › Disconnect); other endpoints keep nothing open.
// 	 */
// Upstream command: dockerDisconnect; wire: docker_disconnect; typedError invocation.
pub fn (mut client Commands) docker_disconnect(endpoint DockerEndpoint) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	host_reply := client.host.invoke('docker_disconnect', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Follows `docker events` until the daemon goes away or the request is cancelled. */
// Upstream command: dockerEvents; wire: docker_events; typedError invocation.
pub fn (mut client Commands) docker_events(request RequestId, endpoint DockerEndpoint, on_event Channel[DockerEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['onEvent'] = encode_channel_docker_event_3184(&on_event)
	client.channels.register[DockerEvent](on_event, decode_docker_event_436)
	host_reply := client.host.invoke('docker_events', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Layers of an image (`docker image history`). */
// Upstream command: dockerImageHistory; wire: docker_image_history; typedError invocation.
pub fn (mut client Commands) docker_image_history(endpoint DockerEndpoint, id string) !CallResult[[]DockerImageLayer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('docker_image_history', wire_args)!
	return typed_error[[]DockerImageLayer](host_reply, decode_docker_image_layer_3185)
}

// /**  Pretty-printed `docker inspect` JSON. */
// Upstream command: dockerInspect; wire: docker_inspect; typedError invocation.
pub fn (mut client Commands) docker_inspect(endpoint DockerEndpoint, object DockerObject, id string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['object'] = encode_docker_object_441(&object)
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('docker_inspect', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Streams a container's log lines, in batches, until it stops or the request is cancelled. */
// Upstream command: dockerLogs; wire: docker_logs; typedError invocation.
pub fn (mut client Commands) docker_logs(request RequestId, endpoint DockerEndpoint, id string, tail f64, follow bool, timestamps bool, on_lines Channel[[]DockerLogLine]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['id'] = encode_string_1313(&id)
	wire_args['tail'] = encode_f64_1312(&tail)
	wire_args['follow'] = encode_bool_1319(&follow)
	wire_args['timestamps'] = encode_bool_1319(&timestamps)
	wire_args['onLines'] = encode_channel_docker_log_line_3187(&on_lines)
	client.channels.register[[]DockerLogLine](on_lines, decode_docker_log_line_3186)
	host_reply := client.host.invoke('docker_logs', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: dockerPrune; wire: docker_prune; typedError invocation.
pub fn (mut client Commands) docker_prune(request RequestId, endpoint DockerEndpoint, target PruneTarget, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['target'] = encode_prune_target_948(&target)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('docker_prune', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  `docker pull`, logging in first when a saved registry with a password serves the image. */
// Upstream command: dockerPull; wire: docker_pull; typedError invocation.
pub fn (mut client Commands) docker_pull(request RequestId, endpoint DockerEndpoint, reference string, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['reference'] = encode_string_1313(&reference)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('docker_pull', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Test login to `registry` (`password`, else the saved one) through `endpoint`'s daemon. */
// Upstream command: dockerRegistryLogin; wire: docker_registry_login; typedError invocation.
pub fn (mut client Commands) docker_registry_login(endpoint DockerEndpoint, registry DockerRegistry, password NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['registry'] = encode_docker_registry_443(&registry)
	wire_args['password'] = encode_nullable_string_1321(&password)
	host_reply := client.host.invoke('docker_registry_login', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: dockerRemove; wire: docker_remove; typedError invocation.
pub fn (mut client Commands) docker_remove(endpoint DockerEndpoint, object DockerObject, ids []string, force bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	wire_args['object'] = encode_docker_object_441(&object)
	wire_args['ids'] = encode_string_1323(&ids)
	wire_args['force'] = encode_bool_1319(&force)
	host_reply := client.host.invoke('docker_remove', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Environment for a Docker run configuration's command line: selects `endpoint`'s
// 	 *  daemon and puts the docker executable on `PATH`.
// 	 */
// Upstream command: dockerRunEnv; wire: docker_run_env; typedError invocation.
pub fn (mut client Commands) docker_run_env(endpoint DockerEndpoint) !CallResult[map[string]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	host_reply := client.host.invoke('docker_run_env', wire_args)!
	return typed_error[map[string]string](host_reply, decode_map_string_string_1422)
}

// Upstream command: dockerSaveSettings; wire: docker_save_settings; typedError invocation.
pub fn (mut client Commands) docker_save_settings(settings DockerSettings) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['settings'] = encode_docker_settings_444(&settings)
	host_reply := client.host.invoke('docker_save_settings', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Saves (`None`: forgets) a registry's password. */
// Upstream command: dockerSetRegistryPassword; wire: docker_set_registry_password; typedError invocation.
pub fn (mut client Commands) docker_set_registry_password(id string, password NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['password'] = encode_nullable_string_1321(&password)
	host_reply := client.host.invoke('docker_set_registry_password', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Docker connections and registries of the project host. */
// Upstream command: dockerSettings; wire: docker_settings; typedError invocation.
pub fn (mut client Commands) docker_settings() !CallResult[DockerSettings] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('docker_settings', wire_args)!
	return typed_error[DockerSettings](host_reply, decode_docker_settings_444)
}

// /**  Availability plus containers, images, volumes and networks. */
// Upstream command: dockerSnapshot; wire: docker_snapshot; typedError invocation.
pub fn (mut client Commands) docker_snapshot(endpoint DockerEndpoint) !CallResult[DockerSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	host_reply := client.host.invoke('docker_snapshot', wire_args)!
	return typed_error[DockerSnapshot](host_reply, decode_docker_snapshot_445)
}

// /**  Disk usage per volume name (`docker system df -v`). */
// Upstream command: dockerVolumeSizes; wire: docker_volume_sizes; typedError invocation.
pub fn (mut client Commands) docker_volume_sizes(endpoint DockerEndpoint) !CallResult[map[string]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['endpoint'] = encode_docker_endpoint_435(&endpoint)
	host_reply := client.host.invoke('docker_volume_sizes', wire_args)!
	return typed_error[map[string]string](host_reply, decode_map_string_string_1422)
}

// /**
// 	 *  "Clear caches": drops syntax trees and EditorConfig files of the window's
// 	 *  project, shrinks the in-memory index and compacts its on-disk cache.
// 	 *  Ends a process OpenIDEA started (a row of the memory breakdown) and its
// 	 *  children; its owner (language server, run, terminal) sees it exit. Returns
// 	 *  false for a process that isn't ours.
// 	 */
// Upstream command: endProcess; wire: end_process; typedError invocation.
pub fn (mut client Commands) end_process(pid f64) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pid'] = encode_f64_1312(&pid)
	host_reply := client.host.invoke('end_process', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Reload Environment: new child processes get the login shell's current environment
// 	 *  (and the project's `remoteEnv` on a remote host); running ones keep theirs.
// 	 */
// Upstream command: envReload; wire: env_reload; typedError invocation.
pub fn (mut client Commands) env_reload() !CallResult[EnvReloaded] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('env_reload', wire_args)!
	return typed_error[EnvReloaded](host_reply, decode_env_reloaded_476)
}

// /**
// 	 *  True when the plugin's dialogs can't be shown here: Linux with no portal service on the session
// 	 *  bus (running or activatable) and no `zenity`.
// 	 */
// Upstream command: fileDialogNeedsGtk; wire: file_dialog_needs_gtk; direct invocation.
pub fn (mut client Commands) file_dialog_needs_gtk() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('file_dialog_needs_gtk', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**  Folders holding indexed files, for `@` references. */
// Upstream command: findDirs; wire: find_dirs; typedError invocation.
pub fn (mut client Commands) find_dirs(query string, limit f64) !CallResult[[]FileMatch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_string_1313(&query)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('find_dirs', wire_args)!
	return typed_error[[]FileMatch](host_reply, decode_file_match_3188)
}

// Upstream command: findFiles; wire: find_files; typedError invocation.
pub fn (mut client Commands) find_files(query string, limit f64) !CallResult[[]FileMatch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_string_1313(&query)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('find_files', wire_args)!
	return typed_error[[]FileMatch](host_reply, decode_file_match_3188)
}

// Upstream command: findFilesNamed; wire: find_files_named; typedError invocation.
pub fn (mut client Commands) find_files_named(name string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('find_files_named', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: findSymbols; wire: find_symbols; typedError invocation.
pub fn (mut client Commands) find_symbols(query string, filter SymbolFilter, limit f64) !CallResult[[]SymbolMatch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_string_1313(&query)
	wire_args['filter'] = encode_symbol_filter_1173(&filter)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('find_symbols', wire_args)!
	return typed_error[[]SymbolMatch](host_reply, decode_symbol_match_3189)
}

// /**  Index symbols named exactly one of `names` inside `within` (an agent task's folder). */
// Upstream command: findSymbolsNamed; wire: find_symbols_named; typedError invocation.
pub fn (mut client Commands) find_symbols_named(names []string, within IpcPath) !CallResult[[]SymbolMatch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['names'] = encode_string_1323(&names)
	wire_args['within'] = encode_ipc_path_680(&within)
	host_reply := client.host.invoke('find_symbols_named', wire_args)!
	return typed_error[[]SymbolMatch](host_reply, decode_symbol_match_3189)
}

// /**  Replaces the project's `flutter daemon`, after a failure or an SDK change. */
// Upstream command: flutterDaemonRestart; wire: flutter_daemon_restart; typedError invocation.
pub fn (mut client Commands) flutter_daemon_restart() !CallResult[FlutterDeviceList] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('flutter_daemon_restart', wire_args)!
	return typed_error[FlutterDeviceList](host_reply, decode_flutter_device_list_528)
}

// /**
// 	 *  The project's Flutter devices, starting its `flutter daemon` on first use. Changes arrive as
// 	 *  `IdeEvent::FlutterDevices`.
// 	 */
// Upstream command: flutterDevices; wire: flutter_devices; typedError invocation.
pub fn (mut client Commands) flutter_devices() !CallResult[FlutterDeviceList] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('flutter_devices', wire_args)!
	return typed_error[FlutterDeviceList](host_reply, decode_flutter_device_list_528)
}

// /**  Looks at adb again, for Android devices Flutter doesn't report (awaiting authorization, offline). */
// Upstream command: flutterDevicesRefresh; wire: flutter_devices_refresh; typedError invocation.
pub fn (mut client Commands) flutter_devices_refresh() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('flutter_devices_refresh', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  The address of the project's DevTools server, started on first use. A server that failed or
// 	 *  exited is only started again by the next request.
// 	 */
// Upstream command: flutterDevtoolsUrl; wire: flutter_devtools_url; typedError invocation.
pub fn (mut client Commands) flutter_devtools_url() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('flutter_devtools_url', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Starts an emulator from [`FlutterDeviceList::emulators`]. Returns once the launch is under way: the device follows as `IdeEvent::FlutterDevices`. */
// Upstream command: flutterEmulatorLaunch; wire: flutter_emulator_launch; typedError invocation.
pub fn (mut client Commands) flutter_emulator_launch(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('flutter_emulator_launch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  The address of the project's Widget Preview page, its server started on first use with the
// 	 *  project's DevTools for its inspector. A server that failed or exited is only started again by
// 	 *  the next request.
// 	 */
// Upstream command: flutterWidgetPreviewUrl; wire: flutter_widget_preview_url; typedError invocation.
pub fn (mut client Commands) flutter_widget_preview_url() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('flutter_widget_preview_url', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: fsCompareDirectories; wire: fs_compare_directories; typedError invocation.
pub fn (mut client Commands) fs_compare_directories(left string, right string, mode DirectoryCompareMode, request RequestId, on_progress Channel[DirectoryCompareProgress]) !CallResult[[]DirectoryCompareEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['left'] = encode_string_1313(&left)
	wire_args['right'] = encode_string_1313(&right)
	wire_args['mode'] = encode_directory_compare_mode_417(&mode)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_directory_compare_progress_3191(&on_progress)
	client.channels.register[DirectoryCompareProgress](on_progress, decode_directory_compare_progress_418)
	host_reply := client.host.invoke('fs_compare_directories', wire_args)!
	return typed_error[[]DirectoryCompareEntry](host_reply, decode_directory_compare_entry_3190)
}

// Upstream command: fsCopy; wire: fs_copy; typedError invocation.
pub fn (mut client Commands) fs_copy(from string, to string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	host_reply := client.host.invoke('fs_copy', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: fsCopyMerge; wire: fs_copy_merge; typedError invocation.
pub fn (mut client Commands) fs_copy_merge(source_root string, destination_root string, path string, overwrite bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['sourceRoot'] = encode_string_1313(&source_root)
	wire_args['destinationRoot'] = encode_string_1313(&destination_root)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['overwrite'] = encode_bool_1319(&overwrite)
	host_reply := client.host.invoke('fs_copy_merge', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: fsCreateDir; wire: fs_create_dir; typedError invocation.
pub fn (mut client Commands) fs_create_dir(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_create_dir', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Creates an empty file; inside a project, honours the EditorConfig
// 	 *  `charset` (writes the BOM for `utf-8-bom` / UTF-16).
// 	 */
// Upstream command: fsCreateFile; wire: fs_create_file; typedError invocation.
pub fn (mut client Commands) fs_create_file(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_create_file', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: fsCreateFileBytes; wire: fs_create_file_bytes; typedError invocation.
pub fn (mut client Commands) fs_create_file_bytes(path string, data IpcBytes) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['data'] = encode_ipc_bytes_679(&data)
	host_reply := client.host.invoke('fs_create_file_bytes', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Moving to the trash can take a while (large trees): kept off the main thread. */
// Upstream command: fsDelete; wire: fs_delete; typedError invocation.
pub fn (mut client Commands) fs_delete(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_delete', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Moves an item to the Trash and returns the snapshot for Project View Undo. */
// Upstream command: fsDeleteWithUndo; wire: fs_delete_with_undo; typedError invocation.
pub fn (mut client Commands) fs_delete_with_undo(path string) !CallResult[DeletionUndo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_delete_with_undo', wire_args)!
	return typed_error[DeletionUndo](host_reply, decode_deletion_undo_387)
}

// Upstream command: fsEntryKind; wire: fs_entry_kind; typedError invocation.
pub fn (mut client Commands) fs_entry_kind(path string) !CallResult[EntryKind] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_entry_kind', wire_args)!
	return typed_error[EntryKind](host_reply, decode_entry_kind_475)
}

// /**
// 	 *  Opens a project file with its default application (Office, PDF readers). The checks run here,
// 	 *  in the backend, instead of widening the webview's opener permissions: the window must be a
// 	 *  trusted local project and the file must lie inside it.
// 	 */
// Upstream command: fsOpenWithSystem; wire: fs_open_with_system; typedError invocation.
pub fn (mut client Commands) fs_open_with_system(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_open_with_system', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Size and text/binary classification, from the file's head only. */
// Upstream command: fsProbe; wire: fs_probe; typedError invocation.
pub fn (mut client Commands) fs_probe(path string) !CallResult[FileProbe] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_probe', wire_args)!
	return typed_error[FileProbe](host_reply, decode_file_probe_517)
}

// Upstream command: fsReadDir; wire: fs_read_dir; typedError invocation.
pub fn (mut client Commands) fs_read_dir(path string) !CallResult[[]FileEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_read_dir', wire_args)!
	return typed_error[[]FileEntry](host_reply, decode_file_entry_3192)
}

// /**  An image file as a `data:` URL. */
// Upstream command: fsReadImage; wire: fs_read_image; typedError invocation.
pub fn (mut client Commands) fs_read_image(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_read_image', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Up to `len` bytes from `offset` (capped per call), base64-encoded. */
// Upstream command: fsReadRange; wire: fs_read_range; typedError invocation.
pub fn (mut client Commands) fs_read_range(path string, offset f64, len f64) !CallResult[ByteRange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['len'] = encode_f64_1312(&len)
	host_reply := client.host.invoke('fs_read_range', wire_args)!
	return typed_error[ByteRange](host_reply, decode_byte_range_179)
}

// /**
// 	 *  Reads a text file without opening it as a document (previews, quick
// 	 *  definition). Prefers the unsaved buffer when the file is open.
// 	 */
// Upstream command: fsReadText; wire: fs_read_text; typedError invocation.
pub fn (mut client Commands) fs_read_text(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('fs_read_text', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: fsRename; wire: fs_rename; typedError invocation.
pub fn (mut client Commands) fs_rename(from string, to string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	host_reply := client.host.invoke('fs_rename', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The existing file or directory a path written in `from` names (`href`, `url()`, a string literal). */
// Upstream command: fsResolveReference; wire: fs_resolve_reference; typedError invocation.
pub fn (mut client Commands) fs_resolve_reference(from IpcPath, value string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['from'] = encode_ipc_path_680(&from)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('fs_resolve_reference', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**
// 	 *  The scratch files' folder of this host (`<data dir>/scratches`), created. A remote window
// 	 *  keeps its scratches on the server, where its file commands run.
// 	 */
// Upstream command: fsScratchesDir; wire: fs_scratches_dir; typedError invocation.
pub fn (mut client Commands) fs_scratches_dir() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('fs_scratches_dir', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Toggle Read-only Attribute: sets the writable bit (and the open document's
// 	 *  state). Returns whether the file is read-only now.
// 	 */
// Upstream command: fsSetWritable; wire: fs_set_writable; typedError invocation.
pub fn (mut client Commands) fs_set_writable(path string, writable bool) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['writable'] = encode_bool_1319(&writable)
	host_reply := client.host.invoke('fs_set_writable', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Runs Compare Directories' synchronisation operations in order. A failed operation is
// 	 *  reported and the rest still run; cancellation stops before the next one.
// 	 */
// Upstream command: fsSynchronizeDirectories; wire: fs_synchronize_directories; typedError invocation.
pub fn (mut client Commands) fs_synchronize_directories(left string, right string, operations []DirectorySyncOperation, request RequestId, on_progress Channel[DirectorySyncProgress]) !CallResult[[]DirectorySyncFailure] {
	mut wire_args := map[string]json2.Any{}
	wire_args['left'] = encode_string_1313(&left)
	wire_args['right'] = encode_string_1313(&right)
	wire_args['operations'] = encode_directory_sync_operation_3194(&operations)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_directory_sync_progress_3195(&on_progress)
	client.channels.register[DirectorySyncProgress](on_progress, decode_directory_sync_progress_426)
	host_reply := client.host.invoke('fs_synchronize_directories', wire_args)!
	return typed_error[[]DirectorySyncFailure](host_reply, decode_directory_sync_failure_3193)
}

// Upstream command: fsUndoDelete; wire: fs_undo_delete; typedError invocation.
pub fn (mut client Commands) fs_undo_delete(undo DeletionUndo) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['undo'] = encode_deletion_undo_387(&undo)
	host_reply := client.host.invoke('fs_undo_delete', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  The repositories of the account gh is signed in to ("Get from Version Control" › GitHub); needs no project. */
// Upstream command: ghAccountRepos; wire: gh_account_repos; typedError invocation.
pub fn (mut client Commands) gh_account_repos() !CallResult[GhAccountRepos] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('gh_account_repos', wire_args)!
	return typed_error[GhAccountRepos](host_reply, decode_gh_account_repos_550)
}

// /**  A GitHub GraphQL / REST call through `gh api`; returns the response body. */
// Upstream command: ghApi; wire: gh_api; typedError invocation.
pub fn (mut client Commands) gh_api(repo NullableString, request GhApiRequest) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_gh_api_request_551(&request)
	host_reply := client.host.invoke('gh_api', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: ghAvailability; wire: gh_availability; typedError invocation.
pub fn (mut client Commands) gh_availability(repo NullableString) !CallResult[GhAvailability] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('gh_availability', wire_args)!
	return typed_error[GhAvailability](host_reply, decode_gh_availability_553)
}

// Upstream command: ghPrCheckout; wire: gh_pr_checkout; typedError invocation.
pub fn (mut client Commands) gh_pr_checkout(repo NullableString, request RequestId, number f64, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['number'] = encode_f64_1312(&number)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('gh_pr_checkout', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: ghPrComment; wire: gh_pr_comment; typedError invocation.
pub fn (mut client Commands) gh_pr_comment(repo NullableString, number f64, body string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['number'] = encode_f64_1312(&number)
	wire_args['body'] = encode_string_1313(&body)
	host_reply := client.host.invoke('gh_pr_comment', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Creates a pull request from the current branch (pushing it first when asked); returns its URL. */
// Upstream command: ghPrCreate; wire: gh_pr_create; typedError invocation.
pub fn (mut client Commands) gh_pr_create(repo NullableString, request RequestId, pr CreatePullRequest, on_output Channel[string]) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['pr'] = encode_create_pull_request_277(&pr)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('gh_pr_create', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: ghPrList; wire: gh_pr_list; typedError invocation.
pub fn (mut client Commands) gh_pr_list(repo NullableString, query PrListQuery) !CallResult[[]PullRequestSummary] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['query'] = encode_pr_list_query_910(&query)
	host_reply := client.host.invoke('gh_pr_list', wire_args)!
	return typed_error[[]PullRequestSummary](host_reply, decode_pull_request_summary_3196)
}

// /**  Fetches what is missing to diff a pull request locally; returns the revisions to compare. */
// Upstream command: ghPrPrepareDiff; wire: gh_pr_prepare_diff; typedError invocation.
pub fn (mut client Commands) gh_pr_prepare_diff(repo NullableString, request RequestId, number f64, head_oid string, base_oid string, base_ref string, name_with_owner string, on_output Channel[string]) !CallResult[PrDiffRevisions] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['number'] = encode_f64_1312(&number)
	wire_args['headOid'] = encode_string_1313(&head_oid)
	wire_args['baseOid'] = encode_string_1313(&base_oid)
	wire_args['baseRef'] = encode_string_1313(&base_ref)
	wire_args['nameWithOwner'] = encode_string_1313(&name_with_owner)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('gh_pr_prepare_diff', wire_args)!
	return typed_error[PrDiffRevisions](host_reply, decode_pr_diff_revisions_907)
}

// Upstream command: ghPrReview; wire: gh_pr_review; typedError invocation.
pub fn (mut client Commands) gh_pr_review(repo NullableString, number f64, event ReviewEvent, body string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['number'] = encode_f64_1312(&number)
	wire_args['event'] = encode_review_event_1042(&event)
	wire_args['body'] = encode_string_1313(&body)
	host_reply := client.host.invoke('gh_pr_review', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: ghPrReviewComments; wire: gh_pr_review_comments; typedError invocation.
pub fn (mut client Commands) gh_pr_review_comments(repo NullableString, number f64) !CallResult[[]PrReviewComment] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['number'] = encode_f64_1312(&number)
	host_reply := client.host.invoke('gh_pr_review_comments', wire_args)!
	return typed_error[[]PrReviewComment](host_reply, decode_pr_review_comment_3197)
}

// Upstream command: ghPrView; wire: gh_pr_view; typedError invocation.
pub fn (mut client Commands) gh_pr_view(repo NullableString, number f64) !CallResult[PullRequestDetails] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['number'] = encode_f64_1312(&number)
	host_reply := client.host.invoke('gh_pr_view', wire_args)!
	return typed_error[PullRequestDetails](host_reply, decode_pull_request_details_949)
}

// /**  Reads the GitHub CLI (`gh`) keyring accounts and which account applies to `window`'s project. */
// Upstream command: ghProjectAccountStatus; wire: gh_project_account_status; typedError invocation.
pub fn (mut client Commands) gh_project_account_status() !CallResult[GhProjectAccountStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('gh_project_account_status', wire_args)!
	return typed_error[GhProjectAccountStatus](host_reply, decode_gh_project_account_status_554)
}

// /**
// 	 *  Sets `vcs.github.account` for `window`'s project (or globally when no project is open),
// 	 *  updates the project's `GH_TOKEN` environment immediately, and returns the updated status.
// 	 */
// Upstream command: ghSetProjectAccount; wire: gh_set_project_account; typedError invocation.
pub fn (mut client Commands) gh_set_project_account(account string) !CallResult[GhProjectAccountStatus] {
	mut wire_args := map[string]json2.Any{}
	wire_args['account'] = encode_string_1313(&account)
	host_reply := client.host.invoke('gh_set_project_account', wire_args)!
	return typed_error[GhProjectAccountStatus](host_reply, decode_gh_project_account_status_554)
}

// /**  Forgets the credential of `key` (a `git_credentials` entry). */
// Upstream command: gitCredentialForget; wire: git_credential_forget; direct invocation.
pub fn (mut client Commands) git_credential_forget(key string) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['key'] = encode_string_1313(&key)
	host_reply := client.host.invoke('git_credential_forget', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Settings › Git › Saved credentials: `scheme://host` of every saved entry. */
// Upstream command: gitCredentials; wire: git_credentials; direct invocation.
pub fn (mut client Commands) git_credentials() ![]string {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('git_credentials', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_string_1323(&(host_reply.value)) or { return err }
}

// /**  The resolved dependency tree of a Gradle project for one configuration (Dependency Analyzer). */
// Upstream command: gradleDependencies; wire: gradle_dependencies; typedError invocation.
pub fn (mut client Commands) gradle_dependencies(gradle_path string, configuration string, offline bool, request RequestId, build_dir NullableString) !CallResult[[]GradleDependency] {
	mut wire_args := map[string]json2.Any{}
	wire_args['gradlePath'] = encode_string_1313(&gradle_path)
	wire_args['configuration'] = encode_string_1313(&configuration)
	wire_args['offline'] = encode_bool_1319(&offline)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['buildDir'] = encode_nullable_string_1321(&build_dir)
	host_reply := client.host.invoke('gradle_dependencies', wire_args)!
	return typed_error[[]GradleDependency](host_reply, decode_gradle_dependency_2067)
}

// Upstream command: gradleLinkProjects; wire: gradle_link_projects; typedError invocation.
pub fn (mut client Commands) gradle_link_projects(paths []string) !CallResult[BuildModel] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('gradle_link_projects', wire_args)!
	return typed_error[BuildModel](host_reply, decode_build_model_173)
}

// /**
// 	 *  The `.toml` of a version catalog the build imports as `group:artifact:version`, once a
// 	 *  build has downloaded it.
// 	 */
// Upstream command: gradlePublishedCatalog; wire: gradle_published_catalog; typedError invocation.
pub fn (mut client Commands) gradle_published_catalog(coordinates string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['coordinates'] = encode_string_1313(&coordinates)
	host_reply := client.host.invoke('gradle_published_catalog', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// Upstream command: gradleUnlinkProjects; wire: gradle_unlink_projects; typedError invocation.
pub fn (mut client Commands) gradle_unlink_projects(paths []string) !CallResult[BuildModel] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('gradle_unlink_projects', wire_args)!
	return typed_error[BuildModel](host_reply, decode_build_model_173)
}

// /**  Shows a GTK file chooser attached to `window`. `None` when the user cancels. */
// Upstream command: gtkPickPaths; wire: gtk_pick_paths; typedError invocation.
pub fn (mut client Commands) gtk_pick_paths(options GtkPickOptions) !CallResult[NullableArrayString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['options'] = encode_gtk_pick_options_581(&options)
	host_reply := client.host.invoke('gtk_pick_paths', wire_args)!
	return typed_error[NullableArrayString](host_reply, decode_nullable_array_string_1448)
}

// Upstream command: historyContent; wire: history_content; typedError invocation.
pub fn (mut client Commands) history_content(id string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('history_content', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: historyList; wire: history_list; typedError invocation.
pub fn (mut client Commands) history_list(path string) !CallResult[[]HistoryEntrySerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('history_list', wire_args)!
	return typed_error[[]HistoryEntrySerialize](host_reply, decode_history_entry_serialize_1859)
}

// /**  Show History on a folder: snapshots of the files under it (deleted ones included) and labels. */
// Upstream command: historyListDir; wire: history_list_dir; typedError invocation.
pub fn (mut client Commands) history_list_dir(path string) !CallResult[DirectoryHistorySerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('history_list_dir', wire_args)!
	return typed_error[DirectoryHistorySerialize](host_reply, decode_directory_history_serialize_422)
}

// /**  Local History › Put Label…: a named point in the history of every file. */
// Upstream command: historyPutLabel; wire: history_put_label; typedError invocation.
pub fn (mut client Commands) history_put_label(label string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('history_put_label', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Revert to a snapshot: writes its content to `path` (re-creating a deleted
// 	 *  file and its folders); an open editor updates in place.
// 	 */
// Upstream command: historyRestore; wire: history_restore; typedError invocation.
pub fn (mut client Commands) history_restore(path string, id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('history_restore', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Ends a child process started by this OpenIDEA host (language server, run, terminal,
// 	 *  debug adapter or agent) and its descendants; refuses processes outside this host's tree.
// 	 */
// Upstream command: hostEndProcess; wire: host_end_process; typedError invocation.
pub fn (mut client Commands) host_end_process(pid f64) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pid'] = encode_f64_1312(&pid)
	host_reply := client.host.invoke('host_end_process', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Snapshot of host-wide resource counters (CPU, memory, network, disk) and, when
// 	 *  `include_processes` is true, the process breakdown of OpenIDEA and top host processes.
// 	 */
// Upstream command: hostMetrics; wire: host_metrics; typedError invocation.
pub fn (mut client Commands) host_metrics(include_processes bool) !CallResult[HostMetrics] {
	mut wire_args := map[string]json2.Any{}
	wire_args['includeProcesses'] = encode_bool_1319(&include_processes)
	host_reply := client.host.invoke('host_metrics', wire_args)!
	return typed_error[HostMetrics](host_reply, decode_host_metrics_618)
}

// /**
// 	 *  Convert to cURL and Copy: request `index` of `text` (the editor buffer of `path`), with
// 	 *  the variables of `env` substituted, as a cURL command.
// 	 */
// Upstream command: httpCurl; wire: http_curl; typedError invocation.
pub fn (mut client Commands) http_curl(path NullableString, text string, index f64, env NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_nullable_string_1321(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['index'] = encode_f64_1312(&index)
	wire_args['env'] = encode_nullable_string_1321(&env)
	host_reply := client.host.invoke('http_curl', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  The environment file for the request file `path` (`is_private`: the private one): the nearest
// 	 *  existing one, else a new one next to it.
// 	 */
// Upstream command: httpEnvironmentFile; wire: http_environment_file; typedError invocation.
pub fn (mut client Commands) http_environment_file(path IpcPath, is_private bool) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['isPrivate'] = encode_bool_1319(&is_private)
	host_reply := client.host.invoke('http_environment_file', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Environment names from the `http-client(.private).env.json` files that apply to `path`. */
// Upstream command: httpEnvironments; wire: http_environments; typedError invocation.
pub fn (mut client Commands) http_environments(path NullableString) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_nullable_string_1321(&path)
	host_reply := client.host.invoke('http_environments', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Sends request `index` of `text` (the editor buffer of `path`) and records
// 	 *  the exchange in the response history. Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: httpExecute; wire: http_execute; typedError invocation.
pub fn (mut client Commands) http_execute(request RequestId, path NullableString, text string, index f64, env NullableString) !CallResult[HttpExchange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_nullable_string_1321(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['index'] = encode_f64_1312(&index)
	wire_args['env'] = encode_nullable_string_1321(&env)
	host_reply := client.host.invoke('http_execute', wire_args)!
	return typed_error[HttpExchange](host_reply, decode_http_exchange_625)
}

// /**  A pasted `curl …` command as `.http` request text; `None` when it isn't one. */
// Upstream command: httpFromCurl; wire: http_from_curl; direct invocation.
pub fn (mut client Commands) http_from_curl(command string) !NullableString {
	mut wire_args := map[string]json2.Any{}
	wire_args['command'] = encode_string_1313(&command)
	host_reply := client.host.invoke('http_from_curl', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_string_1321(&(host_reply.value)) or { return err }
}

// Upstream command: httpHistory; wire: http_history; typedError invocation.
pub fn (mut client Commands) http_history() !CallResult[[]HttpHistoryEntry] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('http_history', wire_args)!
	return typed_error[[]HttpHistoryEntry](host_reply, decode_http_history_entry_3198)
}

// Upstream command: httpHistoryClear; wire: http_history_clear; typedError invocation.
pub fn (mut client Commands) http_history_clear() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('http_history_clear', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: httpHistoryGet; wire: http_history_get; typedError invocation.
pub fn (mut client Commands) http_history_get(id string) !CallResult[HttpExchange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('http_history_get', wire_args)!
	return typed_error[HttpExchange](host_reply, decode_http_exchange_625)
}

// /**  The requests of an `.http` file (gutter run icons, Run All). */
// Upstream command: httpRequests; wire: http_requests; direct invocation.
pub fn (mut client Commands) http_requests(text string) ![]HttpRequestBlock {
	mut wire_args := map[string]json2.Any{}
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('http_requests', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_http_request_block_3199(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Where `{{name}}` is defined in the environment files that apply to request file `path`
// 	 *  (Navigate › Declaration on a variable), private file first.
// 	 */
// Upstream command: httpVariableDefinitions; wire: http_variable_definitions; typedError invocation.
pub fn (mut client Commands) http_variable_definitions(path IpcPath, name string) !CallResult[[]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('http_variable_definitions', wire_args)!
	return typed_error[[]Location](host_reply, decode_location_2202)
}

// Upstream command: indexFileExtensions; wire: index_file_extensions; typedError invocation.
pub fn (mut client Commands) index_file_extensions() !CallResult[[]ExtensionCount] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('index_file_extensions', wire_args)!
	return typed_error[[]ExtensionCount](host_reply, decode_extension_count_3200)
}

// Upstream command: indexStatus; wire: index_status; typedError invocation.
pub fn (mut client Commands) index_status() !CallResult[IndexStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('index_status', wire_args)!
	return typed_error[IndexStatus](host_reply, decode_index_status_648)
}

// /**
// 	 *  Inspect Code: diagnostics of every file in `scope` that a language server
// 	 *  serves. Files stream through `on_event` as they finish; ends with `Done`.
// 	 */
// Upstream command: inspectCode; wire: inspect_code; typedError invocation.
pub fn (mut client Commands) inspect_code(request RequestId, scope SearchScope, on_event Channel[InspectEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['scope'] = encode_search_scope_1081(&scope)
	wire_args['onEvent'] = encode_channel_inspect_event_3201(&on_event)
	client.channels.register[InspectEvent](on_event, decode_inspect_event_658)
	host_reply := client.host.invoke('inspect_code', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Booted iOS Simulators; always empty off macOS. */
// Upstream command: iosBootedSimulators; wire: ios_booted_simulators; typedError invocation.
pub fn (mut client Commands) ios_booted_simulators() !CallResult[[]BootedSimulator] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('ios_booted_simulators', wire_args)!
	return typed_error[[]BootedSimulator](host_reply, decode_booted_simulator_3202)
}

// /**  Boots a simulator; returns once it is booted. */
// Upstream command: iosSimulatorBoot; wire: ios_simulator_boot; typedError invocation.
pub fn (mut client Commands) ios_simulator_boot(udid string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['udid'] = encode_string_1313(&udid)
	host_reply := client.host.invoke('ios_simulator_boot', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Follows simulator `udid`'s unified log until the request is cancelled or it shuts down. */
// Upstream command: iosSimulatorLog; wire: ios_simulator_log; typedError invocation.
pub fn (mut client Commands) ios_simulator_log(request RequestId, udid string, on_lines Channel[[]LogcatLine]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['udid'] = encode_string_1313(&udid)
	wire_args['onLines'] = encode_channel_logcat_line_3115(&on_lines)
	client.channels.register[[]LogcatLine](on_lines, decode_logcat_line_3114)
	host_reply := client.host.invoke('ios_simulator_log', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Opens Simulator.app. */
// Upstream command: iosSimulatorOpenApp; wire: ios_simulator_open_app; typedError invocation.
pub fn (mut client Commands) ios_simulator_open_app() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('ios_simulator_open_app', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: iosSimulatorShutdown; wire: ios_simulator_shutdown; typedError invocation.
pub fn (mut client Commands) ios_simulator_shutdown(udid string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['udid'] = encode_string_1313(&udid)
	host_reply := client.host.invoke('ios_simulator_shutdown', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  The available iOS simulators, booted first; `None` outside macOS or when the project has no
// 	 *  Xcode project or workspace at its root. Asked again whenever the chooser opens: `simctl` has
// 	 *  no change feed, and one listing takes a fraction of a second.
// 	 */
// Upstream command: iosSimulators; wire: ios_simulators; typedError invocation.
pub fn (mut client Commands) ios_simulators() !CallResult[NullableArrayIosSimulator] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('ios_simulators', wire_args)!
	return typed_error[NullableArrayIosSimulator](host_reply, decode_nullable_array_ios_simulator_3204)
}

// /**  Incremental build of the jdtls workspace serving `module` (e.g. before HotSwap). */
// Upstream command: javaBuildWorkspace; wire: java_build_workspace; typedError invocation.
pub fn (mut client Commands) java_build_workspace(module_value string, request NullableF64) !CallResult[JavaBuildStatus] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_string_1313(&module_value)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('java_build_workspace', wire_args)!
	return typed_error[JavaBuildStatus](host_reply, decode_java_build_status_683)
}

// /**
// 	 *  The debug adapter for the JVMs of `module`: `java-debug` inside jdtls, or `java-analyzer`
// 	 *  (`java-analyzer dap`) when jdtls doesn't serve the module and java-analyzer does.
// 	 */
// Upstream command: javaDebugAdapter; wire: java_debug_adapter; typedError invocation.
pub fn (mut client Commands) java_debug_adapter(module_value string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_string_1313(&module_value)
	host_reply := client.host.invoke('java_debug_adapter', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Port of java-debug's DAP server inside the jdtls serving `module` (started on demand). */
// Upstream command: javaDebugServer; wire: java_debug_server; typedError invocation.
pub fn (mut client Commands) java_debug_server(module_value string) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_string_1313(&module_value)
	host_reply := client.host.invoke('java_debug_server', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**
// 	 *  The JVM of OpenIDEA's JUnit runner for the module at `module`, given its resolved test classpath:
// 	 *  the classpath with the runner and `junit-platform-launcher` of the engine's version (unless the
// 	 *  classpath has one, or has JUnit 4 alone; from the engine's repository, else downloaded once from
// 	 *  Maven Central unless only the configured package registries are allowed), and,
// 	 *  for a Maven module, what its Surefire configuration gives the forked test JVM.
// 	 */
// Upstream command: javaJunitRunner; wire: java_junit_runner; typedError invocation.
pub fn (mut client Commands) java_junit_runner(module_value string, class_paths []string) !CallResult[JunitLaunch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_string_1313(&module_value)
	wire_args['classPaths'] = encode_string_1323(&class_paths)
	host_reply := client.host.invoke('java_junit_runner', wire_args)!
	return typed_error[JunitLaunch](host_reply, decode_junit_launch_696)
}

// /**
// 	 *  Cancellable with `cancel_request(request)`.
// 	 *  Builds according to `policy`, then resolves the runtime (or test)
// 	 *  classpath and the JDK of the module at `module` (absolute, or relative to the project root).
// 	 *  A module with Kotlin / Groovy / Scala sources is built by its build system, whose class directories come first.
// 	 *  The build streams its console, messages and progress on `on_event` while it runs; a launch
// 	 *  whose build another launch's build joins receives that build's events.
// 	 *  A Maven module is built by the IDE's Java build, except for a `debug` launch the language
// 	 *  server serves: java-debug's HotSwap reloads the classes the language server compiles.
// 	 */
// Upstream command: javaResolveLaunch; wire: java_resolve_launch; typedError invocation.
pub fn (mut client Commands) java_resolve_launch(module_value string, test bool, debug bool, policy BuildPolicy, request RequestId, on_event Channel[BuildEvent]) !CallResult[JavaLaunchInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_string_1313(&module_value)
	wire_args['test'] = encode_bool_1319(&test)
	wire_args['debug'] = encode_bool_1319(&debug)
	wire_args['policy'] = encode_build_policy_174(&policy)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onEvent'] = encode_channel_build_event_3118(&on_event)
	client.channels.register[BuildEvent](on_event, decode_build_event_169)
	host_reply := client.host.invoke('java_resolve_launch', wire_args)!
	return typed_error[JavaLaunchInfo](host_reply, decode_java_launch_info_685)
}

// /**
// 	 *  Downloads the latest `vendor` JDK of Java `version` into `location` (default:
// 	 *  [`jdk_download_location`]), streaming progress through `on_event`; cancellable
// 	 *  with `cancel_request(request)`. The JDK is then detected like an installed one,
// 	 *  and language servers waiting for a JDK (jdtls) start on it.
// 	 */
// Upstream command: jdkDownload; wire: jdk_download; typedError invocation.
pub fn (mut client Commands) jdk_download(vendor string, version f64, location NullableString, request RequestId, on_event Channel[InstallEvent]) !CallResult[Sdk] {
	mut wire_args := map[string]json2.Any{}
	wire_args['vendor'] = encode_string_1313(&vendor)
	wire_args['version'] = encode_f64_1312(&version)
	wire_args['location'] = encode_nullable_string_1321(&location)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onEvent'] = encode_channel_install_event_3105(&on_event)
	client.channels.register[InstallEvent](on_event, decode_install_event_665)
	host_reply := client.host.invoke('jdk_download', wire_args)!
	return typed_error[Sdk](host_reply, decode_sdk_1076)
}

// /**  Where Download JDK puts JDKs unless told otherwise. */
// Upstream command: jdkDownloadLocation; wire: jdk_download_location; typedError invocation.
pub fn (mut client Commands) jdk_download_location() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('jdk_download_location', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Java versions `vendor` publishes; cancellable with `cancel_request(request)`. */
// Upstream command: jdkDownloadReleases; wire: jdk_download_releases; typedError invocation.
pub fn (mut client Commands) jdk_download_releases(vendor string, request RequestId) !CallResult[JdkReleases] {
	mut wire_args := map[string]json2.Any{}
	wire_args['vendor'] = encode_string_1313(&vendor)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('jdk_download_releases', wire_args)!
	return typed_error[JdkReleases](host_reply, decode_jdk_releases_687)
}

// /**  JDK distributions Download JDK offers. */
// Upstream command: jdkDownloadVendors; wire: jdk_download_vendors; direct invocation.
pub fn (mut client Commands) jdk_download_vendors() ![]JdkVendor {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('jdk_download_vendors', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_jdk_vendor_3205(&(host_reply.value)) or { return err }
}

// /**  The Java version the window's jdtls needs; `None` while it isn't installed or doesn't tell. */
// Upstream command: jdtlsRequiredJava; wire: jdtls_required_java; typedError invocation.
pub fn (mut client Commands) jdtls_required_java() !CallResult[NullableF64] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('jdtls_required_java', wire_args)!
	return typed_error[NullableF64](host_reply, decode_nullable_f64_1326)
}

// /**
// 	 *  Checks `url` and `token` against the server and saves them. A `?token=` in the URL
// 	 *  (as JupyterLab prints it) is used when `token` is empty.
// 	 */
// Upstream command: jupyterServerAdd; wire: jupyter_server_add; typedError invocation.
pub fn (mut client Commands) jupyter_server_add(url string, token string) !CallResult[JupyterServer] {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_string_1313(&url)
	wire_args['token'] = encode_string_1313(&token)
	host_reply := client.host.invoke('jupyter_server_add', wire_args)!
	return typed_error[JupyterServer](host_reply, decode_jupyter_server_697)
}

// Upstream command: jupyterServerRemove; wire: jupyter_server_remove; typedError invocation.
pub fn (mut client Commands) jupyter_server_remove(url string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_string_1313(&url)
	host_reply := client.host.invoke('jupyter_server_remove', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The saved servers and their kernel specs; a server that cannot be reached has none. */
// Upstream command: jupyterServers; wire: jupyter_servers; typedError invocation.
pub fn (mut client Commands) jupyter_servers() !CallResult[[]JupyterServer] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('jupyter_servers', wire_args)!
	return typed_error[[]JupyterServer](host_reply, decode_jupyter_server_3206)
}

// Upstream command: jvmFilePresentations; wire: jvm_file_presentations; typedError invocation.
pub fn (mut client Commands) jvm_file_presentations(paths []string) !CallResult[[]JvmFilePresentation] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('jvm_file_presentations', wire_args)!
	return typed_error[[]JvmFilePresentation](host_reply, decode_jvm_file_presentation_3207)
}

// Upstream command: languages; wire: languages; direct invocation.
pub fn (mut client Commands) languages() ![]LanguageInfoSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('languages', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_language_info_serialize_3208(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Edits the loose file `path` in this window without a project (LightEdit);
// 	 *  a window already in LightEdit keeps its files. Returns the effective (global) settings.
// 	 */
// Upstream command: lightEditOpen; wire: light_edit_open; typedError invocation.
pub fn (mut client Commands) light_edit_open(path string) !CallResult[SettingsSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('light_edit_open', wire_args)!
	return typed_error[SettingsSerialize](host_reply, decode_settings_serialize_1110)
}

// /**
// 	 *  LightEdit without a file (File › New File from a welcome window); returns
// 	 *  the effective (global) settings.
// 	 */
// Upstream command: lightEditOpenUntitled; wire: light_edit_open_untitled; typedError invocation.
pub fn (mut client Commands) light_edit_open_untitled() !CallResult[SettingsSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('light_edit_open_untitled', wire_args)!
	return typed_error[SettingsSerialize](host_reply, decode_settings_serialize_1110)
}

// /**  Routes frontend logs into the backend `tracing` pipeline. */
// Upstream command: logFrontend; wire: log_frontend; direct invocation.
pub fn (mut client Commands) log_frontend(level LogLevel, message string) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['level'] = encode_log_level_755(&level)
	wire_args['message'] = encode_string_1313(&message)
	host_reply := client.host.invoke('log_frontend', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Resolves (if needed), applies the edit, then runs the command of a code action. */
// Upstream command: lspApplyCodeAction; wire: lsp_apply_code_action; typedError invocation.
pub fn (mut client Commands) lsp_apply_code_action(doc DocId, action CodeAction) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['action'] = encode_code_action_209(&action)
	host_reply := client.host.invoke('lsp_apply_code_action', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspCallHierarchy; wire: lsp_call_hierarchy; typedError invocation.
pub fn (mut client Commands) lsp_call_hierarchy(request RequestId, doc DocId, pos Pos, direction HierarchyDirection) !CallResult[CallHierarchy] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['direction'] = encode_hierarchy_direction_604(&direction)
	host_reply := client.host.invoke('lsp_call_hierarchy', wire_args)!
	return typed_error[CallHierarchy](host_reply, decode_call_hierarchy_185)
}

// Upstream command: lspCanDownloadSources; wire: lsp_can_download_sources; typedError invocation.
pub fn (mut client Commands) lsp_can_download_sources(uri string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['uri'] = encode_string_1313(&uri)
	host_reply := client.host.invoke('lsp_can_download_sources', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: lspChangeSignature; wire: lsp_change_signature; typedError invocation.
pub fn (mut client Commands) lsp_change_signature(request RequestId, doc DocId, pos Pos, signature MethodSignature, delegate bool, confirmation NullableString) !CallResult[ServerRefactored] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['signature'] = encode_method_signature_811(&signature)
	wire_args['delegate'] = encode_bool_1319(&delegate)
	wire_args['confirmation'] = encode_nullable_string_1321(&confirmation)
	host_reply := client.host.invoke('lsp_change_signature', wire_args)!
	return typed_error[ServerRefactored](host_reply, decode_server_refactored_1087)
}

// /**  Cancellable code actions with the kinds the servers advertise (Refactor This, refactoring availability). */
// Upstream command: lspCodeActionQuery; wire: lsp_code_action_query; typedError invocation.
pub fn (mut client Commands) lsp_code_action_query(request RequestId, doc DocId, range Range, only []string) !CallResult[CodeActionQuery] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_range_980(&range)
	wire_args['only'] = encode_string_1323(&only)
	host_reply := client.host.invoke('lsp_code_action_query', wire_args)!
	return typed_error[CodeActionQuery](host_reply, decode_code_action_query_210)
}

// Upstream command: lspCodeActions; wire: lsp_code_actions; typedError invocation.
pub fn (mut client Commands) lsp_code_actions(doc DocId, range Range, only []string) !CallResult[[]CodeAction] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_range_980(&range)
	wire_args['only'] = encode_string_1323(&only)
	host_reply := client.host.invoke('lsp_code_actions', wire_args)!
	return typed_error[[]CodeAction](host_reply, decode_code_action_1613)
}

// Upstream command: lspCodeLens; wire: lsp_code_lens; typedError invocation.
pub fn (mut client Commands) lsp_code_lens(doc DocId) !CallResult[[]CodeLens] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('lsp_code_lens', wire_args)!
	return typed_error[[]CodeLens](host_reply, decode_code_lens_3209)
}

// /**  How the server that reported `color` writes it with new components. */
// Upstream command: lspColorPresentations; wire: lsp_color_presentations; typedError invocation.
pub fn (mut client Commands) lsp_color_presentations(doc DocId, color DocumentColor) !CallResult[[]ColorPresentation] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['color'] = encode_document_color_448(&color)
	host_reply := client.host.invoke('lsp_color_presentations', wire_args)!
	return typed_error[[]ColorPresentation](host_reply, decode_color_presentation_3210)
}

// Upstream command: lspCompletion; wire: lsp_completion; typedError invocation.
pub fn (mut client Commands) lsp_completion(request RequestId, doc DocId, pos Pos, trigger NullableString) !CallResult[CompletionList] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['trigger'] = encode_nullable_string_1321(&trigger)
	host_reply := client.host.invoke('lsp_completion', wire_args)!
	return typed_error[CompletionList](host_reply, decode_completion_list_251)
}

// /**  Colors in a document from its language servers (Tailwind classes, CSS values…). */
// Upstream command: lspDocumentColors; wire: lsp_document_colors; typedError invocation.
pub fn (mut client Commands) lsp_document_colors(doc DocId) !CallResult[[]DocumentColor] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('lsp_document_colors', wire_args)!
	return typed_error[[]DocumentColor](host_reply, decode_document_color_3211)
}

// Upstream command: lspDocumentHighlights; wire: lsp_document_highlights; typedError invocation.
pub fn (mut client Commands) lsp_document_highlights(doc DocId, pos Pos) !CallResult[[]Highlight] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_document_highlights', wire_args)!
	return typed_error[[]Highlight](host_reply, decode_highlight_3212)
}

// /**  Links in a document (`href`s, Markdown links, `#include`s…) from its language servers. */
// Upstream command: lspDocumentLinks; wire: lsp_document_links; typedError invocation.
pub fn (mut client Commands) lsp_document_links(doc DocId) !CallResult[[]DocumentLink] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('lsp_document_links', wire_args)!
	return typed_error[[]DocumentLink](host_reply, decode_document_link_3213)
}

// /**
// 	 *  Sets an argument of the call at `pos`; the edit reaches the document as the server's
// 	 *  `workspace/applyEdit`, undoable like any other.
// 	 */
// Upstream command: lspEditArgument; wire: lsp_edit_argument; typedError invocation.
pub fn (mut client Commands) lsp_edit_argument(doc DocId, pos Pos, name string, value LspEditArgumentValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['value'] = encode_lsp_edit_argument_value_3214(&value)
	host_reply := client.host.invoke('lsp_edit_argument', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The Flutter Property Editor's arguments of the call at `pos`. */
// Upstream command: lspEditableArguments; wire: lsp_editable_arguments; typedError invocation.
pub fn (mut client Commands) lsp_editable_arguments(doc DocId, pos Pos) !CallResult[NullableLspEditableArgumentsResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_editable_arguments', wire_args)!
	return typed_error[NullableLspEditableArgumentsResultValue](host_reply, decode_nullable_lsp_editable_arguments_result_value_3217)
}

// /**  The Throwable class the caret at `pos` names, for the exception breakpoint intention. */
// Upstream command: lspExceptionClassAt; wire: lsp_exception_class_at; typedError invocation.
pub fn (mut client Commands) lsp_exception_class_at(request RequestId, doc DocId, pos Pos) !CallResult[NullableLspExceptionClassAtResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_exception_class_at', wire_args)!
	return typed_error[NullableLspExceptionClassAtResultValue](host_reply, decode_nullable_lsp_exception_class_at_result_value_3219)
}

// Upstream command: lspExecuteCodeAction; wire: lsp_execute_code_action; typedError invocation.
pub fn (mut client Commands) lsp_execute_code_action(request RequestId, doc DocId, action CodeAction, answers []FormAnswer) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['action'] = encode_code_action_209(&action)
	wire_args['answers'] = encode_form_answer_1626(&answers)
	host_reply := client.host.invoke('lsp_execute_code_action', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Runs a server command (`workspace/executeCommand`), e.g. a completion item's
// 	 *  follow-up command. Edits the server requests arrive via `workspace/applyEdit`.
// 	 */
// Upstream command: lspExecuteCommand; wire: lsp_execute_command; typedError invocation.
pub fn (mut client Commands) lsp_execute_command(doc DocId, command Command) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['command'] = encode_command_219(&command)
	host_reply := client.host.invoke('lsp_execute_command', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspExtractInterface; wire: lsp_extract_interface; typedError invocation.
pub fn (mut client Commands) lsp_extract_interface(request RequestId, doc DocId, pos Pos, members []string, name string, destination string, confirmation NullableString) !CallResult[ServerRefactored] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['members'] = encode_string_1323(&members)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['destination'] = encode_string_1313(&destination)
	wire_args['confirmation'] = encode_nullable_string_1321(&confirmation)
	host_reply := client.host.invoke('lsp_extract_interface', wire_args)!
	return typed_error[ServerRefactored](host_reply, decode_server_refactored_1087)
}

// Upstream command: lspExtractInterfaceInfo; wire: lsp_extract_interface_info; typedError invocation.
pub fn (mut client Commands) lsp_extract_interface_info(request RequestId, doc DocId, pos Pos) !CallResult[ExtractInterfaceInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_extract_interface_info', wire_args)!
	return typed_error[ExtractInterfaceInfo](host_reply, decode_extract_interface_info_494)
}

// /**
// 	 *  Where other files import the document's file (Find Usages on a file, a Vue component's
// 	 *  usages). Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: lspFileReferences; wire: lsp_file_references; typedError invocation.
pub fn (mut client Commands) lsp_file_references(request RequestId, doc DocId) !CallResult[[]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('lsp_file_references', wire_args)!
	return typed_error[[]Location](host_reply, decode_location_2202)
}

// Upstream command: lspFormat; wire: lsp_format; typedError invocation.
pub fn (mut client Commands) lsp_format(doc DocId, range NullableLspFormatRangeValue, options FormatOptions) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_nullable_lsp_format_range_value_3221(&range)
	wire_args['options'] = encode_format_options_540(&options)
	host_reply := client.host.invoke('lsp_format', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// Upstream command: lspFormatText; wire: lsp_format_text; typedError invocation.
pub fn (mut client Commands) lsp_format_text(path string, text string, options FormatOptions) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['options'] = encode_format_options_540(&options)
	host_reply := client.host.invoke('lsp_format_text', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// Upstream command: lspGoto; wire: lsp_goto; typedError invocation.
pub fn (mut client Commands) lsp_goto(doc DocId, pos Pos, kind GotoKind) !CallResult[[]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['kind'] = encode_goto_kind_571(&kind)
	host_reply := client.host.invoke('lsp_goto', wire_args)!
	return typed_error[[]Location](host_reply, decode_location_2202)
}

// /**
// 	 *  Go to Implementation of the symbol at `pos`. Implementations found before a
// 	 *  slower search for the rest arrive on `on_partial`; the result has them all.
// 	 *  Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: lspGotoImplementation; wire: lsp_goto_implementation; typedError invocation.
pub fn (mut client Commands) lsp_goto_implementation(request RequestId, doc DocId, pos Pos, on_partial Channel[[]Location]) !CallResult[[]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['onPartial'] = encode_channel_location_3222(&on_partial)
	client.channels.register[[]Location](on_partial, decode_location_2202)
	host_reply := client.host.invoke('lsp_goto_implementation', wire_args)!
	return typed_error[[]Location](host_reply, decode_location_2202)
}

// /**  The class at `pos` and the members Pull Members Up / Push Members Down can move. */
// Upstream command: lspHierarchyMembers; wire: lsp_hierarchy_members; typedError invocation.
pub fn (mut client Commands) lsp_hierarchy_members(request RequestId, doc DocId, pos Pos, kind HierarchyRefactoring) !CallResult[HierarchyMembers] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['kind'] = encode_hierarchy_refactoring_610(&kind)
	host_reply := client.host.invoke('lsp_hierarchy_members', wire_args)!
	return typed_error[HierarchyMembers](host_reply, decode_hierarchy_members_608)
}

// /**  Checks Pull Members Up / Push Members Down and computes the edit without applying it. */
// Upstream command: lspHierarchyRefactor; wire: lsp_hierarchy_refactor; typedError invocation.
pub fn (mut client Commands) lsp_hierarchy_refactor(request RequestId, doc DocId, pos Pos, kind HierarchyRefactoring, target NullableString, choices []HierarchyChoice) !CallResult[HierarchyRefactored] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['kind'] = encode_hierarchy_refactoring_610(&kind)
	wire_args['target'] = encode_nullable_string_1321(&target)
	wire_args['choices'] = encode_hierarchy_choice_3223(&choices)
	host_reply := client.host.invoke('lsp_hierarchy_refactor', wire_args)!
	return typed_error[HierarchyRefactored](host_reply, decode_hierarchy_refactored_609)
}

// Upstream command: lspHover; wire: lsp_hover; typedError invocation.
pub fn (mut client Commands) lsp_hover(request RequestId, doc DocId, pos Pos) !CallResult[NullableLspHoverResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_hover', wire_args)!
	return typed_error[NullableLspHoverResultValue](host_reply, decode_nullable_lsp_hover_result_value_3225)
}

// /**
// 	 *  Refines the implementations `targets` of the method at `pos` to their declarations (Java
// 	 *  dependencies' class files point at the start of the class). Cancel with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: lspImplementationLocations; wire: lsp_implementation_locations; typedError invocation.
pub fn (mut client Commands) lsp_implementation_locations(request RequestId, doc DocId, pos Pos, targets []Location) !CallResult[[]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['targets'] = encode_location_2202(&targets)
	host_reply := client.host.invoke('lsp_implementation_locations', wire_args)!
	return typed_error[[]Location](host_reply, decode_location_2202)
}

// /**
// 	 *  Implementations of the symbols at `positions`, one list per position (the
// 	 *  editor's "is implemented / overridden" gutter markers). Cancel with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: lspImplementations; wire: lsp_implementations; typedError invocation.
pub fn (mut client Commands) lsp_implementations(request RequestId, doc DocId, positions []Pos) !CallResult[[][]Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['positions'] = encode_pos_2810(&positions)
	host_reply := client.host.invoke('lsp_implementations', wire_args)!
	return typed_error[[][]Location](host_reply, decode_location_3226)
}

// Upstream command: lspInlayHints; wire: lsp_inlay_hints; typedError invocation.
pub fn (mut client Commands) lsp_inlay_hints(doc DocId, range Range) !CallResult[[]InlayHint] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_range_980(&range)
	host_reply := client.host.invoke('lsp_inlay_hints', wire_args)!
	return typed_error[[]InlayHint](host_reply, decode_inlay_hint_3227)
}

// /**  Inline (ghost text) suggestions at `pos`; `automatic` when triggered by typing. */
// Upstream command: lspInlineCompletion; wire: lsp_inline_completion; typedError invocation.
pub fn (mut client Commands) lsp_inline_completion(request RequestId, doc DocId, pos Pos, automatic bool) !CallResult[[]InlineCompletionItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['automatic'] = encode_bool_1319(&automatic)
	host_reply := client.host.invoke('lsp_inline_completion', wire_args)!
	return typed_error[[]InlineCompletionItem](host_reply, decode_inline_completion_item_3228)
}

// Upstream command: lspJavaMove; wire: lsp_java_move; typedError invocation.
pub fn (mut client Commands) lsp_java_move(request RequestId, doc DocId, kind string, args string, confirmation NullableString) !CallResult[ServerRefactored] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['kind'] = encode_string_1313(&kind)
	wire_args['args'] = encode_string_1313(&args)
	wire_args['confirmation'] = encode_nullable_string_1321(&confirmation)
	host_reply := client.host.invoke('lsp_java_move', wire_args)!
	return typed_error[ServerRefactored](host_reply, decode_server_refactored_1087)
}

// Upstream command: lspJavaMoveDestinations; wire: lsp_java_move_destinations; typedError invocation.
pub fn (mut client Commands) lsp_java_move_destinations(request RequestId, doc DocId, kind string, args string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['kind'] = encode_string_1313(&kind)
	wire_args['args'] = encode_string_1313(&args)
	host_reply := client.host.invoke('lsp_java_move_destinations', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: lspJavaSourceTypes; wire: lsp_java_source_types; typedError invocation.
pub fn (mut client Commands) lsp_java_source_types(request RequestId, doc DocId, project_name NullableString) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['projectName'] = encode_nullable_string_1321(&project_name)
	host_reply := client.host.invoke('lsp_java_source_types', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: lspLibrarySources; wire: lsp_library_sources; typedError invocation.
pub fn (mut client Commands) lsp_library_sources(request RequestId, uri string, pos Pos, sources NullableString) !CallResult[NullableLspLibrarySourcesResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['uri'] = encode_string_1313(&uri)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['sources'] = encode_nullable_string_1321(&sources)
	host_reply := client.host.invoke('lsp_library_sources', wire_args)!
	return typed_error[NullableLspLibrarySourcesResultValue](host_reply, decode_nullable_lsp_library_sources_result_value_3230)
}

// /**
// 	 *  Answers a server's `window/showMessageRequest` question (`null`: dismissed). It runs where the
// 	 *  language server runs: the question waits in that process, a remote project's server included.
// 	 */
// Upstream command: lspMessageRequestAnswer; wire: lsp_message_request_answer; typedError invocation.
pub fn (mut client Commands) lsp_message_request_answer(id f64, choice NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	wire_args['choice'] = encode_nullable_string_1321(&choice)
	host_reply := client.host.invoke('lsp_message_request_answer', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspPrepareRename; wire: lsp_prepare_rename; typedError invocation.
pub fn (mut client Commands) lsp_prepare_rename(doc DocId, pos Pos) !CallResult[NullableLspPrepareRenameResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_prepare_rename', wire_args)!
	return typed_error[NullableLspPrepareRenameResultValue](host_reply, decode_nullable_lsp_prepare_rename_result_value_3232)
}

// Upstream command: lspPrepareTypeHierarchy; wire: lsp_prepare_type_hierarchy; typedError invocation.
pub fn (mut client Commands) lsp_prepare_type_hierarchy(doc DocId, pos Pos) !CallResult[NullableLspPrepareTypeHierarchyResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_prepare_type_hierarchy', wire_args)!
	return typed_error[NullableLspPrepareTypeHierarchyResultValue](host_reply, decode_nullable_lsp_prepare_type_hierarchy_result_value_3234)
}

// /**
// 	 *  References of the symbol at `pos`. `project_wide` also searches project files
// 	 *  outside the language server's analysis scope; bulk scans over many symbols
// 	 *  leave it off. Java, `project_wide`: without `libraries`, the dependencies and the JDK
// 	 *  are not searched; with it, those found in the sources arrive on `on_partial` before
// 	 *  the slower search for the rest, and the result has them all. Cancel with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: lspReferences; wire: lsp_references; typedError invocation.
pub fn (mut client Commands) lsp_references(request RequestId, doc DocId, pos Pos, include_declaration bool, project_wide bool, libraries bool, on_partial Channel[References]) !CallResult[References] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['includeDeclaration'] = encode_bool_1319(&include_declaration)
	wire_args['projectWide'] = encode_bool_1319(&project_wide)
	wire_args['libraries'] = encode_bool_1319(&libraries)
	wire_args['onPartial'] = encode_channel_references_3235(&on_partial)
	client.channels.register[References](on_partial, decode_references_1004)
	host_reply := client.host.invoke('lsp_references', wire_args)!
	return typed_error[References](host_reply, decode_references_1004)
}

// /**  Computes the rename edit without applying it, so the UI can preview conflicts. */
// Upstream command: lspRename; wire: lsp_rename; typedError invocation.
pub fn (mut client Commands) lsp_rename(request RequestId, doc DocId, pos Pos, new_name string) !CallResult[Renamed] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['newName'] = encode_string_1313(&new_name)
	host_reply := client.host.invoke('lsp_rename', wire_args)!
	return typed_error[Renamed](host_reply, decode_renamed_1031)
}

// /**  Re-emits the language servers' current diagnostics (the UI loaded after they arrived). */
// Upstream command: lspResendDiagnostics; wire: lsp_resend_diagnostics; typedError invocation.
pub fn (mut client Commands) lsp_resend_diagnostics() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('lsp_resend_diagnostics', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspResolveClassFile; wire: lsp_resolve_class_file; typedError invocation.
pub fn (mut client Commands) lsp_resolve_class_file(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('lsp_resolve_class_file', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Resolves a code action's edit without applying it (intention preview). */
// Upstream command: lspResolveCodeAction; wire: lsp_resolve_code_action; typedError invocation.
pub fn (mut client Commands) lsp_resolve_code_action(doc DocId, action CodeAction) !CallResult[CodeAction] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['action'] = encode_code_action_209(&action)
	host_reply := client.host.invoke('lsp_resolve_code_action', wire_args)!
	return typed_error[CodeAction](host_reply, decode_code_action_209)
}

// Upstream command: lspResolveCommand; wire: lsp_resolve_command; typedError invocation.
pub fn (mut client Commands) lsp_resolve_command(request RequestId, doc DocId, server ServerId, command Command, answers []FormAnswer) !CallResult[NullableLspResolveCommandResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['server'] = encode_server_id_1085(&server)
	wire_args['command'] = encode_command_219(&command)
	wire_args['answers'] = encode_form_answer_1626(&answers)
	host_reply := client.host.invoke('lsp_resolve_command', wire_args)!
	return typed_error[NullableLspResolveCommandResultValue](host_reply, decode_nullable_lsp_resolve_command_result_value_3237)
}

// Upstream command: lspResolveCompletion; wire: lsp_resolve_completion; typedError invocation.
pub fn (mut client Commands) lsp_resolve_completion(doc DocId, item CompletionItem) !CallResult[CompletionItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['item'] = encode_completion_item_249(&item)
	host_reply := client.host.invoke('lsp_resolve_completion', wire_args)!
	return typed_error[CompletionItem](host_reply, decode_completion_item_249)
}

// Upstream command: lspRestart; wire: lsp_restart; typedError invocation.
pub fn (mut client Commands) lsp_restart(server ServerId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['server'] = encode_server_id_1085(&server)
	host_reply := client.host.invoke('lsp_restart', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Restarts the language servers named `name` in every open project (after a tool update). */
// Upstream command: lspRestartNamed; wire: lsp_restart_named; typedError invocation.
pub fn (mut client Commands) lsp_restart_named(name string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('lsp_restart_named', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspSemanticTokens; wire: lsp_semantic_tokens; typedError invocation.
pub fn (mut client Commands) lsp_semantic_tokens(doc DocId) !CallResult[NullableLspSemanticTokensResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('lsp_semantic_tokens', wire_args)!
	return typed_error[NullableLspSemanticTokensResultValue](host_reply, decode_nullable_lsp_semantic_tokens_result_value_3239)
}

// Upstream command: lspServers; wire: lsp_servers; typedError invocation.
pub fn (mut client Commands) lsp_servers() !CallResult[[]ServerInfo] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('lsp_servers', wire_args)!
	return typed_error[[]ServerInfo](host_reply, decode_server_info_3240)
}

// Upstream command: lspSignatureHelp; wire: lsp_signature_help; typedError invocation.
pub fn (mut client Commands) lsp_signature_help(doc DocId, pos Pos) !CallResult[NullableLspSignatureHelpResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_signature_help', wire_args)!
	return typed_error[NullableLspSignatureHelpResultValue](host_reply, decode_nullable_lsp_signature_help_result_value_3242)
}

// Upstream command: lspSignatureInfo; wire: lsp_signature_info; typedError invocation.
pub fn (mut client Commands) lsp_signature_info(request RequestId, doc DocId, pos Pos) !CallResult[MethodSignature] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('lsp_signature_info', wire_args)!
	return typed_error[MethodSignature](host_reply, decode_method_signature_811)
}

// Upstream command: lspSnapshotCompletion; wire: lsp_snapshot_completion; typedError invocation.
pub fn (mut client Commands) lsp_snapshot_completion(path string, text string, pos Pos, request RequestId) !CallResult[[]CompletionItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('lsp_snapshot_completion', wire_args)!
	return typed_error[[]CompletionItem](host_reply, decode_completion_item_1660)
}

// Upstream command: lspSnapshotDiagnostics; wire: lsp_snapshot_diagnostics; typedError invocation.
pub fn (mut client Commands) lsp_snapshot_diagnostics(path string, text string, request RequestId) !CallResult[[]Diagnostic] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('lsp_snapshot_diagnostics', wire_args)!
	return typed_error[[]Diagnostic](host_reply, decode_diagnostic_1609)
}

// Upstream command: lspSourceActionText; wire: lsp_source_action_text; typedError invocation.
pub fn (mut client Commands) lsp_source_action_text(path string, text string, kind string, request RequestId) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['kind'] = encode_string_1313(&kind)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('lsp_source_action_text', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// /**  Stops a language server; it starts again when a file it serves is opened. */
// Upstream command: lspStop; wire: lsp_stop; typedError invocation.
pub fn (mut client Commands) lsp_stop(server ServerId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['server'] = encode_server_id_1085(&server)
	host_reply := client.host.invoke('lsp_stop', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: lspTypeHierarchy; wire: lsp_type_hierarchy; typedError invocation.
pub fn (mut client Commands) lsp_type_hierarchy(doc DocId, pos Pos, direction HierarchyDirection) !CallResult[[]HierarchyItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['direction'] = encode_hierarchy_direction_604(&direction)
	host_reply := client.host.invoke('lsp_type_hierarchy', wire_args)!
	return typed_error[[]HierarchyItem](host_reply, decode_hierarchy_item_1554)
}

// /**
// 	 *  Contents of a read-only language-server document, including JDT library
// 	 *  classes and disk class files. Cached per project.
// 	 */
// Upstream command: lspVirtualDocument; wire: lsp_virtual_document; typedError invocation.
pub fn (mut client Commands) lsp_virtual_document(uri string) !CallResult[VirtualDocument] {
	mut wire_args := map[string]json2.Any{}
	wire_args['uri'] = encode_string_1313(&uri)
	host_reply := client.host.invoke('lsp_virtual_document', wire_args)!
	return typed_error[VirtualDocument](host_reply, decode_virtual_document_1271)
}

// Upstream command: lspWorkspaceSymbols; wire: lsp_workspace_symbols; typedError invocation.
pub fn (mut client Commands) lsp_workspace_symbols(request RequestId, query string) !CallResult[[]WorkspaceSymbol] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['query'] = encode_string_1313(&query)
	host_reply := client.host.invoke('lsp_workspace_symbols', wire_args)!
	return typed_error[[]WorkspaceSymbol](host_reply, decode_workspace_symbol_3243)
}

// Upstream command: markRecent; wire: mark_recent; typedError invocation.
pub fn (mut client Commands) mark_recent(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('mark_recent', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Completion of the `<dependency>` coordinate the caret (`offset`, UTF-16) sits
// 	 *  in the value of in the POM `doc`, from the local repository and Maven Central.
// 	 */
// Upstream command: mavenDependencyCompletion; wire: maven_dependency_completion; typedError invocation.
pub fn (mut client Commands) maven_dependency_completion(doc DocId, offset f64, request RequestId) !CallResult[NullableMavenDependencyCompletionResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['offset'] = encode_f64_1312(&offset)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('maven_dependency_completion', wire_args)!
	return typed_error[NullableMavenDependencyCompletionResultValue](host_reply, decode_nullable_maven_dependency_completion_result_value_3245)
}

// /**  Where the direct dependency `dependency` of the Maven module `pom` is declared. */
// Upstream command: mavenDependencyDeclaration; wire: maven_dependency_declaration; typedError invocation.
pub fn (mut client Commands) maven_dependency_declaration(pom string, dependency ArtifactKey) !CallResult[Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pom'] = encode_string_1313(&pom)
	wire_args['dependency'] = encode_artifact_key_133(&dependency)
	host_reply := client.host.invoke('maven_dependency_declaration', wire_args)!
	return typed_error[Location](host_reply, decode_location_753)
}

// /**
// 	 *  Adds an `<exclusion>` of `exclusion` to the declaration of the direct dependency
// 	 *  `dependency` of the Maven module `pom`, through the open document when there is one
// 	 *  (saved). Returns the declaration; nothing changes when it already excludes it.
// 	 */
// Upstream command: mavenExcludeDependency; wire: maven_exclude_dependency; typedError invocation.
pub fn (mut client Commands) maven_exclude_dependency(pom string, dependency ArtifactKey, exclusion ArtifactKey) !CallResult[Location] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pom'] = encode_string_1313(&pom)
	wire_args['dependency'] = encode_artifact_key_133(&dependency)
	wire_args['exclusion'] = encode_artifact_key_133(&exclusion)
	host_reply := client.host.invoke('maven_exclude_dependency', wire_args)!
	return typed_error[Location](host_reply, decode_location_753)
}

// /**
// 	 *  The go-to-declaration target at `pos` of a Maven POM: the definition of the
// 	 *  `${property}` at the caret, the parent POM, or the dependency / plugin's own POM
// 	 *  (a project module first, then the local repository). A dependency without a
// 	 *  resolvable artifact POM falls back to its management entry.
// 	 */
// Upstream command: mavenGotoDeclaration; wire: maven_goto_declaration; typedError invocation.
pub fn (mut client Commands) maven_goto_declaration(pom string, pos Pos) !CallResult[NullableMavenGotoDeclarationResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pom'] = encode_string_1313(&pom)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('maven_goto_declaration', wire_args)!
	return typed_error[NullableMavenGotoDeclarationResultValue](host_reply, decode_nullable_maven_goto_declaration_result_value_3247)
}

// /**
// 	 *  Gutter targets of the unversioned dependencies and plugins in a Maven POM:
// 	 *  the management declarations that actually supply their versions, including
// 	 *  parent POMs and imported BOMs. Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: mavenManagedDeclarations; wire: maven_managed_declarations; typedError invocation.
pub fn (mut client Commands) maven_managed_declarations(pom string, request RequestId) !CallResult[[]PomManagedDeclaration] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pom'] = encode_string_1313(&pom)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('maven_managed_declarations', wire_args)!
	return typed_error[[]PomManagedDeclaration](host_reply, decode_pom_managed_declaration_3248)
}

// /**  The user closed the Run tool window tab of an agent command (`run_command`). */
// Upstream command: mcpAgentRunClosed; wire: mcp_agent_run_closed; typedError invocation.
pub fn (mut client Commands) mcp_agent_run_closed(name string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('mcp_agent_run_closed', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Settings › Agents › IDE MCP Server › Background projects: the projects this host's server
// 	 *  keeps loaded without a window.
// 	 */
// Upstream command: mcpBackgroundProjects; wire: mcp_background_projects; typedError invocation.
pub fn (mut client Commands) mcp_background_projects() !CallResult[[]McpBackgroundProjectSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('mcp_background_projects', wire_args)!
	return typed_error[[]McpBackgroundProjectSerialize](host_reply, decode_mcp_background_project_serialize_3249)
}

// /**
// 	 *  Settings › Agents › IDE MCP Server › Regenerate Token: forgets the kept token, and restarts the
// 	 *  server with a new one. Clients configured with the old token stop working.
// 	 */
// Upstream command: mcpRegenerateToken; wire: mcp_regenerate_token; typedError invocation.
pub fn (mut client Commands) mcp_regenerate_token() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('mcp_regenerate_token', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: mcpReportProblems; wire: mcp_report_problems; typedError invocation.
pub fn (mut client Commands) mcp_report_problems(reset bool, files []FileProblems) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['reset'] = encode_bool_1319(&reset)
	wire_args['files'] = encode_file_problems_3250(&files)
	host_reply := client.host.invoke('mcp_report_problems', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: mcpRespond; wire: mcp_respond; typedError invocation.
pub fn (mut client Commands) mcp_respond(id f64, allow bool, error NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	wire_args['allow'] = encode_bool_1319(&allow)
	wire_args['error'] = encode_nullable_string_1321(&error)
	host_reply := client.host.invoke('mcp_respond', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Like `mcp_respond`, with a value for requests that ask for one (the started debug session id). */
// Upstream command: mcpRespondWith; wire: mcp_respond_with; typedError invocation.
pub fn (mut client Commands) mcp_respond_with(id f64, allow bool, error NullableString, value NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	wire_args['allow'] = encode_bool_1319(&allow)
	wire_args['error'] = encode_nullable_string_1321(&error)
	wire_args['value'] = encode_nullable_string_1321(&value)
	host_reply := client.host.invoke('mcp_respond_with', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: mcpServerStatus; wire: mcp_server_status; typedError invocation.
pub fn (mut client Commands) mcp_server_status() !CallResult[McpServerStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('mcp_server_status', wire_args)!
	return typed_error[McpServerStatus](host_reply, decode_mcp_server_status_796)
}

// Upstream command: mcpSetFocusedEditor; wire: mcp_set_focused_editor; typedError invocation.
pub fn (mut client Commands) mcp_set_focused_editor(editor NullableMcpSetFocusedEditorEditorValue, focused bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['editor'] = encode_nullable_mcp_set_focused_editor_editor_value_3252(&editor)
	wire_args['focused'] = encode_bool_1319(&focused)
	host_reply := client.host.invoke('mcp_set_focused_editor', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: mcpSetOpenEditors; wire: mcp_set_open_editors; typedError invocation.
pub fn (mut client Commands) mcp_set_open_editors(paths []IpcPath) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	host_reply := client.host.invoke('mcp_set_open_editors', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: mcpUiReady; wire: mcp_ui_ready; typedError invocation.
pub fn (mut client Commands) mcp_ui_ready(ready bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['ready'] = encode_bool_1319(&ready)
	host_reply := client.host.invoke('mcp_ui_ready', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Unloads one background project; a root that is not loaded is already unloaded. */
// Upstream command: mcpUnloadBackgroundProject; wire: mcp_unload_background_project; typedError invocation.
pub fn (mut client Commands) mcp_unload_background_project(root IpcPath) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['root'] = encode_ipc_path_680(&root)
	host_reply := client.host.invoke('mcp_unload_background_project', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Sets the menu's labels / accelerators and updates the menu when the visible
// 	 *  items changed. Accelerators of actions that are not on the menu must not call
// 	 *  `set_menu`, which redraws the macOS menu bar.
// 	 */
// Upstream command: menuConfigure; wire: menu_configure; direct invocation.
pub fn (mut client Commands) menu_configure(config MenuConfig) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_menu_config_802(&config)
	host_reply := client.host.invoke('menu_configure', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  The menu bar for a title bar drawn by the frontend (Windows). */
// Upstream command: menuModel; wire: menu_model; direct invocation.
pub fn (mut client Commands) menu_model() ![]MenuNodeSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('menu_model', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_menu_node_serialize_2401(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Updates the menu after the recent-projects list changed. Only the Open Recent
// 	 *  submenu is rewritten when the rest of the menu is unchanged.
// 	 */
// Upstream command: menuRefresh; wire: menu_refresh; direct invocation.
pub fn (mut client Commands) menu_refresh() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('menu_refresh', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Action ids the focused window cannot run now: their native menu items are
// 	 *  disabled in place (no rebuild).
// 	 */
// Upstream command: menuSetDisabled; wire: menu_set_disabled; direct invocation.
pub fn (mut client Commands) menu_set_disabled(ids []string) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['ids'] = encode_string_1323(&ids)
	host_reply := client.host.invoke('menu_set_disabled', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  The Remote Development projects of the frontend's recent list, for Open Recent. */
// Upstream command: menuSetRemoteRecent; wire: menu_set_remote_recent; direct invocation.
pub fn (mut client Commands) menu_set_remote_recent(projects []RemoteRecent) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['projects'] = encode_remote_recent_3253(&projects)
	host_reply := client.host.invoke('menu_set_remote_recent', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Index definitions named `name` within the roots `from` may navigate into (its own root
// 	 *  plus its configured dependencies).
// 	 */
// Upstream command: navIndexDefinitions; wire: nav_index_definitions; typedError invocation.
pub fn (mut client Commands) nav_index_definitions(name string, from IpcPath) !CallResult[[]SymbolMatch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['from'] = encode_ipc_path_680(&from)
	host_reply := client.host.invoke('nav_index_definitions', wire_args)!
	return typed_error[[]SymbolMatch](host_reply, decode_symbol_match_3189)
}

// /**
// 	 *  Every Python class in the project (attached dependency roots included) and its base names,
// 	 *  for native inheritance gutter markers.
// 	 */
// Upstream command: navInheritance; wire: nav_inheritance; typedError invocation.
pub fn (mut client Commands) nav_inheritance() !CallResult[[]ClassInheritance] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('nav_inheritance', wire_args)!
	return typed_error[[]ClassInheritance](host_reply, decode_class_inheritance_3254)
}

// /**
// 	 *  Rename of the pytest fixture at `pos`: its definition, every place that gets it and the
// 	 *  reads of those parameters in their functions; or the parameter or fixture the new name
// 	 *  would clash with. Cancellable.
// 	 */
// Upstream command: navPytestFixtureRename; wire: nav_pytest_fixture_rename; typedError invocation.
pub fn (mut client Commands) nav_pytest_fixture_rename(doc DocId, pos Pos, new_name string, request RequestId) !CallResult[PytestFixtureRename] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['newName'] = encode_string_1313(&new_name)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('nav_pytest_fixture_rename', wire_args)!
	return typed_error[PytestFixtureRename](host_reply, decode_pytest_fixture_rename_965)
}

// /**
// 	 *  The pytest fixture at `pos` (its definition, a place asking for it, or a read of such a
// 	 *  parameter in a function body), without searching the project: what Rename renames.
// 	 */
// Upstream command: navPytestFixtureTarget; wire: nav_pytest_fixture_target; typedError invocation.
pub fn (mut client Commands) nav_pytest_fixture_target(doc DocId, pos Pos) !CallResult[NullableNavPytestFixtureTargetResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('nav_pytest_fixture_target', wire_args)!
	return typed_error[NullableNavPytestFixtureTargetResultValue](host_reply, decode_nullable_nav_pytest_fixture_target_result_value_3256)
}

// /**
// 	 *  Find Usages of the pytest fixture at `pos` (its definition, or a place asking for it): every
// 	 *  test and fixture parameter, `usefixtures` and `getfixturevalue` string that gets it.
// 	 *  None when `pos` names no fixture. Cancellable.
// 	 */
// Upstream command: navPytestFixtureUsages; wire: nav_pytest_fixture_usages; typedError invocation.
pub fn (mut client Commands) nav_pytest_fixture_usages(doc DocId, pos Pos, request RequestId) !CallResult[NullableNavPytestFixtureUsagesResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('nav_pytest_fixture_usages', wire_args)!
	return typed_error[NullableNavPytestFixtureUsagesResultValue](host_reply, decode_nullable_nav_pytest_fixture_usages_result_value_3258)
}

// /**
// 	 *  pytest fixtures at `pos` of a Python document: the definition pytest uses for the fixture
// 	 *  named there (a test's parameter, a `usefixtures` / `getfixturevalue` string), and the
// 	 *  fixtures visible where a fixture name goes, for completion.
// 	 */
// Upstream command: navPytestFixtures; wire: nav_pytest_fixtures; typedError invocation.
pub fn (mut client Commands) nav_pytest_fixtures(doc DocId, pos Pos) !CallResult[PytestFixtureAt] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('nav_pytest_fixtures', wire_args)!
	return typed_error[PytestFixtureAt](host_reply, decode_pytest_fixture_at_962)
}

// /**
// 	 *  Imports that bind `name` from the packages installed in the interpreter of the Python document
// 	 *  `doc` (its workspace member's, else the project's): PyCharm's "Import this name" for library
// 	 *  symbols, which basedpyright offers for the project and the standard library only. The first
// 	 *  request indexes the interpreter's `site-packages` in the background, and a change there
// 	 *  re-indexes it; a request waits for the index until cancelled.
// 	 */
// Upstream command: navPythonLibraryImports; wire: nav_python_library_imports; typedError invocation.
pub fn (mut client Commands) nav_python_library_imports(doc DocId, name string, request RequestId) !CallResult[[]PythonImportCandidate] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('nav_python_library_imports', wire_args)!
	return typed_error[[]PythonImportCandidate](host_reply, decode_python_import_candidate_3259)
}

// /**
// 	 *  The stub (`.pyi`) of a Python document, or the implementation of a stub, and the
// 	 *  functions and classes declared in both: PyCharm's stub gutter markers.
// 	 */
// Upstream command: navPythonStubs; wire: nav_python_stubs; typedError invocation.
pub fn (mut client Commands) nav_python_stubs(doc DocId) !CallResult[PythonStubLinks] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('nav_python_stubs', wire_args)!
	return typed_error[PythonStubLinks](host_reply, decode_python_stub_links_976)
}

// /**
// 	 *  The file a Python import path (`a.b.c`, or `.x` relative to `from`) names; `None` when
// 	 *  no project or content root has it.
// 	 */
// Upstream command: navResolveModule; wire: nav_resolve_module; typedError invocation.
pub fn (mut client Commands) nav_resolve_module(name string, from IpcPath) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['from'] = encode_ipc_path_680(&from)
	host_reply := client.host.invoke('nav_resolve_module', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// Upstream command: notebookCellDocs; wire: notebook_cell_docs; typedError invocation.
pub fn (mut client Commands) notebook_cell_docs(id string) !CallResult[[]NotebookCellDoc] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_cell_docs', wire_args)!
	return typed_error[[]NotebookCellDoc](host_reply, decode_notebook_cell_doc_3260)
}

// Upstream command: notebookClose; wire: notebook_close; typedError invocation.
pub fn (mut client Commands) notebook_close(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_close', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Debug Cell: a debug session named `name` on the notebook's kernel, starting the kernel
// 	 *  when none runs. The caller then runs the cell; ending the session leaves the kernel and
// 	 *  its state running.
// 	 */
// Upstream command: notebookDebugStart; wire: notebook_debug_start; typedError invocation.
pub fn (mut client Commands) notebook_debug_start(id string, python NullableString, name string, just_my_code bool) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['python'] = encode_nullable_string_1321(&python)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['justMyCode'] = encode_bool_1319(&just_my_code)
	host_reply := client.host.invoke('notebook_debug_start', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// Upstream command: notebookEdit; wire: notebook_edit; typedError invocation.
pub fn (mut client Commands) notebook_edit(id string, version f64, edit NotebookEdit) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['version'] = encode_f64_1312(&version)
	wire_args['edit'] = encode_notebook_edit_829(&edit)
	host_reply := client.host.invoke('notebook_edit', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookExecute; wire: notebook_execute; typedError invocation.
pub fn (mut client Commands) notebook_execute(id string, cells []string, python NullableString, request RequestId, on_output Channel[NotebookOutputEvent]) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['cells'] = encode_string_1323(&cells)
	wire_args['python'] = encode_nullable_string_1321(&python)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onOutput'] = encode_channel_notebook_output_event_3261(&on_output)
	client.channels.register[NotebookOutputEvent](on_output, decode_notebook_output_event_830)
	host_reply := client.host.invoke('notebook_execute', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookGet; wire: notebook_get; typedError invocation.
pub fn (mut client Commands) notebook_get(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_get', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookInterrupt; wire: notebook_interrupt; typedError invocation.
pub fn (mut client Commands) notebook_interrupt(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_interrupt', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: notebookOpen; wire: notebook_open; typedError invocation.
pub fn (mut client Commands) notebook_open(path string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('notebook_open', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookRedo; wire: notebook_redo; typedError invocation.
pub fn (mut client Commands) notebook_redo(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_redo', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookReload; wire: notebook_reload; typedError invocation.
pub fn (mut client Commands) notebook_reload(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_reload', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookRestart; wire: notebook_restart; typedError invocation.
pub fn (mut client Commands) notebook_restart(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_restart', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookSave; wire: notebook_save; typedError invocation.
pub fn (mut client Commands) notebook_save(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_save', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookUndo; wire: notebook_undo; typedError invocation.
pub fn (mut client Commands) notebook_undo(id string) !CallResult[NotebookSnapshot] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_undo', wire_args)!
	return typed_error[NotebookSnapshot](host_reply, decode_notebook_snapshot_831)
}

// Upstream command: notebookVariables; wire: notebook_variables; typedError invocation.
pub fn (mut client Commands) notebook_variables(id string) !CallResult[NullableArrayNotebookVariable] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('notebook_variables', wire_args)!
	return typed_error[NullableArrayNotebookVariable](host_reply, decode_nullable_array_notebook_variable_3263)
}

// Upstream command: openProject; wire: open_project; typedError invocation.
pub fn (mut client Commands) open_project(path string) !CallResult[ProjectInfoSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('open_project', wire_args)!
	return typed_error[ProjectInfoSerialize](host_reply, decode_project_info_serialize_935)
}

// /**  Files and folders that continue `prefix`, a path being typed in `from`. */
// Upstream command: pathCompletions; wire: path_completions; typedError invocation.
pub fn (mut client Commands) path_completions(from IpcPath, prefix string) !CallResult[[]PathCompletion] {
	mut wire_args := map[string]json2.Any{}
	wire_args['from'] = encode_ipc_path_680(&from)
	wire_args['prefix'] = encode_string_1313(&prefix)
	host_reply := client.host.invoke('path_completions', wire_args)!
	return typed_error[[]PathCompletion](host_reply, decode_path_completion_3264)
}

// /**  Deletes figures the Plots tool window dropped; only figures in this project's plots folder. */
// Upstream command: plotsDelete; wire: plots_delete; typedError invocation.
pub fn (mut client Commands) plots_delete(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('plots_delete', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  An activation event from the UI: `kind` is `language`, `file` (project-relative path) or `view`. */
// Upstream command: pluginActivationEvent; wire: plugin_activation_event; typedError invocation.
pub fn (mut client Commands) plugin_activation_event(kind string, value string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['kind'] = encode_string_1313(&kind)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('plugin_activation_event', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  This window's clipboard for a plugin's `clipboardRequested`; false when the call no
// 	 *  longer waits or asked another window.
// 	 */
// Upstream command: pluginAnswerClipboard; wire: plugin_answer_clipboard; typedError invocation.
pub fn (mut client Commands) plugin_answer_clipboard(request_id string, answer ClipboardAnswer) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['requestId'] = encode_string_1313(&request_id)
	wire_args['answer'] = encode_clipboard_answer_207(&answer)
	host_reply := client.host.invoke('plugin_answer_clipboard', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  The invoking window's reply to a plugin command request. */
// Upstream command: pluginAnswerCommand; wire: plugin_answer_command; typedError invocation.
pub fn (mut client Commands) plugin_answer_command(request_id string, answer CommandAnswer) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['requestId'] = encode_string_1313(&request_id)
	wire_args['answer'] = encode_command_answer_220(&answer)
	host_reply := client.host.invoke('plugin_answer_command', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  A window's answer to a plugin's `commitRequested`; false when the call no
// 	 *  longer waits.
// 	 */
// Upstream command: pluginAnswerCommit; wire: plugin_answer_commit; direct invocation.
pub fn (mut client Commands) plugin_answer_commit(request_id string, answer CommitAnswerDeserialize) !bool {
	mut wire_args := map[string]json2.Any{}
	wire_args['requestId'] = encode_string_1313(&request_id)
	wire_args['answer'] = encode_commit_answer_deserialize_224(&answer)
	host_reply := client.host.invoke('plugin_answer_commit', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Reports the user's answer to a plugin's `promptRequested`: the chosen keys
// 	 *  (pick), `[text]` (input), anything (confirm: OK), or `None` when dismissed.
// 	 */
// Upstream command: pluginAnswerPrompt; wire: plugin_answer_prompt; direct invocation.
pub fn (mut client Commands) plugin_answer_prompt(prompt_id string, answer NullableArrayString) !bool {
	mut wire_args := map[string]json2.Any{}
	wire_args['promptId'] = encode_string_1313(&prompt_id)
	wire_args['answer'] = encode_nullable_array_string_1448(&answer)
	host_reply := client.host.invoke('plugin_answer_prompt', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// Upstream command: pluginAnswerRunTarget; wire: plugin_answer_run_target; typedError invocation.
pub fn (mut client Commands) plugin_answer_run_target(id string, use_target bool) !CallResult[SettingsSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['useTarget'] = encode_bool_1319(&use_target)
	host_reply := client.host.invoke('plugin_answer_run_target', wire_args)!
	return typed_error[SettingsSerialize](host_reply, decode_settings_serialize_1110)
}

// /**
// 	 *  Approves `host` for the plugin's `net:setting:<key>` grant (applied in
// 	 *  Settings, or the pending row); refused when the setting no longer holds it.
// 	 */
// Upstream command: pluginApproveNetSetting; wire: plugin_approve_net_setting; typedError invocation.
pub fn (mut client Commands) plugin_approve_net_setting(id string, setting string, http bool, host string) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['setting'] = encode_string_1313(&setting)
	wire_args['http'] = encode_bool_1319(&http)
	wire_args['host'] = encode_string_1313(&host)
	host_reply := client.host.invoke('plugin_approve_net_setting', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**  Validated assets of a plugin whose id starts with `prefix` (icon theme mapping and SVGs). */
// Upstream command: pluginAssets; wire: plugin_assets; typedError invocation.
pub fn (mut client Commands) plugin_assets(plugin_id string, prefix string) !CallResult[[]PluginAssetsResultItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['prefix'] = encode_string_1313(&prefix)
	host_reply := client.host.invoke('plugin_assets', wire_args)!
	return typed_error[[]PluginAssetsResultItem](host_reply, decode_plugin_assets_result_item_3266)
}

// /**  Cancels a plugin task (`taskStarted` with `cancellable`). */
// Upstream command: pluginCancelTask; wire: plugin_cancel_task; direct invocation.
pub fn (mut client Commands) plugin_cancel_task(task_id string) !bool {
	mut wire_args := map[string]json2.Any{}
	wire_args['taskId'] = encode_string_1313(&task_id)
	host_reply := client.host.invoke('plugin_cancel_task', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Plugin packages available locally for installation: `<resources>/plugins`
// 	 *  when bundled, plus the repository's official plugins in debug builds.
// 	 */
// Upstream command: pluginCatalog; wire: plugin_catalog; typedError invocation.
pub fn (mut client Commands) plugin_catalog() !CallResult[[]CatalogPlugin] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_catalog', wire_args)!
	return typed_error[[]CatalogPlugin](host_reply, decode_catalog_plugin_3267)
}

// /**  Re-approves a plugin's executable, globally or for this window's project. */
// Upstream command: pluginChooseProgram; wire: plugin_choose_program; typedError invocation.
pub fn (mut client Commands) plugin_choose_program(plugin_id string, capability string, scope SettingsScope, path NullableString) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['capability'] = encode_string_1313(&capability)
	wire_args['scope'] = encode_settings_scope_1099(&scope)
	wire_args['path'] = encode_nullable_string_1321(&path)
	host_reply := client.host.invoke('plugin_choose_program', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// Upstream command: pluginColorPresentations; wire: plugin_color_presentations; typedError invocation.
pub fn (mut client Commands) plugin_color_presentations(doc DocId, plugin string, color ColorInfo) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['plugin'] = encode_string_1313(&plugin)
	wire_args['color'] = encode_color_info_217(&color)
	host_reply := client.host.invoke('plugin_color_presentations', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Runs plugins' before-commit checks on what `selection` commits, until
// 	 *  `request` is cancelled.
// 	 */
// Upstream command: pluginCommitChecks; wire: plugin_commit_checks; typedError invocation.
pub fn (mut client Commands) plugin_commit_checks(selection CommitSelectionDeserialize, checks []PluginCommitCheckRef, request RequestId) !CallResult[[]PluginCommitCheckResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['selection'] = encode_commit_selection_deserialize_239(&selection)
	wire_args['checks'] = encode_plugin_commit_check_ref_3269(&checks)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('plugin_commit_checks', wire_args)!
	return typed_error[[]PluginCommitCheckResult](host_reply, decode_plugin_commit_check_result_3268)
}

// /**  Every plugin's console highlight rules (later changes arrive as `consoleRulesChanged`). */
// Upstream command: pluginConsoleRules; wire: plugin_console_rules; direct invocation.
pub fn (mut client Commands) plugin_console_rules() !map[string][]ConsoleRule {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_console_rules', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_map_string_console_rule_3270(&(host_reply.value)) or { return err }
}

// /**  Dispatches a wasm content editor action through the owning plugin's event handler. */
// Upstream command: pluginContentTabAction; wire: plugin_content_tab_action; typedError invocation.
pub fn (mut client Commands) plugin_content_tab_action(plugin_id string, action ContentTabAction) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['action'] = encode_content_tab_action_266(&action)
	host_reply := client.host.invoke('plugin_content_tab_action', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Plugin context keys in effect for this window (later changes arrive as `contextChanged`). */
// Upstream command: pluginContextKeys; wire: plugin_context_keys; direct invocation.
pub fn (mut client Commands) plugin_context_keys() ![]PluginContextKey {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_context_keys', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_plugin_context_key_3271(&(host_reply.value)) or { return err }
}

// /**  Waits for the process an `attach-child` plugin configuration's debugger attaches to. */
// Upstream command: pluginDebugAttachTarget; wire: plugin_debug_attach_target; typedError invocation.
pub fn (mut client Commands) plugin_debug_attach_target(config string, run RunId) !CallResult[AttachableProcess] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_string_1313(&config)
	wire_args['run'] = encode_run_id_1061(&run)
	host_reply := client.host.invoke('plugin_debug_attach_target', wire_args)!
	return typed_error[AttachableProcess](host_reply, decode_attachable_process_137)
}

// /**  Project-scoped decoration snapshots; the window filters to its current root. */
// Upstream command: pluginDecorationSets; wire: plugin_decoration_sets; direct invocation.
pub fn (mut client Commands) plugin_decoration_sets() !map[string][]DecorationSet {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_decoration_sets', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_map_string_decoration_set_3272(&(host_reply.value)) or { return err }
}

// Upstream command: pluginEndpoints; wire: plugin_endpoints; typedError invocation.
pub fn (mut client Commands) plugin_endpoints(plugin_id string) !CallResult[[]PluginEndpoint] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	host_reply := client.host.invoke('plugin_endpoints', wire_args)!
	return typed_error[[]PluginEndpoint](host_reply, decode_plugin_endpoint_3273)
}

// /**  Kinds of workbench events plugins want (re-fetch on `subscriptionsChanged`). */
// Upstream command: pluginEventKinds; wire: plugin_event_kinds; direct invocation.
pub fn (mut client Commands) plugin_event_kinds() ![]EventKind {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_event_kinds', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_event_kind_3274(&(host_reply.value)) or { return err }
}

// /**  Reports exactly one completion from the operation's launching window. */
// Upstream command: pluginFinishOperation; wire: plugin_finish_operation; typedError invocation.
pub fn (mut client Commands) plugin_finish_operation(id string, status NullableF64, stopped bool) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['status'] = encode_nullable_f64_1326(&status)
	wire_args['stopped'] = encode_bool_1319(&stopped)
	host_reply := client.host.invoke('plugin_finish_operation', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Drops the approved host of a `net:setting:<key>` grant (revoked, or the
// 	 *  setting's value cleared).
// 	 */
// Upstream command: pluginForgetNetSetting; wire: plugin_forget_net_setting; typedError invocation.
pub fn (mut client Commands) plugin_forget_net_setting(id string, setting string, http bool) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['setting'] = encode_string_1313(&setting)
	wire_args['http'] = encode_bool_1319(&http)
	host_reply := client.host.invoke('plugin_forget_net_setting', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// Upstream command: pluginFormatters; wire: plugin_formatters; typedError invocation.
pub fn (mut client Commands) plugin_formatters() !CallResult[[]FormatterChoice] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_formatters', wire_args)!
	return typed_error[[]FormatterChoice](host_reply, decode_formatter_choice_3275)
}

// /**  Confirms a plugin waiting for consent (project plugins, new capabilities). */
// Upstream command: pluginGrant; wire: plugin_grant; typedError invocation.
pub fn (mut client Commands) plugin_grant(id string, consent Consent) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['consent'] = encode_consent_258(&consent)
	host_reply := client.host.invoke('plugin_grant', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**
// 	 *  Installs the plugin package in `path` (a folder with `plugin.toml`) with
// 	 *  the capabilities the user accepted on the install page.
// 	 */
// Upstream command: pluginInstallDir; wire: plugin_install_dir; typedError invocation.
pub fn (mut client Commands) plugin_install_dir(path string, consent Consent) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['consent'] = encode_consent_258(&consent)
	host_reply := client.host.invoke('plugin_install_dir', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**  Theme plugins installed in the JetBrains IDEs of this user, the ones in use first. */
// Upstream command: pluginInstalledIntellijThemes; wire: plugin_installed_intellij_themes; typedError invocation.
pub fn (mut client Commands) plugin_installed_intellij_themes() !CallResult[[]InstalledIntellijTheme] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_installed_intellij_themes', wire_args)!
	return typed_error[[]InstalledIntellijTheme](host_reply, decode_installed_intellij_theme_3276)
}

// Upstream command: pluginLanguageVisuals; wire: plugin_language_visuals; typedError invocation.
pub fn (mut client Commands) plugin_language_visuals(doc DocId) !CallResult[PluginLanguageVisuals] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('plugin_language_visuals', wire_args)!
	return typed_error[PluginLanguageVisuals](host_reply, decode_plugin_language_visuals_880)
}

// /**  Gutter markers of plugin `line-markers` providers for an open document. */
// Upstream command: pluginLineMarkers; wire: plugin_line_markers; typedError invocation.
pub fn (mut client Commands) plugin_line_markers(doc DocId) !CallResult[[]LineMarkerInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('plugin_line_markers', wire_args)!
	return typed_error[[]LineMarkerInfo](host_reply, decode_line_marker_info_3277)
}

// /**  Links a development plugin folder (`openidea-plugin link` does the same from a terminal). */
// Upstream command: pluginLink; wire: plugin_link; typedError invocation.
pub fn (mut client Commands) plugin_link(path string) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('plugin_link', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**
// 	 *  Installed and linked plugins plus the project plugins of this window's
// 	 *  project (`<project>/.openidea/plugins/*`, rescanned on every call), with
// 	 *  the UI contributions to project.
// 	 */
// Upstream command: pluginList; wire: plugin_list; typedError invocation.
pub fn (mut client Commands) plugin_list() !CallResult[PluginsSnapshot] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_list', wire_args)!
	return typed_error[PluginsSnapshot](host_reply, decode_plugins_snapshot_897)
}

// /**
// 	 *  Starts the program of a log tab the plugin's code opened in this window,
// 	 *  with the toggles in `on`.
// 	 */
// Upstream command: pluginLogTabSpawn; wire: plugin_log_tab_spawn; typedError invocation.
pub fn (mut client Commands) plugin_log_tab_spawn(plugin_id string, key string, on []string, cols f64, rows f64, on_output Channel[string]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['key'] = encode_string_1313(&key)
	wire_args['on'] = encode_string_1323(&on)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('plugin_log_tab_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// /**  The marketplace's plugins: read again when `refresh` or when none was read yet, else the last index read. */
// Upstream command: pluginMarket; wire: plugin_market; typedError invocation.
pub fn (mut client Commands) plugin_market(refresh bool) !CallResult[[]MarketPluginSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['refresh'] = encode_bool_1319(&refresh)
	host_reply := client.host.invoke('plugin_market', wire_args)!
	return typed_error[[]MarketPluginSerialize](host_reply, decode_market_plugin_serialize_3278)
}

// /**  Downloads and checks a marketplace plugin; returns the folder for the install page. */
// Upstream command: pluginMarketDownload; wire: plugin_market_download; typedError invocation.
pub fn (mut client Commands) plugin_market_download(id string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('plugin_market_download', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: pluginMarketUrl; wire: plugin_market_url; direct invocation.
pub fn (mut client Commands) plugin_market_url() !NullableString {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_market_url', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_string_1321(&(host_reply.value)) or { return err }
}

// Upstream command: pluginNavigationFiles; wire: plugin_navigation_files; typedError invocation.
pub fn (mut client Commands) plugin_navigation_files() !CallResult[NavigationFiles] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_navigation_files', wire_args)!
	return typed_error[NavigationFiles](host_reply, decode_navigation_files_817)
}

// Upstream command: pluginNavigationGoto; wire: plugin_navigation_goto; typedError invocation.
pub fn (mut client Commands) plugin_navigation_goto(doc DocId, pos Pos) !CallResult[NullablePluginNavigationGotoResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('plugin_navigation_goto', wire_args)!
	return typed_error[NullablePluginNavigationGotoResultValue](host_reply, decode_nullable_plugin_navigation_goto_result_value_3280)
}

// Upstream command: pluginNavigationIndex; wire: plugin_navigation_index; typedError invocation.
pub fn (mut client Commands) plugin_navigation_index(paths []string, request RequestId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('plugin_navigation_index', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: pluginNavigationInvalidate; wire: plugin_navigation_invalidate; typedError invocation.
pub fn (mut client Commands) plugin_navigation_invalidate(paths NullableArrayString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	host_reply := client.host.invoke('plugin_navigation_invalidate', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: pluginNavigationMarkers; wire: plugin_navigation_markers; typedError invocation.
pub fn (mut client Commands) plugin_navigation_markers(paths []string) !CallResult[[]FileMarkers] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('plugin_navigation_markers', wire_args)!
	return typed_error[[]FileMarkers](host_reply, decode_file_markers_3281)
}

// /**
// 	 *  The host a `net:setting:` grant derives from `value` (a bare host or a
// 	 *  URL), validated with the manifest host rules; an error refuses the value.
// 	 */
// Upstream command: pluginNetSettingHost; wire: plugin_net_setting_host; typedError invocation.
pub fn (mut client Commands) plugin_net_setting_host(id string, setting string, value string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['setting'] = encode_string_1313(&setting)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('plugin_net_setting_host', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Parses one batch of an owned test configuration's output. */
// Upstream command: pluginParseTestResults; wire: plugin_parse_test_results; typedError invocation.
pub fn (mut client Commands) plugin_parse_test_results(config string, chunk string) !CallResult[NullableArrayPluginTestEvent] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_string_1313(&config)
	wire_args['chunk'] = encode_string_1313(&chunk)
	host_reply := client.host.invoke('plugin_parse_test_results', wire_args)!
	return typed_error[NullableArrayPluginTestEvent](host_reply, decode_nullable_array_plugin_test_event_3283)
}

// /**  Workbench events from this window (only the kinds of `plugin_event_kinds`). */
// Upstream command: pluginPostEvents; wire: plugin_post_events; direct invocation.
pub fn (mut client Commands) plugin_post_events(events []WorkbenchEvent, editor NullablePluginPostEventsEditorValue) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['events'] = encode_workbench_event_3284(&events)
	wire_args['editor'] = encode_nullable_plugin_post_events_editor_value_3286(&editor)
	host_reply := client.host.invoke('plugin_post_events', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Revalidates a plugin run's executable before debugging, including reruns. */
// Upstream command: pluginPrepareDebugRun; wire: plugin_prepare_debug_run; typedError invocation.
pub fn (mut client Commands) plugin_prepare_debug_run(config RunConfigDeserialize) !CallResult[RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	host_reply := client.host.invoke('plugin_prepare_debug_run', wire_args)!
	return typed_error[RunConfigSerialize](host_reply, decode_run_config_serialize_1056)
}

// /**  Validates the package in `path` for the install page (nothing is copied). */
// Upstream command: pluginPreviewInstall; wire: plugin_preview_install; typedError invocation.
pub fn (mut client Commands) plugin_preview_install(path string) !CallResult[InstallPreview] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('plugin_preview_install', wire_args)!
	return typed_error[InstallPreview](host_reply, decode_install_preview_666)
}

// /**  The currently approved executable in the selected scope, after revalidating its pin. */
// Upstream command: pluginProgram; wire: plugin_program; typedError invocation.
pub fn (mut client Commands) plugin_program(plugin_id string, program string, scope SettingsScope) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['program'] = encode_string_1313(&program)
	wire_args['scope'] = encode_settings_scope_1099(&scope)
	host_reply := client.host.invoke('plugin_program', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Reads an IntelliJ theme plugin (`.jar`, Marketplace `.zip`, plugin folder) or `.theme.json` to import. */
// Upstream command: pluginReadIntellijTheme; wire: plugin_read_intellij_theme; typedError invocation.
pub fn (mut client Commands) plugin_read_intellij_theme(path string) !CallResult[IntellijThemeSource] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('plugin_read_intellij_theme', wire_args)!
	return typed_error[IntellijThemeSource](host_reply, decode_intellij_theme_source_674)
}

// /**  Re-reads a plugin from disk (after rebuilding a dev plugin). */
// Upstream command: pluginReload; wire: plugin_reload; typedError invocation.
pub fn (mut client Commands) plugin_reload(id string) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('plugin_reload', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**  Revokes one host remembered through net:ask. */
// Upstream command: pluginRevokeNetHost; wire: plugin_revoke_net_host; typedError invocation.
pub fn (mut client Commands) plugin_revoke_net_host(id string, host string) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['host'] = encode_string_1313(&host)
	host_reply := client.host.invoke('plugin_revoke_net_host', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**  Goes back to the version the last update of `id` replaced. */
// Upstream command: pluginRollBack; wire: plugin_roll_back; typedError invocation.
pub fn (mut client Commands) plugin_roll_back(id string) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('plugin_roll_back', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// /**
// 	 *  Runs a Run Anything line starting with the plugin's `prefix` (API 1.18): whether
// 	 *  the plugin claimed it.
// 	 */
// Upstream command: pluginRunAnythingRun; wire: plugin_run_anything_run; typedError invocation.
pub fn (mut client Commands) plugin_run_anything_run(plugin_id string, prefix string, line string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['prefix'] = encode_string_1313(&prefix)
	wire_args['line'] = encode_string_1313(&line)
	host_reply := client.host.invoke('plugin_run_anything_run', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  Run Anything entries of the plugin declaring `prefix` for the field's `text` (API 1.18). */
// Upstream command: pluginRunAnythingSuggest; wire: plugin_run_anything_suggest; typedError invocation.
pub fn (mut client Commands) plugin_run_anything_suggest(plugin_id string, prefix string, text string) !CallResult[[]RunAnythingItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['prefix'] = encode_string_1313(&prefix)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('plugin_run_anything_suggest', wire_args)!
	return typed_error[[]RunAnythingItem](host_reply, decode_run_anything_item_3287)
}

// /**  Runs a plugin command in the context of this window's project and focused editor. */
// Upstream command: pluginRunCommand; wire: plugin_run_command; typedError invocation.
pub fn (mut client Commands) plugin_run_command(plugin_id string, command_id string, arg NullableString, editor NullablePluginRunCommandEditorValue, paths NullableArrayString, settings_scope PluginRunCommandSettingsScope, command_chain NullableArrayString, request NullableF64) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['commandId'] = encode_string_1313(&command_id)
	wire_args['arg'] = encode_nullable_string_1321(&arg)
	wire_args['editor'] = encode_nullable_plugin_run_command_editor_value_3289(&editor)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	wire_args['settingsScope'] = encode_plugin_run_command_settings_scope_3290(&settings_scope)
	wire_args['commandChain'] = encode_nullable_array_string_1448(&command_chain)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('plugin_run_command', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Completions for a field of a plugin's own run configuration (API 1.18). */
// Upstream command: pluginRunConfigurationComplete; wire: plugin_run_configuration_complete; typedError invocation.
pub fn (mut client Commands) plugin_run_configuration_complete(config_id string, field string, text string, caret f64) !CallResult[[]RunConfigCompletion] {
	mut wire_args := map[string]json2.Any{}
	wire_args['configId'] = encode_string_1313(&config_id)
	wire_args['field'] = encode_string_1313(&field)
	wire_args['text'] = encode_string_1313(&text)
	wire_args['caret'] = encode_f64_1312(&caret)
	host_reply := client.host.invoke('plugin_run_configuration_complete', wire_args)!
	return typed_error[[]RunConfigCompletion](host_reply, decode_run_config_completion_3292)
}

// Upstream command: pluginRunTargets; wire: plugin_run_targets; typedError invocation.
pub fn (mut client Commands) plugin_run_targets() !CallResult[[]RegisteredRunTarget] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_run_targets', wire_args)!
	return typed_error[[]RegisteredRunTarget](host_reply, decode_registered_run_target_3293)
}

// /**
// 	 *  One page of `plugin_id`'s results for its search `category`. Cancellable with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: pluginSearch; wire: plugin_search; typedError invocation.
pub fn (mut client Commands) plugin_search(plugin_id string, category string, query string, limit f64, request RequestId) !CallResult[PluginSearchPage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['category'] = encode_string_1313(&category)
	wire_args['query'] = encode_string_1313(&query)
	wire_args['limit'] = encode_f64_1312(&limit)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('plugin_search', wire_args)!
	return typed_error[PluginSearchPage](host_reply, decode_plugin_search_page_886)
}

// Upstream command: pluginSecrets; wire: plugin_secrets; typedError invocation.
pub fn (mut client Commands) plugin_secrets(plugin_id string) !CallResult[[]PluginSecretState] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	host_reply := client.host.invoke('plugin_secrets', wire_args)!
	return typed_error[[]PluginSecretState](host_reply, decode_plugin_secret_state_3294)
}

// /**  Selects test-tree paths in an owned plugin test configuration. */
// Upstream command: pluginSelectTests; wire: plugin_select_tests; typedError invocation.
pub fn (mut client Commands) plugin_select_tests(config string, tests [][]string) !CallResult[NullableArrayString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_string_1313(&config)
	wire_args['tests'] = encode_string_1881(&tests)
	host_reply := client.host.invoke('plugin_select_tests', wire_args)!
	return typed_error[NullableArrayString](host_reply, decode_nullable_array_string_1448)
}

// /**  The Services pane of node `key` of a plugin's `location = "services"` view. */
// Upstream command: pluginServiceDetail; wire: plugin_service_detail; typedError invocation.
pub fn (mut client Commands) plugin_service_detail(plugin_id string, view string, key string) !CallResult[[]ServiceTab] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	wire_args['key'] = encode_string_1313(&key)
	host_reply := client.host.invoke('plugin_service_detail', wire_args)!
	return typed_error[[]ServiceTab](host_reply, decode_service_tab_3295)
}

// /**
// 	 *  Runs the program of the log tab `tab` of node `key`'s Services pane (with
// 	 *  the toggles in `on`), streaming its output until it exits or `request` is
// 	 *  cancelled; returns the exit code.
// 	 */
// Upstream command: pluginServiceLog; wire: plugin_service_log; typedError invocation.
pub fn (mut client Commands) plugin_service_log(request RequestId, plugin_id string, view string, key string, tab string, on []string, on_line Channel[PluginOutputLine]) !CallResult[NullableF64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	wire_args['key'] = encode_string_1313(&key)
	wire_args['tab'] = encode_string_1313(&tab)
	wire_args['on'] = encode_string_1323(&on)
	wire_args['onLine'] = encode_channel_plugin_output_line_3296(&on_line)
	client.channels.register[PluginOutputLine](on_line, decode_plugin_output_line_883)
	host_reply := client.host.invoke('plugin_service_log', wire_args)!
	return typed_error[NullableF64](host_reply, decode_nullable_f64_1326)
}

// /**
// 	 *  The UI reports the focused editor's file (`editor-focused` events), with its
// 	 *  caret so plugins can scope line labels without re-reading the document.
// 	 */
// Upstream command: pluginSetActiveFile; wire: plugin_set_active_file; direct invocation.
pub fn (mut client Commands) plugin_set_active_file(path NullableString, editor NullablePluginSetActiveFileEditorValue) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_nullable_string_1321(&path)
	wire_args['editor'] = encode_nullable_plugin_set_active_file_editor_value_3298(&editor)
	host_reply := client.host.invoke('plugin_set_active_file', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Grants or revokes one declared capability. */
// Upstream command: pluginSetCapability; wire: plugin_set_capability; typedError invocation.
pub fn (mut client Commands) plugin_set_capability(id string, capability string, granted bool) !CallResult[PluginInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['capability'] = encode_string_1313(&capability)
	wire_args['granted'] = encode_bool_1319(&granted)
	host_reply := client.host.invoke('plugin_set_capability', wire_args)!
	return typed_error[PluginInfo](host_reply, decode_plugin_info_878)
}

// Upstream command: pluginSetEnabled; wire: plugin_set_enabled; typedError invocation.
pub fn (mut client Commands) plugin_set_enabled(id string, enabled bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['enabled'] = encode_bool_1319(&enabled)
	host_reply := client.host.invoke('plugin_set_enabled', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Sets the marketplace index URL (an `https://…/index.json` or a local path; `None` for the default). */
// Upstream command: pluginSetMarketUrl; wire: plugin_set_market_url; direct invocation.
pub fn (mut client Commands) plugin_set_market_url(url NullableString) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_nullable_string_1321(&url)
	host_reply := client.host.invoke('plugin_set_market_url', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Stores a plugin secret (`None` or empty deletes it). The value never goes back to the UI or the plugin.
// 	 *  The keychain call takes up to hundreds of milliseconds, so it runs on the blocking pool.
// 	 */
// Upstream command: pluginSetSecret; wire: plugin_set_secret; typedError invocation.
pub fn (mut client Commands) plugin_set_secret(plugin_id string, name string, value NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['value'] = encode_nullable_string_1321(&value)
	host_reply := client.host.invoke('plugin_set_secret', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Selects a plugin theme; both `None` restores the built-in theme. */
// Upstream command: pluginSetTheme; wire: plugin_set_theme; typedError invocation.
pub fn (mut client Commands) plugin_set_theme(plugin_id NullableString, theme_id NullableString) !CallResult[NullablePluginSetThemeResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_nullable_string_1321(&plugin_id)
	wire_args['themeId'] = encode_nullable_string_1321(&theme_id)
	host_reply := client.host.invoke('plugin_set_theme', wire_args)!
	return typed_error[NullablePluginSetThemeResultValue](host_reply, decode_nullable_plugin_set_theme_result_value_3300)
}

// /**
// 	 *  The UI reports the selected plugin theme's resolved frame colour (`#rrggbb[aa]`),
// 	 *  which new windows open in before their page loads.
// 	 */
// Upstream command: pluginSetThemeFrame; wire: plugin_set_theme_frame; typedError invocation.
pub fn (mut client Commands) plugin_set_theme_frame(color NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['color'] = encode_nullable_string_1321(&color)
	host_reply := client.host.invoke('plugin_set_theme_frame', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The UI language (BCP 47) that plugin code reads with `ui.locale()`. */
// Upstream command: pluginSetUiLocale; wire: plugin_set_ui_locale; typedError invocation.
pub fn (mut client Commands) plugin_set_ui_locale(tag string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tag'] = encode_string_1313(&tag)
	host_reply := client.host.invoke('plugin_set_ui_locale', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Writes a package the UI generated (an imported theme); returns the folder for the install page. */
// Upstream command: pluginStagePackage; wire: plugin_stage_package; typedError invocation.
pub fn (mut client Commands) plugin_stage_package(name string, files []PackageFile) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['files'] = encode_package_file_3301(&files)
	host_reply := client.host.invoke('plugin_stage_package', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Every plugin status bar item (later changes arrive as `statusItemChanged`). */
// Upstream command: pluginStatusItems; wire: plugin_status_items; direct invocation.
pub fn (mut client Commands) plugin_status_items() ![]PluginStatusItemSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('plugin_status_items', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_plugin_status_item_serialize_3302(&(host_reply.value)) or { return err }
}

// /**  Routes this window's plugin events to `on_event` (replaces an earlier subscription). */
// Upstream command: pluginSubscribe; wire: plugin_subscribe; direct invocation.
pub fn (mut client Commands) plugin_subscribe(on_event Channel[PluginEventDeserialize]) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['onEvent'] = encode_channel_plugin_event_deserialize_3303(&on_event)
	client.channels.register[PluginEventDeserialize](on_event, decode_plugin_event_deserialize_874)
	host_reply := client.host.invoke('plugin_subscribe', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Marks a keyed tab closed before ending its process. */
// Upstream command: pluginTerminalSessionClose; wire: plugin_terminal_session_close; typedError invocation.
pub fn (mut client Commands) plugin_terminal_session_close(operation string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['operation'] = encode_string_1313(&operation)
	host_reply := client.host.invoke('plugin_terminal_session_close', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Starts only the pinned command recorded for this window's terminal operation. */
// Upstream command: pluginTerminalSessionSpawn; wire: plugin_terminal_session_spawn; typedError invocation.
pub fn (mut client Commands) plugin_terminal_session_spawn(operation string, cols f64, rows f64, on_output Channel[string]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['operation'] = encode_string_1313(&operation)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('plugin_terminal_session_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// Upstream command: pluginUninstall; wire: plugin_uninstall; typedError invocation.
pub fn (mut client Commands) plugin_uninstall(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('plugin_uninstall', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: pluginUnlink; wire: plugin_unlink; typedError invocation.
pub fn (mut client Commands) plugin_unlink(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('plugin_unlink', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Unpacks a package file (`.oiplugin` or `.zip`); returns the folder for the install page. */
// Upstream command: pluginUnpackPackage; wire: plugin_unpack_package; typedError invocation.
pub fn (mut client Commands) plugin_unpack_package(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('plugin_unpack_package', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  A user action in a plugin view or custom editor (`doc`, `editor`: as for rendering). */
// Upstream command: pluginViewEvent; wire: plugin_view_event; typedError invocation.
pub fn (mut client Commands) plugin_view_event(plugin_id string, view string, event ViewEvent, doc NullableF64, editor NullablePluginViewEventEditorValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	wire_args['event'] = encode_view_event_1265(&event)
	wire_args['doc'] = encode_nullable_f64_1326(&doc)
	wire_args['editor'] = encode_nullable_plugin_view_event_editor_value_3305(&editor)
	host_reply := client.host.invoke('plugin_view_event', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Content of a plugin view (`doc`: the document of a custom editor; `editor`: for
// 	 *  a tool window, the window's active editor, as commands get it).
// 	 */
// Upstream command: pluginViewRender; wire: plugin_view_render; typedError invocation.
pub fn (mut client Commands) plugin_view_render(plugin_id string, view string, viewport NullablePluginViewRenderViewportValue, doc NullableF64, editor NullablePluginViewRenderEditorValue) !CallResult[View] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	wire_args['viewport'] = encode_nullable_plugin_view_render_viewport_value_3307(&viewport)
	wire_args['doc'] = encode_nullable_f64_1326(&doc)
	wire_args['editor'] = encode_nullable_plugin_view_render_editor_value_3309(&editor)
	host_reply := client.host.invoke('plugin_view_render', wire_args)!
	return typed_error[View](host_reply, decode_view_1262)
}

// /**  The page of a plugin's web view or custom editor (`web = …`). */
// Upstream command: pluginWebPage; wire: plugin_web_page; typedError invocation.
pub fn (mut client Commands) plugin_web_page(plugin_id string, view string) !CallResult[WebPage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	host_reply := client.host.invoke('plugin_web_page', wire_args)!
	return typed_error[WebPage](host_reply, decode_web_page_1276)
}

// Upstream command: pluginWebPtySpawn; wire: plugin_web_pty_spawn; typedError invocation.
pub fn (mut client Commands) plugin_web_pty_spawn(plugin_id string, view string, command WebPtyCommand, on_output Channel[string]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pluginId'] = encode_string_1313(&plugin_id)
	wire_args['view'] = encode_string_1313(&view)
	wire_args['command'] = encode_web_pty_command_1277(&command)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('plugin_web_pty_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// /**
// 	 *  Reads the file the user picked in an open dialog for a web view
// 	 *  (`openidea.openFile`), on this machine; base64.
// 	 */
// Upstream command: pluginWebReadFile; wire: plugin_web_read_file; typedError invocation.
pub fn (mut client Commands) plugin_web_read_file(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('plugin_web_read_file', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Writes what a web view saves (`openidea.saveFile`) to the path the user
// 	 *  chose in the save dialog, on this machine.
// 	 */
// Upstream command: pluginWebSaveFile; wire: plugin_web_save_file; typedError invocation.
pub fn (mut client Commands) plugin_web_save_file(path string, base64 string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['base64'] = encode_string_1313(&base64)
	host_reply := client.host.invoke('plugin_web_save_file', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: prepareWorkspaceEdit; wire: prepare_workspace_edit; typedError invocation.
pub fn (mut client Commands) prepare_workspace_edit(edit WorkspaceEdit) !CallResult[WorkspaceEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['edit'] = encode_workspace_edit_1293(&edit)
	host_reply := client.host.invoke('prepare_workspace_edit', wire_args)!
	return typed_error[WorkspaceEdit](host_reply, decode_workspace_edit_1293)
}

// /**  Reads the profile a profiled run left behind. */
// Upstream command: profilerCollect; wire: profiler_collect; typedError invocation.
pub fn (mut client Commands) profiler_collect(spec ProfileSpec) !CallResult[Profile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['spec'] = encode_profile_spec_929(&spec)
	host_reply := client.host.invoke('profiler_collect', wire_args)!
	return typed_error[Profile](host_reply, decode_profile_921)
}

// /**
// 	 *  Runs a full garbage collection in the JVMs of a running local run, so a live-object profile
// 	 *  written when it stops holds only reachable objects. Returns how many JVMs collected; 0 for a
// 	 *  run that is gone, remote, or has no JVM with an attach listener.
// 	 */
// Upstream command: profilerGcBeforeStop; wire: profiler_gc_before_stop; typedError invocation.
pub fn (mut client Commands) profiler_gc_before_stop(run RunId) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['run'] = encode_run_id_1061(&run)
	host_reply := client.host.invoke('profiler_gc_before_stop', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**  How to run `config` under a profiler, or which profiler is missing. */
// Upstream command: profilerPrepare; wire: profiler_prepare; typedError invocation.
pub fn (mut client Commands) profiler_prepare(config RunConfigDeserialize, mode ProfileMode) !CallResult[ProfilePreparedSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['mode'] = encode_profile_mode_924(&mode)
	host_reply := client.host.invoke('profiler_prepare', wire_args)!
	return typed_error[ProfilePreparedSerialize](host_reply, decode_profile_prepared_serialize_928)
}

// /**  The project open in this window (a settings window: its parent's), if any. */
// Upstream command: projectCurrent; wire: project_current; direct invocation.
pub fn (mut client Commands) project_current() !NullableProjectCurrentResultValue {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('project_current', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_project_current_result_value_3311(&(host_reply.value)) or { return err }
}

// /**
// 	 *  File › Rename Project…: the project's display name (title bar, recent
// 	 *  projects); an empty `name` restores the folder name. Stored in the project's settings.
// 	 */
// Upstream command: projectRename; wire: project_rename; typedError invocation.
pub fn (mut client Commands) project_rename(name string) !CallResult[ProjectInfoSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('project_rename', wire_args)!
	return typed_error[ProjectInfoSerialize](host_reply, decode_project_info_serialize_935)
}

// /**
// 	 *  Effective source / test / resource / excluded roots of the window's project:
// 	 *  auto-detected from build files, overridden by Settings › Project Structure.
// 	 *  Off the UI thread: Gradle source roots may walk the project for builds, slow on a share.
// 	 */
// Upstream command: projectRoots; wire: project_roots; typedError invocation.
pub fn (mut client Commands) project_roots() !CallResult[ProjectRoots] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('project_roots', wire_args)!
	return typed_error[ProjectRoots](host_reply, decode_project_roots_940)
}

// Upstream command: projectTrustAddLocation; wire: project_trust_add_location; typedError invocation.
pub fn (mut client Commands) project_trust_add_location(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('project_trust_add_location', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: projectTrustList; wire: project_trust_list; typedError invocation.
pub fn (mut client Commands) project_trust_list() !CallResult[TrustDecisions] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('project_trust_list', wire_args)!
	return typed_error[TrustDecisions](host_reply, decode_trust_decisions_1235)
}

// Upstream command: projectTrustRemoveLocation; wire: project_trust_remove_location; typedError invocation.
pub fn (mut client Commands) project_trust_remove_location(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('project_trust_remove_location', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: projectTrustSet; wire: project_trust_set; typedError invocation.
pub fn (mut client Commands) project_trust_set(path string, trusted bool, folder bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['trusted'] = encode_bool_1319(&trusted)
	wire_args['folder'] = encode_bool_1319(&folder)
	host_reply := client.host.invoke('project_trust_set', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: projectTrustStatus; wire: project_trust_status; typedError invocation.
pub fn (mut client Commands) project_trust_status(path string) !CallResult[TrustStatus] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('project_trust_status', wire_args)!
	return typed_error[TrustStatus](host_reply, decode_trust_status_1236)
}

// /**
// 	 *  Sets a `projectStructure.*` key in the settings of `root`, a project attached to the window's
// 	 *  project (Mark Directory as there). Every open window holding that project follows.
// 	 *  Like `project_workspace_members`, its `for_project` settings re-parse runs off the IPC thread.
// 	 */
// Upstream command: projectWorkspaceMemberSet; wire: project_workspace_member_set; typedError invocation.
pub fn (mut client Commands) project_workspace_member_set(root string, key string, value string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['root'] = encode_string_1313(&root)
	wire_args['key'] = encode_string_1313(&key)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('project_workspace_member_set', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  The workspace projects outside the window's project folder, for Mark Directory as there.
// 	 *  Each member's `for_project().layer(Project)` re-parses both settings layers and validates the
// 	 *  merged tree against `Settings`; that stack-hungry work must not run on the IPC (main) thread,
// 	 *  whose 1 MiB stack overflows on project open (STATUS_STACK_OVERFLOW).
// 	 */
// Upstream command: projectWorkspaceMembers; wire: project_workspace_members; typedError invocation.
pub fn (mut client Commands) project_workspace_members() !CallResult[[]WorkspaceMember] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('project_workspace_members', wire_args)!
	return typed_error[[]WorkspaceMember](host_reply, decode_workspace_member_3312)
}

// /**
// 	 *  System Settings › HTTP Proxy › Check connection: GETs `url` through `proxy` as
// 	 *  edited (not yet applied); the response status, or why there was none.
// 	 */
// Upstream command: proxyCheckConnection; wire: proxy_check_connection; typedError invocation.
pub fn (mut client Commands) proxy_check_connection(proxy ProxySettings, url string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['proxy'] = encode_proxy_settings_947(&proxy)
	wire_args['url'] = encode_string_1313(&url)
	host_reply := client.host.invoke('proxy_check_connection', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  A project on pypi.org by its exact name; `None` when PyPI has no such project. */
// Upstream command: pypiPackage; wire: pypi_package; typedError invocation.
pub fn (mut client Commands) pypi_package(name string, request RequestId) !CallResult[NullablePypiPackageResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('pypi_package', wire_args)!
	return typed_error[NullablePypiPackageResultValue](host_reply, decode_nullable_pypi_package_result_value_3314)
}

// /**
// 	 *  PyPI project names containing `query`, best match first, 51 at most (50 are shown). Answers from a cached copy of
// 	 *  PyPI's name list, which the first search downloads and a search a day later refreshes.
// 	 */
// Upstream command: pypiSearch; wire: pypi_search; typedError invocation.
pub fn (mut client Commands) pypi_search(query string, request RequestId) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_string_1313(&query)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('pypi_search', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  The requirements of a `requirements*.txt` / `pyproject.toml` the project's interpreter
// 	 *  doesn't satisfy; `None` for other files, or with no local interpreter to ask.
// 	 */
// Upstream command: pythonRequirements; wire: python_requirements; typedError invocation.
pub fn (mut client Commands) python_requirements(doc DocId, request RequestId) !CallResult[NullablePythonRequirementsResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('python_requirements', wire_args)!
	return typed_error[NullablePythonRequirementsResultValue](host_reply, decode_nullable_python_requirements_result_value_3316)
}

// /**  Flask and FastAPI sources for the request-path index of Search Everywhere. */
// Upstream command: pythonRouteSources; wire: python_route_sources; typedError invocation.
pub fn (mut client Commands) python_route_sources() !CallResult[[]RouteSource] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('python_route_sources', wire_args)!
	return typed_error[[]RouteSource](host_reply, decode_route_source_3317)
}

// /**  Recently opened files, most recent first (⌘E). */
// Upstream command: recentFiles; wire: recent_files; typedError invocation.
pub fn (mut client Commands) recent_files() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('recent_files', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  The welcome screen's project groups. */
// Upstream command: recentProjectGroups; wire: recent_project_groups; direct invocation.
pub fn (mut client Commands) recent_project_groups() ![]RecentProjectGroup {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('recent_project_groups', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_recent_project_group_3318(&(host_reply.value)) or { return err }
}

// Upstream command: recentProjects; wire: recent_projects; direct invocation.
pub fn (mut client Commands) recent_projects() ![]RecentProject {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('recent_projects', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_recent_project_3319(&(host_reply.value)) or { return err }
}

// Upstream command: redoWorkspaceEdit; wire: redo_workspace_edit; typedError invocation.
pub fn (mut client Commands) redo_workspace_edit(id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	host_reply := client.host.invoke('redo_workspace_edit', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Whether the file move `id` can still be undone. */
// Upstream command: refactorCanUndoFileMove; wire: refactor_can_undo_file_move; typedError invocation.
pub fn (mut client Commands) refactor_can_undo_file_move(id f64) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	host_reply := client.host.invoke('refactor_can_undo_file_move', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  `workspace/willRenameFiles` on every interested server (before the move), plus the
// 	 *  Python import updates the IDE makes itself. Cancellable.
// 	 */
// Upstream command: refactorFileMoveEdits; wire: refactor_file_move_edits; typedError invocation.
pub fn (mut client Commands) refactor_file_move_edits(request RequestId, moves []FileMove) !CallResult[FileRenameEdits] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['moves'] = encode_file_move_2153(&moves)
	host_reply := client.host.invoke('refactor_file_move_edits', wire_args)!
	return typed_error[FileRenameEdits](host_reply, decode_file_rename_edits_520)
}

// /**
// 	 *  "Search in comments and strings": textual occurrences of the moved files'
// 	 *  names, qualified names and paths (before the move). Cancellable.
// 	 */
// Upstream command: refactorFileMoveTextEdits; wire: refactor_file_move_text_edits; typedError invocation.
pub fn (mut client Commands) refactor_file_move_text_edits(request RequestId, moves []FileMove) !CallResult[WorkspaceEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['moves'] = encode_file_move_2153(&moves)
	host_reply := client.host.invoke('refactor_file_move_text_edits', wire_args)!
	return typed_error[WorkspaceEdit](host_reply, decode_workspace_edit_1293)
}

// /**
// 	 *  Applies `edit` (from [`refactor_file_move_edits`], possibly empty), moves the
// 	 *  files and notifies the servers. Returns the id for [`refactor_undo_file_move`].
// 	 */
// Upstream command: refactorMoveFiles; wire: refactor_move_files; typedError invocation.
pub fn (mut client Commands) refactor_move_files(moves []FileMove, edit WorkspaceEdit, label string) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['moves'] = encode_file_move_2153(&moves)
	wire_args['edit'] = encode_workspace_edit_1293(&edit)
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('refactor_move_files', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**  Undoes a file move: moves back and reverts the reference updates. */
// Upstream command: refactorUndoFileMove; wire: refactor_undo_file_move; typedError invocation.
pub fn (mut client Commands) refactor_undo_file_move(id f64) !CallResult[UndoOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	host_reply := client.host.invoke('refactor_undo_file_move', wire_args)!
	return typed_error[UndoOutcome](host_reply, decode_undo_outcome_1241)
}

// /**  Browse before connecting, using the desktop's SSH configuration even in a remote window. */
// Upstream command: remoteBootstrapList; wire: remote_bootstrap_list; typedError invocation.
pub fn (mut client Commands) remote_bootstrap_list(ssh string, path string) !CallResult[[]RemoteEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['ssh'] = encode_string_1313(&ssh)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remote_bootstrap_list', wire_args)!
	return typed_error[[]RemoteEntry](host_reply, decode_remote_entry_3320)
}

// /**
// 	 *  File › Remote Development: opens `path` on `target` (an SSH host, a WSL distribution, or a
// 	 *  dev container, whose project folder is the container's own) in this window (installs /
// 	 *  starts the server as needed).
// 	 */
// Upstream command: remoteConnect; wire: remote_connect; typedError invocation.
pub fn (mut client Commands) remote_connect(target RemoteTarget, path string, replace bool, on_progress Channel[RemoteProgress]) !CallResult[RemoteProjectSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['target'] = encode_remote_target_1030(&target)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['replace'] = encode_bool_1319(&replace)
	wire_args['onProgress'] = encode_channel_remote_progress_3321(&on_progress)
	client.channels.register[RemoteProgress](on_progress, decode_remote_progress_1017)
	host_reply := client.host.invoke('remote_connect', wire_args)!
	return typed_error[RemoteProjectSerialize](host_reply, decode_remote_project_serialize_1020)
}

// /**  The remote session of this window (a settings window: its parent's), if any. */
// Upstream command: remoteCurrent; wire: remote_current; direct invocation.
pub fn (mut client Commands) remote_current() !NullableRemoteCurrentResultValue {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_current', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_remote_current_result_value_3323(&(host_reply.value)) or { return err }
}

// Upstream command: remoteDelete; wire: remote_delete; typedError invocation.
pub fn (mut client Commands) remote_delete(connection FsConnection, path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remote_delete', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: remoteDisconnect; wire: remote_disconnect; direct invocation.
pub fn (mut client Commands) remote_disconnect() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_disconnect', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// Upstream command: remoteDownloadInto; wire: remote_download_into; typedError invocation.
pub fn (mut client Commands) remote_download_into(connection FsConnection, paths []string, target IpcPath, request RequestId) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['target'] = encode_ipc_path_680(&target)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('remote_download_into', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// /**
// 	 *  The project view's Download to…: remote files and folders of this window's project into the
// 	 *  local folder `target`, each under its own name. Like Remote Host › Download to…, nothing is
// 	 *  written outside `target`, even through a local symlink inside it.
// 	 */
// Upstream command: remoteDownloadLocal; wire: remote_download_local; typedError invocation.
pub fn (mut client Commands) remote_download_local(paths []string, target string, request RequestId, on_progress Channel[DownloadProgress]) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['target'] = encode_string_1313(&target)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onProgress'] = encode_channel_download_progress_3324(&on_progress)
	client.channels.register[DownloadProgress](on_progress, decode_download_progress_454)
	host_reply := client.host.invoke('remote_download_local', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// /**
// 	 *  Forwards `localhost:<remote_port>` of the remote host to the same port here when it is free,
// 	 *  else to a free one. Nothing needs to listen there yet; connections are opened per use.
// 	 */
// Upstream command: remoteForwardPort; wire: remote_forward_port; typedError invocation.
pub fn (mut client Commands) remote_forward_port(remote_port f64) !CallResult[ForwardedPort] {
	mut wire_args := map[string]json2.Any{}
	wire_args['remotePort'] = encode_f64_1312(&remote_port)
	host_reply := client.host.invoke('remote_forward_port', wire_args)!
	return typed_error[ForwardedPort](host_reply, decode_forwarded_port_542)
}

// /**  The remote ports this window forwards to this machine. */
// Upstream command: remoteForwardedPorts; wire: remote_forwarded_ports; direct invocation.
pub fn (mut client Commands) remote_forwarded_ports() ![]ForwardedPort {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_forwarded_ports', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_forwarded_port_3325(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Read the same host-wide value for the close dialog and the idle timer: another project's
// 	 *  daemon may have edited the file since this host loaded its settings.
// 	 */
// Upstream command: remoteIdleTimeoutMinutes; wire: remote_idle_timeout_minutes; typedError invocation.
pub fn (mut client Commands) remote_idle_timeout_minutes() !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_idle_timeout_minutes', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// /**  A client OS file belongs to this machine even when its destination is remote. */
// Upstream command: remoteImportLocal; wire: remote_import_local; typedError invocation.
pub fn (mut client Commands) remote_import_local(from string, to string, request RequestId) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('remote_import_local', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Runs a command on the window's remote server; `args` and the result are JSON
// 	 *  text. Streaming arguments are `{ "$channel": id }`; their values arrive on
// 	 *  `on_channel` tagged with the id.
// 	 */
// Upstream command: remoteInvoke; wire: remote_invoke; typedError invocation.
pub fn (mut client Commands) remote_invoke(cmd string, args string, on_channel Channel[ChannelFrame]) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['cmd'] = encode_string_1313(&cmd)
	wire_args['args'] = encode_string_1313(&args)
	wire_args['onChannel'] = encode_channel_channel_frame_3326(&on_channel)
	client.channels.register[ChannelFrame](on_channel, decode_channel_frame_195)
	host_reply := client.host.invoke('remote_invoke', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: remoteList; wire: remote_list; typedError invocation.
pub fn (mut client Commands) remote_list(connection FsConnection, path string) !CallResult[[]RemoteEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remote_list', wire_args)!
	return typed_error[[]RemoteEntry](host_reply, decode_remote_entry_3320)
}

// Upstream command: remoteMkdir; wire: remote_mkdir; typedError invocation.
pub fn (mut client Commands) remote_mkdir(connection FsConnection, path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remote_mkdir', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: remoteOf; wire: remote_of; direct invocation.
pub fn (mut client Commands) remote_of(path IpcPath) !NullableRemoteOfResultValue {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	host_reply := client.host.invoke('remote_of', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_remote_of_result_value_3328(&(host_reply.value)) or { return err }
}

// Upstream command: remoteOpen; wire: remote_open; typedError invocation.
pub fn (mut client Commands) remote_open(connection FsConnection, path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remote_open', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: remoteRename; wire: remote_rename; typedError invocation.
pub fn (mut client Commands) remote_rename(connection FsConnection, from string, to string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	host_reply := client.host.invoke('remote_rename', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Stops the persistent `openidea-server` daemon for this window's remote project,
// 	 *  terminating its terminals, runs, language servers and agent sessions, then disconnects.
// 	 */
// Upstream command: remoteStopBackend; wire: remote_stop_backend; typedError invocation.
pub fn (mut client Commands) remote_stop_backend() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_stop_backend', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Stops forwarding `remote_port` of `host` (`None`: the remote host itself). */
// Upstream command: remoteStopForwarding; wire: remote_stop_forwarding; typedError invocation.
pub fn (mut client Commands) remote_stop_forwarding(remote_port f64, host NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['remotePort'] = encode_f64_1312(&remote_port)
	wire_args['host'] = encode_nullable_string_1321(&host)
	host_reply := client.host.invoke('remote_stop_forwarding', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Records the user's trust decision for the window's remote project on this machine. */
// Upstream command: remoteTrustSet; wire: remote_trust_set; typedError invocation.
pub fn (mut client Commands) remote_trust_set(trusted bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['trusted'] = encode_bool_1319(&trusted)
	host_reply := client.host.invoke('remote_trust_set', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  This machine's trust decision for the window's remote project (see [`Connection::authorize`]). */
// Upstream command: remoteTrustStatus; wire: remote_trust_status; typedError invocation.
pub fn (mut client Commands) remote_trust_status() !CallResult[TrustStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('remote_trust_status', wire_args)!
	return typed_error[TrustStatus](host_reply, decode_trust_status_1236)
}

// Upstream command: remoteUploadInto; wire: remote_upload_into; typedError invocation.
pub fn (mut client Commands) remote_upload_into(connection FsConnection, paths []IpcPath, target string, replace bool, request RequestId) !CallResult[TransferReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['connection'] = encode_fs_connection_544(&connection)
	wire_args['paths'] = encode_ipc_path_1367(&paths)
	wire_args['target'] = encode_string_1313(&target)
	wire_args['replace'] = encode_bool_1319(&replace)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('remote_upload_into', wire_args)!
	return typed_error[TransferReport](host_reply, decode_transfer_report_1234)
}

// Upstream command: removeRecent; wire: remove_recent; typedError invocation.
pub fn (mut client Commands) remove_recent(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remove_recent', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: removeRecentProject; wire: remove_recent_project; typedError invocation.
pub fn (mut client Commands) remove_recent_project(path string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('remove_recent_project', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Replace in Files. Runs off the command thread; progress streams through
// 	 *  `on_event` and ends with `Done`. Cancel with `cancel_request(request)`.
// 	 *
// 	 *  Edits go through the document layer as one patch per file, so open editors
// 	 *  update live and undo the whole file's replacements in one step. Unsaved
// 	 *  editor buffers are replaced in place and left unsaved; other open documents
// 	 *  are saved unless the file changed on disk meanwhile (then the replacement stays
// 	 *  unsaved, as autosave does), and files that were not open are opened
// 	 *  transiently, saved and closed.
// 	 *
// 	 *  With `all_in_scope` (Replace All after the search hit its match limit) the
// 	 *  scope is searched again without the limit and every match in it is replaced,
// 	 *  as IDEA does: `targets` then only carry the `skip` positions of their files.
// 	 */
// Upstream command: replaceInFiles; wire: replace_in_files; typedError invocation.
pub fn (mut client Commands) replace_in_files(request RequestId, query SearchQuery, replacement string, preserve_case bool, targets []ReplaceTarget, all_in_scope bool, on_event Channel[ReplaceEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['query'] = encode_search_query_1080(&query)
	wire_args['replacement'] = encode_string_1313(&replacement)
	wire_args['preserveCase'] = encode_bool_1319(&preserve_case)
	wire_args['targets'] = encode_replace_target_3329(&targets)
	wire_args['allInScope'] = encode_bool_1319(&all_in_scope)
	wire_args['onEvent'] = encode_channel_replace_event_3330(&on_event)
	client.channels.register[ReplaceEvent](on_event, decode_replace_event_1032)
	host_reply := client.host.invoke('replace_in_files', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Before / after text of `path` for Replace › Preview (unsaved buffer included). */
// Upstream command: replacePreview; wire: replace_preview; typedError invocation.
pub fn (mut client Commands) replace_preview(query SearchQuery, replacement string, preserve_case bool, path string, only NullableArrayPos) !CallResult[ReplacePreview] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_search_query_1080(&query)
	wire_args['replacement'] = encode_string_1313(&replacement)
	wire_args['preserveCase'] = encode_bool_1319(&preserve_case)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['only'] = encode_nullable_array_pos_2811(&only)
	host_reply := client.host.invoke('replace_preview', wire_args)!
	return typed_error[ReplacePreview](host_reply, decode_replace_preview_1033)
}

// /**
// 	 *  `text`, the reStructuredText file `path` as edited, as the HTML body of its preview, with
// 	 *  docutils' problems inline. Runs the project's Python interpreter, so needs a trusted project.
// 	 *  Cancelling `request` (the text changed again) stops the interpreter.
// 	 */
// Upstream command: rstPreview; wire: rst_preview; typedError invocation.
pub fn (mut client Commands) rst_preview(request RequestId, path string, text string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('rst_preview', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Apply Ruff's safe lint fixes (`ruff check --fix-only`) to the current unsaved Python document. */
// Upstream command: ruffFix; wire: ruff_fix; typedError invocation.
pub fn (mut client Commands) ruff_fix(doc DocId) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('ruff_fix', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// /**  Apply Ruff's safe lint fixes to a Python text snapshot without writing the file. */
// Upstream command: ruffFixText; wire: ruff_fix_text; typedError invocation.
pub fn (mut client Commands) ruff_fix_text(path string, text string) !CallResult[[]TextEdit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('ruff_fix_text', wire_args)!
	return typed_error[[]TextEdit](host_reply, decode_text_edit_1619)
}

// Upstream command: runApplicationBuild; wire: run_application_build; typedError invocation.
pub fn (mut client Commands) run_application_build(config RunConfigDeserialize, module_value string) !CallResult[RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['module'] = encode_string_1313(&module_value)
	host_reply := client.host.invoke('run_application_build', wire_args)!
	return typed_error[RunConfigSerialize](host_reply, decode_run_config_serialize_1056)
}

// Upstream command: runApplicationPublish; wire: run_application_publish; typedError invocation.
pub fn (mut client Commands) run_application_publish(config RunConfigDeserialize, class_paths []string, main_class string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['classPaths'] = encode_string_1323(&class_paths)
	wire_args['mainClass'] = encode_string_1313(&main_class)
	host_reply := client.host.invoke('run_application_publish', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Kept temporary configurations with the current settings applied. */
// Upstream command: runApplySettings; wire: run_apply_settings; typedError invocation.
pub fn (mut client Commands) run_apply_settings(configs []RunConfigDeserialize) !CallResult[[]RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['configs'] = encode_run_config_deserialize_3332(&configs)
	host_reply := client.host.invoke('run_apply_settings', wire_args)!
	return typed_error[[]RunConfigSerialize](host_reply, decode_run_config_serialize_3331)
}

// /**
// 	 *  Reattaches to a running process `id` on this host, returning its buffered output
// 	 *  and configuration while streaming subsequent chunks to `on_output`.
// 	 */
// Upstream command: runAttach; wire: run_attach; typedError invocation.
pub fn (mut client Commands) run_attach(id RunId, on_output Channel[OutputChunk]) !CallResult[RunAttachSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	wire_args['onOutput'] = encode_channel_output_chunk_3333(&on_output)
	client.channels.register[OutputChunk](on_output, decode_output_chunk_843)
	host_reply := client.host.invoke('run_attach', wire_args)!
	return typed_error[RunAttachSerialize](host_reply, decode_run_attach_serialize_1052)
}

// Upstream command: runCloseStdin; wire: run_close_stdin; typedError invocation.
pub fn (mut client Commands) run_close_stdin(id RunId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	host_reply := client.host.invoke('run_close_stdin', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Detected configs followed by user-defined ones (user ids win on conflict). */
// Upstream command: runConfigs; wire: run_configs; typedError invocation.
pub fn (mut client Commands) run_configs() !CallResult[[]RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_configs', wire_args)!
	return typed_error[[]RunConfigSerialize](host_reply, decode_run_config_serialize_3331)
}

// /**
// 	 *  The file here of a path a run in a container of `target` printed (`/app/main.py`, a
// 	 *  `site-packages` module in a traceback): in a folder of the project the container mounts,
// 	 *  or, when `target` is the project interpreter's, in the copy of its libraries. `None`: no
// 	 *  such file.
// 	 */
// Upstream command: runContainerPath; wire: run_container_path; typedError invocation.
pub fn (mut client Commands) run_container_path(path string, target string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['target'] = encode_string_1313(&target)
	host_reply := client.host.invoke('run_container_path', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// Upstream command: runDotnetResolve; wire: run_dotnet_resolve; typedError invocation.
pub fn (mut client Commands) run_dotnet_resolve(config RunConfigDeserialize, debug bool) !CallResult[RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['debug'] = encode_bool_1319(&debug)
	host_reply := client.host.invoke('run_dotnet_resolve', wire_args)!
	return typed_error[RunConfigSerialize](host_reply, decode_run_config_serialize_1056)
}

// /**  Variables of the `.env` files a debug launch names, for the debugger to start with. */
// Upstream command: runEnvFiles; wire: run_env_files; typedError invocation.
pub fn (mut client Commands) run_env_files(files []string) !CallResult[map[string]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['files'] = encode_string_1323(&files)
	host_reply := client.host.invoke('run_env_files', wire_args)!
	return typed_error[map[string]string](host_reply, decode_map_string_string_1422)
}

// /**  Writes one of the IDE's Gradle init scripts where the build runs; returns its path. */
// Upstream command: runGradleInitScript; wire: run_gradle_init_script; typedError invocation.
pub fn (mut client Commands) run_gradle_init_script(name string, text string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('run_gradle_init_script', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Writes the Gradle init script adding `jvm_args` to the JVMs the build forks; returns its path. */
// Upstream command: runGradleJvmArgsScript; wire: run_gradle_jvm_args_script; typedError invocation.
pub fn (mut client Commands) run_gradle_jvm_args_script(jvm_args []string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['jvmArgs'] = encode_string_1323(&jvm_args)
	host_reply := client.host.invoke('run_gradle_jvm_args_script', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Configurations read from `source`, not saved; names already in `existing` are skipped. */
// Upstream command: runImportConfigs; wire: run_import_configs; typedError invocation.
pub fn (mut client Commands) run_import_configs(source RunImportSource, existing []RunConfigDeserialize) !CallResult[RunImportSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['source'] = encode_run_import_source_1063(&source)
	wire_args['existing'] = encode_run_config_deserialize_3332(&existing)
	host_reply := client.host.invoke('run_import_configs', wire_args)!
	return typed_error[RunImportSerialize](host_reply, decode_run_import_serialize_1065)
}

// /**  Project files run configurations can be imported from (`.vscode/launch.json`). */
// Upstream command: runImportSources; wire: run_import_sources; typedError invocation.
pub fn (mut client Commands) run_import_sources() !CallResult[[]RunImportSource] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_import_sources', wire_args)!
	return typed_error[[]RunImportSource](host_reply, decode_run_import_source_3334)
}

// /**
// 	 *  A `Thread.print -l` of the JVM a run started: the deepest HotSpot JVM of the run's process
// 	 *  tree, else the one carrying `token` (the run's marker property).
// 	 */
// Upstream command: runJvmThreadDump; wire: run_jvm_thread_dump; typedError invocation.
pub fn (mut client Commands) run_jvm_thread_dump(id RunId, token NullableString) !CallResult[JvmThreadsResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	wire_args['token'] = encode_nullable_string_1321(&token)
	host_reply := client.host.invoke('run_jvm_thread_dump', wire_args)!
	return typed_error[JvmThreadsResult](host_reply, decode_jvm_threads_result_715)
}

// Upstream command: runList; wire: run_list; direct invocation.
pub fn (mut client Commands) run_list() ![]RunInfo {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_list', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_run_info_3335(&(host_reply.value)) or { return err }
}

// /**  Terminal size of a run started with "Emulate terminal in output console". */
// Upstream command: runResize; wire: run_resize; typedError invocation.
pub fn (mut client Commands) run_resize(id RunId, cols f64, rows f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	host_reply := client.host.invoke('run_resize', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: runSaveConfigs; wire: run_save_configs; typedError invocation.
pub fn (mut client Commands) run_save_configs(configs []RunConfigDeserialize, removed_detected_ids NullableArrayString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['configs'] = encode_run_config_deserialize_3332(&configs)
	wire_args['removedDetectedIds'] = encode_nullable_array_string_1448(&removed_detected_ids)
	host_reply := client.host.invoke('run_save_configs', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: runSaveTemplates; wire: run_save_templates; typedError invocation.
pub fn (mut client Commands) run_save_templates(templates []RunConfigDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['templates'] = encode_run_config_deserialize_3332(&templates)
	host_reply := client.host.invoke('run_save_templates', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: runStart; wire: run_start; typedError invocation.
pub fn (mut client Commands) run_start(config RunConfigDeserialize, on_output Channel[OutputChunk], request NullableF64) !CallResult[RunInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['onOutput'] = encode_channel_output_chunk_3333(&on_output)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	client.channels.register[OutputChunk](on_output, decode_output_chunk_843)
	host_reply := client.host.invoke('run_start', wire_args)!
	return typed_error[RunInfo](host_reply, decode_run_info_1066)
}

// Upstream command: runStdin; wire: run_stdin; typedError invocation.
pub fn (mut client Commands) run_stdin(id RunId, data string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	wire_args['data'] = encode_string_1313(&data)
	host_reply := client.host.invoke('run_stdin', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: runStop; wire: run_stop; typedError invocation.
pub fn (mut client Commands) run_stop(id RunId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_run_id_1061(&id)
	host_reply := client.host.invoke('run_stop', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The environment runs inherit when "Include system environment variables" is on. */
// Upstream command: runSystemEnv; wire: run_system_env; direct invocation.
pub fn (mut client Commands) run_system_env() !map[string]string {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_system_env', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_map_string_string_1422(&(host_reply.value)) or { return err }
}

// /**  Configuration templates: per-type defaults applied to new configurations. */
// Upstream command: runTemplates; wire: run_templates; typedError invocation.
pub fn (mut client Commands) run_templates() !CallResult[[]RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_templates', wire_args)!
	return typed_error[[]RunConfigSerialize](host_reply, decode_run_config_serialize_3331)
}

// /**
// 	 *  Results from the JUnit XML reports (Surefire, Failsafe, Gradle) changed by `run`.
// 	 *  Without a run id, read reports in `module` written since `since_ms` (Unix epoch, ms).
// 	 */
// Upstream command: runTestReports; wire: run_test_reports; typedError invocation.
pub fn (mut client Commands) run_test_reports(module_value NullableString, since_ms NullableF64, run NullableF64) !CallResult[[]TestCaseReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['module'] = encode_nullable_string_1321(&module_value)
	wire_args['sinceMs'] = encode_nullable_f64_1326(&since_ms)
	wire_args['run'] = encode_nullable_f64_1326(&run)
	host_reply := client.host.invoke('run_test_reports', wire_args)!
	return typed_error[[]TestCaseReport](host_reply, decode_test_case_report_3336)
}

// Upstream command: runTomcatArtifacts; wire: run_tomcat_artifacts; typedError invocation.
pub fn (mut client Commands) run_tomcat_artifacts() !CallResult[[]WebArtifact] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_tomcat_artifacts', wire_args)!
	return typed_error[[]WebArtifact](host_reply, decode_web_artifact_3337)
}

// Upstream command: runTomcatBuild; wire: run_tomcat_build; typedError invocation.
pub fn (mut client Commands) run_tomcat_build(config RunConfigDeserialize) !CallResult[NullableRunTomcatBuildResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	host_reply := client.host.invoke('run_tomcat_build', wire_args)!
	return typed_error[NullableRunTomcatBuildResultValue](host_reply, decode_nullable_run_tomcat_build_result_value_3339)
}

// Upstream command: runTomcatHome; wire: run_tomcat_home; typedError invocation.
pub fn (mut client Commands) run_tomcat_home(home string) !CallResult[TomcatHomeSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['home'] = encode_string_1313(&home)
	host_reply := client.host.invoke('run_tomcat_home', wire_args)!
	return typed_error[TomcatHomeSerialize](host_reply, decode_tomcat_home_serialize_1216)
}

// Upstream command: runTomcatInstallations; wire: run_tomcat_installations; typedError invocation.
pub fn (mut client Commands) run_tomcat_installations() !CallResult[[]TomcatInstallationSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('run_tomcat_installations', wire_args)!
	return typed_error[[]TomcatInstallationSerialize](host_reply, decode_tomcat_installation_serialize_3340)
}

// Upstream command: runTomcatSync; wire: run_tomcat_sync; typedError invocation.
pub fn (mut client Commands) run_tomcat_sync(config RunConfigDeserialize, module_value string, class_paths []string, resources_only bool) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['module'] = encode_string_1313(&module_value)
	wire_args['classPaths'] = encode_string_1323(&class_paths)
	wire_args['resourcesOnly'] = encode_bool_1319(&resources_only)
	host_reply := client.host.invoke('run_tomcat_sync', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: runTomcatUpdate; wire: run_tomcat_update; typedError invocation.
pub fn (mut client Commands) run_tomcat_update(config RunConfigDeserialize, mode string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_run_config_deserialize_1055(&config)
	wire_args['mode'] = encode_string_1313(&mode)
	host_reply := client.host.invoke('run_tomcat_update', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Temporary configurations as they are kept between sessions: without what settings derived. */
// Upstream command: runWithoutDerived; wire: run_without_derived; typedError invocation.
pub fn (mut client Commands) run_without_derived(configs []RunConfigDeserialize) !CallResult[[]RunConfigSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['configs'] = encode_run_config_deserialize_3332(&configs)
	host_reply := client.host.invoke('run_without_derived', wire_args)!
	return typed_error[[]RunConfigSerialize](host_reply, decode_run_config_serialize_3331)
}

// /**  The tests of an `xcodebuild test` result bundle, as `xcresulttool` reports them (JSON). */
// Upstream command: runXcodeTestResults; wire: run_xcode_test_results; typedError invocation.
pub fn (mut client Commands) run_xcode_test_results(bundle string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['bundle'] = encode_string_1313(&bundle)
	host_reply := client.host.invoke('run_xcode_test_results', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  The project generators File › New Project offers, in list order. */
// Upstream command: scaffoldCatalog; wire: scaffold_catalog; direct invocation.
pub fn (mut client Commands) scaffold_catalog() ![]GeneratorInfo {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('scaffold_catalog', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_generator_info_3341(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Creates a project, streaming progress through `on_event`, and returns its directory,
// 	 *  trusted. Cancellable with `cancel_request(request)`; a failed or cancelled run leaves nothing.
// 	 */
// Upstream command: scaffoldCreate; wire: scaffold_create; typedError invocation.
pub fn (mut client Commands) scaffold_create(req CreateRequest, request RequestId, on_event Channel[ScaffoldEvent]) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['req'] = encode_create_request_278(&req)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onEvent'] = encode_channel_scaffold_event_3342(&on_event)
	client.channels.register[ScaffoldEvent](on_event, decode_scaffold_event_1073)
	host_reply := client.host.invoke('scaffold_create', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  The first of `base`, `base1`, `base2`, … that names nothing in `location` yet. */
// Upstream command: scaffoldFreeName; wire: scaffold_free_name; typedError invocation.
pub fn (mut client Commands) scaffold_free_name(location string, base string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['location'] = encode_string_1313(&location)
	wire_args['base'] = encode_string_1313(&base)
	host_reply := client.host.invoke('scaffold_free_name', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  The fields a generator's project service adds for `values`; cancellable with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: scaffoldOptions; wire: scaffold_options; typedError invocation.
pub fn (mut client Commands) scaffold_options(generator string, values map[string]string, request RequestId) !CallResult[[]Field] {
	mut wire_args := map[string]json2.Any{}
	wire_args['generator'] = encode_string_1313(&generator)
	wire_args['values'] = encode_map_string_string_1422(&values)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('scaffold_options', wire_args)!
	return typed_error[[]Field](host_reply, decode_field_2003)
}

// /**  The programs a generator needs for `values`, and whether they are installed. */
// Upstream command: scaffoldRequirements; wire: scaffold_requirements; typedError invocation.
pub fn (mut client Commands) scaffold_requirements(generator string, values map[string]string) !CallResult[[]Requirement] {
	mut wire_args := map[string]json2.Any{}
	wire_args['generator'] = encode_string_1313(&generator)
	wire_args['values'] = encode_map_string_string_1422(&values)
	host_reply := client.host.invoke('scaffold_requirements', wire_args)!
	return typed_error[[]Requirement](host_reply, decode_requirement_3343)
}

// /**
// 	 *  Whether a project named `name` cannot be created in `location`: something other than an
// 	 *  empty folder is already there.
// 	 */
// Upstream command: scaffoldTargetTaken; wire: scaffold_target_taken; typedError invocation.
pub fn (mut client Commands) scaffold_target_taken(location string, name string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['location'] = encode_string_1313(&location)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('scaffold_target_taken', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: scopeFiles; wire: scope_files; typedError invocation.
pub fn (mut client Commands) scope_files(pattern string, limit f64) !CallResult[ScopeFiles] {
	mut wire_args := map[string]json2.Any{}
	wire_args['pattern'] = encode_string_1313(&pattern)
	wire_args['limit'] = encode_f64_1312(&limit)
	host_reply := client.host.invoke('scope_files', wire_args)!
	return typed_error[ScopeFiles](host_reply, decode_scope_files_1075)
}

// /**  The project interpreter when it is a Docker or Compose run target's, with its snapshot. */
// Upstream command: sdkContainerPython; wire: sdk_container_python; typedError invocation.
pub fn (mut client Commands) sdk_container_python() !CallResult[NullableSdkContainerPythonResultValue] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('sdk_container_python', wire_args)!
	return typed_error[NullableSdkContainerPythonResultValue](host_reply, decode_nullable_sdk_container_python_result_value_3345)
}

// /**  Copies the container's Python libraries again (after the image changed). */
// Upstream command: sdkContainerPythonRefresh; wire: sdk_container_python_refresh; typedError invocation.
pub fn (mut client Commands) sdk_container_python_refresh() !CallResult[NullableSdkContainerPythonRefreshResultValue] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('sdk_container_python_refresh', wire_args)!
	return typed_error[NullableSdkContainerPythonRefreshResultValue](host_reply, decode_nullable_sdk_container_python_refresh_result_value_3347)
}

// /**  Installed interpreters / toolchains of `kind`; project-local ones first. */
// Upstream command: sdkDetect; wire: sdk_detect; typedError invocation.
pub fn (mut client Commands) sdk_detect(kind SdkKind) !CallResult[[]Sdk] {
	mut wire_args := map[string]json2.Any{}
	wire_args['kind'] = encode_sdk_kind_1077(&kind)
	host_reply := client.host.invoke('sdk_detect', wire_args)!
	return typed_error[[]Sdk](host_reply, decode_sdk_3348)
}

// /**
// 	 *  `flutter --version --machine` of the Flutter SDK at `path`, or of the `flutter` on the
// 	 *  search path when `path` is empty; `None` when there is no Flutter SDK.
// 	 */
// Upstream command: sdkFlutterAt; wire: sdk_flutter_at; typedError invocation.
pub fn (mut client Commands) sdk_flutter_at(path string) !CallResult[NullableSdkFlutterAtResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('sdk_flutter_at', wire_args)!
	return typed_error[NullableSdkFlutterAtResultValue](host_reply, decode_nullable_sdk_flutter_at_result_value_3350)
}

// /**  The JDK whose home is `path`, as the SDK list shows it; `None` when it is no JDK home. */
// Upstream command: sdkJdkAt; wire: sdk_jdk_at; typedError invocation.
pub fn (mut client Commands) sdk_jdk_at(path string) !CallResult[NullableSdkJdkAtResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('sdk_jdk_at', wire_args)!
	return typed_error[NullableSdkJdkAtResultValue](host_reply, decode_nullable_sdk_jdk_at_result_value_3352)
}

// /**  Looks up `names` (bare command names): `node_modules/.bin` above `near`, then the search path. */
// Upstream command: sdkLocateTools; wire: sdk_locate_tools; typedError invocation.
pub fn (mut client Commands) sdk_locate_tools(names []string, near NullableString) !CallResult[LocatedTools] {
	mut wire_args := map[string]json2.Any{}
	wire_args['names'] = encode_string_1323(&names)
	wire_args['near'] = encode_nullable_string_1321(&near)
	host_reply := client.host.invoke('sdk_locate_tools', wire_args)!
	return typed_error[LocatedTools](host_reply, decode_located_tools_752)
}

// /**  The Composer project `path` belongs to, when its dependencies need `composer install`. */
// Upstream command: sdkPhpComposerInstall; wire: sdk_php_composer_install; typedError invocation.
pub fn (mut client Commands) sdk_php_composer_install(path string) !CallResult[NullableSdkPhpComposerInstallResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('sdk_php_composer_install', wire_args)!
	return typed_error[NullableSdkPhpComposerInstallResultValue](host_reply, decode_nullable_sdk_php_composer_install_result_value_3354)
}

// /**  The PHP interpreter chosen in Settings › Languages & Frameworks › PHP; `None`: the `php` on `PATH`. */
// Upstream command: sdkPhpEffective; wire: sdk_php_effective; typedError invocation.
pub fn (mut client Commands) sdk_php_effective() !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('sdk_php_effective', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  The PHP language level of the project `path` belongs to: the effective one and Auto's. */
// Upstream command: sdkPhpLanguageLevel; wire: sdk_php_language_level; typedError invocation.
pub fn (mut client Commands) sdk_php_language_level(path string) !CallResult[PhpLanguageLevels] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('sdk_php_language_level', wire_args)!
	return typed_error[PhpLanguageLevels](host_reply, decode_php_language_levels_862)
}

// /**
// 	 *  The version of the PHP interpreter `php` and of the Xdebug it loads, run in `cwd` (default: the
// 	 *  project root).
// 	 */
// Upstream command: sdkPhpXdebug; wire: sdk_php_xdebug; typedError invocation.
pub fn (mut client Commands) sdk_php_xdebug(php string, cwd NullableString) !CallResult[PhpXdebug] {
	mut wire_args := map[string]json2.Any{}
	wire_args['php'] = encode_string_1313(&php)
	wire_args['cwd'] = encode_nullable_string_1321(&cwd)
	host_reply := client.host.invoke('sdk_php_xdebug', wire_args)!
	return typed_error[PhpXdebug](host_reply, decode_php_xdebug_865)
}

// /**
// 	 *  SDK / library source folders shown under "External Libraries" in the Project view,
// 	 *  with the Maven / Gradle dependency jars of the build model.
// 	 */
// Upstream command: sdkProjectLibraries; wire: sdk_project_libraries; typedError invocation.
pub fn (mut client Commands) sdk_project_libraries(request RequestId, on_groups Channel[[]LibraryGroup]) !CallResult[[]LibraryGroup] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onGroups'] = encode_channel_library_group_3356(&on_groups)
	client.channels.register[[]LibraryGroup](on_groups, decode_library_group_3355)
	host_reply := client.host.invoke('sdk_project_libraries', wire_args)!
	return typed_error[[]LibraryGroup](host_reply, decode_library_group_3355)
}

// /**
// 	 *  Creates a Python environment and streams its output through `on_output`.
// 	 *  With Pipenv, `install_packages` also installs the packages declared in the project's `Pipfile`.
// 	 *  With venv / uv, `system_site_packages` lets the environment see the base interpreter's packages.
// 	 */
// Upstream command: sdkPythonCreateVenv; wire: sdk_python_create_venv; typedError invocation.
pub fn (mut client Commands) sdk_python_create_venv(tool VenvTool, base string, location string, install_packages bool, system_site_packages bool, request RequestId, on_output Channel[string]) !CallResult[Sdk] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tool'] = encode_venv_tool_1261(&tool)
	wire_args['base'] = encode_string_1313(&base)
	wire_args['location'] = encode_string_1313(&location)
	wire_args['installPackages'] = encode_bool_1319(&install_packages)
	wire_args['systemSitePackages'] = encode_bool_1319(&system_site_packages)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('sdk_python_create_venv', wire_args)!
	return typed_error[Sdk](host_reply, decode_sdk_1076)
}

// /**  The interpreter the project uses: the configured one, else its virtualenv. */
// Upstream command: sdkPythonEffective; wire: sdk_python_effective; typedError invocation.
pub fn (mut client Commands) sdk_python_effective(near NullableString) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['near'] = encode_nullable_string_1321(&near)
	host_reply := client.host.invoke('sdk_python_effective', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  The environments the window's project defines for Hatch, `default` first (hatch must be on PATH). */
// Upstream command: sdkPythonHatchEnvs; wire: sdk_python_hatch_envs; typedError invocation.
pub fn (mut client Commands) sdk_python_hatch_envs(request RequestId) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('sdk_python_hatch_envs', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  An existing Python executable or virtualenv folder as an SDK; `None` if Python cannot run. */
// Upstream command: sdkPythonInterpreter; wire: sdk_python_interpreter; typedError invocation.
pub fn (mut client Commands) sdk_python_interpreter(path string) !CallResult[NullableSdkPythonInterpreterResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('sdk_python_interpreter', wire_args)!
	return typed_error[NullableSdkPythonInterpreterResultValue](host_reply, decode_nullable_sdk_python_interpreter_result_value_3358)
}

// /**  A package index other than PyPI that installing from `python` uses; `None` for PyPI. */
// Upstream command: sdkPythonPackageIndex; wire: sdk_python_package_index; typedError invocation.
pub fn (mut client Commands) sdk_python_package_index(python string, request RequestId) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['python'] = encode_string_1313(&python)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('sdk_python_package_index', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// Upstream command: sdkPythonPackages; wire: sdk_python_packages; typedError invocation.
pub fn (mut client Commands) sdk_python_packages(python string, outdated bool, request RequestId) !CallResult[[]PythonPackage] {
	mut wire_args := map[string]json2.Any{}
	wire_args['python'] = encode_string_1313(&python)
	wire_args['outdated'] = encode_bool_1319(&outdated)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('sdk_python_packages', wire_args)!
	return typed_error[[]PythonPackage](host_reply, decode_python_package_1662)
}

// /**
// 	 *  Installs (`uninstall = false`, in editable mode with `editable`) or removes a package; output
// 	 *  streams through `on_output`.
// 	 */
// Upstream command: sdkPythonPip; wire: sdk_python_pip; typedError invocation.
pub fn (mut client Commands) sdk_python_pip(python string, requirement string, uninstall bool, upgrade bool, editable bool, request RequestId, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['python'] = encode_string_1313(&python)
	wire_args['requirement'] = encode_string_1313(&requirement)
	wire_args['uninstall'] = encode_bool_1319(&uninstall)
	wire_args['upgrade'] = encode_bool_1319(&upgrade)
	wire_args['editable'] = encode_bool_1319(&editable)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('sdk_python_pip', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The Python interpreters of the recently opened projects, each with its project. */
// Upstream command: sdkPythonProjectInterpreters; wire: sdk_python_project_interpreters; typedError invocation.
pub fn (mut client Commands) sdk_python_project_interpreters() !CallResult[[]ProjectInterpreter] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('sdk_python_project_interpreters', wire_args)!
	return typed_error[[]ProjectInterpreter](host_reply, decode_project_interpreter_3359)
}

// /**  `sys.path` of the interpreter `python`, for All Interpreters › Show Paths. */
// Upstream command: sdkPythonSysPath; wire: sdk_python_sys_path; typedError invocation.
pub fn (mut client Commands) sdk_python_sys_path(python string, request RequestId) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['python'] = encode_string_1313(&python)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('sdk_python_sys_path', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  For each folder added to an interpreter's paths, why it stays off the import path
// 	 *  (`None`: it is used). The folders may not be saved yet.
// 	 */
// Upstream command: sdkPythonUserPathProblems; wire: sdk_python_user_path_problems; typedError invocation.
pub fn (mut client Commands) sdk_python_user_path_problems(paths []string) !CallResult[[]NullableUserPathProblem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('sdk_python_user_path_problems', wire_args)!
	return typed_error[[]NullableUserPathProblem](host_reply, decode_nullable_user_path_problem_3361)
}

// /**
// 	 *  Find in Files. Results stream through `on_event`; ends with `Done`.
// 	 *  Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: searchStart; wire: search_start; typedError invocation.
pub fn (mut client Commands) search_start(request RequestId, query SearchQuery, on_event Channel[SearchEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['query'] = encode_search_query_1080(&query)
	wire_args['onEvent'] = encode_channel_search_event_3362(&on_event)
	client.channels.register[SearchEvent](on_event, decode_search_event_1079)
	host_reply := client.host.invoke('search_start', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Validates a query (e.g. regex syntax) while the user types. */
// Upstream command: searchValidate; wire: search_validate; typedError invocation.
pub fn (mut client Commands) search_validate(query SearchQuery) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_search_query_1080(&query)
	host_reply := client.host.invoke('search_validate', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Replaces the project groups; returns them as saved (names trimmed and unique, each
// 	 *  project in one group, only recent projects).
// 	 */
// Upstream command: setRecentProjectGroups; wire: set_recent_project_groups; typedError invocation.
pub fn (mut client Commands) set_recent_project_groups(groups []RecentProjectGroup) !CallResult[[]RecentProjectGroup] {
	mut wire_args := map[string]json2.Any{}
	wire_args['groups'] = encode_recent_project_group_3318(&groups)
	host_reply := client.host.invoke('set_recent_project_groups', wire_args)!
	return typed_error[[]RecentProjectGroup](host_reply, decode_recent_project_group_3318)
}

// /**
// 	 *  File › Manage IDE Settings › Export Settings…: the global settings plus the
// 	 *  frontend's IDE-level `storage` (live / file templates, macros) to `path`.
// 	 */
// Upstream command: settingsExport; wire: settings_export; typedError invocation.
pub fn (mut client Commands) settings_export(path string, storage map[string]string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['storage'] = encode_map_string_string_1422(&storage)
	host_reply := client.host.invoke('settings_export', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Effective settings for the window's project, or global settings without one. */
// Upstream command: settingsGet; wire: settings_get; direct invocation.
pub fn (mut client Commands) settings_get() !SettingsSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('settings_get', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_settings_serialize_1110(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Defaults plus the global layer, without any project's values: what new
// 	 *  projects (and projects without their own value) get.
// 	 */
// Upstream command: settingsGetGlobal; wire: settings_get_global; direct invocation.
pub fn (mut client Commands) settings_get_global() !SettingsSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('settings_get_global', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_settings_serialize_1110(&(host_reply.value)) or { return err }
}

// /**  Import Settings…: replaces the global settings with the file's; every window re-reads them. */
// Upstream command: settingsImport; wire: settings_import; typedError invocation.
pub fn (mut client Commands) settings_import(path string) !CallResult[SettingsImportSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('settings_import', wire_args)!
	return typed_error[SettingsImportSerialize](host_reply, decode_settings_import_serialize_1098)
}

// /**  The settings folders of the JetBrains IDEs installed for this user, to import from. */
// Upstream command: settingsListJetbrainsIdes; wire: settings_list_jetbrains_ides; typedError invocation.
pub fn (mut client Commands) settings_list_jetbrains_ides() !CallResult[[]InstalledIdeSettings] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('settings_list_jetbrains_ides', wire_args)!
	return typed_error[[]InstalledIdeSettings](host_reply, decode_installed_ide_settings_3363)
}

// /**
// 	 *  Import Settings… with a JetBrains `settings.zip` or an IDE's settings folder: reads it; the
// 	 *  frontend maps and applies it.
// 	 */
// Upstream command: settingsReadJetbrains; wire: settings_read_jetbrains; typedError invocation.
pub fn (mut client Commands) settings_read_jetbrains(path string) !CallResult[JetBrainsSettings] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('settings_read_jetbrains', wire_args)!
	return typed_error[JetBrainsSettings](host_reply, decode_jet_brains_settings_689)
}

// /**
// 	 *  The removed built-in theme id a settings file of this window still names, if any:
// 	 *  `settings_get` reports the built-in that stands in for it, so the notice about
// 	 *  a theme that moved to a plugin can address the installs it concerns.
// 	 */
// Upstream command: settingsRemovedTheme; wire: settings_removed_theme; direct invocation.
pub fn (mut client Commands) settings_removed_theme() !NullableString {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('settings_removed_theme', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_string_1321(&(host_reply.value)) or { return err }
}

// /**
// 	 *  `value` is JSON text, e.g. `14` or `"dark"`. Every window (for a project
// 	 *  value: that project's windows) is told (`IdeEvent::SettingsChanged`) so it
// 	 *  re-reads its effective settings.
// 	 */
// Upstream command: settingsSet; wire: settings_set; typedError invocation.
pub fn (mut client Commands) settings_set(scope SettingsScope, key string, value string) !CallResult[SettingsSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['scope'] = encode_settings_scope_1099(&scope)
	wire_args['key'] = encode_string_1313(&key)
	wire_args['value'] = encode_string_1313(&value)
	host_reply := client.host.invoke('settings_set', wire_args)!
	return typed_error[SettingsSerialize](host_reply, decode_settings_serialize_1110)
}

// /**  Whether the settings differ from what this computer last synced (no network). */
// Upstream command: settingsSyncHasLocalChanges; wire: settings_sync_has_local_changes; typedError invocation.
pub fn (mut client Commands) settings_sync_has_local_changes(storage map[string]map[string]string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['storage'] = encode_map_string_map_string_string_1465(&storage)
	host_reply := client.host.invoke('settings_sync_has_local_changes', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Settings › Settings Sync › Sync Now, or an automatic sync. `storage`: the frontend's syncable
// 	 *  entries by category. `interactive`: whether git may ask for credentials.
// 	 */
// Upstream command: settingsSyncNow; wire: settings_sync_now; typedError invocation.
pub fn (mut client Commands) settings_sync_now(storage map[string]map[string]string, mode SettingsSyncNowMode, interactive bool) !CallResult[SettingsSyncOutcomeSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['storage'] = encode_map_string_map_string_string_1465(&storage)
	wire_args['mode'] = encode_settings_sync_now_mode_3364(&mode)
	wire_args['interactive'] = encode_bool_1319(&interactive)
	host_reply := client.host.invoke('settings_sync_now', wire_args)!
	return typed_error[SettingsSyncOutcomeSerialize](host_reply, decode_settings_sync_outcome_serialize_1103)
}

// /**  When a balloon is shown and OpenIDEA is unfocused, mirror it to the OS. */
// Upstream command: showSystemNotification; wire: show_system_notification; typedError invocation.
pub fn (mut client Commands) show_system_notification(title string, body string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['title'] = encode_string_1313(&title)
	wire_args['body'] = encode_string_1313(&body)
	host_reply := client.host.invoke('show_system_notification', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Misspelt words in the comments, string literals and declared names of
// 	 *  `doc` that `scope` includes (all of its text for prose). Cancel with
// 	 *  `cancel_request(request)`.
// 	 */
// Upstream command: spellCheck; wire: spell_check; typedError invocation.
pub fn (mut client Commands) spell_check(doc DocId, scope SpellScope, request RequestId) !CallResult[[]Typo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['scope'] = encode_spell_scope_1126(&scope)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('spell_check', wire_args)!
	return typed_error[[]Typo](host_reply, decode_typo_3366)
}

// /**
// 	 *  Appends `word` to the custom dictionary `dictionary` (a
// 	 *  `spelling.customDictionaries` entry: `~/…` from home, relative from the
// 	 *  project root) and reports which file was written, creating it when missing.
// 	 *  A Hunspell `.dic` with a `.aff` beside it keeps its word count line current;
// 	 *  the speller picks the change up through its own mtime cache.
// 	 */
// Upstream command: spellSaveToDictionary; wire: spell_save_to_dictionary; typedError invocation.
pub fn (mut client Commands) spell_save_to_dictionary(dictionary string, word string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['dictionary'] = encode_string_1313(&dictionary)
	wire_args['word'] = encode_string_1313(&word)
	host_reply := client.host.invoke('spell_save_to_dictionary', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Replacements for a misspelt `word`, best first (Typo › Change to…). */
// Upstream command: spellSuggest; wire: spell_suggest; typedError invocation.
pub fn (mut client Commands) spell_suggest(word string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['word'] = encode_string_1313(&word)
	host_reply := client.host.invoke('spell_suggest', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**  Spring Web mapping sources for the request-path index of Search Everywhere. */
// Upstream command: springRouteSources; wire: spring_route_sources; typedError invocation.
pub fn (mut client Commands) spring_route_sources() !CallResult[[]RouteSource] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('spring_route_sources', wire_args)!
	return typed_error[[]RouteSource](host_reply, decode_route_source_3317)
}

// /**  Answers an `IdeEvent::Askpass` prompt (`None`: cancelled); every window drops it. */
// Upstream command: sshAskpassAnswer; wire: ssh_askpass_answer; direct invocation.
pub fn (mut client Commands) ssh_askpass_answer(id f64, answer NullableString, remember bool) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	wire_args['answer'] = encode_nullable_string_1321(&answer)
	wire_args['remember'] = encode_bool_1319(&remember)
	host_reply := client.host.invoke('ssh_askpass_answer', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Ids of the configurations with an open connection. */
// Upstream command: sshConnected; wire: ssh_connected; direct invocation.
pub fn (mut client Commands) ssh_connected() ![]string {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('ssh_connected', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_string_1323(&(host_reply.value)) or { return err }
}

// Upstream command: sshDisconnect; wire: ssh_disconnect; direct invocation.
pub fn (mut client Commands) ssh_disconnect(id string) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('ssh_disconnect', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  `Some` means legacy credentials remain in plaintext on this host. */
// Upstream command: sshLegacyPasswords; wire: ssh_legacy_passwords; typedError invocation.
pub fn (mut client Commands) ssh_legacy_passwords(action LegacyPasswordAction) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['action'] = encode_legacy_password_action_736(&action)
	host_reply := client.host.invoke('ssh_legacy_passwords', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Whether connecting with configuration `id` needs a password first. */
// Upstream command: sshNeedsSecret; wire: ssh_needs_secret; typedError invocation.
pub fn (mut client Commands) ssh_needs_secret(id string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('ssh_needs_secret', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**
// 	 *  Tools › Start SSH Session: a shell on configuration `id` in a terminal tab, through the
// 	 *  built-in client with the configuration's saved credentials.
// 	 */
// Upstream command: sshOpenTerminal; wire: ssh_open_terminal; typedError invocation.
pub fn (mut client Commands) ssh_open_terminal(id string, cols f64, rows f64, on_output Channel[string]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('ssh_open_terminal', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// /**  Whether a password is saved under `key` (an FTP deployment server's). */
// Upstream command: sshPasswordSaved; wire: ssh_password_saved; direct invocation.
pub fn (mut client Commands) ssh_password_saved(key string) !bool {
	mut wire_args := map[string]json2.Any{}
	wire_args['key'] = encode_string_1313(&key)
	host_reply := client.host.invoke('ssh_password_saved', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**  Remembers the password / passphrase of configuration `id` (`None` forgets it). */
// Upstream command: sshSetSecret; wire: ssh_set_secret; direct invocation.
pub fn (mut client Commands) ssh_set_secret(id string, secret NullableString, save bool) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['secret'] = encode_nullable_string_1321(&secret)
	wire_args['save'] = encode_bool_1319(&save)
	host_reply := client.host.invoke('ssh_set_secret', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**  Test Connection: connects with `config` as edited (not necessarily saved). */
// Upstream command: sshTest; wire: ssh_test; typedError invocation.
pub fn (mut client Commands) ssh_test(config SshConfiguration, secret NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['config'] = encode_ssh_configuration_1131(&config)
	wire_args['secret'] = encode_nullable_string_1321(&secret)
	host_reply := client.host.invoke('ssh_test', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Trusts the host key that failed the last connection of configuration `id`. */
// Upstream command: sshTrustHost; wire: ssh_trust_host; typedError invocation.
pub fn (mut client Commands) ssh_trust_host(id string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('ssh_trust_host', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Languages Search Structurally supports (those with a bundled grammar). */
// Upstream command: structuralLanguages; wire: structural_languages; typedError invocation.
pub fn (mut client Commands) structural_languages() !CallResult[[]StructuralLanguage] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('structural_languages', wire_args)!
	return typed_error[[]StructuralLanguage](host_reply, decode_structural_language_3367)
}

// /**
// 	 *  Search Structurally over `scope`; files with matches stream through
// 	 *  `on_event`, ending with `Done`. With a replacement, matches carry their
// 	 *  replacement text (applied by the UI as a workspace edit).
// 	 */
// Upstream command: structuralSearch; wire: structural_search; typedError invocation.
pub fn (mut client Commands) structural_search(request RequestId, scope SearchScope, query StructuralQuery, on_event Channel[StructuralEvent]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['scope'] = encode_search_scope_1081(&scope)
	wire_args['query'] = encode_structural_query_1167(&query)
	wire_args['onEvent'] = encode_channel_structural_event_3368(&on_event)
	client.channels.register[StructuralEvent](on_event, decode_structural_event_1163)
	host_reply := client.host.invoke('structural_search', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Checks a structural search template (and language) while the user types. */
// Upstream command: structuralValidate; wire: structural_validate; typedError invocation.
pub fn (mut client Commands) structural_validate(query StructuralQuery) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['query'] = encode_structural_query_1167(&query)
	host_reply := client.host.invoke('structural_validate', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  `ERROR` / `MISSING` nodes (e.g. a missing `;`) in document order. */
// Upstream command: syntaxErrors; wire: syntax_errors; typedError invocation.
pub fn (mut client Commands) syntax_errors(doc DocId, request NullableF64) !CallResult[SyntaxErrors] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_errors', wire_args)!
	return typed_error[SyntaxErrors](host_reply, decode_syntax_errors_1184)
}

// /**
// 	 *  The expression a selection denotes (exact or minimally enclosing), with its
// 	 *  statement, block and caret candidates.
// 	 */
// Upstream command: syntaxExpressionAt; wire: syntax_expression_at; typedError invocation.
pub fn (mut client Commands) syntax_expression_at(doc DocId, range Range, request NullableF64) !CallResult[ExpressionAt] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_range_980(&range)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_expression_at', wire_args)!
	return typed_error[ExpressionAt](host_reply, decode_expression_at_485)
}

// /**  Identifier tokens spelled `name` in a document, excluding comments and strings. */
// Upstream command: syntaxIdentifiers; wire: syntax_identifiers; typedError invocation.
pub fn (mut client Commands) syntax_identifiers(doc DocId, name string, request NullableF64) !CallResult[[]IdentifierOccurrence] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_identifiers', wire_args)!
	return typed_error[[]IdentifierOccurrence](host_reply, decode_identifier_occurrence_1976)
}

// /**
// 	 *  [`syntax_identifiers`] over files (open buffers win over disk); files
// 	 *  without occurrences or without a grammar are left out. Cancellable.
// 	 */
// Upstream command: syntaxIdentifiersInFiles; wire: syntax_identifiers_in_files; typedError invocation.
pub fn (mut client Commands) syntax_identifiers_in_files(paths []string, name string, request RequestId) !CallResult[[]FileIdentifiers] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('syntax_identifiers_in_files', wire_args)!
	return typed_error[[]FileIdentifiers](host_reply, decode_file_identifiers_3369)
}

// /**
// 	 *  Scope analysis of the identifier at `pos`: its local definition and
// 	 *  references, or why it is not a local.
// 	 */
// Upstream command: syntaxLocals; wire: syntax_locals; typedError invocation.
pub fn (mut client Commands) syntax_locals(doc DocId, pos Pos, request NullableF64) !CallResult[Locals] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_locals', wire_args)!
	return typed_error[Locals](host_reply, decode_locals_750)
}

// /**  The smallest named node covering `range`, with its ancestors (parent first). */
// Upstream command: syntaxNodeAt; wire: syntax_node_at; typedError invocation.
pub fn (mut client Commands) syntax_node_at(doc DocId, range Range, request NullableF64) !CallResult[NullableSyntaxNodeAtResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['range'] = encode_range_980(&range)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_node_at', wire_args)!
	return typed_error[NullableSyntaxNodeAtResultValue](host_reply, decode_nullable_syntax_node_at_result_value_3371)
}

// /**
// 	 *  Extend Selection chain plus statement / declaration ranges at `pos`
// 	 *  (Move Statement, Complete Statement for languages without a Lezer grammar).
// 	 */
// Upstream command: syntaxStructuralRanges; wire: syntax_structural_ranges; typedError invocation.
pub fn (mut client Commands) syntax_structural_ranges(doc DocId, pos Pos, request NullableF64) !CallResult[StructuralRanges] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	wire_args['request'] = encode_nullable_f64_1326(&request)
	host_reply := client.host.invoke('syntax_structural_ranges', wire_args)!
	return typed_error[StructuralRanges](host_reply, decode_structural_ranges_1168)
}

// /**
// 	 *  What the structure service supports for a language (`tree`: every query,
// 	 *  `locals`: scope analysis).
// 	 */
// Upstream command: syntaxSupport; wire: syntax_support; typedError invocation.
pub fn (mut client Commands) syntax_support(language LanguageId) !CallResult[StructureSupport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['language'] = encode_language_id_723(&language)
	host_reply := client.host.invoke('syntax_support', wire_args)!
	return typed_error[StructureSupport](host_reply, decode_structure_support_1170)
}

// /**
// 	 *  Every installed family, sorted, each flagged monospaced or not. Read on
// 	 *  first use (off the command threads), cached, and re-queried on `refresh`.
// 	 */
// Upstream command: systemFontFamilies; wire: system_font_families; typedError invocation.
pub fn (mut client Commands) system_font_families(refresh bool) !CallResult[[]FontFamily] {
	mut wire_args := map[string]json2.Any{}
	wire_args['refresh'] = encode_bool_1319(&refresh)
	host_reply := client.host.invoke('system_font_families', wire_args)!
	return typed_error[[]FontFamily](host_reply, decode_font_family_3372)
}

// /**
// 	 *  Reports which of `combos` (single-stroke `Alt+Shift+R`-style bindings) are
// 	 *  already registered to another app. Empty everywhere but Windows.
// 	 */
// Upstream command: systemProbeHotkeys; wire: system_probe_hotkeys; typedError invocation.
pub fn (mut client Commands) system_probe_hotkeys(combos []string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['combos'] = encode_string_1323(&combos)
	host_reply := client.host.invoke('system_probe_hotkeys', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Reattaches to an existing terminal session `id`, returning its buffered output
// 	 *  and streaming subsequent chunks to `on_output`.
// 	 */
// Upstream command: termAttach; wire: term_attach; typedError invocation.
pub fn (mut client Commands) term_attach(id TerminalId, cols f64, rows f64, on_output Channel[string]) !CallResult[TerminalAttach] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('term_attach', wire_args)!
	return typed_error[TerminalAttach](host_reply, decode_terminal_attach_1190)
}

// /**  Installed shells for the Terminal's "New Predefined Session" menu. */
// Upstream command: termAvailableShells; wire: term_available_shells; direct invocation.
pub fn (mut client Commands) term_available_shells() ![]string {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('term_available_shells', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_string_1323(&(host_reply.value)) or { return err }
}

// /**  Shell used when Settings › Terminal › Shell path is empty. */
// Upstream command: termDefaultShell; wire: term_default_shell; direct invocation.
pub fn (mut client Commands) term_default_shell() !string {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('term_default_shell', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_string_1313(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Whether the session is running a command (closing its tab asks first). A
// 	 *  `tcgetpgrp` or one process snapshot: async only to stay off the main thread.
// 	 */
// Upstream command: termIsBusy; wire: term_is_busy; typedError invocation.
pub fn (mut client Commands) term_is_busy(id TerminalId) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	host_reply := client.host.invoke('term_is_busy', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: termKill; wire: term_kill; typedError invocation.
pub fn (mut client Commands) term_kill(id TerminalId) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	host_reply := client.host.invoke('term_kill', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Live terminal sessions of this window, for reattaching after a reconnect. */
// Upstream command: termList; wire: term_list; direct invocation.
pub fn (mut client Commands) term_list() ![]TerminalSessionInfo {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('term_list', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_terminal_session_info_3373(&(host_reply.value)) or { return err }
}

// Upstream command: termResize; wire: term_resize; typedError invocation.
pub fn (mut client Commands) term_resize(id TerminalId, cols f64, rows f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	wire_args['cols'] = encode_f64_1312(&cols)
	wire_args['rows'] = encode_f64_1312(&rows)
	host_reply := client.host.invoke('term_resize', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Async to stay off the main thread: forking the IDE (its whole address space)
// 	 *  to start the shell takes tens of milliseconds, a frozen UI if run there.
// 	 */
// Upstream command: termSpawn; wire: term_spawn; typedError invocation.
pub fn (mut client Commands) term_spawn(options TerminalOptions, on_output Channel[string]) !CallResult[TerminalInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['options'] = encode_terminal_options_1194(&options)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('term_spawn', wire_args)!
	return typed_error[TerminalInfo](host_reply, decode_terminal_info_1193)
}

// Upstream command: termStoreImage; wire: term_store_image; typedError invocation.
pub fn (mut client Commands) term_store_image(id TerminalId, data IpcBytes, mime string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	wire_args['data'] = encode_ipc_bytes_679(&data)
	wire_args['mime'] = encode_string_1313(&mime)
	host_reply := client.host.invoke('term_store_image', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: termWrite; wire: term_write; typedError invocation.
pub fn (mut client Commands) term_write(id TerminalId, data string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_terminal_id_1192(&id)
	wire_args['data'] = encode_string_1313(&data)
	host_reply := client.host.invoke('term_write', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Installs (or reinstalls) a tool into `<app-data>/tools`, streaming output through
// 	 *  `on_event`. Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: toolsInstall; wire: tools_install; typedError invocation.
pub fn (mut client Commands) tools_install(name string, request RequestId, on_event Channel[InstallEvent]) !CallResult[ToolInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onEvent'] = encode_channel_install_event_3105(&on_event)
	client.channels.register[InstallEvent](on_event, decode_install_event_665)
	host_reply := client.host.invoke('tools_install', wire_args)!
	return typed_error[ToolInfo](host_reply, decode_tool_info_1222)
}

// /**  Status of every known language server / debug adapter and the languages using it. */
// Upstream command: toolsList; wire: tools_list; typedError invocation.
pub fn (mut client Commands) tools_list() !CallResult[[]ToolInfo] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('tools_list', wire_args)!
	return typed_error[[]ToolInfo](host_reply, decode_tool_info_3374)
}

// /**  Removes a tool the IDE installed. */
// Upstream command: toolsUninstall; wire: tools_uninstall; typedError invocation.
pub fn (mut client Commands) tools_uninstall(name string) !CallResult[ToolInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('tools_uninstall', wire_args)!
	return typed_error[ToolInfo](host_reply, decode_tool_info_1222)
}

// /**
// 	 *  Newer versions of the tools the IDE installed (release downloads and npm packages).
// 	 *  Cancel with `cancel_request(request)`.
// 	 */
// Upstream command: toolsUpdates; wire: tools_updates; typedError invocation.
pub fn (mut client Commands) tools_updates(request RequestId) !CallResult[[]ToolUpdate] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('tools_updates', wire_args)!
	return typed_error[[]ToolUpdate](host_reply, decode_tool_update_3375)
}

// Upstream command: undoWorkspaceEdit; wire: undo_workspace_edit; typedError invocation.
pub fn (mut client Commands) undo_workspace_edit(id f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_f64_1312(&id)
	host_reply := client.host.invoke('undo_workspace_edit', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsAcceptConflictSide; wire: vcs_accept_conflict_side; typedError invocation.
pub fn (mut client Commands) vcs_accept_conflict_side(paths []string, side ConflictSide) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['side'] = encode_conflict_side_257(&side)
	host_reply := client.host.invoke('vcs_accept_conflict_side', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsAddToIgnore; wire: vcs_add_to_ignore; typedError invocation.
pub fn (mut client Commands) vcs_add_to_ignore(paths []string, destination IgnoreDestination) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['destination'] = encode_ignore_destination_634(&destination)
	host_reply := client.host.invoke('vcs_add_to_ignore', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsAddWorktree; wire: vcs_add_worktree; typedError invocation.
pub fn (mut client Commands) vcs_add_worktree(repo NullableString, path string, commitish string, new_branch NullableString, copy_config NullableBool, setup NullableVcsAddWorktreeSetupValue) !CallResult[WorktreeCreation] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['commitish'] = encode_string_1313(&commitish)
	wire_args['newBranch'] = encode_nullable_string_1321(&new_branch)
	wire_args['copyConfig'] = encode_nullable_bool_1350(&copy_config)
	wire_args['setup'] = encode_nullable_vcs_add_worktree_setup_value_3377(&setup)
	host_reply := client.host.invoke('vcs_add_worktree', wire_args)!
	return typed_error[WorktreeCreation](host_reply, decode_worktree_creation_1300)
}

// Upstream command: vcsApplyMappedPatch; wire: vcs_apply_mapped_patch; typedError invocation.
pub fn (mut client Commands) vcs_apply_mapped_patch(repo NullableString, base NullableString, patch string, paths NullableArrayString, mappings []PatchPathMapping) !CallResult[ProjectPatchOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['base'] = encode_nullable_string_1321(&base)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	wire_args['mappings'] = encode_patch_path_mapping_2474(&mappings)
	host_reply := client.host.invoke('vcs_apply_mapped_patch', wire_args)!
	return typed_error[ProjectPatchOutcome](host_reply, decode_project_patch_outcome_939)
}

// Upstream command: vcsApplyPatch; wire: vcs_apply_patch; typedError invocation.
pub fn (mut client Commands) vcs_apply_patch(repo NullableString, patch string, paths NullableArrayString) !CallResult[ApplyOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	host_reply := client.host.invoke('vcs_apply_patch', wire_args)!
	return typed_error[ApplyOutcome](host_reply, decode_apply_outcome_129)
}

// Upstream command: vcsApplyProjectPatch; wire: vcs_apply_project_patch; typedError invocation.
pub fn (mut client Commands) vcs_apply_project_patch(base string, patch string, paths NullableArrayString) !CallResult[ProjectPatchOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['base'] = encode_string_1313(&base)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	host_reply := client.host.invoke('vcs_apply_project_patch', wire_args)!
	return typed_error[ProjectPatchOutcome](host_reply, decode_project_patch_outcome_939)
}

// Upstream command: vcsBlame; wire: vcs_blame; typedError invocation.
pub fn (mut client Commands) vcs_blame(path string, text NullableString, revision NullableString) !CallResult[[]BlameLineSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_nullable_string_1321(&text)
	wire_args['revision'] = encode_nullable_string_1321(&revision)
	host_reply := client.host.invoke('vcs_blame', wire_args)!
	return typed_error[[]BlameLineSerialize](host_reply, decode_blame_line_serialize_3378)
}

// /**
// 	 *  History for Selection: commits that changed `lines` (0-based, inclusive) of `path`'s
// 	 *  editor text. Cancellable with `cancel_request(request)`.
// 	 */
// Upstream command: vcsBlockHistory; wire: vcs_block_history; typedError invocation.
pub fn (mut client Commands) vcs_block_history(request RequestId, path string, text NullableString, lines VcsBlockHistoryLines) !CallResult[BlockHistory] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_nullable_string_1321(&text)
	wire_args['lines'] = encode_vcs_block_history_lines_3379(&lines)
	host_reply := client.host.invoke('vcs_block_history', wire_args)!
	return typed_error[BlockHistory](host_reply, decode_block_history_146)
}

// /**  Diffs for up to four revisions of a selection history, walking from `anchor` with `--skip`. */
// Upstream command: vcsBlockHistoryRevisions; wire: vcs_block_history_revisions; typedError invocation.
pub fn (mut client Commands) vcs_block_history_revisions(request RequestId, path string, anchor BlockHistoryAnchor, index f64, commits []string) !CallResult[[]BlockRevision] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['anchor'] = encode_block_history_anchor_147(&anchor)
	wire_args['index'] = encode_f64_1312(&index)
	wire_args['commits'] = encode_string_1323(&commits)
	host_reply := client.host.invoke('vcs_block_history_revisions', wire_args)!
	return typed_error[[]BlockRevision](host_reply, decode_block_revision_1519)
}

// /**  The diffs of up to four revisions read from their spots ([`Repo::block_history_revisions_at`]). */
// Upstream command: vcsBlockHistoryRevisionsAt; wire: vcs_block_history_revisions_at; typedError invocation.
pub fn (mut client Commands) vcs_block_history_revisions_at(request RequestId, path string, spots []BlockRevisionSpot) !CallResult[[]BlockRevision] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['spots'] = encode_block_revision_spot_3380(&spots)
	host_reply := client.host.invoke('vcs_block_history_revisions_at', wire_args)!
	return typed_error[[]BlockRevision](host_reply, decode_block_revision_1519)
}

// /**
// 	 *  History for Selection summary: revision headers plus the initial diff batch
// 	 *  (or all diffs for small selections/histories). Cancellable with `cancel_request(request)`.
// 	 */
// Upstream command: vcsBlockHistorySummary; wire: vcs_block_history_summary; typedError invocation.
pub fn (mut client Commands) vcs_block_history_summary(request RequestId, path string, text NullableString, lines VcsBlockHistorySummaryLines) !CallResult[BlockHistorySummary] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['text'] = encode_nullable_string_1321(&text)
	wire_args['lines'] = encode_vcs_block_history_summary_lines_3381(&lines)
	host_reply := client.host.invoke('vcs_block_history_summary', wire_args)!
	return typed_error[BlockHistorySummary](host_reply, decode_block_history_summary_148)
}

// Upstream command: vcsBranchInfo; wire: vcs_branch_info; typedError invocation.
pub fn (mut client Commands) vcs_branch_info(repo NullableString) !CallResult[BranchInfoSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_branch_info', wire_args)!
	return typed_error[BranchInfoSerialize](host_reply, decode_branch_info_serialize_159)
}

// Upstream command: vcsBranches; wire: vcs_branches; typedError invocation.
pub fn (mut client Commands) vcs_branches(repo NullableString) !CallResult[[]Branch] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_branches', wire_args)!
	return typed_error[[]Branch](host_reply, decode_branch_3382)
}

// Upstream command: vcsChangelistsLoad; wire: vcs_changelists_load; typedError invocation.
pub fn (mut client Commands) vcs_changelists_load() !CallResult[ChangelistState] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_changelists_load', wire_args)!
	return typed_error[ChangelistState](host_reply, decode_changelist_state_194)
}

// Upstream command: vcsChangelistsSave; wire: vcs_changelists_save; typedError invocation.
pub fn (mut client Commands) vcs_changelists_save(changelists ChangelistState) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['changelists'] = encode_changelist_state_194(&changelists)
	host_reply := client.host.invoke('vcs_changelists_save', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsCheckIncoming; wire: vcs_check_incoming; typedError invocation.
pub fn (mut client Commands) vcs_check_incoming(repo string, request RequestId) !CallResult[IncomingRefsReport] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_check_incoming', wire_args)!
	return typed_error[IncomingRefsReport](host_reply, decode_incoming_refs_report_639)
}

// Upstream command: vcsCheckout; wire: vcs_checkout; typedError invocation.
pub fn (mut client Commands) vcs_checkout(repo NullableString, branch string, create bool, options NullableVcsCheckoutOptionsValue, shelf_batch NullableString) !CallResult[CheckoutOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branch'] = encode_string_1313(&branch)
	wire_args['create'] = encode_bool_1319(&create)
	wire_args['options'] = encode_nullable_vcs_checkout_options_value_3384(&options)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	host_reply := client.host.invoke('vcs_checkout', wire_args)!
	return typed_error[CheckoutOutcome](host_reply, decode_checkout_outcome_199)
}

// Upstream command: vcsCheckoutAffectedFiles; wire: vcs_checkout_affected_files; typedError invocation.
pub fn (mut client Commands) vcs_checkout_affected_files(repositories []IpcPath, branch string) !CallResult[[]VcsCheckoutAffectedFilesResultItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repositories'] = encode_ipc_path_1367(&repositories)
	wire_args['branch'] = encode_string_1313(&branch)
	host_reply := client.host.invoke('vcs_checkout_affected_files', wire_args)!
	return typed_error[[]VcsCheckoutAffectedFilesResultItem](host_reply, decode_vcs_checkout_affected_files_result_item_3386)
}

// /**  Clones a repository (Get from VCS). Works without an open project. */
// Upstream command: vcsClone; wire: vcs_clone; typedError invocation.
pub fn (mut client Commands) vcs_clone(request RequestId, url string, dest string, depth NullableF64, on_output Channel[string]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['url'] = encode_string_1313(&url)
	wire_args['dest'] = encode_string_1313(&dest)
	wire_args['depth'] = encode_nullable_f64_1326(&depth)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('vcs_clone', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsCommit; wire: vcs_commit; typedError invocation.
pub fn (mut client Commands) vcs_commit(repo NullableString, message string, options CommitOptionsDeserialize) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['message'] = encode_string_1313(&message)
	wire_args['options'] = encode_commit_options_deserialize_230(&options)
	host_reply := client.host.invoke('vcs_commit', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: vcsCommitCrlfPaths; wire: vcs_commit_crlf_paths; typedError invocation.
pub fn (mut client Commands) vcs_commit_crlf_paths(repo string, paths []string, options CommitOptionsDeserialize, request RequestId) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['options'] = encode_commit_options_deserialize_230(&options)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_commit_crlf_paths', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsCommitFiles; wire: vcs_commit_files; typedError invocation.
pub fn (mut client Commands) vcs_commit_files(repo NullableString, commit string) !CallResult[[]ChangedFile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commit'] = encode_string_1313(&commit)
	host_reply := client.host.invoke('vcs_commit_files', wire_args)!
	return typed_error[[]ChangedFile](host_reply, decode_changed_file_2654)
}

// Upstream command: vcsCommitLargeFiles; wire: vcs_commit_large_files; typedError invocation.
pub fn (mut client Commands) vcs_commit_large_files(repo string, paths []string, options CommitOptionsDeserialize, limit f64, request RequestId) !CallResult[[]LargeCommitFile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['options'] = encode_commit_options_deserialize_230(&options)
	wire_args['limit'] = encode_f64_1312(&limit)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_commit_large_files', wire_args)!
	return typed_error[[]LargeCommitFile](host_reply, decode_large_commit_file_3387)
}

// /**  Chooses the source branch and configured destination for a single Git Log commit. */
// Upstream command: vcsCommitPushTarget; wire: vcs_commit_push_target; typedError invocation.
pub fn (mut client Commands) vcs_commit_push_target(repo NullableString, request RequestId, revision string) !CallResult[CommitPushTarget] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['revision'] = encode_string_1313(&revision)
	host_reply := client.host.invoke('vcs_commit_push_target', wire_args)!
	return typed_error[CommitPushTarget](host_reply, decode_commit_push_target_233)
}

// Upstream command: vcsCommitSelectionChanges; wire: vcs_commit_selection_changes; typedError invocation.
pub fn (mut client Commands) vcs_commit_selection_changes(repo NullableString, commits []string, request RequestId) !CallResult[[]RevisionChange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commits'] = encode_string_1323(&commits)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_commit_selection_changes', wire_args)!
	return typed_error[[]RevisionChange](host_reply, decode_revision_change_3388)
}

// /**  Combined changes of several commits, `commits` oldest first. */
// Upstream command: vcsCommitsChanges; wire: vcs_commits_changes; typedError invocation.
pub fn (mut client Commands) vcs_commits_changes(repo NullableString, commits []string) !CallResult[[]RevisionChange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commits'] = encode_string_1323(&commits)
	host_reply := client.host.invoke('vcs_commits_changes', wire_args)!
	return typed_error[[]RevisionChange](host_reply, decode_revision_change_3388)
}

// Upstream command: vcsComparePaths; wire: vcs_compare_paths; typedError invocation.
pub fn (mut client Commands) vcs_compare_paths(paths []string, revision string, repositories NullableArrayString, request RequestId) !CallResult[CompareResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['revision'] = encode_string_1313(&revision)
	wire_args['repositories'] = encode_nullable_array_string_1448(&repositories)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_compare_paths', wire_args)!
	return typed_error[CompareResult](host_reply, decode_compare_result_244)
}

// Upstream command: vcsCompareScope; wire: vcs_compare_scope; typedError invocation.
pub fn (mut client Commands) vcs_compare_scope(paths []string) !CallResult[CompareScope] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_compare_scope', wire_args)!
	return typed_error[CompareScope](host_reply, decode_compare_scope_245)
}

// /**  `git config --get <key>` in the project repository; `None` when unset. */
// Upstream command: vcsConfigGet; wire: vcs_config_get; typedError invocation.
pub fn (mut client Commands) vcs_config_get(repo NullableString, key string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['key'] = encode_string_1313(&key)
	host_reply := client.host.invoke('vcs_config_get', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// Upstream command: vcsConfigGetBool; wire: vcs_config_get_bool; typedError invocation.
pub fn (mut client Commands) vcs_config_get_bool(repo NullableString, key string) !CallResult[NullableBool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['key'] = encode_string_1313(&key)
	host_reply := client.host.invoke('vcs_config_get_bool', wire_args)!
	return typed_error[NullableBool](host_reply, decode_nullable_bool_1350)
}

// /**  The user's side is `ours` (sides swapped during a rebase, as in IDEA). */
// Upstream command: vcsConflictVersions; wire: vcs_conflict_versions; typedError invocation.
pub fn (mut client Commands) vcs_conflict_versions(path string) !CallResult[MergeVersions] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_conflict_versions', wire_args)!
	return typed_error[MergeVersions](host_reply, decode_merge_versions_809)
}

// /**  New Branch: creates `name` at `start` (HEAD when absent), optionally checking it out. */
// Upstream command: vcsCreateBranch; wire: vcs_create_branch; typedError invocation.
pub fn (mut client Commands) vcs_create_branch(repo NullableString, name string, start NullableString, checkout bool, overwrite NullableBool, expected_tip NullableString, options NullableVcsCreateBranchOptionsValue, shelf_batch NullableString) !CallResult[BranchCreationOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['start'] = encode_nullable_string_1321(&start)
	wire_args['checkout'] = encode_bool_1319(&checkout)
	wire_args['overwrite'] = encode_nullable_bool_1350(&overwrite)
	wire_args['expectedTip'] = encode_nullable_string_1321(&expected_tip)
	wire_args['options'] = encode_nullable_vcs_create_branch_options_value_3390(&options)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	host_reply := client.host.invoke('vcs_create_branch', wire_args)!
	return typed_error[BranchCreationOutcome](host_reply, decode_branch_creation_outcome_156)
}

// Upstream command: vcsCreatePatch; wire: vcs_create_patch; typedError invocation.
pub fn (mut client Commands) vcs_create_patch(repo NullableString, source PatchSource, base NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['source'] = encode_patch_source_857(&source)
	wire_args['base'] = encode_nullable_string_1321(&base)
	host_reply := client.host.invoke('vcs_create_patch', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: vcsCreateTag; wire: vcs_create_tag; typedError invocation.
pub fn (mut client Commands) vcs_create_tag(repo NullableString, name string, commit string, message NullableString, force bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['commit'] = encode_string_1313(&commit)
	wire_args['message'] = encode_nullable_string_1321(&message)
	wire_args['force'] = encode_bool_1319(&force)
	host_reply := client.host.invoke('vcs_create_tag', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Chooses the destination of a local branch or the current HEAD. */
// Upstream command: vcsDefaultPushTarget; wire: vcs_default_push_target; typedError invocation.
pub fn (mut client Commands) vcs_default_push_target(repo NullableString, branch NullableString) !CallResult[NullableVcsDefaultPushTargetResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branch'] = encode_nullable_string_1321(&branch)
	host_reply := client.host.invoke('vcs_default_push_target', wire_args)!
	return typed_error[NullableVcsDefaultPushTargetResultValue](host_reply, decode_nullable_vcs_default_push_target_result_value_3392)
}

// Upstream command: vcsDeleteBranch; wire: vcs_delete_branch; typedError invocation.
pub fn (mut client Commands) vcs_delete_branch(repo NullableString, branch string) !CallResult[DeletedBranchSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branch'] = encode_string_1313(&branch)
	host_reply := client.host.invoke('vcs_delete_branch', wire_args)!
	return typed_error[DeletedBranchSerialize](host_reply, decode_deleted_branch_serialize_384)
}

// /**  Deletes a branch offered for cleanup by a successful merge. */
// Upstream command: vcsDeleteMergedBranch; wire: vcs_delete_merged_branch; typedError invocation.
pub fn (mut client Commands) vcs_delete_merged_branch(repo string, branch string, expected_tip string) !CallResult[DeletedBranchSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['branch'] = encode_string_1313(&branch)
	wire_args['expectedTip'] = encode_string_1313(&expected_tip)
	host_reply := client.host.invoke('vcs_delete_merged_branch', wire_args)!
	return typed_error[DeletedBranchSerialize](host_reply, decode_deleted_branch_serialize_384)
}

// /**  Tag › Delete: the result is what "Restore" needs. */
// Upstream command: vcsDeleteTag; wire: vcs_delete_tag; typedError invocation.
pub fn (mut client Commands) vcs_delete_tag(repo NullableString, name string) !CallResult[DeletedTag] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('vcs_delete_tag', wire_args)!
	return typed_error[DeletedTag](host_reply, decode_deleted_tag_386)
}

// /**  Deletes a local tracking branch the user selected along with its remote branch. */
// Upstream command: vcsDeleteTrackingBranch; wire: vcs_delete_tracking_branch; typedError invocation.
pub fn (mut client Commands) vcs_delete_tracking_branch(repo NullableString, branch string, expected_tip string, expected_upstream string) !CallResult[DeletedBranchSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branch'] = encode_string_1313(&branch)
	wire_args['expectedTip'] = encode_string_1313(&expected_tip)
	wire_args['expectedUpstream'] = encode_string_1313(&expected_upstream)
	host_reply := client.host.invoke('vcs_delete_tracking_branch', wire_args)!
	return typed_error[DeletedBranchSerialize](host_reply, decode_deleted_branch_serialize_384)
}

// /**  The auto-detected git executable (shown as the field's placeholder). */
// Upstream command: vcsDetectedGit; wire: vcs_detected_git; direct invocation.
pub fn (mut client Commands) vcs_detected_git() !NullableString {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_detected_git', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_string_1321(&(host_reply.value)) or { return err }
}

// /**  Directory Mappings: the repository roots detection finds, before any are excluded or added. */
// Upstream command: vcsDetectedRoots; wire: vcs_detected_roots; typedError invocation.
pub fn (mut client Commands) vcs_detected_roots() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_detected_roots', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsDiffEntries; wire: vcs_diff_entries; typedError invocation.
pub fn (mut client Commands) vcs_diff_entries(entries []DiffEntryRequest) !CallResult[[]NullableDiffEntry] {
	mut wire_args := map[string]json2.Any{}
	wire_args['entries'] = encode_diff_entry_request_3395(&entries)
	host_reply := client.host.invoke('vcs_diff_entries', wire_args)!
	return typed_error[[]NullableDiffEntry](host_reply, decode_nullable_diff_entry_3394)
}

// /**  Line hunks between two arbitrary texts (diff viewer, commit dialog). */
// Upstream command: vcsDiffHunks; wire: vcs_diff_hunks; direct invocation.
pub fn (mut client Commands) vcs_diff_hunks(old_text string, new_text string) ![]LineHunk {
	mut wire_args := map[string]json2.Any{}
	wire_args['oldText'] = encode_string_1313(&old_text)
	wire_args['newText'] = encode_string_1313(&new_text)
	host_reply := client.host.invoke('vcs_diff_hunks', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_line_hunk_3396(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Added and deleted lines between two revisions (Git Log › lines added and deleted).
// 	 *  `paths` limits the diff to those repository-relative paths; empty diffs every file.
// 	 */
// Upstream command: vcsDiffNumstat; wire: vcs_diff_numstat; typedError invocation.
pub fn (mut client Commands) vcs_diff_numstat(repo NullableString, from string, to string, paths []string) !CallResult[[]FileLineStats] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_diff_numstat', wire_args)!
	return typed_error[[]FileLineStats](host_reply, decode_file_line_stats_3397)
}

// /**  Files that differ between two revisions (the "N files updated" of Update Project). */
// Upstream command: vcsDiffRevisions; wire: vcs_diff_revisions; typedError invocation.
pub fn (mut client Commands) vcs_diff_revisions(repo NullableString, from string, to string) !CallResult[[]ChangedFile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	host_reply := client.host.invoke('vcs_diff_revisions', wire_args)!
	return typed_error[[]ChangedFile](host_reply, decode_changed_file_2654)
}

// Upstream command: vcsDiffText; wire: vcs_diff_text; typedError invocation.
pub fn (mut client Commands) vcs_diff_text(path string, staged bool) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['staged'] = encode_bool_1319(&staged)
	host_reply := client.host.invoke('vcs_diff_text', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Compare with Local: tracked files that differ between `rev` and the working tree. */
// Upstream command: vcsDiffWithWorktree; wire: vcs_diff_with_worktree; typedError invocation.
pub fn (mut client Commands) vcs_diff_with_worktree(repo NullableString, rev string) !CallResult[[]ChangedFile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['rev'] = encode_string_1313(&rev)
	host_reply := client.host.invoke('vcs_diff_with_worktree', wire_args)!
	return typed_error[[]ChangedFile](host_reply, decode_changed_file_2654)
}

// Upstream command: vcsDiscard; wire: vcs_discard; typedError invocation.
pub fn (mut client Commands) vcs_discard(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_discard', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsEditRemote; wire: vcs_edit_remote; typedError invocation.
pub fn (mut client Commands) vcs_edit_remote(repo NullableString, edit RemoteEdit) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['edit'] = encode_remote_edit_1011(&edit)
	host_reply := client.host.invoke('vcs_edit_remote', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Updates the selected repository's Git config. */
// Upstream command: vcsEditSigning; wire: vcs_edit_signing; typedError invocation.
pub fn (mut client Commands) vcs_edit_signing(repo string, edit GitSigningEdit) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['edit'] = encode_git_signing_edit_566(&edit)
	host_reply := client.host.invoke('vcs_edit_signing', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsExtractCommitChanges; wire: vcs_extract_commit_changes; typedError invocation.
pub fn (mut client Commands) vcs_extract_commit_changes(repo NullableString, commit string, expected_head HistoryTip, paths []string, message string) !CallResult[RewrittenCommit] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commit'] = encode_string_1313(&commit)
	wire_args['expectedHead'] = encode_history_tip_617(&expected_head)
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['message'] = encode_string_1313(&message)
	host_reply := client.host.invoke('vcs_extract_commit_changes', wire_args)!
	return typed_error[RewrittenCommit](host_reply, decode_rewritten_commit_1044)
}

// Upstream command: vcsFileAt; wire: vcs_file_at; typedError invocation.
pub fn (mut client Commands) vcs_file_at(path string, rev NullableString) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['rev'] = encode_nullable_string_1321(&rev)
	host_reply := client.host.invoke('vcs_file_at', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**
// 	 *  The file's git mode at `rev` (`100644`, `100755`, `120000`…), `"WT"` for the
// 	 *  worktree; `None` when absent there. Lets the diff viewer report a mode-only change.
// 	 */
// Upstream command: vcsFileMode; wire: vcs_file_mode; typedError invocation.
pub fn (mut client Commands) vcs_file_mode(path string, rev NullableString) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['rev'] = encode_nullable_string_1321(&rev)
	host_reply := client.host.invoke('vcs_file_mode', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Restores the batch's ready repositories. A repository with an operation in progress keeps its Shelf. */
// Upstream command: vcsFinishShelfBatch; wire: vcs_finish_shelf_batch; typedError invocation.
pub fn (mut client Commands) vcs_finish_shelf_batch(batch string, repositories []NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['batch'] = encode_string_1313(&batch)
	wire_args['repositories'] = encode_nullable_string_1726(&repositories)
	host_reply := client.host.invoke('vcs_finish_shelf_batch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsFormatApplyCommit; wire: vcs_format_apply_commit; typedError invocation.
pub fn (mut client Commands) vcs_format_apply_commit(repo NullableString, checkpoint string, edits []StagedTextEdit, request RequestId) !CallResult[ApplyCommitReview] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['checkpoint'] = encode_string_1313(&checkpoint)
	wire_args['edits'] = encode_staged_text_edit_3398(&edits)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_format_apply_commit', wire_args)!
	return typed_error[ApplyCommitReview](host_reply, decode_apply_commit_review_128)
}

// /**
// 	 *  Settings › Git › Test: runs `git --version` on `path`, or on the auto-detected
// 	 *  executable when `path` is empty.
// 	 */
// Upstream command: vcsGitVersion; wire: vcs_git_version; typedError invocation.
pub fn (mut client Commands) vcs_git_version(path string) !CallResult[GitExecutableInfo] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_git_version', wire_args)!
	return typed_error[GitExecutableInfo](host_reply, decode_git_executable_info_558)
}

// /**  Lists OpenPGP key metadata using the signer Git uses for this repository. */
// Upstream command: vcsGpgSigningKeys; wire: vcs_gpg_signing_keys; typedError invocation.
pub fn (mut client Commands) vcs_gpg_signing_keys(repo string, request RequestId) !CallResult[[]GpgSigningKey] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_gpg_signing_keys', wire_args)!
	return typed_error[[]GpgSigningKey](host_reply, decode_gpg_signing_key_3399)
}

// /**  Whether a revision resolves to an existing Git commit. */
// Upstream command: vcsHasCommit; wire: vcs_has_commit; typedError invocation.
pub fn (mut client Commands) vcs_has_commit(repo NullableString, revision string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['revision'] = encode_string_1313(&revision)
	host_reply := client.host.invoke('vcs_has_commit', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  Whether the repository has the executable Git hook `name` (Push dialog › Run Git hooks). */
// Upstream command: vcsHasHook; wire: vcs_has_hook; typedError invocation.
pub fn (mut client Commands) vcs_has_hook(repo NullableString, name string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('vcs_has_hook', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: vcsIgnoreBlameRevision; wire: vcs_ignore_blame_revision; typedError invocation.
pub fn (mut client Commands) vcs_ignore_blame_revision(path string, commit string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['commit'] = encode_string_1313(&commit)
	host_reply := client.host.invoke('vcs_ignore_blame_revision', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsIgnoredFiles; wire: vcs_ignored_files; typedError invocation.
pub fn (mut client Commands) vcs_ignored_files() !CallResult[[]FileStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_ignored_files', wire_args)!
	return typed_error[[]FileStatus](host_reply, decode_file_status_3400)
}

// /**  An image at the selected Git revision or index stage as a data URL, absent if the path is missing. */
// Upstream command: vcsImageAt; wire: vcs_image_at; typedError invocation.
pub fn (mut client Commands) vcs_image_at(path string, rev string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['rev'] = encode_string_1313(&rev)
	host_reply := client.host.invoke('vcs_image_at', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**
// 	 *  `git init` in `dir` (VCS › Create Git Repository…): with the git of the window's project when
// 	 *  it is trusted, the default one in a window without a project. The project's repositories are
// 	 *  detected again before it returns, so the new one is known to the next command.
// 	 */
// Upstream command: vcsInit; wire: vcs_init; typedError invocation.
pub fn (mut client Commands) vcs_init(dir string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['dir'] = encode_string_1313(&dir)
	host_reply := client.host.invoke('vcs_init', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Reads the selected push target without prompting for remote credentials. */
// Upstream command: vcsInspectPush; wire: vcs_inspect_push; typedError invocation.
pub fn (mut client Commands) vcs_inspect_push(repo NullableString, request RequestId, selection PushSelection, live bool) !CallResult[PushInspection] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['selection'] = encode_push_selection_956(&selection)
	wire_args['live'] = encode_bool_1319(&live)
	host_reply := client.host.invoke('vcs_inspect_push', wire_args)!
	return typed_error[PushInspection](host_reply, decode_push_inspection_952)
}

// /**  Clears cached verification results before refreshing the Git Log. */
// Upstream command: vcsInvalidateLogSignatures; wire: vcs_invalidate_log_signatures; typedError invocation.
pub fn (mut client Commands) vcs_invalidate_log_signatures(repo string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	host_reply := client.host.invoke('vcs_invalidate_log_signatures', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Keeps the prepared amend commit after a conflicting history replay. */
// Upstream command: vcsKeepAmendCommit; wire: vcs_keep_amend_commit; typedError invocation.
pub fn (mut client Commands) vcs_keep_amend_commit(repo string, commit string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['commit'] = encode_string_1313(&commit)
	host_reply := client.host.invoke('vcs_keep_amend_commit', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Git LFS files of the repository still checked out as pointer files, and whether git-lfs runs. */
// Upstream command: vcsLfsStatus; wire: vcs_lfs_status; typedError invocation.
pub fn (mut client Commands) vcs_lfs_status(repo string, request RequestId) !CallResult[LfsStatus] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_lfs_status', wire_args)!
	return typed_error[LfsStatus](host_reply, decode_lfs_status_737)
}

// /**  Gutter change markers for a file, computed against its current (unsaved) text. */
// Upstream command: vcsLineHunks; wire: vcs_line_hunks; typedError invocation.
pub fn (mut client Commands) vcs_line_hunks(path string) !CallResult[[]LineHunk] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_line_hunks', wire_args)!
	return typed_error[[]LineHunk](host_reply, decode_line_hunk_3396)
}

// Upstream command: vcsLog; wire: vcs_log; typedError invocation.
pub fn (mut client Commands) vcs_log(repo NullableString, query LogQuery) !CallResult[[]CommitSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['query'] = encode_log_query_759(&query)
	host_reply := client.host.invoke('vcs_log', wire_args)!
	return typed_error[[]CommitSerialize](host_reply, decode_commit_serialize_3401)
}

// Upstream command: vcsLogDetails; wire: vcs_log_details; typedError invocation.
pub fn (mut client Commands) vcs_log_details(repo NullableString, revision string) !CallResult[LogDetails] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['revision'] = encode_string_1313(&revision)
	host_reply := client.host.invoke('vcs_log_details', wire_args)!
	return typed_error[LogDetails](host_reply, decode_log_details_754)
}

// Upstream command: vcsLogDetailsBatch; wire: vcs_log_details_batch; typedError invocation.
pub fn (mut client Commands) vcs_log_details_batch(repo NullableString, revisions []string, request RequestId) !CallResult[[]LogDetails] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['revisions'] = encode_string_1323(&revisions)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_log_details_batch', wire_args)!
	return typed_error[[]LogDetails](host_reply, decode_log_details_3402)
}

// Upstream command: vcsLogRefs; wire: vcs_log_refs; typedError invocation.
pub fn (mut client Commands) vcs_log_refs(repo NullableString) !CallResult[map[string]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_log_refs', wire_args)!
	return typed_error[map[string]string](host_reply, decode_map_string_string_1422)
}

// Upstream command: vcsLogUsers; wire: vcs_log_users; typedError invocation.
pub fn (mut client Commands) vcs_log_users(repo NullableString) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_log_users', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsMerge; wire: vcs_merge; typedError invocation.
pub fn (mut client Commands) vcs_merge(repo NullableString, branch string, shelf_batch NullableString, smart bool) !CallResult[MergeOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branch'] = encode_string_1313(&branch)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	wire_args['smart'] = encode_bool_1319(&smart)
	host_reply := client.host.invoke('vcs_merge', wire_args)!
	return typed_error[MergeOutcome](host_reply, decode_merge_outcome_807)
}

// Upstream command: vcsMergeAffectedFiles; wire: vcs_merge_affected_files; typedError invocation.
pub fn (mut client Commands) vcs_merge_affected_files(repositories []IpcPath, branch string) !CallResult[[]VcsMergeAffectedFilesResultItem] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repositories'] = encode_ipc_path_1367(&repositories)
	wire_args['branch'] = encode_string_1313(&branch)
	host_reply := client.host.invoke('vcs_merge_affected_files', wire_args)!
	return typed_error[[]VcsMergeAffectedFilesResultItem](host_reply, decode_vcs_merge_affected_files_result_item_3404)
}

// /**  The best common ancestor of `a` and `b` (`git merge-base`), if any. */
// Upstream command: vcsMergeBase; wire: vcs_merge_base; typedError invocation.
pub fn (mut client Commands) vcs_merge_base(repo NullableString, a string, b string) !CallResult[NullableString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['a'] = encode_string_1313(&a)
	wire_args['b'] = encode_string_1313(&b)
	host_reply := client.host.invoke('vcs_merge_base', wire_args)!
	return typed_error[NullableString](host_reply, decode_nullable_string_1321)
}

// /**  Merge dialog: merges `branches` into the current branch. */
// Upstream command: vcsMergeWith; wire: vcs_merge_with; typedError invocation.
pub fn (mut client Commands) vcs_merge_with(repo NullableString, branches []string, options MergeOptions) !CallResult[MergeOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['branches'] = encode_string_1323(&branches)
	wire_args['options'] = encode_merge_options_806(&options)
	host_reply := client.host.invoke('vcs_merge_with', wire_args)!
	return typed_error[MergeOutcome](host_reply, decode_merge_outcome_807)
}

// Upstream command: vcsMoveWorktree; wire: vcs_move_worktree; typedError invocation.
pub fn (mut client Commands) vcs_move_worktree(repo NullableString, path string, to string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['to'] = encode_string_1313(&to)
	host_reply := client.host.invoke('vcs_move_worktree', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsNotCherryPicked; wire: vcs_not_cherry_picked; typedError invocation.
pub fn (mut client Commands) vcs_not_cherry_picked(repo NullableString, source string, target string, request RequestId) !CallResult[NullableArrayString] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['source'] = encode_string_1313(&source)
	wire_args['target'] = encode_string_1313(&target)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_not_cherry_picked', wire_args)!
	return typed_error[NullableArrayString](host_reply, decode_nullable_array_string_1448)
}

// Upstream command: vcsOpenExternalLog; wire: vcs_open_external_log; typedError invocation.
pub fn (mut client Commands) vcs_open_external_log(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_open_external_log', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Local history operation that may take a while (hooks, large checkouts); git's
// 	 *  output streams through `on_output`. Cancellable.
// 	 */
// Upstream command: vcsOperation; wire: vcs_operation; typedError invocation.
pub fn (mut client Commands) vcs_operation(repo NullableString, request RequestId, op GitOperationDeserialize, on_output Channel[string]) !CallResult[NullableVcsOperationResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['op'] = encode_git_operation_deserialize_561(&op)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('vcs_operation', wire_args)!
	return typed_error[NullableVcsOperationResultValue](host_reply, decode_nullable_vcs_operation_result_value_3409)
}

// Upstream command: vcsPatchFileDiff; wire: vcs_patch_file_diff; typedError invocation.
pub fn (mut client Commands) vcs_patch_file_diff(repo NullableString, base NullableString, patch string, path string, mappings NullableArrayPatchPathMapping) !CallResult[PatchFileDiff] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['base'] = encode_nullable_string_1321(&base)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['mappings'] = encode_nullable_array_patch_path_mapping_3410(&mappings)
	host_reply := client.host.invoke('vcs_patch_file_diff', wire_args)!
	return typed_error[PatchFileDiff](host_reply, decode_patch_file_diff_853)
}

// Upstream command: vcsPatchPreview; wire: vcs_patch_preview; typedError invocation.
pub fn (mut client Commands) vcs_patch_preview(repo NullableString, patch string, target VcsPatchPreviewTarget, mappings NullableArrayPatchPathMapping) !CallResult[PatchPreview] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['target'] = encode_vcs_patch_preview_target_3411(&target)
	wire_args['mappings'] = encode_nullable_array_patch_path_mapping_3410(&mappings)
	host_reply := client.host.invoke('vcs_patch_preview', wire_args)!
	return typed_error[PatchPreview](host_reply, decode_patch_preview_856)
}

// Upstream command: vcsPendingPatch; wire: vcs_pending_patch; typedError invocation.
pub fn (mut client Commands) vcs_pending_patch(repo NullableString, options CommitOptionsDeserialize) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['options'] = encode_commit_options_deserialize_230(&options)
	host_reply := client.host.invoke('vcs_pending_patch', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: vcsPreviewPartialCommit; wire: vcs_preview_partial_commit; typedError invocation.
pub fn (mut client Commands) vcs_preview_partial_commit(file PartialCommitFileDeserialize) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['file'] = encode_partial_commit_file_deserialize_846(&file)
	host_reply := client.host.invoke('vcs_preview_partial_commit', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**  Network operation; progress lines stream through `on_output`. Cancellable. */
// Upstream command: vcsProjectUpdatePlan; wire: vcs_project_update_plan; typedError invocation.
pub fn (mut client Commands) vcs_project_update_plan(roots []NullableString) !CallResult[[]ProjectUpdateTarget] {
	mut wire_args := map[string]json2.Any{}
	wire_args['roots'] = encode_nullable_string_1726(&roots)
	host_reply := client.host.invoke('vcs_project_update_plan', wire_args)!
	return typed_error[[]ProjectUpdateTarget](host_reply, decode_project_update_target_3413)
}

// Upstream command: vcsPruneWorktrees; wire: vcs_prune_worktrees; typedError invocation.
pub fn (mut client Commands) vcs_prune_worktrees(repo NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_prune_worktrees', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Resolves the push source and the configured destination for each remote. */
// Upstream command: vcsPushTargetChoices; wire: vcs_push_target_choices; typedError invocation.
pub fn (mut client Commands) vcs_push_target_choices(repo NullableString, request RequestId, branch NullableString, revision NullableString) !CallResult[PushTargetChoices] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['branch'] = encode_nullable_string_1321(&branch)
	wire_args['revision'] = encode_nullable_string_1321(&revision)
	host_reply := client.host.invoke('vcs_push_target_choices', wire_args)!
	return typed_error[PushTargetChoices](host_reply, decode_push_target_choices_958)
}

// /**  Reads a patch without normalizing its hunk line endings. */
// Upstream command: vcsReadPatch; wire: vcs_read_patch; typedError invocation.
pub fn (mut client Commands) vcs_read_patch(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_read_patch', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: vcsRebase; wire: vcs_rebase; typedError invocation.
pub fn (mut client Commands) vcs_rebase(repo NullableString, onto string, shelf_batch NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['onto'] = encode_string_1313(&onto)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	host_reply := client.host.invoke('vcs_rebase', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsRebaseEditorReply; wire: vcs_rebase_editor_reply; typedError invocation.
pub fn (mut client Commands) vcs_rebase_editor_reply(request RequestId, index f64, reply NullableVcsRebaseEditorReplyReplyValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['index'] = encode_f64_1312(&index)
	wire_args['reply'] = encode_nullable_vcs_rebase_editor_reply_reply_value_3415(&reply)
	host_reply := client.host.invoke('vcs_rebase_editor_reply', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Rebase dialog: rebases a branch onto an upstream, or replays it from the root. */
// Upstream command: vcsRebaseWith; wire: vcs_rebase_with; typedError invocation.
pub fn (mut client Commands) vcs_rebase_with(repo NullableString, upstream NullableString, options RebaseOptions) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['upstream'] = encode_nullable_string_1321(&upstream)
	wire_args['options'] = encode_rebase_options_993(&options)
	host_reply := client.host.invoke('vcs_rebase_with', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsRebaseWithEditor; wire: vcs_rebase_with_editor; typedError invocation.
pub fn (mut client Commands) vcs_rebase_with_editor(repo NullableString, operation RebaseEditorOperation, request RequestId, on_output Channel[string], on_edit Channel[RebaseEditorPromptDeserialize], expected_rebase NullableVcsRebaseWithEditorExpectedRebaseValue) !CallResult[NullableVcsRebaseWithEditorResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['operation'] = encode_rebase_editor_operation_986(&operation)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	wire_args['onEdit'] = encode_channel_rebase_editor_prompt_deserialize_3418(&on_edit)
	wire_args['expectedRebase'] = encode_nullable_vcs_rebase_with_editor_expected_rebase_value_3420(&expected_rebase)
	client.channels.register[string](on_output, decode_string_1313)
	client.channels.register[RebaseEditorPromptDeserialize](on_edit, decode_rebase_editor_prompt_deserialize_988)
	host_reply := client.host.invoke('vcs_rebase_with_editor', wire_args)!
	return typed_error[NullableVcsRebaseWithEditorResultValue](host_reply, decode_nullable_vcs_rebase_with_editor_result_value_3417)
}

// Upstream command: vcsRemote; wire: vcs_remote; typedError invocation.
pub fn (mut client Commands) vcs_remote(repo NullableString, request RequestId, op RemoteOp, on_output Channel[string], shelf_batch NullableString) !CallResult[NullableVcsRemoteResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['op'] = encode_remote_op_1015(&op)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('vcs_remote', wire_args)!
	return typed_error[NullableVcsRemoteResultValue](host_reply, decode_nullable_vcs_remote_result_value_3423)
}

// Upstream command: vcsRemotes; wire: vcs_remotes; typedError invocation.
pub fn (mut client Commands) vcs_remotes(repo NullableString) !CallResult[[]Remote] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_remotes', wire_args)!
	return typed_error[[]Remote](host_reply, decode_remote_3424)
}

// Upstream command: vcsRemoveWorktree; wire: vcs_remove_worktree; typedError invocation.
pub fn (mut client Commands) vcs_remove_worktree(repo NullableString, path string, force bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['force'] = encode_bool_1319(&force)
	host_reply := client.host.invoke('vcs_remove_worktree', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsRenameBranch; wire: vcs_rename_branch; typedError invocation.
pub fn (mut client Commands) vcs_rename_branch(repo NullableString, from string, to string, unset_upstream bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['from'] = encode_string_1313(&from)
	wire_args['to'] = encode_string_1313(&to)
	wire_args['unsetUpstream'] = encode_bool_1319(&unset_upstream)
	host_reply := client.host.invoke('vcs_rename_branch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  "Restore" of the branch-deleted notification. */
// Upstream command: vcsRestoreBranch; wire: vcs_restore_branch; typedError invocation.
pub fn (mut client Commands) vcs_restore_branch(repo NullableString, deleted DeletedBranchDeserialize) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['deleted'] = encode_deleted_branch_deserialize_383(&deleted)
	host_reply := client.host.invoke('vcs_restore_branch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Undo of a history rewrite (Edit Commit Message, Drop, Squash). */
// Upstream command: vcsRestoreHead; wire: vcs_restore_head; typedError invocation.
pub fn (mut client Commands) vcs_restore_head(repo NullableString, before string, after string, branch NullableString, checkout NullableVcsRestoreHeadCheckoutValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['before'] = encode_string_1313(&before)
	wire_args['after'] = encode_string_1313(&after)
	wire_args['branch'] = encode_nullable_string_1321(&branch)
	wire_args['checkout'] = encode_nullable_vcs_restore_head_checkout_value_3426(&checkout)
	host_reply := client.host.invoke('vcs_restore_head', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  "Restore" of the tag-deleted notification. */
// Upstream command: vcsRestoreTag; wire: vcs_restore_tag; typedError invocation.
pub fn (mut client Commands) vcs_restore_tag(repo NullableString, deleted DeletedTag) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['deleted'] = encode_deleted_tag_386(&deleted)
	host_reply := client.host.invoke('vcs_restore_tag', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsRestoreUnstaged; wire: vcs_restore_unstaged; typedError invocation.
pub fn (mut client Commands) vcs_restore_unstaged(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_restore_unstaged', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsRevertResolved; wire: vcs_revert_resolved; typedError invocation.
pub fn (mut client Commands) vcs_revert_resolved(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_revert_resolved', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsReviewApplyCommit; wire: vcs_review_apply_commit; typedError invocation.
pub fn (mut client Commands) vcs_review_apply_commit(repo NullableString, request RequestId) !CallResult[NullableVcsReviewApplyCommitResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_review_apply_commit', wire_args)!
	return typed_error[NullableVcsReviewApplyCommitResultValue](host_reply, decode_nullable_vcs_review_apply_commit_result_value_3428)
}

// Upstream command: vcsRevisionChildren; wire: vcs_revision_children; typedError invocation.
pub fn (mut client Commands) vcs_revision_children(repo NullableString, revision string, directory string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['revision'] = encode_string_1313(&revision)
	wire_args['directory'] = encode_string_1313(&directory)
	host_reply := client.host.invoke('vcs_revision_children', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsRevisionFiles; wire: vcs_revision_files; typedError invocation.
pub fn (mut client Commands) vcs_revision_files(repo NullableString, revision string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['revision'] = encode_string_1313(&revision)
	host_reply := client.host.invoke('vcs_revision_files', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Edit Commit Message: rewrites the commit and its descendants without touching the
// 	 *  working tree.
// 	 */
// Upstream command: vcsReword; wire: vcs_reword; typedError invocation.
pub fn (mut client Commands) vcs_reword(repo NullableString, commit string, message string) !CallResult[HeadChange] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commit'] = encode_string_1313(&commit)
	wire_args['message'] = encode_string_1313(&message)
	host_reply := client.host.invoke('vcs_reword', wire_args)!
	return typed_error[HeadChange](host_reply, decode_head_change_583)
}

// Upstream command: vcsRollbackSubmodules; wire: vcs_rollback_submodules; typedError invocation.
pub fn (mut client Commands) vcs_rollback_submodules(paths []string, source SubmoduleRollbackSource, restore_checkout bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['source'] = encode_submodule_rollback_source_1172(&source)
	wire_args['restoreCheckout'] = encode_bool_1319(&restore_checkout)
	host_reply := client.host.invoke('vcs_rollback_submodules', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The project's repositories, the primary one first. */
// Upstream command: vcsRoots; wire: vcs_roots; typedError invocation.
pub fn (mut client Commands) vcs_roots() !CallResult[[]VcsRoot] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_roots', wire_args)!
	return typed_error[[]VcsRoot](host_reply, decode_vcs_root_3429)
}

// Upstream command: vcsSaveStagedText; wire: vcs_save_staged_text; typedError invocation.
pub fn (mut client Commands) vcs_save_staged_text(path string, version string, text string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['version'] = encode_string_1313(&version)
	wire_args['text'] = encode_string_1313(&text)
	host_reply := client.host.invoke('vcs_save_staged_text', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Git User Name Is Not Defined: sets `user.name` / `user.email` for commits in the
// 	 *  repository, or globally.
// 	 */
// Upstream command: vcsSetUserIdentity; wire: vcs_set_user_identity; typedError invocation.
pub fn (mut client Commands) vcs_set_user_identity(repo NullableString, name string, email string, global bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['email'] = encode_string_1313(&email)
	wire_args['global'] = encode_bool_1319(&global)
	host_reply := client.host.invoke('vcs_set_user_identity', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsSetWorktreeLocked; wire: vcs_set_worktree_locked; typedError invocation.
pub fn (mut client Commands) vcs_set_worktree_locked(repo NullableString, path string, locked bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['locked'] = encode_bool_1319(&locked)
	host_reply := client.host.invoke('vcs_set_worktree_locked', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsShelfDelete; wire: vcs_shelf_delete; typedError invocation.
pub fn (mut client Commands) vcs_shelf_delete(id string, path NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['path'] = encode_nullable_string_1321(&path)
	host_reply := client.host.invoke('vcs_shelf_delete', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsShelfDiff; wire: vcs_shelf_diff; typedError invocation.
pub fn (mut client Commands) vcs_shelf_diff(id string) !CallResult[[]ShelfDiffFile] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	host_reply := client.host.invoke('vcs_shelf_diff', wire_args)!
	return typed_error[[]ShelfDiffFile](host_reply, decode_shelf_diff_file_3430)
}

// Upstream command: vcsShelfImport; wire: vcs_shelf_import; typedError invocation.
pub fn (mut client Commands) vcs_shelf_import(repo NullableString, name string, patch string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['patch'] = encode_string_1313(&patch)
	host_reply := client.host.invoke('vcs_shelf_import', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsShelfPatch; wire: vcs_shelf_patch; typedError invocation.
pub fn (mut client Commands) vcs_shelf_patch(id string, path NullableString, base NullableString) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['path'] = encode_nullable_string_1321(&path)
	wire_args['base'] = encode_nullable_string_1321(&base)
	host_reply := client.host.invoke('vcs_shelf_patch', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: vcsShelfRename; wire: vcs_shelf_rename; typedError invocation.
pub fn (mut client Commands) vcs_shelf_rename(id string, name string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['name'] = encode_string_1313(&name)
	host_reply := client.host.invoke('vcs_shelf_rename', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Shelve Changes: saves the changes of `paths` as a patch on the shelf and reverts them. */
// Upstream command: vcsShelve; wire: vcs_shelve; typedError invocation.
pub fn (mut client Commands) vcs_shelve(name string, paths []string) !CallResult[ShelvedChangeList] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_shelve', wire_args)!
	return typed_error[ShelvedChangeList](host_reply, decode_shelved_change_list_1114)
}

// Upstream command: vcsShelves; wire: vcs_shelves; typedError invocation.
pub fn (mut client Commands) vcs_shelves() !CallResult[[]ShelvedChangeList] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_shelves', wire_args)!
	return typed_error[[]ShelvedChangeList](host_reply, decode_shelved_change_list_3431)
}

// /**  The effective signing settings for one registered Git repository. */
// Upstream command: vcsSigningConfig; wire: vcs_signing_config; typedError invocation.
pub fn (mut client Commands) vcs_signing_config(repo string) !CallResult[GitSigningConfig] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	host_reply := client.host.invoke('vcs_signing_config', wire_args)!
	return typed_error[GitSigningConfig](host_reply, decode_git_signing_config_565)
}

// /**  Lists SSH public keys from ssh-agent and `~/.ssh` for SSH commit signing. */
// Upstream command: vcsSshSigningKeys; wire: vcs_ssh_signing_keys; typedError invocation.
pub fn (mut client Commands) vcs_ssh_signing_keys(repo string, request RequestId) !CallResult[[]SshSigningKey] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_string_1313(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	host_reply := client.host.invoke('vcs_ssh_signing_keys', wire_args)!
	return typed_error[[]SshSigningKey](host_reply, decode_ssh_signing_key_3432)
}

// Upstream command: vcsStage; wire: vcs_stage; typedError invocation.
pub fn (mut client Commands) vcs_stage(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_stage', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStageFormattedText; wire: vcs_stage_formatted_text; typedError invocation.
pub fn (mut client Commands) vcs_stage_formatted_text(path string, before string, after string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['before'] = encode_string_1313(&before)
	wire_args['after'] = encode_string_1313(&after)
	host_reply := client.host.invoke('vcs_stage_formatted_text', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Stages only the selected hunks of a file's working-tree changes.
// 	 *  Indices refer to `vcs_diff_hunks(index_text, worktree_text)`.
// 	 */
// Upstream command: vcsStageHunks; wire: vcs_stage_hunks; typedError invocation.
pub fn (mut client Commands) vcs_stage_hunks(path string, hunks []f64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['hunks'] = encode_f64_1614(&hunks)
	host_reply := client.host.invoke('vcs_stage_hunks', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStagePatch; wire: vcs_stage_patch; typedError invocation.
pub fn (mut client Commands) vcs_stage_patch(patch string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['patch'] = encode_string_1313(&patch)
	host_reply := client.host.invoke('vcs_stage_patch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStageWithoutContent; wire: vcs_stage_without_content; typedError invocation.
pub fn (mut client Commands) vcs_stage_without_content(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_stage_without_content', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStagedText; wire: vcs_staged_text; typedError invocation.
pub fn (mut client Commands) vcs_staged_text(path string) !CallResult[NullableVcsStagedTextResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('vcs_staged_text', wire_args)!
	return typed_error[NullableVcsStagedTextResultValue](host_reply, decode_nullable_vcs_staged_text_result_value_3434)
}

// Upstream command: vcsStagingLineHunks; wire: vcs_staging_line_hunks; typedError invocation.
pub fn (mut client Commands) vcs_staging_line_hunks(path string, head_path NullableString) !CallResult[NullableVcsStagingLineHunksResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['headPath'] = encode_nullable_string_1321(&head_path)
	host_reply := client.host.invoke('vcs_staging_line_hunks', wire_args)!
	return typed_error[NullableVcsStagingLineHunksResultValue](host_reply, decode_nullable_vcs_staging_line_hunks_result_value_3436)
}

// Upstream command: vcsStashApply; wire: vcs_stash_apply; typedError invocation.
pub fn (mut client Commands) vcs_stash_apply(repo NullableString, stash StashDeserialize, pop bool, reinstate_index bool, branch NullableString) !CallResult[StashApplyResult] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['stash'] = encode_stash_deserialize_1148(&stash)
	wire_args['pop'] = encode_bool_1319(&pop)
	wire_args['reinstateIndex'] = encode_bool_1319(&reinstate_index)
	wire_args['branch'] = encode_nullable_string_1321(&branch)
	host_reply := client.host.invoke('vcs_stash_apply', wire_args)!
	return typed_error[StashApplyResult](host_reply, decode_stash_apply_result_1146)
}

// Upstream command: vcsStashClear; wire: vcs_stash_clear; typedError invocation.
pub fn (mut client Commands) vcs_stash_clear(repo NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_stash_clear', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStashDrop; wire: vcs_stash_drop; typedError invocation.
pub fn (mut client Commands) vcs_stash_drop(repo NullableString, stash StashDeserialize) !CallResult[f64] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['stash'] = encode_stash_deserialize_1148(&stash)
	host_reply := client.host.invoke('vcs_stash_drop', wire_args)!
	return typed_error[f64](host_reply, decode_f64_1312)
}

// Upstream command: vcsStashPush; wire: vcs_stash_push; typedError invocation.
pub fn (mut client Commands) vcs_stash_push(repo NullableString, message NullableString, include_untracked bool, keep_index bool, paths NullableArrayString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['message'] = encode_nullable_string_1321(&message)
	wire_args['includeUntracked'] = encode_bool_1319(&include_untracked)
	wire_args['keepIndex'] = encode_bool_1319(&keep_index)
	wire_args['paths'] = encode_nullable_array_string_1448(&paths)
	host_reply := client.host.invoke('vcs_stash_push', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsStashes; wire: vcs_stashes; typedError invocation.
pub fn (mut client Commands) vcs_stashes(repo NullableString) !CallResult[[]StashSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_stashes', wire_args)!
	return typed_error[[]StashSerialize](host_reply, decode_stash_serialize_3437)
}

// /**  Changes of every repository of the project. */
// Upstream command: vcsStatus; wire: vcs_status; typedError invocation.
pub fn (mut client Commands) vcs_status() !CallResult[[]FileStatus] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('vcs_status', wire_args)!
	return typed_error[[]FileStatus](host_reply, decode_file_status_3400)
}

// /**  Changes of `paths` only: the dirty-scope refresh after a watcher batch. */
// Upstream command: vcsStatusPaths; wire: vcs_status_paths; typedError invocation.
pub fn (mut client Commands) vcs_status_paths(paths []string) !CallResult[[]FileStatus] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_status_paths', wire_args)!
	return typed_error[[]FileStatus](host_reply, decode_file_status_3400)
}

// Upstream command: vcsTags; wire: vcs_tags; typedError invocation.
pub fn (mut client Commands) vcs_tags(repo NullableString) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_tags', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// Upstream command: vcsUndoBranchCreation; wire: vcs_undo_branch_creation; typedError invocation.
pub fn (mut client Commands) vcs_undo_branch_creation(repo NullableString, name string, created BranchCreation, previous_head NullableVcsUndoBranchCreationPreviousHeadValue) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['created'] = encode_branch_creation_155(&created)
	wire_args['previousHead'] = encode_nullable_vcs_undo_branch_creation_previous_head_value_3439(&previous_head)
	host_reply := client.host.invoke('vcs_undo_branch_creation', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Undo Commit: moves HEAD back to the commit's parent, keeping its changes staged.
// 	 *  Returns the undone commit's message.
// 	 */
// Upstream command: vcsUndoCommit; wire: vcs_undo_commit; typedError invocation.
pub fn (mut client Commands) vcs_undo_commit(repo NullableString, commit string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['commit'] = encode_string_1313(&commit)
	host_reply := client.host.invoke('vcs_undo_commit', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Unshelve: applies the shelved patch (3-way merging; conflicts are left for the
// 	 *  merge UI); with `remove`, deletes it from the shelf.
// 	 */
// Upstream command: vcsUnshelve; wire: vcs_unshelve; typedError invocation.
pub fn (mut client Commands) vcs_unshelve(id string, remove bool, path NullableString) !CallResult[ApplyOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['id'] = encode_string_1313(&id)
	wire_args['remove'] = encode_bool_1319(&remove)
	wire_args['path'] = encode_nullable_string_1321(&path)
	host_reply := client.host.invoke('vcs_unshelve', wire_args)!
	return typed_error[ApplyOutcome](host_reply, decode_apply_outcome_129)
}

// Upstream command: vcsUnstage; wire: vcs_unstage; typedError invocation.
pub fn (mut client Commands) vcs_unstage(paths []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('vcs_unstage', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Branches › Update Selected: fast-forwards local `branches` to their upstreams, one
// 	 *  fetch per remote; the result says what happened to each. Cancellable.
// 	 */
// Upstream command: vcsUpdateBranches; wire: vcs_update_branches; typedError invocation.
pub fn (mut client Commands) vcs_update_branches(repo NullableString, request RequestId, branches []string, on_output Channel[string], shelf_batch NullableString) !CallResult[[]BranchUpdateSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['branches'] = encode_string_1323(&branches)
	wire_args['onOutput'] = encode_channel_string_3183(&on_output)
	wire_args['shelfBatch'] = encode_nullable_string_1321(&shelf_batch)
	client.channels.register[string](on_output, decode_string_1313)
	host_reply := client.host.invoke('vcs_update_branches', wire_args)!
	return typed_error[[]BranchUpdateSerialize](host_reply, decode_branch_update_serialize_3440)
}

// /**  Streams Git's prepared commit message and template for the selected worktree. */
// Upstream command: vcsWatchCommitMessages; wire: vcs_watch_commit_messages; typedError invocation.
pub fn (mut client Commands) vcs_watch_commit_messages(repo NullableString, request RequestId, on_messages Channel[CommitMessages]) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['onMessages'] = encode_channel_commit_messages_3441(&on_messages)
	client.channels.register[CommitMessages](on_messages, decode_commit_messages_228)
	host_reply := client.host.invoke('vcs_watch_commit_messages', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: vcsWorktreeInclude; wire: vcs_worktree_include; typedError invocation.
pub fn (mut client Commands) vcs_worktree_include(repo NullableString) !CallResult[WorktreeInclude] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_worktree_include', wire_args)!
	return typed_error[WorktreeInclude](host_reply, decode_worktree_include_1301)
}

// Upstream command: vcsWorktrees; wire: vcs_worktrees; typedError invocation.
pub fn (mut client Commands) vcs_worktrees(repo NullableString) !CallResult[[]Worktree] {
	mut wire_args := map[string]json2.Any{}
	wire_args['repo'] = encode_nullable_string_1321(&repo)
	host_reply := client.host.invoke('vcs_worktrees', wire_args)!
	return typed_error[[]Worktree](host_reply, decode_worktree_3442)
}

// /**  Create Patch › Save to file. */
// Upstream command: vcsWritePatch; wire: vcs_write_patch; typedError invocation.
pub fn (mut client Commands) vcs_write_patch(path string, patch string, encoding NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['patch'] = encode_string_1313(&patch)
	wire_args['encoding'] = encode_nullable_string_1321(&encoding)
	host_reply := client.host.invoke('vcs_write_patch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  The browsers installed on this machine. */
// Upstream command: webBrowsers; wire: web_browsers; typedError invocation.
pub fn (mut client Commands) web_browsers() !CallResult[[]Browser] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('web_browsers', wire_args)!
	return typed_error[[]Browser](host_reply, decode_browser_3443)
}

// /**
// 	 *  Custom properties declared in `doc` (from its current text, first) and in the project's
// 	 *  other stylesheets (from the index, so kept up to date as files change).
// 	 */
// Upstream command: webCssVariables; wire: web_css_variables; typedError invocation.
pub fn (mut client Commands) web_css_variables(doc DocId) !CallResult[[]CssVariable] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('web_css_variables', wire_args)!
	return typed_error[[]CssVariable](host_reply, decode_css_variable_3444)
}

// /**  The web reference at `pos` of `doc` and its targets; `None` when there is no reference. */
// Upstream command: webGoto; wire: web_goto; typedError invocation.
pub fn (mut client Commands) web_goto(doc DocId, pos Pos) !CallResult[NullableWebGotoResultValue] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	wire_args['pos'] = encode_pos_904(&pos)
	host_reply := client.host.invoke('web_goto', wire_args)!
	return typed_error[NullableWebGotoResultValue](host_reply, decode_nullable_web_goto_result_value_3446)
}

// /**  Opens `url` in `browser` (an id from `web_browsers`), or the default browser. */
// Upstream command: webOpen; wire: web_open; typedError invocation.
pub fn (mut client Commands) web_open(url string, browser NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_string_1313(&url)
	wire_args['browser'] = encode_nullable_string_1321(&browser)
	host_reply := client.host.invoke('web_open', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Whether `url` (a server on this machine) answers with an HTML document, i.e. has a page to open. */
// Upstream command: webServesPage; wire: web_serves_page; typedError invocation.
pub fn (mut client Commands) web_serves_page(url string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_string_1313(&url)
	host_reply := client.host.invoke('web_serves_page', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  Paths in an HTML document or stylesheet that name no existing file. */
// Upstream command: webUnresolvedReferences; wire: web_unresolved_references; typedError invocation.
pub fn (mut client Commands) web_unresolved_references(doc DocId) !CallResult[[]FileReference] {
	mut wire_args := map[string]json2.Any{}
	wire_args['doc'] = encode_doc_id_430(&doc)
	host_reply := client.host.invoke('web_unresolved_references', wire_args)!
	return typed_error[[]FileReference](host_reply, decode_file_reference_3447)
}

// /**
// 	 *  The built-in server's URL for `path` (started on first use). A file whose language is
// 	 *  HTML (Settings › File Types can make it so) is served as a page, whatever its extension.
// 	 */
// Upstream command: webUrl; wire: web_url; typedError invocation.
pub fn (mut client Commands) web_url(path IpcPath) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_ipc_path_680(&path)
	host_reply := client.host.invoke('web_url', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Acquires the interactive prompt turn for a batch close and brings this window forward.
// 	 *  Returns `false` if the batch was cancelled while waiting.
// 	 */
// Upstream command: windowBeginPrompt; wire: window_begin_prompt; direct invocation.
pub fn (mut client Commands) window_begin_prompt() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_begin_prompt', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// Upstream command: windowCloseContext; wire: window_close_context; direct invocation.
pub fn (mut client Commands) window_close_context() !CloseContext {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_close_context', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_close_context_208(&(host_reply.value)) or { return err }
}

// /**  Release the opening window's reservation after navigation or cancellation. */
// Upstream command: windowCompleteLaunch; wire: window_complete_launch; typedError invocation.
pub fn (mut client Commands) window_complete_launch() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_complete_launch', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Focuses the next / previous window (⌘` / ⇧⌘`). */
// Upstream command: windowCycle; wire: window_cycle; direct invocation.
pub fn (mut client Commands) window_cycle(forward bool) !json2.Null {
	mut wire_args := map[string]json2.Any{}
	wire_args['forward'] = encode_bool_1319(&forward)
	host_reply := client.host.invoke('window_cycle', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Drags `paths` (local files and folders) out of `window` while the primary mouse button is
// 	 *  still down, so the app they are dropped on copies them (#2867). Resolves when the drag ends,
// 	 *  with whether a target took the files.
// 	 */
// Upstream command: windowDragFiles; wire: window_drag_files; typedError invocation.
pub fn (mut client Commands) window_drag_files(paths []string) !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	wire_args['paths'] = encode_string_1323(&paths)
	host_reply := client.host.invoke('window_drag_files', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  Releases the interactive prompt turn held by this window. */
// Upstream command: windowEndPrompt; wire: window_end_prompt; direct invocation.
pub fn (mut client Commands) window_end_prompt() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_end_prompt', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Flash (`true`) or stop flashing (`false`) this window's taskbar button, like IDEA when a
// 	 *  breakpoint is hit while the window is in the background (macOS bounces the dock icon,
// 	 *  Linux sets the urgency hint). A focused window is never flashed: the user is already
// 	 *  looking at it, and re-flashing it would steal attention for nothing.
// 	 */
// Upstream command: windowFlashTaskbar; wire: window_flash_taskbar; typedError invocation.
pub fn (mut client Commands) window_flash_taskbar(flash bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['flash'] = encode_bool_1319(&flash)
	host_reply := client.host.invoke('window_flash_taskbar', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  This window kept its project open (unsaved-changes prompt cancelled); stops a batch close. */
// Upstream command: windowGroupCancelClose; wire: window_group_cancel_close; direct invocation.
pub fn (mut client Commands) window_group_cancel_close() !json2.Null {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_group_cancel_close', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_json2_null_3091(&(host_reply.value)) or { return err }
}

// Upstream command: windowGroupClose; wire: window_group_close; typedError invocation.
pub fn (mut client Commands) window_group_close(label string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('window_group_close', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Closes several project tabs one by one (each asks about its own unsaved changes), then selects `keep`. */
// Upstream command: windowGroupCloseTabs; wire: window_group_close_tabs; typedError invocation.
pub fn (mut client Commands) window_group_close_tabs(keep string, labels []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['keep'] = encode_string_1313(&keep)
	wire_args['labels'] = encode_string_1323(&labels)
	host_reply := client.host.invoke('window_group_close_tabs', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: windowGroupCurrent; wire: window_group_current; typedError invocation.
pub fn (mut client Commands) window_group_current() !CallResult[[]WindowTabSerialize] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_group_current', wire_args)!
	return typed_error[[]WindowTabSerialize](host_reply, decode_window_tab_serialize_3448)
}

// Upstream command: windowGroupDetach; wire: window_group_detach; typedError invocation.
pub fn (mut client Commands) window_group_detach(label string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('window_group_detach', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Adds window `label` to this window's group as a new project tab and selects it. Unlike
// 	 *  [`window_group_merge`], unrelated windows keep their own group.
// 	 */
// Upstream command: windowGroupJoin; wire: window_group_join; typedError invocation.
pub fn (mut client Commands) window_group_join(label string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('window_group_join', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: windowGroupMerge; wire: window_group_merge; typedError invocation.
pub fn (mut client Commands) window_group_merge() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_group_merge', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: windowGroupReorder; wire: window_group_reorder; typedError invocation.
pub fn (mut client Commands) window_group_reorder(labels []string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['labels'] = encode_string_1323(&labels)
	host_reply := client.host.invoke('window_group_reorder', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: windowGroupRestore; wire: window_group_restore; typedError invocation.
pub fn (mut client Commands) window_group_restore() !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_group_restore', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// Upstream command: windowGroupSelect; wire: window_group_select; typedError invocation.
pub fn (mut client Commands) window_group_select(label string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['label'] = encode_string_1313(&label)
	host_reply := client.host.invoke('window_group_select', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Whether this window is in native full screen (on macOS, also a tab of a fullscreen group). */
// Upstream command: windowIsFullscreen; wire: window_is_fullscreen; direct invocation.
pub fn (mut client Commands) window_is_fullscreen() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_is_fullscreen', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**  Opens an empty (welcome) window; returns its label. */
// Upstream command: windowNew; wire: window_new; typedError invocation.
pub fn (mut client Commands) window_new() !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_new', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// /**
// 	 *  Opens this window's Get from VCS window (or focuses it), filling in `url` when given.
// 	 *  `background` (`#rrggbb`) paints a new window until its page has loaded.
// 	 */
// Upstream command: windowOpenClone; wire: window_open_clone; typedError invocation.
pub fn (mut client Commands) window_open_clone(url NullableString, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['url'] = encode_nullable_string_1321(&url)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_clone', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens a window listing the files that differ between two revisions of this window's project.
// 	 *  `background` (`#rrggbb`) paints it until its page has loaded.
// 	 */
// Upstream command: windowOpenComparison; wire: window_open_comparison; typedError invocation.
pub fn (mut client Commands) window_open_comparison(comparison ComparisonLaunch, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['comparison'] = encode_comparison_launch_246(&comparison)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_comparison', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens this window's Remote Development window (or focuses it). `background` (`#rrggbb`)
// 	 *  paints a new window until its page has loaded.
// 	 */
// Upstream command: windowOpenConnect; wire: window_open_connect; typedError invocation.
pub fn (mut client Commands) window_open_connect(background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_connect', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens this window's Sync with Deployed window comparing `paths` with `server` (or hands them
// 	 *  to the open one). `background` (`#rrggbb`) paints a new window until its page has loaded.
// 	 */
// Upstream command: windowOpenDeployment; wire: window_open_deployment; typedError invocation.
pub fn (mut client Commands) window_open_deployment(server string, paths []string, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['server'] = encode_string_1313(&server)
	wire_args['paths'] = encode_string_1323(&paths)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_deployment', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens a window showing `diff` next to this window ("Show Diff in New Window").
// 	 *  `background` (`#rrggbb`) paints it until its page has loaded.
// 	 */
// Upstream command: windowOpenDiff; wire: window_open_diff; typedError invocation.
pub fn (mut client Commands) window_open_diff(diff DiffLaunchDeserialize, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['diff'] = encode_diff_launch_deserialize_410(&diff)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_diff', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens a lightweight editor window for `editor` next to this project window ("Open in New Window").
// 	 *  `background` (`#rrggbb`) paints it until its page has loaded.
// 	 */
// Upstream command: windowOpenEditor; wire: window_open_editor; typedError invocation.
pub fn (mut client Commands) window_open_editor(editor EditorLaunchDeserialize, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['editor'] = encode_editor_launch_deserialize_465(&editor)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_editor', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Detaches an editor tab: opens `file` in a forced new window (`project`, None
// 	 *  for LightEdit, decided by the caller), bypassing the focus-an-existing-window
// 	 *  routing of [`window_open_project`] / [`window_open_files`].
// 	 */
// Upstream command: windowOpenFileInNewWindow; wire: window_open_file_in_new_window; typedError invocation.
pub fn (mut client Commands) window_open_file_in_new_window(project NullableString, file string) !CallResult[OpenOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['project'] = encode_nullable_string_1321(&project)
	wire_args['file'] = encode_string_1313(&file)
	host_reply := client.host.invoke('window_open_file_in_new_window', wire_args)!
	return typed_error[OpenOutcome](host_reply, decode_open_outcome_839)
}

// /**
// 	 *  Loose `files` opened from a window without a local project: a file inside a local project
// 	 *  open in some window goes to that window, the others to the LightEdit window (this one,
// 	 *  another, or a new one from a remote project window). Returns the files this window opens
// 	 *  itself, in LightEdit.
// 	 */
// Upstream command: windowOpenFiles; wire: window_open_files; typedError invocation.
pub fn (mut client Commands) window_open_files(files []string) !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['files'] = encode_string_1323(&files)
	host_reply := client.host.invoke('window_open_files', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  Opens this window's New Project window (or focuses it). `background` (`#rrggbb`) paints a new
// 	 *  window until its page has loaded.
// 	 */
// Upstream command: windowOpenNewProject; wire: window_open_new_project; typedError invocation.
pub fn (mut client Commands) window_open_new_project(background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_new_project', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Opens `path` in a new window (`new_window`) or tells the caller to open it
// 	 *  itself (`current`). A project already open in some window is focused instead.
// 	 *  `files` then open in that project's editor.
// 	 */
// Upstream command: windowOpenProject; wire: window_open_project; typedError invocation.
pub fn (mut client Commands) window_open_project(path string, new_window bool, files []string) !CallResult[OpenOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['newWindow'] = encode_bool_1319(&new_window)
	wire_args['files'] = encode_string_1323(&files)
	host_reply := client.host.invoke('window_open_project', wire_args)!
	return typed_error[OpenOutcome](host_reply, decode_open_outcome_839)
}

// /**  Projects open in project windows, in window order (title bar project widget). */
// Upstream command: windowOpenProjects; wire: window_open_projects; typedError invocation.
pub fn (mut client Commands) window_open_projects() !CallResult[[]OpenProject] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_open_projects', wire_args)!
	return typed_error[[]OpenProject](host_reply, decode_open_project_3449)
}

// /**
// 	 *  [`window_open_project`] for folder `path` of `target` (an SSH host or a WSL distribution;
// 	 *  Remote Development); a new window connects itself.
// 	 */
// Upstream command: windowOpenRemote; wire: window_open_remote; typedError invocation.
pub fn (mut client Commands) window_open_remote(target RemoteTarget, path string, new_window bool) !CallResult[OpenOutcome] {
	mut wire_args := map[string]json2.Any{}
	wire_args['target'] = encode_remote_target_1030(&target)
	wire_args['path'] = encode_string_1313(&path)
	wire_args['newWindow'] = encode_bool_1319(&new_window)
	host_reply := client.host.invoke('window_open_remote', wire_args)!
	return typed_error[OpenOutcome](host_reply, decode_open_outcome_839)
}

// /**
// 	 *  Opens this window's Settings window on `page` (or focuses it and navigates);
// 	 *  `new_projects` edits the global layer only ("Settings for New Projects").
// 	 *  `background` (`#rrggbb`) paints a new window until its page has loaded.
// 	 */
// Upstream command: windowOpenSettings; wire: window_open_settings; typedError invocation.
pub fn (mut client Commands) window_open_settings(page NullableString, new_projects bool, background NullableString) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['page'] = encode_nullable_string_1321(&page)
	wire_args['newProjects'] = encode_bool_1319(&new_projects)
	wire_args['background'] = encode_nullable_string_1321(&background)
	host_reply := client.host.invoke('window_open_settings', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Signals that this window passed its close checks and waits for peers closing in the same
// 	 *  batch/tab group so they hide together in one frame. Returns `false` if the batch was cancelled.
// 	 */
// Upstream command: windowReadyToClose; wire: window_ready_to_close; direct invocation.
pub fn (mut client Commands) window_ready_to_close() !bool {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_ready_to_close', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_bool_1319(&(host_reply.value)) or { return err }
}

// /**  Appearance › Smooth scrolling for this window's web view (Linux only) */
// Upstream command: windowSetSmoothScrolling; wire: window_set_smooth_scrolling; typedError invocation.
pub fn (mut client Commands) window_set_smooth_scrolling(enabled bool) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['enabled'] = encode_bool_1319(&enabled)
	host_reply := client.host.invoke('window_set_smooth_scrolling', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**  Height of the web title bar in native logical pixels (CSS height × IDE zoom). */
// Upstream command: windowSetTitlebarHeight; wire: window_set_titlebar_height; typedError invocation.
pub fn (mut client Commands) window_set_titlebar_height(height NullableF64) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['height'] = encode_nullable_f64_1326(&height)
	host_reply := client.host.invoke('window_set_titlebar_height', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  Starts dragging `window` while the primary mouse button is still down; returns whether a drag began.
// 	 *
// 	 *  macOS WebKit can deliver a tap's `mousedown` after the button is already up. AppKit would then run
// 	 *  its drag loop with no release left to end it, and the window follows the pointer until the next click.
// 	 */
// Upstream command: windowStartDrag; wire: window_start_drag; typedError invocation.
pub fn (mut client Commands) window_start_drag() !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_start_drag', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  What this window was opened for (taken once). */
// Upstream command: windowTakeLaunch; wire: window_take_launch; direct invocation.
pub fn (mut client Commands) window_take_launch() !NullableWindowTakeLaunchResultValue {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_take_launch', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_window_take_launch_result_value_3451(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Local bootstrap snapshot for a `settings-<parent>` window, avoiding a sequential
// 	 *  startup IPC waterfall and any blocking SSH `project_current` round-trip before first paint.
// 	 */
// Upstream command: windowTakeSettingsInit; wire: window_take_settings_init; direct invocation.
pub fn (mut client Commands) window_take_settings_init() !SettingsWindowInitSerialize {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_take_settings_init', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_settings_window_init_serialize_1108(&(host_reply.value)) or { return err }
}

// Upstream command: windowToggleFullscreen; wire: window_toggle_fullscreen; typedError invocation.
pub fn (mut client Commands) window_toggle_fullscreen() !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_toggle_fullscreen', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// /**  Fills the work area without the platform zoom animation. Returns whether it is filled now. */
// Upstream command: windowToggleZoom; wire: window_toggle_zoom; typedError invocation.
pub fn (mut client Commands) window_toggle_zoom() !CallResult[bool] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('window_toggle_zoom', wire_args)!
	return typed_error[bool](host_reply, decode_bool_1319)
}

// Upstream command: workspaceAttach; wire: workspace_attach; typedError invocation.
pub fn (mut client Commands) workspace_attach(path string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('workspace_attach', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: workspaceCreate; wire: workspace_create; typedError invocation.
pub fn (mut client Commands) workspace_create(path string, name string, projects []string) !CallResult[string] {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	wire_args['name'] = encode_string_1313(&name)
	wire_args['projects'] = encode_string_1323(&projects)
	host_reply := client.host.invoke('workspace_create', wire_args)!
	return typed_error[string](host_reply, decode_string_1313)
}

// Upstream command: workspaceDiscoverProjects; wire: workspace_discover_projects; typedError invocation.
pub fn (mut client Commands) workspace_discover_projects(request RequestId, folders []string) !CallResult[ProjectDiscovery] {
	mut wire_args := map[string]json2.Any{}
	wire_args['request'] = encode_request_id_1037(&request)
	wire_args['folders'] = encode_string_1323(&folders)
	host_reply := client.host.invoke('workspace_discover_projects', wire_args)!
	return typed_error[ProjectDiscovery](host_reply, decode_project_discovery_931)
}

// Upstream command: workspaceUpdate; wire: workspace_update; typedError invocation.
pub fn (mut client Commands) workspace_update(name string, projects []string) !CallResult[ProjectInfoSerialize] {
	mut wire_args := map[string]json2.Any{}
	wire_args['name'] = encode_string_1313(&name)
	wire_args['projects'] = encode_string_1323(&projects)
	host_reply := client.host.invoke('workspace_update', wire_args)!
	return typed_error[ProjectInfoSerialize](host_reply, decode_project_info_serialize_935)
}

// /**
// 	 *  Installed WSL distros, for the "Connect to WSL" picker. `wsl.exe` can stall while the WSL
// 	 *  service starts, so the wait is bounded.
// 	 */
// Upstream command: wslDistros; wire: wsl_distros; typedError invocation.
pub fn (mut client Commands) wsl_distros() !CallResult[[]string] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('wsl_distros', wire_args)!
	return typed_error[[]string](host_reply, decode_string_1323)
}

// /**
// 	 *  The WSL project a `\\wsl.localhost\<distro>\…` folder stands for, so the frontend opens it
// 	 *  through the distro and not as a network folder. `None` for any other path.
// 	 */
// Upstream command: wslResolve; wire: wsl_resolve; direct invocation.
pub fn (mut client Commands) wsl_resolve(path string) !NullableWslResolveResultValue {
	mut wire_args := map[string]json2.Any{}
	wire_args['path'] = encode_string_1313(&path)
	host_reply := client.host.invoke('wsl_resolve', wire_args)!
	if host_reply.rejected {
		return RejectedValueError{ value: host_reply.value }
	}
	return decode_nullable_wsl_resolve_result_value_3453(&(host_reply.value)) or { return err }
}

// /**
// 	 *  Writes the BSP config at the project root with `tool`, then restarts the project's
// 	 *  sourcekit-lsp so it reads it.
// 	 */
// Upstream command: xcodeBspGenerate; wire: xcode_bsp_generate; typedError invocation.
pub fn (mut client Commands) xcode_bsp_generate(tool string, container string) !CallResult[json2.Null] {
	mut wire_args := map[string]json2.Any{}
	wire_args['tool'] = encode_string_1313(&tool)
	wire_args['container'] = encode_string_1313(&container)
	host_reply := client.host.invoke('xcode_bsp_generate', wire_args)!
	return typed_error[json2.Null](host_reply, decode_json2_null_3091)
}

// /**
// 	 *  What the project root needs for code insight in its Xcode project; `None` when it has no
// 	 *  Xcode project, or already has a BSP config.
// 	 */
// Upstream command: xcodeBspSetup; wire: xcode_bsp_setup; typedError invocation.
pub fn (mut client Commands) xcode_bsp_setup() !CallResult[NullableXcodeBspSetupResultValue] {
	mut wire_args := map[string]json2.Any{}
	host_reply := client.host.invoke('xcode_bsp_setup', wire_args)!
	return typed_error[NullableXcodeBspSetupResultValue](host_reply, decode_nullable_xcode_bsp_setup_result_value_3455)
}
