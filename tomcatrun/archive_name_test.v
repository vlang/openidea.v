module tomcatrun

import os
import time

fn name_fixture(file string) string {
	return os.join_path(@VMODROOT, 'tomcatrun', 'fixtures', file)
}

fn name_fixture_destination() string {
	path := os.join_path(os.temp_dir(), 'openidea-tomcat-names-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn test_archive_names_decode_utf8_cp437_and_unicode_extras() {
	root := name_fixture_destination()
	defer { os.rmdir_all(root) or {} }
	war := name_fixture('name_encoding.war')
	explode(&war, &root, false)!
	expected := {
		'café.txt':          'cp437 resource'
		'normal-Юникод.txt': 'unflagged utf8 resource'
		'modern-é.txt':      'unicode override'
		'bad-crc.txt':       'ignored invalid CRC'
		'bad-utf8.txt':      'ignored invalid UTF8'
		'last-extra.txt':    'last original-CRC override'
		'ré.txt':            'raw UTF8 lookup wins'
	}
	for name, content in expected {
		assert os.read_file(os.join_path(root, name))! == content
	}
	for name in ['legacy-name.txt', 'must-not-exist.txt', 'duplicate-extra.txt', 'first-extra.txt'] {
		assert !os.exists(os.join_path(root, name))
	}
}

fn test_archive_name_lookup_tries_raw_names_before_decoded_names() {
	war := name_fixture('name_encoding.war')
	name := 'ré.txt'
	assert archive_text(&war, &name)! == 'raw UTF8 lookup wins'
	legacy := name_fixture('name_encoding_lookup.war')
	decoded := 'café.txt'
	assert archive_text(&legacy, &decoded)! == 'cp437 fallback lookup'
	unicode := name_fixture('unicode_descriptor.war')
	context := deployed_context_xml(&unicode, true)
	assert context.contains('<Resource name="unicode"/>')
	assert context.contains('reloadable="true"')
}

fn test_duplicate_entries_keep_the_last_value_and_unchanged_class_timestamp() {
	root := name_fixture_destination()
	defer { os.rmdir_all(root) or {} }
	war := name_fixture('name_encoding.war')
	mut archive := open_zip(&war)!
	defer { archive.drop() }
	assert archive.total()! == 10
	context := deployed_context_xml(&war, false)
	assert context.contains('<Resource name="last"/>')
	assert !context.contains('<Resource name="first"/>')
	explode(&war, &root, false)!
	class_file := os.join_path(root, 'WEB-INF/classes/Duplicate.class')
	assert os.read_file(class_file)! == 'final duplicate class'
	os.utime(class_file, 1700000000, 1700000000)!
	before := modified_ns(&class_file)
	explode(&war, &root, false)!
	assert modified_ns(&class_file) == before
}

fn test_invalid_unicode_override_paths_and_short_fields_are_rejected() {
	root := name_fixture_destination()
	defer { os.rmdir_all(root) or {} }
	for file in ['unicode_name_nul.war', 'unicode_name_short.war'] {
		war := name_fixture(file)
		mut rejected := false
		explode(&war, &root, false) or { rejected = true }
		assert rejected
	}
	assert os.ls(root)!.len == 0
}
