module dapmanager

import time
import x.json2

// A backend owns its implementation in context; callbacks borrow that owner.
// OpenIDEA's Connection, Session, adapter and JVM sibling engines are imported
// dependencies. Manager policy, state transitions and request ordering stay here.
pub interface DependencyContext {
	description() string
}

pub struct MissingDependencyContext {}

pub fn (_ MissingDependencyContext) description() string { return 'untranslated DAP dependencies' }

pub struct SourceMirror implements IClone {
pub:
	handle u64
	root   string
}

pub struct InstructionSlot implements IClone {
pub:
	value ?Instruction
}

pub struct SessionResources implements IClone {
pub:
	connection u64
	mirrors    []u64
	jdwp_links []u64
}

pub struct Dependencies {
pub:
	release_resources         fn (&DependencyContext, SessionResources) = absent_release_resources
	context                   DependencyContext                         = MissingDependencyContext{}
	discard_reply             fn (&DependencyContext, &Session, u64) !  = missing_discard_reply
	free_port                 fn () !u16 = native_free_port
	resolve_adapter           fn (&DependencyContext, string, string) !AdapterSpec                       = missing_resolve_adapter
	set_browser_profile       fn (&DependencyContext, json2.Any, string) !json2.Any                      = missing_set_browser_profile
	require_debugpy_port      fn (&DependencyContext, &json2.Any) !                                      = missing_require_debugpy_port
	cargo_build               fn (&DependencyContext, &CargoBuild, &CancellationToken) !string           = missing_cargo_build
	enable_node_inspector     fn (&DependencyContext, u32, &CancellationToken) !u16                      = missing_enable_node_inspector
	launch                    fn (&DependencyContext, &AdapterSpec, ?u16, &CancellationToken) !AdapterIo = missing_launch
	open_connection           fn (&DependencyContext, &AdapterIo) !u64 = missing_open_connection
	release_io                fn (&DependencyContext, &AdapterIo) !    = missing_release_io
	request                   fn (&DependencyContext, &Session, string, json2.Any, time.Duration, &CancellationToken) !json2.Any = missing_request
	send_request              fn (&DependencyContext, &Session, string, json2.Any, &CancellationToken) !u64                      = missing_send_request
	wait_reply                fn (&DependencyContext, &Session, u64, &CancellationToken) !json2.Any             = missing_wait_reply
	wait_startup              fn (&DependencyContext, &Session, StartupWait, &CancellationToken) !StartupSignal = missing_wait_startup
	close_connection          fn (&DependencyContext, &Session) !                  = missing_close_connection
	kill_processes            fn (&DependencyContext, &Session) !                  = missing_kill_processes
	stderr_tail               fn (&DependencyContext, &Session) []string           = missing_stderr_tail
	event_loop                fn (&DependencyContext, WeakDebugManager, Session) ! = missing_event_loop
	drain_output              fn (&DependencyContext, Session) !                   = missing_drain_output
	session_operation         fn (&DependencyContext, &Session, SessionOperation, json2.Any, &CancellationToken) !json2.Any = missing_session_operation
	source_mirror             fn (&DependencyContext, string) !SourceMirror            = missing_source_mirror
	attach_target             fn (&DependencyContext, &json2.Any) ?JdwpTarget          = missing_attach_target
	local_jdwp_port           fn (&DependencyContext, &json2.Any) ?u16                 = missing_local_jdwp_port
	listen_relay              fn (&DependencyContext, u16) bool                        = missing_listen_relay
	find_attached_jvm         fn (&DependencyContext, &Session, u16, &BackendHandle) ! = missing_find_attached_jvm
	start_jdwp_link           fn (&DependencyContext, &Session, JdwpTarget) !JdwpLink  = missing_start_jdwp_link
	send_breakpoints          fn (&DependencyContext, &Session, string, &[]Breakpoint, ?u32, &CancellationToken) ![]BreakpointState = missing_send_breakpoints
	send_function_breakpoints fn (&DependencyContext, &Session, &[]FunctionBreakpoint, &CancellationToken) ![]BreakpointState       = missing_send_function_breakpoints
	send_data_breakpoints     fn (&DependencyContext, &Session, &[]DataBreakpoint, &CancellationToken) ![]BreakpointState           = missing_send_data_breakpoints
	exception_support         fn (&DependencyContext, &Session) ?ExceptionClassSupport = missing_exception_support
	arm_exception_classes     fn (&DependencyContext, &Session, &[]ExceptionClassBreakpoint, bool, &CancellationToken) ! = missing_arm_exception_classes
	client_path               fn (&DependencyContext, &Session, string) ?string                             = missing_client_path
	program_input             fn (&DependencyContext, &Session, string) !                                   = missing_program_input
	memory_block              fn (&DependencyContext, &json2.Any, u32) !MemoryBlock                         = missing_memory_block
	instructions              fn (&DependencyContext, &json2.Any) ![]InstructionSlot                        = missing_instructions
	instruction_at            fn (&DependencyContext, &[]InstructionSlot, string, u32) !bool                = missing_instruction_at
	jvm_classes               fn (&DependencyContext, &Session) !JvmMemoryResult                            = missing_jvm_classes
	jvm_heap                  fn (&DependencyContext, &Session, string, &CancellationToken) !JvmHeapOutcome = missing_jvm_heap
	jvm_threads               fn (&DependencyContext, &Session, ?string) !JvmThreadsResult                  = missing_jvm_threads
	debugged_threads          fn (&DependencyContext, &Session, u32, ?string) !JvmThreadsResult             = missing_debugged_threads
	attached_to_run           fn (&DependencyContext, &Session, u64, u32) bool                         = missing_attached_to_run
	debugs_jvm                fn (&DependencyContext, &Session, u32) bool                              = missing_debugs_jvm
	jvm_instances             fn (&DependencyContext, &Session, string, u32) !JvmInstancesResult       = missing_jvm_instances
	jvm_fields                fn (&DependencyContext, &Session, JvmObjectRef) !JvmFieldsResult         = missing_jvm_fields
	jvm_referrers             fn (&DependencyContext, &Session, JvmObjectRef, u32) !JvmReferrersResult = missing_jvm_referrers
	trace_run                 fn (&DependencyContext, &DebugManager, &Session, i64, &json2.Any, &CancellationToken, &ProgressSink) !TraceRun = missing_trace_run
	trace_abort               fn (&DependencyContext, &Session) !OptionalAbortState = missing_trace_abort
}

