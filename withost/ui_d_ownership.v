module withost

import json2
import math

fn control(text &string) bool {
	for c in text.runes() { if c < 32 || (c >= 127 && c <= 159) { return true } }
	return false
}

pub fn validate_ui_path(path &string) ! {
	absolute := path.starts_with('/') || path.starts_with('\\\\') || (path.len >= 3 && (((*path)[0] >= `a` && (*path)[0] <= `z`) || ((*path)[0] >= `A` && (*path)[0] <= `Z`)) && (*path)[1] == `:` && (*path)[2] in [
		`/`,
		`\\`,
	])
	if !absolute || path.len > 8192 || control(path) {
		return invalid('expected an absolute UI directory path of at most 8192 bytes')
	}
}

pub fn status_menu(entries []StatusMenuEntry) ![]StatusMenuEntry {
	if entries.len > max_entries {
		return invalid('a status item menu has at most ${max_entries} entries')
	}
	mut checked_entries := []StatusMenuEntry{}
	for entry in entries {
		checked_entries << entry.clone()
		if entry.kind == .separator { continue }
		label := entry.label.clone()
		if label.trim_space() == '' || label.len > 256 || control(&label) {
			return invalid('invalid menu label ${label}')
		}
		if entry.kind == .action {
			if description := entry.description {
				if description.trim_space() == '' || description.len > 256 || control(&description) {
					return invalid('invalid menu description ${description}')
				}
			}
			if arg := entry.argument {
				if arg.len > 64 << 10 { return invalid('a menu argument is limited to 64 KiB') }
			}
		}
	}
	return checked_entries
}

pub fn notification_actions(actions []NotificationAction) ![]NotificationAction {
	if actions.len > max_actions {
		return invalid('a notification has at most ${max_actions} actions')
	}
	for a in actions {
		if a.label.trim_space() == '' || a.label.len > 256 || control(&a.label) {
			return invalid('invalid action label ${a.label}')
		}
		if arg := a.argument {
			if arg.len > 64 << 10 { return invalid('an action argument is limited to 64 KiB') }
		}
	}
	return actions
}

pub fn (mut s StoreData) ask(prompt Prompt) !MaybeStrings {
	mut client := s.client()
	if action := s.action_prompt_client {
		if prompt.kind in [.quick_pick, .confirm] || (prompt.kind == .input && !prompt.multiline) {
			client = some(action.clone())
		} else {
			s.require_interactive() or { return err }
		}
	} else {
		s.require_interactive() or { return err }
	}
	started := monotonic_now()
	defer { s.pause_budget(started) }
	return s.host.get().ask(&s.host.get().context, &client, prompt, &s.cancel) or { return err }
}

pub fn (mut s StoreData) ask_net(host &string) !MaybeBool {
	client := if s.user_invoked { s.client() } else { MaybeString{} }
	started := monotonic_now()
	defer { s.pause_budget(started) }
	return s.host.get().net_ask(&s.host.get().context, &s.subject, &client, host, &s.cancel) or { return err }
}

pub fn (mut s StoreData) pick_path(prompt Prompt) !MaybeString {
	answer := s.ask(prompt) or { return err }
	chosen := first(&answer)
	if path := chosen.value { validate_ui_path(&path) or { return err } }
	return chosen
}

pub fn (mut s StoreData) pick_prompt(title string, items []PickItem, multiple bool) !MaybeStrings {
	if items.len > max_pick_items { return invalid('more than ${max_pick_items} items') }
	mut checked := []PickItem{}
	for item in items {
		if item.key.len > max_pick_key {
			return invalid('an item key is longer than ${max_pick_key} bytes')
		}
		checked << PickItem{
			key:         item.key.clone()
			label:       clip(item.label.clone(), max_title)
			description: if cv := item.description {
				clip(cv.clone(), 1024)
			} else {
				none
			}
		}
	}
	return s.ask(Prompt{ kind: .quick_pick, title: clip(title, max_title), items: checked, multiple: multiple }) or { return err }
}

pub fn (s &StoreData) status_item_with_menu(item StatusItem, menu []StatusMenuEntry) !StatusItem {
	checked := status_menu(menu) or { return err }
	s.host.get().check_status_menu(&s.host.get().context, &checked) or { return err }
	return StatusItem{
		text:    clip(item.text.clone(), max_status_text)
		tooltip: if cv := item.tooltip {
			clip(cv.clone(), 1024)
		} else {
			none
		}
		command: if cv := item.command { clip(cv.clone(), 128) } else { none }
		menu:    checked
	}
}

