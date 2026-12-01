module vcsrepo

import os
import os.filelock

struct StashGuard implements Drop {
mut:
	file      os.File
	file_lock filelock.FileLock
	active    bool
}

fn (repo &Repo) lock_stashes() !StashGuard {
	folders := repo.metadata_dirs()!
	path := os.join_path(folders[1], 'openidea-stash.lock')
	mut file := os.open_file(path, 'a+', 0o644)!
	$if windows {
		file.close()
		mut file_lock := filelock.new_file(path.clone(), filelock.LockOptions{})
		file_lock.acquire()!
		return StashGuard{ file_lock: file_lock, active: true }
	} $else {
		lock_stash_file(&file) or {
			file.close()
			return err
		}
		return StashGuard{ file: file, active: true }
	}
}

fn (mut guard StashGuard) drop() {
	if !guard.active { return }
	$if windows {
		guard.file_lock.release()
	} $else {
		unlock_stash_file(&guard.file)
		guard.file.close()
	}
	guard.active = false
}
