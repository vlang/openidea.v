module pluginsdk

import sdkhost

pub fn doc(d &Document) Document {
	return Document{ path: d.path.clone(), language: d.language.clone(), version: d.version, text: d.text.clone() }
}

pub fn at(p sdkhost.Position) sdkhost.Position {
	return sdkhost.Position{ line: p.line, character: p.character }
}

pub fn loc(l &sdkhost.Location) sdkhost.Location {
	return sdkhost.Location{ path: l.path.clone(), range: sdkhost.range_to(l.range) }
}

pub fn edit_out(e &sdkhost.TextEdit) sdkhost.TextEdit {
	return sdkhost.TextEdit{ range: sdkhost.range_to(e.range), text: e.text.clone() }
}

pub fn completion_item_out(i &CompletionItem) WireCompletionItem {
	mut edits := []sdkhost.TextEdit{cap: i.additional_edits.len}
	for edit in i.additional_edits { edits << edit_out(&edit) }
	return WireCompletionItem{
		label:            i.label.clone()
		detail:           if v := i.detail { v.clone() } else { none }
		kind:             if k := i.kind { k.as_str() } else { none }
		insert_text:      i.insert_text.clone()
		snippet:          i.snippet
		replace:          if r := i.replace { sdkhost.range_to(r) } else { none }
		sort_text:        if v := i.sort_text { v.clone() } else { none }
		filter_text:      if v := i.filter_text { v.clone() } else { none }
		documentation:    if v := i.documentation { v.clone() } else { none }
		additional_edits: edits
	}
}

pub fn action_out(a &CodeAction) CodeAction {
	mut files := []FileEdit{cap: a.edits.len}
	for file in a.edits {
		mut edits := []sdkhost.TextEdit{cap: file.edits.len}
		for edit in file.edits { edits << edit_out(&edit) }
		files << FileEdit{ path: file.path.clone(), edits: edits }
	}
	return CodeAction{
		title:     a.title.clone()
		kind:      if k := a.kind { k.clone() } else { none }
		preferred: a.preferred
		edits:     files
		data:      if d := a.data {
			d.clone()
		} else {
			none
		}
	}
}

pub fn action_in(a &CodeAction) CodeAction {
	mut files := []FileEdit{cap: a.edits.len}
	for file in a.edits {
		mut edits := []sdkhost.TextEdit{cap: file.edits.len}
		for edit in file.edits {
			edits << sdkhost.TextEdit{ range: sdkhost.range_from(edit.range), text: edit.text.clone() }
		}
		files << FileEdit{ path: file.path.clone(), edits: edits }
	}
	return CodeAction{
		title:     a.title.clone()
		kind:      if k := a.kind { k.clone() } else { none }
		preferred: a.preferred
		edits:     files
		data:      if d := a.data {
			d.clone()
		} else {
			none
		}
	}
}

pub fn anchor(a &Anchor) Anchor {
	return Anchor{ key: a.key.clone(), range: sdkhost.range_to(a.range) }
}

pub fn index_doc(d &IndexDocument) IndexDocument {
	mut symbols := []IndexSymbol{cap: d.symbols.len}
	for s in d.symbols {
		symbols << IndexSymbol{
			name:      s.name.clone()
			kind:      s.kind.clone()
			container: if v := s.container {
				v.clone()
			} else {
				none
			}
			range:     sdkhost.range_from(s.range)
		}
	}
	return IndexDocument{ path: d.path.clone(), text: d.text.clone(), symbols: symbols }
}

pub fn edges_out(e &Edges) Edges {
	mut definitions := []Anchor{cap: e.definitions.len}
	mut references := []Anchor{cap: e.references.len}
	mut markers := []Anchor{cap: e.markers.len}
	for a in e.definitions { definitions << anchor(&a) }
	for a in e.references { references << anchor(&a) }
	for a in e.markers { markers << anchor(&a) }
	return Edges{ definitions: definitions, references: references, aliases: e.aliases.clone(), markers: markers }
}

pub fn file_doc(d &Document) Document { return doc(d) }

pub fn file_action_out(a &FileAction) WireFileAction {
	mut operations := []WireFileOperation{cap: a.operations.len}
	for operation in a.operations {
		operations << match operation {
			CreateFile {
				WireFileOperation(CreateFile{ path: operation.path.clone(), text: operation.text.clone(), overwrite: operation.overwrite })
			}
			RenameFile {
				WireFileOperation(WireRenameFile{ path: operation.from.clone(), new_path: operation.to.clone() })
			}
			DeleteFile { WireFileOperation(DeleteFile{ path: operation.path.clone() }) }
		}
	}
	mut edits := []FileEdit{cap: a.edits.len}
	for f in a.edits {
		mut converted := []sdkhost.TextEdit{cap: f.edits.len}
		for e in f.edits { converted << edit_out(&e) }
		edits << FileEdit{ path: f.path.clone(), edits: converted }
	}
	return WireFileAction{
		title:      a.title.clone()
		kind:       if v := a.kind { v.clone() } else { none }
		preferred:  a.preferred
		operations: operations
		edits:      edits
		open:       if v := a.open {
			v.clone()
		} else {
			none
		}
		data:       if v := a.data { v.clone() } else { none }
	}
}

