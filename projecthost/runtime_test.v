module projecthost

import os
import rand
import sync.arc
import crypto.sha256
import gradlemodel
import maven
import sdkapply
import lspmanager
import x.json2

struct StepRecord implements IClone {
	step    ServerStep
	context ServerContext
}

struct TestJournal implements IClone {
mut:
	requests          []EngineRequest
	events            []Event
	steps             []StepRecord
	callbacks         map[u64]WatchCallback
	next_watch        u64 = 1
	stopped           []u64
	repositories      []Repo
	workspace         Workspace
	workspace_error   string
	settings          map[string]Settings
	reported          []ReportedRoot
	trusted           bool = true
	formatter_problem string
	watch_problem     []string
	failures          []EngineOp
	index_writes      map[string]string
	binds             []ProjectHooks
}

struct TestFixture {
	root     string
	journal  chan TestJournal
	services Services
}

fn make_fixture(label string) TestFixture {
	dir := os.join_path(os.temp_dir(), 'openidea-projecthost-${label}-${rand.uuid_v4()}')
	os.mkdir_all(dir.clone()) or { panic(err) }
	root := os.real_path(dir)
	journal := chan TestJournal{cap: 1}
	journal <- TestJournal{}
	services := Services{
		workspace:         fn [journal] (_ &string) !Workspace {
			state := <-journal
			answer := state.workspace.clone()
			failure := state.workspace_error.clone()
			journal <- state
			if failure != '' { return error(failure) }
			return answer
		}
		settings:          fn [journal] (_ &string, root &string) Settings {
			state := <-journal
			settings := state.settings[*root].clone()
			journal <- state
			return settings
		}
		trusted:           fn [journal] (_ &string) !bool {
			state := <-journal
			answer := state.trusted
			journal <- state
			return answer
		}
		detect_roots:      fn (_ &string) []SourceFolder { return []SourceFolder{} }
		gradle_roots:      fn [journal] (_ &string, _ &string, _ &GradleSettings) []ReportedRoot {
			state := <-journal
			roots := state.reported.clone()
			journal <- state
			return roots
		}
		discover_repos:    fn [journal] (_ &[]string, _ &Settings) ![]Repo {
			state := <-journal
			repos := state.repositories.clone()
			journal <- state
			return repos
		}
		discover_repo:     fn [journal] (path &string) !Repo {
			state := <-journal
			mut matches := []Repo{}
			for repo in state.repositories {
				if within(path, &repo.root) { matches << repo.clone() }
			}
			journal <- state
			if matches.len == 0 { return error('folder is not a Git worktree') }
			return matches[0].clone()
		}
		own_index_write:   fn [journal] (path &string) bool {
			state := <-journal
			expected := state.index_writes[*path].clone()
			journal <- state
			bytes := os.read_bytes(path.clone()) or { return false }
			return expected != '' && sha256.hexhash(bytes.bytestr()) == expected
		}
		engine:            fn [journal] (request &EngineRequest) !EngineReply {
			mut state := <-journal
			state.requests << request.clone()
			fail := request.op in state.failures
			journal <- state
			if fail { return error('fixture rejected ${request.op}') }
			if request.op == .load_file {
				text := os.read_file(request.path.clone()) or { return err }
				return EngineReply{ text: text, paths: ['UTF-8'] }
			}
			if request.op == .detect_encoding { return EngineReply{ text: 'UTF-8' } }
			if request.op == .document_apply_edit {
				value := json2.decode[json2.Any](request.text.clone()) or { return err }
				paths_value := sdkapply.j_path(&value, 'paths') or { return error('missing paths') }
				paths := sdkapply.j_strings(&paths_value)
				mut touched := []string{}
				for path in paths {
					real := os.real_path(path.clone())
					if real in touched { continue }
					touched << real.clone()
					text := os.read_file(real.clone()) or { return err }
					os.write_file(real.clone(), text.replace('add', 'sum_values')) or { return err }
				}
			}
			return EngineReply{}
		}
		search_candidates: fn [journal] (project &Project, root &string, query &CandidateQuery, excludes &[]string, cancelled &lspmanager.CancellationToken) !CandidateFiles {
			if cancelled.is_cancelled() { return CandidateFiles{} }
			mut state := <-journal
			state.requests << EngineRequest{ op: .search_candidates, incarnation: project.identity(), root: root.clone(), window: project.window(), query: query.clone(), paths: excludes.clone() }
			journal <- state
			return CandidateFiles{ files: [os.join_path(query.root.clone(), 'match.v')], limit_hit: true }
		}
		start_watch:       fn [journal] (root &string, excludes &[]string, flat bool, callback WatchCallback) !Watcher {
			mut state := <-journal
			id := state.next_watch
			state.next_watch++
			state.callbacks[id] = callback
			journal <- state
			return Watcher{ id: id, root: root.clone(), excludes: excludes.clone(), flat: flat }
		}
		stop_watch:        fn [journal] (id u64) {
			mut state := <-journal
			state.stopped << id
			state.callbacks.delete(id)
			journal <- state
		}
		watch_reason:      fn [journal] (_ u64) []string {
			state := <-journal
			reasons := state.watch_problem.clone()
			journal <- state
			return reasons
		}
		metadata_watch:    fn [journal] (_ &string, callback WatchCallback) !u64 {
			mut state := <-journal
			id := state.next_watch
			state.next_watch++
			state.callbacks[id] = callback
			journal <- state
			return id
		}
		db_watch:          fn [journal] (_ &string, hooks ProjectHooks) !u64 {
			mut state := <-journal
			state.binds << hooks
			id := state.next_watch
			state.next_watch++
			journal <- state
			return id
		}
		bind_hooks:        fn [journal] (hooks ProjectHooks) ! {
			mut state := <-journal
			state.binds << hooks
			journal <- state
		}
		server_step:       fn [journal] (step ServerStep, mut _ ServerConfiguration, context &ServerContext) ! {
			mut state := <-journal
			state.steps << StepRecord{ step: step, context: context.clone() }
			problem := state.formatter_problem.clone()
			journal <- state
			if step == .formatter && problem != '' { return error(problem) }
		}
		prepare_java:      fn [journal] (mut _ ServerConfiguration, context &ServerContext, cancelled &lspmanager.CancellationToken) ! {
			if cancelled.is_cancelled() { return error('cancelled') }
			mut state := <-journal
			state.steps << StepRecord{ step: .prepare_java, context: context.clone() }
			journal <- state
		}
		jdtls_min_java:    fn (_ &ServerConfiguration) !u32 { return 21 }
		lombok:            fn (_ &ServerConfiguration, _ &ServerContext) !LombokSelection {
			return LombokSelection{}
		}
		emit:              fn [journal] (event &Event) {
			mut state := <-journal
			state.events << event.clone()
			journal <- state
		}
	}
	return TestFixture{ root: root, journal: journal, services: services }
}

