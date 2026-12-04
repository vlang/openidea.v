module main

import workspacesettings

fn main() {
	language := 'zh-Hant-HK'
	assert workspacesettings.ui_locale_for(&language) == 'zh-TW'
	assert workspacesettings.ui_locales.len == 10
	println('workspacesettings: locale and complete native module linked')
}
