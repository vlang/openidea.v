module toolregistry

import os

struct SearchDirectory {
	path  string
	depth int
}

// locate searches the unpacked distribution, preferring earlier candidate names.
pub fn locate(root string, names &[]string) ?string {
	mut stack := [SearchDirectory{ path: root, depth: 0 }]
	mut best := ''
	mut best_rank := names.len
	mut best_depth := 8
	for stack.len > 0 {
		dir := stack.pop()
		entries := os.ls(dir.path) or { continue }
		for entry in entries {
			path := os.join_path(dir.path, entry)
			if os.is_dir(path) && !os.is_link(path) {
				if dir.depth < 6 {
					stack << SearchDirectory{ path: path.clone(), depth: dir.depth + 1 }
				}
				continue
			}
			score := dir.depth + int(os.base(dir.path) != 'bin')
			for rank, name in names {
				if rank > best_rank || (rank == best_rank && score >= best_depth) {
					break
				}
				if entry == *name || (name.contains('*') && glob_match(name, entry)) {
					best = path.clone()
					best_rank = rank
					best_depth = score
					break
				}
			}
		}
	}
	if best_rank < names.len {
		return best
	}
	return none
}
