module main

import javasdk
import os
import time

fn main() {
	assert javasdk.parse_release('JAVA_VERSION="1.8.0_372"'.to_owned()) or { 0 } == 8
	assert javasdk.manifest_min_java('Bundle-RequiredExecutionEnvironment: JavaSE-25\n'.to_owned()) or { 0 } == 25
	assert javasdk.java_build_version() == '92cc5db683b0c231'
	dir := os.join_path(os.temp_dir(), 'check-javasdk-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(dir) or {} }
	jar := javasdk.kotlin_bridge_bundle(dir) or { panic('bundle installation failed') }
	assert os.is_file(jar)
	assert javasdk.junit_launcher(&['/lib/junit-4.13.2.jar']).kind == .junit4
	println('javasdk smoke passed')
}
