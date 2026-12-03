module vcswrite

import os

#include <sys/file.h>

fn C.flock(int, int) int

fn lock_stash_file(file &os.File) ! {
	if C.flock(file.fd, C.LOCK_EX) != 0 { return error('cannot acquire the repository stash lock') }
}

fn unlock_stash_file(file &os.File) { C.flock(file.fd, C.LOCK_UN) }
