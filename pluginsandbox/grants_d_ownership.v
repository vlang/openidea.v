module pluginsandbox

import os

pub struct Refusal implements IError {
pub:
	denied  bool
	message string
}

pub fn (value &Refusal) msg() string {
	return value.message.clone()
}

pub fn (value &Refusal) code() int {
	return int(value.denied)
}

pub enum Wanted {
	read
	write
}

fn (wanted Wanted) prefix() string {
	return if wanted == .read { 'fs.read' } else { 'fs.write' }
}

fn (wanted Wanted) capability(path &string) string {
	return '${wanted.prefix()}:${strip_verbatim(path)}'
}

fn expand_tilde(path &string) string {
	if *path != '~' && !path.starts_with('~/') && !path.starts_with('~\\') {
		return path.clone()
	}
	mut home := os.getenv('HOME')
	if home == '' {
		home = os.getenv('USERPROFILE')
	}
	if home == '' {
		return path.clone()
	}
	return if *path == '~' { home.clone() } else { join_path(home.clone(), path[2..]) }
}

// Each grant is a path from the requested capability kind.
pub fn resolve_granted(granted &[]string, path &string) !string {
	return resolve(granted, path, .read)
}

pub fn resolve_writable(granted &[]string, path &string) !string {
	return resolve(granted, path, .write)
}

fn resolve(granted &[]string, path &string, wanted Wanted) !string {
	asked := expand_tilde(path)
	if lexical_parts(&asked, is_windows()) == none {
		return Refusal{ message: refused(path).msg() }
	}
	if !is_absolute(&asked) {
		return Refusal{ message: '${*path}: use an absolute path (or ~/…)' }
	}
	mut bases := []string{}
	mut canonical_bases := []string{}
	for grant in granted {
		base := expand_tilde(grant)
		if !is_absolute(&base) || lexical_parts(&base, is_windows()) == none {
			continue
		}
		real := canonical(&base) or { base.clone() }
		bases << base.clone()
		bases << real.clone()
		canonical_bases << real
	}
	match judge(&asked, &bases, is_windows()) {
		.outside { return Refusal{ denied: true, message: wanted.capability(&asked) } }
		.refused { return Refusal{ message: refused(path).msg() } }
		.resolvable {}
	}
	real := match wanted {
		.read { canonical(&asked) or { return Refusal{ message: '${*path}: no such file' } } }
		.write {
			resolve_unsaved(&asked) or { return Refusal{ message: '${*path}: ${err.msg()}' } }
		}
	}
	mut covered := false
	for base in canonical_bases {
		if relative_to(&real, &base) == none {
			continue
		}
		if parent_of(&base) == none {
			return Refusal{
				message: '${real}: ${wanted.capability(&base)} covers a whole file system; declare a directory'
			}
		}
		covered = true
	}
	if covered {
		return real
	}
	return Refusal{ denied: true, message: wanted.capability(&real) }
}

fn resolve_unsaved(asked &string) !string {
	if real := canonical(asked) {
		return real.clone()
	}
	real := resolve_write_target(asked, 40)!
	parent := parent_of(&real) or { return error('no directory to put it in') }
	if !os.is_dir(parent) {
		return error('its directory does not exist')
	}
	return real
}