fn (fixture &TestFixture) snapshot() TestJournal {
	state := <-fixture.journal
	snapshot := state.clone()
	fixture.journal <- state
	return snapshot
}

fn (fixture &TestFixture) project() Project {
	return new_project(fixture.root.clone(), 'main'.to_owned(), os.join_path(fixture.root.clone(), 'cache'), os.join_path(fixture.root.clone(), 'config'), os.join_path(fixture.root.clone(), 'data'), false, true, Settings{}, fixture.services.clone())
}

fn (fixture &TestFixture) host() Host {
	return new_host(HostConfig{ config_dir: os.join_path(fixture.root.clone(), 'config'), data_dir: os.join_path(fixture.root.clone(), 'data'), local_data_dir: os.join_path(fixture.root.clone(), 'local'), home_dir: fixture.root.clone(), services: fixture.services.clone() })
}

fn make_dir(path string) string {
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn write_file(path string, text string) {
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

fn test_explicit_gradle_links_preserve_independent_eclipse_projects() {
	f := make_fixture('eclipse')
	defer { os.rmdir_all(f.root.clone()) or {} }
	for dir in ['linked', 'unlinked', 'eclipse', 'nested/eclipse', 'unlinked/subproject', 'maven',
		'build/generated'] {
		write_file(os.join_path(f.root.clone(), dir, '.project'), '<projectDescription/>')
	}
	for dir in ['linked', 'unlinked'] {
		write_file(os.join_path(f.root.clone(), dir, 'settings.gradle'), '')
	}
	write_file(os.join_path(f.root.clone(), 'maven/pom.xml'), '<project/>')
	settings := Settings{ gradle: GradleSettings{ explicit_links: true, linked_projects: ['linked'] } }
	imports := jdtls_maven_import(&f.root, &settings, &f.services)
	assert imports.explicit_files
	for name in ['linked/settings.gradle', 'maven/pom.xml', 'eclipse/.project',
		'nested/eclipse/.project'] {
		path := os.join_path(f.root.clone(), name)
		assert path_uri(&path) in imports.build_files
	}
	for uri in imports.build_files {
		assert !uri.contains('unlinked')
		assert !uri.contains('build/generated')
	}
	empty := jdtls_maven_import(&f.root, &Settings{ gradle: GradleSettings{ explicit_links: true } }, &f.services)
	assert empty.build_files.len == 3
}

fn test_jdtls_imports_the_linked_modules_and_the_gradle_build_once_a_reactor_module_is_unlinked() {
	f := make_fixture('reactor')
	defer { os.rmdir_all(f.root.clone()) or {} }
	write_file(os.join_path(f.root.clone(), 'pom.xml'), '<project><modules><module>x</module><module>y</module></modules></project>')
	for dir in ['x', 'y'] { write_file(os.join_path(f.root.clone(), dir, 'pom.xml'), '<project/>') }
	write_file(os.join_path(f.root.clone(), 'settings.gradle'), '')
	assert !jdtls_maven_import(&f.root, &Settings{}, &f.services).explicit_files
	settings := Settings{ maven: maven.MavenSettings{ unlinked_projects: ['y/pom.xml'] } }
	imports := jdtls_maven_import(&f.root, &settings, &f.services)
	assert imports.excluded == ['y/pom.xml']
	x := os.join_path(f.root.clone(), 'x/pom.xml')
	gradle := os.join_path(f.root.clone(), 'settings.gradle')
	assert imports.build_files == [path_uri(&x), path_uri(&gradle)]
	assert !jdtls_maven_import(&f.root, &Settings{ maven: maven.MavenSettings{ unlinked_projects: ['pom.xml'] } }, &f.services).explicit_files
}

fn test_external_maven_link_is_a_content_root_and_not_its_sibling_module() {
	f := make_fixture('external')
	defer { os.rmdir_all(f.root.clone()) or {} }
	a := make_dir(os.join_path(f.root.clone(), 'A'))
	b := make_dir(os.join_path(f.root.clone(), 'B'))
	c := make_dir(os.join_path(f.root.clone(), 'C'))
	for dir in [a.clone(), b.clone(), c.clone()] {
		write_file(os.join_path(dir, 'pom.xml'), '<project/>')
	}
	settings := Settings{ maven: maven.MavenSettings{ linked_projects: ['../B/pom.xml'] } }
	cache := os.join_path(f.root.clone(), 'cache')
	assert content_roots(&settings, &a, &cache, false, &f.services) == [b.clone()]
	assert !jdtls_maven_import(&a, &settings, &f.services).explicit_files
	assert content_roots(&Settings{}, &a, &cache, false, &f.services).len == 0
}

fn test_unlinked_roots_remain_plain_files() {
	f := make_fixture('unlink')
	defer { os.rmdir_all(f.root.clone()) or {} }
	for dir in ['a', 'a/child', 'b'] {
		make_dir(os.join_path(f.root.clone(), dir, 'src/main/java'))
		write_file(os.join_path(f.root.clone(), dir, 'pom.xml'), '<project/>')
	}
	write_file(os.join_path(f.root.clone(), 'a/pom.xml'), '<project><modules><module>child</module></modules></project>')
	settings := Settings{ maven: maven.MavenSettings{ unlinked_projects: ['a/pom.xml'] } }
	excluded := unlinked_maven_poms(&f.root, &settings)
	assert excluded == ['a/child/pom.xml', 'a/pom.xml']
	detected := [
		SourceFolder{ path: 'a/src/main/java', detected_from: ['a/pom.xml'] },
		SourceFolder{ path: 'a/child/src/main/java', detected_from: ['a/child/pom.xml'] },
		SourceFolder{ path: 'b/src/main/java', detected_from: ['b/pom.xml'] },
	]
	roots := linked_roots(&f.root, &settings, &detected)
	assert roots.roots.len == 1 && roots.roots[0].path == 'b/src/main/java'
	assert os.is_file(os.join_path(f.root.clone(), 'a/pom.xml'))
}

fn test_default_services_read_linked_gradle_sync_cache() {
	f := make_fixture('native-gradle')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'project'))
	defer { forget_gradle_discovery(&root) }
	module_path := make_dir(os.join_path(root.clone(), 'tooling', 'app'))
	sources := make_dir(os.join_path(module_path.clone(), 'src/main/java'))
	external := make_dir(os.join_path(f.root.clone(), 'external'))
	cache := os.join_path(f.root.clone(), 'cache')
	link := 'tooling'
	cache_path := make_dir(gradlemodel.cache_dir(&cache, &link))
	os.write_file(os.join_path(root.clone(), 'tooling/settings.gradle'), '') or { panic(err) }
	report := [gradlemodel.ReportedProject{
		path: ':app'
		dir: module_path.clone()
		source_sets: [gradlemodel.ReportedSourceSet{
			name: 'main'
			test: false
			src: [sources.clone()]
		}]
	}, gradlemodel.ReportedProject{path: ':external', dir: external.clone()}]
	payload := '{"projects":${json2.encode(report)}}'
	os.write_file(os.join_path(cache_path, 'gradle.json'), payload) or { panic(err) }
	services := Services{}
	settings := GradleSettings{}
	assert services.gradle_projects(&root, &settings) == ['tooling']
	folders := with_gradle_roots(&root, &cache, &settings, &[]SourceFolder{}, &services)
	assert folders.len == 1 && folders[0].kind == .source
	assert folders[0].path == 'tooling/app/src/main/java'
	assert folders[0].detected_from == ['tooling/app/Gradle']
	assert services.gradle_external(&root, &cache, &settings) == [external.clone()]
	disabled := GradleSettings{explicit_links: true}
	assert services.gradle_projects(&root, &disabled).len == 0
	assert services.gradle_roots(&root, &cache, &disabled).len == 0
}

