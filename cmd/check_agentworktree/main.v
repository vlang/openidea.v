module main

import agentworktree

fn main() {
	title := 'Fix lexer UTF-16 columns!'
	assert agentworktree.slugify(&title) == 'fix-lexer-utf-16-columns'
	unicode := '修复越界'
	assert agentworktree.slugify(&unicode) == 'task'
	println('agentworktree: native ownership module linked')
}
