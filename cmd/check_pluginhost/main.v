module main

import os
import pluginhost

fn main() {
	dir := os.join_path(os.temp_dir(), 'openidea-pluginhost-smoke')
	mut host := pluginhost.new_host(dir, pluginhost.Services{}, pluginhost.Limits{}) or { panic(err) }
	defer { host.drop() }
	alias := host.clone()
	tag := 'en-GB'.to_owned()
	alias.set_ui_locale(&tag)
	assert host.ui_locale() == 'en-GB'
	assert host.instances() == 0
	glob := '**/*Mapper.xml'.to_owned()
	path := 'src/main/UserMapper.xml'.to_owned()
	assert pluginhost.glob_match(&glob, &path)
	assert host.wait_events(0)
	println('pluginhost ownership state passed')
}
