// vtest vflags: -ownership
module maven

import os
import rand
import compress.szip
import encoding.iconv

const parent_fixture = $embed_file('fixtures/parent.xml').to_string()
const child_header = $embed_file('fixtures/child_header.xml').to_string()
const parent_header = $embed_file('fixtures/parent_header.xml').to_string()

fn fixture_dir() string {
	path := os.join_path(os.temp_dir(), 'openidea-maven-' + rand.uuid_v4())
	os.mkdir_all(path.clone()) or { panic(err) }
	return os.real_path(path)
}

fn fixture_canon(path &string) string { return canonical(path) }

fn fixture_write(dir &string, rel string, text string) {
	path := os.join_path(dir.clone(), rel)
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path, text) or { panic(err) }
}

fn write_parent_child(root &string, parent &string, child &string) {
	fixture_write(root, 'pom.xml', parent.clone())
	fixture_write(root, 'app/pom.xml', child.clone())
}

fn click_at(text &string, needle string) Pos {
	index := text.index(needle) or { panic('fixture text does not contain needle') }
	return pos_at(text, index)
}

fn write_plugin_jar(repo &string, group string, artifact string, version string, goals []string) {
	dir := os.join_path(repo.clone(), group.replace('.', '/'), artifact.clone(), version.clone())
	os.mkdir_all(dir.clone()) or { panic(err) }
	path := os.join_path(dir, artifact + '-' + version + '.jar')
	mut mojos := ''
	for goal in goals { mojos += '<mojo><goal>' + goal + '</goal></mojo>' }
	mut archive := szip.open(path, .no_compression, .write) or { panic(err) }
	archive.open_entry('META-INF/maven/plugin.xml') or { panic(err) }
	archive.write_entry(('<plugin><mojos>' + mojos + '</mojos></plugin>').bytes()) or { panic(err) }
	archive.close_entry()
	archive.close()
}

fn project_named(model &MavenModel, name string) MavenProject {
	for project in model.projects { if project.artifact_id == name { return project.clone() } }
	panic('project not found: ' + name)
}

fn plugin_named(project &MavenProject, prefix string) MavenPlugin {
	for p in project.plugins { if p.prefix == prefix { return p.clone() } }
	panic('plugin not found: ' + prefix)
}

fn project_names(model &MavenModel) []string {
	mut out := []string{}
	for project in model.projects { out << project.artifact_id.clone() }
	return out
}

fn project_dirs(model &MavenModel) []string {
	mut out := []string{}
	for project in model.projects { out << project.dir.clone() }
	return out
}

fn test_a_plugin_lists_the_goals_its_jar_declares() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	write_plugin_jar(&root, 'org.apache.maven.plugins', 'maven-checkstyle-plugin', '3.3.1', [
		'checkstyle',
		'checkstyle-aggregate',
		'help',
		'check',
	])
	group := 'org.apache.maven.plugins'
	artifact := 'maven-checkstyle-plugin'
	p := plugin(&group, &artifact, '3.3.1', &['check'], root.clone())
	assert p.goals == ['check', 'checkstyle', 'checkstyle-aggregate', 'help']
	assert p.prefix == 'checkstyle'
}

fn test_settings_profiles_are_listed_with_the_active_ones_checked() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'settings.xml', '<settings><profiles><profile><id>nexus</id></profile><profile><id>jdk21</id><activation><activeByDefault>true</activeByDefault></activation></profile><profile><id>release</id></profile><profile><id>nexus</id></profile><profile><activation/></profile></profiles><activeProfiles><activeProfile>nexus</activeProfile></activeProfiles></settings>')
	file := os.join_path(root.clone(), 'settings.xml')
	profiles := settings_profiles(&file)
	assert profiles.len == 3
	assert profiles[0].id == 'nexus' && profiles[0].active_by_default
	assert profiles[1].id == 'jdk21' && profiles[1].active_by_default
	assert profiles[2].id == 'release' && !profiles[2].active_by_default
	missing := os.join_path(root.clone(), 'missing.xml')
	assert settings_profiles(&missing).len == 0
	assert (user_settings_file(&root, &MavenSettings{}) or { '' }) == os.join_path(os.home_dir(), '.m2', 'settings.xml')
	assert (user_settings_file(&root, &MavenSettings{ user_settings: 'conf/settings.xml' }) or { '' }) == os.join_path(root.clone(), 'conf', 'settings.xml')
	assert (user_settings_file(&root, &MavenSettings{ user_settings: '~/work/settings.xml' }) or { '' }) == os.join_path(os.home_dir(), 'work', 'settings.xml')
}

fn test_a_settings_file_names_the_repository_to_read_goals_from() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'settings.xml', r'<settings><localRepository>${user.home}/repo-from-settings</localRepository></settings>')
	path := os.join_path(root.clone(), 'settings.xml')
	repo := local_repository_of(&path) or { panic('repository missing') }
	assert repo.ends_with('repo-from-settings') && !repo.contains('$' + '{')
	fixture_write(&root, 'plain.xml', '<settings><offline>true</offline></settings>')
	plain := os.join_path(root.clone(), 'plain.xml')
	assert local_repository_of(&plain) == none
	missing := os.join_path(root.clone(), 'missing.xml')
	assert local_repository_of(&missing) == none
}

fn test_ide_goals_resolve_from_the_repository_the_run_uses() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'settings.xml', '<settings><localRepository>/srv/m2</localRepository></settings>')
	path := os.join_path(root.clone(), 'settings.xml')
	assert (local_repository_for(&['-s', path.clone()]) or { '' }) == '/srv/m2'
	assert (local_repository_for(&['--settings=' + path]) or { '' }) == '/srv/m2'
	assert (local_repository_for(&['-s', path.clone(), '-Dmaven.repo.local=/tmp/r']) or { '' }) == '/tmp/r'
	goal := 'dependency:build-classpath'
	assert plugin_goal(&goal, none) == 'org.apache.maven.plugins:maven-dependency-plugin:3.8.1:build-classpath'
	write_plugin_jar(&root, 'org.apache.maven.plugins', 'maven-dependency-plugin', '3.11.0', ['tree'])
	write_plugin_jar(&root, 'org.apache.maven.plugins', 'maven-dependency-plugin', '3.9.0', ['tree'])
	assert plugin_goal(&goal, root.clone()) == 'org.apache.maven.plugins:maven-dependency-plugin:3.11.0:build-classpath'
}

fn test_effective_pom_goals_come_from_the_local_repository_it_is_given() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	write_plugin_jar(&root, 'org.apache.maven.plugins', 'maven-demo-plugin', '1.0', [
		'run',
		'help',
	])
	text := '<project><groupId>g</groupId><artifactId>a</artifactId><build><plugins><plugin><artifactId>maven-demo-plugin</artifactId><version>1.0</version><executions><execution><goals><goal>run</goal></goals></execution></executions></plugin></plugins></build></project>'
	projects := parse_effective_pom_in(&text, root.clone())
	assert projects[0].plugins[0].goals == ['help', 'run']
	assert parse_effective_pom(&text)[0].plugins[0].goals == ['run']
}

