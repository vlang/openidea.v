// Optional native ui2 host for the first translated OpenIdea source file.
// The bindings themselves contain no UI and compile separately with -ownership.
// Current upstream ui2 still requires its ordinary V compilation mode.
module main

import ui2

fn build() ui2.Element {
	return ui2.screen(0xf4f6f8, [
		ui2.label('title', 'OpenIdea V', ui2.rect(24, 20, 700, 56), ui2.TextStyle{
			size: 32
			bold: true
		}),
		ui2.label('source', 'First translated source: src/bindings.ts',
			ui2.rect(24, 84, 700, 40), ui2.TextStyle{ size: 18 }),
		ui2.label('commands', '963 command wrappers', ui2.rect(24, 140, 700, 40),
			ui2.TextStyle{ size: 22 }),
		ui2.label('types', '1304 type declarations', ui2.rect(24, 184, 700, 40),
			ui2.TextStyle{ size: 22 }),
		ui2.label('status', 'Backend integrations are placeholders until their modules are translated.',
			ui2.rect(24, 250, 700, 72), ui2.TextStyle{ size: 16, lines: 0 }),
	])
}

fn event(_ string) {}

fn main() {
	ui2.run_window('OpenIdea V', 760, 360, build, event)
}
