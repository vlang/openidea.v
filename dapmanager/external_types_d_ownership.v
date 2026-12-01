// Field-complete typed data imported by the selected DAP manager.
// These DTOs do not implement the sibling JVM/trace engines.
module dapmanager

pub struct ThreadHolder implements IClone {
pub:
	id   i64
	name string
}

pub struct TraceRecord implements IClone {
pub:
	step  u16
	value JvmValue
}

pub struct Instruction implements IClone {
pub:
	address     string
	instruction string
	bytes       ?string
	symbol      ?string
}

pub struct ExceptionClassBreakpoint implements IClone {
pub:
	id                      string
	class_name              string
	caught                  bool
	uncaught                bool
	enabled                 bool
	class_filters           []string
	class_exclusion_filters []string
}

pub struct ExceptionClassSupport implements IClone {
pub:
	family        string
	condition     bool
	class_filters bool
	catch_filters bool
}

pub struct HistogramEntry implements IClone {
pub:
	name      string
	instances u64
	bytes     u64
}

pub struct JvmValueNull implements IClone {
}

pub struct JvmValuePrimitive implements IClone {
pub:
	type_name string
	text      string
}

pub struct JvmValueStr implements IClone {
pub:
	id     u64
	text   ?string
	length u32
}

pub struct JvmValueBoxed implements IClone {
pub:
	id        u64
	type_name string
	text      string
}

pub struct JvmValueObject implements IClone {
pub:
	id        u64
	type_name string
}

pub struct JvmValueArray implements IClone {
pub:
	id        u64
	type_name string
	length    u32
}

pub type JvmValue = JvmValueNull
	| JvmValuePrimitive
	| JvmValueStr
	| JvmValueBoxed
	| JvmValueObject
	| JvmValueArray

pub struct JvmField implements IClone {
pub:
	name  string
	value JvmValue
}

pub struct JvmReferrer implements IClone {
pub:
	value JvmValue
	via   []string
}

pub struct JvmHeapUnavailableMemory implements IClone {
pub:
	reason JvmMemoryUnavailable
}

pub struct JvmHeapUnavailableNotEnoughDiskSpace implements IClone {
pub:
	needed    u64
	available u64
}

pub struct JvmHeapUnavailableDumpFailed implements IClone {
pub:
	message string
}

pub struct JvmHeapUnavailableDumpTimedOut implements IClone {
pub:
	seconds u32
}

pub type JvmHeapUnavailable = JvmHeapUnavailableMemory
	| JvmHeapUnavailableNotEnoughDiskSpace
	| JvmHeapUnavailableDumpFailed
	| JvmHeapUnavailableDumpTimedOut

pub struct JvmHeapDump implements IClone {
pub:
	path                  string
	histogram             []HistogramEntry
	vm_flags              string
	java_major            u32
	java_version          string
	pid                   u32
	taken_while_suspended bool
	dump_ms               u32
}

pub struct JvmHeapOutcomeReady implements IClone {
pub:
	value JvmHeapDump
}

pub struct JvmHeapOutcomeUnavailable implements IClone {
pub:
	value JvmHeapUnavailable
}

pub struct JvmHeapOutcomeCancelled implements IClone {
}

pub type JvmHeapOutcome = JvmHeapOutcomeReady | JvmHeapOutcomeUnavailable | JvmHeapOutcomeCancelled

pub struct JvmObjectRef implements IClone {
pub:
	generation u64
	id         u64
}

pub struct JvmInspectUnavailableNoBackend implements IClone {
}

pub struct JvmInspectUnavailableUnsupported implements IClone {
pub:
	detail string
}

pub struct JvmInspectUnavailableNotSuspended implements IClone {
}

pub struct JvmInspectUnavailableStale implements IClone {
}

pub struct JvmInspectUnavailableCollected implements IClone {
}

pub struct JvmInspectUnavailableClassNotLoaded implements IClone {
}

pub struct JvmInspectUnavailableVmNotFound implements IClone {
}

pub struct JvmInspectUnavailableTimedOut implements IClone {
}

pub struct JvmInspectUnavailableBackendClosed implements IClone {
}

pub type JvmInspectUnavailable = JvmInspectUnavailableNoBackend
	| JvmInspectUnavailableUnsupported
	| JvmInspectUnavailableNotSuspended
	| JvmInspectUnavailableStale
	| JvmInspectUnavailableCollected
	| JvmInspectUnavailableClassNotLoaded
	| JvmInspectUnavailableVmNotFound
	| JvmInspectUnavailableTimedOut
	| JvmInspectUnavailableBackendClosed

pub struct JvmInstancesResultReady implements IClone {
pub:
	generation u64
	instances  []JvmValue
	truncated  bool
}

pub struct JvmInstancesResultUnavailable implements IClone {
pub:
	reason JvmInspectUnavailable
}

pub type JvmInstancesResult = JvmInstancesResultReady | JvmInstancesResultUnavailable

pub struct JvmFieldsResultReady implements IClone {
pub:
	fields []JvmField
}

pub struct JvmFieldsResultUnavailable implements IClone {
pub:
	reason JvmInspectUnavailable
}

pub type JvmFieldsResult = JvmFieldsResultReady | JvmFieldsResultUnavailable

pub struct JvmReferrersResultReady implements IClone {
pub:
	referrers []JvmReferrer
	truncated bool
}

pub struct JvmReferrersResultUnavailable implements IClone {
pub:
	reason JvmInspectUnavailable
}

pub type JvmReferrersResult = JvmReferrersResultReady | JvmReferrersResultUnavailable

pub struct JvmClassRow implements IClone {
pub:
	name            string
	module_         ?string
	instances       u64
	bytes           u64
	delta_instances ?i64
	delta_bytes     ?i64
	ambiguous       bool
}

