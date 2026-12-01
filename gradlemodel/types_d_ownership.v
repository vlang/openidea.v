module gradlemodel

pub const settings_files = ['settings.gradle.kts', 'settings.gradle']
pub const build_files_names = ['build.gradle.kts', 'build.gradle']

pub struct GradleModel {
pub mut:
	dir          string
	projects     []GradleProject
	java_version ?u32 @[json: 'javaVersion']
	command      string
	env          map[string]string
	synced_at    ?f64 @[json: 'syncedAt']
	stale        bool
	sync_error   ?string @[json: 'syncError']
}

pub struct GradleProject {
pub mut:
	path                      string
	name                      string
	dir                       string
	build_file                ?string @[json: 'buildFile']
	tasks                     []GradleTask
	resolvable_configurations ?[]string @[json: 'resolvableConfigurations']
	build                     ?string
}

pub struct GradleTask {
pub:
	name        string
	group       string
	description ?string
}

pub struct Settings {
pub mut:
	name     ?string
	includes []string
	dirs     map[string]string
}

pub struct ReportedProject {
pub:
	path                      string              @[required]
	dir                       string              @[required]
	build_dir                 ?string             @[json: 'buildDir']
	source_sets               []ReportedSourceSet @[json: 'sourceSets']
	resolvable_configurations ?[]string           @[json: 'resolvableConfigurations']
	java                      ?u32
	build                     ?string
}

pub struct ReportedSourceSet {
pub:
	name      string @[required]
	test      bool   @[required]
	src       []string
	res       []string
	processed ?ProcessedResources @[omitempty]
}

pub struct ProcessedResources {
pub:
	task string @[required]
	dir  string @[required]
}

pub enum ReportedRoot {
	source
	test
	resources
	test_resources
	excluded
}

pub struct SourceRoot {
pub:
	dir     string
	kind    ReportedRoot
	project string
}

pub struct ProjectTask {
pub:
	project string
	task    GradleTask
}

pub struct Dependency {
pub:
	group    string
	artifact string
	version  string
}

pub struct Script {
pub:
	path string
	text string
}
