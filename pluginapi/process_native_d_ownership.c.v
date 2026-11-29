module pluginapi

import os

$if !windows {
	#include <sys/wait.h>
	#include <signal.h>
	#include <errno.h>
	#include <unistd.h>
	@[typedef]
	struct C.siginfo_t {
		si_pid int
	}
	fn C.waitid(int, int, &C.siginfo_t, int) int
	fn C.kill(int, int) int
	fn C.write(int, &u8, uint) int
}

fn try_wait_process(mut child os.Process) !MaybeInt {
	$if !windows {
		if child.status == .aborted {
			child.wait()
			return MaybeInt{ value: child.code }
		}
		if child.status in [.exited, .closed] { return MaybeInt{ value: child.code } }
		mut info := C.siginfo_t{}
		if C.waitid(C.P_PID, child.pid, &info, C.WEXITED | C.WNOHANG | C.WNOWAIT) != 0 {
			return failed('cannot inspect child process')
		}
		if info.si_pid == 0 { return MaybeInt{} }
		// Kill the process group while the leader is still unreaped, preventing pid reuse.
		C.kill(-child.pid, C.SIGKILL)
		child.wait()
		return MaybeInt{ value: child.code }
	} $else {
		if child.is_alive() { return MaybeInt{} }
		child.signal_pgkill()
		return MaybeInt{ value: child.code }
	}
}

fn write_pipe(fd int, text &string) WriteAnswer {
	$if !windows {
		mut at := 0
		for at < text.len {
			part := text[at..]
			n := C.write(fd, part.str, uint(part.len))
			if n < 0 {
				if C.errno == C.EINTR { continue }
				return WriteAnswer{ error_message: 'pipe write failed' }
			}
			if n == 0 { return WriteAnswer{ error_message: 'pipe write stopped' } }
			at += int(n)
		}
		return WriteAnswer{}
	} $else {
		os.fd_write(fd, text.clone())
		return WriteAnswer{}
	}
}
