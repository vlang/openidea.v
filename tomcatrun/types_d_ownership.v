module tomcatrun

// The selected Rust file borrows RunConfig from ide-run. Keep its owned launch
// record at this native boundary; the process manager itself is a separate port.
pub struct RunConfig implements IClone {
pub mut:
	id             string
	name           string
	kind           string
	command        string
	args           []string
	cwd            ?string
	env            map[string]string
	detected       bool
	is_test        bool
	debug_adapter  ?string
	allow_parallel bool
	extras         RunExtras
}

pub struct RunExtras implements IClone {
pub mut:
	params           map[string]string
	stop_command     ?string
	emulate_terminal bool
}

pub struct TomcatHome implements IClone {
pub:
	version       string
	libraries     []string
	tomee         bool
	http_port     ?u16
	https_port    ?u16
	ajp_port      ?u16
	shutdown_port ?u16
}

pub struct TomcatInstallation implements IClone {
pub:
	path      string
	version   string
	libraries []string
	name      ?string
	base      ?string
	tomee     bool
}

pub struct IdeaTomcatServer implements IClone {
pub:
	name string
	home string
	base ?string
pub mut:
	libraries []string
}

pub struct TomcatPorts {
pub:
	http     u16
	https    ?u16
	ajp      ?u16
	shutdown u16
}

struct ExtraDeployment implements IClone {
	deployment         ?string
	artifact           ?string
	artifact_name      ?string
	deployment_path    ?string
	context_path       ?string
	context_descriptor ?string
	module_path        ?string
}

struct OptionalPort {
	value ?u16
}

pub struct TomcatError implements IError {
pub:
	message string
}

pub fn (e &TomcatError) msg() string { return e.message.clone() }

pub fn (e &TomcatError) code() int { return 1 }

fn invalid(message string) IError { return TomcatError{ message: message } }

const deployment_keys = ['deployment', 'artifact', 'artifactName', 'deploymentPath', 'contextPath',
	'contextDescriptor']
const artifact_records = ['artifact-path.txt', 'artifact-id.txt', 'artifact-project.txt']
