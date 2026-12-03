module sdkdiscover

import os
import strconv
import x.json2

pub fn (d &Discovery) node_source(path_borrow &string, home_borrow &string) string {
	path := path_borrow.clone()
	home := home_borrow.clone()

	if home != '' {
		for item in node_managers {
			if starts_path(path, join(home, item.path)) { return item.source.clone() }
		}
	}
	if manager := d.services.manager_of(path) { return manager }
	if dir := parent(path) {
		if is_system_dir(dir) { return 'system' }
	}
	return 'path'
}

pub fn (d &Discovery) php_source(path_borrow &string, home_borrow &string) string {
	path := path_borrow.clone()
	home := home_borrow.clone()

	if home != '' {
		if starts_path(path, join(home, '.phpbrew'.to_owned())) { return 'phpbrew' }
		if starts_path(path, join(home, '.phpenv'.to_owned())) { return 'phpenv' }
		if starts_path(path, join(home, '.config/herd-lite'.to_owned())) || starts_path(path, join(home, 'Library/Application Support/Herd'.to_owned())) {
			return 'herd'
		}
	}
	if starts_path(path, '/opt/homebrew'.to_owned()) || starts_path(path, '/usr/local/opt'.to_owned()) {
		return 'homebrew'
	}
	if manager := d.services.manager_of(path) { return manager }
	if dir := parent(path) {
		if is_system_dir(dir) { return 'system' }
	}
	return 'path'
}

pub fn is_versioned_php_name(name_borrow &string) bool {
	name := name_borrow.clone()

	n := if name.ends_with('.exe') { name[..name.len - 4] } else { name.clone() }
	if !n.starts_with('php') { return false }
	parts := n[3..].split_nth('.', 2)
	return parts.len > 0 && digits(parts[0]) && (parts.len == 1 || digits(parts[1]))
}

pub fn (d &Discovery) versioned_php_in(dirs []string) []string {
	mut found := []string{}
	for dir in dirs {
		if d.services.is_shims_dir(dir) { continue }
		mut names := (os.ls(dir) or { []string{} }).filter(is_versioned_php_name(it))
		names.sort()
		for name in names {
			path := join(dir, name)
			if os.is_file(path) { found << path }
		}
	}
	return found
}

fn named_dirs(dir_borrow &string, prefix_borrow &string) []string {
	dir := dir_borrow.clone()
	prefix := prefix_borrow.clone()
	return subdirs(dir).filter(filename(it).starts_with(prefix))
}

pub fn (d &Discovery) php() []Sdk {
	mut found := []Candidate{}
	home := home_dir() or { '' }
	dirs := split_path(search_path())
	for p in executables_in('php'.to_owned(), &dirs) {
		if !d.is_shim(p) { found << Candidate{ path: p.clone(), source: d.php_source(p, home) } }
	}
	for p in d.versioned_php_in(dirs.clone()) {
		found << Candidate{ path: p.clone(), source: d.php_source(p, home) }
	}
	for opt in ['/opt/homebrew/opt', '/usr/local/opt'] {
		for dir in named_dirs(opt, 'php'.to_owned()) {
			found << Candidate{ path: join(dir, ('bin/' + exe('php'.to_owned())).clone()), source: 'homebrew' }
		}
	}
	for dir in named_dirs('/usr/local'.to_owned(), 'php'.to_owned()) {
		found << Candidate{ path: join(dir, ('bin/' + exe('php'.to_owned())).clone()), source: 'system' }
	}
	if home != '' {
		for manager in [Candidate{ path: '.phpbrew/php', source: 'phpbrew' },
			Candidate{ path: '.phpenv/versions', source: 'phpenv' }] {
			mut versions := subdirs(join(home, manager.path))
			versions.reverse_in_place()
			for v in versions {
				found << Candidate{ path: join(v, ('bin/' + exe('php'.to_owned())).clone()), source: manager.source.clone() }
			}
		}
		found << Candidate{ path: join(home, ('.config/herd-lite/bin/' + exe('php'.to_owned())).clone()), source: 'herd' }
		herd := join(home, 'Library/Application Support/Herd/bin'.to_owned())
		for name in os.ls(herd) or { []string{} } {
			path := join(herd, name)
			if name.starts_with('php') && !name.contains('-') && os.is_file(path) {
				found << Candidate{ path: path, source: 'herd' }
			}
		}
	}
	$if windows {
		found << Candidate{ path: r'C:\xampp\php\php.exe', source: 'xampp' }
		found << Candidate{ path: r'C:\php\php.exe', source: 'system' }
		for dir in subdirs(r'C:\laragon\bin\php'.to_owned()) {
			found << Candidate{ path: join(dir, 'php.exe'.to_owned()), source: 'laragon' }
		}
	}
	mut jobs := []Probe{}
	for item in dedupe_by_real_path(&found) {
		jobs << Probe{ kind: .php, path: item.path.clone(), source: item.source.clone() }
	}
	mut sdks := par_map(&jobs)
	newest_first(mut sdks)
	return sdks
}