fn test_a_snapshot_plugin_is_found_by_its_timestamped_jar() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	write_plugin_jar(&root, 'g.p', 'maven-demo-plugin', '1.0-SNAPSHOT', ['run'])
	dir := os.join_path(root.clone(), 'g', 'p', 'maven-demo-plugin', '1.0-SNAPSHOT')
	exact := os.join_path(dir.clone(), 'maven-demo-plugin-1.0-SNAPSHOT.jar')
	os.rename(exact, os.join_path(dir.clone(), 'maven-demo-plugin-1.0-20240101.120000-3.jar')) or { panic(err) }
	os.write_file(os.join_path(dir.clone(), 'maven-demo-plugin-1.0-20240101.120000-3-sources.jar'), '') or { panic(err) }
	g := 'g.p'
	a := 'maven-demo-plugin'
	p := plugin(&g, &a, '1.0-SNAPSHOT', &[]string{}, root.clone())
	assert p.goals == ['run']
}

fn test_a_plugin_without_its_jar_keeps_the_table_and_the_bound_goals() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	g := 'org.apache.maven.plugins'
	a := 'maven-checkstyle-plugin'
	assert plugin(&g, &a, '3.3.1', &['check'], root.clone()).goals == ['check']
	compiler := 'maven-compiler-plugin'
	assert plugin(&g, &compiler, '3.13.0', &[]string{}, root.clone()).goals == [
		'compile',
		'help',
		'testCompile',
	]
}

fn test_launch_inputs_skip_generated_sources_under_the_project_build_directory() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version><modules><module>app</module></modules></project>')
	fixture_write(&root, 'app/pom.xml', r'<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version></parent><artifactId>app</artifactId><build><plugins><plugin><configuration><sources><source>${project.build.directory}/generated-sources/java</source><source>target/generated</source></sources></configuration></plugin></plugins></build></project>')
	model := load_with_repo(&root, none)
	inputs := launch_inputs(&root, &model.projects, none) or { panic('inputs unavailable') }
	assert os.join_path(root.clone(), 'app', 'src') in inputs
	assert os.join_path(root.clone(), 'app', 'target', 'generated-sources', 'java') !in inputs
	assert os.join_path(root.clone(), 'app', 'target', 'generated') !in inputs
	model_only := model_inputs(&root, &model.projects, none) or { panic('inputs unavailable') }
	assert os.join_path(root.clone(), 'app', 'src') !in model_only
}

fn test_launch_inputs_disable_reuse_for_file_activation_on_the_build_directory() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', r'<project><artifactId>app</artifactId><profiles><profile><id>generated</id><activation><file><exists>${project.build.directory}/enable-profile</exists></file></activation></profile></profiles></project>')
	model := load_with_repo(&root, none)
	assert launch_inputs(&root, &model.projects, none) == none
}

fn test_maven_4_subprojects_are_modules() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project xmlns="http://maven.apache.org/POM/4.1.0"><artifactId>parent</artifactId><subprojects><subproject>core</subproject></subprojects><profiles><profile><id>extra</id><subprojects><subproject>extra</subproject></subprojects></profile></profiles></project>')
	fixture_write(&root, 'core/pom.xml', '<project><artifactId>core</artifactId></project>')
	fixture_write(&root, 'extra/pom.xml', '<project><artifactId>extra</artifactId></project>')
	model := load_with_repo(&root, none)
	assert model.projects[0].modules == ['core/pom.xml']
	assert model.projects[1].aggregated
}

fn test_modules_inherit_the_compiler_level_of_the_parent_plugin_configuration() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'core/pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1.0</version></parent><artifactId>core</artifactId></project>')
	fixture_write(&root, 'app/pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1.0</version></parent><artifactId>app</artifactId><build><plugins><plugin><artifactId>maven-compiler-plugin</artifactId><configuration><source>21</source></configuration></plugin></plugins></build></project>')
	for managed in [true, false] {
		level := if managed { r'${jdk}' } else { '1.8' }
		compiler := '<plugins><plugin><artifactId>maven-compiler-plugin</artifactId><configuration><source>' + level + '</source></configuration></plugin></plugins>'
		build := if managed {
			'<pluginManagement>' + compiler + '</pluginManagement>'
		} else {
			compiler.clone()
		}
		fixture_write(&root, 'pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1.0</version><modules><module>core</module><module>app</module></modules><properties><jdk>17</jdk></properties><build>' + build + '</build></project>')
		model := load_with_repo(&root, none)
		expected := if managed { u32(17) } else { u32(8) }
		assert (model.projects[0].java_version or { u32(0) }) == expected
		assert (model.projects[1].java_version or { u32(0) }) == expected
		assert (model.projects[2].java_version or { u32(0) }) == 21
	}
}

fn test_multi_module_parent_properties_and_managed_versions() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', parent_fixture)
	fixture_write(&root, 'core/pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1.0</version></parent><artifactId>core</artifactId><dependencies><dependency><groupId>org.junit.jupiter</groupId><artifactId>junit-jupiter</artifactId></dependency></dependencies></project>')
	fixture_write(&root, 'app/pom.xml', r'<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1.0</version></parent><artifactId>app</artifactId><name>Demo App</name><packaging>war</packaging><dependencies><dependency><groupId>${project.groupId}</groupId><artifactId>core</artifactId><version>${project.version}</version></dependency><dependency><groupId>x</groupId><artifactId>opt</artifactId><version>2</version><optional>true</optional><scope>provided</scope></dependency></dependencies><build><plugins><plugin><groupId>org.springframework.boot</groupId><artifactId>spring-boot-maven-plugin</artifactId><executions><execution><goals><goal>repackage</goal><goal>custom</goal></goals></execution></executions></plugin></plugins></build></project>')
	fixture_write(&root, 'extra/pom.xml', '<project><artifactId>extra</artifactId></project>')
	model := load_with_repo(&root, none)
	assert project_names(&model) == ['parent', 'core', 'app']
	parent := model.projects[0].clone()
	core := model.projects[1].clone()
	app := model.projects[2].clone()
	assert parent.display_name == 'parent build' && !parent.aggregated && parent.dir == ''
	assert parent.modules == ['core/pom.xml', 'app/pom.xml']
	assert parent.packaging == 'pom' && parent.plugins.len == 4
	assert core.group_id == 'demo' && core.version == '1.0' && core.aggregated
	assert (core.parent or { '' }) == 'demo:parent:1.0'
	assert (core.java_version or { u32(0) }) == 21
	assert (core.dependencies[0].version or { '' }) == '5.10.2' && core.dependencies[0].scope == 'test'
	surefire := plugin_named(&core, 'surefire')
	assert (surefire.version or { '' }) == '3.2.5'
	assert surefire.goals == ['help', 'test']
	assert app.display_name == 'Demo App' && app.packaging == 'war'
	assert app.dependencies[0].group_id == 'demo' && (app.dependencies[0].version or { '' }) == '1.0'
	assert app.dependencies[1].optional && app.dependencies[1].scope == 'provided'
	boot := plugin_named(&app, 'spring-boot')
	assert 'run' in boot.goals && 'custom' in boot.goals
	assert plugin_named(&app, 'war').artifact_id == 'maven-war-plugin'
	assert model.profiles.len == 2 && core.profiles == ['dev', 'extra']
}

