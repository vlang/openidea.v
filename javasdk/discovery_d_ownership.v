module javasdk

import os
import time
import sdkdiscover
import sdkapply

#include "@VMODROOT/javasdk/metadata.h"

fn C.openidea_java_mtime_nsec(&char) i64

fn metadata_nsec(path &string) ?i64 {
	value := unsafe { C.openidea_java_mtime_nsec(&char(path.str)) }
	if value < 0 { return none }
	return value
}

pub fn (j &Java) java_runs(java &string) bool {
	$if test {
		return j.java_runs_timeout(java, 8 * time.second)
	} $else {
		return j.java_runs_timeout(java, java_probe_timeout)
	}
}

fn (j &Java) java_runs_timeout(java &string, timeout time.Duration) bool {
	metadata := os.stat(java.clone()) or { return false }
	nano := metadata_nsec(java) or { return false }
	probes := <-j.cell.get().java_probes
	mut cached := false
	mut runnable := false
	if probe := probes.values[*java] {
		cached = probe.modified == metadata.mtime && probe.nanoseconds == nano && probe.len == metadata.size && probe.permissions == metadata.mode && (probe.runnable || time.sys_mono_now() - probe.at < u64(rescan_after))
		runnable = probe.runnable
	}
	j.cell.get().java_probes <- probes
	if cached { return runnable }
	// The imported general SDK query can run a non-executable shebang through
	// sh. Rust's Java probe is a direct executable invocation and rejects it.
	$if windows {
		runnable = sdkdiscover.query(java, ['-version'], timeout) != none
	} $else {
		runnable = metadata.mode & 0o111 != 0 && sdkdiscover.query(java, ['-version'], timeout) != none
	}
	mut updated := <-j.cell.get().java_probes
	updated.values[java.clone()] = JavaProbe{ modified: metadata.mtime, nanoseconds: nano, len: metadata.size, permissions: metadata.mode, at: time.sys_mono_now(), runnable: runnable }
	j.cell.get().java_probes <- updated
	return runnable
}

pub fn (j &Java) java_runtime(jdks &[]Jdk, min_java u32) ?Jdk {
	for candidate in jdks {
		if candidate.major >= min_java && j.java_runs(java_executable(candidate.home)) {
			return candidate.clone()
		}
	}
	return none
}

fn (j &Java) project_jdk_is_usable(jdk &Jdk) bool {
	return os.is_file(path_join(path_join(jdk.home, 'bin'.to_owned()), exe('javac'.to_owned()))) && (jdk.major < 9 || supports_java_bundles(jdk.home)) && j.java_runs(java_executable(jdk.home))
}

pub fn (j &Java) java_execution_error(java &string) ?string {
	if j.java_runs(java) { return none }
	return 'The language server Java executable (${lossy_utf8(java)}) cannot run on this machine. Choose a working JDK in ${server_jdk_setting}, or set it to Auto.'
}

pub fn (j &Java) server_jdk_error(jdk &Jdk, min_java u32) ?string {
	if message := server_jdk_metadata_error(jdk, min_java) { return message }
	return j.java_execution_error(java_executable(jdk.home))
}

pub fn (j &Java) jdtls_runtime(jdks &[]Jdk, min_java u32) ?Jdk {
	for candidate in jdks {
		if j.server_jdk_error(candidate, min_java) == none { return candidate.clone() }
	}
	return none
}

pub fn (j &Java) add_jdk_root(dir &string) {
	mut roots := <-j.cell.get().extra_roots
	if *dir !in roots.paths { roots.paths << dir.clone() }
	j.cell.get().extra_roots <- roots
}

pub fn (j &Java) set_added_jdks(homes &[]string) {
	mut next := []string{}
	for home in homes { if *home != '' { next << home.clone() } }
	mut added := <-j.cell.get().added
	changed := added.paths != next
	if changed { added.paths = next }
	j.cell.get().added <- added
	if changed {
		_ := <-j.cell.get().jdks
		j.cell.get().jdks <- Scan{}
	}
}

pub fn (j &Java) is_added(home &string) bool {
	added := <-j.cell.get().added
	mut found := false
	for path in added.paths {
		if candidate := jdk_at(path) {
			if candidate.home == *home {
				found = true
				break
			}
		}
	}
	j.cell.get().added <- added
	return found
}

pub fn (j &Java) is_downloaded(home &string) bool {
	roots := <-j.cell.get().extra_roots
	mut found := false
	for root in roots.paths {
		if starts_path(home, root) {
			found = true
			break
		}
		if real := canonical_path(root) {
			if starts_path(home, real) {
				found = true
				break
			}
		}
	}
	j.cell.get().extra_roots <- roots
	return found
}

