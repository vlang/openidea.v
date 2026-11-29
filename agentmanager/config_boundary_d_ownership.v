module agentmanager

import x.json2

// Small typed adapters for the sibling config module. Native records remain the
// authoritative session state; ACP option trees are decoded only at the boundary.
const cursor_approval = 'openidea.cursor.approval'

fn config_add_client_options(provider string, mut config []AgentConfigOption) {
	if provider != 'cursor' || config.any(it.id == cursor_approval) { return }
	config << AgentConfigOption{
		id:            cursor_approval
		name:          'Approvals'
		description:   'Tool approvals for this Cursor conversation'
		category:      'approval'
		current:       'ask'
		default_value: 'ask'
		values:        [
			AgentConfigValue{ value: 'ask', name: 'Ask for approval', description: 'Show permission requests from Cursor' },
			AgentConfigValue{ value: 'bypass', name: 'Bypass approvals', description: 'Automatically approve tool requests in this conversation' },
		]
	}
}

fn config_model_of(config &[]AgentConfigOption) ?string {
	for option in config {
		if option.category == ?string('model') {
			if current := option.current { return current.clone() }
		}
	}
	return none
}

fn config_is_per_model_option(o &AgentConfigOption) bool {
	category := o.category or { '' }
	return category in ['thought_level', 'context_tier', 'model_config'] || o.id in [
		'effort',
		'reasoning_effort',
		'thinking',
		'reasoning',
		'fast',
		'context',
		'context_tier',
		'contextTier',
		'service_tier',
	]
}

fn config_bypass(category string, value string) bool {
	lower := value.to_lower()
	return match category {
		'mode' {
			mut end := lower.split_any('#/').last()
			end = end.bytes().filter(it >= `a` && it <= `z`).bytestr()
			end.contains('bypass') || end == 'yolo' || end.contains('fullaccess') || end == 'dangerous'
		}
		'permissions' { lower in ['on', 'true'] }
		'approval' { lower == 'bypass' }
		else { false }
	}
}

fn config_bypass_approvals(config &[]AgentConfigOption) bool {
	for category in ['mode', 'permissions', 'approval'] {
		for option in config {
			if option.category == ?string(category) {
				if current := option.current {
					if config_bypass(category, current) { return true }
				}
				break
			}
		}
	}
	return false
}

fn config_approval_fingerprint(config &[]AgentConfigOption) ?string {
	mut parts := []string{}
	for option in config {
		category := option.category or { '' }
		if category in ['mode', 'permissions', 'approval'] {
			if current := option.current { parts << '${option.id}=${current}' }
		}
	}
	if parts.len == 0 { return none }
	parts.sort()
	return parts.join(';')
}

fn config_ask_for_approvals(mut config []AgentConfigOption) {
	for mut option in config {
		category := option.category or { continue }
		if category !in ['mode', 'permissions', 'approval'] { continue }
		if current := option.current {
			if !config_bypass(category, current) { continue }
		}
		mut preferred := []string{}
		if def := option.default_value { preferred << def.clone() }
		preferred << ['default', 'ask']
		for value in option.values { preferred << value.value.clone() }
		for wanted in preferred {
			mut found := false
			for value in option.values {
				if value.value == wanted && !config_bypass(category.clone(), wanted.clone()) {
					option.current = wanted.clone()
					found = true
					break
				}
			}
			if found { break }
		}
	}
}

fn config_apply_bypass(mut config []AgentConfigOption) {
	for mut option in config {
		category := option.category or { continue }
		for value in option.values {
			if config_bypass(category, value.value) {
				option.current = value.value.clone()
				break
			}
		}
	}
}

fn config_apply_model_defaults(provider string, mut config []AgentConfigOption) {
	if provider != 'cursor' { return }
	for mut option in config {
		if option.id == 'fast' && option.values.any(it.value == 'false') {
			option.current = 'false'
			return
		}
	}
}

fn config_apply_choices(mut config []AgentConfigOption, choices []AgentConfigChoice) {
	for choice in choices {
		for mut option in config {
			if option.id == choice.id { option.current = choice.value.clone() }
		}
	}
}

fn config_value(value &json2.Any) ?AgentConfigValue {
	id := j_text(value, 'value') or { j_text(value, 'id') or { return none } }
	return AgentConfigValue{ value: id.clone(), name: j_text(value, 'name') or { id.clone() }, description: j_text(value, 'description') }
}