fn test_linked_poms_outside_the_reactor_are_top_level_projects() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><artifactId>main</artifactId><modules><module>core</module></modules></project>')
	fixture_write(&root, 'core/pom.xml', '<project><artifactId>core</artifactId></project>')
	fixture_write(&root, 'stub/pom.xml', '<project><artifactId>stub</artifactId></project>')
	model := load_with_linked(&root, none, &[]string{}, &['stub/pom.xml', './core/pom.xml',
		'missing/pom.xml'])
	assert project_names(&model) == ['main', 'core', 'stub']
	assert model.projects[1].aggregated && !model.projects[2].aggregated
	deep := os.join_path(root.clone(), 'deep')
	fixture_write(&deep, 'a/b/c/tool/pom.xml', '<project><artifactId>tool</artifactId></project>')
	assert !has_projects(&deep, &MavenSettings{})
	settings := MavenSettings{ linked_projects: ['a/b/c/tool/pom.xml'] }
	assert has_projects(&deep, &settings)
	deep_model := load_linked(&deep, &settings)
	assert deep_model.projects[0].dir == 'a/b/c/tool'
}

fn test_external_sibling_keeps_its_directory_and_does_not_edit_poms() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	a := os.join_path(root.clone(), 'A')
	b := os.join_path(root.clone(), 'B')
	c := os.join_path(root.clone(), 'C')
	a_pom := '<project><artifactId>a</artifactId><modules><module>core</module></modules></project>'
	b_pom := '<project><artifactId>b</artifactId><modules><module>mod</module><module>../A</module><module>../C</module><module>.</module></modules></project>'
	c_pom := '<project><artifactId>c</artifactId><modules><module>../B</module></modules></project>'
	fixture_write(&a, 'pom.xml', a_pom)
	fixture_write(&b, 'pom.xml', b_pom)
	fixture_write(&c, 'pom.xml', c_pom)
	fixture_write(&a, 'core/pom.xml', '<project><artifactId>core</artifactId></project>')
	fixture_write(&b, 'mod/pom.xml', '<project><artifactId>bmod</artifactId></project>')
	name := $if windows { 'mvnw.cmd' } $else { 'mvnw' }
	fixture_write(&a, name, '')
	fixture_write(&b, name, '')
	fixture_write(&root, name, '')
	stored := ['../B/pom.xml']
	model := load_with_linked(&a, none, &[]string{}, &stored)
	assert project_names(&model) == ['a', 'core', 'b', 'bmod', 'c']
	b_project := project_named(&model, 'b')
	assert !b_project.aggregated && b_project.pom == '../B/pom.xml' && b_project.dir == b
	assert b_project.command == os.join_path(b.clone(), name)
	assert !project_named(&model, 'a').aggregated
	assert project_named(&model, 'c').aggregated && project_named(&model, 'bmod').aggregated
	again := load_with_linked(&a, none, &[]string{}, &stored)
	assert project_names(&again) == project_names(&model)
	b_path := os.join_path(b.clone(), 'pom.xml')
	normalized := normalize_linked_poms(&a, &['../B/pom.xml', b_path.clone(),
		os.join_path(a.clone(), '../B/pom.xml'), os.join_path(a.clone(), 'pom.xml'), b.clone(),
		'stub/pom.xml', 'notes.xml'])
	assert normalized == [b_path.clone(), 'pom.xml', 'stub/pom.xml']
	assert external_pom_dirs(&a, &stored) == [b.clone()]
	assert external_pom_dirs(&a, &normalized) == [b.clone()]
	assert (os.read_file(os.join_path(a.clone(), 'pom.xml')) or { '' }) == a_pom
	assert (os.read_file(b_path.clone()) or { '' }) == b_pom
	assert (os.read_file(os.join_path(c.clone(), 'pom.xml')) or { '' }) == c_pom
}

fn test_external_project_wrapper_runs_in_its_own_directory() {
	$if windows {
		return
	}
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	a := os.join_path(root.clone(), 'A')
	b := os.join_path(root.clone(), 'B')
	fixture_write(&a, 'pom.xml', '<project><artifactId>a</artifactId></project>')
	fixture_write(&b, 'pom.xml', '<project><artifactId>b</artifactId></project>')
	fixture_write(&b, 'mvnw', '#!/bin/sh\npwd > "$1"\nprintf "BUILD SUCCESS\\n"\n')
	script := os.join_path(b.clone(), 'mvnw')
	os.chmod(script.clone(), 0o755) or { panic(err) }
	model := load_with_linked(&a, none, &[]string{}, &['../B/pom.xml'])
	project := project_named(&model, 'b')
	cwd := join_path(&a, &project.dir)
	assert canonical(&cwd) == b
	marker := os.join_path(root.clone(), 'cwd')
	mut process := os.new_process(project.command.clone())
	process.set_args([marker.clone()])
	process.set_work_folder(cwd.clone())
	process.run()
	process.wait()
	assert process.code == 0
	process.close()
	recorded := (os.read_file(marker) or { panic(err) }).trim_space()
	assert canonical(&recorded) == b
}

fn test_an_aggregator_in_a_subfolder_holds_the_root_pom() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version><relativePath>parent/pom.xml</relativePath></parent><artifactId>app</artifactId></project>')
	fixture_write(&root, 'parent/pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version><packaging>pom</packaging><modules><module>../</module><module>../infra</module></modules></project>')
	fixture_write(&root, 'infra/pom.xml', '<project><artifactId>infra</artifactId></project>')
	model := load_with_linked(&root, none, &[]string{}, &['parent/pom.xml'])
	assert project_named(&model, 'app').aggregated
	parent := project_named(&model, 'parent')
	assert !parent.aggregated && parent.modules == ['pom.xml', 'infra/pom.xml']
	fixture_write(&root, 'pom.xml', '<project><artifactId>app</artifactId><modules><module>parent</module></modules></project>')
	cycle := load_with_repo(&root, none)
	assert !project_named(&cycle, 'app').aggregated
	assert project_named(&cycle, 'parent').aggregated
}

fn test_chosen_profiles_bring_their_modules_and_dependencies() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version><modules><module>core</module></modules><profiles><profile><id>old</id><activation><activeByDefault>true</activeByDefault></activation><modules><module>old</module></modules></profile><profile><id>new</id><modules><module>new</module></modules><dependencies><dependency><groupId>flink</groupId><artifactId>flink-core</artifactId><version>1.20</version></dependency></dependencies></profile></profiles></project>')
	for name in ['core', 'old', 'new'] {
		fixture_write(&root, name + '/pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version></parent><artifactId>' + name + '</artifactId></project>')
	}
	default_model := load_with(&root, none, &[]string{})
	assert project_dirs(&default_model) == ['', 'core', 'old']
	assert project_named(&default_model, 'core').dependencies.len == 0
	chosen := load_with(&root, none, &['new'])
	assert project_dirs(&chosen) == ['', 'core', 'new']
	assert project_named(&chosen, 'core').dependencies[0].artifact_id == 'flink-core'
	both := load_with(&root, none, &['new', 'old'])
	assert project_dirs(&both) == ['', 'core', 'old', 'new']
	disabled := load_with(&root, none, &['!old'])
	assert project_dirs(&disabled) == ['', 'core']
}

