module agenthost

import encoding.utf8

// dunce 1.0.5's safe VerbatimDisk simplification. VerbatimUNC and unsafe disk
// names retain their prefix, which changes how Win32 resolves the same bytes.
// Source: https://docs.rs/dunce/1.0.5/src/dunce/lib.rs.html
fn simplify_windows_canonical(path &string) string {
	if !path.starts_with('\\\\?\\'.to_owned()) || path.len < 7 { return (*path).clone() }
	drive := (*path)[4]
	if !((drive >= `a` && drive <= `z`) || (drive >= `A` && drive <= `Z`)) || (*path)[5] != `:` || (*path)[6] != `\\` {
		return (*path).clone()
	}
	if !utf8.validate_str((*path).clone()) || windows_utf16_units(path) > 260 {
		return (*path).clone()
	}
	for component in (*path)[7..].split('\\'.to_owned()) {
		if component == '' { continue }
		if !windows_filename_regular(component) || windows_reserved_stem(component) {
			return (*path).clone()
		}
	}
	return (*path)[4..].clone()
}

fn windows_utf16_units(text &string) int {
	mut count := 0
	for character in text.runes() { count += if character > 0xffff { 2 } else { 1 } }
	return count
}

fn windows_filename_regular(name &string) bool {
	if name.len == 0 || !utf8.validate_str((*name).clone()) || windows_utf16_units(name) > 255 || name.ends_with('.'.to_owned()) || name.ends_with(' '.to_owned()) {
		return false
	}
	for byte in name.bytes() {
		if byte <= 31 || byte in [`<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`] { return false }
	}
	return true
}

fn windows_reserved_stem(name &string) bool {
	last_dot := name.last_index('.'.to_owned()) or { -1 }
	stem := if last_dot > 0 { (*name)[..last_dot].clone() } else { (*name).clone() }
	trimmed := stem.trim_right('. '.to_owned()).to_upper_ascii()
	return trimmed in ['AUX', 'NUL', 'PRN', 'CON', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6',
		'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8',
		'LPT9']
}
