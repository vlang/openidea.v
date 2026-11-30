module withost

import pluginapi
import time
import math
import json2

pub fn (s &StoreData) log(level LogLevel, message string) {
	text := clip(&message, max_text)
	s.services.log(&s.plugin_id, level, &text)
}

fn validate_status_menu_entry(entry &pluginapi.StatusMenuEntry) ! {
	if entry.kind != .separator {
		if entry.label.trim_space().len == 0 || entry.label.len > 256 || has_controls(&entry.label) {
			return invalid('invalid menu label ${entry.label}')
		}
	}
	if entry.kind == .action {
		if description := entry.description {
			if description.trim_space().len == 0 || description.len > 256 || has_controls(&description) {
				return invalid('invalid menu description ${description}')
			}
		}
		if argument := entry.argument {
			if argument.len > 64 << 10 { return invalid('a menu argument is limited to 64 KiB') }
		}
	}
}

pub fn status_menu(entries []pluginapi.StatusMenuEntry) ![]pluginapi.StatusMenuEntry {
	if entries.len > max_menu_entries {
		return invalid('a status item menu has at most ${max_menu_entries} entries')
	}
	mut out := []pluginapi.StatusMenuEntry{}
	for entry in entries {
		validate_status_menu_entry(&entry) or { return err }
		out << entry.clone()
	}
	return out
}

fn validate_notification_action(action &pluginapi.NotificationAction) ! {
	if action.label.trim_space().len == 0 || action.label.len > 256 || has_controls(&action.label) {
		return invalid('invalid action label ${action.label}')
	}
	if argument := action.argument {
		if argument.len > 64 << 10 { return invalid('an action argument is limited to 64 KiB') }
	}
}

pub fn notification_actions(actions []pluginapi.NotificationAction) ![]pluginapi.NotificationAction {
	if actions.len > max_actions {
		return invalid('a notification has at most ${max_actions} actions')
	}
	mut out := []pluginapi.NotificationAction{}
	for action in actions {
		validate_notification_action(&action) or { return err }
		out << action.clone()
	}
	return out
}

fn clipped_status(item &pluginapi.StatusItem) pluginapi.StatusItem {
	return pluginapi.StatusItem{ text: clip(&item.text, max_status_text), tooltip: opt_clip(item.tooltip, 1024), command: opt_clip(item.command, 128) }
}

pub fn (s &StoreData) status_item_with_menu(item pluginapi.StatusItem, menu []pluginapi.StatusMenuEntry) !pluginapi.StatusItem {
	checked_3 := status_menu(menu) or { return err }
	mut result := clipped_status(&item)
	result.menu = checked_3
	s.host().check_status_menu(&result) or { return err }
	return result
}

pub fn (s &StoreData) notify(level pluginapi.NotificationLevel, title string, body string, actions []pluginapi.NotificationAction) ! {
	checked_4 := notification_actions(actions) or { return err }
	s.host().notify(&s.invocation.client, notification_level(level), clip(&title, max_title), clip(&body, 16 << 10), checked_4) or { return err }
}

pub fn (s &StoreData) notify_project(target Resource, level pluginapi.NotificationLevel, title string, body string, actions []pluginapi.NotificationAction) ! {
	checked_5 := notification_actions(actions) or { return err }
	root := s.project_root(target) or { return err }
	s.host().notify_project(&root, notification_level(level), clip(&title, max_title), clip(&body, 16 << 10), checked_5) or { return err }
}

pub fn (s &StoreData) show_notification(level pluginapi.NotificationLevel, title string, body string) {
	s.host().notify(&s.invocation.client, notification_level(level), clip(&title, max_title), clip(&body, 16 << 10), []pluginapi.NotificationAction{}) or {}
}

pub fn (s &StoreData) set_status_item(id string, item pluginapi.StatusItem) {
	key := clip(&id, 64)
	s.host().status_item(&key, clipped_status(&item))
}

pub fn (s &StoreData) remove_status_item(id string) {
	key := clip(&id, 64)
	s.host().status_item(&key, none)
}

pub fn (s &StoreData) set_window_status_item(id string, item pluginapi.StatusItem) ! {
	s.require_window() or { return err }
	key := clip(&id, 64)
	s.host().window_status_item(&s.invocation.client.window, &key, clipped_status(&item)) or { return err }
}

