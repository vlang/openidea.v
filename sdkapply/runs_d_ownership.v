module sdkapply

import os

pub fn is_python_command(command string) bool {
	mut name := base_name(command.replace('\\', '/'))
	if name.ends_with('.exe') { name = name[..name.len - 4].clone() }
	if name in ['python', 'python3'] { return true }
	if !name.starts_with('python3.') { return false }
	return name['python3.'.len..].bytes().all(it >= `0` && it <= `9`)
}

fn maven_option_flag(arg string) ?string {
	for pair in [['-s', '--settings'], ['-t', '--toolchains'], ['-T', '--threads'],
		['-P', '--activate-profiles']] {
		if arg.starts_with(pair[0]) || arg == pair[1] || arg.starts_with(pair[1] + '=') {
			return pair[0].clone()
		}
	}
	if arg in ['-U', '--update-snapshots'] { return '-U' }
	if arg.starts_with('-Dmaven.repo.local=') { return '-Dmaven.repo.local' }
	return none
}

fn maven_option_len(args &[]string) ?int {
	if args.len == 0 { return none }
	_ := maven_option_flag(args[0]) or { return none }
	if args[0] in ['-s', '--settings', '-t', '--toolchains', '-T', '--threads', '-P',
		'--activate-profiles'] {
		return int_min(2, args.len)
	}
	return 1
}

// Each group owns a copy: callers can retain it after their input is dropped.
fn maven_option_groups(options &[]string) [][]string {
	mut groups := [][]string{}
	mut i := 0
	for i < options.len {
		n := maven_option_len(options[i..]) or { 1 }
		groups << options[i..i + n].clone()
		i += n
	}
	return groups
}

fn sets_maven_option(args &[]string, group &[]string) bool {
	if group.len == 0 { return true }
	flag := maven_option_flag(group[0]) or { return true }
	for i in 0 .. args.len {
		if selected := maven_option_flag(args[i]) {
			if selected == flag { return true }
		}
		if flag == '-Dmaven.repo.local' && args[i] == '-D' && i + 1 < args.len && args[i + 1].starts_with('maven.repo.local=') {
			return true
		}
	}
	return false
}

fn group_at(args &[]string, group &[]string) ?int {
	if group.len > args.len { return none }
	for i in 0 .. args.len - group.len + 1 {
		if args[i..i + group.len] == *group { return i }
	}
	return none
}

fn add_maven_options(mut args []string, options &[]string, additive_profiles bool) {
	mut missing := []string{}
	for group in maven_option_groups(options) {
		mut present := false
		if additive_profiles && group.len > 0 && group[0] == '-P' {
			present = group_at(args, group) != none
		} else {
			present = sets_maven_option(args, group)
		}
		if !present { missing << group.clone() }
	}
	missing << args.clone()
	args = missing.clone()
}

fn program_name(command string) string {
	mut name := base_name(command.replace('\\', '/'))
	for suffix in ['.exe', '.cmd', '.bat'] {
		if name.to_lower().ends_with(suffix) {
			name = name[..name.len - suffix.len].clone()
			break
		}
	}
	return name
}

pub fn run_target(config &RunConfig, settings &Settings) ?string {
	name := program_name(config.command)
	mut target := ''.to_owned()
	if name in ['php', 'composer', 'phpunit', 'pest'] || config.kind in ['php', 'composer', 'phpunit'] {
		target = settings.text('languages.php.runTarget')
	} else if name in ['node', 'npm', 'npx', 'pnpm', 'yarn', 'bun'] || config.kind in [
		'node',
		'npm',
		'vitest',
		'jest',
		'mocha',
	] {
		target = settings.text('languages.node.runTarget')
	} else {
		python := python_target(settings)
		if python != '' && is_python_config(config, name) { return python }
		return non_empty(settings.text('run.defaultTarget'))
	}
	if target == 'local' { return ''.to_owned() }
	if target == '' { return non_empty(settings.text('run.defaultTarget')) }
	return target
}

