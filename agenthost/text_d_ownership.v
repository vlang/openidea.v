module agenthost

import agentmanager

fn rust_white(c rune) bool {
	return c in [rune(9), 10, 11, 12, 13, 32, 0x85, 0xa0, 0x1680, 0x2028, 0x2029, 0x202f, 0x205f,
		0x3000] || (c >= 0x2000 && c <= 0x200a)
}

fn rust_trim(text string) string {
	runes := text.runes()
	mut a := 0
	mut b := runes.len
	for a < b && rust_white(runes[a]) { a++ }
	for b > a && rust_white(runes[b - 1]) { b-- }
	return runes[a..b].string()
}

fn rust_lines(text &string) []string {
	if text.len == 0 { return []string{} }
	parts := text.split('\n'.to_owned())
	mut out := []string{}
	for i, part in parts {
		if i == parts.len - 1 && part.len == 0 { continue }
		if part.ends_with('\r'.to_owned()) && i < parts.len - 1 {
			out << part[..part.len - 1].clone()
		} else {
			out << part.clone()
		}
	}
	return out
}

fn (c &HostConfig) system_home_copy() ?string {
	if value := c.system_home { return value.clone() }
	return none
}

fn (c &HostConfig) home_copy() ?string {
	if value := c.home_dir { return value.clone() }
	return none
}

fn (r &HttpResponse) read_error_copy() ?string {
	if value := r.read_error { return value.clone() }
	return none
}

fn task_root_copy(r &agentmanager.NewAgentTask) ?string {
	if value := r.project_root { return value.clone() }
	return none
}

fn input_command_copy(r &agentmanager.McpServerInput) ?string {
	if value := r.command { return value.clone() }
	return none
}

fn input_url_copy(r &agentmanager.McpServerInput) ?string {
	if value := r.url { return value.clone() }
	return none
}
