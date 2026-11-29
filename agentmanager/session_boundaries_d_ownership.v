module agentmanager

import math
import x.json2

// These callbacks are boundaries to sibling Rust modules, not replacements for
// any function body in ide-agent/src/lib.rs. A host can install the provider,
// security, image, and elicitation implementations independently of this port.
pub struct SessionPorts {
pub:
	resolve_launch       fn (&ProviderSpec, string) !ProviderSpec           = session_missing_launch
	copilot_fallback     fn (&ProviderSpec) ProviderSpec                    = session_copilot_fallback
	is_copilot           fn (string) bool                                   = session_is_copilot
	missing_binary       fn (IError) bool                                   = session_missing_binary
	sign_in_message      fn (&ProviderSpec, []json2.Any) string             = session_sign_in_message
	initialize           fn (&Peer, json2.Any) !Negotiated                  = session_initialize
	extract_command      fn (&json2.Any) ?string                            = session_extract_command
	widens_access        fn (&json2.Any) bool                               = session_widens_access
	evaluate_command     fn (string, &AgentSecuritySettings) PolicyDecision = session_ask_command
	image_from_content   fn (&json2.Any) ?AgentImage                        = session_image_from_content
	content_text         fn (&json2.Any) ?string                      = session_content_text
	form_of              fn (&json2.Any) !AgentForm                   = session_missing_form
	form_in_schema_order fn (mut AgentForm, []u8)                     = session_schema_order
	form_answer          fn (&AgentForm, ?string) (json2.Any, string) = session_cancel_form
	form_options         fn () []AgentPermissionOption                = session_form_options
}

pub enum PolicyDecisionKind {
	blocked
	allowed
	ask_user
}

pub struct PolicyDecision implements IClone {
pub:
	kind    PolicyDecisionKind = .ask_user
	pattern string
}

fn session_missing_launch(_ &ProviderSpec, _ string) !ProviderSpec {
	return error('external provider launch resolution is not installed')
}

// Explicit external fallback: callers may replace the resolver for versioned
// Copilot binary selection. The transport still receives a typed ACP driver.
fn session_copilot_fallback(spec &ProviderSpec) ProviderSpec {
	mut out := spec.clone()
	out.driver = .acp
	out.args = ['--acp']
	for arg in spec.args {
		if arg !in ['--acp', '--headless', '--server', '--no-auto-update', '--stdio'] {
			out.args << arg.clone()
		}
	}
	return out
}

fn session_is_copilot(provider string) bool {
	return provider == 'copilot' || provider.starts_with('copilot-')
}

fn session_missing_binary(err IError) bool {
	message := err.msg().to_lower()
	return message.contains('no such file') || message.contains('not found')
		|| message.contains('permission denied')
}

fn session_sign_in_message(spec &ProviderSpec, _ []json2.Any) string {
	return spec.login_hint.clone()
}

// The version adapter can be replaced by the ACP transport. Native manager
// logic consumes Negotiated and remains independent of the wire generation.
fn session_initialize(peer &Peer, info json2.Any) !Negotiated {
	params := json2.Any({
		'protocolVersion':    json2.Any(2)
		'info':               j_clone(&info)
		'capabilities':       json2.Any(map[string]json2.Any{})
		'clientInfo':         j_clone(&info)
		'clientCapabilities': json2.Any({
			'fs':          json2.Any({
				'readTextFile':  json2.Any(false)
				'writeTextFile': json2.Any(false)
			})
			'terminal':    json2.Any(false)
			'subagents':   json2.Any(map[string]json2.Any{})
			'elicitation': json2.Any({
				'form': json2.Any(map[string]json2.Any{})
			})
			'_meta':       json2.Any({
				'parameterizedModelPicker': json2.Any(true)
			})
		})
	})
	result := peer.request('initialize', params, 0) or { return err }
	return negotiated_from_initialize(&result)
}

// The security parser and policy matcher are explicit external boundaries.
// Their defaults cannot grant a request; the permission card remains pending.
fn session_extract_command(_ &json2.Any) ?string { return none }

fn session_widens_access(_ &json2.Any) bool { return true }

fn session_ask_command(_ string, _ &AgentSecuritySettings) PolicyDecision {
	return PolicyDecision{}
}

fn session_image_from_content(content &json2.Any) ?AgentImage {
	if (j_text(content, 'type') or { '' }) != 'image' { return none }
	data := j_text(content, 'data') or { return none }
	mime := j_text(content, 'mimeType') or { return none }
	return AgentImage{ data: data, mime_type: mime }
}

fn session_content_text(content &json2.Any) ?string {
	if (j_text(content, 'type') or { '' }) == 'text' {
		return j_text(content, 'text')
	}
	return none
}

fn session_missing_form(_ &json2.Any) !AgentForm {
	return error('external elicitation schema parser is not installed')
}

fn session_schema_order(mut form AgentForm, raw []u8) {
	_ = form
	_ = raw
}

fn session_cancel_form(_ &AgentForm, _ ?string) (json2.Any, string) {
	return json2.Any({
		'action': json2.Any('cancel')
	}), 'Cancelled'
}

