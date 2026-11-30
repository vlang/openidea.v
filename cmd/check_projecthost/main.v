module main

import projecthost

fn main() {
	root := '/work/project'.to_owned()
	assert projecthost.project_key(&root).len == 16
	assert projecthost.history_retention(&projecthost.Settings{ local_history_max_mb: 0 }).max_bytes == 1024 * 1024
}
