module javacompile

import encoding.utf8
import os
import strconv
import strings
import x.json2

// Small imported primitives below follow their pinned Rust sibling sources.
// They support this port; those sibling files are not marked translated.
fn append_default_jobs(mut args []string, jobs int) {
	for arg in args {
		if arg in ['--parallel', '--jobs'] { return }
		for prefix in ['-j', '--parallel=', '--jobs='] {
			if arg.starts_with(prefix) && arg[prefix.len..].bytes().all(it >= `0` && it <= `9`) {
				return
			}
		}
	}
	mut at := args.index('--')
	if at < 0 { at = args.len }
	args.insert(at, ['-j', if jobs > 0 { jobs.str() } else { '1' }])
}

fn package_manager(root &string) string {
	for dir in ancestors(root) {
		if text := os.read_file(os.join_path(dir, 'package.json')) {
			if value := json2.decode[json2.Any](text) {
				if pm := value.as_map()['packageManager'] {
					if pm is string {
						name := pm.all_before('@')
						if name in ['pnpm', 'yarn', 'bun', 'npm'] { return name.clone() }
					}
				}
			}
		}
		markers := ['pnpm-lock.yaml', 'yarn.lock', 'bun.lock', 'bun.lockb', 'package-lock.json']
		names := ['pnpm', 'yarn', 'bun', 'bun', 'npm']
		for i, marker in markers {
			if os.is_file(os.join_path(dir, marker)) { return names[i].clone() }
		}
	}
	return 'npm'
}

struct WorkPath {
	text  string
	after int
}

fn quoted_work_path(chars &[]rune, start int, quote rune) ?WorkPath {
	mut index := start
	mut bytes := []u8{}
	for index < chars.len {
		ch := chars[index]
		index++
		if ch == quote {
			text := bytes.bytestr()
			if !utf8.validate_str(text.clone()) { return none }
			return WorkPath{ text: text.clone(), after: index }
		}
		if ch == `\\` && quote == `"` {
			if index >= chars.len { return none }
			escaped := chars[index]
			index++
			mut byte := u8(0)
			match escaped {
				`a` { byte = 7 }
				`b` { byte = 8 }
				`f` { byte = 12 }
				`n` { byte = 10 }
				`r` { byte = 13 }
				`t` { byte = 9 }
				`v` { byte = 11 }
				`\\` { byte = `\\` }
				`"` { byte = `"` }
				`x`, `u`, `U` {
					width := if escaped == `x` {
						2
					} else if escaped == `u` {
						4
					} else {
						8
					}
					if index + width > chars.len { return none }
					digits := chars[index..index + width].string()
					index += width
					parsed := strconv.parse_uint(digits, 16, 32) or { return none }
					if escaped == `x` {
						byte = u8(parsed)
					} else {
						if parsed > 0x10ffff || (parsed >= 0xd800 && parsed <= 0xdfff) {
							return none
						}
						bytes << rune(parsed).str().bytes()
						continue
					}
				}
				else {
					if escaped < `0` || escaped > `7` || index + 2 > chars.len { return none }
					digits := escaped.str() + chars[index..index + 2].string()
					index += 2
					parsed := strconv.parse_uint(digits, 8, 8) or { return none }
					byte = u8(parsed)
				}
			}
			bytes << byte
		} else {
			if ch == `\n` && quote == `"` { return none }
			bytes << ch.str().bytes()
		}
	}
	return none
}

fn whitespace(r rune) bool {
	return r in [`\t`, `\n`, `\v`, `\f`, `\r`, ` `, rune(0x85), rune(0xa0), rune(0x1680), rune(0x2028),
		rune(0x2029), rune(0x202f), rune(0x205f), rune(0x3000)] || (r >= 0x2000 && r <= 0x200a)
}

fn work_modules(text &string) []string {
	chars := text.runes()
	mut tokens := []string{}
	mut i := 0
	for i < chars.len {
		ch := chars[i]
		i++
		if ch in [`\n`, `(`, `)`] {
			tokens << ch.str()
			continue
		}
		if whitespace(ch) { continue }
		if ch == `/` && i < chars.len && chars[i] == `/` {
			for i < chars.len {
				c := chars[i]
				i++
				if c == `\n` {
					tokens << '\n'
					break
				}
			}
			continue
		}
		if ch in [`"`, rune(96)] {
			token := quoted_work_path(&chars, i, ch) or { return []string{} }
			tokens << token.text.clone()
			i = token.after
			continue
		}
		mut token := ch.str()
		for i < chars.len && !whitespace(chars[i]) && chars[i] !in [`(`, `)`] {
			token += chars[i].str()
			i++
		}
		tokens << token
	}
	mut out := []string{}
	mut start := true
	i = 0
	for i < tokens.len {
		token := tokens[i].clone()
		i++
		if token == '\n' {
			start = true
			continue
		}
		if start && token == 'use' && i < tokens.len {
			path := tokens[i].clone()
			i++
			if path == '(' {
				mut paths := []string{}
				mut closed := false
				for i < tokens.len {
					p := tokens[i].clone()
					i++
					if p == ')' {
						closed = true
						break
					}
					if p != '\n' && p != '' { paths << p.clone() }
				}
				if closed {
					for p in paths { if p !in out { out << p.clone() } }
				}
			} else if path != '\n' && path != '' && path !in out {
				out << path.clone()
			}
		}
		start = false
	}
	return out
}