fn test_profiles_of_a_parent_pom_are_inherited() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version><modules><module>child</module></modules><profiles><profile><id>jdk8</id></profile><profile><id>jdk21</id><activation><activeByDefault>true</activeByDefault></activation></profile></profiles></project>')
	fixture_write(&root, 'child/pom.xml', '<project><parent><groupId>demo</groupId><artifactId>parent</artifactId><version>1</version></parent><artifactId>child</artifactId><profiles><profile><id>own</id></profile></profiles></project>')
	model := load_with_repo(&root, none)
	assert model.projects[1].profiles == ['jdk8', 'jdk21', 'own']
	assert model.profiles.len == 3 && model.profiles[1].active_by_default
}

fn test_parent_and_bom_from_the_local_repository_and_wrapper() {
	tmp := fixture_dir()
	defer { os.rmdir_all(tmp.clone()) or {} }
	repo := os.join_path(tmp.clone(), 'repo')
	root := os.join_path(tmp.clone(), 'proj')
	fixture_write(&repo, 'org/boot/boot-parent/3.0/boot-parent-3.0.pom', r'<project><parent><groupId>org.boot</groupId><artifactId>root</artifactId><version>3.0</version></parent><groupId>org.boot</groupId><artifactId>boot-parent</artifactId><version>3.0</version><properties><java.version>17</java.version><lib.version>9.9</lib.version></properties><dependencyManagement><dependencies><dependency><groupId>org.boot</groupId><artifactId>bom</artifactId><version>${project.parent.version}</version><type>pom</type><scope>import</scope></dependency><dependency><groupId>org.boot</groupId><artifactId>web</artifactId><version>${lib.version}</version></dependency></dependencies></dependencyManagement><build><plugins><plugin><groupId>org.boot</groupId><artifactId>boot-maven-plugin</artifactId><version>${project.version}</version></plugin></plugins></build></project>')
	fixture_write(&repo, 'org/boot/root/3.0/root-3.0.pom', '<project><groupId>org.boot</groupId><artifactId>root</artifactId><version>3.0</version></project>')
	fixture_write(&repo, 'org/boot/bom/3.0/bom-3.0.pom', r'<project><properties><json.version>2.1</json.version></properties><dependencyManagement><dependencies><dependency><groupId>org.json</groupId><artifactId>json</artifactId><version>${json.version}</version></dependency><dependency><groupId>org.boot</groupId><artifactId>web</artifactId><version>0.1</version></dependency></dependencies></dependencyManagement></project>')
	fixture_write(&root, 'pom.xml', '<project><parent><groupId>org.boot</groupId><artifactId>boot-parent</artifactId><version>3.0</version><relativePath/></parent><groupId>com.example</groupId><artifactId>demo</artifactId><version>0.1-SNAPSHOT</version><dependencies><dependency><groupId>org.boot</groupId><artifactId>web</artifactId></dependency><dependency><groupId>org.json</groupId><artifactId>json</artifactId></dependency><dependency><groupId>unknown</groupId><artifactId>x</artifactId></dependency></dependencies></project>')
	wrapper_name := $if windows { 'mvnw.cmd' } $else { 'mvnw' }
	fixture_write(&root, wrapper_name, '')
	model := load_with_repo(&root, repo.clone())
	p := model.projects[0].clone()
	assert (p.java_version or { u32(0) }) == 17
	assert (p.dependencies[0].version or { '' }) == '9.9'
	assert (p.dependencies[1].version or { '' }) == '2.1'
	assert p.dependencies[2].version == none
	boot := plugin_named(&p, 'boot')
	assert (boot.version or { '' }) == '0.1-SNAPSHOT'
	assert p.command == os.join_path(root.clone(), wrapper_name)
}

fn test_folders_of_separate_builds_and_module_cycles() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'a/pom.xml', '<project><artifactId>a</artifactId><modules><module>../b</module></modules></project>')
	fixture_write(&root, 'b/pom.xml', '<project><artifactId>b</artifactId><modules><module>../a</module></modules></project>')
	fixture_write(&root, 'c/target/pom.xml', '<project><artifactId>ignored</artifactId></project>')
	model := load_with_repo(&root, none)
	assert project_names(&model) == ['a', 'b']
	assert is_maven_project(&root)
	c := os.join_path(root.clone(), 'c')
	assert !is_maven_project(&c)
}

fn test_non_utf8_pom_with_declared_encoding_is_a_build() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	text := '<?xml version="1.0" encoding="GBK"?><project><groupId>g</groupId><artifactId>应用</artifactId><version>1</version><name>演示</name></project>'
	bytes := iconv.vstring_to_encoding(text, 'GBK') or { panic(err) }
	path := os.join_path(root.clone(), 'pom.xml')
	os.write_file_array(path, bytes) or { panic(err) }
	model := load_with_repo(&root, none)
	assert model.projects.len == 1
	assert model.projects[0].artifact_id == '应用' && model.projects[0].display_name == '演示'
	assert is_maven_project(&root)
}

fn test_aggregate_pom_in_src_is_a_build() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'src/pom.xml', '<project><artifactId>parent</artifactId><modules><module>app</module></modules></project>')
	fixture_write(&root, 'src/app/pom.xml', '<project><artifactId>app</artifactId></project>')
	model := load_with_repo(&root, none)
	assert project_names(&model) == ['parent', 'app']
	assert is_maven_project(&root)
}

fn test_property_interpolation() {
	props := {
		'a':               r'${b}-x'
		'b':               '1'
		'project.version': '2'
		'self':            r'${self}'
	}
	value := r'v${a}/${pom.version}/${missing}/${'
	assert interpolate(&value, &props) == r'v1-x/2/${missing}/${'
	self := r'${self}'
	assert interpolate(&self, &props) == self
}

fn test_prefixes() {
	for pair in [['maven-surefire-plugin', 'surefire'], ['spring-boot-maven-plugin', 'spring-boot'],
		['frontend-plugin', 'frontend'], ['odd', 'odd']] {
		assert goal_prefix(&pair[0]) == pair[1]
	}
}

fn test_effective_pom_projects() {
	text := '<projects><project><parent><groupId>demo</groupId><artifactId>p</artifactId></parent><artifactId>core</artifactId><dependencies><dependency><groupId>j</groupId><artifactId>junit</artifactId><version>5</version><scope>test</scope></dependency></dependencies><build><plugins><plugin><artifactId>maven-clean-plugin</artifactId><version>3.2.0</version><executions><execution><goals><goal>clean</goal></goals></execution></executions></plugin></plugins></build></project><project><groupId>demo</groupId><artifactId>p</artifactId></project></projects>'
	projects := parse_effective_pom(&text)
	assert projects.len == 2 && projects[0].key == 'demo:core' && projects[1].key == 'demo:p'
	assert projects[0].plugins[0].prefix == 'clean'
	assert (projects[0].plugins[0].version or { '' }) == '3.2.0'
	assert projects[0].plugins[0].goals == ['clean', 'help']
	assert projects[0].dependencies[0].artifact_id == 'junit' && projects[0].dependencies[0].scope == 'test'
}

