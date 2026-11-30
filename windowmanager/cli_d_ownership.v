module windowmanager

import os
import strconv
import net.urllib
import encoding.utf8

// Native adapter for the separately defined windows/cli.rs argument parser.
struct ParsedCli implements IClone {
	path     ?string
	file     ?string
	position ?CliPosition
}

fn (r &ParsedCli) path_value() ?string {
	if value := r.path { return value.clone() }
	return none
}

fn (r &ParsedCli) file_value() ?string {
	if value := r.file { return value.clone() }
	return none
}

fn absolute_path(base &string, path &string) string {
	return if os.is_abs_path(*path) { path.clone() } else { os.join_path(*base, *path) }
}

fn coordinate(flag &string, value &string) !u32 {
	n := strconv.parse_int(*value, 10, 64) or { return error('${*flag} expects a 1-based position (or 0/-1 for an unknown position)') }
	if n == -1 || n == 0 { return 0 }
	if n < 1 || n > i64(4294967295) {
		return error('${*flag} expects a 1-based position (or 0/-1 for an unknown position)')
	}
	return u32(n)
}

fn first_string(values &[]string) ?string {
	if values.len == 0 { return none }
	return (*values)[0].clone()
}

fn parse_cli(args &[]string, cwd &string) !ParsedCli {
	mut path := []string{}
	mut file := []string{}
	mut line := u32(0)
	mut column := u32(0)
	mut positional := false
	mut i := 1
	for i < args.len {
		arg := (*args)[i].clone()
		i++
		if !positional && arg == '--' {
			positional = true
			continue
		}
		equals := arg.index('=') or { -1 }
		flag := if equals >= 0 { arg[..equals].clone() } else { arg.clone() }
		if !positional && flag in ['--file', '--line', '--column'] {
			mut value := ''
			if equals >= 0 {
				value = arg[equals + 1..].clone()
			} else if i < args.len {
				value = (*args)[i].clone()
				i++
			}
			if value.len == 0 || value.starts_with('--') {
				return error('${flag} requires a value')
			}
			if flag == '--file' {
				if file.len > 0 { return error('--file may only be supplied once') }
				file << value.clone()
			} else if flag == '--line' {
				line = coordinate(flag, value)!
			} else {
				column = coordinate(flag, value)!
			}
		} else if arg.len > 0 && (positional || (!arg.starts_with('-') && !arg.starts_with('psn_'))) {
			if path.len == 0 { path << absolute_path(cwd, arg) }
		}
	}
	if file.len > 0 {
		base := if path.len > 0 && os.is_dir(path[0]) { path[0].clone() } else { cwd.clone() }
		file[0] = absolute_path(base, file[0])
	}
	mut position := []CliPosition{}
	if line > 0 {
		position << CliPosition{ line: line - 1, column: if column > 0 { column - 1 } else { 0 } }
	}
	return ParsedCli{
		path:     first_string(path)
		file:     first_string(file)
		position: if position.len > 0 {
			position[0]
		} else {
			none
		}
	}
}

fn cli_diff_paths(args &[]string, cwd &string) ?[]string {
	if args.len < 2 || (*args)[1] != 'diff' { return none }
	mut paths := []string{}
	mut positional := false
	mut i := 2
	for i < args.len {
		arg := (*args)[i].clone()
		i++
		if !positional && arg == '--' {
			positional = true
		} else if !positional && arg in ['--line', '--column'] {
			i++
		} else if arg.len > 0 && (positional || !arg.starts_with('-')) {
			paths << absolute_path(cwd, arg)
		}
	}
	return paths
}

pub fn cli_path(args &[]string, cwd &string) ?string {
	request := parse_cli(args, cwd) or { return none }
	if path := request.path_value() { return path.clone() }
	if file := request.file_value() { return file.clone() }
	return none
}

fn canonical_path(path &string) !string {
	if !os.exists(*path) { return error('Cannot open ${*path}: path does not exist') }
	return os.real_path(*path)
}