fn config_parse_options(options &json2.Any) []AgentConfigOption {
	mut out := []AgentConfigOption{}
	for option in j_array(options) {
		kind := j_text(&option, 'type') or { 'select' }
		if kind != 'select' { continue }
		id := j_text(&option, 'id') or { j_text(&option, 'configId') or { continue } }
		mut values := []AgentConfigValue{}
		raw := j_get(&option, 'options') or { j_null() }
		for v in j_array(&raw) {
			if group := j_get(&v, 'options') {
				for item in j_array(&group) {
					if decoded := config_value(&item) { values << decoded.clone() }
				}
			} else {
				if decoded := config_value(&v) { values << decoded.clone() }
			}
		}
		current := j_text(&option, 'currentValue')
		mut category := j_text(&option, 'category')
		if category == none {
			if id in ['model', 'mode'] {
				category = id.clone()
			} else if id in ['effort', 'reasoning_effort', 'thinking', 'reasoning'] {
				category = 'thought_level'
			} else if id in ['fast', 'context', 'context_tier', 'contextTier'] {
				category = 'model_config'
			}
		}
		out << AgentConfigOption{ id: id.clone(), name: j_text(&option, 'name') or { id.clone() }, description: j_text(&option, 'description'), category: category, current: current, default_value: j_text(&option, 'defaultValue') or { current or { '' } }, values: values }
	}
	return out
}

fn config_merge_update(mut config []AgentConfigOption, options &json2.Any) {
	mut fresh := config_parse_options(options)
	same := config_model_of(&config) == config_model_of(&fresh)
	for mut option in fresh {
		if option.default_value == option.current && (same || !config_is_per_model_option(option)) {
			for old in config {
				if old.id == option.id {
					if def := old.default_value {
						if option.values.any(it.value == def) { option.default_value = def.clone() }
					}
				}
			}
		}
	}
	mut legacy := []AgentConfigOption{}
	for old in config {
		mut covered := false
		for f in fresh {
			if category := f.category {
				if previous := old.category {
					if category == previous { covered = true }
				}
			}
		}
		if old.id == cursor_approval || (old.via != .option && !covered) { legacy << old.clone() }
	}
	fresh << legacy
	config = fresh.filter(it.values.len > 0)
}

fn config_set_request(option &AgentConfigOption, value string) (string, json2.Any) {
	return match option.via {
		.option {
			'session/set_config_option', json2.Any({
				'configId': json2.Any(option.id.clone())
				'value':    json2.Any(value)
			})
		}
		.mode {
			'session/set_mode', json2.Any({
				'modeId': json2.Any(value)
			})
		}
		.model {
			'session/set_model', json2.Any({
				'modelId': json2.Any(value)
			})
		}
	}
}

fn config_accepts_model(reply &json2.Any, id string, value string) bool {
	if options := j_get(reply, 'configOptions') {
		for option in j_array(&options) {
			category := j_text(&option, 'category') or { '' }
			key := j_text(&option, 'id') or { j_text(&option, 'configId') or { '' } }
			if category == 'model' || key == id {
				if current := j_text(&option, 'currentValue') { return current == value }
				break
			}
		}
	}
	if current := j_ptr(reply, '/models/currentModelId') {
		if text := j_string(&current) { return text == value }
	}
	return true
}

fn config_tokens_of(value &json2.Any) ?AgentTokens {
	usage := j_get(value, 'usage') or { return none }
	mut out := AgentTokens{}
	for key in ['inputTokens', 'cachedReadTokens', 'outputTokens'] {
		raw := j_get(&usage, key.clone()) or { continue }
		n := j_u64(&raw) or { continue }
		number := if n > u64(0xffffffff) { u32(0xffffffff) } else { u32(n) }
		match key {
			'inputTokens' { out.input = number }
			'cachedReadTokens' { out.cached = number }
			else { out.output = number }
		}
	}
	if out == AgentTokens{} { return none }
	return out
}

fn config_approves(config &[]AgentConfigOption, _ &json2.Any) bool {
	return config_bypass_approvals(config)
}

fn config_set_current(mut options []AgentConfigOption, id string, value string) {
	for mut option in options { if option.id == id { option.current = value.clone() } }
}

fn config_set_optional_current(mut options []AgentConfigOption, id string, value ?string) {
	source := OptionalValue[string]{ value: value }
	for mut option in options {
		if option.id == id { option.current = config_optional_current(&source) }
	}
}

fn config_optional_current(value &OptionalValue[string]) ?string {
	if item := value.value { return item.clone() }
	return none
}