fn is_python_kind(kind string) bool {
	return kind in ['python', 'pytest', 'unittest', 'doctest', 'django-test', 'flask', 'fastapi',
		'celery']
}

fn is_python_config(config &RunConfig, program string) bool {
	return is_python_kind(config.kind) || is_python_command(program)
}

fn java_home_is_derived(c &RunConfig) bool {
	return generated_maven_goal(c) || (c.id.starts_with('gradle:task:') && c.extras.params.len == 0)
}

fn apply_java_home(mut c RunConfig, env &map[string]string, derived bool) {
	if 'JAVA_HOME' in env {
		if derived || 'JAVA_HOME' !in c.env { c.env['JAVA_HOME'] = env['JAVA_HOME'].clone() }
	} else if derived {
		c.env.delete('JAVA_HOME')
	}
}

fn inherit_env(mut c RunConfig, env &map[string]string) {
	for key, value in env { if key !in c.env { c.env[key.clone()] = value.clone() } }
}

pub fn apply_maven_env(mut c RunConfig, root string, s &Settings) {
	env := maven_build_env(root, s, none)
	apply_java_home(mut c, env, java_home_is_derived(&c))
	inherit_env(mut c, env)
}

pub fn apply_to_run_configs(mut configs []RunConfig, root string, s &Settings) {
	apply_to_run_configs_in(mut configs, root, none, s)
}

pub fn apply_to_run_configs_in(mut configs []RunConfig, root string, fallback ?string, s &Settings) {
	mut inherited := []string{}
	if path := fallback {
		if path != root { inherited << path.clone() }
	}
	mut explicit := []string{}
	if path := setting_path(root, s.text('languages.python.interpreter')) {
		if os.is_file(path) { explicit << path }
	}
	mut inherited_python := []string{}
	if explicit.len == 0 && inherited.len > 0 {
		if path := setting_path(inherited[0].clone(), s.text('languages.python.interpreter')) {
			if os.is_file(path) { inherited_python << path }
		}
	}
	mut cache := map[string]OptionalPath{}
	for i in 0 .. configs.len {
		mut config := configs[i].clone()
		apply_run_config(mut config, root, inherited, explicit, inherited_python, s, mut cache)
		configs[i] = config
	}
}

fn cached_toolchain(tool string, owner string, root string, inherited &[]string, s &Settings, mut cache map[string]OptionalPath) ?string {
	key := '${tool.len}:${tool}${owner}'
	if key in cache { return clone_optional_string(cache[key].value) }
	near := if is_within(owner, root) { owner.clone() } else { root.clone() }
	mut result := []string{}
	match tool {
		'python' {
			if path := python_interpreter_near(root, near, s) {
				result << path
			} else if inherited.len > 0 {
				if path := python_interpreter_near(inherited[0], inherited[0], s) { result << path }
			}
		}
		'node' {
			if s.text('languages.node.interpreter').trim_space() == '' {
				if path := node_dir(near, s) { result << path }
			}
			if result.len == 0 {
				if path := node_dir(root, s) { result << path }
			}
		}
		'go' {
			if s.text('languages.go.goroot').trim_space() == '' {
				if path := goroot(near, s) { result << path }
			}
			if result.len == 0 {
				if path := goroot(root, s) { result << path }
			}
		}
		else {
			if path := setting_path(root, s.text('languages.ruby.interpreter')) {
				result << path
			} else if path := ruby_interpreter(near, s) {
				result << path
			}
		}
	}
	if result.len > 0 {
		cache[key] = OptionalPath{ value: result[0].clone() }
		return result[0].clone()
	}
	cache[key] = OptionalPath{}
	return none
}

fn config_owner(root string, c &RunConfig) string {
	// The imported scope module accepts module ownership explicitly; cwd is the
	// native fallback for detached callers with no detected ownership metadata.
	if owner := c.extras.params['owner'] { return join(root, owner) }
	if cwd := c.cwd { return join(root, cwd) }
	return root.clone()
}