fn test_dependency_tree_output() {
	text := '[INFO] --- dependency:3.7.0:tree (default-cli) @ parent ---\n[INFO] demo:parent:pom:1\n[INFO]\n[INFO] --- dependency:3.7.0:tree (default-cli) @ core ---\n[INFO] demo:core:jar:1\n[INFO] +- org:junit:jar:5:test\n[INFO] |  +- org:api:jar:5:test\n[INFO] |  |  \\- org:opentest:jar:1:test\n[INFO] |  \\- org:engine:jar:5:test\n[INFO] \\- com.x:native:jar:linux:1:compile (optional)\n[INFO] --- dependency:3.10.0:tree (default-cli) @ app ---\n[INFO] Loaded 74 prefixes\n[INFO] demo:app:jar:1\n[INFO] \\- demo:core:jar:1:compile'
	trees := parse_dependency_tree(&text)
	assert trees.len == 3 && trees[0].dependencies.len == 0
	assert trees[1].key == 'demo:core'
	core := trees[1].dependencies.clone()
	assert core.len == 2 && core[0].children.len == 2
	assert core[0].children[0].children[0].artifact_id == 'opentest'
	assert (core[1].classifier or { '' }) == 'linux' && core[1].optional
	assert trees[2].dependencies[0].scope == 'compile'
}

fn test_verbose_dependency_tree_output() {
	text := $embed_file('fixtures/dependency-tree-verbose.txt').to_string()
	trees := parse_dependency_tree(&text)
	assert trees.len == 1 && trees[0].key == 'demo:conflict-demo'
	deps := trees[0].dependencies.clone()
	assert deps.len == 6
	for d in deps {
		assert d.resolved()
	}
	lang := deps[2].children[0].clone()
	assert lang.artifact_id == 'commons-lang3' && (lang.omitted or { Omission.cycle }) == .conflict
	assert (lang.conflict_with or { '' }) == '3.12.0'
	logging := deps[2].children[2].clone()
	assert (logging.version or { '' }) == '1.2' && (logging.managed_from or { '' }) == '1.3.0' && logging.resolved()
	assert (deps[4].children[2].conflict_with or { '' }) == '32.1.3-jre'
	assert (deps[5].children[0].omitted or { Omission.cycle }) == .duplicate
	assert deps[1].children[0].resolved()
}

struct VerboseCase {
	text     string
	omitted  ?Omission
	winner   ?string
	managed  ?string
	optional bool
}

fn test_verbose_annotations() {
	cases := [
		VerboseCase{'(g:a:jar:1:compile - omitted for cycle)', .cycle, none, none, false},
		VerboseCase{'(g:a:jar:1:compile - version managed from 0.9; omitted for duplicate)', .duplicate, none, '0.9', false},
		VerboseCase{'g:a:jar:1:compile (optional)', none, none, none, true},
		VerboseCase{'(g:a:jar:1:runtime (optional) - omitted for conflict with 2)', .conflict, '2', none, true},
		VerboseCase{'(g:a:jar:1:compile - scope updated from runtime; omitted for duplicate)', .duplicate, none, none, false},
		VerboseCase{'g:a:jar:1:compile (version managed from 0.9; scope managed from runtime)', none, none, '0.9', false},
	]
	for c in cases {
		d := parse_coords(&c.text) or { panic('bad coords') }
		assert d.omitted == c.omitted && d.conflict_with == c.winner && d.managed_from == c.managed && d.optional == c.optional
		assert d.group_id == 'g' && (d.version or { '' }) == '1'
	}
}

fn test_a_property_reference_finds_its_definition_in_the_same_pom() {
	text := child_header + r'<properties><example.version>1.2.3</example.version></properties><version>${example.version}</version></project>'
	path := '/nonexistent/openidea/pom.xml'
	found := goto_declaration(&text, &path, click_at(&text, r'${example.version}'), none) or { panic('property missing') }
	assert found.kind == .property && found.label == 'example.version' && found.path == path
	start := text.index('<example.version>') or { panic('fixture') }
	end := (text.index('</example.version>') or { panic('fixture') }) + '</example.version>'.len
	assert found.range == Range{pos_at(&text, start), pos_at(&text, end)}
}

fn test_a_custom_project_property_is_found_like_a_plain_one() {
	text := child_header + r'<properties><project.port>8001</project.port></properties><version>${project.port}</version></project>'
	path := '/nonexistent/openidea/pom.xml'
	found := goto_declaration(&text, &path, click_at(&text, r'${project.port}'), none) or { panic('property missing') }
	assert found.kind == .property && found.label == 'project.port' && found.path == path
	start := text.index('<project.port>') or { panic('fixture') }
	assert found.range.start == pos_at(&text, start)
	unknown := text.replace(r'${project.port}', r'${project.basedir}')
	assert goto_declaration(&unknown, &path, click_at(&unknown, r'${project.basedir}'), none) == none
}

fn test_the_bare_builtin_shorthand_resolves_to_the_coordinate_and_a_custom_property_wins() {
	text := child_header + r'<properties><groupId>custom</groupId></properties><description>${artifactId}-${groupId} docs</description></project>'
	path := '/nonexistent/openidea/pom.xml'
	builtin := goto_declaration(&text, &path, click_at(&text, r'${artifactId}'), none) or { panic('builtin missing') }
	assert builtin.range.start == click_at(&text, '<artifactId>app')
	custom := goto_declaration(&text, &path, click_at(&text, 'groupId} docs'), none) or { panic('property missing') }
	assert custom.label == 'groupId' && custom.range.start == click_at(&text, '<groupId>custom')
}

fn test_an_inherited_property_reference_finds_its_definition_in_the_parent_pom() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '<properties><example.version>1.2.3</example.version></properties></project>'
	child := child_header + r'<description>${example.version}</description></project>'
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, r'${example.version}'), none) or { panic('inherited property missing') }
	assert found.kind == .property && found.path == os.join_path(root.clone(), 'pom.xml')
	assert found.range.start == click_at(&parent, '<example.version>')
}

fn test_a_child_property_wins_over_the_parent_s_definition() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '<properties><example.version>1.0</example.version></properties></project>'
	child := child_header + r'<properties><example.version>2.0</example.version></properties><description>${example.version}</description></project>'
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, r'${example.version}'), none) or { panic('child property missing') }
	assert found.path == path && found.range.start == click_at(&child, '<example.version>')
	name := 'example.version'
	assert (property_declaration(&path, &name, none) or { panic('external resource lookup') }).path == path
}

fn managed_dep(artifact string, version string, classifier string) string {
	v := if version == '' { '' } else { '<version>' + version + '</version>' }
	c := if classifier == '' { '' } else { '<classifier>' + classifier + '</classifier>' }
	return '<dependency><groupId>com.example</groupId><artifactId>' + artifact + '</artifactId>' + v + c + '</dependency>'
}

fn parent_managing(body string) string {
	return parent_header + '<dependencyManagement><dependencies>' + body + '</dependencies></dependencyManagement></project>'
}

fn child_using(body string) string {
	return child_header + '<dependencies>' + body + '</dependencies></project>'
}

