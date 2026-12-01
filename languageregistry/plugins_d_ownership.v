module languageregistry

import sync.arc

struct PluginDefinition {
	id     u64
	plugin string
	config LanguageConfig
}

struct PluginState {
mut:
	definitions []PluginDefinition
	// The host grants an exact approved file for each plugin command.
	pins     map[string]map[string]ProgramPin
	revision u64
	next_id  u64
}

struct PluginCell implements Drop {
	data chan PluginState
}

pub struct PluginLanguages implements IClone, Drop {
	cell arc.Arc[PluginCell]
}

pub struct PluginRegistration implements Drop {
	cell arc.Weak[PluginCell]
	id   u64
}

pub fn new_plugin_languages() PluginLanguages {
	data := chan PluginState{cap: 1}
	data <- PluginState{}
	return PluginLanguages{ cell: arc.new(PluginCell{ data: data }) }
}

pub fn (r &PluginLanguages) clone() PluginLanguages {
	return PluginLanguages{ cell: r.cell.clone() }
}

pub fn (mut r PluginLanguages) drop() {
	r.cell.drop()
}

fn (mut cell PluginCell) drop() {
	data := <-cell.data
	drop_owned(data)
	cell.data.close()
}

pub fn (r &PluginLanguages) add(plugin string, config LanguageConfig) PluginRegistration {
	cell := r.cell.get()
	mut data := <-cell.data
	data.next_id++
	id := data.next_id
	data.definitions << PluginDefinition{ id: id, plugin: plugin, config: config }
	data.revision++
	cell.data <- data
	return PluginRegistration{ cell: r.cell.downgrade(), id: id }
}

pub fn (mut r PluginRegistration) drop() {
	if mut owner := r.cell.upgrade() {
		cell := owner.get()
		mut data := <-cell.data
		for index, definition in data.definitions {
			if definition.id == r.id {
				data.definitions.delete(index)
				data.revision++
				break
			}
		}
		cell.data <- data
		owner.drop()
	}
	r.cell.drop()
}

// set_process_pins atomically replaces the approved commands for one plugin.
// An empty set revokes its approvals without removing its language definitions.
pub fn (r &PluginLanguages) set_process_pins(plugin string, pins map[string]ProgramPin) {
	cell := r.cell.get()
	mut data := <-cell.data
	if pins.len == 0 {
		data.pins.delete(plugin)
	} else {
		data.pins[plugin] = pins
	}
	data.revision++
	cell.data <- data
}

struct PluginSnapshot {
	revision u64
	configs  []LanguageConfig
}

fn (r &PluginLanguages) snapshot_since(revision u64) ?PluginSnapshot {
	cell := r.cell.get()
	data := <-cell.data
	defer { cell.data <- data }
	if data.revision == revision {
		return none
	}
	mut configs := []LanguageConfig{cap: data.definitions.len}
	for definition in data.definitions {
		mut cfg := definition.config.clone()
		mut servers := []LanguageServer{}
		for server in cfg.language_servers {
			pin := approved_pin(&data, &definition.plugin, &server.command) or { continue }
			mut approved := server.clone()
			approved.pinned = pin
			servers << approved
		}
		cfg.language_servers = servers
		if debugger := cfg.debugger {
			if pin := approved_pin(&data, &definition.plugin, &debugger.command) {
				mut approved := debugger.clone()
				approved.pinned = pin
				cfg.debugger = approved
			} else {
				cfg.debugger = none
			}
		}
		configs << cfg
	}
	return PluginSnapshot{ revision: data.revision, configs: configs }
}

fn approved_pin(state &PluginState, plugin &string, command &string) ?ProgramPin {
	// Borrow both maps. The returned pin has independent storage.
	for id, pins in state.pins {
		if id == *plugin {
			for name, pin in pins {
				if name == *command {
					return pin.clone()
				}
			}
			break
		}
	}
	return none
}