fn test_gradle_sync_roots_keep_the_module_they_belong_to() {
	f := make_fixture('gradle-module')
	defer { os.rmdir_all(f.root.clone()) or {} }
	main := make_dir(os.join_path(f.root.clone(), 'src/main/java'))
	lib := make_dir(os.join_path(f.root.clone(), 'lib/src/main/java'))
	build := make_dir(os.join_path(f.root.clone(), 'lib/build'))
	mut state := <-f.journal
	state.reported = [
		ReportedRoot{ directory: main, kind: .source, project: f.root.clone() },
		ReportedRoot{ directory: lib, kind: .source, project: os.join_path(f.root.clone(), 'lib') },
		ReportedRoot{ directory: build, kind: .excluded, project: os.join_path(f.root.clone(), 'lib') },
	]
	f.journal <- state
	detected := [
		SourceFolder{ path: 'src/main/java', detected_from: ['build.gradle'] },
		SourceFolder{ path: 'lib/src/main/java', detected_from: ['lib/build.gradle'] },
	]
	cache := os.join_path(f.root.clone(), 'cache')
	got := with_gradle_roots(&f.root, &cache, &GradleSettings{}, &detected, &f.services)
	assert got.len == 3
	assert got[0].detected_from == ['Gradle']
	assert got[1].detected_from == ['lib/Gradle']
	assert got[2].kind == .excluded && got[2].detected_from == ['lib/Gradle']
}

fn test_gradle_sync_roots_win_and_reach_outside_the_project() {
	f := make_fixture('gradle-external')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'p'))
	service := make_dir(os.join_path(f.root.clone(), 'svc'))
	main := make_dir(os.join_path(root.clone(), 'src/it/java'))
	external := make_dir(os.join_path(service.clone(), 'src/main/java'))
	build := make_dir(os.join_path(service.clone(), 'build'))
	mut state := <-f.journal
	state.reported = [
		ReportedRoot{ directory: main, kind: .test, project: root.clone() },
		ReportedRoot{ directory: external.clone(), kind: .source, project: service.clone() },
		ReportedRoot{ directory: os.join_path(service.clone(), 'missing'), project: service.clone() },
		ReportedRoot{ directory: build, kind: .excluded, project: service.clone() },
	]
	f.journal <- state
	detected := [SourceFolder{ path: 'src/it/java' }, SourceFolder{ path: 'web' }]
	got := with_gradle_roots(&root, &f.root, &GradleSettings{}, &detected, &f.services)
	assert got.len == 4 && got[0].kind == .test
	assert got[1].path == normalized(&external)
	assert got[1].detected_from == [service + '/Gradle']
	assert got[3].path == 'web'
}

fn test_gradle_sync_roots_keep_plain_gradle_for_ancestors_and_fs_roots() {
	f := make_fixture('gradle-parent')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'app'))
	lib := make_dir(os.join_path(root.clone(), 'lib'))
	mut reported := []ReportedRoot{}
	for owner in [f.root.clone(), root.clone(), lib.clone(), '/'.to_owned(), 'D:/'.to_owned()] {
		dir := make_dir(os.join_path(f.root.clone(), 'source-${reported.len}'))
		reported << ReportedRoot{ directory: dir, project: owner.clone() }
	}
	mut state := <-f.journal
	state.reported = reported.clone()
	f.journal <- state
	got := with_gradle_roots(&root, &f.root, &GradleSettings{}, &[]SourceFolder{}, &f.services)
	assert got.len == 5
	assert got[0].detected_from == ['Gradle'] && got[1].detected_from == ['Gradle']
	assert got[2].detected_from == ['lib/Gradle']
	assert got[3].detected_from == ['Gradle'] && got[4].detected_from == ['Gradle']
}

