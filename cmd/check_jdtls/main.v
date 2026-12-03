module main

import jdtls
import x.json2

fn main() {
	value := json2.decode[json2.Any]('{"projectRoot":"file:/project","classpaths":["/project/target/classes"],"modulepaths":[]}') or { panic(err) }
	cp := jdtls.parse_classpaths(&value)
	assert cp.project_root or { '' } == '/project'
	assert cp.class_paths == ['/project/target/classes']
	assert jdtls.java_build_status_from_code(2) == .with_errors
	mut manager := jdtls.new_manager('/project', jdtls.MissingHost{})
	defer { manager.drop() }
	mut cancel := jdtls.new_cancellation_token()
	defer { cancel.drop() }
	cancel.cancel()
	root := '/project'
	manager.jdtls(&root, &cancel) or {
		assert err.msg() == 'operation cancelled'
		return
	}
	assert false, 'cancelled requests must fail before starting the server'
}
