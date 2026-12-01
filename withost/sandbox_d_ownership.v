module withost

import pluginsandbox

fn native_sandbox_resolve(_ &HostContext, kind ResolveKind, roots &[]string, grants &[]Capability, path &string) !string {
	match kind {
		.read_root {
			return pluginsandbox.resolve_in_roots(roots, path) or { return invalid(err.msg()) }
		}
		.new_root {
			return pluginsandbox.resolve_new_in_roots(roots, path) or { return invalid(err.msg()) }
		}
		.writable_root {
			return pluginsandbox.resolve_writable_in_roots(roots, path) or { return invalid(err.msg()) }
		}
		.background_root {
			return pluginsandbox.resolve_background_document_in_roots(roots, path) or {
				return invalid(err.msg())
			}
		}
		.inside_root {
			if pluginsandbox.inside_roots(roots, path) or { return invalid(err.msg()) } {
				return path.clone()
			}
			return invalid('${*path}: access outside the project root is not allowed')
		}
		.granted, .writable_granted {
			return native_sandbox_grant(kind, grants, path)
		}
	}
}

fn native_sandbox_grant(kind ResolveKind, grants &[]Capability, path &string) !string {
	want := if kind == .granted { CapabilityKind.fs_read } else { CapabilityKind.fs_write }
	mut bases := []string{}
	for grant in grants {
		if grant.kind == want {
			bases << grant.value.clone()
		}
	}
	if kind == .granted {
		return pluginsandbox.resolve_granted(&bases, path) or { return sandbox_refusal(err) }
	}
	return pluginsandbox.resolve_writable(&bases, path) or { return sandbox_refusal(err) }
}

fn sandbox_refusal(err IError) IError {
	if err is pluginsandbox.Refusal {
		return refusal_from(Refusal{ denied: err.denied, message: err.message.clone() })
	}
	return invalid(err.msg())
}

fn native_sandbox_inside(_ &HostContext, roots &[]string, path &string) !bool {
	return pluginsandbox.inside_roots(roots, path) or { return invalid(err.msg()) }
}

fn native_sandbox_read_text(_ &HostContext, path &string) !string {
	return pluginsandbox.read_text(path) or { return failed(err.msg()) }
}

fn native_sandbox_read_bytes(_ &HostContext, path &string) ![]u8 {
	return pluginsandbox.read_bytes(path) or { return failed(err.msg()) }
}