pub fn (s &StoreData) notify(level NotificationLevel, title string, body string, actions []NotificationAction) ! {
	checked := notification_actions(actions) or { return err }
	client := s.client()
	s.host.get().notify(&s.host.get().context, &client, notification_level(level), clip(title, max_title), clip(body, 16 << 10), checked) or { return err }
}

pub fn (s &StoreData) notify_project(target Handle, level NotificationLevel, title string, body string, actions []NotificationAction) ! {
	project_actions := notification_actions(actions) or { return err }
	p := s.resource(target, .project) or { return err }
	s.host.get().notify_project(&s.host.get().context, &p.project.root, notification_level(level), clip(title, max_title), clip(body, 16 << 10), project_actions) or { return err }
}

pub fn (s &StoreData) show_notification(level NotificationLevel, title string, body string) {
	client := s.client()
	s.host.get().notify(&s.host.get().context, &client, notification_level(level), clip(title, max_title), clip(body, 16 << 10), []) or {}
}

fn clipped_status(item &StatusItem) StatusItem {
	return StatusItem{
		text:    clip(item.text.clone(), max_status_text)
		tooltip: if cv := item.tooltip {
			clip(cv.clone(), 1024)
		} else {
			none
		}
		command: if cv := item.command { clip(cv.clone(), 128) } else { none }
	}
}

pub fn (s &StoreData) set_status_item(id string, item StatusItem) ! {
	key := clip(id, 64)
	s.host.get().status_item(&s.host.get().context, &key, clipped_status(&item)) or { return err }
}

pub fn (s &StoreData) remove_status_item(id string) ! {
	key := clip(id, 64)
	s.host.get().status_item(&s.host.get().context, &key, none) or { return err }
}

pub fn (s &StoreData) set_window_status_item(id string, item StatusItem) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	key := clip(id, 64)
	s.host.get().window_status_item(&s.host.get().context, &client, &key, clipped_status(&item)) or { return err }
}

pub fn (s &StoreData) set_status_item_menu(id string, item StatusItem, menu []StatusMenuEntry) ! {
	checked_item := s.status_item_with_menu(item, menu) or { return err }
	key := clip(id, 64)
	s.host.get().status_item(&s.host.get().context, &key, checked_item) or { return err }
}

pub fn (s &StoreData) set_window_status_item_menu(id string, item StatusItem, menu []StatusMenuEntry) ! {
	s.require_window() or { return err }
	checked := s.status_item_with_menu(item, menu) or { return err }
	client := s.window() or { return err }
	key := clip(id, 64)
	s.host.get().window_status_item(&s.host.get().context, &client, &key, checked) or { return err }
}

pub fn (s &StoreData) remove_window_status_item(id string) ! {
	s.require_window() or { return err }
	client := s.window() or { return err }
	key := clip(id, 64)
	s.host.get().window_status_item(&s.host.get().context, &client, &key, none) or { return err }
}

pub fn (s &StoreData) set_console_rules(rules []ConsoleRule) ! {
	s.host.get().console_rules(&s.host.get().context, rules) or { return err }
}

pub fn (s &StoreData) set_context(key string, value ContextValue) ! {
	if key.len < 1 || key.len > 64 {
		return invalid('context key ${key}: expected 1-64 of A-Za-z0-9_-')
	}
	for c in key {
		if !(c >= `a` && c <= `z`) && !(c >= `A` && c <= `Z`) && !(c >= `0` && c <= `9`) && c !in [
			`_`,
			`-`,
		] {
			return invalid('context key ${key}: expected 1-64 of A-Za-z0-9_-')
		}
	}
	encoded := match value.kind {
		.flag { value.flag.str() }
		.number {
			if math.is_nan(value.number) || math.is_inf(value.number, 0) {
				return invalid('context value: not a finite number')
			}
			if math.floor(value.number) == value.number && math.abs(value.number) < 9e15 {
				i64(value.number).str()
			} else {
				value.number.str()
			}
		}
		.text {
			if value.text.len > 1024 {
				return invalid('context value: text longer than 1024 bytes')
			}
			json2.encode(value.text.clone())
		}
	}
	client := s.client()
	text := some(encoded)
	s.host.get().set_context(&s.host.get().context, &client, &key, &text) or { return err }
}

pub fn (s &StoreData) remove_context(key string) {
	client := s.client()
	s.host.get().set_context(&s.host.get().context, &client, &key, &MaybeString{}) or {}
}

pub fn (s &StoreData) copy_to_clipboard(text string) ! {
	s.require(Capability{ kind: .clipboard }) or { return err }
	client := s.client()
	s.host.get().copy_to_clipboard(&s.host.get().context, &client, clip(text, max_text)) or { return err }
}