pub fn (s &StoreData) set_status_item_menu(id string, item pluginapi.StatusItem, menu []pluginapi.StatusMenuEntry) ! {
	checked_10 := s.status_item_with_menu(item, menu) or { return err }
	key := clip(&id, 64)
	s.host().status_item(&key, checked_10)
}

pub fn (s &StoreData) set_window_status_item_menu(id string, item pluginapi.StatusItem, menu []pluginapi.StatusMenuEntry) ! {
	s.require_window() or { return err }
	checked_11 := s.status_item_with_menu(item, menu) or { return err }
	key := clip(&id, 64)
	s.host().window_status_item(&s.invocation.client.window, &key, checked_11) or { return err }
}

pub fn (s &StoreData) remove_window_status_item(id string) ! {
	s.require_window() or { return err }
	key := clip(&id, 64)
	s.host().window_status_item(&s.invocation.client.window, &key, none) or { return err }
}

pub fn (s &StoreData) set_console_rules(rules []pluginapi.ConsoleRule) ! {
	s.host().console_rules(rules) or { return err }
}

pub fn (s &StoreData) set_context(key string, value ContextValue) ! {
	if key.len < 1 || key.len > 64 { return invalid('context key: expected 1-64 of A-Za-z0-9_-') }
	for b in key.bytes() {
		if !((b >= `a` && b <= `z`) || (b >= `A` && b <= `Z`) || (b >= `0` && b <= `9`) || b in [
			`_`,
			`-`,
		]) {
			return invalid('context key: expected 1-64 of A-Za-z0-9_-')
		}
	}
	encoded := match value {
		bool { value.str() }
		f64 {
			if math.is_nan(value) || math.is_inf(value, 0) {
				return invalid('context value: not a finite number')
			}
			if math.floor(value) == value && math.abs(value) < 9e15 {
				i64(value).str()
			} else {
				value.str()
			}
		}
		string {
			if value.len > 1024 { return invalid('context text exceeds 1024 bytes') }
			json2.encode(value)
		}
	}
	val := pluginapi.Scope{ present: true, window: encoded }
	s.host().set_context(&s.invocation.client, &key, &val) or { return err }
}

pub fn (s &StoreData) remove_context(key string) {
	empty := pluginapi.Scope{}
	s.host().set_context(&s.invocation.client, &key, &empty) or {}
}

pub fn (s &StoreData) copy_to_clipboard(text string) ! {
	s.require_named('clipboard') or { return err }
	s.host().copy_to_clipboard(&s.invocation.client, clip(&text, max_text)) or { return err }
}

pub fn (mut s StoreData) read_clipboard() !pluginapi.ClipboardContent {
	s.require_named('clipboard.read') or { return err }
	if !s.invocation.client.present || !s.user_invoked || s.invocation.command_chain.len > 0 {
		return denied('clipboard.read (only in a command or view action the user ran)')
	}
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	result := s.host().read_clipboard(&s.invocation.client, &s.cancel) or { return err }
	validate_clipboard_content(&result) or { return err }
	return result
}

fn validate_clipboard_content(result &pluginapi.ClipboardContent) ! {
	if text := result.text {
		if text.len > max_clipboard_bytes { return failed('the clipboard holds more than 16 MiB') }
	}
	if bytes := result.image {
		if bytes.len > max_clipboard_bytes { return failed('the clipboard holds more than 16 MiB') }
	}
}

pub fn (s &StoreData) open_url(url string) ! {
	trimmed := url.trim_space()
	if !(trimmed.starts_with('https://') || trimmed.starts_with('http://')) || trimmed.len > 8192 {
		return invalid('expected an http:// or https:// URL')
	}
	s.host().open_url(&s.invocation.client, trimmed) or { return err }
}

pub fn (mut s StoreData) ask(prompt pluginapi.Prompt) !pluginapi.PromptAnswer {
	eligible := prompt.kind in [.quick_pick, .confirm] || (prompt.kind == .input && !prompt.multiline)
	mut client := s.invocation.client.clone()
	if eligible && s.action_prompt_client.present {
		client = s.action_prompt_client.clone()
	} else {
		s.require_interactive() or { return err }
	}
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	return s.host().ask(&client, prompt, &s.cancel) or { return err }
}