fn version_key(version_borrow &string) []u64 {
	mut parts := []u64{}
	for component in version_borrow.trim_left('v').split('.') {
		parts << strconv.parse_uint(component, 10, 64) or { u64(0) }
	}
	return parts
}

fn newer(left &Sdk, right &Sdk) bool {
	lv := left.version or { '' }
	rv := right.version or { '' }
	a := version_key(lv)
	b := version_key(rv)
	for i in 0 .. min(a.len, b.len) { if a[i] != b[i] { return a[i] > b[i] } }
	return a.len > b.len
}

pub fn newest_first(mut sdks []Sdk) {
	// Stable insertion sort retains the earlier PATH candidate on equal versions.
	for i in 1 .. sdks.len {
		mut j := i
		for j > 0 {
			left := sdks[j].clone()
			right := sdks[j - 1].clone()
			if !newer(&left, &right) { break }
			sdks[j] = right
			sdks[j - 1] = left
			j--
		}
	}
}

pub fn (d &Discovery) node() []Sdk {
	mut found := []Candidate{}
	home := home_dir() or { '' }
	dirs := split_path(search_path())
	for p in executables_in('node'.to_owned(), &dirs) {
		if !d.is_shim(p) { found << Candidate{ path: p.clone(), source: d.node_source(p, home) } }
	}
	if home != '' {
		for item in node_managers {
			mut versions := subdirs(join(home, item.path))
			versions.reverse_in_place()
			for v in versions {
				suffix := if item.source == 'fnm' { 'installation/bin/' } else { 'bin/' }
				found << Candidate{ path: join(v, (suffix + exe('node'.to_owned())).clone()), source: item.source.clone() }
			}
		}
	}
	mut installs := d.services.installs(.node)
	installs.reverse_in_place()
	for item in installs {
		found << Candidate{ path: join(item.path, ('bin/' + exe('node'.to_owned())).clone()), source: item.source.clone() }
	}
	mut jobs := []Probe{}
	for item in dedupe_by_real_path(&found) {
		jobs << Probe{ kind: .node, path: item.path.clone(), source: item.source.clone() }
	}
	return par_map(&jobs)
}

pub fn package_managers() []Sdk {
	mut jobs := []Probe{}
	for name in ['npm', 'pnpm', 'yarn', 'bun'] {
		if path := which(name) {
			jobs << Probe{ kind: .package_manager, path: path, name: name.clone() }
		}
	}
	return par_map(&jobs)
}

pub fn rust_sdk(bin_borrow &string, name_borrow &string, source_borrow &string, home_borrow &string) ?Sdk {
	bin := bin_borrow.clone()
	name := name_borrow.clone()
	source := source_borrow.clone()
	home := home_borrow.clone()

	rustc := join(bin, exe('rustc'.to_owned()))
	if !os.is_file(rustc) { return none }
	mut version := ?string(none)
	if text := query(rustc, ['--version'], version_timeout) {
		parts := text.trim_string_left('rustc ').fields()
		version = if parts.len > 0 { parts[0].clone() } else { ''.to_owned() }
	}
	mut stdlib := ''.to_owned()
	if home != '' {
		stdlib = join(home, 'lib/rustlib/src/rust/library'.to_owned())
	} else {
		if sysroot := query(rustc, ['--print', 'sysroot'], version_timeout) {
			stdlib = join(sysroot, 'lib/rustlib/src/rust/library'.to_owned())
		}
	}
	return Sdk{
		path:    bin.clone()
		name:    name.clone()
		version: version
		source:  source.clone()
		home:    if home == '' {
			none
		} else {
			?string(home.clone())
		}
		extra:   if os.is_dir(stdlib) { ?string(stdlib.clone()) } else { none }
	}
}

