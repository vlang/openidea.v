module toolsmanager

import json2
import toolregistry

pub fn tool_status_name(status ToolStatus) string {
	return match status {
		.installed { 'installed' }
		.on_path { 'onPath' }
		.custom { 'custom' }
		.missing { 'missing' }
	}
}

fn kind_name(kind toolregistry.ToolKind) string {
	return if kind == .language_server { 'languageServer' } else { kind.str() }
}

pub fn tool_info_to_json(info &ToolInfo) string {
	// Encode typed fields directly. This avoids the pinned compiler's invalid
	// ownership lowering for returning []Any inside an Any payload. Values and
	// arrays still use the standard JSON encoder; optional fields remain null.
	mut fields := []string{cap: 19}
	fields << '"name":' + json2.encode(info.name.clone())
	fields << '"displayName":' + json2.encode(info.display_name.clone())
	fields << '"kind":' + json2.encode(kind_name(info.kind))
	fields << '"command":' + json2.encode(info.command.clone())
	fields << '"languages":' + json2.encode(info.languages.clone())
	fields << '"status":' + json2.encode(tool_status_name(info.status))
	fields << '"path":' + if value := info.path {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"version":' + if value := info.version {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"installMethod":' + if value := info.install_method {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"canInstall":' + json2.encode(info.can_install)
	fields << '"unavailableReason":' + if value := info.unavailable_reason {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"canUninstall":' + json2.encode(info.can_uninstall)
	fields << '"installHint":' + if value := info.install_hint {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"homepage":' + if value := info.homepage {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"customError":' + if value := info.custom_error {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"defaultArgs":' + json2.encode(info.default_args.clone())
	fields << '"defaultInitializationOptions":' + if value := info.default_initialization_options {
		json2.encode(value.clone())
	} else {
		'null'.to_owned()
	}
	fields << '"alternatives":' + json2.encode(info.alternatives.clone())
	fields << '"companion":' + json2.encode(info.companion)
	return '{' + fields.join(',') + '}'
}

pub fn install_event_to_json(event &InstallEvent) string {
	if event.kind == .line {
		return json2.encode(map[string]json2.Any{
			'type': 'line'
			'text': event.text.clone()
		})
	}
	mut fraction := json2.Any(json2.Null{})
	if value := event.fraction { fraction = json2.Any(value) }
	mut fields := map[string]json2.Any{}
	// A concrete insertion boundary retains the active sum payload's type in
	// ownership-mode C generation, including null and floating-point fractions.
	wire_insert(mut fields, 'type', json2.Any('progress'))
	wire_insert(mut fields, 'fraction', fraction)
	wire_insert(mut fields, 'message', json2.Any(event.message.clone()))
	return json2.encode(fields)
}

fn wire_insert(mut fields map[string]json2.Any, key string, value json2.Any) {
	fields[key] = value
}

pub fn tool_update_to_json(update &ToolUpdate) string {
	return json2.encode(map[string]json2.Any{
		'name':    update.name.clone()
		'current': update.current.clone()
		'latest':  update.latest.clone()
	})
}
