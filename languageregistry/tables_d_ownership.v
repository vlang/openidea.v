module languageregistry

import coresettings
import os
import regex.pcre

pub struct FileTypes {
pub mut:
	associations map[string]coresettings.FileTypeAssociation
	overrides    map[string]string
}

// file_types_from_settings resolves relative paths against the project root.
pub fn file_types_from_settings(files &coresettings.FileSettings, root ?string) FileTypes {
	mut overrides := map[string]string{}
	has_root := root != none
	project := root or { '' }
	for path, language in files.file_type_overrides {
		id := language.trim_space()
		if id == '' {
			continue
		}
		if os.is_abs_path(path) {
			overrides[path] = id
		} else if has_root {
			overrides[os.join_path(project.clone(), path)] = id
		}
	}
	return FileTypes{ associations: files.file_types.clone(), overrides: overrides }
}

fn (f &FileTypes) clone() FileTypes {
	return FileTypes{ associations: f.associations.clone(), overrides: f.overrides.clone() }
}

fn (f &FileTypes) equal(other &FileTypes) bool {
	return f.associations == other.associations && f.overrides == other.overrides
}

struct IndexedPattern {
	text  string
	index int
	order int
}

struct FirstLine {
	expression pcre.Regex
	index      int
}

struct Tables {
mut:
	by_ext     map[string]int
	by_name    map[string]int
	name_globs []IndexedPattern
	hashbangs  []IndexedPattern
	first_line []FirstLine
	overrides  map[string]int
}

enum Pattern {
	extension
	name
	glob
}

fn has_wildcard(text &string) bool {
	return text.contains('*') || text.contains('?')
}

fn classify(text &string) (Pattern, string) {
	if text.starts_with('*.') && text.len > 2 {
		suffix := (*text)[2..]
		if !has_wildcard(&suffix) {
			return .extension, suffix.to_lower_ascii()
		}
	}
	return if has_wildcard(text) { Pattern.glob } else { Pattern.name }, text.clone()
}

fn removed_pattern(files &FileTypes, id &string, pattern &string) bool {
	for language, association in files.associations {
		if language != *id {
			continue
		}
		for removed in association.removed_patterns {
			if removed.trim_space().to_lower_ascii() == pattern.to_lower_ascii() {
				return true
			}
		}
	}
	return false
}

fn compare_globs(left &IndexedPattern, right &IndexedPattern) int {
	if left.text.len == right.text.len {
		return left.order - right.order
	}
	return right.text.len - left.text.len
}

fn build_tables(languages &[]LanguageConfig, files &FileTypes, mut tables Tables) {
	mut builtins := []IndexedPattern{}
	mut user := []IndexedPattern{}
	mut ids := map[string]int{}
	for index, language in languages {
		ids[language.id] = index
		for ext in language.extensions {
			pattern := '*.${ext}'
			if !removed_pattern(files, &language.id, &pattern) {
				tables.by_ext[ext.to_lower_ascii()] = index
			}
		}
		for name in language.filenames {
			if removed_pattern(files, &language.id, &name) {
				continue
			}
			if has_wildcard(&name) {
				builtins << IndexedPattern{ text: name.clone(), index: index, order: builtins.len }
			} else {
				tables.by_name[name] = index
			}
		}
		if pattern := language.first_line {
			expression := pcre.compile(pattern.clone()) or {
				eprintln('language ${language.id}: invalid first-line pattern: ${err}')
				continue
			}
			tables.first_line << FirstLine{ expression: expression, index: index }
		}
	}
	for id in files.associations.keys().sorted() {
		index := ids[id] or { continue }
		// Use the values by reference to keep their storage with FileTypes.
		for current, association in files.associations {
			if current != id {
				continue
			}
			for raw in association.patterns {
				pattern := raw.trim_space()
				if pattern == '' {
					continue
				}
				kind, text := classify(&pattern)
				match kind {
					.extension { tables.by_ext[text] = index }
					.name { tables.by_name[text] = index }
					.glob { user << IndexedPattern{ text: text, index: index, order: user.len } }
				}
			}
			for raw in association.hashbangs {
				text := raw.trim_space()
				if text != '' {
					tables.hashbangs << IndexedPattern{ text: text, index: index }
				}
			}
			break
		}
	}
	user.sort_with_compare(compare_globs)
	builtins.sort_with_compare(compare_globs)
	tables.name_globs = user
	tables.name_globs << builtins
	for path, language in files.overrides {
		index := ids[language] or { continue }
		tables.overrides[path] = index
	}
}

// A shebang token can be an interpreter's basename or an env argument.
fn hashbang_runs(line &string, interpreter &string) bool {
	if !line.starts_with('#!') {
		return false
	}
	rest := (*line)[2..]
	for token in rest.split_any('/ \t\n\r\v\f\u0085\u00a0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a\u2028\u2029\u202f\u205f\u3000') {
		if token == *interpreter {
			return true
		}
	}
	return false
}

// The filename pattern matches runes, keeping ? to one Unicode character.
fn wildcard_match(pattern &string, name &string) bool {
	p := pattern.runes()
	n := name.runes()
	mut pi, mut ni := 0, 0
	mut after_star, mut matched := -1, 0
	for ni < n.len {
		if pi < p.len && (p[pi] == `?` || p[pi] == n[ni]) {
			pi++
			ni++
		} else if pi < p.len && p[pi] == `*` {
			after_star = pi + 1
			matched = ni
			pi++
		} else if after_star >= 0 {
			matched++
			ni = matched
			pi = after_star
		} else {
			return false
		}
	}
	for pi < p.len && p[pi] == `*` {
		pi++
	}
	return pi == p.len
}
