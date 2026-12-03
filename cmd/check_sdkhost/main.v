module main

import sdkhost

fn main() {
	mut client := sdkhost.new_client(sdkhost.HostApi{})
	key := 'smoke'
	client.storage_get(&key) or { assert err.msg().contains('unavailable') }
	client.drop()
	println('sdkhost smoke passed')
}