fn session_form_options() []AgentPermissionOption {
	return [AgentPermissionOption{ id: 'accept', name: 'Submit', kind: 'allow_once' },
		AgentPermissionOption{ id: 'decline', name: 'Decline', kind: 'reject_once' }]
}

// Config helpers below implement the small wire-shape adapters used by the
// selected session state machine. They are dependency adapters, not lib.rs
// function mappings, and can be replaced with the full config module later.
fn config_options_of(result &json2.Any) []AgentConfigOption {
	mut out := []AgentConfigOption{}
	if options := j_get(result, 'configOptions') { out = config_parse_options(&options) }
	for category in ['mode', 'model'] {
		if out.any(it.category == ?string(category)) { continue }
		key := if category == 'mode' { 'modes' } else { 'models' }
		legacy := j_get(result, key) or { continue }
		list_key := if category == 'mode' { 'availableModes' } else { 'availableModels' }
		id_key := if category == 'mode' { 'id' } else { 'modelId' }
		current_key := if category == 'mode' { 'currentModeId' } else { 'currentModelId' }
		list := j_get(&legacy, list_key) or { j_null() }
		mut values := []AgentConfigValue{}
		for item in j_array(&list) {
			value := j_text(&item, id_key) or { continue }
			values << AgentConfigValue{
				value:       value.clone()
				name:        j_text(&item, 'name') or { value.clone() }
				description: j_text(&item, 'description')
			}
		}
		current := j_text(&legacy, current_key)
		out << AgentConfigOption{
			id:            category.clone()
			name:          if category == 'mode' { 'Mode' } else { 'Model' }
			category:      category.clone()
			current:       current
			default_value: j_text(&legacy, current_key)
			values:        values
			via:           if category == 'mode' { .mode } else { .model }
		}
	}
	return out.filter(it.values.len > 0)
}

fn config_set_mode(mut config []AgentConfigOption, mode string) {
	for mut option in config {
		if option.category == ?string('mode') {
			option.current = mode.clone()
			return
		}
	}
}

fn config_commands_of(update &json2.Any, provider string) []AgentCommand {
	list := j_get(update, 'availableCommands') or { return []AgentCommand{} }
	mut out := []AgentCommand{}
	for command in j_array(&list) {
		raw_name := j_text(&command, 'name') or { continue }
		name := raw_name.trim_left('/')
		mut source := AgentCommandSource.command
		if (provider == 'codex-acp' && name.starts_with('$'))
			|| (j_text(&command, 'source') or { '' }) == 'skill' {
			source = .skill
		}
		mut choices := []AgentCommandChoice{}
		mut seen := map[string]bool{}
		raw_choices := j_ptr(&command, '/input/choices') or { j_null() }
		for item in j_array(&raw_choices) {
			raw := j_text(&item, 'name') or { continue }
			choice := raw.trim_space()
			if choice == '' { continue }
			lower := choice.to_lower()
			if lower in seen { continue }
			seen[lower.clone()] = true
			choices << AgentCommandChoice{
				name:        choice.clone()
				description: j_text(&item, 'description') or { '' }
			}
		}
		mut hint := ?string(none)
		if value := j_ptr(&command, '/input/hint') {
			if text := j_string(&value) {
				if text != '' { hint = text.clone() }
			}
		}
		out << AgentCommand{
			name:        name.clone()
			source:      source
			description: j_text(&command, 'description') or { '' }
			hint:        hint
			choices:     choices
		}
	}
	return out
}

fn session_tokens(value &json2.Any, key string) ?u32 {
	raw := j_get(value, key) or { return none }
	number := j_number(&raw) or { return none }
	if math.is_nan(number) { return u32(0) }
	return u32(math.max(0.0, math.min(number, f64(0xffffffff))))
}

fn config_usage_of(update &json2.Any) ?AgentUsage {
	used := session_tokens(update, 'used') or { return none }
	size := session_tokens(update, 'size') or { return none }
	if size == 0 { return none }
	mut cost := ?AgentCost(none)
	if item := j_get(update, 'cost') {
		if amount := j_get(&item, 'amount') {
			if number := j_number(&amount) {
				if number >= 0 && !math.is_nan(number) && !math.is_inf(number, 0) {
					if currency := j_text(&item, 'currency') {
						if currency != '' {
							cost = AgentCost{ amount: number, currency: currency.clone() }
						}
					}
				}
			}
		}
	}
	return AgentUsage{ used: used, size: size, cost: cost }
}

fn config_limits_of(update &json2.Any) []AgentLimit {
	list := j_get(update, 'limits') or { return []AgentLimit{} }
	mut out := []AgentLimit{}
	for item in j_array(&list) {
		window := j_text(&item, 'window') or { continue }
		if window == '' { continue }
		raw := j_get(&item, 'usedPercent') or { continue }
		percent := j_number(&raw) or { continue }
		if math.is_nan(percent) || math.is_inf(percent, 0) { continue }
		mut resets := ?f64(none)
		if value := j_get(&item, 'resetsMs') { resets = j_number(&value) }
		out << AgentLimit{
			window:       window.clone()
			used_percent: math.max(0.0, math.min(percent, 100.0))
			resets_ms:    resets
		}
	}
	return out
}
