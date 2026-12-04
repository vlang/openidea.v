module pluginuipoints

// Supporting translation of ide_extension::validate_when from the same pinned
// upstream commit. The selected validators invoke this exact grammar.
enum WhenTokenKind {
	id
	string_value
	op
}

struct WhenToken implements IClone {
	kind  WhenTokenKind
	value string
}

struct WhenParser {
	tokens []WhenToken
	source string
mut:
	position int
}

fn when_tokens(src &string) ![]WhenToken {
	mut out := []WhenToken{}
	mut i := 0
	for i < src.len {
		c := (*src)[i]
		if c in [u8(9), 10, 11, 12, 13, 32, 0x85, 0xa0] {
			i++
			continue
		}
		if i + 1 < src.len && (*src)[i..i + 2] in ['&&', '||', '==', '!='] {
			out << WhenToken{ kind: .op, value: (*src)[i..i + 2].clone() }
			i += 2
			continue
		}
		if c in [`!`, `(`, `)`] {
			out << WhenToken{ kind: .op, value: (*src)[i..i + 1].clone() }
			i++
			continue
		}
		if c in [`'`, `"`] {
			start := i
			i++
			for i < src.len && (*src)[i] != c { i++ }
			if i == src.len { return error('unterminated string in when clause: ${*src}') }
			out << WhenToken{ kind: .string_value, value: (*src)[start + 1..i].clone() }
			i++
			continue
		}
		start := i
		for r in (*src)[i..].runes() {
			if !(when_identifier_rune(r) || r in [`_`, `.`, `-`, `:`, `/`]) { break }
			i += r.str().len
		}
		if i == start { return error('unexpected character in when clause: ${*src}') }
		out << WhenToken{ kind: .id, value: (*src)[start..i].clone() }
	}
	return out.clone()
}

pub fn validate_when(src &string) ! {
	if src.len > 512 { return error('when clause longer than 512 bytes') }
	if rust_trim(src).len == 0 { return }
	tokens := when_tokens(src) or { return err }
	mut parser := WhenParser{ tokens: tokens.clone(), source: src.clone() }
	parser.parse_or() or { return err }
	if parser.position != parser.tokens.len {
		return error('unexpected token in when clause: ${*src}')
	}
}

fn (p &WhenParser) is_op(op string) bool {
	return p.position < p.tokens.len && p.tokens[p.position].kind == .op && p.tokens[p.position].value == op
}

fn (mut p WhenParser) parse_or() ! {
	p.parse_and() or { return err }
	for p.is_op('||') {
		p.position++
		p.parse_and() or { return err }
	}
}

fn (mut p WhenParser) parse_and() ! {
	p.parse_unary() or { return err }
	for p.is_op('&&') {
		p.position++
		p.parse_unary() or { return err }
	}
}

fn (mut p WhenParser) parse_unary() ! {
	if p.is_op('!') {
		p.position++
		p.parse_unary() or { return err }
		return
	}
	if p.is_op('(') {
		p.position++
		p.parse_or() or { return err }
		if !p.is_op(')') { return error("missing ')' in when clause: ${p.source}") }
		p.position++
		return
	}
	if p.position >= p.tokens.len || p.tokens[p.position].kind != .id {
		return error('expected a context key in when clause: ${p.source}')
	}
	id := &p.tokens[p.position].value
	if id.starts_with('workspaceContains:') {
		path := (*id)['workspaceContains:'.len..]
		if path.len == 0 || path.starts_with('/') || path.contains('\\') || '..' in path.split('/') {
			return error('workspaceContains: needs a relative path inside the project: ${p.source}')
		}
	}
	p.position++
	if p.is_op('==') || p.is_op('!=') {
		p.position++
		if p.position >= p.tokens.len || p.tokens[p.position].kind == .op {
			return error('missing value after comparison in when clause: ${p.source}')
		}
		p.position++
	}
}
