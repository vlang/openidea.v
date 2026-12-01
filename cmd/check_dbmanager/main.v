module main

import dbmanager

fn main() {
	target := 'source:other'.to_owned()
	id, database := dbmanager.split_target(&target)
	assert id == 'source'
	assert database == ?string('other')
	mut manager := dbmanager.new('project'.to_owned(), 'passwords'.to_owned(), 'history'.to_owned())
	defer { manager.drop() }
	manager.sources() or {
		assert err.msg().contains('load_sources')
		return
	}
	assert false
}
