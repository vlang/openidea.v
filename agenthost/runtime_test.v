module agenthost

import agentmanager
import agentmemory
import coresettings
import os
import rand
import time
import sync.arc
import workspacesettings
import x.json2

struct FixtureState {
mut:
	secrets          map[string]string
	events           []HostEvent
	windows          []string
	requests         []HttpRequest
	replies          []HttpResponse
	member_roots     map[string][]string
	registry_fail    bool
	secret_fail      bool
	kept             Kept
	approved         map[string]bool
	edits            []McpEditKind
	remote           []RemoteSkillRequest
	timeout          u64
	contexts_dropped int
	output_rates     []string
	terminal_options []TerminalOptions
	terminal_groups  []string
	terminal_windows []string
}

struct FixtureCell implements Drop {
mut:
	state chan FixtureState
}

fn (mut c FixtureCell) drop() {
	value := <-c.state
	drop_owned(value)
	c.state.close()
}

struct Fixture implements IClone, Drop {
mut:
	cell arc.Arc[FixtureCell]
}

fn new_fixture() Fixture {
	state := chan FixtureState{cap: 1}
	state <- FixtureState{}
	return Fixture{ cell: arc.new(FixtureCell{ state: state }) }
}

fn (f &Fixture) clone() Fixture { return Fixture{ cell: f.cell.clone() } }

fn (mut f Fixture) drop() { f.cell.drop() }

struct FixtureImports implements Drop {
	UnconnectedImports
mut:
	fixture Fixture
}

fn (mut f FixtureImports) drop() {
	mut state := <-f.fixture.cell.get().state
	state.contexts_dropped++
	f.fixture.cell.get().state <- state
	f.fixture.drop()
}

fn (f &FixtureImports) workspace(root &string) ![]string {
	s := <-f.fixture.cell.get().state
	members := s.member_roots[*root].clone()
	f.fixture.cell.get().state <- s
	return members
}

fn (f &FixtureImports) secret_get(key &string) ?string {
	s := <-f.fixture.cell.get().state
	mut result := []string{}
	if *key in s.secrets { result << s.secrets[*key].clone() }
	f.fixture.cell.get().state <- s
	if result.len > 0 { return result[0].clone() }
	return none
}

fn (f &FixtureImports) secret_set(key &string, value &string) !Kept {
	mut s := <-f.fixture.cell.get().state
	if s.secret_fail {
		f.fixture.cell.get().state <- s
		return error('secret write rejected'.to_owned())
	}
	s.secrets[key.clone()] = value.clone()
	kept := s.kept
	f.fixture.cell.get().state <- s
	return kept
}

fn (f &FixtureImports) secret_delete(key &string) {
	mut s := <-f.fixture.cell.get().state
	s.secrets.delete(*key)
	f.fixture.cell.get().state <- s
}

fn (f &FixtureImports) secret_keys(prefix &string) []string {
	s := <-f.fixture.cell.get().state
	mut keys := []string{}
	for key in s.secrets.keys() { if key.starts_with(*prefix) { keys << key.clone() } }
	f.fixture.cell.get().state <- s
	return keys
}

fn approval_key(root &string, name &string, server &coresettings.AgentMcpServer) string {
	payload := coresettings.encode_agent_mcp_server(server)
	return '${*root}\n${*name}\n' + coresettings.j_encode(&payload)
}

fn (f &FixtureImports) approved(root &string, name &string, server &coresettings.AgentMcpServer) bool {
	key := approval_key(root, name, server)
	s := <-f.fixture.cell.get().state
	yes := s.approved[key]
	f.fixture.cell.get().state <- s
	return yes
}

fn (f &FixtureImports) approve(root &string, name &string, server &coresettings.AgentMcpServer) ! {
	key := approval_key(root, name, server)
	mut s := <-f.fixture.cell.get().state
	s.approved[key] = true
	f.fixture.cell.get().state <- s
}

fn (f &FixtureImports) emit(window &string, event &HostEvent) {
	mut s := <-f.fixture.cell.get().state
	s.events << event.clone()
	s.windows << window.clone()
	f.fixture.cell.get().state <- s
}

fn (f &FixtureImports) registry_list(paths &RegistryPaths, cancel &CancellationToken) !AgentRegistry {
	assert paths.agents_dir.ends_with('agents'.to_owned())
	assert !cancel.is_cancelled()
	s := <-f.fixture.cell.get().state
	fail := s.registry_fail
	f.fixture.cell.get().state <- s
	if fail { return error('registry unavailable'.to_owned()) }
	return AgentRegistry{ agents: [RegistryAgent{ id: 'fixture-agent' }, RegistryAgent{ id: 'idle' }] }
}

