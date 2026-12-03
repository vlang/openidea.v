module pluginsdk

pub enum CompletionKind {
	text
	method
	function
	constructor
	field
	variable
	class
	interface_kind
	module_kind
	property
	unit
	value
	enum_kind
	keyword
	snippet
	color
	file
	reference
	folder
	enum_member
	constant
	struct_kind
	event
	operator
	type_parameter
}

pub fn (value CompletionKind) as_str() string {
	return match value {
		.text { 'text' }
		.method { 'method' }
		.function { 'function' }
		.constructor { 'constructor' }
		.field { 'field' }
		.variable { 'variable' }
		.class { 'class' }
		.interface_kind { 'interface' }
		.module_kind { 'module' }
		.property { 'property' }
		.unit { 'unit' }
		.value { 'value' }
		.enum_kind { 'enum' }
		.keyword { 'keyword' }
		.snippet { 'snippet' }
		.color { 'color' }
		.file { 'file' }
		.reference { 'reference' }
		.folder { 'folder' }
		.enum_member { 'enum-member' }
		.constant { 'constant' }
		.struct_kind { 'struct' }
		.event { 'event' }
		.operator { 'operator' }
		.type_parameter { 'type-parameter' }
	}
}

pub enum TokenKind {
	namespace
	type_kind
	class
	enum_kind
	interface_kind
	struct_kind
	type_parameter
	parameter
	variable
	property
	enum_member
	event
	function
	method
	macro
	keyword
	modifier
	comment
	string_kind
	number
	regexp
	operator
	decorator
}

pub fn (value TokenKind) as_str() string {
	return match value {
		.namespace { 'namespace' }
		.type_kind { 'type' }
		.class { 'class' }
		.enum_kind { 'enum' }
		.interface_kind { 'interface' }
		.struct_kind { 'struct' }
		.type_parameter { 'type-parameter' }
		.parameter { 'parameter' }
		.variable { 'variable' }
		.property { 'property' }
		.enum_member { 'enum-member' }
		.event { 'event' }
		.function { 'function' }
		.method { 'method' }
		.macro { 'macro' }
		.keyword { 'keyword' }
		.modifier { 'modifier' }
		.comment { 'comment' }
		.string_kind { 'string' }
		.number { 'number' }
		.regexp { 'regexp' }
		.operator { 'operator' }
		.decorator { 'decorator' }
	}
}

pub enum TokenModifier {
	declaration
	definition
	readonly
	static_kind
	deprecated
	abstract
	async
	modification
	documentation
	default_library
}

pub fn (value TokenModifier) as_str() string {
	return match value {
		.declaration { 'declaration' }
		.definition { 'definition' }
		.readonly { 'readonly' }
		.static_kind { 'static' }
		.deprecated { 'deprecated' }
		.abstract { 'abstract' }
		.async { 'async' }
		.modification { 'modification' }
		.documentation { 'documentation' }
		.default_library { 'default-library' }
	}
}

pub enum HighlightKind {
	keyword
	string_kind
	string_special
	escape
	regexp
	atom
	number
	constant
	comment
	doc_comment
	function
	function_call
	builtin
	type_kind
	namespace
	variable
	self_variable
	property
	attribute
	macro
	label
	tag
	operator
	punctuation
}

pub fn (value HighlightKind) as_str() string {
	return match value {
		.keyword { 'keyword' }
		.string_kind { 'string' }
		.string_special { 'string-special' }
		.escape { 'escape' }
		.regexp { 'regexp' }
		.atom { 'atom' }
		.number { 'number' }
		.constant { 'constant' }
		.comment { 'comment' }
		.doc_comment { 'doc-comment' }
		.function { 'function' }
		.function_call { 'function-call' }
		.builtin { 'builtin' }
		.type_kind { 'type' }
		.namespace { 'namespace' }
		.variable { 'variable' }
		.self_variable { 'self-variable' }
		.property { 'property' }
		.attribute { 'attribute' }
		.macro { 'macro' }
		.label { 'label' }
		.tag { 'tag' }
		.operator { 'operator' }
		.punctuation { 'punctuation' }
	}
}

pub enum SymbolKind {
	module_kind
	namespace
	package
	class
	interface_kind
	struct_kind
	enum_kind
	enum_member
	trait
	function
	method
	constructor
	field
	property
	variable
	constant
	type_parameter
	type_alias
	macro
	event
	operator
	key
}

pub fn (value SymbolKind) as_str() string {
	return match value {
		.module_kind { 'module' }
		.namespace { 'namespace' }
		.package { 'package' }
		.class { 'class' }
		.interface_kind { 'interface' }
		.struct_kind { 'struct' }
		.enum_kind { 'enum' }
		.enum_member { 'enum-member' }
		.trait { 'trait' }
		.function { 'function' }
		.method { 'method' }
		.constructor { 'constructor' }
		.field { 'field' }
		.property { 'property' }
		.variable { 'variable' }
		.constant { 'constant' }
		.type_parameter { 'type-parameter' }
		.type_alias { 'type-alias' }
		.macro { 'macro' }
		.event { 'event' }
		.operator { 'operator' }
		.key { 'key' }
	}
}

pub enum InlayKind {
	type_kind
	parameter
	other
}

pub fn (value InlayKind) as_str() string {
	return match value {
		.type_kind { 'type' }
		.parameter { 'parameter' }
		.other { 'other' }
	}
}

pub enum RunTargetOperation {
	run
	test
}

pub enum FoldKind {
	region
	comment
	imports
}

pub enum Export {
	run_target_validation
	run_anything
	run_configuration_completion
	injections
	language_features
	mcp
	run_configurations
	launch_configurations
	execution_configurations
	test_results
	providers
	views
	indexing
	semantic_tokens
	file_actions
	hover_actions
	completion_list
	search
	endpoints
	details
	diagnostics
	hover
	commit_checks
	inlay_hints
	syntax
}