fn (j &Java) scan() []Jdk {
	mut homes := []string{}
	if home := os.getenv_opt('JAVA_HOME') { homes << home }
	path := os.getenv('PATH')
	for dir in path_entries(path) {
		java := path_join(dir, exe('java'.to_owned()))
		if !os.is_file(java) { continue }
		if real := launch_path(java) {
			if bin := parent_path(real) {
				if home := parent_path(bin) { homes << home }
			}
		}
		break
	}
	mut roots := ['/Library/Java/JavaVirtualMachines', '/usr/lib/jvm', '/opt/homebrew/opt',
		'/usr/local/opt']
	if home := host_home() {
		for sub in ['Library/Java/JavaVirtualMachines'.to_owned(), '.jdks'.to_owned(),
			'.sdkman/candidates/java'.to_owned()] {
			roots << path_join(home, sub)
		}
	}
	extra := <-j.cell.get().extra_roots
	roots << extra.paths.clone()
	j.cell.get().extra_roots <- extra
	$if windows {
		for variable in ['ProgramFiles', 'ProgramW6432', 'LOCALAPPDATA'] {
			if value := os.getenv_opt(variable) {
				base := if variable == 'LOCALAPPDATA'.to_owned() {
					path_join(value, 'Programs'.to_owned())
				} else {
					value.clone()
				}
				for vendor in windows_vendors { roots << path_join(base, vendor) }
			}
		}
	}
	mut seen_roots := []string{}
	for root in roots {
		if root in seen_roots { continue }
		seen_roots << root.clone()
		homes << jdk_homes(root)
	}
	for dir in j.cell.get().services.version_installs() {
		homes << path_join(dir, 'Contents/Home'.to_owned())
		homes << dir.clone()
	}
	added := <-j.cell.get().added
	homes << added.paths.clone()
	j.cell.get().added <- added
	mut out := []Jdk{}
	mut seen := []string{}
	for home in homes {
		if candidate := jdk_at(home) {
			if candidate.home !in seen {
				seen << candidate.home.clone()
				out << candidate.clone()
			}
		}
	}
	return out
}

fn (j &Java) rescan(mut slot Scan) []Jdk {
	slot = Scan{ valid: true, at: time.sys_mono_now(), jdks: j.scan() }
	return clone_jdks(slot.jdks)
}

pub fn (j &Java) rescan_jdks() []Jdk {
	mut slot := <-j.cell.get().jdks
	result := j.rescan(mut slot)
	j.cell.get().jdks <- slot
	return result
}

pub fn (j &Java) installed_jdks() []Jdk {
	mut slot := <-j.cell.get().jdks
	result := if slot.valid { clone_jdks(slot.jdks) } else { j.rescan(mut slot) }
	j.cell.get().jdks <- slot
	return result
}

pub fn (j &Java) jdtls_jdks(min_java u32, data_dir &string) []Jdk {
	mut slot := <-j.cell.get().jdks
	expired := slot.valid && time.sys_mono_now() - slot.at >= u64(rescan_after)
	mut installed := if slot.valid { clone_jdks(slot.jdks) } else { j.rescan(mut slot) }
	j.cell.get().jdks <- slot
	if expired && j.jdtls_runtime(installed, min_java) == none { installed = j.rescan_jdks() }
	return runtime_candidates(installed, data_dir)
}

fn clone_jdks(values &[]Jdk) []Jdk {
	mut out := []Jdk{cap: values.len}
	for j in values { out << j.clone() }
	return out
}

pub fn language_server_runtimes_dir(data_dir &string) string {
	return path_join(data_dir, 'language-server-runtimes'.to_owned())
}

fn runtime_candidates(installed &[]Jdk, data_dir &string) []Jdk {
	mut jdks := clone_jdks(installed)
	for home in jdk_homes(language_server_runtimes_dir(data_dir)) {
		if jdk := jdk_at(home) { jdks << jdk }
	}
	return jdks
}

pub fn cap_java_home(mut cfg sdkapply.LanguageServerConfig, jdks &[]Jdk) {
	maximum := cfg.max_java or { return }
	mut current := os.getenv('JAVA_HOME')
	if 'JAVA_HOME' in cfg.env { current = cfg.env['JAVA_HOME'].clone() }
	if home := jdk_at(current) {
		if home.major <= maximum { return }
	}
	mut best := -1
	for i, j in jdks {
		if j.major <= maximum && (best < 0 || j.major >= jdks[best].major) { best = i }
	}
	if best >= 0 { cfg.env['JAVA_HOME'] = lossy_utf8(jdks[best].home) }
}
