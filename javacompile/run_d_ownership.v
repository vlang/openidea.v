module javacompile

import os
import time

pub struct Progress implements IClone {
pub:
	message  string
	fraction ?f32
}

pub fn progress_of(line &string) ?Progress {
	trimmed := line.trim_space()
	if building := maven_building(&trimmed) {
		fraction := f32(if building.index > 0 { building.index - 1 } else { u32(0) }) / f32(if building.total > 0 {
			building.total
		} else {
			u32(1)
		})
		return Progress{
			message:  'Building ${building.name}'
			fraction: if fraction > 1 {
				f32(1)
			} else {
				fraction
			}
		}
	}
	if trimmed.starts_with('> Task ') {
		return word_progress(&trimmed, 7, 'Running ')
	}
	if trimmed.starts_with('Compiling ') {
		return word_progress(&trimmed, 10, 'Compiling ')
	}
	return none
}

fn word_progress(text &string, skip int, prefix string) Progress {
	rest := text[skip..].clone()
	words := rest.fields()
	word := if words.len > 0 { words[0].clone() } else { rest.clone() }
	return Progress{ message: prefix + word }
}

fn cancelled_error(err IError) bool {
	if err is BuildError { return err.kind == .cancelled }
	return false
}

fn emit_error(text &string, mut messages []BuildMessage, mut events EventSink) {
	message := BuildMessage{ severity: .error, text: text.clone() }
	events.emit(BuildEvent{ kind: .output, text: *text + '\n', stderr: true })
	events.emit(BuildEvent{ kind: .message, message: message.clone() })
	messages << message
}

fn emit_raws(raws []RawMessage, cwd &string, paths &PathMap, mut lines Lines, mut seen map[string]bool, mut messages []BuildMessage, mut events EventSink) {
	for raw in raws {
		message := resolve(raw.clone(), cwd, paths, mut lines)
		key := message_key(&message)
		if key in seen { continue }
		seen[key] = true
		events.emit(BuildEvent{ kind: .message, message: message.clone() })
		messages << message
	}
}

// Interfaces represent the imported process runner and parser. Their methods
// stream synchronously; each callback completes before the next line is read.
pub fn run(root &string, value &BuildPlan, cancel &CancellationToken, factory &ParserFactory, process_factory &ProcessFactory, mut events EventSink) !BuildResult {
	started := time.new_stopwatch()
	events.emit(BuildEvent{ kind: .started, system: value.system, title: value.title.clone() })
	paths := new_path_map(root)
	mut lines := Lines{}
	mut messages := []BuildMessage{}
	mut seen := map[string]bool{}
	mut success := true
	mut last_error_line := ''
	for step_index in 0 .. value.steps.len {
		step := &value.steps[step_index]
		command := step.display()
		events.emit(BuildEvent{ kind: .step, command: command.clone(), cwd: step.cwd.clone() })
		events.emit(BuildEvent{ kind: .progress, progress_message: command.clone() })
		if step.actions.len > 0 {
			text := step.actions[0].action.get().value.run(cancel) or {
				if cancelled_error(err) { return err }
				error_text := err.msg()
				emit_error(&error_text, mut messages, mut events)
				success = false
				break
			}
			if text != '' { events.emit(BuildEvent{ kind: .output, text: text + '\n' }) }
			continue
		}
		for dir in step.mkdirs { os.mkdir_all(dir) or {} }
		mut parser := factory.new_parser(step.format) or { return err }
		mut process := process_factory.start(step, cancel) or {
			if cancelled_error(err) { return err }
			error_text := err.msg()
			emit_error(&error_text, mut messages, mut events)
			success = false
			break
		}
		mut process_failed := false
		for {
			item := process.next(cancel) or {
				process.close()
				if cancelled_error(err) { return err }
				error_text := err.msg()
				emit_error(&error_text, mut messages, mut events)
				process_failed = true
				success = false
				break
			}
			if !item.present { break }
			parsed := parser.feed(&item.text)
			if console := parsed.console {
				if console != '' {
					events.emit(BuildEvent{ kind: .output, text: console.clone(), stderr: item.stderr })
				}
			} else {
				events.emit(BuildEvent{ kind: .output, text: item.text + '\n', stderr: item.stderr })
				if progress := progress_of(&item.text) {
					events.emit(BuildEvent{ kind: .progress, progress_message: progress.message.clone(), fraction: progress.fraction })
				}
			}
			stripped := strip_ansi(&item.text)
			if stripped.trim_space() != '' && !stripped.starts_with('{') {
				last_error_line = stripped.clone()
			}
			emit_raws(parsed.messages, &step.cwd, &paths, mut lines, mut seen, mut messages, mut events)
		}
		if process_failed { break }
		out := process.finish(cancel) or {
			process.close()
			if cancelled_error(err) { return err }
			error_text := err.msg()
			emit_error(&error_text, mut messages, mut events)
			success = false
			break
		}
		process.close()
		emit_raws(parser.finish(), &step.cwd, &paths, mut lines, mut seen, mut messages, mut events)
		code := if out.success { '0' } else { 'non-zero' }
		events.emit(BuildEvent{ kind: .output, text: '\nProcess finished with exit code ${code}\n' })
		if !out.success {
			success = false
			mut has_error := false
			for message in messages {
				if message.severity == .error {
					has_error = true
					break
				}
			}
			if !has_error {
				summary := error_summary(&out)
				text := if summary == '' { last_error_line.clone() } else { summary.clone() }
				message := BuildMessage{ severity: .error, text: text }
				events.emit(BuildEvent{ kind: .message, message: message.clone() })
				messages << message
			}
			break
		}
	}
	mut errors := u32(0)
	mut warnings := u32(0)
	for message in messages {
		if message.severity == .error { errors++ }
		if message.severity == .warning { warnings++ }
	}
	return BuildResult{ system: value.system, title: value.title.clone(), success: success, errors: errors, warnings: warnings, duration_ms: f64(started.elapsed()) / f64(time.millisecond), messages: messages }
}