pub fn file_action_in(a &WireFileAction) FileAction {
	mut operations := []FileOperation{cap: a.operations.len}
	for operation in a.operations {
		operations << match operation {
			CreateFile {
				FileOperation(CreateFile{ path: operation.path.clone(), text: operation.text.clone(), overwrite: operation.overwrite })
			}
			WireRenameFile {
				FileOperation(RenameFile{ from: operation.path.clone(), to: operation.new_path.clone() })
			}
			DeleteFile { FileOperation(DeleteFile{ path: operation.path.clone() }) }
		}
	}
	mut edits := []FileEdit{cap: a.edits.len}
	for f in a.edits {
		mut converted := []sdkhost.TextEdit{cap: f.edits.len}
		for e in f.edits {
			converted << sdkhost.TextEdit{ range: sdkhost.range_from(e.range), text: e.text.clone() }
		}
		edits << FileEdit{ path: f.path.clone(), edits: converted }
	}
	return FileAction{
		title:      a.title.clone()
		kind:       if v := a.kind { v.clone() } else { none }
		preferred:  a.preferred
		operations: operations
		edits:      edits
		open:       if v := a.open {
			v.clone()
		} else {
			none
		}
		data:       if v := a.data { v.clone() } else { none }
	}
}

pub fn field_value_out(value &FieldValue) FieldValue {
	return match value {
		TextField { FieldValue(TextField{ text: value.text.clone() }) }
		MultilineField { FieldValue(MultilineField{ text: value.text.clone() }) }
		CheckboxField { FieldValue(CheckboxField{ checked: value.checked }) }
		ChoiceField {
			FieldValue(ChoiceField{ options: value.options.clone(), selected: value.selected.clone() })
		}
		Extension { FieldValue(Extension{ kind: value.kind.clone(), data: value.data.clone() }) }
	}
}

pub fn view_out(view &View) View {
	body := match view.body {
		BodyMessage { Body(BodyMessage{ text: view.body.text.clone() }) }
		BodyTree { Body(BodyTree{ items: view.body.items.clone() }) }
		BodyList { Body(BodyList{ items: view.body.items.clone() }) }
		BodyForm {
			mut fields := []Field{cap: view.body.fields.len}
			for field in view.body.fields {
				fields << Field{ key: field.key.clone(), label: field.label.clone(), value: field_value_out(&field.value) }
			}
			Body(BodyForm{ fields: fields })
		}
		Table {
			Body(Table{ columns: view.body.columns.clone(), total_rows: view.body.total_rows, first_row: view.body.first_row, rows: view.body.rows.clone(), editable: view.body.editable })
		}
		BodyHtml { Body(BodyHtml{ html: view.body.html.clone() }) }
		Extension { Body(Extension{ kind: view.body.kind.clone(), data: view.body.data.clone() }) }
	}
	return View{
		toolbar: view.toolbar.clone()
		body:    body
		status:  if s := view.status {
			s.clone()
		} else {
			none
		}
	}
}

pub fn view_event_in(event &ViewEvent) ViewEvent {
	return match event {
		ButtonEvent { ViewEvent(ButtonEvent{ id: event.id.clone() }) }
		ActivateEvent { ViewEvent(ActivateEvent{ key: event.key.clone() }) }
		SelectEvent { ViewEvent(SelectEvent{ key: event.key.clone() }) }
		ExpandEvent { ViewEvent(ExpandEvent{ key: event.key.clone() }) }
		CollapseEvent { ViewEvent(CollapseEvent{ key: event.key.clone() }) }
		FieldEvent { ViewEvent(FieldEvent{ key: event.key.clone(), value: event.value.clone() }) }
		CellEvent {
			ViewEvent(CellEvent{ row: event.row, column: event.column, value: event.value.clone() })
		}
		InsertRowEvent { ViewEvent(InsertRowEvent{ row: event.row }) }
		DeleteRowsEvent { ViewEvent(DeleteRowsEvent{ rows: event.rows.clone() }) }
		MessageEvent { ViewEvent(MessageEvent{ message: event.message.clone() }) }
		Extension { ViewEvent(Extension{ kind: event.kind.clone(), data: event.data.clone() }) }
	}
}

pub fn launch_out(l &LaunchConfiguration) WireLaunchConfiguration {
	return WireLaunchConfiguration{
		id:        l.config.id.clone()
		name:      l.config.name.clone()
		program:   l.config.program.clone()
		args:      l.config.args.clone()
		cwd:       if v := l.config.cwd {
			v.clone()
		} else {
			none
		}
		test:      l.config.test
		framework: if v := l.config.framework { v.clone() } else { none }
		env:       l.env.clone()
		debugger:  if d := l.debugger {
			debugger_out(&d)
		} else {
			none
		}
	}
}

