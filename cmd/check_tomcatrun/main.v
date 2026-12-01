module main

import tomcatrun

fn main() {
	assert tomcatrun.context_name('/demo/web'.to_owned())! == 'demo#web'
	xml := '<Server port="8005"><Service><Connector port="8080"/></Service></Server>'
	patched := tomcatrun.patch_server_xml(&xml, 18080, 18005, 'owned'.to_owned())!
	assert patched.contains('port="18080"')
	assert patched.contains('shutdown="owned"')
	println('tomcatrun: native isolated deployment and configuration smoke passed')
}
