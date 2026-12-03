module sdkhost

import x.json2

pub struct FileOpened implements IClone {
pub mut:
	path string
}

pub struct FileSaved implements IClone {
pub mut:
	path string
}

pub struct EditorFocused implements IClone {
pub mut:
	path ?string
}

pub struct VcsChanged implements IClone {
pub mut:
	path string
}

pub struct Scheduled {}

pub struct ProjectClosed implements IClone {
pub mut:
	path string
}

pub struct WatchedFilesChanged implements IClone {
pub mut:
	batch FilesChanged
}

pub struct OtherEvent implements IClone {
pub mut:
	kind string
	data string
}

pub type Event = DocumentChanged
	| WebSocketReady
	| FileOpened
	| FileSaved
	| FilesChanged
	| EditorFocused
	| ActionPerformed
	| VcsChanged
	| Scheduled
	| ProjectClosed
	| WatchedFilesChanged
	| OtherEvent

pub struct WireActionPerformed implements IClone {
pub mut:
	action   string
	title    string
	source   string
	shortcut ?string
}

pub type WireEvent = FileOpened
	| FileSaved
	| EditorFocused
	| VcsChanged
	| Scheduled
	| WireActionPerformed
	| OtherEvent

pub fn event(e &WireEvent) Event {
	return match e {
		FileOpened { Event(FileOpened{ path: e.path.clone() }) }
		FileSaved { Event(FileSaved{ path: e.path.clone() }) }
		EditorFocused {
			Event(EditorFocused{ path: if path := e.path { path.clone() } else { none } })
		}
		VcsChanged { Event(VcsChanged{ path: e.path.clone() }) }
		Scheduled { Event(Scheduled{}) }
		WireActionPerformed {
			Event(ActionPerformed{
				action:   e.action.clone()
				title:    e.title.clone()
				source:   action_source(&e.source)
				shortcut: if shortcut := e.shortcut {
					shortcut.clone()
				} else {
					none
				}
			})
		}
		OtherEvent { event_from_other(&e.kind, &e.data) }
	}
}

fn action_source(name &string) ActionSource {
	return match *name {
		'keyboard' { .keyboard }
		'menu' { .menu }
		'toolbar' { .toolbar }
		'context-menu' { .context_menu }
		'search' { .search }
		else { .other }
	}
}

// Imported Event::from_other is implemented natively for the SDK records used
// here. Unknown and malformed payloads keep their original kind and JSON bytes.
pub fn event_from_other(kind &string, data &string) Event {
	expected := match *kind {
		'document-changed' { 'DocumentChanged' }
		'websocket-ready' { 'WebSocketReady' }
		'files-changed', 'watched-files-changed' { 'FilesChanged' }
		'project-closed' { 'string' }
		else { return OtherEvent{ kind: kind.clone(), data: data.clone() } }
	}
	value := decode_event_json(data.clone(), expected) or { return OtherEvent{ kind: kind.clone(), data: data.clone() } }
	converted := decode_other_event(kind, &value) or { return OtherEvent{ kind: kind.clone(), data: data.clone() } }
	return converted
}

fn decode_other_event(kind &string, value &json2.Any) !Event {
	if *kind == 'project-closed' {
		if value is string { return ProjectClosed{ path: value.clone() } }
		return error('expected project root')
	}
	if value !is map[string]json2.Any { return error('expected event object') }
	object := value as map[string]json2.Any
	if *kind == 'websocket-ready' {
		plugin := event_string(&object, 'pluginId') or { return err }
		connection := event_unsigned(&object, 'connection', ~u64(0)) or { return err }
		return WebSocketReady{ plugin_id: plugin, connection: connection }
	}
	if *kind == 'document-changed' {
		path := event_string(&object, 'path') or { return err }
		project := event_optional_string(&object, 'project') or { return err }
		base_version := event_unsigned(&object, 'baseVersion', ~u64(0)) or { return err }
		version := event_unsigned(&object, 'version', ~u64(0)) or { return err }
		changes_value := object['changes'] or { return error('missing changes') }
		if changes_value !is []json2.Any { return error('expected changes array') }
		mut changes := []DocumentTextChange{}
		for item in changes_value {
			if item !is map[string]json2.Any { return error('expected change object') }
			change := item as map[string]json2.Any
			from := event_unsigned(&change, 'from', 4294967295) or { return err }
			to := event_unsigned(&change, 'to', 4294967295) or { return err }
			insert := event_string(&change, 'insert') or { return err }
			changes << DocumentTextChange{ from: u32(from), to: u32(to), insert: insert }
		}
		return DocumentChanged{ path: path, project: project.value, base_version: base_version, version: version, changes: changes }
	}
	project := event_optional_string(&object, 'project') or { return err }
	mut generation := ?u64(none)
	if generation_value := object['generation'] {
		if generation_value !is json2.Null {
			generation = event_unsigned(&object, 'generation', ~u64(0)) or { return err }
		}
	}
	created := event_strings(&object, 'created') or { return err }
	modified := event_strings(&object, 'modified') or { return err }
	removed := event_strings(&object, 'removed') or { return err }
	batch := FilesChanged{ project: project.value, generation: generation, created: created, modified: modified, removed: removed }
	if *kind == 'watched-files-changed' { return WatchedFilesChanged{ batch: batch } }
	return batch
}

fn event_string(object &map[string]json2.Any, key string) !string {
	value := object[key] or { return error('missing ${key}') }
	if value is string { return value.clone() }
	return error('expected string ${key}')
}

fn event_optional_string(object &map[string]json2.Any, key string) !MaybeString {
	value := object[key] or { return MaybeString{} }
	if value is json2.Null { return MaybeString{} }
	if value is string { return MaybeString{ value: value.clone() } }
	return error('expected optional string ${key}')
}

fn event_unsigned(object &map[string]json2.Any, key string, maximum u64) !u64 {
	value := object[key] or { return error('missing ${key}') }
	if value is u64 {
		if value <= maximum { return value }
	}
	return error('expected unsigned integer ${key}')
}

fn event_strings(object &map[string]json2.Any, key string) ![]string {
	value := object[key] or { return error('missing ${key}') }
	if value !is []json2.Any { return error('expected string array ${key}') }
	mut result := []string{}
	for item in value {
		if item !is string { return error('expected string element ${key}') }
		result << item.clone()
	}
	return result
}