pub fn rust() []Sdk {
	mut rustup := os.getenv_opt('RUSTUP_HOME') or { '' }
	if rustup == '' {
		if home := home_dir() { rustup = join(home, '.rustup'.to_owned()) }
	}
	mut jobs := []Probe{}
	if rustup != '' {
		for dir in subdirs(join(rustup, 'toolchains'.to_owned())) {
			jobs << Probe{ kind: .rust, path: dir.clone(), name: filename(dir) }
		}
	}
	mut out := par_map(&jobs)
	if cargo := which('cargo'.to_owned()) {
		bin := parent(cargo) or { '' }
		mut found := false
		for s in out {
			if s.path == bin {
				found = true
				break
			}
		}
		if !ends_path(bin, os.join_path('.cargo', 'bin')) && !found {
			if sdk := rust_sdk(bin, bin, 'path'.to_owned(), ''.to_owned()) { out << sdk }
		}
	}
	return out
}

pub fn go_version(goroot_borrow &string) ?string {
	goroot := goroot_borrow.clone()

	if text := os.read_file(join(goroot, 'VERSION'.to_owned())) {
		lines := text.split_into_lines()
		if lines.len > 0 { return lines[0].trim_string_left('go') }
	}
	text := query(join(goroot, ('bin/' + exe('go'.to_owned())).clone()), ['version'], version_timeout) or { return none }
	parts := text.fields()
	if parts.len < 3 { return none }
	return parts[2].trim_string_left('go')
}

fn goroot_in_install(dir_borrow &string) ?string {
	dir := dir_borrow.clone()

	for root in [dir.clone(), join(dir, 'go'.to_owned())] {
		if os.is_file(join(root, ('bin/' + exe('go'.to_owned())).clone())) { return root.clone() }
	}
	return none
}

pub fn (d &Discovery) go() []Sdk {
	mut roots := []Candidate{}
	mut gopath := ''.to_owned()
	if go_program := which('go'.to_owned()) {
		gopath = query(go_program, ['env', 'GOPATH'], version_timeout) or { '' }
		if !d.is_shim(go_program) {
			if root := query(go_program, ['env', 'GOROOT'], version_timeout) {
				roots << Candidate{ path: root, source: 'path' }
			}
		}
	}
	for path in ['/usr/local/go', '/opt/homebrew/opt/go/libexec', '/usr/local/opt/go/libexec',
		'/usr/lib/go'] {
		roots << Candidate{ path: path.clone(), source: 'system' }
	}
	if home := home_dir() {
		for dir in subdirs(join(home, 'sdk'.to_owned())) {
			roots << Candidate{ path: dir.clone(), source: 'sdk' }
		}
		for dir in subdirs(join(home, 'go/pkg/mod/golang.org'.to_owned())) {
			if filename(dir).starts_with('toolchain@') {
				roots << Candidate{ path: dir.clone(), source: 'toolchain' }
			}
		}
	}
	for install in d.services.installs(.go) {
		if root := goroot_in_install(install.path) {
			roots << Candidate{ path: root, source: install.source.clone() }
		}
	}
	mut seen := map[string]bool{}
	mut jobs := []Probe{}
	for root in roots {
		if !os.is_file(join(root.path, ('bin/' + exe('go'.to_owned())).clone())) { continue }
		real := real_or_path(root.path)
		if real in seen { continue }
		seen[real] = true
		jobs << Probe{ kind: .go, path: root.path.clone(), source: root.source.clone(), extra: gopath.clone() }
	}
	return par_map(&jobs)
}

pub fn zig_dir(base_borrow &string) ?string {
	base := base_borrow.clone()

	if os.is_file(join(base, exe('zig'.to_owned()))) { return base.clone() }
	bin := join(base, bin_dir())
	if os.is_file(join(bin, exe('zig'.to_owned()))) { return bin.clone() }
	for dir in subdirs(base) {
		if os.is_file(join(dir, exe('zig'.to_owned()))) { return dir.clone() }
	}
	return none
}

