module childprocess

import os

$if !windows {
	#include <signal.h>
	#include <errno.h>
	fn C.kill(int, int) int

	fn sigkill() int {
		return C.SIGKILL
	}

	fn sigterm() int {
		return C.SIGTERM
	}

	fn signal_group(pid u32, signal int) {
		if pid > 1 && pid <= u32(0x7fffffff) {
			C.kill(-int(pid), signal)
		}
	}

	pub fn process_alive(pid u32) bool {
		return pid != 0 && pid <= u32(0x7fffffff)
			&& (C.kill(int(pid), 0) == 0 || C.errno == C.EPERM)
	}

	pub fn process_tree(pid int) []int {
		mut tree := [pid]
		if pid <= 0 {
			return tree
		}
		result := os.exec(['ps', '-A', '-o', 'pid=,ppid='])
		if result.exit_code != 0 {
			return tree
		}
		mut children := map[int][]int{}
		for line in result.output.split_into_lines() {
			pair := line.fields()
			if pair.len != 2 {
				continue
			}
			child := pair[0].int()
			parent := pair[1].int()
			if child > 0 {
				children[parent] << child
			}
		}
		mut seen := {
			pid: true
		}
		for i := 0; i < tree.len; i++ {
			for child in children[tree[i]] {
				if child !in seen {
					seen[child] = true
					tree << child
				}
			}
		}
		return tree
	}

	pub fn descendants(pid u32) []u32 {
		if pid > u32(0x7fffffff) {
			return []
		}
		tree := process_tree(int(pid))
		return tree[1..].map(u32(it))
	}
}
