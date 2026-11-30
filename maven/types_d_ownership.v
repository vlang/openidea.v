module maven

// Source: crates/ide-build/src/maven.rs. All collections own their contents;
// references borrow them and IClone supplies independent copies at Rust clone sites.
pub const local_repo_tracking_arg = '-Daether.enhancedLocalRepository.trackingFilename=openidea.repositories'
pub const lifecycle = ['clean', 'validate', 'compile', 'test', 'package', 'verify', 'install',
	'site', 'deploy']
const max_parent_depth = 10
const max_projects = 1000

pub struct MavenModel implements IClone {
pub mut:
	projects   []MavenProject
	profiles   []MavenProfile
	synced_at  ?f64 @[json: 'syncedAt']
	stale      bool
	sync_error ?string @[json: 'syncError']
}

pub struct MavenProject implements IClone {
pub mut:
	project_root ?string @[json: 'projectRoot']
	pom          string
	dir          string
	group_id     string @[json: 'groupId']
	artifact_id  string @[json: 'artifactId']
	version      string
	packaging    string
	display_name string @[json: 'displayName']
	parent       ?string
	modules      []string
	aggregated   bool
	plugins      []MavenPlugin
	dependencies []MavenDependency
	profiles     []string
	java_version ?u32 @[json: 'javaVersion']
	command      string
	options      []string
	env          map[string]string
}

pub fn (p &MavenProject) key() string { return p.group_id + ':' + p.artifact_id }

pub struct MavenPlugin implements IClone {
pub mut:
	group_id    string @[json: 'groupId']
	artifact_id string @[json: 'artifactId']
	version     ?string
	prefix      string
	goals       []string
}

pub struct MavenDependency implements IClone {
pub mut:
	group_id      string @[json: 'groupId']
	artifact_id   string @[json: 'artifactId']
	version       ?string
	kind          string @[json: 'type']
	classifier    ?string
	scope         string
	optional      bool
	children      []MavenDependency
	omitted       ?Omission
	conflict_with ?string @[json: 'conflictWith']
	managed_from  ?string @[json: 'managedFrom']
}

pub fn (d &MavenDependency) resolved() bool { return d.omitted == none }

pub enum Omission {
	duplicate
	conflict
	cycle
}

pub struct MavenProfile implements IClone {
pub mut:
	project_root      ?string @[json: 'projectRoot']
	id                string
	active_by_default bool @[json: 'activeByDefault']
}

struct ParentRef implements IClone {
mut:
	group_id      string
	artifact_id   string
	version       string
	relative_path ?string
}

struct RawDep implements IClone {
mut:
	group_id    string
	artifact_id string
	version     ?string
	kind        ?string
	classifier  ?string
	scope       ?string
	optional    bool
}

fn (d &RawDep) key() string {
	return d.group_id + ':' + d.artifact_id + ':' + opt_text(d.copy_kind(), 'jar') + ':' + opt_text(d.copy_classifier(), '')
}

struct RawPlugin implements IClone {
mut:
	group_id    string
	artifact_id string
	version     ?string
	goals       []string
}

fn (p &RawPlugin) key() string { return p.group_id + ':' + p.artifact_id }

struct Property implements IClone {
	key   string
	value string
}

struct ProfileChoice implements IClone {
	id     string
	active bool
}

struct RawProfile implements IClone {
mut:
	id                string
	active_by_default bool
	activation_jdk    ?string
	modules           []string
	properties        []Property
	deps              []RawDep
	managed           []RawDep
	plugins           []RawPlugin
	managed_plugins   []RawPlugin
}

struct RawPom implements IClone {
mut:
	group_id         ?string
	artifact_id      string
	version          ?string
	packaging        ?string
	name             ?string
	parent           ?ParentRef
	properties       []Property
	modules          []string
	deps             []RawDep
	managed          []RawDep
	plugins          []RawPlugin
	managed_plugins  []RawPlugin
	profiles         []RawProfile
	compiler_release ?string
}