pub fn (d &Discovery) zig() []Sdk {
	mut roots := []Candidate{}
	if bin := which('zig'.to_owned()) {
		if !d.is_shim(bin) {
			if dir := parent(bin) { roots << Candidate{ path: dir, source: 'path' } }
		}
	}
	for path in ['/opt/homebrew/opt/zig', '/usr/local/opt/zig'] {
		roots << Candidate{ path: path.clone(), source: 'system' }
	}
	if home := home_dir() {
		for dir in subdirs(join(home, '.zvm'.to_owned())) {
			roots << Candidate{ path: dir.clone(), source: 'zvm' }
		}
	}
	roots << d.services.installs(.zig)
	mut jobs := []Probe{}
	mut seen := map[string]bool{}
	for root in roots {
		if dir := zig_dir(root.path) {
			real := real_or_path(dir)
			if real in seen { continue }
			seen[real] = true
			jobs << Probe{ kind: .zig, path: dir.clone(), source: root.source.clone() }
		}
	}
	return par_map(&jobs)
}

pub fn dotnet() []Sdk {
	program := which('dotnet'.to_owned()) or { return []Sdk{} }
	list := query(program, ['--list-sdks'], version_timeout) or { '' }
	return dotnet_sdks(list)
}

pub fn dotnet_sdks(list_borrow &string) []Sdk {
	list := list_borrow.clone()

	mut out := []Sdk{}
	for raw in list.split_into_lines() {
		line := raw.trim_space()
		idx := line.index(' [') or { continue }
		if !line.ends_with(']') { continue }
		version := line[..idx]
		root := line[idx + 2..line.len - 1]
		parts := version.replace('-', '.').split('.')
		channel := parts[..min(parts.len, 2)].join('.'.to_owned())
		out << Sdk{ path: join(root, version), name: '.NET ${channel}', version: version.clone(), source: 'dotnet' }
	}
	out.reverse_in_place()
	return out
}

pub fn workspace_tsdk(root_borrow &string) ?string {
	root := root_borrow.clone()

	lib := join(root, 'node_modules/typescript/lib'.to_owned())
	if os.is_file(join(lib, 'tsserver.js'.to_owned())) { return lib }
	return none
}

pub fn (d &Discovery) typescript(root_borrow &string) []Sdk {
	root := root_borrow.clone()

	mut out := []Sdk{}
	if root == '' { return out }
	mut lib := workspace_tsdk(root) or { '' }
	if lib == '' {
		package := join(root, 'node_modules/typescript'.to_owned())
		if d.services.native_typescript(package) { lib = join(package, 'lib'.to_owned()) }
	}
	if lib == '' { return out }
	package := parent(lib) or { lib.clone() }
	mut version := ?string(none)
	if text := os.read_file(join(package, 'package.json'.to_owned())) {
		if value := json2.decode[json2.Any](text) {
			if value is map[string]json2.Any {
				if v := value['version'] {
					if v is string { version = v.clone() }
				}
			}
		}
	}
	has_version := version != none
	label := version or { '' }
	native := if os.is_file(join(lib, 'typescript.js'.to_owned())) {
		''.to_owned()
	} else {
		' (native)'.to_owned()
	}
	out << Sdk{
		path:    lib.clone()
		name:    'TypeScript ${label}${native}'.replace('  ', ' ').trim_space()
		version: if has_version {
			?string(label.clone())
		} else {
			none
		}
		source:  'workspace'
		home:    parent(lib)
	}
	return out
}

pub fn release_value(release_borrow &string, key_borrow &string) ?string {
	release := release_borrow.clone()
	key := key_borrow.clone()

	for raw in release.split_into_lines() {
		line := raw.trim_space()
		if !line.starts_with(key + '=') { continue }
		value := line[key.len + 1..].trim_space().trim('"')
		if value == '' { return none }
		return value.clone()
	}
	return none
}