fn test_a_managed_dependency_reference_finds_the_managing_declaration_in_the_parent() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_managing(managed_dep('example-lib', '1.2.3', ''))
	child := child_using(managed_dep('example-lib', '', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, '<artifactId>example-lib'), none) or { panic('management missing') }
	assert found.kind == .managed_dependency && found.label == 'com.example:example-lib'
	assert found.path == os.join_path(root.clone(), 'pom.xml')
	assert found.range.start == click_at(&parent, '<artifactId>example-lib')
}

fn test_a_managed_plugin_reference_finds_the_managing_declaration_in_the_parent() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '<build><pluginManagement><plugins><plugin><artifactId>maven-compiler-plugin</artifactId><version>3.13.0</version></plugin></plugins></pluginManagement></build></project>'
	child := child_header + '<build><plugins><plugin><artifactId>maven-compiler-plugin</artifactId></plugin></plugins></build></project>'
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, '<artifactId>maven-compiler-plugin'), none) or { panic('plugin management missing') }
	assert found.kind == .managed_plugin && found.label == 'org.apache.maven.plugins:maven-compiler-plugin'
	assert found.path == os.join_path(root.clone(), 'pom.xml')
}

fn test_an_inherited_property_is_found_in_a_parent_pom_of_the_local_repository() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	repo := os.join_path(root.clone(), 'repo')
	parent := parent_header + '<properties><example.version>1.2.3</example.version></properties></project>'
	fixture_write(&repo, 'com/example/parent/1.0/parent-1.0.pom', parent.clone())
	child := child_header + r'<description>${example.version}</description></project>'
	fixture_write(&root, 'app/pom.xml', child.clone())
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, r'${example.version}'), repo.clone()) or { panic('repository property missing') }
	assert found.path == os.join_path(repo.clone(), 'com', 'example', 'parent', '1.0', 'parent-1.0.pom')
	assert found.range.start == click_at(&parent, '<example.version>')
}

fn test_project_version_resolves_to_the_first_pom_declaring_its_own_version() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '</project>'
	child := child_header + r'<description>${project.version}</description></project>'
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration(&child, &path, click_at(&child, r'${project.version}'), none) or { panic('project version missing') }
	assert found.path == os.join_path(root.clone(), 'pom.xml') && found.range.start == click_at(&parent, '<version>')
}

fn test_clicks_without_a_resolvable_declaration_find_nothing() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_managing(managed_dep('managed-lib', '1.0', ''))
	child := child_using(managed_dep('direct-lib', r'${missing.key}', '') + managed_dep('other-lib', '2.0', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	assert goto_declaration(&child, &path, click_at(&child, r'${missing.key}'), none) == none
	assert goto_declaration(&child, &path, click_at(&child, '<artifactId>other-lib'), none) == none
	parent_path := os.join_path(root.clone(), 'pom.xml')
	assert goto_declaration(&parent, &parent_path, click_at(&parent, '<artifactId>managed-lib'), none) == none
	assert goto_declaration(&child, &path, Pos{ line: 999 }, none) == none
	empty := '<project></project>'
	assert goto_declaration(&empty, &path, Pos{ col: 3 }, none) == none
}

fn test_an_explicit_version_never_falls_back_to_management() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_managing(managed_dep('lib', '1.0', ''))
	child := child_using(managed_dep('lib', '2.0', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	assert goto_declaration(&child, &path, click_at(&child, 'lib</artifactId>'), none) == none
}

fn test_a_jdk_profile_controls_both_the_management_target_and_version() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + r'<profiles><profile><id>jdk8</id><activation><activeByDefault>true</activeByDefault></activation><properties><managed.version>1.8</managed.version></properties><dependencyManagement><dependencies>' + managed_dep('lib', r'${managed.version}', '') + r'</dependencies></dependencyManagement></profile><profile><id>jdk21</id><activation><jdk>21</jdk></activation><properties><managed.version>21.0</managed.version></properties><dependencyManagement><dependencies>' + managed_dep('lib', r'${managed.version}', '') + '</dependencies></dependencyManagement></profile></profiles></project>'
	child := child_using(managed_dep('lib', '', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	v21 := managed_declarations_with(&child, &path, PomNavigationOptions{ jdk_version: 21 }, empty_modules)
	v8 := managed_declarations_with(&child, &path, PomNavigationOptions{ jdk_version: 8 }, empty_modules)
	selected := managed_declarations_with(&child, &path, PomNavigationOptions{ profiles: ['jdk21'] }, empty_modules)
	assert v21.len == 1 && (v21[0].version or { '' }) == '21.0'
	assert (v8[0].version or { '' }) == '1.8' && (selected[0].version or { '' }) == '21.0'
}

fn test_jdk_profile_activation_supports_ranges_and_negation() {
	for spec in ['21', '[17,)', '[21,21]'] {
		assert jdk_matches(&spec, 21)
	}
	for spec in ['1.8', '![17,)'] {
		assert jdk_matches(&spec, 8)
	}
	exclusive := '[17,21)'
	assert !jdk_matches(&exclusive, 21)
	unknown := '21'
	assert !jdk_matches(&unknown, none)
}

fn test_jdk_activated_profiles_contribute_modules_to_the_build_model() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><artifactId>root</artifactId><profiles><profile><id>jdk21</id><activation><jdk>21</jdk></activation><modules><module>jdk21</module></modules></profile></profiles></project>')
	fixture_write(&root, 'jdk21/pom.xml', '<project><artifactId>jdk21</artifactId></project>')
	off := load_with_linked_jdk(&root, none, &[]string{}, 17, &[]string{})
	on := load_with_linked_jdk(&root, none, &[]string{}, 21, &[]string{})
	assert project_names(&off) == ['root']
	assert project_names(&on) == ['root', 'jdk21']
}

fn test_a_module_is_matched_by_group_artifact_and_version() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '</project>'
	child := child_using(managed_dep('core', '1.0', ''))
	write_parent_child(&root, &parent, &child)
	fixture_write(&root, 'core-v1/pom.xml', '<project><artifactId>core</artifactId><version>1.0</version></project>')
	fixture_write(&root, 'core-v2/pom.xml', '<project><artifactId>core</artifactId><version>2.0</version></project>')
	v1 := os.join_path(root.clone(), 'core-v1', 'pom.xml')
	v2 := os.join_path(root.clone(), 'core-v2', 'pom.xml')
	modules := [ModulePom{'com.example', 'core', '2.0', v2.clone()},
		ModulePom{'com.example', 'core', '1.0', v1.clone()}]
	loader := fn [modules] () []ModulePom { return modules.clone() }
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	found := goto_declaration_in(&child, &path, click_at(&child, 'core</artifactId>'), none, loader) or { panic('module missing') }
	assert found.path == v1 && found.kind == .artifact_pom
}

fn test_a_managed_reactor_module_opens_its_pom_and_keeps_a_management_gutter() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_managing(managed_dep('core', '2.0', ''))
	child := child_using(managed_dep('core', '', ''))
	write_parent_child(&root, &parent, &child)
	fixture_write(&root, 'core/pom.xml', '<project><artifactId>core</artifactId><version>2.0</version></project>')
	core := os.join_path(root.clone(), 'core', 'pom.xml')
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	modules := [ModulePom{'com.example', 'core', '2.0', core.clone()}]
	loader := fn [modules] () []ModulePom { return modules.clone() }
	found := goto_declaration_in(&child, &path, click_at(&child, 'core</artifactId>'), none, loader) or { panic('managed module missing') }
	assert found.path == core && found.kind == .artifact_pom
	links := managed_declarations(&child, &path, none, empty_modules)
	assert links.len == 1 && (links[0].version or { '' }) == '2.0'
	assert links[0].target.path == os.join_path(root.clone(), 'pom.xml') && links[0].target.kind == .managed_dependency
}

