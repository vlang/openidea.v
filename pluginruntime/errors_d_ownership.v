module pluginruntime

pub enum GuestErrorKind {
	denied
	stale
	not_found
	invalid
	cancelled
	failed
}

pub struct GuestError implements IClone {
pub:
	kind   GuestErrorKind = .failed
	detail string
}

pub fn (e &GuestError) is_failure() bool { return e.kind == .failed }

pub fn (e &GuestError) str() string {
	return match e.kind {
		.denied { 'permission ${e.detail} was not granted' }
		.stale { 'the document changed meanwhile' }
		.not_found { 'not found: ${e.detail}' }
		.invalid { 'invalid: ${e.detail}' }
		.cancelled { 'cancelled' }
		.failed { e.detail.clone() }
	}
}

pub enum IdeErrorKind {
	permission_denied
	out_of_sync
	not_found
	invalid_input
	cancelled
	internal
}

pub struct IdeError implements IClone {
pub:
	kind    IdeErrorKind
	message string
}

pub fn ide_error_from(e GuestError) IdeError {
	kind := match e.kind {
		.denied { IdeErrorKind.permission_denied }
		.stale { IdeErrorKind.out_of_sync }
		.not_found { IdeErrorKind.not_found }
		.invalid { IdeErrorKind.invalid_input }
		.cancelled { IdeErrorKind.cancelled }
		.failed { IdeErrorKind.internal }
	}
	return IdeError{ kind: kind, message: e.str() }
}

pub struct CallError implements IError, IClone {
pub:
	is_trap bool
	guest   GuestError
	detail  string
}

pub fn missing_export(interface_name string) CallError {
	return CallError{ guest: GuestError{ kind: .failed, detail: 'the plugin does not export ${interface_name}' } }
}

pub fn (e &CallError) msg() string {
	return if e.is_trap { e.detail.clone() } else { e.guest.str() }
}

pub fn (e &CallError) code() int { return if e.is_trap { 1 } else { 2 + int(e.guest.kind) } }

pub fn (e &CallError) str() string { return e.msg() }

pub enum TrapKind {
	error
	out_of_fuel
	interrupt
	unreachable
	other
}

pub struct Trap implements IClone {
pub:
	kind    TrapKind
	message string
}

pub fn describe_trap(e &Trap, limits &Limits, active_fuel u64) string {
	return match e.kind {
		.out_of_fuel { 'exceeded its CPU budget (${active_fuel} fuel per call)' }
		.interrupt { cancelled }
		.unreachable { 'crashed (panic / unreachable)' }
		.other { 'trapped: ${e.message}' }
		.error {
			if e.message.contains('memory') {
				'${e.message} (memory limit ${limits.memory_bytes >> 20} MiB)'
			} else {
				e.message.clone()
			}
		}
	}
}
