module main

import vcsrepo

fn main() {
	url := 'https://example.test/repo.git'
	destination := '/tmp/openidea-clone'
	args := vcsrepo.clone_args(&url, &destination, u32(3), true) or { panic(err) }
	assert args[4] == '--recurse-submodules'
	mut repo := vcsrepo.new_repository('/repo', '/repo/.git', '/repo/.git', vcsrepo.Dependencies{})
	defer { repo.drop() }
	mut copy := repo.clone()
	defer { copy.drop() }
	repo.set_execution_allowed(true)
	mut scope := copy.execution_scope()
	assert vcsrepo.execution_allowed()
	scope.drop()
	assert !vcsrepo.execution_allowed()
	println('vcsrepo: native repository facade, typed imports and scoped execution ready')
}
