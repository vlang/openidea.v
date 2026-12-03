module vcswrite

import childprocess
import encoding.utf8
import gitcli
import os
import strconv
import sync.arc
import vcsrepo

pub struct Repo implements Drop {
mut:
	base     vcsrepo.Repo
	services arc.Arc[Services]
}

pub fn new_writer(repository vcsrepo.Repo, services Services) Repo {
	return Repo{ base: repository, services: arc.new(services) }
}

pub fn (mut r Repo) drop() {
	r.base.drop()
	r.services.drop()
}

pub fn (r &Repo) root() string { return r.base.root() }

pub fn (r &Repo) set_execution_allowed(allowed bool) { r.base.set_execution_allowed(allowed) }

// Imported engines retain a repository clone or borrow these two scoped CLI primitives.
pub fn (r &Repo) repository() vcsrepo.Repo { return r.base.clone() }

pub fn (r &Repo) execution_scope() vcsrepo.ExecutionScope { return r.base.execution_scope() }

pub fn (r &Repo) cli_repository() gitcli.Repository { return r.base.cli_repository() }

fn (r &Repo) cli() gitcli.Repository { return r.base.cli_repository() }

fn (r &Repo) abs_path(path &string) string { return os.join_path(r.root(), *path) }

fn (r &Repo) rel_path(path &string) !string {
	given := r.given_rel_path(path)!
	if given == '' { return given }
	key := 'core.ignorecase'
	value := config_value(r, &key) or { return given.clone() }
	if value.to_lower_ascii() !in ['true', 'yes', 'on', '1', ''] { return given.clone() }
	entries := index_entries(r) or { return given.clone() }
	mut found := ?string(none)
	for entry in entries {
		if entry.path == given { return given.clone() }
		if entry.path.len < given.len || (entry.path.len > given.len && entry.path[given.len] != `/`) {
			continue
		}
		spelling := entry.path[..given.len]
		if spelling == given { return given.clone() }
		if found == none && spelling.to_lower_ascii() == given.to_lower_ascii() {
			found = spelling.clone()
		}
	}
	if spelling := found { return spelling.clone() }
	return given
}

fn (r &Repo) given_rel_path(path &string) !string {
	root := r.root()
	mut relative := path.clone()
	if os.is_abs_path(*path) {
		if tail := path_below(path, &root) {
			relative = tail.clone()
		} else {
			if !os.exists(root) { return invalid('${*path} is outside the repository') }
			canonical_root := os.real_path(root)
			if tail := path_below(path, &canonical_root) {
				relative = tail.clone()
			} else {
				mut existing := path.clone()
				mut suffix := []string{}
				mut resolved := false
				for existing != '' {
					if os.exists(existing) {
						canonical := os.real_path(existing)
						tail := path_below(&canonical, &canonical_root) or { return invalid('${*path} is outside the repository') }
						mut parts := []string{}
						if tail != '' { parts << tail.clone() }
						for i := suffix.len - 1; i >= 0; i-- { parts << suffix[i].clone() }
						relative = parts.join('/')
						resolved = true
						break
					}
					suffix << os.base(existing.clone())
					parent := os.dir(existing.clone())
					if parent == existing { break }
					existing = parent
				}
				if !resolved { return invalid('${*path} is outside the repository') }
			}
		}
	}
	mut parts := []string{}
	separator_normalized := relative.replace(os.path_separator, '/')
	for component in separator_normalized.split('/') {
		if component == '' || component == '.' { continue }
		if component == '..' {
			if parts.len == 0 { return invalid('${*path} is outside the repository') }
			parts.delete_last()
		} else {
			parts << component.clone()
		}
	}
	return parts.join('/')
}

fn path_below(path &string, root &string) ?string {
	source := path.replace(os.path_separator, '/').split('/').filter(it != '' && it != '.')
	prefix := root.replace(os.path_separator, '/').split('/').filter(it != '' && it != '.')
	if source.len < prefix.len { return none }
	for i, component in prefix { if source[i] != component { return none } }
	return source[prefix.len..].join('/')
}

pub fn (r &Repo) rel_paths(paths &[]string) ![]string {
	mut result := []string{}
	for path in paths {
		rel := r.rel_path(path)!
		result << if rel == '' { '.'.to_owned() } else { rel.clone() }
	}
	return result
}

pub fn (r &Repo) has_head() !bool {
	output := raw(r, ['rev-parse', '--verify', '-q', 'HEAD'], []u8{})!
	if output.success() { return true }
	symbolic := raw(r, ['symbolic-ref', '-q', 'HEAD'], []u8{})!
	if symbolic.success() { return false }
	return failure(&output, ['rev-parse'])
}

fn raw(r &Repo, args []string, input []u8) !gitcli.Output {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	return gitcli.run_raw(&cli, &args, &input) or { return err }
}

fn run(r &Repo, args []string, input []u8) !gitcli.Output {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	return gitcli.run(&cli, &args, &input) or { return err }
}