fn test_gradle_sync_roots_canonicalize_symlinked_project_dirs() {
	$if windows {
		return
	}
	f := make_fixture('gradle-symlink')
	defer { os.rmdir_all(f.root.clone()) or {} }
	real := make_dir(os.join_path(f.root.clone(), 'real'))
	root := make_dir(os.join_path(real.clone(), 'app'))
	lib := make_dir(os.join_path(root.clone(), 'lib'))
	link := os.join_path(f.root.clone(), 'link')
	os.symlink(real.clone(), link.clone()) or { panic(err) }
	parent_src := make_dir(os.join_path(real.clone(), 'src'))
	own_src := make_dir(os.join_path(root.clone(), 'src'))
	lib_src := make_dir(os.join_path(lib.clone(), 'src'))
	mut state := <-f.journal
	state.reported = [ReportedRoot{ directory: parent_src, project: link.clone() },
		ReportedRoot{ directory: own_src, project: os.join_path(link.clone(), 'app') },
		ReportedRoot{ directory: lib_src, project: os.join_path(link.clone(), 'app/lib') }]
	f.journal <- state
	got := with_gradle_roots(&root, &f.root, &GradleSettings{}, &[]SourceFolder{}, &f.services)
	assert got.len == 3
	assert got[0].detected_from == ['Gradle'] && got[1].detected_from == ['Gradle'] && got[2].detected_from == ['lib/Gradle']
}

fn run_git(dir &string, arguments &[]string) {
	mut process := os.new_process('git')
	process.set_work_folder(dir.clone())
	mut args := ['-c', 'user.name=t', '-c', 'user.email=t@example.com', '-c', 'commit.gpgsign=false']
	args << arguments.clone()
	process.set_args(args)
	process.set_redirect_stdio()
	process.run()
	process.wait()
	code := process.code
	stderr := process.stderr_slurp()
	process.close()
	assert code == 0, stderr
}

fn record_own_index(f &TestFixture, path &string) {
	bytes := os.read_bytes(path.clone()) or { panic(err) }
	mut state := <-f.journal
	state.index_writes[path.clone()] = sha256.hexhash(bytes.bytestr())
	f.journal <- state
}

fn test_status_write_is_suppressed_but_external_index_and_refs_refresh() {
	f := make_fixture('index')
	defer { os.rmdir_all(f.root.clone()) or {} }
	run_git(&f.root, &['init', '-q'])
	file := os.join_path(f.root.clone(), 'file.txt')
	write_file(file.clone(), 'original\n')
	run_git(&f.root, &['add', 'file.txt'])
	index := os.join_path(f.root.clone(), '.git/index')
	record_own_index(&f, &index)
	assert !vcs_path_changed(&index, &f.services) && !vcs_path_changed(&index, &f.services)
	for name in ['.git/HEAD', '.git/refs/heads/main', '.git/packed-refs'] {
		path := os.join_path(f.root.clone(), name)
		assert vcs_path_changed(&path, &f.services)
	}
	write_file(file, 'external staged change\n')
	run_git(&f.root, &['add', 'file.txt'])
	assert vcs_path_changed(&index, &f.services) && vcs_path_changed(&index, &f.services)
	os.rm(index.clone()) or { panic(err) }
	assert vcs_path_changed(&index, &f.services)
}

fn test_status_write_in_a_linked_worktree_is_suppressed() {
	f := make_fixture('linked-index')
	defer { os.rmdir_all(f.root.clone()) or {} }
	main := make_dir(os.join_path(f.root.clone(), 'main'))
	linked := os.join_path(f.root.clone(), 'linked')
	run_git(&main, &['init', '-q'])
	write_file(os.join_path(main.clone(), 'file.txt'), 'original\n')
	run_git(&main, &['add', 'file.txt'])
	run_git(&main, &['commit', '-qm', 'init'])
	run_git(&main, &['worktree', 'add', '-q', linked.clone()])
	index := os.join_path(main.clone(), '.git/worktrees/linked/index')
	record_own_index(&f, &index)
	assert !vcs_path_changed(&index, &f.services)
	head := os.join_path(main.clone(), '.git/worktrees/linked/HEAD')
	assert vcs_path_changed(&head, &f.services)
}

fn test_rename_via_symlink_updates_the_open_document_once() {
	$if windows {
		return
	}
	f := make_fixture('edit-symlink')
	defer { os.rmdir_all(f.root.clone()) or {} }
	real := os.join_path(f.root.clone(), 'main.cpp')
	alias := os.join_path(f.root.clone(), 'alias.cpp')
	write_file(real.clone(), 'add();\n')
	os.symlink(real.clone(), alias.clone()) or { panic(err) }
	p := f.project()
	install_lsp_hooks(&p, false)
	edit := json2.Any({
		'paths': json2.Any([json2.Any(real.clone()), json2.Any(alias.clone())])
	})
	assert p.cell.get().lsp.apply_edit(0, edit)
	assert os.read_file(real.clone()) or { '' } == 'sum_values();\n'
	assert os.read_file(alias.clone()) or { '' } == 'sum_values();\n'
}

fn test_agent_worktrees_sit_next_to_the_project() {
	fallback := fn () string { return '/home/me/.openidea/worktrees/key'.to_owned() }
	project := '/work/acme-api'
	root := '/'
	assert agent_worktrees_dir(&project, fallback) == '/work/acme-api.worktrees'
	assert agent_worktrees_dir(&root, fallback) == fallback()
}

fn test_tsconfig_and_jsconfig_files_count_outside_node_modules() {
	for path in ['/p/tsconfig.json', '/p/apps/web/jsconfig.json', '/p/tsconfig.base.json'] {
		assert ts_config_changed(&[path.clone()])
	}
	for path in ['/p/package.json', '/p/tsconfig.ts', '/p/node_modules/x/tsconfig.json'] {
		assert !ts_config_changed(&[path.clone()])
	}
}

fn test_only_the_roots_own_composer_json_counts() {
	root := '/work/app'
	assert composer_changed(&root, &['/work/app/src/a.php', '/work/app/composer.json'])
	assert !composer_changed(&root, &['/work/app/composer.lock',
		'/work/app/vendor/acme/lib/composer.json', '/work/app/packages/b/composer.json'])
	assert !composer_changed(&root, &[]string{})
}

fn test_member_dependencies_match_hand_written_keys() {
	dependencies := {
		'B:\\proj\\member': ['B:/dep']
	}
	key := 'B:/proj/member'
	assert member_dependencies_for(&dependencies, &key) or { []string{} } == ['B:/dep']
}

fn test_dependency_projects_join_the_content_roots() {
	f := make_fixture('dependencies')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'app'))
	shared := make_dir(os.join_path(f.root.clone(), 'shared'))
	dep := make_dir(os.join_path(f.root.clone(), 'lib'))
	settings := Settings{ content_roots: [shared.clone()], dependencies: [dep.clone(), root.clone()] }
	assert content_roots(&settings, &root, &f.root, false, &f.services) == [
		shared.clone(),
		dep.clone(),
	]
}

