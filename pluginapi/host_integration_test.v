// vtest vflags: -ownership
module pluginapi

import time

fn test_net_setting_hosts_preserves_pending_and_approved_snapshots() {
	shared := new_shared()
	plugin := 'net.setting.test'.to_owned()
	subject := 'installed:net.setting.test'.to_owned()
	capability := Capability{ kind: .net_setting, key: 'endpoint'.to_owned() }
	cap := capability.name()
	shared.add_ui(UiContribution{
		plugin:   plugin.clone()
		point:    'settings'
		key:      'main'
		settings: [SettingSchema{ key: 'endpoint', kind: .string, default_value: '"https://api.example"' }]
	})
	api := new_api(Package{ manifest: Manifest{ id: plugin.clone(), capabilities: [capability.clone()] } }, shared.clone())
	shared.set_grant(Grant{ subject: subject.clone(), confirmed: true })
	pending := api.net_setting_hosts(&subject)
	assert pending.len == 1
	assert pending[0].approved == none
	assert pending[0].pending or { '' } == 'api.example'
	shared.set_grant(Grant{
		subject:       subject.clone()
		confirmed:     true
		setting_hosts: {
			cap.clone(): 'api.example'.to_owned()
		}
	})
	approved := api.net_setting_hosts(&subject)
	assert approved[0].approved or { '' } == 'api.example'
	assert approved[0].pending == none
	// An old approval must not cover a different endpoint, and neither field
	// construction may consume the snapshot needed to decide the other field.
	shared.set_grant(Grant{
		subject:       subject.clone()
		confirmed:     true
		setting_hosts: {
			cap.clone(): 'old.example'.to_owned()
		}
	})
	changed := api.net_setting_hosts(&subject)
	assert changed[0].approved == none
	assert changed[0].pending or { '' } == 'api.example'
	shared.set_session_setting_host(&plugin, &cap, &Scope{ present: true, window: 'api.example'.to_owned() })
	session := api.net_setting_hosts(&subject)
	assert session[0].approved or { '' } == 'api.example'
	assert session[0].pending == none
	shared.set_session_setting_host(&plugin, &cap, &Scope{})
	forgotten := api.net_setting_hosts(&subject)
	assert forgotten[0].approved == none
	assert forgotten[0].pending or { '' } == 'api.example'
	assert approved[0].approved or { '' } == 'api.example'
}

fn test_child_cancellation_survives_intermediate_owner_release() {
	mut root := new_cancellation_token()
	mut child := root.child_token()
	mut descendant := child.child_token()
	mut peer := descendant.clone()
	child.drop()
	assert !root.is_cancelled()
	assert !descendant.is_cancelled()
	assert !peer.is_cancelled()
	root.cancel()
	root.drop()
	assert descendant.is_cancelled()
	assert peer.is_cancelled()
	descendant.drop()
	assert peer.is_cancelled()
	peer.drop()
}

fn test_host_locale_reaches_plugin_api_and_retains_owned_snapshots() {
	shared := new_shared()
	peer := shared.clone()
	api := new_api(Package{ manifest: Manifest{ id: 'locale.test' } }, shared.clone())
	mut tag := 'fr-CA'.to_owned()
	shared.set_locale(&tag)
	first := api.locale()
	tag = 'de-DE'.to_owned()
	assert first == 'fr-CA'
	assert peer.locale() == 'fr-CA'
	peer.set_locale(&tag)
	assert api.locale() == 'de-DE'
	assert first == 'fr-CA'
	assert tag == 'de-DE'
}

fn test_clearing_shared_workspace_releases_only_its_arc_owner() {
	host := new_host(Services{})
	host.add_project(Project{ root: '/workspace'.to_owned(), trusted: true })
	shared := new_shared()
	peer := shared.clone()
	shared.set_workspace(host.workspace())
	mut snapshot := shared.workspace() or { panic('missing workspace') }
	defer { snapshot.drop() }
	assert snapshot.cell.strong_count() == 2
	peer.clear_workspace()
	assert shared.workspace() == none
	assert snapshot.cell.strong_count() == 1
	assert snapshot.projects() == ['/workspace']
	assert host.cell.strong_count() == 1
}