fn (f &FixtureImports) registry_install(paths &RegistryPaths, id &string, public_npm_fallback bool, cancel &CancellationToken, report &InstallReporter) ! {
	assert id.clone() in installing()
	assert paths.tools_dir.ends_with(os.join_path('agents'.to_owned(), 'tools'.to_owned()))
	report.emit(InstallEvent{ kind: .line, text: 'downloading' })
	report.emit(InstallEvent{ kind: .progress, message: 'extracting', fraction: f64(0.75) })
	s := <-f.fixture.cell.get().state
	fail := s.registry_fail
	f.fixture.cell.get().state <- s
	if fail { return error('install failed'.to_owned()) }
}

fn (f &FixtureImports) registry_remove(_ &RegistryPaths, _ &string) ! {}

fn (f &FixtureImports) remote_skill(request &RemoteSkillRequest, cancel &CancellationToken) !RemoteSkillReply {
	assert !cancel.is_cancelled()
	mut s := <-f.fixture.cell.get().state
	s.remote << request.clone()
	f.fixture.cell.get().state <- s
	if request.source == 'fail' { return error('remote failed'.to_owned()) }
	return RemoteSkillReply{ browse: RemoteSkillBrowseResult{ owner: 'owner', repo: 'repo' }, preview: RemoteSkillPreview{ tree_sha: request.input.tree_sha.clone() } }
}

fn (f &FixtureImports) mcp_edit(edit &McpEdit, root ?string, mut user McpServerMap, mut workspace McpServerMap) ![]string {
	mut s := <-f.fixture.cell.get().state
	s.edits << edit.kind
	f.fixture.cell.get().state <- s
	match edit.kind {
		.save {
			input := edit.input.clone()
			name := rust_trim(input.name.clone())
			mut cfg := coresettings.AgentMcpServer{ enabled: input.enabled, transport: coresettings.McpTransport(input.transport), args: input.args.clone(), agents: input.agents.clone() }
			if value := input_command_copy(&input) {
				cfg.command = coresettings.some_string(value)
			}
			if value := input_url_copy(&input) { cfg.url = coresettings.some_string(value) }
			for entry in input.env { cfg.env[entry.name.clone()] = entry.value.clone() }
			for entry in input.headers { cfg.headers[entry.name.clone()] = entry.value.clone() }
			if input.scope == .workspace {
				if root == none { return error('no root'.to_owned()) }
				workspace[name] = cfg
			} else {
				user[name] = cfg
			}
		}
		.set_enabled {
			parsed := parse_server_id(&edit.id) or { return error('bad id'.to_owned()) }
			if parsed.scope == .workspace {
				mut cfg := workspace[parsed.name].clone()
				cfg.enabled = edit.enabled
				workspace[parsed.name.clone()] = cfg
			} else {
				mut cfg := user[parsed.name].clone()
				cfg.enabled = edit.enabled
				user[parsed.name.clone()] = cfg
			}
		}
		.remove {
			parsed := parse_server_id(&edit.id) or { return error('bad id'.to_owned()) }
			if parsed.scope == .workspace {
				workspace.delete(parsed.name)
			} else {
				user.delete(parsed.name)
			}
		}
		.import_workspace {
			workspace['imported'] = coresettings.AgentMcpServer{ command: coresettings.some_string('fixture'.to_owned()) }
		}
		.save_json {
			workspace['json'] = coresettings.AgentMcpServer{ command: coresettings.some_string('fixture'.to_owned()) }
			return ['json']
		}
		.import_selected {
			workspace['selected'] = coresettings.AgentMcpServer{ command: coresettings.some_string('fixture'.to_owned()) }
		}
	}
	return []string{}
}

struct FixtureHttpClient implements Drop {
mut:
	fixture Fixture
}

fn (mut c FixtureHttpClient) drop() { c.fixture.drop() }

fn (c &FixtureHttpClient) post(request &HttpRequest) !HttpResponse {
	mut s := <-c.fixture.cell.get().state
	s.requests << request.clone()
	if s.replies.len == 0 {
		c.fixture.cell.get().state <- s
		return error('offline'.to_owned())
	}
	result := s.replies[0].clone()
	s.replies.delete(0)
	c.fixture.cell.get().state <- s
	return result
}

fn (f &FixtureImports) http_client(headers &map[string]string, timeout_ms u64) !HttpClient {
	assert headers['accept'].len > 0
	mut s := <-f.fixture.cell.get().state
	s.timeout = timeout_ms
	f.fixture.cell.get().state <- s
	return FixtureHttpClient{ fixture: f.fixture.clone() }
}