fn test_python_dependency_roots_use_project_dependencies_outside_a_workspace() {
	f := make_fixture('python-deps')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'app'))
	dep := make_dir(os.join_path(f.root.clone(), 'lib'))
	layout := make_dir(os.join_path(f.root.clone(), 'pkg'))
	src := make_dir(os.join_path(layout.clone(), 'src'))
	settings := Settings{
		dependencies: [dep.clone(), os.join_path(f.root.clone(), 'gone'), 'relative', layout.clone()]
	}
	assert python_dependency_roots(&settings, &root, &f.services) == [dep.clone(), layout.clone(),
		src.clone()]
}

fn test_python_dependency_roots_use_the_members_own_picks_inside_a_workspace() {
	f := make_fixture('python-workspace')
	defer { os.rmdir_all(f.root.clone()) or {} }
	app := make_dir(os.join_path(f.root.clone(), 'app'))
	lib := make_dir(os.join_path(f.root.clone(), 'lib'))
	other := make_dir(os.join_path(f.root.clone(), 'other'))
	mut state := <-f.journal
	state.workspace = Workspace{ present: true, projects: [app.clone(), lib.clone(), other.clone()] }
	f.journal <- state
	settings := Settings{
		dependencies:        [other.clone()]
		member_dependencies: {
			app.clone():   [lib.clone()]
			other.clone(): [app.clone()]
		}
	}
	assert python_dependency_roots(&settings, &app, &f.services) == [lib.clone()]
}

fn test_projects_attached_inside_the_root_get_their_own_language_server_root() {
	f := make_fixture('member-roots')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'app'))
	nested := make_dir(os.join_path(root.clone(), '.wt/feature'))
	other := make_dir(os.join_path(f.root.clone(), 'other'))
	assert language_server_roots(&root, content_roots(&Settings{}, &root, &f.root, false, &f.services), &f.services).len == 0
	mut state := <-f.journal
	state.workspace = Workspace{ present: true, projects: [root.clone(), nested.clone(), other.clone()] }
	f.journal <- state
	roots := content_roots(&Settings{}, &root, &f.root, false, &f.services)
	assert roots == [other.clone()]
	assert language_server_roots(&root, roots, &f.services) == [other.clone(), nested.clone()]
}

fn test_each_workspace_project_excludes_its_own_folders() {
	f := make_fixture('member-excludes')
	defer { os.rmdir_all(f.root.clone()) or {} }
	root := make_dir(os.join_path(f.root.clone(), 'app'))
	nested := make_dir(os.join_path(root.clone(), 'mod'))
	other := make_dir(os.join_path(f.root.clone(), 'lib'))
	settings := Settings{ excluded: ['target'] }
	assert member_excludes(&settings, &root, &f.root, &f.services).len == 0
	mut state := <-f.journal
	state.workspace = Workspace{ present: true, projects: [root.clone(), nested.clone(), other.clone()] }
	state.settings[root.clone()] = settings.clone()
	state.settings[nested.clone()] = Settings{ excluded: ['out'] }
	state.settings[other.clone()] = Settings{ excluded: ['gen/'] }
	f.journal <- state
	members := member_excludes(&settings, &root, &f.root, &f.services)
	assert members[other] == ['/gen']
	globs := exclude_globs(&root, &settings, &[]SourceFolder{}, &members)
	assert '/target' in globs && '/mod/out' in globs && '/gen' !in globs
	own := root_globs(&settings, &members, &other) or { []string{} }
	assert '/gen' in own && '/target' !in own
	assert root_globs(&settings, &members, &root) == none
	ws := make_dir(os.join_path(f.root.clone(), 'ws'))
	mut next := <-f.journal
	next.workspace = Workspace{
		present:   true
		container: true
		projects:  [
			root.clone(),
			other.clone(),
		]
	}
	f.journal <- next
	container_members := member_excludes(&Settings{ excluded: ['dist'] }, &ws, &f.root, &f.services)
	assert container_members[other] == ['/dist', '/gen'] && container_members[root] == [
		'/dist',
		'/target',
	]
}

fn test_external_commits_refresh_vcs_wherever_the_git_dir_lives() {
	f := make_fixture('external-metadata')
	defer { os.rmdir_all(f.root.clone()) or {} }
	main := make_dir(os.join_path(f.root.clone(), 'main'))
	sub := make_dir(os.join_path(main.clone(), 'sub'))
	linked := os.join_path(f.root.clone(), 'wt')
	run_git(&main, &['init', '-q', '-b', 'main'])
	run_git(&main, &['commit', '-q', '--allow-empty', '-m', 'init'])
	run_git(&main, &['worktree', 'add', '-q', '-b', 'topic', linked.clone()])
	for root in [main.clone(), sub.clone(), linked.clone()] {
		project := new_project(root.clone(), 'main'.to_owned(), f.root.clone(), f.root.clone(), f.root.clone(), false, true, Settings{}, f.services.clone())
		git_metadata_watch(&project)
		run_git(&root, &['commit', '-q', '--allow-empty', '-m', 'change'])
		snapshot := f.snapshot()
		before := snapshot.events.len
		for id in snapshot.callbacks.keys() {
			callback := snapshot.callbacks[id].clone()
			if callback.root == root && callback.kind == .metadata {
				callback.changed(&FsBatch{ vcs: [os.join_path(main.clone(), '.git/HEAD')] })
			}
		}
		assert f.snapshot().events.len > before
		project.begin_close()
	}
}

fn test_open_reuses_warm_project_and_carries_untitled_buffers() {
	f := make_fixture('reuse')
	defer { os.rmdir_all(f.root.clone()) or {} }
	host := f.host()
	window := 'main'
	p := host.open_project(&window, &f.root) or { panic(err) }
	p.put_document(DocumentInfo{ id: 7, path: 'untitled:7', text: 'unsaved', dirty: true, untitled: true })
	p.set_index_status(true, 11, 19)
	again := host.open_project(&window, &f.root) or { panic(err) }
	assert arc.ptr_eq(&p.cell, &again.cell)
	assert (again.document_snapshot(7) or { panic('lost buffer') }).text == 'unsaved'
	mut index_event := false
	for event in f.snapshot().events {
		if event.kind == .index_state && event.indexing && event.files == 11 && event.symbols == 19 {
			index_event = true
		}
	}
	assert index_event
	light := host.open_light_empty(&window) or { panic(err) }
	assert light.is_light() && !light.is_trusted() && p.is_closed()
	assert (light.document_snapshot(7) or { panic('lost carried buffer') }).dirty
	project := host.open_project(&window, &f.root) or { panic(err) }
	assert !project.is_light() && light.is_closed()
	assert (project.document_snapshot(7) or { panic('lost carried buffer') }).text == 'unsaved'
	host.close_project(&window)
}