fn config_cwd(root string, c &RunConfig) string {
	if cwd := c.cwd { return join(root, cwd) }
	return root.clone()
}

fn apply_run_config(mut c RunConfig, root string, inherited &[]string, explicit_python &[]string, inherited_python &[]string, s &Settings, mut cache map[string]OptionalPath) {
	pm := s.text('languages.node.packageManager').trim_space()
	if pm != '' && c.kind == 'npm' && c.detected && c.command in ['npm', 'pnpm', 'yarn', 'bun'] {
		c.command = pm.clone()
	}
	if c.extras.target == none { c.extras.target = run_target(&c, s) }
	if target := clone_optional_string(c.extras.target) {
		if target.starts_with('plugin-target:') { return }
	}
	owner := config_owner(root, &c)
	resolve_run_command(mut c, root, s)
	mut path_dirs := []string{}
	if is_python_kind(c.kind) {
		own := !c.detected && (c.command.contains('/') || c.command.contains('\\')) && is_python_command(c.command)
		mut python := []string{}
		if own {
			python << os.norm_path(join(config_cwd(root, &c), c.command))
		} else if path := cached_toolchain('python', owner, root, inherited, s, mut cache) {
			python << path
		}
		mut selected := []string{}
		if explicit_python.len > 0 {
			selected << explicit_python[0].clone()
		} else if inherited_python.len > 0 {
			selected << inherited_python[0].clone()
		} else if python.len > 0 {
			selected << python[0].clone()
		}
		if !own && selected.len > 0 {
			runner := c.command in py_runners
			runner_options := runner && c.args.len > 1 && c.args[0] == 'run' && c.args[1].starts_with('-')
			if c.kind != 'pytest' && !runner_options && (runner || is_python_command(c.command)) {
				if runner && c.args.len > 0 && c.args[0] == 'run' {
					skip := if c.args.len > 1 && is_python_command(c.args[1]) { 2 } else { 1 }
					c.args = c.args[int_min(skip, c.args.len)..].clone()
				}
				c.command = selected[0].clone()
			} else if c.kind == 'pytest' && c.detected {
				skip := if c.args.len >= 2 && c.args[0] in ['run', '-m'] && c.args[1] == 'pytest' {
					2
				} else {
					0
				}
				mut args := ['-m', 'pytest']
				args << c.args[skip..].clone()
				c.command = selected[0].clone()
				c.args = args
			}
		}
		if python.len > 0 && 'VIRTUAL_ENV' !in c.env {
			if venv := venv_of(python[0]) {
				c.env['VIRTUAL_ENV'] = venv.clone()
				path_dirs << join(venv, bin_dir())
			}
		}
	} else {
		match c.kind {
			'npm', 'node', 'deno', 'bun' {
				mut dirs := []string{}
				if raw := c.extras.params['nodeInterpreter'] {
					if own := setting_path(root, raw) { dirs << parent_dir(own) }
				}
				if dirs.len == 0 {
					if dir := cached_toolchain('node', owner, root, inherited, s, mut cache) {
						dirs << dir
					}
				}
				path_dirs << dirs
			}
			'php', 'phpunit', 'composer' {
				if php := setting_path(root, s.text('languages.php.interpreter')) {
					if c.kind == 'php' && c.detected && c.command == 'php' {
						c.command = php.clone()
					}
					path_dirs << parent_dir(php)
				}
			}
			'cargo' {
				if rust := rust_bin(root, s) {
					command := join(rust.bin, exe('cargo'))
					if c.command == 'cargo' && os.is_file(command) { c.command = command }
					path_dirs << rust.bin.clone()
					if toolchain := rust.toolchain {
						if 'RUSTUP_TOOLCHAIN' !in c.env {
							c.env['RUSTUP_TOOLCHAIN'] = toolchain.clone()
						}
					}
				}
			}
			'go' {
				inherit_env(mut c, s.services.go_modules(root, s))
				if home := cached_toolchain('go', owner, root, inherited, s, mut cache) {
					bin := join(home, 'bin')
					command := join(bin, exe('go'))
					if c.command == 'go' && os.is_file(command) { c.command = command }
					if 'GOROOT' !in c.env { c.env['GOROOT'] = home.clone() }
					path_dirs << bin
				}
				if path := setting_path(root, s.text('languages.go.gopath')) {
					if 'GOPATH' !in c.env { c.env['GOPATH'] = path }
				}
			}
			'gradle' {
				build_dir := config_cwd(root, &c)
				if c.command in ['gradle', 'gradle.bat'] {
					c.command = resolve_gradle_command(root, build_dir.clone(), s, false)
				}
				env := gradle_build_env(root, build_dir, c.command, s, none)
				apply_java_home(mut c, env, java_home_is_derived(&c))
				inherit_env(mut c, env)
			}
			'ruby', 'rake', 'rspec' {
				if ruby := cached_toolchain('ruby', owner, root, inherited, s, mut cache) {
					bin := parent_dir(ruby)
					name := base_name(c.command)
					if name in ['ruby', 'bundle', 'rake', 'rspec', 'gem', 'irb'] && !c.command.contains('/') && !c.command.contains('\\') {
						command := join(bin.clone(), exe(name))
						if os.is_file(command) { c.command = command }
					}
					path_dirs << bin
				}
			}
			'jar-application' {
				if c.command == 'java' {
					if jdk := project_jdk(root, s) {
						java := join(jdk.home, 'bin/' + exe('java'))
						if os.is_file(java) { c.command = java }
					}
				}
			}
			'tomcat' {
				if 'JAVA_HOME' !in c.env {
					if jdk := project_jdk(root, s) { c.env['JAVA_HOME'] = jdk.home.clone() }
				}
			}
			'junit' {
				name := base_name(c.command).to_lower()
				if name.starts_with('mvn') {
					apply_maven_env(mut c, root, s)
				} else if name.starts_with('gradle') {
					env := gradle_build_env(root, config_cwd(root, &c), c.command, s, none)
					apply_java_home(mut c, env, java_home_is_derived(&c))
					inherit_env(mut c, env)
				}
			}
			'maven' {
				apply_maven_env(mut c, root, s)
				if mvn := maven_command(root, s) {
					if c.detected || generated_maven_goal(&c) || c.command in ['mvn', 'mvn.cmd',
						'mvn.bat'] {
						c.command = mvn
					}
				}
				mut additive := generated_maven_goal(&c) && c.id.contains('.xml:')
				if additive {
					for arg in c.id.all_after('.xml:').fields() {
						if flag := maven_option_flag(arg) {
							if flag == '-P' {
								additive = false
								break
							}
						}
					}
				}
				options := maven_options(root, s)
				add_maven_options(mut c.args, options, additive)
			}
			else {}
		}
	}
	if path_dirs.len > 0 && 'PATH' !in c.env { c.env['PATH'] = path_with(path_dirs) }
}

