module javacbuild

import maven
import sync.arc

// A resolved build model supplies the commands and environment selected by the caller.
pub struct BuildModel {
pub mut:
	maven  ?maven.MavenModel
	gradle []GradleModel
}

pub struct GradleModel {
pub mut:
	dir          string
	projects     []GradleProject
	command      string
	env          map[string]string
	java_version ?u32
}

pub struct GradleProject {
pub:
	dir  string
	path string
}

pub enum BuildSystem {
	maven
	gradle
}

pub enum OutputFormat {
	gradle
}

pub struct BuildStep {
pub:
	program string
	args    []string
	cwd     string
	env     map[string]string
	format  OutputFormat
	mkdirs  []string
}

pub struct BuildPlan {
pub:
	system BuildSystem
	title  string
	steps  []BuildStep
}

pub struct SingleFileTarget {
pub:
	module       string
	test         bool
	out_dir      string
	pl           string
	java_version ?u32
pub mut:
	top maven.MavenProject
}

pub struct CancellationToken implements IClone, Drop {
	cancelled arc.Atomic[bool]
}

pub fn new_cancellation_token() CancellationToken {
	return CancellationToken{ cancelled: arc.new_atomic(false) }
}

pub fn (token &CancellationToken) clone() CancellationToken {
	return CancellationToken{ cancelled: token.cancelled.clone() }
}

pub fn (mut token CancellationToken) drop() {
	token.cancelled.drop()
}

pub fn (token &CancellationToken) cancel() {
	token.cancelled.store(true)
}

pub fn (token &CancellationToken) is_cancelled() bool {
	return token.cancelled.load()
}

pub enum ErrorKind {
	cancelled
	invalid
	not_found
	unavailable
	internal
}

pub struct BuildError implements IError {
pub:
	kind    ErrorKind
	message string
}

pub fn (e &BuildError) msg() string {
	return e.message.clone()
}

pub fn (e &BuildError) code() int {
	return int(e.kind)
}

fn problem(kind ErrorKind, message string) IError {
	return BuildError{ kind: kind, message: message }
}

fn check_cancelled(cancel &CancellationToken) ! {
	if cancel.is_cancelled() {
		return problem(.cancelled, 'cancelled')
	}
}
