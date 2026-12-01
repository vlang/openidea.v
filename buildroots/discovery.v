module buildroots

import os

struct SearchDir {
	dir   string
	depth int
}

pub fn has_marker(dir &string, markers &[]string) bool {
	for marker in markers {
		if os.is_file(os.join_path(*dir, *marker)) {
			return true
		}
	}
	return false
}

// Source trees are examined only for a marker in src itself. Matched builds
// own their descendants, so discovery stops there.
pub fn discover(root &string, markers &[]string) []string {
	mut pending := [SearchDir{ dir: root.clone() }]
	mut found := []string{}
	for pending.len != 0 {
		entry := pending.pop()
		if has_marker(&entry.dir, markers) {
			found << entry.dir.clone()
			continue
		}
		source := os.join_path(entry.dir, 'src')
		if os.is_dir(source) && !os.is_link(source) && has_marker(&source, markers) {
			found << source.clone()
		}
		if entry.depth == 3 {
			continue
		}
		names := os.ls(entry.dir) or { continue }
		for name in names {
			if name.starts_with('.') || name in ['src', 'node_modules', 'target', 'build', 'dist',
				'vendor', 'out', 'bin', 'obj', 'venv'] {
				continue
			}
			dir := os.join_path(entry.dir, name)
			if os.is_dir(dir) && !os.is_link(dir) {
				pending << SearchDir{ dir: dir, depth: entry.depth + 1 }
			}
		}
	}
	found.sort()
	return found
}