fn test_host_replacement_and_revocation_do_not_affect_another_plugin() {
	shared := new_shared()
	peer := shared.clone()
	plugin := 'acme'.to_owned()
	other := 'acme.extra'.to_owned()
	point := 'settings'.to_owned()
	shared.add_ui(UiContribution{ plugin: plugin.clone(), point: point.clone(), key: 'old' })
	shared.add_ui(UiContribution{ plugin: other.clone(), point: point.clone(), key: 'other' })
	peer.replace_plugin_ui(&plugin, [UiContribution{ point: point.clone(), key: 'new' }])
	assert shared.ui_items(&point, &plugin).map(it.key) == ['new']
	assert shared.ui_items(&point, &other).map(it.key) == ['other']
	peer.replace_plugin_ui(&plugin, []UiContribution{})
	assert shared.ui_items(&point, &plugin).len == 0
	assert shared.ui_items(&point, &other).len == 1
	program := 'tool'.to_owned()
	root := window_scope('/project'.to_owned())
	for id in [plugin.clone(), other.clone()] {
		shared.approve_program(&id, &program, ProgramPin{ path: '/bin/tool', hash: 'hash' }, &Scope{})
		shared.approve_program(&id, &program, ProgramPin{ path: '/bin/tool', hash: 'hash' }, &root)
		shared.set_grant(Grant{ subject: id.clone(), confirmed: true })
	}
	peer.clear_program_pins(&plugin)
	peer.remove_grant(&plugin)
	cap := 'net:setting:endpoint'.to_owned()
	first_host := window_scope('example.com'.to_owned())
	second_host := window_scope('other.example'.to_owned())
	peer.set_session_setting_host(&plugin, &cap, &first_host)
	peer.set_session_setting_host(&other, &cap, &second_host)
	peer.set_session_setting_host(&plugin, &cap, &Scope{})
	mut state := <-shared.cell.get().state
	defer { shared.cell.get().state <- state }
	assert state.pins.len == 1
	assert state.project_pins.len == 1
	assert compound([other.clone(), 'process:tool']) in state.pins
	assert compound([other.clone(), 'process:tool', root.window.clone()]) in state.project_pins
	assert plugin !in state.grants
	assert state.grants[other].confirmed
	assert plugin !in state.session_setting_hosts
	assert state.session_setting_hosts[other][cap] == 'other.example'
}

fn host_subscription_validation(_ &string, _ &[]string, _ ?time.Duration) ! {}

fn test_host_observes_plugin_api_subscription_and_grant_changes() {
	shared := shared_with_services(''.to_owned(), Services{
		validate_path_filter: host_subscription_validation
	})
	api := new_api(Package{ manifest: Manifest{ id: 'subscriber', api_minor: 18 } }, shared.clone())
	api.subscribe(.file_opened)
	initial := shared.subscription_kinds()
	assert initial['subscriber'] == [.file_opened]
	kind := 'files-changed'.to_owned()
	api.subscribe_paths_with_options(&kind, ['src/**'.to_owned()], u32(250)) or { panic(err) }
	filters := shared.path_filters()
	assert filters.len == 1
	assert filters[0].plugin == 'subscriber'
	assert filters[0].kind == 'files-changed'
	assert filters[0].globs == ['src/**']
	assert shared.file_debounces()['subscriber'] == 250 * time.millisecond
	assert shared.subscription_kinds()['subscriber'].len == 2
	assert initial['subscriber'] == [.file_opened]
	// A broad subscription replaces the earlier path restriction/debounce.
	api.subscribe(.files_changed)
	assert 'subscriber' !in shared.file_debounces()
	assert shared.path_filters().len == 0
	assert filters[0].globs == ['src/**']
	assert shared.subscription_kinds()['subscriber'].len == 2
	api.unsubscribe(&kind)
	assert 'subscriber' !in shared.file_debounces()
	assert shared.subscription_kinds()['subscriber'] == [.file_opened]
	subject := 'installed:subscriber'.to_owned()
	shared.set_grant(Grant{ subject: subject.clone(), confirmed: true, net_hosts: ['example.com'.to_owned()] })
	snapshot := shared.grant_snapshot(&subject) or { panic('missing grant') }
	shared.remove_grant(&subject)
	assert shared.grant_snapshot(&subject) == none
	assert snapshot.confirmed
	assert snapshot.net_hosts == ['example.com']
}

fn test_open_settings_retains_page_through_validation_and_emission() {
	shared := new_shared()
	api := new_api(Package{ manifest: Manifest{ id: 'settings.test' } }, shared.clone())
	shared.add_ui(UiContribution{ plugin: 'settings.test', point: 'settings', key: 'main', pages: ['general'] })
	scope := window_scope('main'.to_owned())
	api.open_settings(&scope, OpenSettings{ page: 'general'.to_owned() }) or { panic(err) }
	events := shared.drain_events()
	assert events.len == 1
	assert events[0].kind == .open_settings
	assert events[0].text or { '' } == 'general'
	if _ := api.open_settings(&scope, OpenSettings{ page: 'missing'.to_owned() }) {
		assert false, 'unknown settings page was accepted'
	}
	assert shared.drain_events().len == 0
}
