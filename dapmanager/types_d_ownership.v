// Native translation of crates/ide-dap/src/lib.rs at 37e2e250.
module dapmanager

import time

pub const notebook_adapter = 'jupyter-kernel'
pub const notebook_cell_scheme = 'vscode-notebook-cell:'
pub const hot_code_replace_adapters = ['java-debug']
pub const jvm_memory_adapters = ['java-debug', 'kotlin-debug-adapter', 'kotlin-lsp']
pub const init_timeout = 20 * time.second
pub const request_timeout = 30 * time.second
pub const shutdown_timeout = 3 * time.second
pub const hot_swap_timeout = 120 * time.second
pub const max_frames = u64(400)
pub const run_link = '__openideaRun'
pub const free_port_placeholder = r'${freePort}'
pub const max_read = u32(65536)
pub const max_instructions = u32(1000)

pub struct LaunchConfig implements IClone {
pub mut:
	name       string
	adapter    string
	request    string
	program    ?string
	args       []string
	cwd        ?string
	env        map[string]string
	extra_json ?string
}

pub struct Breakpoint implements IClone {
pub mut:
	line          u32
	condition     ?string
	hit_condition ?string
	log_message   ?string
	enabled       bool
}

pub struct FunctionBreakpoint implements IClone {
pub mut:
	name          string
	condition     ?string
	hit_condition ?string
	enabled       bool
}

pub struct DataBreakpoint implements IClone {
pub mut:
	data_id       string
	access_type   ?string
	condition     ?string
	hit_condition ?string
	enabled       bool
}

pub struct DataBreakpointInfo implements IClone {
pub mut:
	data_id      ?string
	description  string
	access_types []string
}

pub struct StepInTarget implements IClone {
pub mut:
	id         i64
	label      string
	line       ?u32
	column     ?u32
	end_column ?u32
}

pub struct DebugCapabilities implements IClone {
pub mut:
	restart_frame               bool
	step_in_targets             bool
	function_breakpoints        bool
	data_breakpoints            bool
	set_value                   bool
	conditional_breakpoints     bool
	hit_conditional_breakpoints bool
	log_points                  bool
	hot_code_replace            bool
	jvm_memory                  bool
	jvm_instances               bool
	jvm_heap                    bool
	js_page                     bool
	live_evaluate               bool
	stream_trace                bool
	read_memory                 bool
	disassemble                 bool
	instruction_stepping        bool
}

pub struct HotSwapResult implements IClone {
pub mut:
	changed_classes []string
	error_message   ?string
}

pub struct BreakpointState implements IClone {
pub mut:
	line     u32
	verified bool
	message  ?string
}

pub struct ThreadInfo implements IClone {
pub mut:
	id   i64
	name string
}

pub struct StackFrame implements IClone {
pub mut:
	id                            i64
	name                          string
	path                          ?string
	line                          u32
	column                        u32
	presentation_hint             ?string
	instruction_pointer_reference ?string
}

pub struct Scope implements IClone {
pub mut:
	name                string
	variables_reference i64
	expensive           bool
}

pub struct Variable implements IClone {
pub mut:
	name                string
	value               string
	type_name           ?string
	variables_reference i64
	evaluate_name       ?string
	lazy                bool
	memory_reference    ?string
}

pub struct DebugCompletion implements IClone {
pub mut:
	label     string
	text      ?string
	kind      ?string
	detail    ?string
	sort_text ?string
}

pub struct ExceptionFilter implements IClone {
pub mut:
	filter             string
	label              string
	description        ?string
	default_enabled    bool
	supports_condition bool
}

pub struct SessionExceptionFilters implements IClone {
pub mut:
	session u64
	adapter string
	filters []ExceptionFilter
	classes ?ExceptionClassSupport
}

pub struct SessionInfo implements IClone {
pub mut:
	id      u64
	name    string
	adapter string
	parent  ?u64
}

pub struct DebugServer implements IClone {
pub mut:
	host ?string
	port u16
}

pub enum StepKind {
	over
	into
	out
}

pub enum HotReloadReason {
	manual
	save
}

enum ConfigOutcome {
	done
	stopped
	cancelled
}