fn run_env(r &Repo, args []string, input []u8, env &[]childprocess.Change) !gitcli.Output {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	return gitcli.run_env(&cli, &args, &input, env) or { return err }
}

fn stream(r &Repo, args []string, cancel gitcli.Cancellation, out gitcli.TextConsumer) ! {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	gitcli.run_streaming(&cli, &args, cancel, out)!
}

fn cancellable(r &Repo, args []string, cancel gitcli.Cancellation) !gitcli.Output {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	return gitcli.run_cancellable(&cli, &args, cancel) or { return err }
}

fn run_paths(r &Repo, args []string, paths &[]string) ! {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	mut base := ['--literal-pathspecs']
	base << args
	base << '--'
	_ = gitcli.run_paths(&cli, &base, paths)!
}

fn paths_env(r &Repo, args []string, paths &[]string, env &[]childprocess.Change) ! {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	cli := r.cli()
	input := []u8{}
	_ = gitcli.run_paths_env(&cli, &args, paths, &input, env)!
}

fn (r &Repo) allowed() bool {
	mut scope := r.base.execution_scope()
	defer { scope.drop() }
	return vcsrepo.execution_allowed()
}

fn (r &Repo) operation() !string {
	value := r.base.operation()!
	return if value.values.len == 0 { '' } else { value.values[0].clone() }
}

fn resolve(r &Repo, revision &string) !string {
	output := run(r, ['rev-parse', '--verify', '--end-of-options', '${*revision}^{commit}'], []u8{})!
	return rust_trim((output.stdout_str()).clone())
}

fn ref_tip(r &Repo, reference &string) !vcsrepo.Maybe[string] {
	output := raw(r, ['rev-parse', '--verify', '-q', reference.clone()], []u8{})!
	if !output.success() { return vcsrepo.Maybe[string]{} }
	return vcsrepo.some(rust_trim((output.stdout_str()).clone()))
}

fn exists_ref(r &Repo, reference &string) !bool {
	output := raw(r, ['show-ref', '--verify', '--quiet', reference.clone()], []u8{})!
	if output.code == ?int(0) { return true }
	if output.code == ?int(1) || output.code == ?int(128) { return false }
	return failure(&output, ['show-ref'])
}

fn config(r &Repo, key &string) !vcsrepo.Maybe[string] {
	return r.base.config_get(key) or { return err }
}

fn config_value(r &Repo, key &string) ?string {
	value := config(r, key) or { return none }
	if value.values.len == 0 { return none }
	text := rust_trim((value.values[0]).clone())
	if text == '' { return none }
	return text
}

fn remote_names(r &Repo) ![]string {
	output := run(r, ['remote'], []u8{})!
	return rust_lines((output.stdout_str()).clone()).filter(it != '')
}

fn blob(r &Repo, path &string, revision &string) !vcsrepo.Maybe[[]u8] {
	given := r.given_rel_path(path)!
	indexed := r.rel_path(path)!
	if !revision.starts_with(':') && indexed != given {
		previous := r.base.file_bytes_at(&given, revision.clone())!
		if previous.values.len != 0 { return previous }
	}
	return r.base.file_bytes_at(&indexed, revision.clone()) or { return err }
}

fn file_text(r &Repo, path &string, revision &string, encoding &TextEncoding) !string {
	bytes := blob(r, path, revision)!
	if bytes.values.len == 0 { return '' }
	return encoding.decode(&bytes.values[0])
}

fn no_cancel() bool { return false }

fn no_output(_ &string) {}

fn cancelled(cancel gitcli.Cancellation) ! {
	if cancel() { return gitcli.GitError{ kind: .cancelled, message: 'cancelled' } }
}

fn is_cancelled(err &IError) bool {
	if err is gitcli.GitError { return err.kind == .cancelled }
	if err is WriteError { return err.kind == .cancelled }
	return false
}

fn invalid(message string) IError {
	return gitcli.GitError{ kind: .invalid_input, message: message }
}

fn failure(output &gitcli.Output, args []string) IError {
	mut message := rust_trim((lossy(&output.stderr)).clone())
	stdout := rust_trim((output.stdout_str()).clone())
	if message == '' { message = stdout.clone() }
	if message == '' {
		message = 'git ${args.join(' ')} failed with status ${output.code or { -1 }}'
	}
	return gitcli.GitError{ kind: .internal, message: message }
}

fn lossy(bytes &[]u8) string {
	text := bytes.bytestr()
	if utf8.validate_str(text.clone()) { return text.clone() }
	return text.runes().string()
}

fn normalized(text &string) string { return text.replace('\r\n', '\n').replace('\r', '\n') }

fn inclusive_lines(text &string) []string {
	mut lines := []string{}
	mut start := 0
	for i, b in text.bytes() {
		if b == `\n` {
			lines << text[start..i + 1].clone()
			start = i + 1
		}
	}
	if start < text.len { lines << text[start..].clone() }
	return lines
}

