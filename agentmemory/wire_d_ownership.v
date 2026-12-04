module agentmemory

import x.json2

fn auto_memory_key(mode AutoMemoryMode) string {
	return match mode {
		.inherit { 'inherit' }
		.read_write { 'readWrite' }
		.read_only { 'readOnly' }
		.off { 'off' }
	}
}

pub fn (delivery &Delivery) to_json() string {
	mut fields := ['"autoMemory":${json2.encode(auto_memory_key(delivery.auto_memory))}']
	if value := delivery.claude_auto_memory { fields << '"claudeAutoMemory":${value}' }
	if delivery.claude_md_excludes.len > 0 {
		fields << '"claudeMdExcludes":${json2.encode(delivery.claude_md_excludes.clone())}'
	}
	if value := delivery.claude_instruction_files {
		fields << '"claudeInstructionFiles":${json2.encode(value.clone())}'
	}
	if value := delivery.claude_add_dir {
		fields << '"claudeAddDir":${json2.encode(value.clone())}'
	}
	if !is_false(delivery.claude_additional_dirs_claude_md) {
		fields << '"claudeAdditionalDirsClaudeMd":true'
	}
	if value := delivery.codex_use_memories { fields << '"codexUseMemories":${value}' }
	if value := delivery.codex_generate_memories { fields << '"codexGenerateMemories":${value}' }
	if value := delivery.codex_developer_instructions {
		fields << '"codexDeveloperInstructions":${json2.encode(value.clone())}'
	}
	if !is_false(delivery.copilot_exclude_store_memory) {
		fields << '"copilotExcludeStoreMemory":true'
	}
	if value := delivery.copilot_enable_memory { fields << '"copilotEnableMemory":${value}' }
	if !is_false(delivery.copilot_disable_custom_instructions) {
		fields << '"copilotDisableCustomInstructions":true'
	}
	if value := delivery.copilot_system_message {
		fields << '"copilotSystemMessage":${json2.encode(value.clone())}'
	}
	return '{${fields.join(',')}}'
}

struct OptionalBool {
	present bool
	value   bool
}

struct OptionalText {
	present bool
	value   string
}

fn optional_bool(object &map[string]json2.Any, key &string) !OptionalBool {
	if value := object[*key] {
		if value is json2.Null { return OptionalBool{} }
		if value is bool { return OptionalBool{ present: true, value: value } }
		return error('expected boolean or null for ${*key}')
	}
	return OptionalBool{}
}

fn default_bool(object &map[string]json2.Any, key &string) !bool {
	if value := object[*key] {
		if value is bool { return value }
		return error('expected boolean for ${*key}')
	}
	return false
}

fn optional_text(object &map[string]json2.Any, key &string) !OptionalText {
	if value := object[*key] {
		if value is json2.Null { return OptionalText{} }
		if value is string { return OptionalText{ present: true, value: value.clone() } }
		return error('expected string or null for ${*key}')
	}
	return OptionalText{}
}

pub fn delivery_from_json(text &string) !Delivery {
	decoder_text := delivery_decoder_text(text) or { return err }
	value := json2.decode[json2.Any](decoder_text) or { return err }
	if value !is map[string]json2.Any { return error('expected Delivery object') }
	mut out := Delivery{}
	if raw := value['autoMemory'] {
		if raw !is string { return error('expected autoMemory string') }
		out.auto_memory = match raw {
			'inherit' { .inherit }
			'readWrite' { .read_write }
			'readOnly' { .read_only }
			'off' { .off }
			else { return error('invalid autoMemory value') }
		}
	}
	ca := optional_bool(&value, 'claudeAutoMemory'.to_owned()) or { return err }
	if ca.present { out.claude_auto_memory = ca.value }
	if raw := value['claudeMdExcludes'] {
		if raw !is []json2.Any { return error('expected claudeMdExcludes array') }
		for item in raw {
			if item !is string { return error('expected claudeMdExcludes string') }
			out.claude_md_excludes << item.clone()
		}
	}
	instructions := optional_text(&value, 'claudeInstructionFiles'.to_owned()) or { return err }
	if instructions.present { out.claude_instruction_files = instructions.value.clone() }
	add_dir := optional_text(&value, 'claudeAddDir'.to_owned()) or { return err }
	if add_dir.present { out.claude_add_dir = add_dir.value.clone() }
	out.claude_additional_dirs_claude_md = default_bool(&value, 'claudeAdditionalDirsClaudeMd'.to_owned()) or { return err }
	codex_use := optional_bool(&value, 'codexUseMemories'.to_owned()) or { return err }
	if codex_use.present { out.codex_use_memories = codex_use.value }
	codex_generate := optional_bool(&value, 'codexGenerateMemories'.to_owned()) or { return err }
	if codex_generate.present { out.codex_generate_memories = codex_generate.value }
	codex_text := optional_text(&value, 'codexDeveloperInstructions'.to_owned()) or { return err }
	if codex_text.present { out.codex_developer_instructions = codex_text.value.clone() }
	out.copilot_exclude_store_memory = default_bool(&value, 'copilotExcludeStoreMemory'.to_owned()) or { return err }
	copilot_enable := optional_bool(&value, 'copilotEnableMemory'.to_owned()) or { return err }
	if copilot_enable.present { out.copilot_enable_memory = copilot_enable.value }
	out.copilot_disable_custom_instructions = default_bool(&value, 'copilotDisableCustomInstructions'.to_owned()) or { return err }
	copilot_text := optional_text(&value, 'copilotSystemMessage'.to_owned()) or { return err }
	if copilot_text.present { out.copilot_system_message = copilot_text.value.clone() }
	return out.clone()
}
