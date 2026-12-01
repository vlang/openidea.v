module languageregistry

import toml

pub fn (c &LanguageConfig) clone() LanguageConfig {
	return LanguageConfig{
		id:                 c.id.clone()
		name:               c.name.clone()
		extensions:         c.extensions.clone()
		filenames:          c.filenames.clone()
		first_line:         if value := c.first_line { value.clone() } else { none }
		line_comment:       if value := c.line_comment { value.clone() } else { none }
		block_comment:      c.block_comment.clone()
		indent:             if value := c.indent { value.clone() } else { none }
		ui_mode:            if value := c.ui_mode { value.clone() } else { none }
		framework_ui_modes: c.framework_ui_modes.clone()
		framework_files:    c.framework_files.clone()
		tree_sitter:        if value := c.tree_sitter { value.clone() } else { none }
		language_servers:   c.language_servers.clone()
		debugger:           if value := c.debugger { value.clone() } else { none }
		formatter:          if value := c.formatter { value.clone() } else { none }
		scratch_template:   if value := c.scratch_template { value.clone() } else { none }
		rainbow_brackets:   c.rainbow_brackets.clone()
	}
}

pub fn (c &IndentConfig) clone() IndentConfig {
	return IndentConfig{
		tab_size:      c.tab_size
		insert_spaces: c.insert_spaces
	}
}

pub fn (c &FrameworkUiMode) clone() FrameworkUiMode {
	return FrameworkUiMode{
		ui_mode:      c.ui_mode.clone()
		root_markers: c.root_markers.clone()
	}
}

pub fn (c &FrameworkFiles) clone() FrameworkFiles {
	return FrameworkFiles{
		folder:                c.folder.clone()
		extensions:            c.extensions.clone()
		root_markers:          c.root_markers.clone()
		root_marker_in_parent: c.root_marker_in_parent
	}
}

pub fn (c &RainbowBrackets) clone() RainbowBrackets {
	return RainbowBrackets{
		angle: c.angle.clone()
		tags:  c.tags.clone()
	}
}

pub fn (c &FormatterConfig) clone() FormatterConfig {
	return FormatterConfig{
		tool:   c.tool.clone()
		parser: c.parser.clone()
		range:  c.range
	}
}

pub fn (c &ProgramPin) clone() ProgramPin {
	return ProgramPin{
		path: c.path.clone()
		hash: c.hash.clone()
	}
}

pub fn (c &LanguageServer) clone() LanguageServer {
	return LanguageServer{
		name:                    c.name.clone()
		command:                 c.command.clone()
		args:                    c.args.clone()
		env:                     c.env.clone()
		requires_env:            c.requires_env.clone()
		root_markers:            c.root_markers.clone()
		require_root_marker:     c.require_root_marker
		initialization_options:  if value := c.initialization_options {
			clone_toml(&value)
		} else {
			none
		}
		settings:                if value := c.settings { clone_toml(&value) } else { none }
		install_hint:            if value := c.install_hint { value.clone() } else { none }
		connect:                 if value := c.connect { value.clone() } else { none }
		fallback:                c.fallback
		replaces:                c.replaces.clone()
		features:                c.features.clone()
		code_action_kinds:       c.code_action_kinds.clone()
		max_java:                c.max_java
		launch_error:            if value := c.launch_error { value.clone() } else { none }
		tsserver_project:        c.tsserver_project
		tsserver_project_extras: c.tsserver_project_extras.clone()
		resync_on_configuration: c.resync_on_configuration
		display_name:            if value := c.display_name { value.clone() } else { none }
		pinned:                  if value := c.pinned { value.clone() } else { none }
	}
}

pub fn (c &TsserverProjectExtras) clone() TsserverProjectExtras {
	return TsserverProjectExtras{
		extensions: c.extensions.clone()
		paths:      c.paths.clone()
	}
}

pub fn (c &Debugger) clone() Debugger {
	return Debugger{
		adapter:                c.adapter.clone()
		command:                c.command.clone()
		args:                   c.args.clone()
		transport:              c.transport.clone()
		connect:                if value := c.connect { value.clone() } else { none }
		install_hint:           if value := c.install_hint { value.clone() } else { none }
		resolve_lazy_variables: c.resolve_lazy_variables
		pinned:                 if value := c.pinned { value.clone() } else { none }
	}
}

fn clone_toml(value &toml.Any) toml.Any {
	match value {
		string { return toml.Any(value.clone()) }
		[]toml.Any {
			mut values := []toml.Any{cap: value.len}
			for item in value {
				values << clone_toml(&item)
			}
			return toml.Any(values)
		}
		map[string]toml.Any {
			mut values := map[string]toml.Any{}
			for key, item in value {
				values[key] = clone_toml(&item)
			}
			return toml.Any(values)
		}
		toml.Date { return toml.Any(value) }
		toml.DateTime { return toml.Any(value) }
		toml.Time { return toml.Any(value) }
		toml.Null { return toml.Any(toml.Null{}) }
		bool { return toml.Any(value) }
		int { return toml.Any(value) }
		i64 { return toml.Any(value) }
		u64 { return toml.Any(value) }
		f32 { return toml.Any(value) }
		f64 { return toml.Any(value) }
	}
}
