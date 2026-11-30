module lsphost

pub enum CommandTrust {
	always
	trusted
}

pub struct CommandDescriptor implements IClone {
pub:
	name  string
	trust CommandTrust
}

// Native command descriptors from ide_command::domain!(lsp: ...). The
// frontend owns typed dispatch; imported RPC/desktop argument decoding stays
// outside this source module. authorize_command enforces this registry.
pub fn command_descriptors() []CommandDescriptor {
	return [
		CommandDescriptor{ name: 'apply_workspace_edit', trust: .always },
		CommandDescriptor{ name: 'lsp_apply_code_action', trust: .trusted },
		CommandDescriptor{ name: 'lsp_call_hierarchy', trust: .trusted },
		CommandDescriptor{ name: 'lsp_can_download_sources', trust: .trusted },
		CommandDescriptor{ name: 'lsp_change_signature', trust: .trusted },
		CommandDescriptor{ name: 'lsp_code_action_query', trust: .trusted },
		CommandDescriptor{ name: 'lsp_code_actions', trust: .trusted },
		CommandDescriptor{ name: 'lsp_code_lens', trust: .trusted },
		CommandDescriptor{ name: 'lsp_color_presentations', trust: .trusted },
		CommandDescriptor{ name: 'lsp_completion', trust: .trusted },
		CommandDescriptor{ name: 'lsp_document_colors', trust: .trusted },
		CommandDescriptor{ name: 'lsp_document_highlights', trust: .trusted },
		CommandDescriptor{ name: 'lsp_edit_argument', trust: .trusted },
		CommandDescriptor{ name: 'lsp_editable_arguments', trust: .trusted },
		CommandDescriptor{ name: 'lsp_document_links', trust: .trusted },
		CommandDescriptor{ name: 'lsp_exception_class_at', trust: .trusted },
		CommandDescriptor{ name: 'lsp_execute_code_action', trust: .trusted },
		CommandDescriptor{ name: 'lsp_execute_command', trust: .trusted },
		CommandDescriptor{ name: 'lsp_extract_interface', trust: .trusted },
		CommandDescriptor{ name: 'lsp_extract_interface_info', trust: .trusted },
		CommandDescriptor{ name: 'lsp_format', trust: .trusted },
		CommandDescriptor{ name: 'lsp_format_text', trust: .trusted },
		CommandDescriptor{ name: 'ruff_fix', trust: .trusted },
		CommandDescriptor{ name: 'ruff_fix_text', trust: .trusted },
		CommandDescriptor{ name: 'lsp_snapshot_completion', trust: .trusted },
		CommandDescriptor{ name: 'lsp_snapshot_diagnostics', trust: .trusted },
		CommandDescriptor{ name: 'lsp_source_action_text', trust: .trusted },
		CommandDescriptor{ name: 'lsp_goto', trust: .trusted },
		CommandDescriptor{ name: 'lsp_goto_implementation', trust: .trusted },
		CommandDescriptor{ name: 'lsp_hierarchy_members', trust: .trusted },
		CommandDescriptor{ name: 'lsp_hierarchy_refactor', trust: .trusted },
		CommandDescriptor{ name: 'lsp_hover', trust: .trusted },
		CommandDescriptor{ name: 'lsp_implementation_locations', trust: .trusted },
		CommandDescriptor{ name: 'lsp_file_references', trust: .trusted },
		CommandDescriptor{ name: 'lsp_implementations', trust: .trusted },
		CommandDescriptor{ name: 'lsp_inlay_hints', trust: .trusted },
		CommandDescriptor{ name: 'lsp_inline_completion', trust: .trusted },
		CommandDescriptor{ name: 'lsp_java_move', trust: .trusted },
		CommandDescriptor{ name: 'lsp_java_move_destinations', trust: .trusted },
		CommandDescriptor{ name: 'lsp_java_source_types', trust: .trusted },
		CommandDescriptor{ name: 'lsp_library_sources', trust: .trusted },
		CommandDescriptor{ name: 'lsp_message_request_answer', trust: .trusted },
		CommandDescriptor{ name: 'lsp_prepare_rename', trust: .trusted },
		CommandDescriptor{ name: 'lsp_prepare_type_hierarchy', trust: .trusted },
		CommandDescriptor{ name: 'lsp_references', trust: .trusted },
		CommandDescriptor{ name: 'lsp_rename', trust: .trusted },
		CommandDescriptor{ name: 'lsp_resend_diagnostics', trust: .always },
		CommandDescriptor{ name: 'lsp_resolve_class_file', trust: .trusted },
		CommandDescriptor{ name: 'lsp_resolve_code_action', trust: .trusted },
		CommandDescriptor{ name: 'lsp_resolve_command', trust: .trusted },
		CommandDescriptor{ name: 'lsp_resolve_completion', trust: .trusted },
		CommandDescriptor{ name: 'lsp_restart', trust: .trusted },
		CommandDescriptor{ name: 'lsp_stop', trust: .trusted },
		CommandDescriptor{ name: 'lsp_semantic_tokens', trust: .trusted },
		CommandDescriptor{ name: 'lsp_servers', trust: .always },
		CommandDescriptor{ name: 'lsp_signature_help', trust: .trusted },
		CommandDescriptor{ name: 'lsp_signature_info', trust: .trusted },
		CommandDescriptor{ name: 'lsp_type_hierarchy', trust: .trusted },
		CommandDescriptor{ name: 'lsp_virtual_document', trust: .trusted },
		CommandDescriptor{ name: 'lsp_workspace_symbols', trust: .trusted },
		CommandDescriptor{ name: 'plugin_color_presentations', trust: .trusted },
		CommandDescriptor{ name: 'plugin_formatters', trust: .trusted },
		CommandDescriptor{ name: 'plugin_language_visuals', trust: .trusted },
		CommandDescriptor{ name: 'plugin_line_markers', trust: .trusted },
		CommandDescriptor{ name: 'prepare_workspace_edit', trust: .always },
		CommandDescriptor{ name: 'redo_workspace_edit', trust: .always },
		CommandDescriptor{ name: 'undo_workspace_edit', trust: .always },
	]
}

pub fn authorize_command(host &Host, window &string, name &string) ! {
	for descriptor in command_descriptors() {
		if descriptor.name != *name { continue }
		if descriptor.trust == .trusted {
			project := host.project(window) or { return err }
			project.require_trust() or { return err }
		}
		return
	}
	return failure(.not_found, 'Unknown lsp command: ${*name}')
}
