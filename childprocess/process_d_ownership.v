module childprocess

import os
import time

pub fn own_group(mut cmd os.Process) {
	$if !windows {
		if cmd.status == .not_started {
			cmd.use_pgroup = true
		}
	}
}

pub fn kill_tree(mut child os.Process) {
	if child.pid <= 0 || child.status !in [.running, .stopped, .aborted] {
		return
	}
	$if windows {
		taskkill_tree_of(u32(child.pid))
	} $else {
		if child.use_pgroup {
			signal_group(u32(child.pid), sigkill())
		}
	}
	child.signal_kill()
	child.wait()
}

pub fn kill_tree_of(pid u32) {
	$if windows {
		taskkill_tree_of(pid)
	} $else {
		signal_group(pid, sigkill())
	}
}

pub fn terminate_tree(mut child os.Process, grace time.Duration) {
	$if !windows {
		if child.pid > 0 && child.status in [.running, .stopped] && child.use_pgroup {
			signal_group(u32(child.pid), sigterm())
			if grace > 0 {
				time.sleep(grace)
			}
		}
	}
	kill_tree(mut child)
}
