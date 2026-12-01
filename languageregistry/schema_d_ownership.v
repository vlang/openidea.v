module languageregistry

import toml

fn validate_config(value &toml.Any) ! {
	require_fields(value, 'language', ['id', 'name']) or { return err }
	check_config_table[LanguageConfig](value) or { return err }
}

fn require_fields(value &toml.Any, label string, keys []string) ! {
	if value !is map[string]toml.Any {
		return error('${label}: expected a table')
	}
	for key in keys {
		if key !in value {
			return error('${label}: missing ${key}')
		}
	}
}

// Validate TOML before decoding because the standard decoder also accepts scalar
// coercions that the source's typed deserializer rejects.
fn check_config_table[T](value &toml.Any) ! {
	if value !is map[string]toml.Any {
		return error('${T.name}: expected a table')
	}
	for key, item in value {
		$for field in T.fields {
			field_key := field.name.replace('_', '-')
			if 'skip' !in field.attrs && key == field_key {
				$if field.typ is string || field.typ is ?string {
					if item !is string { return error('${key}: expected a string') }
				} $else $if field.typ is bool {
					if item !is bool { return error('${key}: expected a boolean') }
				} $else $if field.typ is u32 || field.typ is ?u32 {
					if item !is int && item !is i64 && item !is u64 {
						return error('${key}: expected an unsigned integer')
					}
					if item.i64() < 0 || item.u64() > u64(4294967295) {
						return error('${key}: expected a 32-bit unsigned integer')
					}
				} $else $if field.typ is []string {
					validate_strings(&item, key, key == 'block-comment') or { return err }
				} $else $if field.typ is map[string]string {
					if item !is map[string]toml.Any { return error('${key}: expected a table') }
					for subkey, element in item {
						if element !is string {
							return error('${key}.${subkey}: expected a string')
						}
					}
				} $else $if field.typ is []LanguageServer {
					check_config_array[LanguageServer](&item, key, ['name', 'command']) or { return err }
				} $else $if field.typ is []FrameworkUiMode {
					check_config_array[FrameworkUiMode](&item, key, ['ui-mode', 'root-markers']) or { return err }
				} $else $if field.typ is []FrameworkFiles {
					check_config_array[FrameworkFiles](&item, key, ['folder', 'extensions',
						'root-markers']) or { return err }
				} $else $if field.typ is ?IndentConfig {
					require_fields(&item, key, ['tab-size', 'insert-spaces']) or { return err }
					check_config_table[IndentConfig](&item) or { return err }
				} $else $if field.typ is ?Debugger {
					require_fields(&item, key, ['adapter', 'command']) or { return err }
					check_config_table[Debugger](&item) or { return err }
				} $else $if field.typ is ?FormatterConfig {
					require_fields(&item, key, ['tool', 'parser']) or { return err }
					check_config_table[FormatterConfig](&item) or { return err }
				} $else $if field.typ is RainbowBrackets {
					check_config_table[RainbowBrackets](&item) or { return err }
				}
			}
		}
	}
}

fn check_config_array[T](value &toml.Any, name string, keys []string) ! {
	if value !is []toml.Any {
		return error('${name}: expected an array')
	}
	for element in value {
		require_fields(&element, name, keys.clone()) or { return err }
		check_config_table[T](&element) or { return err }
	}
}

fn validate_strings(value &toml.Any, name string, pair bool) ! {
	if value !is []toml.Any {
		return error('${name}: expected an array of strings')
	}
	if pair && value.len != 2 {
		return error('${name}: expected opening and closing delimiters')
	}
	for element in value {
		if element !is string {
			return error('${name}: expected an array of strings')
		}
	}
}
