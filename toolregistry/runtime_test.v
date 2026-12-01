module toolregistry

import crypto.sha256
import languageregistry
import os
import rand

fn test_names_are_unique() {
	mut names := map[string]bool{}
	for tool in tools {
		assert tool.name !in names
		names[tool.name] = true
	}
}

fn test_registry_names_match_language_configs() {
	registry := languageregistry.load(none) or { panic(err) }
	mut known := {
		'unity-debug\tunity-debug': true
	}
	for language in registry.all() {
		for server in language.language_servers {
			known['${server.name}\t${server.command}'] = true
		}
		if debugger := language.debugger {
			known['${debugger.adapter}\t${debugger.command}'] = true
		}
	}
	for tool in tools {
		if tool.kind !in [.plugin, .formatter, .cli] {
			assert '${tool.name}\t${tool.commands[0]}' in known
		}
	}
}

fn test_plugins_have_a_known_host() {
	for tool in tools {
		if tool.kind != .plugin {
			continue
		}
		mut host_found := false
		for entry in plugin_hosts {
			if entry.plugin == tool.name {
				host_found = find(entry.host) != none
				break
			}
		}
		assert host_found
	}
}

fn test_every_release_tool_covers_mac_linux_windows() {
	for tool in tools {
		if tool.method is Release {
			for platform_os in [Os.mac, .linux, .windows] {
				mut covered := false
				for asset in tool.method.assets {
					if asset.os == platform_os {
						covered = true
						break
					}
				}
				assert covered, '${tool.name} has no ${platform_os} release asset'
			}
		}
	}
}

struct AssetCase {
	platform Platform
	name     string
}

fn test_helm_ls_picks_the_pinned_native_binary() {
	tool := find('helm-ls') or { panic('expected helm-ls') }
	if tool.method is Release && tool.method.source is GitHubTag {
		assert tool.method.source.repo == 'mrjosh/helm-ls'
		assert tool.method.source.tag == 'v0.5.4'
	} else {
		assert false
	}
	cases := [
		AssetCase{Platform{.mac, .arm64}, 'helm_ls_darwin_arm64'},
		AssetCase{Platform{.mac, .x64}, 'helm_ls_darwin_amd64'},
		AssetCase{Platform{.linux, .arm64}, 'helm_ls_linux_arm64'},
		AssetCase{Platform{.linux, .x64}, 'helm_ls_linux_amd64'},
		AssetCase{Platform{.windows, .x64}, 'helm_ls_windows_amd64.exe'},
	]
	mut names := []string{cap: 10}
	for item in cases {
		names << '${item.name}.sha256sum'
	}
	for item in cases {
		names << item.name.clone()
	}
	rules := tool.asset_rules()
	for item in cases {
		assert (select_asset(&names, &rules, item.platform) or { '' }) == item.name
	}
}

fn test_kotlin_lsp_runs_its_launcher_rather_than_the_deprecated_wrapper() {
	tool := find('kotlin-lsp') or { panic('expected kotlin-lsp') }
	method := &tool.method
	if method is Release {
		root := os.join_path(os.temp_dir(), 'openidea-tool-registry-${rand.uuid_v4()}')
		defer { os.rmdir_all(root) or {} }
		dist := os.join_path(root, 'kotlin-server-263.7084.0')
		bin := os.join_path(dist, 'bin')
		os.mkdir_all(bin) or { panic(err) }
		wrapper := os.join_path(dist, 'kotlin-lsp.sh')
		launcher := os.join_path(bin, 'intellij-server')
		os.write_file(wrapper, '') or { panic(err) }
		os.write_file(launcher, '') or { panic(err) }
		assert (locate(root.clone(), &method.locate) or { '' }) == launcher
		os.rm(launcher) or { panic(err) }
		assert (locate(root.clone(), &method.locate) or { '' }) == wrapper
	} else {
		assert false
	}
}

