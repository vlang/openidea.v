module main

import pluginruntime

fn main() {
	names := ['openidea:plugin/types@1.0.0', 'openidea:plugin/tasks@1.19.0']
	version := pluginruntime.component_api(&names) or { panic(err) }
	assert version.present && version.value.major == 1 && version.value.minor == 19
	host := pluginruntime.host_api()
	pluginruntime.check_api(&version.value, &host) or { panic(err) }
	assert pluginruntime.clip('a😀b'.to_owned(), 4) == 'a'
	mut cancel := pluginruntime.new_call_cancel()
	token := cancel.token()
	cancel.cancel_soft()
	assert token.is_cancelled() && !cancel.is_set()
	cancel.reset()
	assert !cancel.token().is_cancelled()
	cancel.cancel()
	assert cancel.is_set() && cancel.token().is_cancelled()
	cancel.drop()
	println('pluginruntime ownership policies passed')
}
