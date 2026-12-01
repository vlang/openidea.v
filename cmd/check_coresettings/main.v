module main

import coresettings

fn main() {
	settings := coresettings.settings_from_json('{"agents":{"thinking":"unknown"},"languages":{"java":{"maven":{"threads":"2.5C"}}}}') or { panic(err) }
	assert settings.agents.thinking == .auto
	assert settings.languages.java.maven.thread_count() or { panic('missing thread count') } == '2.5C'
	encoded := settings.to_json()
	restored := coresettings.settings_from_json(encoded) or { panic(err) }
	assert restored.agents == settings.agents
	assert restored.languages.java.maven == settings.languages.java.maven
	println('coresettings: native typed defaults, strict JSON, tolerant agent values and Maven settings pass')
}