pub fn (mut s StoreData) read_clipboard() !ClipboardContent {
	s.require(Capability{ kind: .clipboard_read }) or { return err }
	if !s.user_invoked || s.invocation.command_chain.len > 0 || s.invocation.client == none {
		return denied('clipboard.read (only in a command or view action the user ran)')
	}
	client := s.window() or { return err }
	started := monotonic_now()
	content := s.host.get().read_clipboard(&s.host.get().context, &client, &s.cancel) or {
		s.pause_budget(started)
		return err
	}
	s.pause_budget(started)
	if text := content.text {
		if text.len > max_clipboard_bytes {
			return failed('the clipboard holds more than ${max_clipboard_bytes >> 20} MiB')
		}
	}
	if bytes := content.image {
		if bytes.len > max_clipboard_bytes {
			return failed('the clipboard holds more than ${max_clipboard_bytes >> 20} MiB')
		}
	}
	return content
}

pub fn (s &StoreData) open_url(url string) ! {
	trimmed := url.trim_space()
	if (!(trimmed.starts_with('http://') || trimmed.starts_with('https://'))) || trimmed.len > 8192 {
		return invalid('${url}: expected an http:// or https:// URL')
	}
	client := s.client()
	s.host.get().open_url(&s.host.get().context, &client, trimmed.clone()) or { return err }
}

pub fn (mut s StoreData) pick(title string, items []PickItem) !MaybeString {
	answer := s.pick_prompt(title, items, false) or { return err }
	return first(&answer)
}

pub fn (mut s StoreData) pick_many(title string, items []PickItem) !MaybeStrings {
	return s.pick_prompt(title, items, true) or { return err }
}

pub fn (mut s StoreData) pick_directory(title string, initial ?string) !MaybeString {
	if path := initial { validate_ui_path(&path) or { return err } }
	return s.pick_path(Prompt{
		kind:    .pick_directory
		title:   clip(title, max_title)
		initial: if v := initial {
			v.clone()
		} else {
			none
		}
	}) or { return err }
}

pub fn (mut s StoreData) pick_file(title string, dialog FileDialog) !MaybeString {
	mut filters := []FileFilter{}
	for f in dialog.filters[..min(dialog.filters.len, max_file_filters)] {
		mut extensions := []string{}
		for e in f.extensions[..min(f.extensions.len, max_file_filters)] {
			extensions << clip(e.clone(), max_pick_key)
		}
		filters << FileFilter{ name: clip(f.name.clone(), max_title), extensions: extensions }
	}
	mut name := ?string(none)
	if n := dialog.name {
		base := n.replace('\\', '/').all_after_last('/')
		if base !in ['', '.', '..'] { name = clip(base.clone(), max_title) }
	}
	return s.pick_path(Prompt{ kind: .pick_file, title: clip(title, max_title), save: dialog.save, name: name, filters: filters }) or { return err }
}

pub fn (mut s StoreData) input(prompt string, value ?string) !MaybeString {
	answer := s.ask(Prompt{
		kind:  .input
		title: clip(prompt, max_title)
		value: if cv := value {
			clip(cv.clone(), 4096)
		} else {
			none
		}
	}) or { return err }
	return first(&answer)
}

pub fn (mut s StoreData) input_multiline(prompt string, value ?string) !MaybeString {
	answer := s.ask(Prompt{
		kind:      .input
		title:     clip(prompt, max_title)
		value:     if cv := value {
			clip(cv.clone(), 4096)
		} else {
			none
		}
		multiline: true
	}) or { return err }
	return first(&answer)
}

pub fn (mut s StoreData) confirm(title string, body string) !bool {
	answer := s.ask(Prompt{ kind: .confirm, title: clip(title, max_title), message: clip(body, 16 << 10) }) or { return err }
	return answer.value != none
}

pub fn (s &StoreData) locale() !string {
	return s.host.get().locale(&s.host.get().context) or { return err }
}

pub fn (s &StoreData) storage_get(key string) !MaybeString {
	s.require(Capability{ kind: .storage }) or { return err }
	return s.host.get().storage_get(&s.host.get().context, &key) or { return err }
}

pub fn (s &StoreData) storage_set(key string, value string) ! {
	s.require(Capability{ kind: .storage }) or { return err }
	v := some(value)
	s.host.get().storage_set(&s.host.get().context, &key, &v) or { return err }
}

pub fn (s &StoreData) storage_delete(key string) ! {
	s.require(Capability{ kind: .storage }) or { return err }
	s.host.get().storage_set(&s.host.get().context, &key, &MaybeString{}) or { return err }
}

pub fn (s &StoreData) storage_keys(prefix string) ![]string {
	s.require(Capability{ kind: .storage }) or { return err }
	return s.host.get().storage_keys(&s.host.get().context, &prefix) or { return err }
}
