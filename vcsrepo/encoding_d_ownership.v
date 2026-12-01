module vcsrepo

import encoding.utf8

// External document codecs are carried by explicit functions; the default is UTF-8.
// Hosts can install their existing charset/ASCII-conversion routines without loss.
pub struct TextEncoding {
pub:
	decode    fn (&[]u8) string  = decode_utf8
	encode    fn (&string) ![]u8 = encode_utf8
	is_binary fn (&[]u8) bool    = binary_utf8
}

pub type EncodingResolver = fn (&string) !TextEncoding
pub type EncodingDetector = fn (&string, &[]u8) TextEncoding
pub type LineDiffer = fn (&string, &string) []LineHunk

fn utf8_encoding(_ &string) !TextEncoding { return TextEncoding{} }

fn decode_utf8(bytes &[]u8) string {
	body := if bytes.len >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf {
		bytes[3..]
	} else {
		bytes.clone()
	}
	text := body.bytestr()
	if utf8.validate_str(text.clone()) { return text.clone() }
	return text.runes().string()
}

fn encode_utf8(text &string) ![]u8 { return text.bytes() }

fn binary_utf8(bytes &[]u8) bool { return u8(0) in bytes }

pub fn diff_hunks(old_text &string, new_text &string, histogram LineDiffer) []LineHunk {
	return histogram(old_text, new_text)
}

fn normalize_eol(text &string) string { return text.replace('\r\n', '\n').replace('\r', '\n') }

fn all_added(text &string) []LineHunk {
	value := normalize_eol(text)
	if value == '' { return []LineHunk{} }
	count := value.count('\n') + if value.ends_with('\n') { 0 } else { 1 }
	return [LineHunk{ kind: .added, start: 0, lines: u32(count), old_start: 0, old_lines: 0, old_text: '' }]
}
