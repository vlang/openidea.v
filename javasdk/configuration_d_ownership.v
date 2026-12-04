module javasdk

import sdkapply
import x.json2
import math
import strconv

pub fn (j &Java) runtimes(jdks &[]Jdk) []json2.Any {
	mut by_major := map[u32]int{}
	mut majors := []u32{}
	for i, candidate in jdks {
		if !j.project_jdk_is_usable(candidate) || candidate.major in by_major { continue }
		by_major[candidate.major] = i
		majors << candidate.major
	}
	majors.sort()
	mut result := []json2.Any{}
	for major in majors {
		if major < 8 { continue }
		mut value := map[string]json2.Any{}
		put_json(mut value, 'name', json2.Any(runtime_name(major)))
		put_json(mut value, 'path', json2.Any(lossy_utf8(jdks[by_major[major]].home)))
		result << json2.Any(value)
	}
	return result
}

fn runtime_name(major u32) string {
	return if major == 8 { 'JavaSE-1.8' } else { 'JavaSE-${major}' }
}

pub fn set_jvm_property(mut args []string, arg &string) {
	key := arg.all_before('=')
	for i, value in args {
		if value.starts_with('--jvm-arg=') {
			if value[10..].all_before('=') == key { return }
		} else if i > 0 && args[i - 1] == '--jvm-arg' && value.all_before('=') == key {
			return
		}
	}
	args << '--jvm-arg=${*arg}'
}

pub fn add_jdtls_proxy_args(mut args []string, proxy_jvm_args &[]string) {
	for arg in proxy_jvm_args { set_jvm_property(mut args, arg) }
}