pub fn prepare_maven_run(mut config RunConfig, root string, s &Settings) {
	mut detected := config.detected
	if generated_maven_goal(&config) {
		if prefix := maven_goal_prefix(&config) { config.args = config.args[prefix..].clone() }
		name := base_name(config.command.replace('\\', '/')).to_lower()
		if name !in ['mvnw', 'mvnw.cmd', 'mvnw.bat'] {
			config.command = 'mvn'
			if maven_command(root, s) == none {
				for dir in ancestors(config_cwd(root, &config)) {
					if !is_within(dir.clone(), root) { break }
					wrapper := join(dir, command_script('mvnw'))
					if os.is_file(wrapper) {
						config.command = wrapper
						break
					}
				}
			}
		}
	} else if config.detected || config.id.starts_with('context:') {
		saved := s.services.user_run_configs(root)
		mut id := config.id.clone()
		if id.starts_with('context:target:context:') {
			id = id['context:target:context:'.len..].clone()
		} else if id.starts_with('context:') {
			id = id['context:'.len..].clone()
		}
		if id.starts_with('workspace:') && id['workspace:'.len..].contains(':') {
			id = id['workspace:'.len..].all_after(':')
		}
		mut sources := s.services.detected_run_configs(root)
		for i in 0 .. saved.len { sources << saved[i].clone() }
		mut found := -1
		for i in 0 .. sources.len {
			if sources[i].kind == 'maven' && (id == sources[i].id || id.starts_with(sources[i].id + ':')) && (found < 0 || sources[i].id.len > sources[found].id.len) {
				found = i
			}
		}
		if found >= 0 {
			for i in 0 .. saved.len {
				if saved[i].id == sources[found].id {
					found = -1
					break
				}
			}
		}
		if found >= 0 && config.extras.params.len == 0 {
			for prefix in maven_settings_prefixes(config.args) {
				if prefix + sources[found].args.len <= config.args.len && config.args[prefix..prefix + sources[found].args.len] == sources[found].args {
					config.args = config.args[prefix..].clone()
					break
				}
			}
			config.command = sources[found].command.clone()
		} else {
			detected = false
		}
	}
	original := config.detected
	config.detected = detected
	mut one := [config.clone()]
	apply_to_run_configs(mut one, root, s)
	config = one[0].clone()
	config.detected = original
}

