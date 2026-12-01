module toolregistry

pub enum Os {
	mac
	linux
	windows
}

pub enum Arch {
	x64
	arm64
}

pub struct Platform {
pub:
	os   Os
	arch Arch
}

pub struct AssetRule {
pub:
	os      Os
	arch    ?Arch
	pattern string
}

fn rule(os Os, arch Arch, pattern string) AssetRule {
	return AssetRule{ os: os, arch: arch, pattern: pattern }
}

fn any_arch(os Os, pattern string) AssetRule {
	return AssetRule{ os: os, pattern: pattern }
}

fn pick_asset(names &[]string, rules &[]AssetRule, os Os, arch Arch) ?string {
	for candidate in rules {
		if candidate.os != os {
			continue
		}
		if required := candidate.arch {
			if required != arch {
				continue
			}
		}
		for name in names {
			if glob_match(candidate.pattern, name) {
				return name.clone()
			}
		}
	}
	return none
}

pub fn select_asset(names &[]string, rules &[]AssetRule, platform Platform) ?string {
	if native := pick_asset(names, rules, platform.os, platform.arch) {
		return native
	}
	if platform.arch == .arm64 && platform.os in [.mac, .windows] {
		return pick_asset(names, rules, platform.os, .x64)
	}
	return none
}

// Asset rules match names case insensitively and support only the * wildcard.
fn glob_match(pattern &string, text &string) bool {
	p := pattern.to_lower_ascii().runes()
	t := text.to_lower_ascii().runes()
	mut pi, mut ti := 0, 0
	mut star, mut mark := -1, 0
	for ti < t.len {
		if pi < p.len && p[pi] != `*` && p[pi] == t[ti] {
			pi++
			ti++
		} else if pi < p.len && p[pi] == `*` {
			star = pi
			mark = ti
			pi++
		} else if star >= 0 {
			pi = star + 1
			mark++
			ti = mark
		} else {
			return false
		}
	}
	for pi < p.len && p[pi] == `*` {
		pi++
	}
	return pi == p.len
}