pub struct JvmMemorySnapshot implements IClone {
pub:
	rows                  []JvmClassRow
	total_instances       u64
	total_bytes           u64
	java_version          string
	taken_while_suspended bool
	has_baseline          bool
	elapsed_ms            u32
	source                JvmMemorySource
}

pub enum JvmMemorySource {
	histogram
	debugger
}

pub struct JvmMemoryUnavailableAttachedJvmNotFound implements IClone {
}

pub struct JvmMemoryUnavailableListenModeNotSupported implements IClone {
}

pub struct JvmMemoryUnavailableUnsupportedPlatform implements IClone {
}

pub struct JvmMemoryUnavailableNoJvmProcess implements IClone {
}

pub struct JvmMemoryUnavailableListenerNotRunning implements IClone {
}

pub struct JvmMemoryUnavailableUnsafeWhileSuspended implements IClone {
pub:
	java_major u32
}

pub struct JvmMemoryUnavailableProgramExited implements IClone {
}

pub struct JvmMemoryUnavailableTimedOut implements IClone {
}

pub type JvmMemoryUnavailable = JvmMemoryUnavailableAttachedJvmNotFound
	| JvmMemoryUnavailableListenModeNotSupported
	| JvmMemoryUnavailableUnsupportedPlatform
	| JvmMemoryUnavailableNoJvmProcess
	| JvmMemoryUnavailableListenerNotRunning
	| JvmMemoryUnavailableUnsafeWhileSuspended
	| JvmMemoryUnavailableProgramExited
	| JvmMemoryUnavailableTimedOut

pub struct JvmMemoryResultReady implements IClone {
pub:
	snapshot JvmMemorySnapshot
}

pub struct JvmMemoryResultUnavailable implements IClone {
pub:
	reason                JvmMemoryUnavailable
	can_count_when_paused bool
}

pub type JvmMemoryResult = JvmMemoryResultReady | JvmMemoryResultUnavailable

pub struct JvmThreadDump implements IClone {
pub:
	text                  string
	pid                   u32
	java_version          string
	taken_while_suspended bool
	elapsed_ms            u32
	virtual_json          ?string
	virtual_note          ?VirtualThreadsNote
}

pub enum VirtualThreadsNote {
	while_suspended
	too_large
	failed
}

pub struct JvmThreadsUnavailableJvm implements IClone {
pub:
	reason JvmMemoryUnavailable
}

pub struct JvmThreadsUnavailableListenerDidNotStart implements IClone {
}

pub struct JvmThreadsUnavailableRemoteRun implements IClone {
}

pub struct JvmThreadsUnavailableFailed implements IClone {
pub:
	message string
}

pub type JvmThreadsUnavailable = JvmThreadsUnavailableJvm
	| JvmThreadsUnavailableListenerDidNotStart
	| JvmThreadsUnavailableRemoteRun
	| JvmThreadsUnavailableFailed

pub struct JvmThreadsResultReady implements IClone {
pub:
	dump JvmThreadDump
}

pub struct JvmThreadsResultUnavailable implements IClone {
pub:
	reason JvmThreadsUnavailable
}

pub type JvmThreadsResult = JvmThreadsResultReady | JvmThreadsResultUnavailable

pub struct AbortStateInterrupted implements IClone {
}

pub struct AbortStateStopped implements IClone {
}

pub struct AbortStateStuck implements IClone {
pub:
	holders []ThreadHolder
}

pub struct AbortStateCancelled implements IClone {
}

pub struct AbortStateFinished implements IClone {
}

pub type AbortState = AbortStateInterrupted
	| AbortStateStopped
	| AbortStateStuck
	| AbortStateCancelled
	| AbortStateFinished

pub struct CollectedTerminalValue implements IClone {
pub:
	value JvmValue
}

pub struct CollectedTerminalVoid implements IClone {
}

pub struct CollectedTerminalThrew implements IClone {
pub:
	value JvmValue
}

pub type CollectedTerminal = CollectedTerminalValue | CollectedTerminalVoid | CollectedTerminalThrew

pub struct TraceCollected implements IClone {
pub:
	records             []TraceRecord
	dropped             u64
	terminal            CollectedTerminal
	skipped_breakpoints u32
	sequentialized      bool
}

pub struct MemoryBlock implements IClone {
pub:
	address          string
	data             []u8
	unreadable_bytes u32
}

pub struct TraceProgress implements IClone {
pub:
	phase      TracePhase
	records    u64
	dropped    u64
	elapsed_ms u64
}

pub enum TracePhase {
	arming
	running
	recording_stopped
	aborting
	collecting
}

pub struct TraceRunDone implements IClone {
pub:
	collected     TraceCollected
	generation    u64
	resumed_stops u32
}

pub struct TraceRunUnavailable implements IClone {
pub:
	reason TraceUnavailable
}

pub struct TraceRunFailed implements IClone {
pub:
	detail string
}

pub struct TraceRunCancelled implements IClone {
pub:
	detail string
}

pub type TraceRun = TraceRunDone | TraceRunUnavailable | TraceRunFailed | TraceRunCancelled

pub struct TraceUnavailableNoBackend implements IClone {
}

pub struct TraceUnavailableNotSuspended implements IClone {
}

pub struct TraceUnavailableNotAtChainStart implements IClone {
pub:
	detail string
}

pub struct TraceUnavailableBusy implements IClone {
}

pub struct TraceUnavailableNoSession implements IClone {
}

pub struct TraceUnavailableUnsupported implements IClone {
pub:
	detail string
}

pub type TraceUnavailable = TraceUnavailableNoBackend
	| TraceUnavailableNotSuspended
	| TraceUnavailableNotAtChainStart
	| TraceUnavailableBusy
	| TraceUnavailableNoSession
	| TraceUnavailableUnsupported
