module sdkdiscover

import os
import os.filelock
import time

// The fixture owns a real OS file lock until its substituted drive is removed.
// Explicit deferred release keeps all ordinary V owning fields under normal Drop.
struct Subst {
	name string
	root string
mut:
	gate filelock.FileLock
}

fn new_subst(target &string) !Subst {
	$if windows {
		lock_path := os.join_path(os.temp_dir(), 'openidea-sdk-subst.lock')
		mut file := os.open_file(lock_path, 'a')!
		file.close()
		mut gate := filelock.new_file(lock_path, filelock.LockOptions{})
		gate.acquire()!
		marker := filename(target) + '.subst'
		os.write_file(join(target, marker), '')!
		for n := int(`Z`); n >= int(`D`); n-- {
			name := u8(n).ascii_str() + ':'
			root := name + '\\'
			if os.exists(root) { continue }
			if _ := query('subst'.to_owned(), [name.clone(), target.clone()], 4 * time.second) {
				if os.exists(join(root, marker)) {
					return Subst{ name: name.clone(), root: root.clone(), gate: gate }
				}
			}
		}
		gate.release()
		return error('no free drive for Maven path verification')
	} $else {
		return error('SUBST fixture requires Windows')
	}
}

fn (mut s Subst) release_mapping() {
	$if windows {
		_ = query('subst'.to_owned(), [s.name.clone(), '/D'], 4 * time.second)
	}
	s.gate.release()
}

fn maven_install(home &string) {
	os.mkdir_all(join(home, 'bin'.to_owned())) or { panic(err) }
	os.mkdir_all(join(home, 'lib'.to_owned())) or { panic(err) }
	os.write_file(join(home, 'bin/mvn.cmd'.to_owned()), '@echo off\n') or { panic(err) }
	os.write_file(join(home, 'lib/maven-core-3.9.16.jar'.to_owned()), '') or { panic(err) }
}

fn test_mapped_maven_home_and_launcher_keep_their_drive() {
	$if windows {
		mapped := windows_temp_root('mapped-maven'.to_owned())
		defer { os.rmdir_all(mapped) or {} }
		maven_install(join(mapped, 'apache-maven'.to_owned()))
		mut drive := new_subst(mapped) or { panic(err) }
		defer { drive.release_mapping() }
		home := join(drive.root, 'apache-maven'.to_owned())
		launcher := join(home, 'bin/mvn.cmd'.to_owned())
		assert canonical(home) or { '' } != home
		assert launch_path(home) or { '' } == home
		assert launch_path(launcher) or { '' } == launcher
		assert maven_home(home) or { '' } == home
		assert maven_version(home) or { '' } == '3.9.16'
		jdk_home := join(drive.root, 'jdk'.to_owned())
		windows_touch(join(jdk_home, 'bin/java.exe'.to_owned()))
		os.write_file(join(jdk_home, 'release'.to_owned()), 'JAVA_VERSION="17.0.9"\n') or { panic(err) }
		// The dependency's path contract is the same launch-path resolver used by
		// the JDK DTO boundary; its full registry is supplied through Services.
		jdk := Jdk{ home: launch_path(jdk_home) or { panic('missing JDK') }, major: 17 }
		assert jdk.home == jdk_home
	}
}

fn test_a_launcher_link_outside_the_mapped_root_still_finds_its_install() {
	$if windows {
		mapped := windows_temp_root('mapped-link'.to_owned())
		defer { os.rmdir_all(mapped) or {} }
		real := windows_temp_root('real-maven'.to_owned())
		defer { os.rmdir_all(real) or {} }
		maven_install(real)
		mut drive := new_subst(mapped) or { panic(err) }
		defer { drive.release_mapping() }
		link := join(mapped, 'shims'.to_owned())
		cmd := os.getenv_opt('COMSPEC') or { 'cmd.exe' }
		_ = query(cmd, ['/D', '/C', 'mklink', '/J', link.clone(), join(real, 'bin'.to_owned())], 4 * time.second) or { panic('cannot create test junction') }
		launcher := launch_path(join(drive.root, 'shims/mvn.cmd'.to_owned())) or { panic('missing launcher') }
		assert launcher == canonical(join(real, 'bin/mvn.cmd'.to_owned())) or { '' }
		home := maven_home(grandparent(launcher) or { '' }) or { panic('missing Maven') }
		assert home == canonical(real) or { '' }
	}
}

fn windows_temp_root(name &string) string {
	path := os.join_path(os.temp_dir(), 'sdkdiscover-${*name}-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn windows_touch(path &string) {
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path.clone(), '') or { panic(err) }
}