fn sorted_unique(values []string) []string {
	mut items := values.clone()
	items.sort()
	mut result := []string{}
	for value in items { if result.len == 0 || result.last() != value { result << value.clone() } }
	return result
}

pub struct TextEncoding {
pub:
	ascii_conversion bool
	decode           fn (&[]u8) string        = decode_utf8
	decode_raw       fn (&[]u8) string        = decode_utf8
	display_text     fn (&string) string      = identity_text
	encode           fn (&string, bool) ![]u8 = encode_utf8
	has_bom          fn (&[]u8) bool          = utf8_bom
	is_binary        fn (&[]u8) bool          = utf8_binary
}

pub type EncodingResolver = fn (&string) !TextEncoding

pub fn utf8_encoding(_ &string) !TextEncoding { return TextEncoding{} }

fn utf8_bom(bytes &[]u8) bool {
	return bytes.len >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf
}

fn decode_utf8(bytes &[]u8) string {
	if utf8_bom(bytes) {
		body := bytes[3..].clone()
		return lossy(&body)
	}
	return lossy(bytes)
}

fn encode_utf8(text &string, bom bool) ![]u8 {
	mut result := []u8{}
	if bom { result << [u8(0xef), 0xbb, 0xbf] }
	result << text.bytes()
	return result
}

fn utf8_binary(bytes &[]u8) bool { return u8(0) in bytes }

fn identity_text(text &string) string { return text.clone() }

pub struct Worktree implements IClone {
pub:
	path     string
	branch   ?string
	prunable bool
}

fn worktrees(r &Repo) ![]Worktree {
	output := run(r, ['worktree', 'list', '--porcelain', '-z'], []u8{})!
	mut result := []Worktree{}
	mut path := ''
	mut branch := ?string(none)
	mut prunable := false
	for field in output.stdout_str().split('\x00') {
		if field == '' {
			if path != '' {
				result << Worktree{ path: path.clone(), branch: branch, prunable: prunable }
			}
			path = ''
			branch = none
			prunable = false
		} else if field.starts_with('worktree ') {
			path = field[9..].clone()
		} else if field.starts_with('branch refs/heads/') {
			branch = field[18..].clone()
		} else if field.starts_with('prunable') {
			prunable = true
		}
	}
	if path != '' { result << Worktree{ path: path, branch: branch, prunable: prunable } }
	return result
}

struct IndexEntry implements IClone {
	path          string
	mode          string
	id            string
	stage         int
	intent_to_add bool
}

fn index_entries(r &Repo) ![]IndexEntry {
	output := run(r, ['ls-files', '--stage', '--debug', '-z'], []u8{})!
	bytes := output.stdout_str()
	mut remaining := bytes.clone()
	mut result := []IndexEntry{}
	for remaining != '' {
		at := remaining.index('\x00') or { break }
		record := remaining[..at]
		tab := record.index('\t') or { return error('invalid Git index entry') }
		fields := record[..tab].split(' ')
		if fields.len != 3 { return error('invalid Git index metadata') }
		tail := remaining[at + 1..]
		marker := tail.index('flags: ') or { return error('missing Git index flags') }
		end := tail.index_after('\n', marker) or { tail.len }
		flags := rust_trim((tail[marker + 7..end]).clone())
		result << IndexEntry{ path: record[tab + 1..].clone(), mode: fields[0].clone(), id: fields[1].clone(), stage: fields[2].int(), intent_to_add: (strconv.parse_uint(flags, 16, 64) or { u64(0) }) & u64(0x20000000) != 0 }
		remaining = if end < tail.len { tail[end + 1..].clone() } else { '' }
	}
	return result
}

fn rust_whitespace(r rune) bool {
	return (r >= 9 && r <= 13) || r == 32 || r == 0x85 || r == 0xa0 || r == 0x1680 || (r >= 0x2000 && r <= 0x200a) || r in [
		rune(0x2028),
		0x2029,
		0x202f,
		0x205f,
		0x3000,
	]
}

fn rust_trim(text string) string {
	runes := text.runes()
	mut start := 0
	mut end := runes.len
	for start < end && rust_whitespace(runes[start]) { start++ }
	for end > start && rust_whitespace(runes[end - 1]) { end-- }
	return runes[start..end].string()
}

fn rust_trim_end(text string) string {
	runes := text.runes()
	mut end := runes.len
	for end > 0 && rust_whitespace(runes[end - 1]) { end-- }
	return runes[..end].string()
}

fn rust_lines(text string) []string {
	mut result := []string{}
	lines := inclusive_lines(&text)
	for line in lines {
		if line.ends_with('\n') {
			mut end := line.len - 1
			if end > 0 && line[end - 1] == `\r` { end-- }
			result << line[..end].clone()
		} else {
			result << line.clone()
		}
	}
	return result
}
