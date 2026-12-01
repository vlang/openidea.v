module vcscommands

import gitcli
import os
import encoding.hex
import encoding.utf8
import encoding.base64
import x.json2

pub struct VirtualDocument implements IClone {
pub:
	uri                 string
	language_id         string
	text                string
	title               string
	description         ?string
	decompiled          bool
	encoding            string
	has_bom             bool
	can_reload_encoding bool
}

pub struct RevisionText implements IClone {
pub:
	text    string
	charset string
	has_bom bool
}

fn encode_image_bytes(bytes &[]u8) string { return base64.encode(bytes) }

fn path_exists(path &string) bool { return os.exists(*path) }

fn canonical_path(path &string) string { return os.real_path(*path) }

fn git_log_cache(h &Host) string {
	return os.join_path(h.cell.get().local_data_dir, 'cache', 'git-log')
}

fn join_native(root &string, path &string) string {
	return if os.is_abs_path(*path) { path.clone() } else { os.join_path(*root, *path) }
}

fn with_revision_repo(host &Host, window &string, path &string, request RepoRequest, token &CancellationToken, output &Output) !RepoReply {
	if mut p := host.project(window) {
		defer { p.drop() }
		return p.call_of(path, request, token, output) or { return err }
	}
	repo := external_log_of(host, window, path) or { return failure(.unavailable, 'external Git log is not open') }
	mut q := request.clone()
	q.root = repo.root.clone()
	q.handle = repo.handle
	return host.raw(q, token, output) or { return err }
}

fn revision_text(host &Host, window &string, path &string, rev &string, encoding ?string) !Maybe[RevisionText] {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	mut charset := 'utf-8'.to_owned()
	if label := encoding {
		r := host.primitive(RepoRequest{ op: .resolve_encoding, encoding: label.trim_space() }) or { return err }
		if !r.found { return failure(.invalid_input, 'unknown encoding "${label}"') }
		charset = r.charset.clone()
	} else if mut p := host.project(window) {
		defer { p.drop() }
		r := p.primitive(RepoRequest{ op: .vcs_encoding, path: path.clone(), rev: rev.clone() }) or { return err }
		charset = r.charset.clone()
	}
	bytes := with_revision_repo(host, window, path, RepoRequest{ op: .file_bytes_at, path: path.clone(), rev: rev.clone() }, &token, &output) or { return err }
	if !bytes.found { return Maybe[RevisionText]{} }
	has_bom := matching_bom(&bytes.bytes, &charset)
	text := with_revision_repo(host, window, path, RepoRequest{ op: .file_at, path: path.clone(), rev: rev.clone(), encoding: charset.clone() }, &token, &output) or { return err }
	value := if text.maybe_text.values.len > 0 {
		text.maybe_text.values[0].clone()
	} else {
		''.to_owned()
	}
	return some(RevisionText{ text: value, charset: charset, has_bom: has_bom })
}

fn matching_bom(bytes &[]u8, charset &string) bool {
	label := charset.to_lower()
	if label in ['utf-8', 'utf8'] {
		return bytes.len >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf
	}
	if label in ['utf-16le', 'utf-16'] {
		return bytes.len >= 2 && bytes[0] == 0xff && bytes[1] == 0xfe
	}
	if label == 'utf-16be' { return bytes.len >= 2 && bytes[0] == 0xfe && bytes[1] == 0xff }
	return false
}

fn parse_revision_target(uri &string) !Target {
	if !uri.starts_with('git-revision:') {
		return failure(.invalid_input, 'invalid Git revision URI')
	}
	encoded := uri['git-revision:'.len..].all_before('/')
	if encoded.len > 32768 || encoded.len % 2 != 0 || !encoded.bytes().all(it.is_hex_digit()) {
		return failure(.invalid_input, 'invalid Git revision URI')
	}
	bytes := hex.decode(encoded) or { return failure(.invalid_input, 'invalid Git revision URI') }
	json_text := bytes.bytestr()
	if !utf8.validate_str(json_text) {
		return failure(.invalid_input, 'invalid UTF-8 in Git revision URI')
	}
	value := json2.decode[json2.Any](json_text) or { return failure(.invalid_input, err.msg()) }
	if value !is map[string]json2.Any {
		return failure(.invalid_input, 'Git revision target must be an object')
	}
	fields := value.as_map()
	for key in ['repo', 'revision', 'path'] {
		if key !in fields || fields[key] !is string {
			return failure(.invalid_input, 'Git revision target ${key} must be a string')
		}
	}
	return Target{ repo: fields['repo'].str(), revision: fields['revision'].str(), path: fields['path'].str() }
}

