module toolsmanager

import crypto.sha256
import os
import toolregistry

const jdtls_milestones = 'https://download.eclipse.org/jdtls/milestones/'

fn (t &Tools) resolve_release(http &Http, source &toolregistry.ReleaseSource, assets &[]toolregistry.AssetRule, cancel &CancellationToken) !Download {
	match source {
		toolregistry.Fixed {
			return Download{ version: source.version.clone(), name: source.url.all_after_last('/'), url: source.url.clone(), sha256: source.sha256.clone() }
		}
		toolregistry.GitHub {
			return t.resolve_github_release(http, &source.repo, none, assets, cancel)!
		}
		toolregistry.GitHubTag {
			return t.resolve_github_release(http, &source.repo, source.tag.clone(), assets, cancel)!
		}
		toolregistry.HashiCorp {
			url := 'https://api.releases.hashicorp.com/v1/releases/${source.product}/latest'
			text := t.host().http_get(http, &url, cancel)!
			return t.host().source_pick(SourceRequest{ kind: .hashicorp, text: text, assets: assets.clone(), platform: t.platform })!
		}
		toolregistry.EclipseJdtls {
			index := t.host().http_get(http, jdtls_milestones, cancel)!
			version := t.host().jdtls_latest_milestone(&index) or { return failure(.protocol, 'no JDT LS milestone found') }
			url := '${jdtls_milestones}${version}/latest.txt'
			latest := t.host().http_get(http, &url, cancel)!
			return t.host().source_pick(SourceRequest{ kind: .jdtls, first: version.clone(), text: latest, platform: t.platform })!
		}
		toolregistry.OpenVsx {
			url := 'https://open-vsx.org/api/${source.namespace}/${source.extension}/latest'
			mut text := t.host().http_get(http, &url, cancel)!
			redirect := t.host().openvsx_platform_url(&text, assets, t.platform)!
			if selected := redirect.value { text = t.host().http_get(http, &selected, cancel)! }
			return t.host().source_pick(SourceRequest{ kind: .openvsx, text: text, assets: assets.clone(), platform: t.platform })!
		}
		toolregistry.MavenCentral {
			if t.downloads.configured_registries_only {
				return failure(.unavailable, '${source.group}:${source.artifact} is downloaded from Maven Central, and Settings › Tools › Download Mirrors allows only the configured package registries')
			}
			url := 'https://repo1.maven.org/maven2/${source.group.replace('.', '/')}/${source.artifact}/maven-metadata.xml'
			xml := t.host().http_get(http, &url, cancel)!
			return t.host().source_pick(SourceRequest{ kind: .maven, first: source.group.clone(), second: source.artifact.clone(), text: xml, platform: t.platform })!
		}
	}
}

fn github_page(repo &string, tag ?string) string {
	if selected := tag { return 'https://github.com/${*repo}/releases/tag/${selected}' }
	return 'https://github.com/${*repo}/releases/latest'
}

fn (t &Tools) resolve_github_release(http &Http, repo &string, tag ?string, assets &[]toolregistry.AssetRule, cancel &CancellationToken) !Download {
	url := if selected := tag {
		'https://api.github.com/repos/${*repo}/releases/tags/${selected}'
	} else {
		'https://api.github.com/repos/${*repo}/releases/latest'
	}
	text := t.host().http_get(http, &url, cancel) or {
		if is_kind(err, .cancelled) { return err }
		api := preserve_error(err)
		return t.resolve_github_web(http, repo, (if tag != none {
			?string(tag.clone())
		} else {
			?string(none)
		}), assets, cancel) or {
			if is_kind(err, .cancelled) { return err }
			page := github_page(repo, (if tag != none {
				?string(tag.clone())
			} else {
				?string(none)
			}))
			return failure(api.kind, '${api.message}\nDownload it from ${page} and set its Path in Settings › Languages & Frameworks › Language Servers.')
		}
	}
	return t.host().source_pick(SourceRequest{ kind: .github, text: text, assets: assets.clone(), platform: t.platform })!
}

