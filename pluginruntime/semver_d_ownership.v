module pluginruntime

import strconv

// Rust semver::Version uses unsigned 64-bit components, including overflow checks.
pub struct ApiVersion implements IClone {
pub:
	major      u64
	minor      u64
	patch      u64
	prerelease string
	metadata   string
}

fn numeric_component(text &string) !u64 {
	if text.len == 0 || (text.len > 1 && (*text)[0] == `0`) {
		return error('invalid numeric version')
	}
	for c in text { if c < `0` || c > `9` { return error('invalid numeric version') } }
	return strconv.parse_uint(text.clone(), 10, 64) or { return err }
}

fn valid_identifiers(text &string, prerelease bool) ! {
	if text.len == 0 { return error('empty version identifier') }
	for item in text.split('.') {
		if item.len == 0 { return error('empty version identifier') }
		mut numeric := true
		for c in item {
			if c < `0` || c > `9` { numeric = false }
			if !((c >= `0` && c <= `9`) || (c >= `A` && c <= `Z`) || (c >= `a` && c <= `z`) || c == `-`) {
				return error('invalid version identifier')
			}
		}
		if prerelease && numeric && item.len > 1 && item[0] == `0` {
			return error('leading zero in prerelease')
		}
	}
}

pub fn parse_api_version(text &string) !ApiVersion {
	mut base := text.clone()
	mut metadata := ''
	if at := base.index('+') {
		metadata = base[at + 1..].clone()
		base = base[..at].clone()
		valid_identifiers(&metadata, false) or { return err }
	}
	mut prerelease := ''
	if at := base.index('-') {
		prerelease = base[at + 1..].clone()
		base = base[..at].clone()
		valid_identifiers(&prerelease, true) or { return err }
	}
	parts := base.split('.')
	if parts.len != 3 { return error('expected major.minor.patch') }
	return ApiVersion{ major: numeric_component(&parts[0]) or { return err }, minor: numeric_component(&parts[1]) or { return err }, patch: numeric_component(&parts[2]) or { return err }, prerelease: prerelease, metadata: metadata }
}

fn is_numeric(text &string) bool {
	if text.len == 0 { return false }
	for c in text { if c < `0` || c > `9` { return false } }
	return true
}

pub fn (a &ApiVersion) less(b &ApiVersion) bool {
	if a.major != b.major { return a.major < b.major }
	if a.minor != b.minor { return a.minor < b.minor }
	if a.patch != b.patch { return a.patch < b.patch }
	// semver::Version::Ord includes build metadata after precedence ties.
	if a.prerelease == b.prerelease { return metadata_less(&a.metadata, &b.metadata) }
	if a.prerelease == '' { return false }
	if b.prerelease == '' { return true }
	left := a.prerelease.split('.')
	right := b.prerelease.split('.')
	for i in 0 .. min(left.len, right.len) {
		if left[i] == right[i] { continue }
		ln := is_numeric(&left[i])
		rn := is_numeric(&right[i])
		if ln && rn {
			if left[i].len != right[i].len { return left[i].len < right[i].len }
			return left[i] < right[i]
		}
		if ln != rn { return ln }
		return left[i] < right[i]
	}
	return left.len < right.len
}

fn metadata_less(a &string, b &string) bool {
	if *a == *b { return false }
	if a.len == 0 { return true }
	if b.len == 0 { return false }
	left := a.split('.')
	right := b.split('.')
	for i in 0 .. min(left.len, right.len) {
		if left[i] == right[i] { continue }
		ln := is_numeric(&left[i])
		rn := is_numeric(&right[i])
		if ln && rn {
			return numeric_metadata_less(&left[i], &right[i])
		}
		if ln != rn { return ln }
		return left[i] < right[i]
	}
	return left.len < right.len
}

// Numeric build identifiers may have leading zeroes and exceed u64. Compare
// borrowed bytes directly, then use the original length to break equal-value
// ties. No temporary owned substrings are needed for this inspection.
fn numeric_metadata_less(a &string, b &string) bool {
	mut a_start := 0
	mut b_start := 0
	for a_start < a.len && (*a)[a_start] == `0` { a_start++ }
	for b_start < b.len && (*b)[b_start] == `0` { b_start++ }
	a_digits := a.len - a_start
	b_digits := b.len - b_start
	if a_digits != b_digits { return a_digits < b_digits }
	for i in 0 .. a_digits {
		ac := (*a)[a_start + i]
		bc := (*b)[b_start + i]
		if ac != bc { return ac < bc }
	}
	return a.len < b.len
}
