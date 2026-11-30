module pluginruntime

import time

pub const api_version = '1.19'
pub const engine_version = '1.19.0'
pub const epoch_tick = 10 * time.millisecond
pub const max_text = 1 << 20
pub const max_clipboard_bytes = 16 << 20
pub const max_title = 256
pub const stderr_capacity = 256 << 10
pub const cancelled = 'was cancelled'
const plugin_package_prefix = 'openidea:plugin/'
pub const max_syntax_items = 200_000
pub const max_batch = 1000
pub const max_provider_items = 10_000
pub const max_semantic_tokens = 1 << 16
pub const max_token_modifiers = 8
pub const max_hover_bytes = 64 * 1024
pub const max_table_rows = 2000
pub const max_view_items = 20_000
pub const max_cell = 64 << 10
// HTML is retained as inert source data. Native consumers must render a native
// unsupported-content message, never start a browser or execute this payload.
pub const max_html = 4 << 20
pub const max_additional_edits = 100
pub const max_file_operations = 1000
pub const max_commit_problems = 50
pub const max_service_tabs = 8
pub const max_log_toggles = 8
pub const max_log_args = 256
pub const max_log_arg = 4096

pub struct Limits {
pub:
	fuel         u64           = 5_000_000_000
	timeout      time.Duration = 5 * time.second
	background   time.Duration = 60 * time.second
	memory_bytes u64           = 256 << 20
}

pub enum SettingsTargetKind {
	page
	permissions
}

pub struct SettingsTarget implements IClone {
pub:
	kind SettingsTargetKind
	page ?string
}