// Optional JDKs are owned input snapshots; the enclosing settings model retains
// its own clones. All returned config strings/trees own their storage.
pub fn (j &Java) configure_jdtls(mut cfg sdkapply.LanguageServerConfig, server_root &string, data_dir &string, jdks &[]Jdk, project_jdk ?Jdk, server_jdk ?Jdk, min_java u32, bundles &[]string, lombok ?string) {
	if cfg.name != 'jdtls' { return }
	mut selected_project := []Jdk{}
	if project := project_jdk { selected_project << project }
	mut selected_server := []Jdk{}
	if server := server_jdk { selected_server << server }
	mut supplied_lombok := []string{}
	if supplied := lombok { supplied_lombok << supplied }
	own_agent := lombok_agent_in_args(&cfg.args)
	mut agent := []string{}
	mut has_own_agent := false
	if own := own_agent {
		has_own_agent = true
		agent << own
	} else if supplied_lombok.len > 0 {
		agent << supplied_lombok[0].clone()
	}
	generated_workspace := '-data' !in cfg.args
	if generated_workspace {
		mut key := path_key(server_root)
		if agent.len > 0 { key += '-' + path_key(agent[0]) }
		for pair in [['java.project.sourcePaths', '-sources-'], ['java.project.outputPath', '-out-'],
			['java.project.referencedLibraries', '-libs-']] {
			if item := sdkapply.j_path(cfg.settings, pair[0].clone()) {
				key += pair[1] + text_key(serde_json(item))
			}
		}
		dir := path_join(path_join(path_join(data_dir, 'lsp'.to_owned()), 'jdtls'.to_owned()), key)
		cfg.args << '-data'
		cfg.args << lossy_utf8(dir)
	}
	mut has_metadata := false
	for arg in cfg.args {
		if arg.contains(metadata_property) {
			has_metadata = true
			break
		}
	}
	if !has_metadata { cfg.args << '--jvm-arg=-D${metadata_property}=false' }
	if !has_own_agent && supplied_lombok.len > 0 {
		cfg.args << '--jvm-arg=-javaagent:${lossy_utf8(supplied_lombok[0])}'
	}
	add_default_vm_args(mut cfg.args)
	proxy := j.cell.get().services.proxy_jvm_args()
	add_jdtls_proxy_args(mut cfg.args, proxy)
	set_jvm_property(mut cfg.args, zip64_leniency)
	managed_raw := language_server_runtimes_dir(data_dir)
	managed := canonical_path(managed_raw) or { managed_raw.clone() }
	mut candidates := []Jdk{}
	if selected_project.len > 0 { candidates << selected_project[0].clone() }
	candidates << clone_jdks(jdks)
	mut project_jdks := []Jdk{}
	mut excluded := []string{}
	for candidate in candidates {
		mut explicit := false
		if selected_project.len > 0 { explicit = candidate == selected_project[0] }
		if starts_path(candidate.home, managed) && !explicit { continue }
		if j.project_jdk_is_usable(candidate) {
			project_jdks << candidate.clone()
		} else {
			excluded << candidate.home.clone()
		}
	}
	mut effective_project := []Jdk{}
	if selected_project.len > 0 {
		for candidate in project_jdks {
			if candidate == selected_project[0] {
				effective_project << candidate.clone()
				break
			}
		}
	}
	mut all := []Jdk{}
	if effective_project.len > 0 { all << effective_project[0].clone() }
	for candidate in jdks { if candidate !in all { all << candidate.clone() } }
	if selected_server.len > 0 && selected_server[0] !in all { all << selected_server[0].clone() }
	if cfg.launch_error == none {
		mut env_jdk := ?Jdk(none)
		if 'JAVA_HOME' in cfg.env { env_jdk = jdk_at(cfg.env['JAVA_HOME']) }
		if !('JAVA_HOME' in cfg.env && env_jdk == none) {
			mut chosen := ?Jdk(none)
			if selected_server.len > 0 {
				if why := j.server_jdk_error(selected_server[0], min_java) {
					cfg.launch_error = why
				} else {
					chosen = selected_server[0].clone()
				}
			} else {
				if existing := env_jdk {
					if j.server_jdk_error(existing, min_java) == none { chosen = existing.clone() }
				}
				if chosen == none { chosen = j.jdtls_runtime(all, min_java) }
				if chosen == none { cfg.launch_error = missing_runtime_message(all, min_java) }
			}
			if runtime := chosen { cfg.env['JAVA_HOME'] = lossy_utf8(runtime.home) }
		}
	}
	mut runtime_values := j.runtimes(project_jdks)
	mut project_default := ?Jdk(none)
	if effective_project.len > 0 {
		project_default = effective_project[0].clone()
	} else {
		project_default = pick_jdk(project_jdks, project_java_version(server_root))
	}
	if project := project_default {
		name := runtime_name(project.major)
		for i in 0 .. runtime_values.len {
			if field := sdkapply.j_get(runtime_values[i], 'name') {
				if field is string && field == name {
					sdkapply.j_set_path(mut runtime_values[i], 'path', json2.Any(lossy_utf8(project.home)))
					sdkapply.j_set_path(mut runtime_values[i], 'default', json2.Any(true))
				}
			}
		}
	}
	if generated_workspace && excluded.len > 0 {
		excluded.sort()
		mut unique := []string{}
		for path in excluded { if path !in unique { unique << path.clone() } }
		mut lossy := []string{}
		for path in unique { lossy << lossy_utf8(path) }
		key := text_key(serde_json(json_strings(lossy)))
		for i, arg in cfg.args {
			if arg == '-data' {
				cfg.args[i + 1] += '-runtimes-' + key
				break
			}
		}
	}
	if runtime_values.len > 0 {
		mut layer := json2.Any(map[string]json2.Any{})
		sdkapply.j_set_path(mut layer, 'settings.java.configuration.runtimes', json2.Any(runtime_values))
		sdkapply.merge_init_options(mut cfg, layer)
	}
	if bundles.len > 0 {
		mut paths := []string{}
		for path in bundles { paths << lossy_utf8(path) }
		mut layer := json2.Any(map[string]json2.Any{})
		sdkapply.j_set_path(mut layer, 'bundles', json_strings(paths))
		sdkapply.merge_init_options(mut cfg, layer)
	}
}

fn put_json(mut target map[string]json2.Any, key string, value json2.Any) { target[key] = value }

fn json_strings(values &[]string) json2.Any {
	mut result := []json2.Any{}
	for value in values { result << json2.Any(value.clone()) }
	return json2.Any(result)
}

// serde_json defaults to BTreeMap key order. This matters for hashed workspace
// keys; native JSON2 preserves insertion order and would give different keys.
fn serde_json(value &json2.Any) string {
	return match value {
		map[string]json2.Any {
			mut keys := value.keys()
			keys.sort()
			mut fields := []string{}
			for key in keys {
				fields << json2.encode(key.clone()) + ':' + serde_json(value[key])
			}
			'{' + fields.join(',') + '}'
		}
		[]json2.Any {
			mut elements := []string{}
			for item in value { elements << serde_json(item) }
			'[' + elements.join(',') + ']'
		}
		f64 { serde_float(value) }
		f32 { serde_float(f64(value)) }
		else { json2.encode(sdkapply.j_clone(value)) }
	}
}