fn fixture_host(base &string, fixture &Fixture, trusted bool, light bool) Host {
	config := os.join_path(*base, 'config'.to_owned())
	root := os.join_path(*base, 'project'.to_owned())
	home := os.join_path(*base, 'home'.to_owned())
	data := os.join_path(*base, 'data'.to_owned())
	for dir in [config, root, home, data] { os.mkdir_all(dir) or { panic(err) } }
	services := new_services(FixtureImports{ fixture: fixture.clone() })
	host := new_host(HostConfig{ config_dir: config.clone(), local_data_dir: data.clone(), system_home: home.clone(), home_dir: home.clone(), temporary_dir: base.clone(), search_path: '/fixture/bin', package_version: 'fixture-version' }, workspacesettings.load(&config, none), services)
	manager := agentmanager.new_manager(agentmanager.AgentPaths{ project_root: root.clone(), store_dir: os.join_path(*base, 'tasks'.to_owned()), worktrees_dir: os.join_path(*base, 'worktrees'.to_owned()), models_file: os.join_path(*base, 'models.json'.to_owned()), home_dir: home })
	host.add_project(new_project(ProjectConfig{ root: root.clone(), window: 'window', trusted: trusted, light: light }, manager, workspacesettings.load(&config, root.clone())))
	return host
}

fn temp_path(label string) string {
	return os.join_path(os.vtmp_dir(), 'agenthost-'.to_owned() + label + '-' + rand.uuid_v4())
}

fn test_an_agent_installs_once_at_a_time() {
	mut first := begin_installing('test-agent'.to_owned()) or { panic(err) }
	assert 'test-agent' in installing()
	mut failed := false
	begin_installing('test-agent'.to_owned()) or {
		assert err.code() == 100 + int(ErrorKind.already_exists)
		failed = true
	}
	assert failed
	mut other := begin_installing('test-other-agent'.to_owned()) or { panic(err) }
	first.drop()
	assert 'test-agent' !in installing()
	mut again := begin_installing('test-agent'.to_owned()) or { panic(err) }
	again.drop()
	other.drop()
}

