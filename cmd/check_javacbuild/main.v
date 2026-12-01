module main

import javacbuild

fn main() {
	env := map[string]string{}
	executable := javacbuild.find_javac(&env)
	assert executable.starts_with('javac')
	mut token := javacbuild.new_cancellation_token()
	defer { token.drop() }
	assert !token.is_cancelled()
	token.cancel()
	assert token.is_cancelled()
	root := '.'
	model := javacbuild.BuildModel{}
	assert !javacbuild.has_gradle_file_target(&root, &model, &root)
	modules := []string{}
	javacbuild.module_classpaths(&root, &model, &modules, false, none, &root, &token) or {
		assert err.code() == int(javacbuild.ErrorKind.cancelled)
		return
	}
	assert false, 'cancelled launches must fail before inspecting the project'
}