pub fn cli_launch(args &[]string, cwd &string) ![]Launch {
	if paths := cli_diff_paths(args, cwd) {
		if paths.len >= 2 {
			return [Launch{ diff: DiffFilesLaunch{ left: paths[0].clone(), right: paths[1].clone() } }]
		}
		if paths.len == 1 {
			mut file_args := args.clone()
			file_args.delete(1)
			request := parse_cli(file_args, cwd)!
			return [position_launch(path_launch(paths[0].clone()), request.position)]
		}
		return []Launch{}
	}
	request := parse_cli(args, cwd)!
	if file := request.file_value() {
		canonical_file := canonical_path(file)!
		if !os.is_file(canonical_file) { return error('--file must name an existing file') }
		mut project := []string{}
		if path := request.path_value() {
			canonical := canonical_path(path)!
			if !os.is_dir(canonical) {
				return error('The positional path before --file must be a project folder')
			}
			if wsl_launch(canonical) != none {
				return error('External file locations require a local project folder')
			}
			project << canonical
		}
		return [position_launch(path_launch_of(first_string(project), [canonical_file]), request.position)]
	}
	if path := request.path_value() {
		return [position_launch(path_launch(canonical_path(path)!), request.position)]
	}
	return []Launch{}
}

pub fn position_launch(launch Launch, position ?CliPosition) Launch {
	mut result := launch
	if where := position {
		if result.files.len > 0 {
			result.positions << FilePosition{ path: result.files[0].clone(), line: where.line, column: where.column }
		}
	}
	return result
}

pub fn resolve(paths []string) []PathEntry {
	mut result := []PathEntry{}
	for i in 0 .. paths.len {
		canonical := canonical_path(paths[i]) or {
			eprintln(err.msg())
			continue
		}
		result << PathEntry{ path: canonical.clone(), is_dir: os.is_dir(canonical) }
	}
	return result
}

// The Rust input is a parsed Url. This adapter accepts its serialized form and
// preserves to_file_path's local-host rules, platform prefixes and one decoding.
fn url_file_path(value &string, platform Platform) ?string {
	url := urllib.parse(*value) or { return none }
	if url.scheme == '' || url.opaque != '' { return none }
	mut escaped := url.escaped_path()
	// urllib leaves an empty authority in paths beginning with ///. Remove only
	// the two literal authority slashes, never encoded or additional path slashes.
	if url.host == '' && value.all_after(':').starts_with('///') {
		escaped = escaped[2..].clone()
	}
	if !escaped.starts_with('/') { return none }
	host := url.host.to_lower()
	if platform != .windows {
		if host != '' && host != 'localhost' { return none }
		path := urllib.path_unescape(escaped) or { return none }
		// Url::to_file_path retains a trailing root separator after a drive prefix.
		if path.len > 2 && ascii_drive_letter(path[path.len - 2])
			&& (path[path.len - 1] == `:` || path[path.len - 1] == `|`) {
			return path + '/'
		}
		return path
	}
	parts := escaped[1..].split('/')
	mut start := 0
	mut path := ''
	if host != '' && host != 'localhost' {
		if url.scheme != 'file' { return none }
		path = '\\\\' + host
	} else {
		if parts.len == 0 { return none }
		first := parts[0]
		if first.len == 2 && ascii_drive_letter(first[0]) && first[1] == `:` {
			path = first.clone()
		} else if first.len == 4 && ascii_drive_letter(first[0]) && first[1] == `%`
			&& first[2] == `3` && (first[3] == `a` || first[3] == `A`) {
			path = first[..1] + ':'
		} else {
			return none
		}
		start = 1
	}
	for i in start .. parts.len {
		segment := urllib.path_unescape(parts[i]) or { return none }
		if !utf8.validate_str(segment) { return none }
		path += '\\' + segment
	}
	if start == parts.len { path += '\\' }
	return path
}

fn ascii_drive_letter(value u8) bool {
	return (value >= `A` && value <= `Z`) || (value >= `a` && value <= `z`)
}

pub fn opened_paths(urls &[]string) []string {
	mut result := []string{}
	for i in 0 .. urls.len {
		if path := url_file_path((*urls)[i], native_platform()) { result << path }
	}
	return result
}

pub fn target_positions(targets &[]CliTarget) []FilePosition {
	mut result := []FilePosition{}
	for i in 0 .. targets.len {
		target := &(*targets)[i]
		line := target.line or { continue }
		if os.is_dir(target.path) { continue }
		path := if os.exists(target.path) { os.real_path(target.path) } else { target.path.clone() }
		column := target.column or { u32(0) }
		result << FilePosition{
			path:   path
			line:   if line > 0 { line - 1 } else { 0 }
			column: if column > 0 {
				column - 1
			} else {
				0
			}
		}
	}
	return result
}