struct MavenBuilding {
	name  string
	index u32
	total u32
}

fn maven_building(line &string) ?MavenBuilding {
	prefix := '[INFO] Building '
	if !line.starts_with(prefix) { return none }
	body := line[prefix.len..]
	open := body.last_index('[') or { return none }
	counts := body[open + 1..].trim_right(']').split('/')
	if counts.len != 2 { return none }
	n := strconv.parse_uint(counts[0].trim_space(), 10, 32) or { return none }
	total := strconv.parse_uint(counts[1].trim_space(), 10, 32) or { return none }
	return MavenBuilding{ name: body[..open].trim_space(), index: u32(n), total: u32(total) }
}

fn strip_ansi(text &string) string {
	if !text.contains('\x1b') { return text.clone() }
	mut out := strings.new_builder(text.len)
	chars := text.runes()
	mut i := 0
	for i < chars.len {
		c := chars[i]
		i++
		if c != 0x1b {
			out.write_string(c.str())
			continue
		}
		if i < chars.len && chars[i] == `[` {
			i++
			for i < chars.len {
				final := chars[i]
				i++
				if (final >= `A` && final <= `Z`) || (final >= `a` && final <= `z`) || final == `~` {
					break
				}
			}
		} else {
			if i < chars.len { i++ }
		}
	}
	return out.str()
}

fn error_summary(output &ProcessOutput) string {
	if output.text.contains('org.gradle.wrapper.GradleWrapperMain') {
		return 'gradle/wrapper/gradle-wrapper.jar is missing (often excluded by a `*.jar` rule in .gitignore). Restore it, run `gradle wrapper` with an installed Gradle, or choose Distribution: Local installation in Settings › Build, Execution, Deployment › Gradle.'
	}
	mut lines := []string{}
	for line in output.text.split_into_lines() {
		if !line.starts_with('[ERROR]') && !line.starts_with('FAILURE:') && !line.starts_with('* What went wrong') && !line.starts_with('> ') {
			continue
		}
		mut text := line.clone()
		for text.starts_with('[ERROR]') { text = text[7..].clone() }
		text = text.trim_space()
		if text == '' || text.starts_with('Re-run Maven') || text.starts_with('To see the full stack trace') {
			continue
		}
		lines << text
		if lines.len == 4 { break }
	}
	mut summary := 'the build failed'
	if lines.len > 0 {
		summary = lines.join('\n')
	} else {
		all := output.text.split_into_lines()
		for i := all.len - 1; i >= 0; i-- {
			if all[i].trim_space() != '' {
				summary = all[i].trim_space()
				break
			}
		}
	}
	if output.truncated {
		summary += '\n[the build printed more than the retained output; this summary may miss lines]'
	}
	return summary
}

// Rust String::from_utf8_lossy groups a truncated valid prefix into one U+FFFD.
fn lossy_utf8(text &string) string {
	if utf8.validate_str(text.clone()) { return text.clone() }
	mut out := strings.new_builder(text.len)
	mut i := 0
	for i < text.len {
		b := (*text)[i]
		if b < 0x80 {
			out.write_u8(b)
			i++
			continue
		}
		width := if b >= 0xc2 && b < 0xe0 {
			2
		} else if b >= 0xe0 && b < 0xf0 {
			3
		} else if b >= 0xf0 && b < 0xf5 {
			4
		} else {
			0
		}
		if width == 0 {
			out.write_string('�')
			i++
			continue
		}
		mut valid := 1
		for valid < width && i + valid < text.len {
			next := (*text)[i + valid]
			if next & 0xc0 != 0x80 { break }
			if valid == 1 && ((b == 0xe0 && next < 0xa0) || (b == 0xed && next >= 0xa0) || (b == 0xf0 && next < 0x90) || (b == 0xf4 && next >= 0x90)) {
				break
			}
			valid++
		}
		if valid == width {
			out.write_string(text[i..i + width])
			i += width
		} else {
			out.write_string('�')
			i += valid
		}
	}
	return out.str()
}