fn (t &Tools) resolve_github_web(http &Http, repo &string, tag ?string, assets &[]toolregistry.AssetRule, cancel &CancellationToken) !Download {
	mut selected := ''
	if value := tag {
		selected = value.clone()
	} else {
		url := github_page(repo, none)
		page := t.host().http_effective_url(http, &url, cancel)!
		selected = t.host().github_tag_from_url(&page) or { return failure(.unavailable, '${*repo} has no published release') }
	}
	url := 'https://github.com/${*repo}/releases/expanded_assets/${selected}'
	list := t.host().http_get(http, &url, cancel)!
	return t.host().source_pick(SourceRequest{ kind: .github_web, first: repo.clone(), second: selected.clone(), text: list.clone(), assets: assets.clone(), platform: t.platform }) or {
		if !is_kind(err, .unavailable) { return err }
		page := github_page(repo, selected.clone())
		notes := t.host().http_get(http, &page, cancel)!
		return t.host().source_pick(SourceRequest{ kind: .github_web, first: repo.clone(), second: selected.clone(), text: list.clone(), notes: notes, assets: assets.clone(), platform: t.platform })!
	}
}

fn (t &Tools) install_release(spec &toolregistry.ToolSpec, source &toolregistry.ReleaseSource, assets &[]toolregistry.AssetRule, locate &[]string, cancel &CancellationToken, sink &Sink) ! {
	http := t.http()!
	message := if source is toolregistry.GitHubTag {
		'Resolving release ${source.tag}…'
	} else {
		'Resolving the latest release…'
	}
	line(sink, message)
	download := t.resolve_release(&http, source, assets, cancel)!
	line(sink, 'Downloading ${download.name} (${download.url})')
	staging := os.join_path(t.root_path, '.staging-${spec.name}')
	os.rmdir_all(staging) or {}
	os.mkdir_all(staging)!
	defer { os.rmdir_all(staging) or {} }
	t.download_and_unpack(spec, &http, &download, locate, &staging, cancel, sink)!
}

fn (t &Tools) download_and_unpack(spec &toolregistry.ToolSpec, http &Http, download &Download, locate &[]string, staging &string, cancel &CancellationToken, sink &Sink) ! {
	archive := fetch_verified(&t.downloads, t.host(), http, download, staging, cancel, sink)!
	line(sink, 'Extracting…')
	pkg := os.join_path(*staging, 'pkg')
	kind := t.host().archive_kind(&download.name)
	main := &spec.commands[0]
	phar := download.name.ends_with('.phar')
	exe_name := if phar {
		'${*main}.phar'
	} else if t.platform.os == .windows && !main.contains('.') {
		'${*main}.exe'
	} else {
		main.clone()
	}
	extract_to := if kind in [.gz, .raw] { os.join_path(pkg, 'bin') } else { pkg.clone() }
	t.host().extract(&archive, kind, &extract_to, &exe_name, cancel)!
	mut names := []string{}
	for name in locate {
		if t.platform.os == .windows && !name.contains('.') {
			names << ['${*name}.exe', '${*name}.cmd', '${*name}.bat']
		} else {
			names << name.clone()
		}
	}
	found := toolregistry.locate(pkg.clone(), &names) or { return failure(.io, '`${*main}` was not found in ${download.name}') }
	// locate is confined to pkg, so this is the exact lexical strip_prefix.
	prefix := pkg + os.path_separator
	if !found.starts_with(prefix) {
		return failure(.internal, 'located executable is outside unpacked package')
	}
	relative := found[prefix.len..].clone()
	final_dir := os.join_path(t.root_path, spec.name)
	clear_quarantine(&pkg)
	previous := os.join_path(t.root_path, '.previous-${spec.name}')
	os.rmdir_all(previous) or {}
	put_in_place(&pkg, &final_dir, &previous, cancel)!
	spawn remove_previous(previous.clone())
	target := os.join_path(final_dir, relative)
	bin := os.join_path(final_dir, 'bin')
	if is_bundle(main) {
		os.mkdir_all(bin)!
		stable := os.join_path(bin, *main)
		if target != stable { os.cp(target, stable)! }
	} else {
		$if !windows {
			metadata := os.stat(target)!
			os.chmod(target, int((metadata.mode & 0o777) | 0o755))!
		}
		existing := t.exe_in(&bin, main) or { '' }
		if existing != target {
			mut runtime := ?string(none)
			$if !windows {
				if spec.name == 'unity-debug' { runtime = 'mono' }
			}
			if runtime == none && phar { runtime = 'php' }
			t.host().link_executable(&bin, main, &target, runtime)!
		}
	}
	t.write_manifest(&spec.name, Manifest{ version: download.version.clone(), source: download.url.clone() })!
}

