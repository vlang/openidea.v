module windowmanager

import sync.arc

// A single owned state moves through a capacity-one channel. Cloned handles
// share the lock; snapshots and pending launches always retain independent data.
struct CloseState {
mut:
	pending       []string
	ready         map[string]bool
	aborted       map[string]bool
	hidden        map[string]bool
	prompt_holder []string
}

pub struct WindowGroup implements IClone {
pub:
	labels   []string
	selected string
}

struct CliRequest implements IClone {
	args []string
	cwd  string
}

struct StateData {
mut:
	groups                []WindowGroup
	groups_restored       bool
	groups_persist        []WindowGroup
	groups_persist_loaded bool
	launches              map[string]Launch
	opening               map[string]Launch
	cli                   []CliRequest
	cli_ready             bool
	cli_running           bool
	last_focused          []string
	quitting              bool
	keep_alive            bool
	close                 CloseState
	tab_closes            []string
	restart               bool
	aux_serial            u64
	aux_geometry          map[string]AuxGeometry
	aux_geometry_loaded   bool
	joining_group         []string
}

struct NotifyData {
mut:
	waiters []chan bool
}

struct StateCell implements Drop {
	data         chan StateData
	close_notify chan NotifyData
}

pub struct WindowsState implements IClone, Drop {
	cell arc.Arc[StateCell]
}

pub fn new_windows_state() WindowsState {
	data := chan StateData{cap: 1}
	data <- StateData{}
	notify := chan NotifyData{cap: 1}
	notify <- NotifyData{}
	return WindowsState{ cell: arc.new(StateCell{ data: data, close_notify: notify }) }
}

pub fn (s &WindowsState) clone() WindowsState { return WindowsState{ cell: s.cell.clone() } }

pub fn (mut s WindowsState) drop() { s.cell.drop() }

fn (mut cell StateCell) drop() {
	mut data := <-cell.data
	data = StateData{}
	assert data.launches.len == 0
	cell.data.close()
	mut notify := <-cell.close_notify
	for i in 0 .. notify.waiters.len { notify.waiters[i].close() }
	notify.waiters = []chan bool{}
	cell.close_notify.close()
}

pub fn (s &WindowsState) close_changes() chan bool {
	receiver := chan bool{cap: 1}
	mut notify := <-s.cell.get().close_notify
	notify.waiters << receiver
	s.cell.get().close_notify <- notify
	return receiver
}

fn (s &WindowsState) notify_closes() {
	mut notify := <-s.cell.get().close_notify
	waiters := notify.waiters.clone()
	notify.waiters = []chan bool{}
	s.cell.get().close_notify <- notify
	for i in 0 .. waiters.len {
		waiters[i] <- true
		waiters[i].close()
	}
}

pub fn (s &WindowsState) close_requested(label &string) {
	mut data := <-s.cell.get().data
	data.close.aborted.delete(*label)
	data.close.ready.delete(*label)
	data.close.hidden.delete(*label)
	if *label !in data.close.pending { data.close.pending << label.clone() }
	s.cell.get().data <- data
}

fn remove_pending(mut data StateData, label &string) {
	mut pending := []string{}
	for i in 0 .. data.close.pending.len {
		if data.close.pending[i] != *label { pending << data.close.pending[i].clone() }
	}
	data.close.pending = pending
}

pub fn (s &WindowsState) close_settled(label &string) {
	mut data := <-s.cell.get().data
	remove_pending(mut data, label)
	data.close.ready.delete(*label)
	data.close.aborted.delete(*label)
	data.close.hidden.delete(*label)
	if data.close.prompt_holder.len > 0 && data.close.prompt_holder[0] == *label {
		data.close.prompt_holder = []string{}
	}
	s.cell.get().data <- data
	s.notify_closes()
}

pub fn (s &WindowsState) pending_closes() []string {
	data := <-s.cell.get().data
	result := data.close.pending.clone()
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) is_closing(label &string) bool {
	data := <-s.cell.get().data
	result := *label in data.close.pending || *label in data.close.ready || *label in data.tab_closes
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) has_other_pending_closes(exclude &string) bool {
	data := <-s.cell.get().data
	mut result := false
	for i in 0 .. data.close.pending.len { if data.close.pending[i] != *exclude { result = true } }
	for i in 0 .. data.tab_closes.len { if data.tab_closes[i] != *exclude { result = true } }
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) in_tab_close_batch(label &string) bool {
	data := <-s.cell.get().data
	result := *label in data.tab_closes
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) set_tab_closes(labels []string) {
	mut data := <-s.cell.get().data
	data.tab_closes = labels
	s.cell.get().data <- data
}

