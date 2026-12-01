module gitcli

import encoding.utf8

pub enum ErrorKind {
	not_found
	already_exists
	permission_denied
	invalid_input
	cancelled
	unavailable
	io
	internal
}

pub struct GitError implements IError {
pub:
	kind    ErrorKind
	message string
}

pub fn (e GitError) msg() string {
	return e.message.clone()
}

pub fn (e GitError) code() int {
	return int(e.kind)
}

fn problem(kind ErrorKind, message string) IError {
	return GitError{ kind: kind, message: message }
}

pub struct Output implements IClone {
pub:
	stdout []u8
	stderr []u8
	code   ?int
}

pub fn (out &Output) success() bool {
	return out.code == ?int(0)
}

pub fn (out &Output) stdout_str() string {
	return lossy_text(&out.stdout)
}

fn lossy_text(bytes &[]u8) string {
	text := bytes.bytestr()
	if utf8.validate_str(text.clone()) {
		return text.clone()
	}
	return text.runes().string()
}

fn failure(args &[]string, stderr &[]u8, stdout &[]u8, code ?int) IError {
	mut message := lossy_text(stderr).trim_space()
	text := lossy_text(stdout).trim_space()
	if message == '' {
		message = text.clone()
	} else {
		conflicts := text.split_into_lines().filter(it.starts_with('CONFLICT'))
		if conflicts.len != 0 {
			message = conflicts.join('\n') + '\n' + message
		}
	}
	if message == '' {
		name := subcommand(args)
		message = if status := code {
			'git ${name} failed with exit code ${status}'
		} else {
			'git ${name} was terminated'
		}
	}
	return problem(classify(&message), message)
}

fn subcommand(args &[]string) string {
	mut skip := false
	for arg in args {
		if skip {
			skip = false
		} else if *arg == '-c' {
			skip = true
		} else if !arg.starts_with('-') {
			return arg.clone()
		}
	}
	return 'git'
}

fn classify(message &string) ErrorKind {
	lower := message.to_lower_ascii()
	if lower.contains('did not match any file') || lower.contains('unknown revision')
		|| lower.contains('not found') || lower.contains('does not exist') {
		return .not_found
	}
	if lower.contains('already exists') {
		return .already_exists
	}
	if lower.contains('permission denied') {
		return .permission_denied
	}
	return .internal
}

const progress_prefixes = ['remote: Counting', 'remote: Compressing', 'remote: Enumerating',
	'remote: Total', 'Counting objects', 'Compressing objects', 'Enumerating objects',
	'Receiving objects', 'Resolving deltas', 'Writing objects', 'Delta compression', 'Unpacking objects']

fn is_progress_line(line &string) bool {
	return progress_prefixes.any(line.starts_with(it))
}