struct Inherited implements IClone {
mut:
	group_id         ?string
	version          ?string
	properties       []Property
	deps             []RawDep
	managed          []RawDep
	plugins          []RawPlugin
	managed_plugins  []RawPlugin
	compiler_release ?string
	profiles         []ProfileChoice
}

struct CachedPom implements IClone {
	value ?RawPom
}

struct Resolver {
	local_repo  ?string
	profiles    []string
	jdk_version ?u32
mut:
	poms     map[string]CachedPom
	contexts map[string]Inherited
}

pub struct MavenSettings implements IClone {
pub mut:
	user_settings     string
	active_profiles   string
	linked_projects   []string
	unlinked_projects []string
}

// The subset of ide_core::settings::MavenSettings consumed by this file.
pub fn (s &MavenSettings) profiles() []string {
	mut values := []string{}
	mut disabled := []string{}
	for raw in s.active_profiles.split(',') {
		value := raw.trim_space()
		if value == '' || value in values { continue }
		values << value.clone()
		if value.starts_with('!') || value.starts_with('-') { disabled << value[1..] }
	}
	mut out := []string{}
	for value in values { if value !in disabled { out << value.clone() } }
	return out
}

pub struct Pos {
pub:
	line u32
	col  u32
}

pub struct Range {
pub:
	start Pos
	end   Pos
}

pub enum PomGotoKind {
	property
	managed_dependency  @[json: 'managedDependency']
	managed_plugin      @[json: 'managedPlugin']
	artifact_pom        @[json: 'artifactPom']
}

pub struct PomGoto implements IClone {
pub:
	path  string
	range Range
	kind  PomGotoKind
	label string
}

pub struct PomManagedDeclaration implements IClone {
pub:
	line    u32
	version ?string
	target  PomGoto
}

pub struct PomNavigationOptions implements IClone {
pub:
	local_repo  ?string
	profiles    []string
	jdk_version ?u32
}

pub struct ModulePom implements IClone {
pub:
	group_id    string
	artifact_id string
	version     string
	pom         string
}

struct DependencyKey implements IClone {
	group_id    string
	artifact_id string
	kind        string
	classifier  string
}

fn (k &DependencyKey) label() string { return k.group_id + ':' + k.artifact_id }

struct ManagedDeclaration implements IClone {
	target  PomGoto
	version ?string
}

pub struct EffectiveProject implements IClone {
pub:
	key          string
	plugins      []MavenPlugin
	dependencies []MavenDependency
}

pub struct DependencyTree implements IClone {
pub:
	key string
pub mut:
	dependencies []MavenDependency
}

struct ParentPom implements IClone {
	path string
	text string
}

struct PropertyRef implements IClone {
	name  string
	start int
	end   int
}

struct FileStamp {
	exists   bool
	modified i64
	size     u64
}

struct StampedFile implements IClone {
	path  string
	stamp FileStamp
}

struct ReactorScan implements IClone {
mut:
	stamps  []StampedFile
	dirs    []string
	members []string
}

struct ReactorMemo implements IClone {
	root     string
	profiles []string
	unlinked []string
	scan     ReactorScan
}

// The Rust static caches become explicitly owned reusable state. A caller may
// keep one Cache per workspace and borrow it exclusively on a worker thread.
pub struct Cache {
mut:
	descriptor map[string][]string
	memo       []ReactorMemo
}

pub struct UnlinkedProjects implements IClone {
mut:
	excluded []string
}

fn opt_text(value ?string, fallback string) string {
	if s := value { return s.clone() }
	return fallback.clone()
}

fn clone_opt(value ?string) ?string {
	if s := value { return s.clone() }
	return none
}

fn first_opt(first ?string, second ?string) ?string {
	if s := first { return s.clone() }
	return clone_opt(second)
}

fn interpolated_opt(value ?string, props &map[string]string) ?string {
	if s := value { return interpolate(&s, props) }
	return none
}
