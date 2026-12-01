module vcsrepo

pub struct PartialText implements IClone {
pub:
	text string
	bom  bool
}

pub fn (repo &Repo) preview_partial_commit(file &PartialCommitFile, encoding &TextEncoding) !string {
	relative := repo.rel_path(&file.path)!
	d := &repo.cell.get().dependencies
	result := d.preview_partial_commit(&d.context, repo, &relative, file, encoding)!
	return result.text.clone()
}

pub fn (repo &Repo) stage_formatted_text(path &string, before &string, after &string, encoding &TextEncoding) ! {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	rel := repo.rel_path(path)!
	bytes := repo.file_bytes_at(path, ':0')!
	if bytes.values.len == 0 || encoding.is_binary(&bytes.values[0]) {
		return error('The selected index text changed')
	}
	staged := encoding.decode(&bytes.values[0])
	if normalize_eol(&staged) != *before { return error('The selected index text changed') }
	d := &repo.cell.get().dependencies
	hunks := d.line_diff(&d.context, repo, &staged, after)
	mut selected := []int{cap: hunks.len}
	for index in 0 .. hunks.len { selected << index }
	patch := d.partial_patch(&d.context, repo, &rel, &staged, after, &selected)
	codec := *encoding
	resolver := fn [codec] (_ &string) !TextEncoding { return codec }
	d.stage_patch(&d.context, repo, &patch, resolver)!
}

pub fn (repo &Repo) create_patch(paths &[]string, reverse bool) !string {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	relative := repo.rel_paths(paths)!
	d := &repo.cell.get().dependencies
	patch := d.working_patch(&d.context, repo, &relative, reverse, true)!
	return patch.text.clone()
}

pub fn (repo &Repo) patch_file_diff(patch &string, path &string, encoding EncodingDetector) !PatchFileDiff {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	prefix := ''
	return d.patch_file_diff(&d.context, repo, patch, path, &prefix, encoding) or { return err }
}

pub fn (repo &Repo) apply_patch(patch &string) !ApplyOutcome {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	d := &repo.cell.get().dependencies
	prefix := ''
	return d.apply_patch(&d.context, repo, patch, &prefix) or { return err }
}

pub fn (repo &Repo) shelve(shelf_dir &string, name &string, paths &[]string) !ShelvedChangeList {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	relative := repo.rel_paths(paths)!
	d := &repo.cell.get().dependencies
	return d.shelve(&d.context, repo, shelf_dir, name, &relative) or { return err }
}

pub struct ConflictBlobs implements IClone {
pub:
	base   Maybe[[]u8]
	ours   Maybe[[]u8]
	theirs Maybe[[]u8]
}

pub struct ConflictVersions implements IClone {
pub:
	base   ?string
	ours   ?string
	theirs ?string
}

fn (repo &Repo) conflict_blobs(path &string) !ConflictBlobs {
	relative := repo.rel_path(path)!
	d := &repo.cell.get().dependencies
	base_revision := ':1'
	ours_revision := ':2'
	theirs_revision := ':3'
	return ConflictBlobs{
		base:   d.blob(&d.context, repo, &relative, &base_revision)!
		ours:   d.blob(&d.context, repo, &relative, &ours_revision)!
		theirs: d.blob(&d.context, repo, &relative, &theirs_revision)!
	}
}

fn decode_conflict_blobs(blobs &ConflictBlobs, encoding &TextEncoding) ConflictVersions {
	return ConflictVersions{
		base:   decode_optional_bytes(&blobs.base, encoding)
		ours:   decode_optional_bytes(&blobs.ours, encoding)
		theirs: decode_optional_bytes(&blobs.theirs, encoding)
	}
}

fn decode_optional_bytes(bytes &Maybe[[]u8], encoding &TextEncoding) ?string {
	if bytes.values.len == 0 { return none }
	return encoding.decode(&bytes.values[0])
}

fn optional_binary(bytes &Maybe[[]u8], encoding &TextEncoding) bool {
	return bytes.values.len != 0 && encoding.is_binary(&bytes.values[0])
}

pub fn (repo &Repo) conflict_versions(path &string, encoding &TextEncoding) !ConflictVersions {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	blobs := repo.conflict_blobs(path)!
	return decode_conflict_blobs(&blobs, encoding)
}

pub fn (repo &Repo) merge_versions(path &string, encoding &TextEncoding) !MergeVersions {
	mut scope := repo.execution_scope()
	defer { scope.drop() }
	sides := repo.merge_sides()!
	blobs := repo.conflict_blobs(path)!
	if optional_binary(&blobs.base, encoding) || optional_binary(&blobs.ours, encoding) || optional_binary(&blobs.theirs, encoding) {
		return MergeVersions{ binary: true, sides: sides }
	}
	texts := decode_conflict_blobs(&blobs, encoding)
	ours := if sides.reversed {
		clone_optional_string(texts.theirs)
	} else {
		clone_optional_string(texts.ours)
	}
	theirs := if sides.reversed {
		clone_optional_string(texts.ours)
	} else {
		clone_optional_string(texts.theirs)
	}
	mut merged := ?string(none)
	if our_text := ours {
		if their_text := theirs {
			base := texts.base or { '' }
			d := &repo.cell.get().dependencies
			merged = d.merge_file(&d.context, repo, &our_text, &base, &their_text)!
		}
	}
	return MergeVersions{ binary: false, base: clone_optional_string(texts.base), ours: ours, theirs: theirs, sides: sides, merged: merged }
}