fn test_damaged_workspace_is_rejected_before_replacing_current_project() {
	f := make_fixture('workspace-error')
	defer { os.rmdir_all(f.root.clone()) or {} }
	host := f.host()
	window := 'main'
	p := host.open_project(&window, &f.root) or { panic(err) }
	mut state := <-f.journal
	state.workspace_error = 'damaged workspace'
	f.journal <- state
	other := make_dir(os.join_path(f.root.clone(), 'other'))
	if _ := host.open_project(&window, &other) {
		assert false
	} else {
		assert err.msg() == 'damaged workspace'
	}
	current := host.project(&window) or { panic('project was replaced') }
	assert arc.ptr_eq(&p.cell, &current.cell) && !p.is_closed()
	host.close_project(&window)
}

fn test_restricted_open_skips_environment_and_trusted_followup() {
	f := make_fixture('restricted')
	defer { os.rmdir_all(f.root.clone()) or {} }
	mut state := <-f.journal
	state.trusted = false
	f.journal <- state
	host := f.host()
	window := 'restricted'
	p := host.open_project(&window, &f.root) or { panic(err) }
	assert !p.is_trusted()
	if _ := p.require_trust() {
		assert false
	} else {
		assert err.msg().contains('Restricted Mode')
	}
	for request in f.snapshot().requests {
		assert request.op !in [.environment_opened, .direnv_opened, .post_start, .apply_github_auth]
	}
	host.close_project(&window)
}

fn test_host_closing_and_failed_open_release_projects_and_opening_snapshots() {
	f := make_fixture('host-owners')
	defer { os.rmdir_all(f.root.clone()) or {} }
	mut host := f.host()
	defer { host.drop() }
	window := 'main'
	mut project := host.open_light_empty(&window) or { panic(err) }
	hooks := project.hooks()
	assert project.strong_count() == 2
	mut again := host.open_light_empty(&window) or { panic(err) }
	assert project.strong_count() == 3
	again.drop()
	assert project.strong_count() == 2
	state := <-host.cell.get().state
	gate_owners := state.opening[window].cell.strong_count()
	host.cell.get().state <- state
	assert gate_owners == 1
	project.drop()
	host.close_project(&window)
	assert hooks.upgrade() == none
	assert f.snapshot().callbacks.len == 0
	mut log := <-f.journal
	log.failures = [EngineOp.create_services]
	f.journal <- log
	if _ := host.open_light_empty(&window) {
		assert false
	} else {
		assert err.msg().contains('create_services')
	}
	assert host.project(&window) == none
	assert f.snapshot().callbacks.len == 0
	mut released := []string{}
	for request in f.snapshot().requests {
		if request.op == .release_project { released << request.incarnation.clone() }
	}
	assert released.len == 2
	assert released[0] != '' && released[1] != '' && released[0] != released[1]
	final_state := <-host.cell.get().state
	final_owners := final_state.opening[window].cell.strong_count()
	host.cell.get().state <- final_state
	assert final_owners == 1
}

fn retired_project_hooks(f &TestFixture) ProjectHooks {
	mut project := f.project()
	install_lsp_hooks(&project, false)
	hooks := project.hooks()
	peer := project.clone()
	assert project.strong_count() == 2
	drop_owned(peer)
	assert project.strong_count() == 1
	project.drop()
	return hooks
}

fn test_weak_callbacks_do_not_retain_the_project() {
	f := make_fixture('weak')
	defer { os.rmdir_all(f.root.clone()) or {} }
	hooks := retired_project_hooks(&f)
	assert hooks.upgrade() == none
	assert hooks.workspace_roots().len == 0
	assert !hooks.git_enabled()
	token := lspmanager.new_cancellation_token()
	query := lspmanager.CandidateQuery{ root: f.root.clone(), word: 'unused' }
	assert hooks.candidates(&query, &token).files.len == 0
	assert hooks.project_excludes().len == 0
}

fn test_reference_candidate_and_exclude_hooks_keep_scope_and_cancellation() {
	f := make_fixture('candidates')
	defer { os.rmdir_all(f.root.clone()) or {} }
	member := make_dir(os.join_path(f.root.clone(), 'member'))
	dir := make_dir(os.join_path(member.clone(), 'src'))
	mut log := <-f.journal
	log.workspace = Workspace{ present: true, container: true, projects: [member.clone()] }
	f.journal <- log
	p := f.project()
	p.replace_settings(Settings{ file_excludes: ['**/*.tmp'] })
	mut state := <-p.cell.get().state
	// ProjectRoots.excluded_globs stores anchored folders; search_masks adds /**.
	state.member_excludes[member.clone()] = ['/build']
	p.cell.get().state <- state
	install_lsp_hooks(&p, true)
	token := lspmanager.new_cancellation_token()
	query := lspmanager.CandidateQuery{
		root:      dir.clone()
		word:      'target'
		languages: ['v']
		limit:     40
		skip:      [os.join_path(member.clone(), 'generated'),
			os.join_path(member.clone(), 'wild*card'), member.clone(),
			os.join_path(f.root.clone(), 'elsewhere')]
	}
	found := p.cell.get().lsp.candidates(&query, &token)
	assert found.files == [os.join_path(dir.clone(), 'match.v')]
	assert found.limit_hit
	assert p.strong_count() == 1
	mut requests := []EngineRequest{}
	for request in f.snapshot().requests {
		if request.op == .search_candidates { requests << request.clone() }
	}
	assert requests.len == 1
	assert requests[0].root == member
	assert requests[0].query.root == dir && requests[0].query.word == 'target'
	assert requests[0].query.languages == ['v'] && requests[0].query.limit == 40
	assert 'build/**' in requests[0].paths && 'generated/**' in requests[0].paths
	assert 'wild*card/**' !in requests[0].paths && '/**' !in requests[0].paths
	assert '**/*.tmp' in p.cell.get().lsp.project_excludes()
	token.cancel()
	assert p.cell.get().lsp.candidates(&query, &token).files.len == 0
	assert p.strong_count() == 1
	mut calls := 0
	for request in f.snapshot().requests { if request.op == .search_candidates { calls++ } }
	assert calls == 1
}