pub fn debugger_out(d &Debugger) Debugger {
	return match d {
		LaunchDebugger { Debugger(LaunchDebugger{ language: d.language.clone() }) }
		AttachChildDebugger {
			Debugger(AttachChildDebugger{
				kind:             d.kind.clone()
				command_contains: if v := d.command_contains {
					v.clone()
				} else {
					none
				}
			})
		}
	}
}

pub fn execution_out(e &ExecutionConfiguration) WireExecutionConfiguration {
	l := launch_out(&e.launch)
	return WireExecutionConfiguration{
		id:          l.id.clone()
		name:        l.name.clone()
		program:     l.program.clone()
		args:        l.args.clone()
		cwd:         if v := l.cwd {
			v.clone()
		} else {
			none
		}
		test:        l.test
		framework:   if v := l.framework { v.clone() } else { none }
		env:         l.env.clone()
		debugger:    if d := l.debugger {
			debugger_out(&d)
		} else {
			none
		}
		output_mode: match e.output_mode {
			.pipes { sdkhost.OutputMode.pipes }
			.pty { sdkhost.OutputMode.pty }
		}
	}
}

pub fn test_event_out(event &TestEvent) TestEvent {
	return match event {
		SuiteStarted {
			TestEvent(SuiteStarted{
				id:       event.id.clone()
				parent:   if v := event.parent {
					v.clone()
				} else {
					none
				}
				name:     event.name.clone()
				location: if l := event.location { loc(&l) } else { none }
			})
		}
		TestStarted {
			TestEvent(TestStarted{
				id:       event.id.clone()
				parent:   if v := event.parent {
					v.clone()
				} else {
					none
				}
				name:     event.name.clone()
				location: if l := event.location { loc(&l) } else { none }
			})
		}
		TestPassed { TestEvent(TestPassed{ id: event.id.clone(), duration_ms: event.duration_ms }) }
		TestFailed {
			TestEvent(TestFailed{
				id:          event.id.clone()
				duration_ms: event.duration_ms
				message:     event.message.clone()
				expected:    if v := event.expected {
					v.clone()
				} else {
					none
				}
				actual:      if v := event.actual { v.clone() } else { none }
				location:    if l := event.location {
					loc(&l)
				} else {
					none
				}
			})
		}
		TestSkipped {
			TestEvent(TestSkipped{
				id:     event.id.clone()
				reason: if v := event.reason {
					v.clone()
				} else {
					none
				}
			})
		}
		TestOutput { TestEvent(TestOutput{ id: event.id.clone(), text: event.text.clone() }) }
		Extension { TestEvent(Extension{ kind: event.kind.clone(), data: event.data.clone() }) }
	}
}

pub fn search_page_out(page &SearchPage) SearchPage {
	mut items := []SearchItem{cap: page.items.len}
	for item in page.items {
		target := match item.target {
			sdkhost.Location { SearchTarget(loc(&item.target)) }
			CommandTarget {
				SearchTarget(CommandTarget{
					id:  item.target.id.clone()
					arg: if v := item.target.arg {
						v.clone()
					} else {
						none
					}
				})
			}
		}
		items << SearchItem{
			id:          item.id.clone()
			title:       item.title.clone()
			description: if v := item.description {
				v.clone()
			} else {
				none
			}
			target:      target
		}
	}
	return SearchPage{ items: items, has_more: page.has_more }
}

pub fn detail_out(t &DetailTab) DetailTab {
	body := match t.body {
		PaneMessage { Pane(PaneMessage{ text: t.body.text.clone() }) }
		PaneText { Pane(PaneText{ text: t.body.text.clone() }) }
		ProcessLog {
			Pane(ProcessLog{ program: t.body.program.clone(), args: t.body.args.clone(), toggles: t.body.toggles.clone() })
		}
	}
	return DetailTab{ id: t.id.clone(), label: t.label.clone(), body: body }
}

pub fn offset(n u64) u32 { return if n > u64(4294967295) { u32(4294967295) } else { u32(n) } }

pub fn token_out(t &SyntaxToken) WireSyntaxToken {
	return WireSyntaxToken{ start: offset(t.range.start), end: offset(t.range.end), kind: t.kind.as_str() }
}

pub fn symbol_out(s &SyntaxSymbol) WireSyntaxSymbol {
	return WireSyntaxSymbol{
		name:       s.name.clone()
		detail:     if v := s.detail {
			v.clone()
		} else {
			none
		}
		kind:       s.kind.as_str()
		start:      offset(s.range.start)
		end:        offset(s.range.end)
		name_start: offset(s.name_range.start)
		name_end:   offset(s.name_range.end)
		parent:     if n := s.parent {
			offset(n)
		} else {
			none
		}
	}
}

pub fn fold_out(f SyntaxFold) WireSyntaxFold {
	return WireSyntaxFold{
		start_line: f.start_line
		end_line:   f.end_line
		kind:       match f.kind {
			.region { 'region' }
			.comment { 'comment' }
			.imports { 'imports' }
		}
	}
}
