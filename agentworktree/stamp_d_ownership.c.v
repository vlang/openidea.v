module agentworktree

import os

#include <sys/stat.h>

$if windows {
	#include <windows.h>
}

#include "@VMODROOT/agentworktree/native_stat.h"

@[typedef]
struct C.OpenideaAgentStamp {
	present       int
	length        u64
	modified_low  u64
	modified_high u64
}

@[typedef]
struct C.OpenideaAgentFileTag {
	present     int
	attributes  u32
	reparse_tag u32
}

fn C.openidea_agent_stamp(&char) C.OpenideaAgentStamp
fn C.openidea_agent_canonical(&char, &char, int) int
fn C.openidea_agent_file_tag(&char) C.OpenideaAgentFileTag

fn canonical_native(path &string) !string {
	if path.contains('\x00') { return error_with_code('path contains an interior NUL', 22) }
	mut buffer := []u8{len: 131072}
	count := unsafe { C.openidea_agent_canonical(&char(path.str), &char(buffer.data), buffer.len) }
	if count < 0 { return error_with_code('cannot canonicalize ${*path}', -count) }
	resolved := buffer[..count].bytestr()
	$if windows {
		return simplify_windows_canonical(&resolved)
	}
	return resolved
}

fn direct_link(path &string) bool {
	if path.contains('\x00') { return false }
	$if windows {
		info := unsafe { C.openidea_agent_file_tag(&char(path.str)) }
		return info.present != 0 && windows_name_surrogate(info.attributes, info.reparse_tag)
	} $else {
		return os.is_link(path.clone())
	}
}

pub fn stamp(path &string) Stamp {
	if path.contains('\x00') { return Stamp{} }
	value := unsafe { C.openidea_agent_stamp(&char(path.str)) }
	return Stamp{ present: value.present != 0, length: value.length, modified_low: value.modified_low, modified_high: value.modified_high }
}