fn test_history_observer_records_original_once_per_open_document() {
	f := make_fixture('history')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	history := new_history_observer(&p)
	path := os.join_path(f.root.clone(), 'file.txt')
	text := 'new'
	full := fn () string { return 'new'.to_owned() }
	history.changed(1, &path, 1, &[]AppliedChange{}, full)
	history.changed(1, &path, 2, &[]AppliedChange{}, full)
	history.saved(1, &path, &text)
	history.closed(1, &path)
	history.changed(1, &path, 3, &[]AppliedChange{}, full)
	mut original := 0
	mut saves := 0
	for request in f.snapshot().requests {
		if request.op == .history_original { original++ }
		if request.op == .history_record && request.name == 'Saved' { saves++ }
	}
	assert original == 2 && saves == 1
}

fn test_project_watch_batches_preserve_ignored_files_and_warn_once() {
	f := make_fixture('watch')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	watch := f.services.start_watch(&f.root, &[]string{}, false, WatchCallback{ hooks: p.hooks(), kind: .project, root: f.root.clone() }) or { panic(err) }
	mut state := <-p.cell.get().state
	state.main_watcher = [watch]
	p.cell.get().state <- state
	ignored := os.join_path(f.root.clone(), '.env')
	write_file(ignored.clone(), 'local')
	gone := os.join_path(f.root.clone(), 'gone.env')
	changed := os.join_path(f.root.clone(), 'a.v')
	removed := os.join_path(f.root.clone(), 'old.v')
	mut log := <-f.journal
	log.watch_problem = ['watch budget exhausted']
	f.journal <- log
	batch := FsBatch{
		created:      [changed.clone()]
		removed:      [removed.clone()]
		ignored:      [
			ignored.clone(),
			gone.clone(),
		]
		ignore_rules: ['.gitignore']
	}
	p.project_files_changed(&batch)
	p.project_files_changed(&batch)
	mut updates := 0
	mut warnings := 0
	for request in f.snapshot().requests {
		if request.op == .index_update {
			assert request.paths == [changed.clone(), ignored.clone()]
			assert request.removed == [removed.clone(), gone.clone()]
			updates++
		}
	}
	for event in f.snapshot().events {
		if event.title == 'External file changes sync may be slow' { warnings++ }
	}
	assert updates == 2 && warnings == 1
	p.begin_close()
	before := f.snapshot().requests.len
	p.project_files_changed(&batch)
	assert f.snapshot().requests.len == before
}

fn test_external_log_is_read_only_and_cannot_be_a_mutation_fallback() {
	f := make_fixture('external-log')
	defer { os.rmdir_all(f.root.clone()) or {} }
	owned := make_dir(os.join_path(f.root.clone(), 'owned'))
	external := make_dir(os.join_path(f.root.clone(), 'external'))
	mut log := <-f.journal
	log.repositories = [Repo{ root: owned.clone() }, Repo{ root: external.clone() }]
	f.journal <- log
	p := f.project()
	mut state := <-p.cell.get().state
	state.repos = [Repo{ root: owned.clone() }]
	p.cell.get().state <- state
	assert p.open_external_log(&external) or { '' } == external
	name := p.with_log_repo_at[string](&[external.clone()], fn (repo &Repo) !string {
		assert !repo.execution_allowed
		return repo.root.clone()
	}) or { panic(err) }
	assert name == external
	if _ := p.with_repo_at[string](&[external.clone()], fn (repo &Repo) !string {
		return repo.root.clone()
	}) {
		assert false
	} else {
		assert err.msg().contains('not a git repository of the project')
	}
}

fn test_recorded_failed_vcs_operation_still_syncs_and_labels_after() {
	f := make_fixture('recorded')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	mut state := <-p.cell.get().state
	state.repos = [Repo{ root: f.root.clone() }]
	p.cell.get().state <- state
	if _ := p.with_repo_recorded[string](&[]string{}, &['Merge'], fn (_ &Repo) !string {
		return error('merge conflicts')
	}) {
		assert false
	} else {
		assert err.msg() == 'merge conflicts'
	}
	mut sequence := []string{}
	for request in f.snapshot().requests {
		if request.op == .history_label { sequence << request.name.clone() }
		if request.op == .sync_after_disk_change { sequence << 'sync' }
	}
	assert sequence == ['Before Merge', 'sync', 'After Merge']
}

fn test_server_hook_preserves_member_scope_order_and_formatter_deduplication() {
	f := make_fixture('server-hook')
	defer { os.rmdir_all(f.root.clone()) or {} }
	member := make_dir(os.join_path(f.root.clone(), 'member'))
	server_root := make_dir(os.join_path(member.clone(), 'module'))
	mut log := <-f.journal
	log.workspace = Workspace{ present: true, container: true, projects: [member.clone()] }
	log.settings[member.clone()] = Settings{ python_container: true }
	log.formatter_problem = 'bad formatter XML'
	f.journal <- log
	p := f.project()
	mut config := ServerConfiguration(sdkapply.LanguageServerConfig{ name: 'jdtls', command: 'jdtls' })
	p.configure_server_hook(mut config, &server_root)
	first := f.snapshot()
	mut steps := []ServerStep{}
	for item in first.steps {
		steps << item.step
		assert item.context.root == member
		assert item.context.window_root == f.root
		assert item.context.cache_dir.ends_with('/build/' + project_key(&member))
	}
	assert steps.index(.launch_overrides) < steps.index(.configure_server)
	assert steps.index(.css_modules) < steps.index(.tsconfig_plugins)
	assert ServerStep.python_extra_paths !in steps
	assert steps.index(.jdtls_skip_wrappers) < steps.index(.maven_profiles)
	assert steps.index(.protocol_overrides) < steps.index(.intelephense_storage)
	assert steps.index(.maven_import) < steps.index(.own_temp) && steps.index(.gradle_import) < steps.index(.own_temp)
	p.configure_server_hook(mut config, &server_root)
	mut warnings := 0
	for event in f.snapshot().events {
		if event.title == 'Java formatter configuration unavailable' { warnings++ }
	}
	assert warnings == 1
}

