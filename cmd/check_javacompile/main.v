module main

import javacompile

fn main() {
	mut cancel := javacompile.new_cancellation_token()
	defer { cancel.drop() }
	program := 'cmake'
	root := '/project'
	step := javacompile.cmake_step(&program, ['--build', 'build dir'], '/project'.to_owned(), map[string]string{})
	assert step.display() == 'cmake --build "build dir"'
	assert javacompile.utf16_col('a😀b', 6, .byte) == 3
	mut events := javacompile.IgnoreEvents{}
	result := javacompile.run(&root, &javacompile.BuildPlan{ title: 'empty' }, &cancel, &javacompile.MissingParser{}, &javacompile.NativeProcessFactory{}, mut events) or { panic(err) }
	assert result.success
}