fn test_a_parent_module_in_the_workspace_wins_over_its_installed_pom() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := '<project><groupId>com.example</groupId><artifactId>parent</artifactId><version>1.0</version></project>'
	child := '<project><parent><groupId>com.example</groupId><artifactId>parent</artifactId><version>1.0</version><relativePath/></parent><artifactId>app</artifactId></project>'
	fixture_write(&root, 'parent/pom.xml', parent.clone())
	fixture_write(&root, 'app/pom.xml', child.clone())
	parent_path := os.join_path(root.clone(), 'parent', 'pom.xml')
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	modules := [ModulePom{'com.example', 'parent', '1.0', parent_path.clone()}]
	loader := fn [modules] () []ModulePom { return modules.clone() }
	found := goto_declaration_in(&child, &path, click_at(&child, 'parent</artifactId>'), none, loader) or { panic('workspace parent missing') }
	assert found.path == parent_path && found.range.start == click_at(&parent, '<artifactId>')
}

fn test_management_matches_the_classifier_that_actually_controls_the_version() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '<properties><active.classifier>jdk21</active.classifier></properties><dependencyManagement><dependencies>' + managed_dep('api', '8.0', 'jdk8') + '\n' + managed_dep('api', '21.0', 'jdk21') + '</dependencies></dependencyManagement></project>'
	child := child_using(managed_dep('api', '', r'${active.classifier}'))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	links := managed_declarations(&child, &path, none, empty_modules)
	assert links.len == 1 && (links[0].version or { '' }) == '21.0'
	index := parent.last_index('<artifactId>api') or { panic('fixture') }
	assert links[0].target.range.start == pos_at(&parent, index)
}

fn import_bom(artifact string, version string) string {
	v := if version == '' { '' } else { '<version>' + version + '</version>' }
	return '<dependency><groupId>com.example</groupId><artifactId>' + artifact + '</artifactId>' + v + '<type>pom</type><scope>import</scope></dependency>'
}

fn test_an_imported_bom_supplies_the_gutter_target_and_version() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	repo := os.join_path(root.clone(), 'repo')
	bom := r'<project><groupId>com.example</groupId><artifactId>platform-bom</artifactId><version>1.0</version><properties><managed.version>2.3</managed.version></properties><dependencyManagement><dependencies>' + managed_dep('bom-lib', r'${managed.version}', '') + '</dependencies></dependencyManagement></project>'
	fixture_write(&repo, 'com/example/platform-bom/1.0/platform-bom-1.0.pom', bom.clone())
	parent := parent_managing(import_bom('platform-bom', '1.0'))
	child := child_using(managed_dep('bom-lib', '', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	links := managed_declarations(&child, &path, repo.clone(), empty_modules)
	assert links.len == 1 && (links[0].version or { '' }) == '2.3'
	assert links[0].target.path == os.join_path(repo.clone(), 'com', 'example', 'platform-bom', '1.0', 'platform-bom-1.0.pom')
	assert links[0].target.range.start == click_at(&bom, '<artifactId>bom-lib')
}

fn test_an_import_without_a_version_does_not_hide_the_next_bom() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	repo := os.join_path(root.clone(), 'repo')
	bom := parent_managing(managed_dep('lib', '3.0', ''))
	fixture_write(&repo, 'com/example/platform-bom/1.0/platform-bom-1.0.pom', bom)
	parent := parent_managing(import_bom('unversioned-bom', '') + import_bom('platform-bom', '1.0'))
	child := child_using(managed_dep('lib', '', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	links := managed_declarations(&child, &path, repo.clone(), empty_modules)
	assert links.len == 1 && (links[0].version or { '' }) == '3.0'
}

fn test_a_workspace_bom_wins_over_an_installed_copy() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	repo := os.join_path(root.clone(), 'repo')
	fixture_write(&repo, 'com/example/platform-bom/1.0/platform-bom-1.0.pom', parent_managing(managed_dep('lib', '1.0', '')))
	fixture_write(&root, 'platform-bom/pom.xml', parent_managing(managed_dep('lib', '2.0', '')))
	workspace := os.join_path(root.clone(), 'platform-bom', 'pom.xml')
	parent := parent_managing(import_bom('platform-bom', '1.0'))
	child := child_using(managed_dep('lib', '', ''))
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	modules := [ModulePom{'com.example', 'platform-bom', '1.0', workspace.clone()}]
	loader := fn [modules] () []ModulePom { return modules.clone() }
	links := managed_declarations(&child, &path, repo.clone(), loader)
	assert links.len == 1 && (links[0].version or { '' }) == '2.0' && links[0].target.path == workspace
}

fn test_gutter_links_cover_unversioned_dependencies_and_plugins_only() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	parent := parent_header + '<dependencyManagement><dependencies>' + managed_dep('managed-lib', '1.0', '') + '</dependencies></dependencyManagement><build><pluginManagement><plugins><plugin><groupId>com.example</groupId><artifactId>builder</artifactId><version>2.0</version></plugin></plugins></pluginManagement></build></project>'
	child := child_header + '<properties><own.version>3.0</own.version></properties>\n<dependencies>\n' + managed_dep('managed-lib', '', '') + '\n' + managed_dep('explicit-lib', '3.0', '') + '\n' + managed_dep('property-lib', r'${own.version}', '') + '\n</dependencies>\n<build><plugins>\n<plugin><groupId>com.example</groupId><artifactId>builder</artifactId></plugin>\n</plugins></build></project>'
	write_parent_child(&root, &parent, &child)
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	links := managed_declarations(&child, &path, none, empty_modules)
	assert links.len == 2 && (links[0].version or { '' }) == '1.0' && (links[1].version or { '' }) == '2.0'
	assert links[0].line < links[1].line
	assert links[0].target.kind == .managed_dependency && links[1].target.kind == .managed_plugin
}