pub fn (d &Discovery) jdk() []Sdk {
	mut out := []Sdk{}
	for j in d.services.rescan_jdks() { out << d.jdk_sdk(&j) }
	return out
}

pub fn jdk_sdk(j &Jdk) Sdk { return Discovery{}.jdk_sdk(j) }

pub fn (d &Discovery) jdk_sdk(j &Jdk) Sdk {
	java_home := launch_path(os.getenv('JAVA_HOME')) or { '' }
	release := os.read_file(join(j.home, 'release'.to_owned())) or { '' }
	version := release_value(release, 'JAVA_VERSION'.to_owned()) or { j.major.str() }
	vendor := release_value(release, 'IMPLEMENTOR'.to_owned()) or { 'JDK' }
	source := if java_home == j.home {
		'JAVA_HOME'.to_owned()
	} else if d.services.is_downloaded_jdk(j.home) {
		'downloaded'.to_owned()
	} else if d.services.is_added_jdk(j.home) {
		'added'.to_owned()
	} else {
		d.services.manager_of(j.home) or { 'system' }
	}
	return Sdk{ path: j.home.clone(), name: '${vendor} ${version}', version: version.clone(), source: source, home: j.home.clone() }
}

pub fn maven_version(home_borrow &string) ?string {
	home := home_borrow.clone()

	for name in os.ls(join(home, 'lib'.to_owned())) or { return none } {
		if name.starts_with('maven-core-') && name.ends_with('.jar') {
			return name[11..name.len - 4].clone()
		}
	}
	return none
}

pub fn maven_home(dir_borrow &string) ?string {
	dir := dir_borrow.clone()

	mvn := if current() == .windows { 'mvn.cmd' } else { 'mvn' }
	for home in [join(dir, 'libexec'.to_owned()), dir.clone()] {
		if os.is_file(join(join(home, 'bin'.to_owned()), mvn)) && os.is_dir(join(home, 'lib'.to_owned())) {
			return home.clone()
		}
	}
	return none
}

pub fn (d &Discovery) maven() []Sdk {
	mut found := []Candidate{}
	mut on_path := ''.to_owned()
	if current() == .windows {
		for dir in split_path(search_path()) {
			p := join(dir, 'mvn.cmd'.to_owned())
			if os.is_file(p) {
				on_path = p
				break
			}
		}
	} else {
		on_path = which('mvn'.to_owned()) or { '' }
	}
	if mvn := launch_path(on_path) {
		if home := grandparent(mvn) { found << Candidate{ path: home, source: 'path' } }
	}
	for key in ['MAVEN_HOME', 'M2_HOME'] {
		if value := os.getenv_opt(key) { found << Candidate{ path: value, source: 'env' } }
	}
	for path in ['/opt/homebrew/opt/maven', '/usr/local/opt/maven', '/usr/share/maven', '/opt/maven'] {
		found << Candidate{ path: path.clone(), source: 'system' }
	}
	if home := home_dir() {
		for dir in subdirs(join(home, '.sdkman/candidates/maven'.to_owned())) {
			found << Candidate{ path: dir.clone(), source: 'sdkman' }
		}
		for item in d.services.installs(.maven) {
			for dir in subdirs(item.path) {
				found << Candidate{ path: dir.clone(), source: item.source.clone() }
			}
			found << item.clone()
		}
		for dist in subdirs(join(home, '.m2/wrapper/dists'.to_owned())) {
			for hash in subdirs(dist) {
				for dir in subdirs(hash) {
					found << Candidate{ path: dir.clone(), source: 'wrapper' }
				}
				found << Candidate{ path: hash.clone(), source: 'wrapper' }
			}
		}
	}
	mut seen := map[string]bool{}
	mut out := []Sdk{}
	for item in found {
		if candidate := maven_home(item.path) {
			home := launch_path(candidate) or { candidate.clone() }
			if home in seen { continue }
			seen[home.clone()] = true
			version := maven_version(home)
			has_version := version != none
			label := version or { '' }
			out << Sdk{
				path:    home.clone()
				name:    'Maven ${label}'.trim_space()
				version: if has_version {
					?string(label.clone())
				} else {
					none
				}
				source:  item.source.clone()
				home:    home.clone()
			}
		}
	}
	return out
}