fn test_server_prepare_respects_cancellation_and_restricted_mode() {
	f := make_fixture('prepare')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	mut config := ServerConfiguration(sdkapply.LanguageServerConfig{ name: 'jdtls', command: 'jdtls' })
	cancelled := lspmanager.new_cancellation_token()
	cancelled.cancel()
	p.prepare_server_hook(mut config, &f.root, &cancelled)
	assert f.snapshot().steps.len == 0
	live := lspmanager.new_cancellation_token()
	p.set_trusted(false)
	p.prepare_server_hook(mut config, &f.root, &live)
	assert f.snapshot().steps.len == 0
	p.set_trusted(true)
	p.prepare_server_hook(mut config, &f.root, &live)
	steps := f.snapshot().steps
	assert steps.len == 2 && steps[0].step == .mark_jdtls_used && steps[1].step == .prepare_java
}

fn test_sdk_lsp_bridge_roundtrip_preserves_every_config_field() {
	original := lspmanager.LanguageServerConfig{
		name:                    'test'
		command:                 'server'
		args:                    ['--flag']
		env:                     {
			'A': 'B'
		}
		requires_env:            ['TOKEN']
		root_markers:            ['root.file']
		require_root_marker:     true
		initialization_options:  json2.Any({
			'tree': json2.Any({
				'leaf': json2.Any('value')
			})
		})
		settings:                json2.Any({
			'enabled': json2.Any(true)
		})
		install_hint:            'hint'.to_owned()
		connect:                 '127.0.0.1:1000'.to_owned()
		fallback:                true
		replaces:                ['other']
		features:                ['hover']
		code_action_kinds:       ['quickfix']
		max_java:                u32(25)
		launch_error:            ''.to_owned()
		tsserver_project:        true
		tsserver_project_extras: lspmanager.ProjectExtras{
			extensions: ['.vue']
			paths:      {
				'alias': ['src/a']
			}
		}
		resync_on_configuration: true
		display_name:            'Friendly'.to_owned()
		pinned:                  'v1'.to_owned()
	}
	mut native := server_from_lsp(&original, sdkapply.Services{})
	roundtrip := server_to_lsp(&native)
	assert roundtrip == original
	native.env['A'] = 'changed'
	native.tsserver_project_extras.paths['alias'] = ['changed']
	assert original.env['A'] == 'B'
	assert original.tsserver_project_extras.paths['alias'] == ['src/a']
	assert roundtrip.launch_error != none && roundtrip.launch_error or { 'absent' } == ''
	assert roundtrip.display_name or { '' } == 'Friendly'
}

fn test_sync_profile_choices_override_settings_and_external_roots_are_outermost() {
	f := make_fixture('profiles')
	defer { os.rmdir_all(f.root.clone()) or {} }
	write_file(os.join_path(f.root.clone(), 'maven-profiles.json'), '["!dev","ci","ci"]')
	settings := maven.MavenSettings{ active_profiles: ' dev, fast, , fast ' }
	assert synced_maven_profiles(&f.root, &settings) == ['fast', '!dev', 'ci']
}

fn test_local_python_paths_are_applied_after_container_configuration_hook() {
	f := make_fixture('python-order')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	mut config := ServerConfiguration(sdkapply.LanguageServerConfig{ name: 'pyright', command: 'pyright' })
	p.configure_server_hook(mut config, &f.root)
	mut sequence := []ServerStep{}
	for step in f.snapshot().steps { sequence << step.step }
	assert sequence.index(.container_python) < sequence.index(.python_extra_paths)
	assert ServerStep.jdtls_skip_wrappers !in sequence && ServerStep.maven_import !in sequence
}

fn test_native_server_step_calls_the_translated_sdk_implementation() {
	mut sdk := sdkapply.Settings{}
	sdk.set_text('languageServers.test.command', '/tools/server.jar')
	sdk.set('languageServers.test.args', json2.Any([json2.Any('--stdio')]))
	sdk.set('languageServers.test.env', json2.Any({
		'SDK_BRIDGE': json2.Any('yes')
	}))
	sdk.set('languageServers.test.features', json2.Any([json2.Any('hover')]))
	context := ServerContext{ settings: Settings{ sdk: sdk } }
	mut config := ServerConfiguration(sdkapply.LanguageServerConfig{ name: 'test', command: 'old', pinned: 'locked'.to_owned() })
	native_server_step(.launch_overrides, mut config, &context) or { panic(err) }
	assert config.command == 'java' && config.args == ['-jar', '/tools/server.jar', '--stdio']
	assert config.pinned == none
	native_server_step(.protocol_overrides, mut config, &context) or { panic(err) }
	assert config.env['SDK_BRIDGE'] == 'yes' && config.features == ['hover']
}

fn test_large_documents_skip_lsp_and_syntax_and_notebooks_filter_code_cells() {
	f := make_fixture('observers')
	defer { os.rmdir_all(f.root.clone()) or {} }
	p := f.project()
	lsp := new_lsp_observer(&p)
	syntax := new_syntax_observer(&p)
	path := os.join_path(f.root.clone(), 'large.py')
	large := DocumentInfo{ id: 1, path: path.clone(), language: 'python', text: 'huge', large: true }
	lsp.opened(&large)
	syntax.opened(&large)
	assert p.cell.get().lsp.text_for_path(path.clone()) == none
	for request in f.snapshot().requests {
		assert request.op != .syntax_open
	}
	normal := DocumentInfo{ id: 2, path: path.clone(), language: 'python', text: 'print(1)', version: 1 }
	lsp.opened(&normal)
	syntax.opened(&normal)
	assert p.cell.get().lsp.text_for_path(path.clone()) or { '' } == 'print(1)'
	notebooks := new_notebook_lsp_observer(&p)
	notebooks.changed(&path, &[
		NotebookCell{ id: 'a', cell_type: 'code', source: '1' },
		NotebookCell{ id: 'b', cell_type: 'markdown', source: '# text' },
		NotebookCell{ id: 'c', cell_type: 'code', source: '2' },
	])
	mut seen := false
	for request in f.snapshot().requests {
		if request.op == .lsp_notebook_sync {
			assert request.name == 'python' && request.cells.len == 2
			assert request.cells[0].id == 'a' && request.cells[1].id == 'c'
			seen = true
		}
	}
	assert seen
	lsp.closed(2, &path)
}