pub fn (s &WindowsState) mark_ready(label &string) bool {
	mut data := <-s.cell.get().data
	aborted := *label in data.close.aborted
	if aborted {
		data.close.aborted.delete(*label)
		remove_pending(mut data, label)
		data.close.ready.delete(*label)
		data.close.hidden.delete(*label)
	} else {
		data.close.ready[label.clone()] = true
	}
	if data.close.prompt_holder.len > 0 && data.close.prompt_holder[0] == *label {
		data.close.prompt_holder = []string{}
	}
	s.cell.get().data <- data
	s.notify_closes()
	return !aborted
}

pub fn (s &WindowsState) is_ready(label &string) bool {
	data := <-s.cell.get().data
	result := *label in data.close.ready
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) take_aborted(label &string) bool {
	mut data := <-s.cell.get().data
	result := *label in data.close.aborted
	if result {
		data.close.aborted.delete(*label)
		remove_pending(mut data, label)
		data.close.ready.delete(*label)
		data.close.hidden.delete(*label)
	}
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) claim_hide(labels &[]string) []string {
	mut data := <-s.cell.get().data
	mut result := []string{}
	for i in 0 .. labels.len {
		if (*labels)[i] !in data.close.hidden {
			data.close.hidden[(*labels)[i].clone()] = true
			result << (*labels)[i].clone()
		}
	}
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) abort_batch(labels []string) {
	mut data := <-s.cell.get().data
	for i in 0 .. labels.len {
		data.close.ready.delete(labels[i])
		data.close.hidden.delete(labels[i])
		remove_pending(mut data, labels[i])
		data.close.aborted[labels[i].clone()] = true
	}
	data.close.prompt_holder = []string{}
	s.cell.get().data <- data
	s.notify_closes()
}

pub fn (s &WindowsState) abort_all_closing(initiator ?string) {
	mut data := <-s.cell.get().data
	mut targets := data.close.pending.clone()
	ready := data.close.ready.keys()
	for i in 0 .. ready.len { if ready[i] !in targets { targets << ready[i].clone() } }
	data.close.pending = []string{}
	data.close.ready = map[string]bool{}
	data.close.hidden = map[string]bool{}
	data.close.prompt_holder = []string{}
	for i in 0 .. targets.len {
		if who := initiator {
			if targets[i] == who { continue }
		}
		data.close.aborted[targets[i].clone()] = true
	}
	s.cell.get().data <- data
	s.notify_closes()
}

pub fn (s &WindowsState) try_acquire_prompt(label &string) !bool {
	mut data := <-s.cell.get().data
	if *label in data.close.aborted {
		s.cell.get().data <- data
		return error('window close was aborted')
	}
	result := data.close.prompt_holder.len == 0 || data.close.prompt_holder[0] == *label
	if result { data.close.prompt_holder = [label.clone()] }
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) release_prompt(label &string) {
	mut data := <-s.cell.get().data
	released := data.close.prompt_holder.len > 0 && data.close.prompt_holder[0] == *label
	if released { data.close.prompt_holder = []string{} }
	s.cell.get().data <- data
	if released { s.notify_closes() }
}

pub fn (s &WindowsState) has_prompt_holder() bool {
	data := <-s.cell.get().data
	result := data.close.prompt_holder.len > 0
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) set_launch(label &string, launch Launch) {
	mut data := <-s.cell.get().data
	data.launches[label.clone()] = launch
	s.cell.get().data <- data
}

pub fn (s &WindowsState) opens_project(label &string) bool {
	launch := s.pending(label) or { return false }
	return launch.project != none || launch.remote != none
}

