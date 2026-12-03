module javacompile

import gradlemodel
import javacbuild
import maven
import sync.arc

pub const diagnostics_source = 'build'

pub type CancellationToken = javacbuild.CancellationToken

pub fn new_cancellation_token() CancellationToken { return javacbuild.new_cancellation_token() }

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

pub fn (e &BuildError) msg() string { return e.message.clone() }

pub fn (e &BuildError) code() int { return int(e.kind) }

fn failure(kind ErrorKind, message string) IError {
	return BuildError{ kind: kind, message: message }
}

fn check_cancelled(cancel &CancellationToken) ! {
	if cancel.is_cancelled() { return failure(.cancelled, 'cancelled') }
}

pub enum BuildKind {
	build
	rebuild
	artifacts
}

pub enum BuildSystem {
	maven
	gradle
	cargo
	go
	typescript
	cmake
	dotnet
	javac
}

pub enum Format {
	maven
	gradle
	cargo
	tsc
	go
	gcc
	msbuild
	xcode
}

pub enum ColUnit {
	char
	utf16
	byte
}

pub enum Severity {
	error
	warning
	info
	hint
}

pub struct BuildModel {
pub mut:
	maven  ?maven.MavenModel
	gradle []gradlemodel.GradleModel
}

pub struct CMakeProfile implements IClone {
pub mut:
	build_dir  string
	build_type string = 'Debug'
	generator  string
	cmake_args []string
	build_args []string
	env        map[string]string
}

// structure::Action is an imported sibling-engine object. Its implementation
// owns any action inputs; action construction snapshots its displayed title.
pub interface Action {
	display(root &string) string
	run(cancel &CancellationToken) !string
}

struct ActionCell {
	value Action
}

pub struct BuildAction implements IClone {
	action arc.Arc[ActionCell]
pub:
	title string
}

pub struct BuildStep implements IClone {
pub mut:
	program string
	args    []string
	cwd     string
	env     map[string]string
	format  Format
	mkdirs  []string
	actions []BuildAction
}

pub fn new_step(program &string, args &[]string, cwd &string, format Format) BuildStep {
	return BuildStep{ program: program.clone(), args: args.clone(), cwd: cwd.clone(), format: format }
}

pub fn action_step(action Action, root &string) BuildStep {
	title := action.display(root)
	return BuildStep{ cwd: root.clone(), format: .gradle, actions: [BuildAction{ action: arc.new(ActionCell{ value: action }), title: title }] }
}

pub fn cmake_step(program &string, args []string, cwd string, env map[string]string) BuildStep {
	return BuildStep{ program: program.clone(), args: args, cwd: cwd, env: env, format: .gcc }
}

pub fn (step &BuildStep) display() string {
	if step.actions.len > 0 { return step.actions[0].title.clone() }
	name := path_file_name(&step.program)
	mut parts := [if name == '' { step.program.clone() } else { name.clone() }]
	for arg in step.args { parts << if arg.contains(' ') { '"${arg}"' } else { arg.clone() } }
	return parts.join(' ')
}

pub struct BuildPlan implements IClone {
pub mut:
	system BuildSystem
	title  string
	steps  []BuildStep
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

pub struct BuildMessage implements IClone {
pub mut:
	severity Severity
	text     string
	path     ?string
	range    ?Range
	code     ?string
}

pub enum BuildEventKind {
	started
	step
	output
	message
	progress
}

// A tagged native event. event_json emits only the selected Rust variant's fields.
pub struct BuildEvent implements IClone {
pub:
	kind             BuildEventKind
	system           BuildSystem
	title            string
	command          string
	cwd              string
	text             string
	stderr           bool
	message          BuildMessage
	progress_message string
	fraction         ?f32
}

pub interface EventSink {
mut:
	emit(event BuildEvent)
}

pub struct IgnoreEvents {}

pub fn (mut _ IgnoreEvents) emit(_ BuildEvent) {}

pub struct BuildResult implements IClone {
pub:
	system      BuildSystem
	title       string
	success     bool
	errors      u32
	warnings    u32
	duration_ms f64
	messages    []BuildMessage
}

pub struct RawMessage implements IClone {
pub:
	severity Severity
	text     string
	path     ?string
	line     ?u32
	col      ?u32
	end_line ?u32
	end_col  ?u32
	unit     ColUnit
	code     ?string
	base     ?string
}

pub struct ParsedLine {
pub:
	console  ?string
	messages []RawMessage
}

pub interface OutputParser {
mut:
	feed(line &string) ParsedLine
	finish() []RawMessage
}

pub interface ParserFactory {
	new_parser(format Format) !OutputParser
}

pub struct MissingParser {}

pub fn (_ &MissingParser) new_parser(_ Format) !OutputParser {
	return failure(.unavailable, 'missing build dependency: compile::parse::OutputParser')
}

pub struct OptionalSteps {
pub:
	present bool
	steps   []BuildStep
}

pub struct MavenRecipe {
pub:
	root string
	kind BuildKind
}

pub interface MavenNarrowing {
	narrowed_maven_steps(cache &string, root &string, model &maven.MavenModel, recipe &MavenRecipe, cancel &CancellationToken) !OptionalSteps
}

pub struct MissingMavenNarrowing {}

pub fn (_ &MissingMavenNarrowing) narrowed_maven_steps(_ &string, _ &string, _ &maven.MavenModel, _ &MavenRecipe, _ &CancellationToken) !OptionalSteps {
	return failure(.unavailable, 'missing build dependency: compile::modules::narrowed_maven_steps')
}

pub struct LaunchBuild implements IClone {
pub:
	class_dirs []string
	failure    ?string
}
