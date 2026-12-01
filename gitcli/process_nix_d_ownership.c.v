module gitcli

import childprocess
import os

$if !windows {
	#flag -I @VMODROOT/gitcli
	#include "native.h"

	fn C.openidea_git_read_fd(int, &u8, int) int

	struct Child {
	mut:
		process &os.Process
	}

	fn spawn_child(cmd &Command, input &string) !Child {
		if cmd.cwd != '' && !os.is_dir(cmd.cwd.clone()) {
			return error_with_code('directory does not exist: ${cmd.cwd}', 2)
		}
		mut process := prepare_child(cmd, input)
		process.run()
		if process.pid <= 0 || process.err != '' {
			message := process.err.clone()
			process.close()
			return error_with_code(message, if !os.exists(cmd.program.clone()) { 2 } else { 1 })
		}
		return Child{ process: process }
	}

	fn (mut child Child) read_pipe(stream Stream, mut buffer []u8) int {
		fd := child.process.stdio_fd[if stream == .stdout {
			int(os.ChildProcessPipeKind.stdout)
		} else {
			int(os.ChildProcessPipeKind.stderr)
		}]
		return C.openidea_git_read_fd(fd, buffer.data, buffer.len)
	}

	fn (mut child Child) running() bool {
		return child.process.is_alive()
	}

	fn (mut child Child) wait() ?int {
		child.process.wait()
		if child.process.code < 0 || child.process.status == .aborted {
			return none
		}
		return child.process.code
	}

	fn (mut child Child) terminate() {
		childprocess.terminate_tree(mut child.process, kill_grace)
	}

	fn (mut child Child) close() {
		child.process.close()
	}
}
