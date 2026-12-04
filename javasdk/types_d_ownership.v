module javasdk

import sdkapply
import sync.arc
import time

pub const jdtls_minimum_java = u32(21)
pub const java_probe_timeout = 30 * time.second
pub const rescan_after = 10 * time.second
pub const windows_vendors = ['Java', 'Eclipse Adoptium', 'Microsoft', 'Zulu', 'Amazon Corretto',
	'BellSoft', 'Semeru', 'OpenJDK']
pub const metadata_property = 'java.import.generatesMetadataFilesAtProjectRoot'
pub const zip64_leniency = '-Djdk.util.zip.disableZip64ExtraFieldValidation=true'
pub const server_jdk_setting = 'Settings › Languages & Frameworks › Java › Language Server › JDK'

pub struct Jdk implements IClone {
pub:
	major u32
	home  string
}

pub fn (j &Jdk) clone() Jdk { return Jdk{ major: j.major, home: j.home.clone() } }

// These three genuine imports belong to other Rust files. Missing integration
// fails explicitly; none of the selected Java algorithms is delegated.
pub struct Services {
pub:
	version_installs fn () []string = missing_version_installs
	script_for       fn (&sdkapply.LanguageServerConfig) ?string = missing_script_for
	proxy_jvm_args   fn () []string = missing_proxy
}

fn missing_version_installs() []string {
	panic('javasdk: version_managers::installs(Java) adapter is not installed')
}

fn missing_script_for(_ &sdkapply.LanguageServerConfig) ?string {
	panic('javasdk: ide_sdk::jdtls::script_for adapter is not installed')
}

fn missing_proxy() []string {
	panic('javasdk: proxy_settings::proxy().jvm_args() adapter is not installed')
}

struct JavaProbe {
	modified    i64
	nanoseconds i64
	len         u64
	permissions u32
	at          u64
	runnable    bool
}

struct JavaProbes {
mut:
	values map[string]JavaProbe
}

struct ExtraRoots {
mut:
	paths []string
}

struct Added {
mut:
	paths []string
}

struct Scan {
mut:
	valid bool
	at    u64
	jdks  []Jdk
}

struct BundleRequirement {
	modified    i64
	nanoseconds i64
	major       ?u32
}

struct BundleJava {
mut:
	values map[string]BundleRequirement
}

struct State implements Drop {
	services    Services
	java_probes chan JavaProbes
	extra_roots chan ExtraRoots
	added       chan Added
	jdks        chan Scan
	bundle_java chan BundleJava
}

fn (mut s State) drop() {
	_ := <-s.java_probes
	_ := <-s.extra_roots
	_ := <-s.added
	_ := <-s.jdks
	_ := <-s.bundle_java
	s.java_probes.close()
	s.extra_roots.close()
	s.added.close()
	s.jdks.close()
	s.bundle_java.close()
}

// Clone retains the application's shared registry. Returned JDK lists are
// independent owned snapshots of Rust's immutable Arc<[Jdk]> content.
pub struct Java implements IClone, Drop {
	cell arc.Arc[State]
}

pub fn new_java(services Services) Java {
	probes := chan JavaProbes{cap: 1}
	roots := chan ExtraRoots{cap: 1}
	added := chan Added{cap: 1}
	jdks := chan Scan{cap: 1}
	bundles := chan BundleJava{cap: 1}
	probes <- JavaProbes{}
	roots <- ExtraRoots{}
	added <- Added{}
	jdks <- Scan{}
	bundles <- BundleJava{}
	return Java{ cell: arc.new(State{ services: services, java_probes: probes, extra_roots: roots, added: added, jdks: jdks, bundle_java: bundles }) }
}

pub fn (j &Java) clone() Java { return Java{ cell: j.cell.clone() } }

pub fn (mut j Java) drop() { j.cell.drop() }

pub enum JunitLauncherKind {
	on_classpath
	found
	missing
	junit4
	no_platform
}

pub struct JunitLauncher implements IClone {
pub:
	kind    JunitLauncherKind
	path    string
	version string
}

pub fn (j &JunitLauncher) clone() JunitLauncher {
	return JunitLauncher{ kind: j.kind, path: j.path.clone(), version: j.version.clone() }
}
