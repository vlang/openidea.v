module agenthost

pub enum CommandTrust { always trusted outside_restricted }
pub struct CommandDescriptor implements IClone { pub: name string trust CommandTrust }
pub fn command_descriptors() []CommandDescriptor {
 return [
  CommandDescriptor{name:'agent_subscribe',trust:.always},
  CommandDescriptor{name:'agent_unsubscribe',trust:.always},
  CommandDescriptor{name:'agent_providers',trust:.trusted},
  CommandDescriptor{name:'agent_hermes_profiles',trust:.trusted},
  CommandDescriptor{name:'agent_refresh_models',trust:.trusted},
  CommandDescriptor{name:'agent_preview_copilot_models',trust:.trusted},
  CommandDescriptor{name:'agent_set_command',trust:.trusted},
  CommandDescriptor{name:'agent_set_additional_args',trust:.trusted},
  CommandDescriptor{name:'agent_set_env',trust:.trusted},
  CommandDescriptor{name:'agent_copilot_auth_status',trust:.outside_restricted},
  CommandDescriptor{name:'agent_login_spawn',trust:.outside_restricted},
  CommandDescriptor{name:'agent_gh_login_spawn',trust:.outside_restricted},
  CommandDescriptor{name:'agent_registry_list',trust:.always},
  CommandDescriptor{name:'agent_registry_install',trust:.always},
  CommandDescriptor{name:'agent_registry_remove',trust:.always},
  CommandDescriptor{name:'agent_commands',trust:.always},
  CommandDescriptor{name:'agent_entries',trust:.always},
  CommandDescriptor{name:'agent_external_sessions',trust:.trusted},
  CommandDescriptor{name:'agent_import_session',trust:.trusted},
  CommandDescriptor{name:'agent_fork_session',trust:.trusted},
  CommandDescriptor{name:'agent_create',trust:.trusted},
  CommandDescriptor{name:'agent_prompt',trust:.trusted},
  CommandDescriptor{name:'agent_shell',trust:.trusted},
  CommandDescriptor{name:'agent_answer_question',trust:.trusted},
  CommandDescriptor{name:'agent_unqueue',trust:.always},
  CommandDescriptor{name:'agent_send_queued_now',trust:.trusted},
  CommandDescriptor{name:'agent_set_config',trust:.trusted},
  CommandDescriptor{name:'agent_fork',trust:.trusted},
  CommandDescriptor{name:'agent_rollback',trust:.trusted},
  CommandDescriptor{name:'agent_cli_update_check',trust:.trusted},
  CommandDescriptor{name:'agent_cli_update',trust:.trusted},
  CommandDescriptor{name:'agent_probe',trust:.trusted},
  CommandDescriptor{name:'agent_context_usage',trust:.trusted},
  CommandDescriptor{name:'agent_cancel',trust:.always},
  CommandDescriptor{name:'agent_resume_task',trust:.trusted},
  CommandDescriptor{name:'agent_resume_all_interrupted',trust:.trusted},
  CommandDescriptor{name:'agent_dismiss_interrupted',trust:.always},
  CommandDescriptor{name:'agent_mark_read',trust:.always},
  CommandDescriptor{name:'agent_set_recovery_window',trust:.trusted},
  CommandDescriptor{name:'agent_set_auto_resume_once',trust:.trusted},
  CommandDescriptor{name:'agent_poke_network',trust:.always},
  CommandDescriptor{name:'agent_reconcile_interrupted',trust:.trusted},
  CommandDescriptor{name:'agent_stop_background',trust:.always},
  CommandDescriptor{name:'agent_respond',trust:.trusted},
  CommandDescriptor{name:'agent_archive',trust:.always},
  CommandDescriptor{name:'agent_unarchive',trust:.always},
  CommandDescriptor{name:'agent_rename',trust:.trusted},
  CommandDescriptor{name:'agent_delete',trust:.trusted},
  CommandDescriptor{name:'agent_changes',trust:.trusted},
  CommandDescriptor{name:'agent_grouped_changes',trust:.trusted},
  CommandDescriptor{name:'agent_base_text',trust:.trusted},
  CommandDescriptor{name:'agent_rollback_changes',trust:.trusted},
  CommandDescriptor{name:'agent_accept_changes',trust:.trusted},
  CommandDescriptor{name:'agent_mcp_list',trust:.always},
  CommandDescriptor{name:'agent_mcp_save',trust:.always},
  CommandDescriptor{name:'agent_mcp_save_json',trust:.always},
  CommandDescriptor{name:'agent_mcp_set_enabled',trust:.always},
  CommandDescriptor{name:'agent_mcp_remove',trust:.always},
  CommandDescriptor{name:'agent_mcp_import',trust:.always},
  CommandDescriptor{name:'agent_mcp_discover_sources',trust:.always},
  CommandDescriptor{name:'agent_mcp_import_selected',trust:.always},
  CommandDescriptor{name:'agent_mcp_test',trust:.trusted},
  CommandDescriptor{name:'agent_set_mcp_overrides',trust:.always},
  CommandDescriptor{name:'agent_set_skill_overrides',trust:.always},
  CommandDescriptor{name:'agent_set_memory_overrides',trust:.always},
  CommandDescriptor{name:'agent_skills_list',trust:.always},
  CommandDescriptor{name:'agent_skills_set_mode',trust:.always},
  CommandDescriptor{name:'agent_skills_browse',trust:.always},
  CommandDescriptor{name:'agent_skills_preview',trust:.always},
  CommandDescriptor{name:'agent_skills_install',trust:.always},
  CommandDescriptor{name:'agent_memory_list',trust:.always},
  CommandDescriptor{name:'agent_memory_set_mode',trust:.always},
  CommandDescriptor{name:'agent_memory_set_auto',trust:.always},
  CommandDescriptor{name:'agent_memory_create',trust:.always},
  CommandDescriptor{name:'agent_memory_promote',trust:.trusted},
  CommandDescriptor{name:'agent_memory_delete',trust:.always},
  CommandDescriptor{name:'agent_memory_reset_provider',trust:.always},

 ]
}
pub fn authorize_command(host &Host,window &string,name &string)!{
 for descriptor in command_descriptors(){
  if descriptor.name!=*name{continue}
  match descriptor.trust{
   .always{return}
   .trusted{host.require_trust(window) or{return err};return}
   .outside_restricted{host.require_trust_if_project(window) or{return err};return}
  }
 }
 return failure(.not_found,'unknown agent command ${*name}')
}
