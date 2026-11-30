// vtest vflags: -ownership
module pluginhost

import json2
import os

// These fixtures are local to this test file because each V test is compiled
// separately. No Wasm runtime or filesystem installation adapter is needed.
fn migration_test_dir(name string) string {
	path := os.join_path(os.temp_dir(), 'openidea-pluginhost-migration-${name}-${monotonic_now()}')
	os.mkdir_all(path.clone()) or { panic(err) }
	return path
}

fn migration_test_recover(_ &string) ! {}

fn migration_test_manifest(_ &string) !Manifest {
	return Manifest{
		id:       'legacy.plugin'
		name:     'Legacy plugin'
		version:  '1.0.0'
		required: ['events', 'process:compiler']
		optional: ['net:ask']
	}
}

fn migration_test_unavailable(requests &[]GrantRequest, _ &map[string]Grant) !map[string]Grant {
	assert requests.len == 1
	assert requests[0].subject == 'installed:legacy.plugin'
	assert requests[0].required == ['events', 'process:compiler']
	assert requests[0].optional == ['net:ask']
	return error('injected migration dependency failure')
}

fn migration_test_complete(requests &[]GrantRequest, ledger &map[string]Grant) !map[string]Grant {
	mut result := map[string]Grant{}
	for subject, grant in *ledger { result[subject.clone()] = grant.clone() }
	for request in *requests {
		if request.subject in result { continue }
		result[request.subject.clone()] = Grant{
			confirmed:  true
			ask_on_use: true
			version:    request.version.clone()
			hash:       request.package_hash.clone()
			granted:    ['events']
		}
	}
	return result.clone()
}

fn migration_test_pending(host &PluginHost) bool {
	state := <-host.cell.get().state
	value := state.needs_migration
	host.cell.get().state <- state
	return value
}

fn migration_test_stored(host &PluginHost, subject &string) Grant {
	state := <-host.cell.get().state
	grant := state.ledger[*subject].clone()
	host.cell.get().state <- state
	return grant
}

fn test_denied_decisions_publish_host_cleanup_before_persistence() {
	for confirmed in [false, true] {
		root := migration_test_dir('denied-${confirmed}')
		defer { os.rmdir_all(root.clone()) or {} }
		mut host := new_host(root.clone(), Services{ recover: migration_test_recover }, Limits{}) or { panic(err) }
		defer { host.drop() }
		subject := 'installed:denied'.to_owned()
		host.publish_grant(&subject, &Grant{
			confirmed:     confirmed
			version:       '1.0.0'
			hash:          'old-package'
			granted:       ['events', 'net:ask', 'net:setting:old', 'net:setting:keep']
			net_hosts:     ['old.example']
			setting_hosts: {
				'net:setting:old':  'old.example'
				'net:setting:keep': 'keep.example'
			}
		})
		request := GrantRequest{
			subject:      subject.clone()
			plugin_id:    'denied'
			version:      '2.0.0'
			package_hash: 'new-package'
			required:     ['process:compiler']
			optional:     ['net:setting:keep']
		}
		decision := host.decide(&request)
		assert !decision.allowed
		assert decision.pending == ['process:compiler']
		stored := migration_test_stored(&host, &subject)
		assert stored.net_hosts.len == 0
		assert 'net:setting:old' !in stored.setting_hosts
		assert stored.setting_hosts['net:setting:keep'] == 'keep.example'
		assert stored.version == '1.0.0' && stored.hash == 'old-package'
		assert stored.confirmed == confirmed
		shared := host.cell.get().shared.grant_snapshot(&subject) or { panic('missing shared grant') }
		assert shared.net_hosts.len == 0 && 'net:setting:old' !in shared.setting_hosts
		assert shared.setting_hosts['net:setting:keep'] == 'keep.example'
		host.save_ledger()
		mut reopened := new_host(root.clone(), Services{ recover: migration_test_recover }, Limits{}) or { panic(err) }
		defer { reopened.drop() }
		restored := migration_test_stored(&reopened, &subject)
		assert restored.net_hosts.len == 0 && 'net:setting:old' !in restored.setting_hosts
		assert restored.setting_hosts['net:setting:keep'] == 'keep.example'
	}
}