pub fn revision_virtual_document(host &Host, window &string, uri &string, encoding ?string) !VirtualDocument {
	target := parse_revision_target(uri) or { return err }
	path := join_native(&target.repo, &target.path)
	result := revision_text(host, window, &path, &target.revision, encoding) or { return err }
	if result.values.len == 0 { return failure(.not_found, 'file is absent at this revision') }
	text := result.values[0].text.clone()
	language := host.primitive(RepoRequest{
		op:            .detect_language
		path:          target.path.clone()
		optional_text: if text.len > 0 {
			?string(text.all_before('\n'))
		} else {
			?string(none)
		}
	}) or { return err }
	return VirtualDocument{
		uri:                 uri.clone()
		language_id:         language.language.clone()
		text:                text
		title:               if target.path.len == 0 {
			''
		} else {
			os.file_name(target.path.clone())
		}
		description:         '${target.repo} · ${target.revision}'
		decompiled:          false
		encoding:            result.values[0].charset.to_lower()
		has_bom:             result.values[0].has_bom
		can_reload_encoding: true
	}
}

pub fn vcs_detected_git() ?string {
	return gitcli.detected_git_executable()
}

pub fn vcs_git_version(host &Host, window &string, path string) !GitExecutableInfo {
	host.require_trust(window) or { return err }
	explicit := path.trim_space()
	exe := if explicit == '' {
		vcs_detected_git() or { return failure(.unavailable, 'git executable not found on PATH') }
	} else {
		explicit.clone()
	}
	version := gitcli.git_version(exe.clone()) or {
		if err is gitcli.GitError && err.kind == .invalid_input {
			return failure(.invalid_input, err.msg())
		}
		return failure(.unavailable, err.msg())
	}
	return GitExecutableInfo{version: version, path: exe}
}

// The source imports the Histogram diff engine. It is supplied explicitly for
// this standalone command, so missing native integrations cannot return fake hunks.
pub fn vcs_diff_hunks(services &Services, old_text string, new_text string) ![]LineHunk {
	mut token := new_cancellation_token()
	defer { token.drop() }
	output := Output(DiscardOutput{})
	q := RepoRequest{ op: .diff_hunks, old_text: old_text, new_text: new_text }
	r := services.call(&q, &token, &output) or { return err }
	return r.line_hunk_list.clone()
}

pub fn vcs_clone(host &Host, request u64, url string, dest string, depth ?u32, on_output Output) ! {
	if !host.cell.get().git_enabled {
		return failure(.unavailable, 'Git integration is disabled in Settings › Version Control › Git')
	}
	mut token := host.begin_request(request)
	defer {
		host.end_request(request)
		token.drop()
	}
	output := Output(IgnoreOutputErrors{ inner: on_output })
	host.raw(RepoRequest{ op: .clone_repo, url: url, dest: dest, optional_depth: depth, recurse_submodules: host.cell.get().clone_submodules }, &token, &output) or { return err }
}

pub fn vcs_init(host &Host, window &string, dir string) ! {
	host.ensure_git_enabled(window) or { return err }
	if mut p := host.project(window) {
		defer { p.drop() }
		git := if p.config.trusted {
			if value := p.config.git_executable { ?string(value.clone()) } else { ?string(none) }
		} else {
			?string(none)
		}
		p.primitive(RepoRequest{ op: .init, dir: dir, git: git }) or { return err }
		p.refresh()
		return
	}
	host.primitive(RepoRequest{ op: .init, dir: dir }) or { return err }
}

pub fn vcs_write_patch(host &Host, window &string, path string, patch string, encoding ?string) ! {
	mut projects := []Project{}
	if p := host.project(window) {
		projects << p
		projects[0].begin_disk() or {
			projects[0].drop()
			return err
		}
	}
	defer {
		for i in 0 .. projects.len {
			projects[i].end_disk()
			projects[i].drop()
		}
	}
	mut bytes := patch.bytes()
	if label := encoding {
		r := host.primitive(RepoRequest{
			op:       .encode
			text:     patch.clone()
			encoding: label.clone()
			with_bom: label.trim_space().to_lower() in [
				'utf-16',
				'utf-16le',
				'utf-16be',
			]
		}) or { return err }
		bytes = r.bytes.clone()
	}
	parent := os.dir(path.clone())
	os.mkdir_all(parent) or { return failure(.io, err.msg()) }
	host.primitive(RepoRequest{ op: .write_atomic_strict, path: path, bytes: bytes }) or { return err }
}

pub fn vcs_read_patch(host &Host, window &string, path string) !string {
	if mut p := host.project(window) {
		defer { p.drop() }
		r := p.primitive(RepoRequest{ op: .document_snapshot, path: path.clone() }) or { return err }
		if r.found && r.dirty { return r.text.clone() }
		loaded := p.primitive(RepoRequest{ op: .load_file, path: path }) or { return err }
		return loaded.text.clone()
	}
	r := host.primitive(RepoRequest{ op: .load_text, path: path }) or { return err }
	return r.text.clone()
}