// serde_json 1.0.154 uses zmij 1.0.23: shortest-roundtrip digits,
// fixed exponents -5 through 15, .0 on fixed integers and explicit exponent sign.
fn serde_float(value f64) string {
	if math.is_nan(value) || math.is_inf(value, 0) { return 'null' }
	if value == 0 { return value.str() }
	shortest := strconv.ftoa_64(value)
	parts := shortest.split('e')
	if parts.len != 2 { return shortest.clone() }
	exponent := parts[1].int()
	negative := parts[0].starts_with('-')
	sign := if negative { '-' } else { '' }
	digits := parts[0].trim_left('-').replace('.', '').trim_right('0')
	mantissa := if digits.len == 1 { digits.clone() } else { digits[..1] + '.' + digits[1..] }
	if exponent < -5 || exponent > 15 {
		return sign + mantissa + 'e' + if exponent >= 0 {
			'+' + exponent.str()
		} else {
			exponent.str()
		}
	}
	point := exponent + 1
	if point <= 0 { return sign + '0.' + '0'.repeat(-point) + digits }
	if point >= digits.len { return sign + digits + '0'.repeat(point - digits.len) + '.0' }
	return sign + digits[..point] + '.' + digits[point..]
}

// Small imported helpers from ide-sdk/jdtls.rs and lombok.rs are translated
// here without claiming those complete sibling files as completed ports.
const default_vm_args = ['-XX:+UseG1GC', '-XX:G1PeriodicGCInterval=60000', '-XX:MinHeapFreeRatio=10',
	'-XX:MaxHeapFreeRatio=30', '-Dsun.zip.disableMemoryMapping=true', '-Xmx2G', '-Xms100m',
	'-Xlog:disable', '-DDetectVMInstallationsJob.disabled=true', '-Daether.dependencyCollector.impl=bf']

fn lombok_agent_in_args(args &[]string) ?string {
	for arg in args {
		if at := arg.index('-javaagent:') {
			jar := arg[at + 11..]
			if jar.to_lower_ascii().contains('lombok') { return jar.clone() }
		}
	}
	return none
}

fn vm_option_key(arg &string) ?string {
	if arg.starts_with('-XX:') { return vm_extended_key(arg) }
	if arg.starts_with('-D') { return 'D:' + arg[2..].all_before('=') }
	for prefix in ['-Xlog', '-Xmx', '-Xms'] {
		if arg.starts_with(prefix) { return prefix[1..].clone() }
	}
	return none
}

fn vm_extended_key(arg &string) string {
	name := arg[4..].trim_left('+-').all_before('=')
	if name in ['MaxHeapSize', 'MaxRAM', 'MaxRAMPercentage', 'MaxRAMFraction'] { return 'Xmx' }
	if name in ['MinHeapFreeRatio', 'MaxHeapFreeRatio'] { return 'XX:HeapFreeRatio' }
	if name in ['InitialHeapSize', 'InitialRAMPercentage', 'InitialRAMFraction'] { return 'Xms' }
	if name.starts_with('Use') && name.ends_with('GC') && name.len > 5 { return 'collector' }
	return 'XX:' + name
}

fn add_default_vm_args(mut args []string) {
	mut keys := []string{}
	mut i := 0
	for i < args.len {
		arg := args[i]
		mut vm := ?string(none)
		if arg.starts_with('--jvm-arg=') {
			vm = arg[10..].clone()
		} else if arg == '--jvm-arg' {
			i++
			if i < args.len { vm = args[i].clone() }
		} else if arg in ['--java-executable', '-data'] {
			i++
		}
		if item := vm {
			if key := vm_option_key(item) { keys << key }
		}
		i++
	}
	mut result := []string{}
	for arg in default_vm_args {
		key := vm_option_key(arg) or { panic('unkeyed built-in JVM argument') }
		if key in keys || ('collector' in keys && key in ['collector', 'XX:G1PeriodicGCInterval',
			'XX:HeapFreeRatio']) {
			continue
		}
		result << '--jvm-arg=${arg}'
	}
	result << args.clone()
	args = result.clone()
}