pub fn (s &WindowsState) take_launch(label &string) ?Launch {
	mut data := <-s.cell.get().data
	if *label !in data.launches {
		s.cell.get().data <- data
		return none
	}
	launch := data.launches[*label].clone()
	if launch.editor == none {
		data.launches.delete(*label)
		if launch.project != none || launch.remote != none || launch.files.len > 0 || launch.diff != none {
			data.opening[label.clone()] = launch.clone()
		}
	}
	s.cell.get().data <- data
	return launch
}

pub fn (s &WindowsState) complete_launch(label &string) {
	mut data := <-s.cell.get().data
	data.opening.delete(*label)
	s.cell.get().data <- data
}

pub fn (s &WindowsState) add_files_at(label &string, files []string, positions &[]FilePosition) {
	mut data := <-s.cell.get().data
	mut launch := if *label in data.launches { data.launches[*label].clone() } else { Launch{} }
	if files.len > 0 && launch.diff != none { launch.diff_before_files = true }
	launch.files << files
	launch.add_positions(positions)
	data.launches[label.clone()] = launch
	s.cell.get().data <- data
}

pub fn (s &WindowsState) add_diff(label &string, diff DiffFilesLaunch) {
	mut data := <-s.cell.get().data
	mut launch := if *label in data.launches { data.launches[*label].clone() } else { Launch{} }
	launch.diff = diff
	launch.diff_before_files = false
	data.launches[label.clone()] = launch
	s.cell.get().data <- data
}

pub fn (s &WindowsState) pending(label &string) ?Launch {
	data := <-s.cell.get().data
	mut result := []Launch{}
	if *label in data.opening {
		result << data.opening[*label].clone()
	} else if *label in data.launches {
		result << data.launches[*label].clone()
	}
	s.cell.get().data <- data
	if result.len == 0 { return none }
	return result[0].clone()
}

pub fn (s &WindowsState) focused(label &string) {
	mut data := <-s.cell.get().data
	data.last_focused = [label.clone()]
	s.cell.get().data <- data
}

pub fn (s &WindowsState) forget(label &string) {
	s.close_settled(label)
	mut data := <-s.cell.get().data
	data.launches.delete(*label)
	data.opening.delete(*label)
	if data.last_focused.len > 0 && data.last_focused[0] == *label {
		data.last_focused = []string{}
	}
	s.cell.get().data <- data
}

pub fn (s &WindowsState) last_focused() ?string {
	data := <-s.cell.get().data
	result := data.last_focused.clone()
	s.cell.get().data <- data
	if result.len == 0 { return none }
	return result[0].clone()
}

pub fn (s &WindowsState) set_quitting(on bool) {
	mut data := <-s.cell.get().data
	data.quitting = on
	if on { data.tab_closes = []string{} } else { data.restart = false }
	s.cell.get().data <- data
}

pub fn (s &WindowsState) set_restart() {
	mut data := <-s.cell.get().data
	data.restart = true
	s.cell.get().data <- data
}

pub fn (s &WindowsState) restart_requested() bool {
	data := <-s.cell.get().data
	result := data.restart
	s.cell.get().data <- data
	return result
}

pub fn (s &WindowsState) quitting() bool {
	data := <-s.cell.get().data
	result := data.quitting
	s.cell.get().data <- data
	return result
}

fn (s &WindowsState) next_aux_serial() u64 {
	mut data := <-s.cell.get().data
	result := data.aux_serial
	data.aux_serial++
	s.cell.get().data <- data
	return result
}

fn (s &WindowsState) queue_cli(args []string, cwd string) bool {
	mut data := <-s.cell.get().data
	data.cli << CliRequest{ args: args, cwd: cwd }
	result := data.cli_ready && !data.cli_running
	if result { data.cli_running = true }
	s.cell.get().data <- data
	return result
}

fn (s &WindowsState) cli_ready() bool {
	mut data := <-s.cell.get().data
	data.cli_ready = true
	result := !data.cli_running && data.cli.len > 0
	if result { data.cli_running = true }
	s.cell.get().data <- data
	return result
}

fn (s &WindowsState) next_cli() ?CliRequest {
	mut data := <-s.cell.get().data
	if data.cli.len == 0 {
		data.cli_running = false
		s.cell.get().data <- data
		return none
	}
	request := data.cli[0].clone()
	data.cli.delete(0)
	s.cell.get().data <- data
	return request
}