fn remove_previous(path string) { os.rmdir_all(path) or {} }

pub fn fetch_verified(downloads &DownloadSettings, host &Host, http &Http, download &Download, staging &string, cancel &CancellationToken, sink &Sink) !string {
	archive := os.join_path(*staging, download.name)
	candidates := host.mirror_candidates(&download.url, downloads)
	expected := expected_sha256(host, http, download, cancel)!
	mut failures := []string{}
	for index in 0 .. candidates.len {
		candidate := &candidates[index]
		if cancel.is_cancelled() { return cancelled() }
		if index > 0 { os.rm(archive) or {} }
		if candidates.len > 1 {
			line(sink, 'Trying ${candidate.description} (${index + 1} of ${candidates.len})…')
		}
		host.http_download(http, &candidate.url, &archive, download.size, cancel, sink) or {
			if is_kind(err, .cancelled) { return err }
			if mirror := candidate.mirror { host.mirror_report(&mirror, false) }
			failures << '${candidate.description}: ${err.msg()}'
			continue
		}
		if mirror := candidate.mirror { host.mirror_report(&mirror, true) }
		check_sha256(&archive, download, (if expected.value != none {
			?string(expected.value.clone())
		} else {
			?string(none)
		}), candidate.mirror != none, sink) or {
			if candidate.mirror != none {
				failures << '${candidate.description}: ${err.msg()}'
				continue
			}
			return err
		}
		if cancel.is_cancelled() { return cancelled() }
		return archive.clone()
	}
	return failure(.io, 'could not download ${download.name} (${failures.join('; ')})')
}

pub fn expected_sha256(host &Host, http &Http, download &Download, cancel &CancellationToken) !StringOption {
	if download.sha256 != none { return StringOption{ value: download.sha256.clone() } }
	if download.checksum_url == none { return StringOption{} }
	url := download.checksum_url.clone()
	text := host.http_get(http, &url, cancel) or {
		if is_kind(err, .cancelled) { return err }
		return StringOption{}
	}
	value := host.parse_checksum(&text, &download.name)
	return StringOption{ value: value }
}

pub fn check_sha256(archive &string, download &Download, expected ?string, via_mirror bool, sink &Sink) ! {
	hash := expected or {
		if via_mirror {
			return failure(.io, "${download.name} has no published checksum, so the mirror's copy is not trusted")
		}
		line(sink, 'No checksum published; skipping verification')
		return
	}
	mut file := os.open(*archive)!
	defer { file.close() }
	mut digest := sha256.new()
	mut buffer := []u8{len: 65536}
	for {
		count := file.read(mut buffer) or {
			if err.code() == 0 { break }
			return err
		}
		if count == 0 { break }
		digest.write(buffer[..count])!
	}
	actual := digest.sum([]u8{}).hex()
	if actual != hash {
		return failure(.io, 'checksum mismatch for ${download.name}: expected ${hash}, got ${actual}')
	}
	line(sink, 'Checksum verified (SHA-256)')
}

pub fn put_in_place(pkg &string, destination &string, aside &string, cancel &CancellationToken) ! {
	if cancel.is_cancelled() { return cancelled() }
	replaced := os.exists(*destination)
	if replaced { os.rename(*destination, *aside)! }
	os.rename(*pkg, *destination) or {
		if replaced { os.rename(*aside, *destination) or {} }
		return err
	}
}

fn clear_quarantine(dir &string) {
	$if macos {
		mut process := os.new_process('xattr')
		defer { process.close() }
		process.set_args(['-dr', 'com.apple.quarantine', dir.clone()])
		process.set_redirect_stdio()
		process.run()
		process.wait()
	} $else {
		_ = dir
	}
}