fn missing_resolve_adapter(_ &DependencyContext, _ string, _ string) !AdapterSpec {
	return failure(.unavailable, 'native DAP dependency resolve_adapter is not translated yet')
}

fn missing_set_browser_profile(_ &DependencyContext, _ json2.Any, _ string) !json2.Any {
	return failure(.unavailable, 'native DAP dependency set_browser_profile is not translated yet')
}

fn missing_require_debugpy_port(_ &DependencyContext, _ &json2.Any) ! {
	return failure(.unavailable, 'native DAP dependency require_debugpy_port is not translated yet')
}

fn missing_cargo_build(_ &DependencyContext, _ &CargoBuild, _ &CancellationToken) !string {
	return failure(.unavailable, 'native DAP dependency cargo_build is not translated yet')
}

fn missing_enable_node_inspector(_ &DependencyContext, _ u32, _ &CancellationToken) !u16 {
	return failure(.unavailable, 'native DAP dependency enable_node_inspector is not translated yet')
}

fn missing_launch(_ &DependencyContext, _ &AdapterSpec, _ ?u16, _ &CancellationToken) !AdapterIo {
	return failure(.unavailable, 'native DAP dependency launch is not translated yet')
}

fn missing_open_connection(_ &DependencyContext, _ &AdapterIo) !u64 {
	return failure(.unavailable, 'native DAP dependency open_connection is not translated yet')
}

fn missing_release_io(_ &DependencyContext, _ &AdapterIo) ! {
	return failure(.unavailable, 'native DAP dependency release_io is not translated yet')
}

fn missing_request(_ &DependencyContext, _ &Session, _ string, _ json2.Any, _ time.Duration, _ &CancellationToken) !json2.Any {
	return failure(.unavailable, 'native DAP dependency request is not translated yet')
}

fn missing_send_request(_ &DependencyContext, _ &Session, _ string, _ json2.Any, _ &CancellationToken) !u64 {
	return failure(.unavailable, 'native DAP dependency send_request is not translated yet')
}

fn missing_wait_reply(_ &DependencyContext, _ &Session, _ u64, _ &CancellationToken) !json2.Any {
	return failure(.unavailable, 'native DAP dependency wait_reply is not translated yet')
}

fn missing_wait_startup(_ &DependencyContext, _ &Session, _ StartupWait, _ &CancellationToken) !StartupSignal {
	return failure(.unavailable, 'native DAP dependency wait_startup is not translated yet')
}

fn missing_close_connection(_ &DependencyContext, _ &Session) ! {
	return failure(.unavailable, 'native DAP dependency close_connection is not translated yet')
}

fn missing_kill_processes(_ &DependencyContext, _ &Session) ! {
	return failure(.unavailable, 'native DAP dependency kill_processes is not translated yet')
}

fn missing_stderr_tail(_ &DependencyContext, _ &Session) []string { return []string{} }

fn missing_event_loop(_ &DependencyContext, _ WeakDebugManager, _ Session) ! {
	return failure(.unavailable, 'native DAP dependency event_loop is not translated yet')
}

fn missing_drain_output(_ &DependencyContext, _ Session) ! {
	return failure(.unavailable, 'native DAP dependency drain_output is not translated yet')
}

fn missing_session_operation(_ &DependencyContext, _ &Session, _ SessionOperation, _ json2.Any, _ &CancellationToken) !json2.Any {
	return failure(.unavailable, 'native DAP dependency session_operation is not translated yet')
}

fn missing_source_mirror(_ &DependencyContext, _ string) !SourceMirror {
	return failure(.unavailable, 'native DAP dependency source_mirror is not translated yet')
}

fn missing_attach_target(_ &DependencyContext, _ &json2.Any) ?JdwpTarget { return none }

