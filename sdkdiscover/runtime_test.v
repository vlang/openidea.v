module sdkdiscover

import os
import time

fn temp_root(name_borrow &string) string {
	name := name_borrow.clone()

	path := os.join_path(os.temp_dir(), 'sdkdiscover-${name}-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(path) or { panic(err) }
	return path
}

fn touch(path_borrow &string) {
	path := path_borrow.clone()
	os.mkdir_all(os.dir(path.clone())) or { panic(err) }
	os.write_file(path.clone(), '') or { panic(err) }
}

fn hatch_venv(home_borrow &string) string {
	home := home_borrow.clone()

	python := join(join(home, bin_dir()), exe('python'.to_owned()))
	touch(python.clone())
	os.write_file(join(home, 'pyvenv.cfg'.to_owned()), 'version = 3.12.1\n') or { panic(err) }
	return python
}

fn pipenv_venv(home_borrow &string, project_borrow &string) string {
	home := home_borrow.clone()
	project := project_borrow.clone()

	python := hatch_venv(home.clone())
	os.write_file(join(home, '.project'.to_owned()), project) or { panic(err) }
	return python
}

fn fixture_installs(_ Tool) []Candidate { return []Candidate{} }

fn fixture_pin(_ &string, _ Tool) ?string { return none }

fn fixture_manager(_ &string) ?string { return none }

fn fixture_discovery() Discovery {
	return Discovery{ services: Services{ installs: fixture_installs, pinned_install: fixture_pin, manager_of: fixture_manager } }
}

fn fixture_env(values map[string]string) map[string]string { return values.clone() }

fn test_lists_sdks_newest_first() {
	sdks := dotnet_sdks('8.0.404 [/usr/local/share/dotnet/sdk]\n10.0.100-rc.2.25502.107 [/usr/local/share/dotnet/sdk]\n\nnot an sdk\n'.to_owned())
	assert sdks.len == 2
	assert sdks[0].name == '.NET 10.0' && sdks[0].version or { '' } == '10.0.100-rc.2.25502.107'
	assert sdks[1].name == '.NET 8.0' && sdks[1].path.ends_with(os.join_path('sdk', '8.0.404'))
	assert dotnet_sdks(''.to_owned()).len == 0
}

fn test_finds_the_zig_directory_of_each_layout() {
	tmp := temp_root('zig'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	for rel in ['0.14.1', 'brew/' + bin_dir(), 'zvm/x'] {
		touch(join(join(tmp, rel), exe('zig'.to_owned())))
	}
	assert zig_dir(join(tmp, '0.14.1'.to_owned())) or { '' } == join(tmp, '0.14.1'.to_owned())
	assert zig_dir(join(tmp, 'brew'.to_owned())) or { '' } == join(join(tmp, 'brew'.to_owned()), bin_dir())
	assert zig_dir(join(tmp, 'zvm'.to_owned())) or { '' } == join(tmp, 'zvm/x'.to_owned())
	assert zig_dir(join(tmp, 'missing'.to_owned())) == none
}

fn test_a_pixi_env_is_a_project_python_and_an_sdk_home() {
	root := temp_root('pixi'.to_owned())
	defer { os.rmdir_all(root) or {} }
	home := join(root, '.pixi/envs/default'.to_owned())
	bin := if current() == .windows { home.clone() } else { join(home, 'bin'.to_owned()) }
	python := join(bin, exe('python'.to_owned()))
	touch(python.clone())
	assert project_venv_python(root) or { '' } == python
	assert pixi_env_home(python) or { '' } == home
	assert pixi_env_name(python) or { '' } == 'default'
	os.mkdir_all(join(root, '.pixi/envs/aaa-empty'.to_owned())) or { panic(err) }
	assert project_venv_python(root) or { '' } == python
}

fn test_non_pixi_paths_have_no_pixi_home() {
	for path in ['/usr/bin/python3', '/p/.venv/bin/python', '/p/envs/x/bin/python'] {
		assert pixi_env_home(path) == none
	}
}

fn test_the_project_id_is_hatchs_hash_of_the_path() {
	assert hatch_project_id(.unix, '/Users/Me/Shop'.to_owned()) == 'nrZdKLu1'
	assert hatch_project_id(.mac, '/Users/Me/Shop'.to_owned()) == '6jvy1__M'
	assert hatch_project_id(.windows, '/Users/Me/Shop'.to_owned()) == '6jvy1__M'
	assert hatch_project_id(.mac, '/Users/me/Straße/shop'.to_owned()) == 'uZq42xD1'
	assert casefold('ẞſﬁΣς'.to_owned()) == 'sssfiσσ'
}

fn test_a_default_hatch_environment_at_a_custom_path_is_used_after_pipenv() {
	tmp := temp_root('hatch-custom'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	project := join(tmp, 'shop'.to_owned())
	subdir := join(project, 'src'.to_owned())
	os.mkdir_all(subdir) or { panic(err) }
	external := hatch_venv(join(tmp, 'custom default'.to_owned()))
	os.write_file(join(project, 'pyproject.toml'.to_owned()), "[tool.hatch.envs.default]\npath = '../custom default'\n") or { panic(err) }
	touch(join(project, 'Pipfile'.to_owned()))
	pipenv := hatch_venv(join(project, '.venv'.to_owned()))
	assert project_venv_python(subdir) or { '' } == pipenv
	os.rmdir_all(join(project, '.venv'.to_owned())) or { panic(err) }
	assert project_venv_python(subdir) or { '' } == real_or_path(external)
}

fn test_sdk_detection_uses_hatch_find_for_existing_custom_environments() {
	$if !windows {
		tmp := temp_root('hatch-find'.to_owned())
		defer { os.rmdir_all(tmp) or {} }
		project := join(tmp, 'shop'.to_owned())
		os.mkdir_all(project) or { panic(err) }
		touch(join(project, 'hatch.toml'.to_owned()))
		external := join(tmp, 'custom docs'.to_owned())
		docs := hatch_venv(external)
		hatch := join(tmp, 'hatch'.to_owned())
		script := '#!/bin/sh\ncase "$3 $4 $6" in\n\'env show \') echo \'{"default":{},"docs":{},"hatch-build":{}}\';;\n\'env find docs\') echo \'Looking up environment\'; echo \'${external}\';;\n\'env find default\') echo \'${tmp}/missing\';;\n*) exit 1;;\nesac\n'
		os.write_file(hatch.clone(), script) or { panic(err) }
		os.chmod(hatch.clone(), 0o755) or { panic(err) }
		d := fixture_discovery()
		sdks := d.python(project, hatch)
		mut matched := false
		for sdk in sdks {
			if sdk.path == docs {
				matched = true
				assert sdk.name == 'Python 3.12 (Hatch: shop:docs)' && sdk.source == 'hatch'
			}
		}
		assert matched
	}
}

fn test_the_project_is_the_nearest_folder_with_a_pyproject() {
	tmp := temp_root('hatch-root'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	shop := join(tmp, 'shop'.to_owned())
	os.mkdir_all(join(shop, 'src/pkg'.to_owned())) or { panic(err) }
	assert hatch_project_root(shop) == none
	touch(join(shop, 'hatch.toml'.to_owned()))
	assert hatch_project_root(shop) or { '' } == shop
	touch(join(shop, 'pyproject.toml'.to_owned()))
	assert hatch_project_root(join(shop, 'src/pkg'.to_owned())) or { '' } == shop
}

fn test_a_projects_environments_are_the_ones_under_its_id() {
	tmp := temp_root('hatch-envs'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	shop := join(tmp, 'shop'.to_owned())
	other := join(tmp, 'elsewhere/shop'.to_owned())
	os.mkdir_all(shop) or { panic(err) }
	storage := join(tmp, 'data/env/virtual'.to_owned())
	id := hatch_project_id(current(), real_or_path(shop))
	ours := join(join(storage, 'shop'.to_owned()), id)
	theirs := join(join(storage, 'shop'.to_owned()), hatch_project_id(current(), other))
	default_py := hatch_venv(join(ours, 'shop'.to_owned()))
	docs := hatch_venv(join(ours, 'docs'.to_owned()))
	other_py := hatch_venv(join(theirs, 'shop'.to_owned()))
	os.mkdir_all(join(ours, 'half-made'.to_owned())) or { panic(err) }
	internal := hatch_venv(join(ours, 'hatch-test.py3.12'.to_owned()))
	assert hatch_envs_in(shop, storage, current()) == [docs.clone(), default_py.clone()]
	assert hatch_env(grandparent(internal) or { '' }) == none
	assert hatch_envs_in(other, join(tmp, 'missing'.to_owned()), current()).len == 0
	sdk := python_sdk(default_py, 'venv'.to_owned(), shop) or { panic('missing default') }
	assert sdk.name == 'Python 3.12 (Hatch: shop)' && sdk.source == 'hatch'
	assert (python_sdk(docs, 'venv'.to_owned(), ''.to_owned()) or { panic('missing docs') }).name == 'Python 3.12 (Hatch: shop:docs)'
	assert (python_sdk(other_py, 'venv'.to_owned(), ''.to_owned()) or { panic('missing other') }).name == 'Python 3.12 (Hatch: shop)'
	named := hatch_venv(join(storage, 'hatch-shop/abcdefgh/hatch-shop'.to_owned()))
	assert (python_sdk(named, 'venv'.to_owned(), ''.to_owned()) or { panic('missing named') }).name == 'Python 3.12 (Hatch: hatch-shop)'
	plain := hatch_venv(join(tmp, 'a/b/c'.to_owned()))
	assert (python_sdk(plain, 'venv'.to_owned(), ''.to_owned()) or { panic('missing plain') }).source == 'venv'
}

fn test_environments_are_named_as_pipenv_names_them() {
	$if windows {
		assert pipenv_env_name(r'C:\Users\me\My Shop (2)'.to_owned()) == 'My_Shop__2_-ED1rXUDC'
	} $else {
		assert pipenv_env_name('/home/me/My Shop (2)'.to_owned()) == 'My_Shop__2_-6rNTtAUD'
	}
}

fn test_the_environment_named_for_the_pipfile_is_the_projects() {
	tmp := temp_root('pipenv-named'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	shop := join(tmp, 'shop'.to_owned())
	blog := join(tmp, 'blog'.to_owned())
	for project in [shop.clone(), blog.clone()] {
		os.mkdir_all(join(project, 'src/pkg'.to_owned())) or { panic(err) }
		touch(join(project, 'Pipfile'.to_owned()))
	}
	homes := [join(tmp, 'missing'.to_owned()), join(tmp, '.virtualenvs'.to_owned()),
		join(tmp, 'workon'.to_owned())]
	wrapper := pipenv_venv(join(homes[1], 'shop'.to_owned()), shop)
	shop_py := pipenv_venv(join(homes[2], pipenv_env_name(shop)), shop)
	blog_py := pipenv_venv(join(homes[2], pipenv_env_name(blog)), blog)
	assert pipenv_env_in(shop, homes.clone(), ''.to_owned()) or { '' } == shop_py
	assert pipenv_env_in(blog, homes.clone(), ''.to_owned()) or { '' } == blog_py
	assert pipfile_dir(join(shop, 'src/pkg'.to_owned())) or { '' } == shop
	assert pipfile_dir(tmp) == none
	sdk := python_sdk(shop_py, 'venv'.to_owned(), blog) or { panic('missing sdk') }
	assert sdk.name == 'Python 3.12 (Pipenv: shop)' && sdk.source == 'pipenv'
	assert sdk.home or { '' } == grandparent(shop_py) or { '' }
	other := python_sdk(wrapper, 'venv'.to_owned(), ''.to_owned()) or { panic('missing wrapper') }
	assert other.name == 'Python 3.12 (shop)' && other.source == 'venv'
}

fn test_a_pipenv_environment_inside_the_project_is_named_as_pipenvs() {
	tmp := temp_root('pipenv-local'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	shop := join(tmp, 'shop'.to_owned())
	os.mkdir_all(shop) or { panic(err) }
	touch(join(shop, 'Pipfile'.to_owned()))
	python := pipenv_venv(join(shop, '.venv'.to_owned()), shop)
	assert project_venv_python(shop) or { '' } == python
	assert pipenv_env_in(shop, []string{}, ''.to_owned()) or { '' } == python
	assert (python_sdk(python, 'venv'.to_owned(), shop) or { panic('missing sdk') }).name == 'Python 3.12 (Pipenv: shop)'
}

fn test_pipenv_uses_the_explicit_environment_without_a_project_marker() {
	tmp := temp_root('pipenv-explicit'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	shop := join(tmp, 'shop'.to_owned())
	subdir := join(shop, 'src'.to_owned())
	os.mkdir_all(subdir) or { panic(err) }
	touch(join(shop, 'Pipfile'.to_owned()))
	homes := [join(tmp, 'workon'.to_owned())]
	_ = pipenv_venv(join(homes[0], pipenv_env_name(shop)), shop)
	named := join(homes[0], 'named'.to_owned())
	named_py := pipenv_venv(named, shop)
	os.rm(join(named, '.project'.to_owned())) or { panic(err) }
	outside := join(tmp, 'outside'.to_owned())
	external := pipenv_venv(outside, shop)
	os.rm(join(outside, '.project'.to_owned())) or { panic(err) }
	marker := join(shop, '.venv'.to_owned())
	assert pipenv_env_in(shop, homes.clone(), 'named'.to_owned()) or { '' } == named_py
	assert pipenv_env_in(shop, []string{}, outside) or { '' } == external
	for pointer in ['../outside', outside.clone()] {
		os.write_file(marker.clone(), '  ${pointer}\n') or { panic(err) }
		assert pipenv_env_in(shop, homes.clone(), 'named'.to_owned()) or { '' } == external
		assert project_venv_python(subdir) or { '' } == external
	}
	d := fixture_discovery()
	sdks := d.detect(.python, subdir)
	assert sdks.len > 0 && sdks[0].path == external && sdks[0].name == 'Python 3.12 (Pipenv: shop)' && sdks[0].source == 'pipenv'
	os.write_file(marker.clone(), 'named') or { panic(err) }
	assert pipenv_env_in(shop, homes.clone(), ''.to_owned()) or { '' } == named_py
	os.write_file(marker.clone(), 'missing') or { panic(err) }
	assert pipenv_env_in(shop, homes.clone(), 'named'.to_owned()) == none
}

fn test_conda_envs_are_named_after_their_prefix_on_every_layout() {
	tmp := temp_root('conda-names'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	root := join(tmp, 'anaconda3'.to_owned())
	os.mkdir_all(join(root, 'condabin'.to_owned())) or { panic(err) }
	assert conda_env_name(join(root, 'envs/agent-gateway/python.exe'.to_owned())) or { '' } == 'agent-gateway'
	assert conda_env_name(join(root, 'python.exe'.to_owned())) or { '' } == 'base'
	assert conda_env_name(join(root, 'envs/ml/bin/python'.to_owned())) or { '' } == 'ml'
	assert conda_env_name(join(root, 'bin/python'.to_owned())) or { '' } == 'base'
	assert conda_env_name(join(tmp, 'work/.conda/python.exe'.to_owned())) or { '' } == '.conda'
	assert conda_env_home(join(root, 'envs/agent-gateway/python.exe'.to_owned())) or { '' } == join(root, 'envs/agent-gateway'.to_owned())
}

fn test_conda_env_list_names_named_prefix_and_bare_prefix_envs() {
	output := '# conda environments:\n#\nbase * D:\\soft\\anaconda3\nml D:\\soft\\anaconda3\\envs\\ml\n D:\\envs\\scratchpad\nlegacy C:\\Users\\dev\\.conda\\envs\\legacy\n'
	assert conda_env_list_prefixes(output) == [r'D:\soft\anaconda3', r'D:\soft\anaconda3\envs\ml',
		r'D:\envs\scratchpad', r'C:\Users\dev\.conda\envs\legacy']
}

fn test_conda_env_list_handles_unix_and_empty_output() {
	assert conda_env_list_prefixes(''.to_owned()).len == 0
	assert conda_env_list_prefixes('# conda environments:\n#\nbase * /opt/miniconda3\nprod /opt/miniconda3/envs/prod\n'.to_owned()) == [
		'/opt/miniconda3',
		'/opt/miniconda3/envs/prod',
	]
}

fn test_conda_env_list_parses_the_26_x_legend_and_prefix_envs() {
	output := '# conda environments:\n#\n# * -> active\n# + -> frozen\nbase d:\\ProgramData\\miniconda3\ncamera D:\\condaenvs\\camera\nllmstudy D:\\condaenvs\\llmstudy\nbase d:\\ProgramData\\miniconda3\n'
	assert conda_env_list_prefixes(output) == [r'd:\ProgramData\miniconda3', r'D:\condaenvs\camera',
		r'D:\condaenvs\llmstudy', r'd:\ProgramData\miniconda3']
}

fn test_conda_environments_txt_names_every_registered_prefix() {
	assert conda_environments_txt_prefixes('C:\\Users\\dev\\miniconda3\nD:\\condaenvs\\camera\n\n# comment\nD:\\condaenvs\\llmstudy\n'.to_owned()) == [
		r'C:\Users\dev\miniconda3',
		r'D:\condaenvs\camera',
		r'D:\condaenvs\llmstudy',
	]
	assert conda_environments_txt_prefixes(''.to_owned()).len == 0
}

fn test_poetry_venvs_follow_each_platforms_cache_dir() {
	home := '/home/me'
	local := 'C:/Users/me/AppData/Local'
	assert poetry_venv_dirs(.windows, home, fixture_env({
		'LOCALAPPDATA': local
	})) == [join(local, 'pypoetry/Cache/virtualenvs'.to_owned())]
	assert poetry_venv_dirs(.windows, home, fixture_env({})) == [join(home, 'AppData/Local/pypoetry/Cache/virtualenvs'.to_owned())]
	assert poetry_venv_dirs(.mac, home, fixture_env({})) == [join(home, 'Library/Caches/pypoetry/virtualenvs'.to_owned())]
	assert poetry_venv_dirs(.unix, home, fixture_env({})) == [join(home, '.cache/pypoetry/virtualenvs'.to_owned())]
	assert poetry_venv_dirs(.unix, home, fixture_env({
		'XDG_CACHE_HOME': '/xdg/cache'
	})) == [join('/xdg/cache'.to_owned(), 'pypoetry/virtualenvs'.to_owned())]
}

fn test_hatch_environments_follow_each_platforms_data_dir() {
	home := '/home/me'
	assert hatch_env_dir(.windows, home, fixture_env({
		'LOCALAPPDATA': 'C:/Users/me/AppData/Local'
	})) == join('C:/Users/me/AppData/Local'.to_owned(), 'hatch/env/virtual'.to_owned())
	assert hatch_env_dir(.mac, home, fixture_env({})) == join(home, 'Library/Application Support/hatch/env/virtual'.to_owned())
	assert hatch_env_dir(.unix, home, fixture_env({})) == join(home, '.local/share/hatch/env/virtual'.to_owned())
	assert hatch_env_dir(.unix, home, fixture_env({
		'XDG_DATA_HOME': '/xdg/data'
	})) == join('/xdg/data'.to_owned(), 'hatch/env/virtual'.to_owned())
	assert hatch_env_dir(.mac, home, fixture_env({
		'HATCH_DATA_DIR': '/hatch'
		'XDG_DATA_HOME':  '/xdg/data'
	})) == join('/hatch'.to_owned(), 'env/virtual'.to_owned())
}

fn test_workon_homes_follow_pipenv_and_virtualenvwrapper() {
	home := '/home/me'
	wrapper := join(home, '.virtualenvs'.to_owned())
	xdg := join(home, '.local/share/virtualenvs'.to_owned())
	defaults := if current() == .windows {
		[wrapper.clone(), xdg.clone()]
	} else {
		[xdg.clone(), wrapper.clone()]
	}
	assert workon_homes(home, fixture_env({
		'WORKON_HOME': ''
	})) == defaults
	actual := workon_homes(home, fixture_env({
		'WORKON_HOME':   '/envs'
		'XDG_DATA_HOME': '/xdg/data'
	}))
	assert actual[0] == '/envs'
	assert actual[1..] == if current() == .windows {
		[wrapper.clone(), join('/xdg/data'.to_owned(), 'virtualenvs'.to_owned())]
	} else {
		[join('/xdg/data'.to_owned(), 'virtualenvs'.to_owned()), wrapper.clone()]
	}
}

fn test_poetry_overrides_come_first_and_empty_ones_are_ignored() {
	assert poetry_venv_dirs(.unix, '/home/me'.to_owned(), fixture_env({
		'POETRY_VIRTUALENVS_PATH': '/envs'
		'POETRY_CACHE_DIR':        '/cache'
	})) == ['/envs', join('/cache'.to_owned(), 'virtualenvs'.to_owned())]
	assert poetry_venv_dirs(.unix, '/home/me'.to_owned(), fixture_env({
		'POETRY_VIRTUALENVS_PATH': ''
		'POETRY_CACHE_DIR':        ''
	})) == [join('/home/me'.to_owned(), '.cache/pypoetry/virtualenvs'.to_owned())]
}

fn test_uv_pythons_follow_each_platforms_data_dir() {
	home := '/home/me'
	roaming := 'C:/Users/me/AppData/Roaming'
	assert uv_python_dirs(.windows, home, fixture_env({
		'APPDATA': roaming
	})) == [join(roaming, 'uv/python'.to_owned()), join(roaming, 'uv/data/python'.to_owned())]
	assert uv_python_dirs(.mac, home, fixture_env({})) == [
		join(home, '.local/share/uv/python'.to_owned()),
		join(home, 'Library/Application Support/uv/python'.to_owned()),
	]
	assert uv_python_dirs(.unix, home, fixture_env({
		'XDG_DATA_HOME': '/xdg/data'
	})) == [join('/xdg/data'.to_owned(), 'uv/python'.to_owned())]
	assert uv_python_dirs(.unix, home, fixture_env({
		'UV_PYTHON_INSTALL_DIR': '/pythons'
	})) == ['/pythons', join(home, '.local/share/uv/python'.to_owned())]
}

fn test_a_uv_install_finds_its_interpreter_on_either_layout() {
	tmp := temp_root('uv'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	windows := join(tmp, 'cpython-windows'.to_owned())
	touch(join(windows, exe('python'.to_owned())))
	assert uv_python(windows) or { '' } == join(windows, exe('python'.to_owned()))
	unix := join(tmp, 'cpython-linux'.to_owned())
	touch(join(unix, ('bin/' + exe('python3'.to_owned())).clone()))
	assert uv_python(unix) or { '' } == join(unix, ('bin/' + exe('python3'.to_owned())).clone())
	temp := join(tmp, '.temp'.to_owned())
	os.mkdir_all(temp) or { panic(err) }
	assert uv_python(temp) == none
}

fn conda_install(root_borrow &string) string {
	root := root_borrow.clone()

	conda := if current() == .windows {
		join(root, 'Scripts/conda.exe'.to_owned())
	} else {
		join(root, 'bin/conda'.to_owned())
	}
	touch(conda.clone())
	os.mkdir_all(join(root, 'condabin'.to_owned())) or { panic(err) }
	return conda
}

fn test_conda_off_path_is_found_through_its_registered_environments() {
	tmp := temp_root('conda-exe'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	home := join(tmp, 'home'.to_owned())
	guesses := [join(home, 'miniconda3'.to_owned())]
	assert conda_exe_off_path(home, fixture_env({}), guesses.clone()) == none
	conda := conda_install(join(tmp, 'D/Anaconda3'.to_owned()))
	registry := join(home, '.conda/environments.txt'.to_owned())
	touch(registry.clone())
	os.write_file(registry.clone(), join(tmp, 'D/Anaconda3/envs/demo'.to_owned()) + '\n') or { panic(err) }
	assert conda_exe_off_path(home, fixture_env({}), guesses.clone()) or { '' } == conda
	own := conda_install(join(home, 'miniconda3'.to_owned()))
	assert conda_exe_off_path(home, fixture_env({}), guesses.clone()) or { '' } == own
	assert conda_exe_off_path(home, fixture_env({
		'CONDA_EXE': conda.clone()
	}), guesses.clone()) or { '' } == conda
}

fn test_all_users_installs_are_guessed_in_program_data() {
	guesses := conda_install_guesses('/home/u'.to_owned(), fixture_env({
		'ProgramData': r'C:\ProgramData'
	}))
	assert join(r'C:\ProgramData'.to_owned(), 'anaconda3'.to_owned()) in guesses
	for path in conda_install_guesses('/home/u'.to_owned(), fixture_env({})) {
		assert !path.starts_with(r'C:\ProgramData')
	}
}

fn test_a_conda_interpreter_is_created_with_its_own_installations_conda() {
	tmp := temp_root('conda-own'.to_owned())
	defer { os.rmdir_all(tmp) or {} }
	root := join(tmp, 'D/Anaconda3'.to_owned())
	conda := conda_install(root)
	base := if current() == .windows {
		join(root, exe('python'.to_owned()))
	} else {
		join(root, ('bin/' + exe('python'.to_owned())).clone())
	}
	env_home := join(root, 'envs/py312'.to_owned())
	python := if current() == .windows {
		join(env_home, exe('python'.to_owned()))
	} else {
		join(env_home, ('bin/' + exe('python'.to_owned())).clone())
	}
	assert conda_install_of(base) or { '' } == root
	assert conda_install_of(python) or { '' } == root
	assert conda_install_of(join(tmp, 'venv/bin/python'.to_owned())) == none
	assert conda_of_install(conda_install_of(python) or { '' }) or { '' } == conda
}

fn test_conda_runs_with_its_installations_dlls_on_path() {
	root := if current() == .windows { r'C:\Anaconda3' } else { '/opt/Anaconda3' }
	system := if current() == .windows { r'C:\Windows' } else { '/usr/bin' }
	path := conda_windows_path(join(root, 'Scripts/conda.exe'.to_owned()), system) or { panic('invalid path') }
	dirs := split_path(path)
	assert dirs[0] == root && dirs.last() == system
	assert join(root, 'Library/bin'.to_owned()) in dirs
}

fn test_casefold_expands_dotted_capital_i() {
	assert casefold('İstanbul'.to_owned()) == 'i\u0307stanbul'
}

fn test_php_names_sorting_and_parallel_probe_order() {
	for name in ['php8.1', 'php81', 'php8.exe', 'php8.3.exe'] {
		assert is_versioned_php_name(name)
	}
	for name in ['php', 'php-cgi8.1', 'phpize8.1', 'phpdbg8.1', 'php8.1.2', 'php8.', 'php.8'] {
		assert !is_versioned_php_name(name)
	}
	mut sdks := [Sdk{ path: 'first', version: '8.3.9' }, Sdk{ path: 'latest', version: '8.3.12' },
		Sdk{ path: 'same', version: '8.3.9' }]
	newest_first(mut sdks)
	assert sdks[0].path == 'latest' && sdks[1].path == 'first' && sdks[2].path == 'same'
	$if !windows {
		tmp := temp_root('parallel'.to_owned())
		defer { os.rmdir_all(tmp) or {} }
		first := join(tmp, 'first'.to_owned())
		second := join(tmp, 'second'.to_owned())
		os.write_file(first.clone(), '#!/bin/sh\nsleep 0.10\nprintf "v1.2.3\\n"\n') or { panic(err) }
		os.write_file(second.clone(), '#!/bin/sh\nprintf "v2.3.4\\n"\n') or { panic(err) }
		os.chmod(first.clone(), 0o755) or { panic(err) }
		os.chmod(second.clone(), 0o755) or { panic(err) }
		jobs := [Probe{ kind: .node, path: first.clone(), source: 'first' },
			Probe{ kind: .node, path: join(tmp, 'missing'.to_owned()), source: 'missing' },
			Probe{ kind: .node, path: second.clone(), source: 'second' }]
		result := par_map(&jobs)
		assert result.len == 2 && result[0].source == 'first' && result[1].source == 'second'
		assert result[0].version or { '' } == '1.2.3'
		assert result[1].version or { '' } == '2.3.4'
	}
}

fn test_query_timeout_stdout_preference_and_native_argv() {
	$if !windows {
		assert query('/bin/sh'.to_owned(), ['-c', 'printf "out"; printf "err" >&2'], time.second) or { '' } == 'out'
		assert query('/bin/sh'.to_owned(), ['-c', 'printf "err" >&2'], time.second) or { '' } == 'err'
		assert query('/bin/sh'.to_owned(), ['-c', 'exit 7'], time.second) == none
		mut watch := time.new_stopwatch()
		assert query('/bin/sh'.to_owned(), ['-c', 'sleep 3'], 50 * time.millisecond) == none
		assert watch.elapsed() < 2 * time.second
		assert query('/bin/printf'.to_owned(), ['%s', 'value with spaces; $(false)'], time.second) or { '' } == 'value with spaces; $(false)'
	}
}