pub fn without_derived(config &RunConfig, root string, s &Settings) RunConfig {
	return without_derived_in(config, root, none, s)
}

fn reapplied(config &RunConfig, root string, fallback ?string, s &Settings) RunConfig {
	mut configs := [config.clone()]
	apply_to_run_configs_in(mut configs, root, fallback, s)
	return configs[0].clone()
}

pub fn without_derived_in(config &RunConfig, root string, fallback ?string, s &Settings) RunConfig {
	mut out := config.clone()
	if out.extras.target == run_target(&out, s) { out.extras.target = none }
	for {
		mut remove := []string{}
		for key, value in out.env {
			if key == 'JAVA_HOME' && java_home_is_derived(&out) {
				remove << key.clone()
				break
			}
			mut probe := out.clone()
			probe.env.delete(key.clone())
			mut plain := probe.clone()
			plain.extras.params = map[string]string{}
			with_settings := reapplied(&probe, root, clone_optional_string(fallback), s)
			plain_settings := reapplied(&plain, root, clone_optional_string(fallback), s)
			if (key in with_settings.env && with_settings.env[key] == value) || (key in plain_settings.env && plain_settings.env[key] == value) {
				remove << key.clone()
				break
			}
		}
		if remove.len == 0 { break }
		out.env.delete(remove[0])
	}
	if out.kind == 'maven' {
		options := maven_options(root, s)
		mut probe := out.clone()
		mut prefix := -1
		if generated_maven_goal(&out) {
			if value := maven_goal_prefix(&out) { prefix = value }
		}
		for group in maven_option_groups(options) {
			if at := group_at(probe.args, group) {
				if prefix >= 0 && at + group.len > prefix { continue }
				mut args := probe.args[..at].clone()
				args << probe.args[at + group.len..].clone()
				probe.args = args
				if prefix >= 0 { prefix -= group.len }
			}
		}
		applied := reapplied(&probe, root, clone_optional_string(fallback), s)
		if applied.args == out.args { out.args = probe.args.clone() }
	}
	if os.is_abs_path(config.command) {
		name := base_name(config.command)
		mut candidates := []string{}
		if name.len >= 4 && (name.to_lower().ends_with('.exe') || name.to_lower().ends_with('.bat')) {
			candidates << name[..name.len - 4].clone()
		}
		candidates << name.clone()
		for candidate in candidates {
			mut probe := out.clone()
			probe.command = candidate.clone()
			applied := reapplied(&probe, root, clone_optional_string(fallback), s)
			if applied.command == config.command {
				out.command = candidate.clone()
				break
			}
		}
	}
	return out
}