fn test_artifacts_go_to_their_own_pom_in_the_project_or_the_local_repository() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	repo := os.join_path(root.clone(), 'repo')
	bom := '<project><groupId>com.example</groupId><artifactId>platform-bom</artifactId></project>'
	fixture_write(&repo, 'com/example/platform-bom/1.0/platform-bom-1.0.pom', bom.clone())
	parent := parent_managing(import_bom('platform-bom', '1.0'))
	child := child_using(managed_dep('core', '1.0', ''))
	write_parent_child(&root, &parent, &child)
	fixture_write(&root, 'core/pom.xml', '<project><artifactId>core</artifactId></project>')
	core := os.join_path(root.clone(), 'core', 'pom.xml')
	parent_path := os.join_path(root.clone(), 'pom.xml')
	bom_found := goto_declaration_in(&parent, &parent_path, click_at(&parent, 'platform-bom</artifactId>'), repo.clone(), empty_modules) or { panic('BOM artifact missing') }
	assert bom_found.kind == .artifact_pom && bom_found.path.ends_with('platform-bom-1.0.pom')
	assert bom_found.range.start == click_at(&bom, '<artifactId>')
	path := os.join_path(root.clone(), 'app', 'pom.xml')
	modules := [ModulePom{'com.example', 'core', '1.0', core.clone()}]
	loader := fn [modules] () []ModulePom { return modules.clone() }
	found := goto_declaration_in(&child, &path, click_at(&child, 'core</artifactId>'), repo.clone(), loader) or { panic('core artifact missing') }
	assert found.path == core && found.label == 'com.example:core'
	parent_found := goto_declaration_in(&child, &path, click_at(&child, 'parent</artifactId>'), repo.clone(), empty_modules) or { panic('parent artifact missing') }
	assert parent_found.path == parent_path && parent_found.kind == .artifact_pom
}

fn test_a_property_reference_after_non_ascii_text_is_still_found() {
	text := child_header + r'<properties><!-- Версия сборки: сборка 2026 --><example.version>1.2.3</example.version></properties><description>😀 Проверка: ${example.version}</description></project>'
	path := '/nonexistent/openidea/pom.xml'
	click := click_at(&text, r'${example.version}')
	found := goto_declaration(&text, &path, click, none) or { panic('unicode property missing') }
	assert found.kind == .property && found.path == path
	assert offset_at(&text, click) == (text.index(r'${example.version}') or { -1 })
	assert pos_at(&text, offset_at(&text, click)) == click
}

fn test_excludes_reactor_modules_and_profiles_but_keeps_other_roots() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'a/pom.xml', '<project><artifactId>a</artifactId><modules><module>child</module><module>../shared</module></modules><profiles><profile><id>only-a</id></profile></profiles></project>')
	for name in ['a/child', 'shared', 'b'] {
		fixture_write(&root, name + '/pom.xml', '<project><artifactId>' + name + '</artifactId></project>')
	}
	original := load_with_repo(&root, none)
	settings := MavenSettings{ unlinked_projects: ['./a/pom.xml'] }
	unlinked := unlinked_from_model(&original, &settings)
	for name in ['a/child/pom.xml', 'shared/pom.xml', 'a/../shared/pom.xml'] {
		assert unlinked.contains(&name)
	}
	b := 'b/pom.xml'
	assert !unlinked.contains(&b)
	mut filtered := original.clone()
	unlinked.filter(mut filtered)
	assert project_names(&filtered) == ['b'] && filtered.profiles.len == 0
	mut restored := original.clone()
	empty := unlinked_from_model(&original, &MavenSettings{})
	empty.filter(mut restored)
	assert restored == original
}

fn test_language_server_imports_reactor_modules_individually_once_one_is_unlinked() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'r/pom.xml', '<project><artifactId>r</artifactId><modules><module>x</module><module>y</module><module>z</module></modules></project>')
	fixture_write(&root, 'r/y/pom.xml', '<project><artifactId>y</artifactId><modules><module>y1</module><module>y2</module></modules></project>')
	for name in ['r/x', 'r/y/y1', 'r/y/y2', 'r/z', 'other'] {
		fixture_write(&root, name + '/pom.xml', '<project><artifactId>' + name + '</artifactId></project>')
	}
	model := load_with_repo(&root, none)
	for excluded in [[]string{}, ['other/pom.xml'], ['r/pom.xml']] {
		state := unlinked_from_model(&model, &MavenSettings{ unlinked_projects: excluded.clone() })
		assert state.import_poms(&model) == none
	}
	for excluded in ['r/y/y1/pom.xml', './r/y/pom.xml'] {
		state := unlinked_from_model(&model, &MavenSettings{ unlinked_projects: [excluded.clone()] })
		mut poms := state.import_poms(&model) or { panic('individual imports needed') }
		poms.sort()
		expected := if excluded.starts_with('./') {
			['other/pom.xml', 'r/x/pom.xml', 'r/z/pom.xml']
		} else {
			['other/pom.xml', 'r/x/pom.xml', 'r/y/y2/pom.xml', 'r/z/pom.xml']
		}
		assert poms == expected
	}
}

fn test_child_module_inherits_parent_declared_plugin_prefix_and_coordinates() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	fixture_write(&root, 'pom.xml', '<project><groupId>com.example</groupId><artifactId>parent</artifactId><version>1.0.0-SNAPSHOT</version><modules><module>child</module></modules><build><plugins><plugin><groupId>io.spring.javaformat</groupId><artifactId>spring-javaformat-maven-plugin</artifactId><version>0.0.38</version></plugin></plugins></build></project>')
	fixture_write(&root, 'child/pom.xml', '<project><parent><groupId>com.example</groupId><artifactId>parent</artifactId><version>1.0.0-SNAPSHOT</version></parent><artifactId>child</artifactId></project>')
	model := load_with_repo(&root, none)
	assert model.projects.len == 2
	for project in model.projects {
		p := plugin_named(&project, 'spring-javaformat')
		assert p.group_id == 'io.spring.javaformat' && p.artifact_id == 'spring-javaformat-maven-plugin'
		assert (p.version or { '' }) == '0.0.38'
	}
}

fn test_reactor_cache_tracks_modules_profiles_and_same_size_edits() {
	root := fixture_dir()
	defer { os.rmdir_all(root.clone()) or {} }
	a := os.join_path(root.clone(), 'A')
	b := os.join_path(root.clone(), 'B')
	c := os.join_path(root.clone(), 'C')
	fixture_write(&a, 'pom.xml', '<project><artifactId>a</artifactId><modules><module>../B</module></modules></project>')
	fixture_write(&b, 'pom.xml', '<project><artifactId>b</artifactId><modules><module>../A</module></modules></project>')
	fixture_write(&c, 'pom.xml', '<project><artifactId>c</artifactId></project>')
	mut cache := Cache{}
	assert cache.reactor_external_dirs(&a, &[]string{}, &[]string{}) == [b.clone()]
	assert cache.reactor_member_dirs(&a, &[]string{}) == [a.clone(), b.clone()]
	pom := os.join_path(a.clone(), 'pom.xml')
	before := file_stamp(&pom)
	fixture_write(&a, 'pom.xml', '<project><artifactId>a</artifactId><modules><module>../C</module></modules></project>')
	after := file_stamp(&pom)
	assert before.size == after.size
	assert cache.reactor_external_dirs(&a, &[]string{}, &[]string{}) == [c.clone()]
	assert cache.reactor_external_dirs(&a, &[]string{}, &[os.join_path(c.clone(), 'pom.xml')]).len == 0
}

fn test_settings_profiles_preserve_disabled_choices() {
	s := MavenSettings{ active_profiles: ' dev, prod, !dev, prod, -test, test ' }
	assert s.profiles() == ['prod', '!dev', '-test']
}
