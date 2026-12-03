module agentworktree

import encoding.utf8

// dunce 1.0.5's safe VerbatimDisk simplification. VerbatimUNC and unsafe disk
// names retain their prefix, which changes how Win32 resolves the same bytes.
// Source: https://docs.rs/dunce/1.0.5/src/dunce/lib.rs.html
fn simplify_windows_canonical(path &string) string {
	if !path.starts_with('\\\\?\\') || path.len < 7 { return path.clone() }
	drive := (*path)[4]
	if !((drive >= `a` && drive <= `z`) || (drive >= `A` && drive <= `Z`)) || (*path)[5] != `:` || (*path)[6] != `\\` {
		return path.clone()
	}
	if !utf8.validate_str(path.clone()) || windows_utf16_units(path) > 260 { return path.clone() }
	for component in path[7..].split('\\') {
		if component == '' { continue }
		if !windows_filename_regular(component) || windows_reserved_stem(component) {
			return path.clone()
		}
	}
	return path[4..].clone()
}

fn windows_utf16_units(text &string) int {
	mut count := 0
	for character in text.runes() { count += if character > 0xffff { 2 } else { 1 } }
	return count
}

fn windows_filename_regular(name &string) bool {
	if name.len == 0 || !utf8.validate_str(name.clone()) || windows_utf16_units(name) > 255 || name.ends_with('.') || name.ends_with(' ') {
		return false
	}
	for byte in name.bytes() {
		if byte <= 31 || byte in [`<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`] { return false }
	}
	return true
}

fn windows_reserved_stem(name &string) bool {
	last_dot := name.last_index('.') or { -1 }
	stem := if last_dot > 0 { name[..last_dot].clone() } else { name.clone() }
	trimmed := stem.trim_right('. ').to_upper_ascii()
	return trimmed in ['AUX', 'NUL', 'PRN', 'CON', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6',
		'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8',
		'LPT9']
}

// Rust 1.96 Windows FileType::new treats only name-surrogate reparse tags as
// symlinks. Cloud/WOF and other non-surrogate reparse points remain ordinary.
// Source: rust-lang/rust library/std/src/sys/fs/windows.rs, FileType::new.
fn windows_name_surrogate(attributes u32, reparse_tag u32) bool {
	return attributes & u32(0x400) != 0 && reparse_tag & u32(0x20000000) != 0
}

fn windows_verbatim_prefix(path &string) string {
	if path.starts_with('\\\\?\\UNC\\') {
		parts := path[8..].split('\\')
		if parts.len >= 2 { return path[..8 + parts[0].len + 1 + parts[1].len].clone() }
	}
	end := path[4..].index('\\') or { return path.clone() }
	return path[..4 + end].clone()
}

// PathBuf::push normalizes dot/parent components when its existing prefix is
// verbatim. Relative input still accepts both Windows separators; the final
// verbatim path uses backslashes without changing literal base filenames.
fn windows_verbatim_join(base &string, child &string) string {
	prefix := windows_verbatim_prefix(base)
	mut components := []string{}
	if !child.starts_with('/') && !child.starts_with('\\') {
		for part in base[prefix.len..].split('\\') {
			if part == '' { continue }
			components << part.clone()
		}
	}
	for part in child.replace('/', '\\').split('\\') {
		if part == '' || part == '.' { continue }
		if part == '..' {
			if components.len != 0 && components.last() != '.' && components.last() != '..' {
				components.delete_last()
			}
			continue
		}
		components << part.clone()
	}
	return prefix + '\\' + components.join('\\')
}