fn missing_local_jdwp_port(_ &DependencyContext, _ &json2.Any) ?u16 { return none }

fn missing_listen_relay(_ &DependencyContext, _ u16) bool { return false }

fn missing_find_attached_jvm(_ &DependencyContext, _ &Session, _ u16, _ &BackendHandle) ! {
	return failure(.unavailable, 'native DAP dependency find_attached_jvm is not translated yet')
}

fn missing_start_jdwp_link(_ &DependencyContext, _ &Session, _ JdwpTarget) !JdwpLink {
	return failure(.unavailable, 'native DAP dependency start_jdwp_link is not translated yet')
}

fn missing_send_breakpoints(_ &DependencyContext, _ &Session, _ string, _ &[]Breakpoint, _ ?u32, _ &CancellationToken) ![]BreakpointState {
	return failure(.unavailable, 'native DAP dependency send_breakpoints is not translated yet')
}

fn missing_send_function_breakpoints(_ &DependencyContext, _ &Session, _ &[]FunctionBreakpoint, _ &CancellationToken) ![]BreakpointState {
	return failure(.unavailable, 'native DAP dependency send_function_breakpoints is not translated yet')
}

fn missing_send_data_breakpoints(_ &DependencyContext, _ &Session, _ &[]DataBreakpoint, _ &CancellationToken) ![]BreakpointState {
	return failure(.unavailable, 'native DAP dependency send_data_breakpoints is not translated yet')
}

fn missing_exception_support(_ &DependencyContext, _ &Session) ?ExceptionClassSupport {
	return none
}

fn missing_arm_exception_classes(_ &DependencyContext, _ &Session, _ &[]ExceptionClassBreakpoint, _ bool, _ &CancellationToken) ! {
	return failure(.unavailable, 'native DAP dependency arm_exception_classes is not translated yet')
}

fn missing_client_path(_ &DependencyContext, _ &Session, _ string) ?string { return none }

fn missing_program_input(_ &DependencyContext, _ &Session, _ string) ! {
	return failure(.unavailable, 'native DAP dependency program_input is not translated yet')
}

fn missing_memory_block(_ &DependencyContext, _ &json2.Any, _ u32) !MemoryBlock {
	return failure(.unavailable, 'native DAP dependency memory_block is not translated yet')
}

fn missing_instructions(_ &DependencyContext, _ &json2.Any) ![]InstructionSlot {
	return failure(.unavailable, 'native DAP dependency instructions is not translated yet')
}

fn missing_instruction_at(_ &DependencyContext, _ &[]InstructionSlot, _ string, _ u32) !bool {
	return failure(.unavailable, 'native DAP dependency instruction_at is not translated yet')
}

fn missing_jvm_classes(_ &DependencyContext, _ &Session) !JvmMemoryResult {
	return failure(.unavailable, 'native DAP dependency jvm_classes is not translated yet')
}

fn missing_jvm_heap(_ &DependencyContext, _ &Session, _ string, _ &CancellationToken) !JvmHeapOutcome {
	return failure(.unavailable, 'native DAP dependency jvm_heap is not translated yet')
}

fn missing_jvm_threads(_ &DependencyContext, _ &Session, _ ?string) !JvmThreadsResult {
	return failure(.unavailable, 'native DAP dependency jvm_threads is not translated yet')
}

fn missing_debugged_threads(_ &DependencyContext, _ &Session, _ u32, _ ?string) !JvmThreadsResult {
	return failure(.unavailable, 'native DAP dependency debugged_threads is not translated yet')
}

fn missing_attached_to_run(_ &DependencyContext, _ &Session, _ u64, _ u32) bool { return false }

fn missing_debugs_jvm(_ &DependencyContext, _ &Session, _ u32) bool { return false }

fn missing_jvm_instances(_ &DependencyContext, _ &Session, _ string, _ u32) !JvmInstancesResult {
	return failure(.unavailable, 'native DAP dependency jvm_instances is not translated yet')
}

fn missing_jvm_fields(_ &DependencyContext, _ &Session, _ JvmObjectRef) !JvmFieldsResult {
	return failure(.unavailable, 'native DAP dependency jvm_fields is not translated yet')
}

fn missing_jvm_referrers(_ &DependencyContext, _ &Session, _ JvmObjectRef, _ u32) !JvmReferrersResult {
	return failure(.unavailable, 'native DAP dependency jvm_referrers is not translated yet')
}

fn missing_trace_run(_ &DependencyContext, _ &DebugManager, _ &Session, _ i64, _ &json2.Any, _ &CancellationToken, _ &ProgressSink) !TraceRun {
	return failure(.unavailable, 'native DAP dependency trace_run is not translated yet')
}

fn missing_trace_abort(_ &DependencyContext, _ &Session) !OptionalAbortState {
	return failure(.unavailable, 'native DAP dependency trace_abort is not translated yet')
}

fn missing_discard_reply(_ &DependencyContext, _ &Session, _ u64) ! {
	return failure(.unavailable, 'native DAP dependency discard_reply is not translated yet')
}

fn absent_release_resources(_ &DependencyContext, _ SessionResources) {}