fn test_failed_migration_remains_pending_after_ordinary_save_and_reopen() {
	root := migration_test_dir('retry')
	defer { os.rmdir_all(root.clone()) or {} }
	installed := [os.join_path(root.clone(), 'legacy.plugin')]
	mut host := new_host(root.clone(), Services{
		recover:        migration_test_recover
		load_manifest:  migration_test_manifest
		migrate_ledger: migration_test_unavailable
	}, Limits{}) or { panic(err) }
	defer { host.drop() }
	assert migration_test_pending(&host)
	host.migrate_grants(&installed)
	assert migration_test_pending(&host)
	events := host.drain_events()
	assert events.len == 1
	assert events[0].kind == 'dependency_unavailable'
	assert events[0].body.contains('injected migration dependency failure')

	// An ordinary confirmation still has to be saved, even while the external
	// migration dependency is unavailable. It must not mark migration complete.
	ordinary := GrantRequest{
		subject:      'installed:new.plugin'
		plugin_id:    'new.plugin'
		version:      '2.0.0'
		package_hash: 'new-package'
		required:     ['events']
	}
	host.record_consent(&ordinary, &Consent{}, none)
	assert migration_test_pending(&host)
	ledger_path := os.join_path(root.clone(), 'grants.v.json')
	text := os.read_file(ledger_path.clone()) or { panic(err) }
	saved := read_native_ledger(&text)
	assert !saved.migrated
	assert saved.grants['installed:new.plugin'].confirmed
	assert !os.exists(ledger_path + '.tmp')

	mut reopened := new_host(root.clone(), Services{
		recover:        migration_test_recover
		load_manifest:  migration_test_manifest
		migrate_ledger: migration_test_complete
	}, Limits{}) or { panic(err) }
	defer { reopened.drop() }
	assert migration_test_pending(&reopened)
	reopened.migrate_grants(&installed)
	assert !migration_test_pending(&reopened)
	new_subject := 'installed:new.plugin'.to_owned()
	retained := migration_test_stored(&reopened, &new_subject)
	assert retained.confirmed && retained.hash == 'new-package'
	legacy_subject := 'installed:legacy.plugin'.to_owned()
	legacy := migration_test_stored(&reopened, &legacy_subject)
	assert legacy.confirmed && legacy.ask_on_use && legacy.granted == ['events']
	decision := reopened.decide(&GrantRequest{
		subject:   legacy_subject.clone()
		plugin_id: 'legacy.plugin'
		version:   '1.0.0'
		required:  ['events', 'process:compiler']
		optional:  ['net:ask']
	})
	assert decision.allowed && decision.pending == ['process:compiler']
	assert decision.granted == ['events']

	// A completed migration must stay complete and never call the unavailable
	// adapter again when the saved host is subsequently reopened.
	mut completed := new_host(root.clone(), Services{
		recover:        migration_test_recover
		load_manifest:  migration_test_manifest
		migrate_ledger: migration_test_unavailable
	}, Limits{}) or { panic(err) }
	defer { completed.drop() }
	assert !migration_test_pending(&completed)
	completed.migrate_grants(&installed)
	assert completed.drain_events().len == 0
}

fn test_native_ledger_accepts_legacy_maps_and_rejects_partial_envelopes() {
	text := json2.encode({
		'installed:retained': Grant{ confirmed: true, granted: ['events'] }
	})
	legacy := read_native_ledger(&text)
	assert legacy.migrated && legacy.grants['installed:retained'].confirmed
	for malformed in ['not json', '{"grants":{}}', '{"format":1,"grants":{}}',
		'{"format":99,"migrated":true,"grants":{}}'] {
		value := read_native_ledger(&malformed)
		assert !value.migrated && value.grants.len == 0
	}
}

fn test_event_queue_keys_preserve_optional_presence() {
	assert key_of(&QueueKey{ plugin: 'sample' }) != key_of(&QueueKey{ plugin: 'sample', client: '' })
	assert key_of(&QueueKey{ plugin: 'sample', client: 'none' }) != key_of(&QueueKey{ plugin: 'sample' })
	keys := [FilesQueueKey{}, FilesQueueKey{ client: '' }, FilesQueueKey{ root: '' },
		FilesQueueKey{ client: '', root: '' }]
	mut seen := map[string]bool{}
	for key in keys {
		encoded := mailbox_key(&key)
		assert encoded !in seen
		seen[encoded] = true
	}
	assert seen.len == 4
}