fn test_kotlin_lsp_picks_the_native_archive_for_each_platform() {
	cases := [
		AssetCase{Platform{.mac, .x64}, 'kotlin-server-263.7084.0.sit'},
		AssetCase{Platform{.mac, .arm64}, 'kotlin-server-263.7084.0-aarch64.sit'},
		AssetCase{Platform{.linux, .x64}, 'kotlin-server-263.7084.0.tar.gz'},
		AssetCase{Platform{.linux, .arm64}, 'kotlin-server-263.7084.0-aarch64.tar.gz'},
		AssetCase{Platform{.windows, .x64}, 'kotlin-server-263.7084.0.win.zip'},
		AssetCase{Platform{.windows, .arm64}, 'kotlin-server-263.7084.0-aarch64.win.zip'},
	]
	mut names := []string{cap: 24}
	for os_name in ['mac', 'linux', 'win'] {
		for arch in ['amd64', 'aarch64'] {
			names << 'kotlin-server-0.0.27-${os_name}-${arch}.vsix'
			names << 'kotlin-server-0.0.27-${os_name}-${arch}.vsix.sha256'
		}
	}
	for item in cases {
		names << '${item.name}.sha256'
		names << item.name.clone()
	}
	tool := find('kotlin-lsp') or { panic('expected kotlin-lsp') }
	rules := tool.asset_rules()
	for item in cases {
		assert (select_asset(&names, &rules, item.platform) or { '' }) == item.name
	}
}

fn test_gh_release_picks_portable_archive_for_every_supported_platform() {
	cases := [
		AssetCase{Platform{.mac, .arm64}, 'gh_2.106.0_macOS_arm64.zip'},
		AssetCase{Platform{.mac, .x64}, 'gh_2.106.0_macOS_amd64.zip'},
		AssetCase{Platform{.linux, .arm64}, 'gh_2.106.0_linux_arm64.tar.gz'},
		AssetCase{Platform{.linux, .x64}, 'gh_2.106.0_linux_amd64.tar.gz'},
		AssetCase{Platform{.windows, .arm64}, 'gh_2.106.0_windows_arm64.zip'},
		AssetCase{Platform{.windows, .x64}, 'gh_2.106.0_windows_amd64.zip'},
	]
	mut names := [
		'gh_2.106.0_checksums.txt',
		'gh_2.106.0_linux_386.deb',
		'gh_2.106.0_linux_386.tar.gz',
		'gh_2.106.0_linux_amd64.deb',
		'gh_2.106.0_linux_amd64.rpm',
		'gh_2.106.0_linux_arm64.deb',
		'gh_2.106.0_linux_armv6.tar.gz',
		'gh_2.106.0_macOS_universal.pkg',
		'gh_2.106.0_windows_386.zip',
		'gh_2.106.0_windows_amd64.msi',
		'gh_2.106.0_windows_arm64.msi',
	]
	for item in cases {
		names << item.name.clone()
	}
	tool := find('gh') or { panic('expected GitHub CLI') }
	assert tool.kind == .cli
	rules := tool.asset_rules()
	for item in cases {
		assert (select_asset(&names, &rules, item.platform) or { '' }) == item.name
	}
	method := &tool.method
	if method is Release {
		root := os.join_path(os.temp_dir(), 'openidea-tool-registry-${rand.uuid_v4()}')
		defer { os.rmdir_all(root) or {} }
		bin := os.join_path(root, 'gh_2.106.0_macOS_arm64', 'bin')
		os.mkdir_all(bin) or { panic(err) }
		binary := os.join_path(bin, 'gh')
		os.write_file(binary, '') or { panic(err) }
		assert (locate(root.clone(), &method.locate) or { '' }) == binary
		windows_bin := os.join_path(bin, 'gh.exe')
		os.write_file(windows_bin, '') or { panic(err) }
		windows_commands := method.locate.map('${it}.exe')
		assert (locate(root.clone(), &windows_commands) or { '' }) == windows_bin
	} else {
		assert false
	}
}

fn test_bundled_lombok_checksum_matches_upstream() {
	tool := find('lombok') or { panic('expected the bundled JDT LS agent') }
	method := &tool.method
	assert method.label() == 'Bundled'
	if method is Bundled {
		assert method.filename == 'lombok-1.18.48-openidea.3.jar'
		assert sha256.sum(method.bytes.clone()).hex() == '26069a8138680f5e1100c83cd064d6aa7314385a1afcef74269cdcc41beb0442'
	} else {
		assert false
	}
}
