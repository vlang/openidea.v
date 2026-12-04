module sdkdiscover

import os

#include "@VMODROOT/sdkdiscover/pipe_native.h"

fn C.openidea_sdk_pipe_closed_fd(fd int) int
fn C.openidea_sdk_pipe_closed_handle(handle voidptr) int

fn query_pipe_closed(child &os.Process, kind os.ChildProcessPipeKind) bool {
	$if windows {
		if isnil(child.wdata) { return true }
		// WProcess and its pipe handles are public in the pinned os.Process API.
		data := unsafe { &os.WProcess(child.wdata) }
		handle := if kind == .stdout { data.child_stdout_read } else { data.child_stderr_read }
		return C.openidea_sdk_pipe_closed_handle(handle) != 0
	} $else {
		return C.openidea_sdk_pipe_closed_fd(child.stdio_fd[int(kind)]) != 0
	}
}