pub fn (mut s StoreData) ask_net(host &string) !pluginapi.MaybeBool {
	client := if s.user_invoked { s.invocation.client.clone() } else { pluginapi.Scope{} }
	started := time.sys_mono_now()
	defer { s.exclude_wait(started) }
	return s.host().net_ask(&s.subject, &client, host, &s.cancel) or { return err }
}

fn first_answer(answer &pluginapi.PromptAnswer) pluginapi.MaybeString {
	if keys := answer.keys {
		if keys.len > 0 { return pluginapi.MaybeString{ value: keys[0].clone() } }
	}
	return pluginapi.MaybeString{}
}

pub fn (mut s StoreData) pick_path(prompt pluginapi.Prompt) !pluginapi.MaybeString {
	answer := s.ask(prompt) or { return err }
	result := first_answer(&answer)
	if path := result.value {
		validate_ui_path(&path) or { return err }
		return pluginapi.MaybeString{ value: path }
	}
	return pluginapi.MaybeString{}
}

pub fn (mut s StoreData) pick_prompt(title string, items []pluginapi.PickItem, multiple bool) !pluginapi.PromptAnswer {
	if items.len > max_pick_items { return invalid('more than ${max_pick_items} items') }
	mut checked_22 := []pluginapi.PickItem{}
	for item in items {
		if item.key.len > max_pick_key {
			return invalid('an item key is longer than ${max_pick_key} bytes')
		}
		checked_22 << pluginapi.PickItem{ key: item.key.clone(), label: clip(&item.label, max_title), description: opt_clip(item.description, 1024) }
	}
	return s.ask(pluginapi.Prompt{ kind: .quick_pick, title: clip(&title, max_title), items: checked_22, multiple: multiple }) or { return err }
}

pub fn (mut s StoreData) pick(title string, items []pluginapi.PickItem) !pluginapi.MaybeString {
	answer := s.pick_prompt(title, items, false) or { return err }
	return first_answer(&answer)
}

pub fn (mut s StoreData) pick_many(title string, items []pluginapi.PickItem) !pluginapi.PromptAnswer {
	return s.pick_prompt(title, items, true) or { return err }
}

pub fn (mut s StoreData) pick_directory(title string, initial ?string) !pluginapi.MaybeString {
	directory := opt_scope(initial)
	if directory.present { validate_ui_path(&directory.window) or { return err } }
	selected := if directory.present { ?string(directory.window.clone()) } else { none }
	return s.pick_path(pluginapi.Prompt{ kind: .pick_directory, title: clip(&title, max_title), initial: selected }) or { return err }
}

pub fn (mut s StoreData) pick_file(title string, dialog FileDialog) !pluginapi.MaybeString {
	mut filters := []pluginapi.FileFilter{}
	for i, f in dialog.filters {
		if i >= max_file_filters { break }
		mut extensions := []string{}
		for j, ext in f.extensions {
			if j >= max_file_filters { break }
			extensions << clip(&ext, max_pick_key)
		}
		filters << pluginapi.FileFilter{ name: clip(&f.name, max_title), extensions: extensions }
	}
	mut name := ?string(none)
	if input := dialog.name {
		base := input.replace('\\', '/').all_after_last('/')
		if base.len > 0 && base != '.' && base != '..' { name = clip(&base, max_title) }
	}
	return s.pick_path(pluginapi.Prompt{ kind: .pick_file, title: clip(&title, max_title), save: dialog.save, name: name, filters: filters }) or { return err }
}

pub fn (mut s StoreData) input(prompt string, value ?string) !pluginapi.MaybeString {
	answer := s.ask(pluginapi.Prompt{ kind: .input, title: clip(&prompt, max_title), value: opt_clip(value, 4096), multiline: false }) or { return err }
	return first_answer(&answer)
}

pub fn (mut s StoreData) input_multiline(prompt string, value ?string) !pluginapi.MaybeString {
	answer := s.ask(pluginapi.Prompt{ kind: .input, title: clip(&prompt, max_title), value: opt_clip(value, 4096), multiline: true }) or { return err }
	return first_answer(&answer)
}

pub fn (mut s StoreData) confirm(title string, body string) !bool {
	answer := s.ask(pluginapi.Prompt{ kind: .confirm, title: clip(&title, max_title), message: clip(&body, 16 << 10) }) or { return err }
	return answer.keys != none
}

pub fn (s &StoreData) locale() string { return s.host().locale() }
