module main

import withost
import pluginapi

fn main() {
	path := 'C:/workspace/project'.to_owned()
	withost.validate_ui_path(&path) or { panic(err) }
	api := pluginapi.new_api(pluginapi.Package{ manifest: pluginapi.Manifest{ id: 'native.smoke'.to_owned(), api_minor: 18 } }, pluginapi.new_shared())
	mut store := withost.new_store(api, withost.StoreConfig{})
	handle := store.new_invocation() or { panic(err) }
	store.drop_invocation(handle)
	assert store.remaining() >= 0
	println('withost native ownership smoke passed')
}
