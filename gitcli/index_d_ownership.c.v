@[has_globals]
module gitcli

import childprocess
import os
import sync

#flag -I @VMODROOT/gitcli
#include "native.h"

fn C.openidea_git_stamp(voidptr, &u64, &u64) int

struct IndexStamp {
	exists   bool
	size     u64
	modified u64
}

struct IndexWrites {
mut:
	mutex &sync.Mutex = unsafe { nil }
	known map[string]IndexStamp
}

__global index_writes = &IndexWrites{ mutex: sync.new_mutex() }

struct IndexRefresh {
	path   string
	before IndexStamp
}

fn index_refresh_before(repo &Repository, args &[]string, env &[]childprocess.Change) IndexRefresh {
	if subcommand(args) != 'diff' || args.any(it in ['--cached', '--staged', '--no-index']) || env.any(it.name == 'GIT_INDEX_FILE') {
		return IndexRefresh{}
	}
	path := index_file(&repo.root) or { return IndexRefresh{} }
	stamp := index_stamp(&path)
	return IndexRefresh{ path: path, before: stamp }
}

fn (refresh &IndexRefresh) after() {
	if refresh.path == '' {
		return
	}
	index_writes.mutex.lock()
	defer { index_writes.mutex.unlock() }
	path := os.real_path(refresh.path.clone())
	stamp := index_stamp(&path)
	if !stamp.exists || stamp == refresh.before {
		return
	}
	if index_writes.known.len >= 256 && path !in index_writes.known {
		index_writes.known.clear()
	}
	index_writes.known[path] = stamp
}

pub fn is_own_index_write(index &string) bool {
	path := os.real_path(*index)
	index_writes.mutex.lock()
	defer { index_writes.mutex.unlock() }
	current := index_stamp(&path)
	if saved := index_writes.known[path] {
		if current.exists && current == saved {
			return true
		}
		index_writes.known.delete(path)
	}
	return false
}

fn index_stamp(index &string) IndexStamp {
	mut length := u64(0)
	mut modified := u64(0)
	exists := $if windows {
		path := index.to_wide()
		defer { unsafe { free(path) } }
		C.openidea_git_stamp(path, &length, &modified) != 0
	} $else {
		C.openidea_git_stamp(index.str, &length, &modified) != 0
	}
	return IndexStamp{ exists: exists, size: length, modified: modified }
}

fn index_file(root &string) ?string {
	dot := os.join_path(*root, '.git')
	if os.is_dir(dot.clone()) {
		return os.join_path(dot, 'index')
	}
	text := os.read_file(dot) or { return none }
	item := text.trim_space()
	if !item.starts_with('gitdir:') {
		return none
	}
	path := item['gitdir:'.len..].trim_space()
	gitdir := if os.is_abs_path(path) { path.clone() } else { os.join_path(*root, path.clone()) }
	return os.join_path(gitdir, 'index')
}
