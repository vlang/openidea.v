module pluginruntime

import strconv

pub struct Version implements IClone {
pub:
	major      u64
	minor      u64
	patch      u64
	prerelease string
	metadata   string
}

fn version_number(text &string) !u64 {
	if text.len == 0 || (text.len > 1 && (*text)[0] == `0`) {
		return error('invalid semantic version number')
	}
	for b in *text { if b < `0` || b > `9` { return error('invalid semantic version number') } }
	return strconv.parse_uint(text.clone(), 10, 64) or { return err }
}

pub fn parse_version(text &string) !Version {
	build := text.split('+')
	if build.len > 2 { return error('invalid semantic version build metadata') }
	metadata := if build.len == 2 { build[1].clone() } else { ''.to_owned() }
	main := build[0]
	dash := main.index('-') or { main.len }
	prerelease := if dash < main.len { main[dash + 1..].clone() } else { ''.to_owned() }
	numbers := main[..dash].split('.')
	if numbers.len != 3 { return error('expected major.minor.patch semantic version') }
	if build.len == 2 { validate_identifiers(&metadata, false) or { return err } }
	if dash < main.len { validate_identifiers(&prerelease, true) or { return err } }
	return Version{ major: version_number(&numbers[0]) or { return err }, minor: version_number(&numbers[1]) or { return err }, patch: version_number(&numbers[2]) or { return err }, prerelease: prerelease, metadata: metadata }
}

fn validate_identifiers(text &string, numeric_leading_zero bool) ! {
	for id in text.split('.') {
		if id.len == 0 { return error('empty semantic version identifier') }
		mut numeric := true
		for b in id {
			if !((b >= `0` && b <= `9`) || (b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) || b == `-`) {
				return error('invalid semantic version identifier')
			}
			if b < `0` || b > `9` { numeric = false }
		}
		if numeric_leading_zero && numeric && id.len > 1 && id[0] == `0` {
			return error('leading zero in prerelease number')
		}
	}
}

fn version_greater(a &Version, b &Version) bool {
	if a.major != b.major { return a.major > b.major }
	if a.minor != b.minor { return a.minor > b.minor }
	if a.patch != b.patch { return a.patch > b.patch }
	if a.prerelease == b.prerelease { return false }
	if a.prerelease.len == 0 { return true }
	if b.prerelease.len == 0 { return false }
	left := a.prerelease.split('.')
	right := b.prerelease.split('.')
	for i in 0 .. min(left.len, right.len) {
		if left[i] == right[i] { continue }
		ln := left[i].bytes().all(it >= `0` && it <= `9`)
		rn := right[i].bytes().all(it >= `0` && it <= `9`)
		if ln && rn {
			return if left[i].len != right[i].len {
				left[i].len > right[i].len
			} else {
				left[i] > right[i]
			}
		}
		if ln != rn { return !ln }
		return left[i] > right[i]
	}
	return left.len > right.len
}

pub fn host_api() Version { return Version{ major: 1, minor: 19, patch: 0 } }

pub struct VersionOption implements IClone {
pub:
	present bool
	value   Version
}

pub fn component_api(names &[]string) !VersionOption {
	mut highest := VersionOption{}
	for name in *names {
		if !name.starts_with(plugin_package_prefix) { continue }
		rest := name[plugin_package_prefix.len..]
		at := rest.index('@') or { return error('the component uses the unversioned plugin interface "${name}"') }
		text := rest[at + 1..].clone()
		version := parse_version(&text) or { return error('bad plugin API version in "${name}": ${err.msg()}') }
		if !highest.present || version_greater(&version, &highest.value) {
			highest = VersionOption{ present: true, value: version.clone() }
		}
	}
	return highest
}

pub fn check_api(built_for &Version, host &Version) ! {
	same_line := built_for.major == host.major && (host.major > 0 || built_for.minor == host.minor)
	newer := built_for.major > host.major || (built_for.major == host.major && built_for.minor > host.minor)
	if same_line && !newer { return }
	b := '${built_for.major}.${built_for.minor}'
	h := '${host.major}.${host.minor}'
	if newer {
		return error("the component was built for plugin API ${b}, newer than this IDE's ${h}: update OpenIDEA")
	}
	return error('the component was built for plugin API ${b}; this IDE runs ${h}: rebuild it with the ${h} SDK')
}
