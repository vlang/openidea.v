module languageregistry

import toml

pub struct LanguageConfig implements IClone {
pub mut:
	id                 string
	name               string
	extensions         []string
	filenames          []string
	first_line         ?string  @[toml: 'first-line']
	line_comment       ?string  @[toml: 'line-comment']
	block_comment      []string @[toml: 'block-comment']
	indent             ?IndentConfig
	ui_mode            ?string           @[toml: 'ui-mode']
	framework_ui_modes []FrameworkUiMode @[toml: 'framework-ui-modes']
	framework_files    []FrameworkFiles  @[toml: 'framework-files']
	tree_sitter        ?string           @[toml: 'tree-sitter']
	language_servers   []LanguageServer  @[toml: 'language-servers']
	debugger           ?Debugger
	formatter          ?FormatterConfig
	scratch_template   ?string         @[toml: 'scratch-template']
	rainbow_brackets   RainbowBrackets @[toml: 'rainbow-brackets']
}

pub struct IndentConfig implements IClone {
pub:
	tab_size      u32  @[toml: 'tab-size']
	insert_spaces bool @[toml: 'insert-spaces']
}

pub struct FrameworkUiMode implements IClone {
pub:
	ui_mode      string   @[toml: 'ui-mode']
	root_markers []string @[toml: 'root-markers']
}

pub struct FrameworkFiles implements IClone {
pub:
	folder                string
	extensions            []string
	root_markers          []string @[toml: 'root-markers']
	root_marker_in_parent bool     @[toml: 'root-marker-in-parent']
}

pub struct RainbowBrackets implements IClone {
pub:
	angle []string
	tags  []string
}

pub struct FormatterConfig implements IClone {
pub:
	tool   string
	parser string
	range  bool
}

pub struct ProgramPin implements IClone {
pub:
	path string
	hash string
}

pub struct LanguageServer implements IClone {
pub mut:
	name                    string
	command                 string
	args                    []string
	env                     map[string]string
	requires_env            []string  @[toml: 'requires-env']
	root_markers            []string  @[toml: 'root-markers']
	require_root_marker     bool      @[toml: 'require-root-marker']
	initialization_options  ?toml.Any @[toml: 'initialization-options']
	settings                ?toml.Any
	install_hint            ?string @[toml: 'install-hint']
	connect                 ?string
	fallback                bool
	replaces                []string
	features                []string
	code_action_kinds       []string              @[toml: 'code-action-kinds']
	max_java                ?u32                  @[toml: 'max-java']
	launch_error            ?string               @[skip]
	tsserver_project        bool                  @[toml: 'tsserver-project']
	tsserver_project_extras TsserverProjectExtras @[skip]
	resync_on_configuration bool                  @[toml: 'resync-on-configuration']
	display_name            ?string               @[skip]
	pinned                  ?ProgramPin           @[skip]
}

pub struct TsserverProjectExtras implements IClone {
pub:
	extensions []string
	paths      map[string][]string
}

pub struct Debugger implements IClone {
pub mut:
	adapter                string
	command                string
	args                   []string
	transport              string = 'stdio'
	connect                ?string
	install_hint           ?string     @[toml: 'install-hint']
	resolve_lazy_variables bool        @[toml: 'resolve-lazy-variables']
	pinned                 ?ProgramPin @[skip]
}

// parse decodes built-in and user language definitions in the same format.
pub fn parse(src &string) !LanguageConfig {
	doc := toml.parse_text(*src) or { return err }
	value := doc.to_any()
	validate_config(&value) or { return err }
	return doc.decode[LanguageConfig]()
}