fn test_agent_roots_are_exact_window_or_workspace_members() {
	base := temp_path('roots'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	root := os.join_path(base, 'project'.to_owned())
	member := os.join_path(base, 'member'.to_owned())
	other := os.join_path(base, 'other'.to_owned())
	for dir in [member, other, os.join_path(member, 'child'.to_owned())] {
		os.mkdir_all(dir) or { panic(err) }
	}
	assert validate_project_root(&host, &root, none) or { panic(err) } == root
	assert validate_project_root(&host, &root, root.clone()) or { panic(err) } == canonical_path(&root) or { panic(err) }
	mut rejected := false
	validate_project_root(&host, &root, member.clone()) or { rejected = true }
	assert rejected
	mut s := <-fixture.cell.get().state
	s.member_roots[root.clone()] = [canonical_path(&member) or { panic(err) }]
	fixture.cell.get().state <- s
	assert validate_project_root(&host, &root, member.clone()) or { panic(err) } == canonical_path(&member) or { panic(err) }
	for path in [other, os.join_path(member, 'child'.to_owned()),
		os.join_path(member, '..'.to_owned(), 'other'.to_owned()), 'relative'] {
		mut denied := false
		validate_project_root(&host, &root, path.clone()) or { denied = true }
		assert denied
	}
	$if !windows {
		link := os.join_path(base, 'link'.to_owned())
		os.symlink(member, link) or { panic(err) }
		assert validate_project_root(&host, &root, link.clone()) or { panic(err) } == canonical_path(&member) or { panic(err) }
	}
	assert workspace_skill_roots(&host, &root) == [root, canonical_path(&member) or { panic(err) }]
}

fn test_sessions_get_the_users_servers_and_the_projects_turned_on_ones() {
	base := temp_path('session'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	root := os.join_path(base, 'project'.to_owned())
	config := os.join_path(base, 'config'.to_owned())
	os.mkdir_all(os.join_path(root, '.openidea'.to_owned())) or { panic(err) }
	os.write_file(os.join_path(config, 'settings.toml'.to_owned()), '[agents.mcpServers.shared]\ncommand = "user-cmd"\n'.to_owned()) or { panic(err) }
	os.write_file(os.join_path(root, '.openidea'.to_owned(), 'settings.toml'.to_owned()), '[agents.mcpServers.shared]\ncommand = "project-cmd"\n\n[agents.mcpServers.extra]\ncommand = "extra"\n'.to_owned()) or { panic(err) }
	mut settings := workspacesettings.load(&config, root.clone())
	defer { settings.drop() }
	services := &host.cell.get().services
	initial := session_mcp_servers(&settings, services, &root)
	mut enabled := []string{}
	for server in initial {
		if server.enabled {
			enabled << '${server.scope}:${server.name}:${server.command or { '' }}'
		}
	}
	assert enabled == ['user:shared:user-cmd']
	os.write_file(os.join_path(config, 'settings.toml'.to_owned()), '[agents.mcpServers.keyed]\ncommand = "k"\nenv = { TOKEN = "" }\n'.to_owned()) or { panic(err) }
	services.cell.get().value.secret_set('mcp/user/keyed/env/TOKEN'.to_owned(), 'saved-user'.to_owned()) or { panic(err) }
	settings.reload()
	keyed := session_mcp_servers(&settings, services, &root)
	assert keyed[0].name == 'keyed'
	assert keyed[0].env[0].value == 'saved-user'
	os.write_file(os.join_path(config, 'settings.toml'.to_owned()), '[agents.mcpServers.shared]\ncommand = "user-cmd"\n'.to_owned()) or { panic(err) }
	settings.reload()
	layer := settings.layer(.project)
	extra := layer.agents.mcp_servers['extra'].clone()
	services.cell.get().value.approve(&root, 'extra'.to_owned(), &extra) or { panic(err) }
	fresh := session_mcp_servers(&settings, services, &root)
	mut found := false
	for server in fresh {
		if server.scope == .workspace && server.name == 'extra' {
			assert server.enabled
			assert !server.unapproved
			found = true
		}
	}
	assert found
	mut reloaded := new_services(FixtureImports{ fixture: fixture.clone() })
	defer { reloaded.drop() }
	assert reloaded.cell.get().value.approved(&root, 'extra'.to_owned(), &extra)
	assert !reloaded.cell.get().value.approved(os.join_path(base, 'other'.to_owned()), 'extra'.to_owned(), &extra)
}

fn test_prepare_login_launch_env_marks_remote_sessions_for_device_code_auth() {
	mut desktop_agent_env := map[string]string{}
	prepare_login_launch_env(false, false, mut desktop_agent_env, &map[string]string{})
	assert desktop_agent_env.len == 0
	mut desktop_gh_env := map[string]string{}
	prepare_login_launch_env(false, true, mut desktop_gh_env, &map[string]string{})
	assert desktop_gh_env['GLAMOUR_STYLE'] == 'notty'
	assert 'REMOTE_CONTAINERS' !in desktop_gh_env
	assert 'GH_BROWSER' !in desktop_gh_env
	mut remote_agent_env := map[string]string{}
	prepare_login_launch_env(true, false, mut remote_agent_env, &map[string]string{})
	assert remote_agent_env['REMOTE_CONTAINERS'] == '1'
	assert 'GH_BROWSER' !in remote_agent_env
	assert 'GLAMOUR_STYLE' !in remote_agent_env
	mut remote_gh_env := map[string]string{}
	prepare_login_launch_env(true, true, mut remote_gh_env, &map[string]string{})
	assert remote_gh_env['REMOTE_CONTAINERS'] == '1'
	assert remote_gh_env['GH_BROWSER'] == 'true'
	assert remote_gh_env['GLAMOUR_STYLE'] == 'notty'
	mut ssh_env := map[string]string{}
	prepare_login_launch_env(true, true, mut ssh_env, &{
		'SSH_CONNECTION': 'x'
		'BROWSER':        'browser'
		'GLAMOUR_STYLE':  'dark'
	})
	assert ssh_env.len == 0
	mut explicit := map[string]string{
		'SSH_TTY':       'tty'
		'GH_BROWSER':    'browser'
		'GLAMOUR_STYLE': 'light'
	}
	prepare_login_launch_env(true, true, mut explicit, &map[string]string{})
	assert explicit.len == 3
	assert explicit['GLAMOUR_STYLE'] == 'light'
}

fn ignore_install(_ InstallEvent) ! {}

fn test_registry_failure_releases_guard_requests_and_completes_background_task() {
	base := temp_path('registry'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	mut guard := begin_installing('fixture-agent'.to_owned()) or { panic(err) }
	listed := agent_registry_list(&host, 11) or { panic(err) }
	assert listed.agents[0].installing
	assert !listed.agents[1].installing
	assert host.active_requests() == 0
	guard.drop()
	mut state := <-fixture.cell.get().state
	state.registry_fail = true
	fixture.cell.get().state <- state
	mut failed := false
	agent_registry_list(&host, 12) or {
		assert err.msg() == 'registry unavailable'
		failed = true
	}
	assert failed
	assert host.active_requests() == 0
	failed = false
	agent_registry_install(&host, 'fixture-agent'.to_owned(), 13, ignore_install) or {
		assert err.msg() == 'install failed'
		failed = true
	}
	assert failed
	assert host.active_requests() == 0
	assert 'fixture-agent' !in installing()
	observed := <-fixture.cell.get().state
	assert observed.events.len == 4
	assert observed.events[0].kind == .task && !observed.events[0].done && observed.events[0].cancellable
	assert observed.events[1].message or { '' } == 'downloading'
	assert observed.events[2].fraction or { f32(0) } == f32(0.75)
	assert observed.events[3].done && !observed.events[3].cancellable
	assert observed.events[3].fraction or { f32(0) } == f32(1)
	fixture.cell.get().state <- observed
	mut next := begin_installing('fixture-agent'.to_owned()) or { panic(err) }
	next.drop()
	mut rejected := false
	agent_skills_browse(&host, 'fail'.to_owned(), 14) or { rejected = true }
	assert rejected
	assert host.active_requests() == 0
}

fn test_mcp_values_preserve_written_values_clear_stale_names_and_approve_explicit_saves() {
	base := temp_path('mcp'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	services := &host.cell.get().services
	services.cell.get().value.secret_set('mcp/user/name%25%2F/env/A%2FB'.to_owned(), 'saved'.to_owned()) or { panic(err) }
	services.cell.get().value.secret_set('mcp/user/stale/env/X'.to_owned(), 'stale'.to_owned()) or { panic(err) }
	services.cell.get().value.secret_set('unrelated/key'.to_owned(), 'leave'.to_owned()) or { panic(err) }
	mut values := McpServerMap{}
	values['name%/'] = coresettings.AgentMcpServer{
		env:     {
			'A/B':  ''
			'KEEP': 'written'
		}
		headers: {
			'Authorization': 'token'
		}
	}
	fill_mcp_values(services, mut values)
	assert values['name%/'].env['A/B'] == 'saved'
	assert values['name%/'].env['KEEP'] == 'written'
	mut state := <-fixture.cell.get().state
	state.kept = .local_file
	fixture.cell.get().state <- state
	assert take_mcp_values(services, mut values) or { panic(err) } == .local_file
	assert values['name%/'].env['A/B'] == ''
	assert values['name%/'].headers['Authorization'] == ''
	assert services.cell.get().value.secret_get('mcp/user/stale/env/X'.to_owned()) == none
	assert services.cell.get().value.secret_get('unrelated/key'.to_owned()) or { '' } == 'leave'
	assert services.cell.get().value.secret_get('mcp/user/name%25%2F/header/Authorization'.to_owned()) or { '' } == 'token'
	result := agent_mcp_save(&host, 'window'.to_owned(), agentmanager.McpServerInput{ name: ' shared ', scope: .workspace, command: 'server' }) or { panic(err) }
	assert result.len == 1 && result[0].enabled && !result[0].unapproved
	imported := agent_mcp_import(&host, 'window'.to_owned()) or { panic(err) }
	mut found := false
	for server in imported {
		if server.name == 'imported' {
			assert !server.enabled && server.unapproved
			found = true
		}
	}
	assert found
	enabled := agent_mcp_set_enabled(&host, 'window'.to_owned(), 'workspace::imported'.to_owned(), true) or { panic(err) }
	for server in enabled {
		if server.name == 'imported' {
			assert server.enabled && !server.unapproved
		}
	}
	json_saved := agent_mcp_save_json(&host, 'window'.to_owned(), .workspace, '{}'.to_owned(), none, []string{}) or { panic(err) }
	for server in json_saved {
		if server.name == 'json' {
			assert server.enabled && !server.unapproved
		}
	}
	user_saved := agent_mcp_save(&host, 'window'.to_owned(), agentmanager.McpServerInput{ name: 'user', scope: .user, command: 'server', env: [agentmanager.McpKeyValue{ name: 'TOKEN', value: 'secret' }] }) or { panic(err) }
	for server in user_saved {
		if server.scope == .user {
			assert server.env[0].value == 'secret'
		}
	}
	contents := os.read_file(os.join_path(base, 'config'.to_owned(), 'settings.toml'.to_owned())) or { panic(err) }
	assert !contents.contains('secret'.to_owned())
	assert contents.contains('TOKEN'.to_owned())
	observed := <-fixture.cell.get().state
	mut local_notifications := 0
	for event in observed.events { if event.kind == .kept_locally { local_notifications++ } }
	assert local_notifications == 1
	fixture.cell.get().state <- observed
}

fn test_policies_avoid_unchanged_writes_and_keep_trust_and_home_boundaries() {
	base := temp_path('policies'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, false, false)
	defer { host.drop() }
	first := agent_memory_set_mode(&host, 'window'.to_owned(), '  workspace::note  '.to_owned(), .user, .always, [
		' codex ',
		'',
		'codex',
	]) or { panic(err) }
	assert first.entries.len == 0
	global := host.cell.get().settings.layer(.global)
	assert global.agents.memory.entries['workspace::note'].agents == ['codex', 'codex']
	before := <-fixture.cell.get().state
	n := before.events.len
	fixture.cell.get().state <- before
	agent_memory_set_mode(&host, 'window'.to_owned(), 'workspace::note'.to_owned(), .user, .always, [
		'codex',
		'codex',
	]) or { panic(err) }
	unchanged := <-fixture.cell.get().state
	assert unchanged.events.len == n
	fixture.cell.get().state <- unchanged
	agent_memory_set_auto(&host, 'window'.to_owned(), .user, ' codex-acp '.to_owned(), .read_only) or { panic(err) }
	updated := host.cell.get().settings.layer(.global)
	assert updated.agents.memory.providers['codex'].auto_memory == .read_only
	agent_memory_set_auto(&host, 'window'.to_owned(), .user, 'codex'.to_owned(), .inherit) or { panic(err) }
	removed := host.cell.get().settings.layer(.global)
	assert removed.agents.memory.providers.len == 0
	agent_skills_set_mode(&host, 'window'.to_owned(), ' tool '.to_owned(), .workspace, .off) or { panic(err) }
	mut project := host.project('window'.to_owned()) or { panic(err) }
	defer { project.drop() }
	ws := project.cell.get().settings.layer(.project)
	assert ws.agents.skills['tool'].mode == .off
	mut denied := false
	agent_memory_create(&host, 'window'.to_owned(), agentmemory.CreateAgentMemoryInput{ scope: .workspace, target: .agents_md, name: 'note', content: 'text' }) or { denied = true }
	assert denied
	denied = false
	agent_skills_install(&host, 'window'.to_owned(), InstallRemoteSkillRequest{ scope: .workspace, tree_sha: 'reviewed' }, 92) or { denied = true }
	assert denied
	assert host.active_requests() == 0
	agent_skills_install(&host, 'window'.to_owned(), InstallRemoteSkillRequest{ scope: .user, tree_sha: 'reviewed' }, 93) or { panic(err) }
	recorded := <-fixture.cell.get().state
	assert recorded.remote.len == 1
	assert recorded.remote[0].input.tree_sha == 'reviewed'
	assert recorded.remote[0].home or { '' } == os.join_path(base, 'home'.to_owned())
	fixture.cell.get().state <- recorded
}

fn test_setting_write_failure_emits_no_event_and_memory_refresh_uses_host_home() {
	base := temp_path('write-failure'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	settings_file := os.join_path(base, 'config'.to_owned(), 'settings.toml'.to_owned())
	os.mkdir_all(settings_file) or { panic(err) }
	mut failed := false
	agent_skills_set_mode(&host, 'window'.to_owned(), 'skill'.to_owned(), .user, .off) or { failed = true }
	assert failed
	state := <-fixture.cell.get().state
	assert state.events.len == 0
	fixture.cell.get().state <- state
	os.rmdir(settings_file) or { panic(err) }
	user_md := os.join_path(base, 'home'.to_owned(), '.codex'.to_owned(), 'AGENTS.md'.to_owned())
	os.mkdir_all(os.dir(user_md)) or { panic(err) }
	os.write_file(user_md, '# user instructions\n'.to_owned()) or { panic(err) }
	catalog := agent_memory_list(&host, 'window'.to_owned()) or { panic(err) }
	mut found := false
	for entry in catalog.entries { if entry.entry.path == user_md { found = true } }
	assert found
}

fn test_http_probe_keeps_rpc_errors_sse_and_integer_unicode_semantics() {
	value := parse_mcp_http_response('{"result":{"n":18446744073709551615,"pair":"\\ud83d\\ude00"}}'.to_owned()) or { panic(err) }
	encoded := agentmanager.j_encode(&value)
	assert encoded.contains('18446744073709551615'.to_owned())
	assert encoded.contains('😀'.to_owned())
	null_result := parse_mcp_http_response('{"result":null}'.to_owned()) or { panic(err) }
	assert null_result is json2.Null
	for body in ['{"error":null}', '{"error":false}', '{"error":{"message":"bad"}}'] {
		mut failed := false
		parse_mcp_http_response(&body) or { failed = true }
		assert failed
	}
	scalar := parse_mcp_http_response('42'.to_owned()) or { panic(err) }
	assert agentmanager.j_encode(&scalar) == '42'
	sse := parse_mcp_http_response('event: message\ndata: {"notification":true}\ndata: {"result":["first"]}\ndata: {"result":["second"]}\n'.to_owned()) or { panic(err) }
	assert agentmanager.j_encode(&sse) == '["first"]'
	for body in ['data: {"result":"\\ud800"}', 'data: {"\\udc00":1,"result":2}',
		'{"result":"\\ud800\\ue000"}', 'data: {"result":\n2}\n'] {
		mut failed := false
		parse_mcp_http_response(&body) or { failed = true }
		assert failed
	}
	leading := parse_mcp_http_response('event: message\n data: {"result":1}\ndata: {"result":2}'.to_owned()) or { panic(err) }
	assert agentmanager.j_encode(&leading) == '2'
	assert valid_header_value('кириллица'.to_owned()) && valid_header_value('\t'.to_owned()) && !valid_header_value('x\ny'.to_owned())
	assert !header_text('кириллица'.to_owned()) && header_text('\t'.to_owned())
	base := temp_path('http'.to_owned())
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	mut state := <-fixture.cell.get().state
	state.replies = [
		HttpResponse{
			status:  200
			headers: {
				'Mcp-Session-Id': 'session'
			}
			text:    '{"result":{"serverInfo":{"name":"server","version":"1"},"protocolVersion":"p"}}'
		},
		HttpResponse{ status: 503, text: 'ignored notification failure' },
		HttpResponse{ status: 500, text: 'tools unavailable' },
	]
	fixture.cell.get().state <- state
	server := coresettings.AgentMcpServer{
		transport: .http
		url:       coresettings.some_string(' https://example.test/mcp '.to_owned())
		headers:   {
			'ACCEPT':   'first'
			'Accept':   'second'
			'bad name': 'skip'
			'X-UTF8':   'кириллица'
			'Bad':      'line\nbreak'
		}
	}
	result := probe_http_mcp_server(&host, &server)
	assert result.ok && result.tools.len == 0
	assert result.server_name or { '' } == 'server'
	seen := <-fixture.cell.get().state
	assert seen.timeout == 12000
	assert seen.requests.len == 3
	assert seen.requests[0].read_body && !seen.requests[1].read_body && seen.requests[2].read_body
	assert seen.requests[0].headers['accept'] == 'second'
	assert 'bad name' !in seen.requests[0].headers
	assert 'bad' !in seen.requests[0].headers
	assert seen.requests[0].headers['x-utf8'] == 'кириллица'
	assert seen.requests[0].body.contains('fixture-version'.to_owned())
	assert seen.requests[1].headers['mcp-session-id'] == 'session'
	assert seen.requests[2].headers['mcp-session-id'] == 'session'
	fixture.cell.get().state <- seen
}

fn test_early_cancellation_reuse_and_background_capture_have_independent_lifetimes() {
	base := temp_path('requests')
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	host.cancel_request(7)
	first := host.begin_request(7)
	assert first.is_cancelled()
	assert host.active_requests() == 0
	second := host.begin_request(7)
	assert !second.is_cancelled()
	host.end_request(7)
	for id in 0 .. 1034 { host.cancel_request(u64(id)) }
	old := host.begin_request(0)
	assert !old.is_cancelled()
	host.end_request(0)
	recent := host.begin_request(1033)
	assert recent.is_cancelled()
	mut state := <-host.cell.get().state
	state.early = [EarlyCancellation{ id: 2000, at: i64(time.sys_mono_now()) - 121 * time.second }]
	host.cell.get().state <- state
	expired := host.begin_request(2000)
	assert !expired.is_cancelled()
	host.end_request(2000)
	original := host.begin_request(3000)
	task := host.register_task(&original)
	replacement := host.begin_request(3000)
	assert original.is_cancelled() && !replacement.is_cancelled()
	host.cancel_task(task)
	assert !replacement.is_cancelled()
	host.unregister_task(task)
	host.cancel_request(3000)
	assert replacement.is_cancelled()
	assert host.active_requests() == 0
	finished := host.begin_request(4000)
	host.end_request(4000)
	host.cancel_request(4000)
	assert !finished.is_cancelled()
	host.bind_window('aux', 'window')
	scoped := host.begin_project_request('aux'.to_owned(), 5000)
	assert !scoped.is_cancelled()
	host.set_project_trusted('window'.to_owned(), false) or { panic(err) }
	assert scoped.is_cancelled()
	host.end_request(5000)
	restricted := host.begin_project_request('window'.to_owned(), 5001)
	assert restricted.is_cancelled()
	host.end_request(5001)
	host.set_project_trusted('window'.to_owned(), true) or { panic(err) }
	closing := host.begin_project_request('aux'.to_owned(), 5002)
	host.close_project('window'.to_owned())
	assert closing.is_cancelled()
	host.end_request(5002)
}

fn test_unicode_whitespace_and_command_trust_metadata_match_source() {
	assert rust_trim('\u0085\u00a0\u1680\u2000\u200a\u2028\u2029\u202f\u205f\u3000value\u3000') == 'value'
	assert rust_trim('\u200bvalue\u200b') == '\u200bvalue\u200b'
	parsed := parse_mcp_http_response('\u00a0{"result":5}\u3000'.to_owned()) or { panic(err) }
	assert agentmanager.j_encode(&parsed) == '5'
	base := temp_path('unicode')
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, false, false)
	defer { host.drop() }
	assert host.cell.get().config.package_version == 'fixture-version'
	defaults := HostConfig{}
	assert defaults.package_version == '0.1.55'
	agent_memory_set_mode(&host, 'window'.to_owned(), '\u3000id\u00a0', .user, .always, [
		'\u1680codex\u200a',
		'\u3000',
	]) or { panic(err) }
	settings := host.cell.get().settings.layer(.global)
	assert settings.agents.memory.entries['id'].agents == ['codex']
	agent_skills_set_mode(&host, 'window'.to_owned(), '\u3000skill\u00a0', .workspace, .off) or { panic(err) }
	mut p := host.project('window'.to_owned()) or { panic(err) }
	defer { p.drop() }
	workspace := p.cell.get().settings.layer(.project)
	assert 'skill' in workspace.agents.skills
	for command in ['agent_rename', 'agent_external_sessions'] {
		mut denied := false
		authorize_command(&host, 'window'.to_owned(), &command) or { denied = true }
		assert denied
	}
	authorize_command(&host, 'window'.to_owned(), 'agent_archive'.to_owned()) or { panic(err) }
	authorize_command(&host, 'missing'.to_owned(), 'agent_login_spawn'.to_owned()) or { panic(err) }
	assert command_descriptors().len == 77
}

fn (f &FixtureImports) apply_output_rate(window &string) {
	mut s := <-f.fixture.cell.get().state
	s.output_rates << window.clone()
	f.fixture.cell.get().state <- s
}

fn (f &FixtureImports) gh_login_launch() !agentmanager.LoginLaunch {
	return agentmanager.LoginLaunch{ program: '/fixture/gh', args: ['auth', 'login', '--hostname',
		'github.com'], env: [agentmanager.KeyValue{ key: 'GITHUB_TOKEN', value: '' }] }
}

fn (f &FixtureImports) terminal_spawn(options &TerminalOptions, group &string, window &string, reporter LoginReporter) !TerminalInfo {
	mut s := <-f.fixture.cell.get().state
	s.terminal_options << options.clone()
	s.terminal_groups << group.clone()
	s.terminal_windows << window.clone()
	f.fixture.cell.get().state <- s
	reporter.output('sign in')
	reporter.exited(0)
	return TerminalInfo{ id: 17, title: 'login', pid: u32(321) }
}

fn test_login_pty_defaults_and_native_output_exit_forwarding() {
	base := temp_path('login')
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	defer { host.drop() }
	events := chan agentmanager.AgentLoginEvent{cap: 2}
	on_event := fn [events] (event agentmanager.AgentLoginEvent) ! {
		events <- event
		return error('closed frontend')
	}
	terminal := agent_gh_login_spawn(&host, 'missing'.to_owned(), 0, 0, on_event) or { panic(err) }
	assert terminal.id == 17
	assert terminal.pid or { u32(0) } == 321
	output := <-events
	assert output is agentmanager.AgentLoginEventOutput
	if output is agentmanager.AgentLoginEventOutput {
		assert output.data == 'sign in'
	}
	exited := <-events
	assert exited is agentmanager.AgentLoginEventExited
	if exited is agentmanager.AgentLoginEventExited {
		assert exited.code or { -1 } == 0
	}
	events.close()
	state := <-fixture.cell.get().state
	assert state.output_rates == ['missing']
	assert state.terminal_groups == ['agent-login:missing']
	assert state.terminal_windows == ['missing']
	assert state.terminal_options[0].cwd == os.join_path(base, 'home')
	assert state.terminal_options[0].shell == '/fixture/gh'
	assert state.terminal_options[0].cols == 80 && state.terminal_options[0].rows == 20
	assert !state.terminal_options[0].shell_integration
	assert state.terminal_options[0].env['GLAMOUR_STYLE'] == 'notty'
	assert 'REMOTE_CONTAINERS' !in state.terminal_options[0].env
	fixture.cell.get().state <- state
}

fn test_http_status_display_and_unicode_detail_limit_are_native() {
	assert status_display(500) == '500 Internal Server Error'
	assert status_display(203) == '203 Non Authoritative Information'
	assert status_display(599) == '599 <unknown status code>'
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut state := <-fixture.cell.get().state
	state.replies = [HttpResponse{ status: 500, text: '' },
		HttpResponse{ status: 599, text: '\u3000' + '😀'.repeat(241) + '\u00a0' }]
	fixture.cell.get().state <- state
	mut client := HttpClient(FixtureHttpClient{ fixture: fixture.clone() })
	mut failed := false
	post_rpc(&client, &map[string]string{}, 'https://example.test'.to_owned(), &[]string{}, '{}') or {
		assert err.msg() == 'HTTP 500 Internal Server Error'
		failed = true
	}
	assert failed
	failed = false
	post_rpc(&client, &map[string]string{}, 'https://example.test'.to_owned(), &[]string{}, '{}') or {
		assert err.msg() == 'HTTP 599 <unknown status code>: ' + '😀'.repeat(240)
		failed = true
	}
	assert failed
	drop_owned(client)
}

fn test_last_host_owner_drops_import_context_and_nested_handles_once() {
	base := temp_path('owners')
	defer { os.rmdir_all(base) or {} }
	mut fixture := new_fixture()
	defer { fixture.drop() }
	mut host := fixture_host(&base, &fixture, true, false)
	assert fixture.cell.strong_count() == 2
	mut second := host.clone()
	host.drop()
	assert fixture.cell.strong_count() == 2
	state := <-fixture.cell.get().state
	assert state.contexts_dropped == 0
	fixture.cell.get().state <- state
	second.drop()
	assert fixture.cell.strong_count() == 1
	ended := <-fixture.cell.get().state
	assert ended.contexts_dropped == 1
	fixture.cell.get().state <- ended
}
