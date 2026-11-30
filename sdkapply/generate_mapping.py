#!/usr/bin/env python3
"""Map every selected Rust item to independently scanned V definitions."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from audit_rust_ports import UPSTREAM_COMMIT, v_symbols

NOTES = {
    "non_empty": "V returns an owned trimmed copy instead of retaining a borrowed string view.",
    "object_entry": "The native helper returns an owned object subtree; callers explicitly write the subtree back, preserving parent data while ending the nested borrow.",
    "configure_server": "All language branches and their ordering are translated; imported discovery and language-specific engines are explicit Services callbacks.",
    "apply_to_run_configs_in": "Owned configurations are cloned out of the mutable array, processed by apply_run_config, and replaced. Per-module toolchain caching and all precedence decisions remain native V.",
    "without_derived_in": "Native fixed-point removal reprobes both configured and plain runs with the same inherited fallback; generated build JAVA_HOME and Maven goal-prefix rules remain intact.",
    "configure_gradle_classpath": "Writes the exact embedded upstream Gradle init script under its FNV-1a content hash, rejecting directories whose full path contains Unicode whitespace.",
    "merge_init_options": "Owned native JSON trees retain TOML's no-null constraint; incompatible layers leave the previous initialization value untouched.",
    "jdk_setting": "Named JdkSetting preserves unset versus configured-invalid versus configured-valid results.",
    "ruff_configuration": "OptionalPath represents Rust Result<Option<PathBuf>> without losing either missing or invalid states.",
    "jdtls_jdk": "OptionalJdk represents Rust Result<Option<Jdk>>; imported executable/module validation is an explicit callback.",
    "maven_option_groups": "Native groups own string copies instead of retaining borrowed input slices.",
}

DEPENDENCIES = {
    "unavailable_pin": ("pinned::pinned_install", "No version-manager installation is inferred until an adapter is supplied."),
    "unavailable_java_version": ("java::project_java_version", "No build-specific Java release is inferred; the caller's explicit release and project JDK still apply."),
    "unavailable_native_typescript": ("npm::native_typescript", "No native TypeScript 7 executable is selected until package discovery is supplied."),
    "unavailable_server_package": ("vue::server_package", "No Vue server package is inferred; no hybrid plugin is injected without it."),
    "unavailable_cli_paths": ("vue::cli_paths", "Returns no CLI-derived aliases until the bounded external config evaluator is supplied."),
    "unavailable_aliases": ("path_aliases::paths", "Returns no aliases until the external build-config reader is supplied."),
    "unavailable_resolution_plugin": ("vue::module_resolution_plugin", "Reports no installed companion plugin; the selected registration function returns false."),
    "unavailable_packages": ("path_aliases::packages", "Reports no alias packages until discovery is supplied."),
    "unavailable_alias_plugin": ("path_aliases::tsserver_plugin", "Reports unavailable external plugin generation."),
    "unavailable_css_enabled": ("css_modules::enabled", "Defaults to false until marker discovery is supplied."),
    "unavailable_declared_plugins": ("tsconfig_plugins::declared", "Reports no discovered plugin packages until a reader is supplied."),
    "unavailable_plugin_probe": ("tsconfig_plugins::probe_location", "Does not fabricate a package probe or claim it was installed."),
    "unavailable_angular_package": ("angular::server_package", "Missing package lookup becomes the translated Angular launch error."),
    "unavailable_version": ("angular::core_version", "No Angular version is inferred."),
    "unavailable_version_args": ("angular::version_args", "No version-specific arguments are inferred without its adapter."),
    "unavailable_extra_server": ("astro::configure; mdx::configure; arduino::configure", "Sets a named unavailable launch error instead of silently claiming the imported engine was configured."),
    "unavailable_runs": ("ide_run::load_user_configs; ide_run::detect", "Provides no saved/detected configuration records until those services are supplied."),
    "native_project_python": ("discover::project_venv_python", "Native filesystem fallback recognizes .venv/venv/.env/env; pixi/Pipenv/Hatch discovery belongs to a supplied service."),
    "native_project_ruby": ("ruby::project_ruby", "Native PATH fallback; version-manager Ruby discovery belongs to a supplied service."),
    "native_jdk_at": ("java::jdk_at", "Native filesystem/release-file adapter for explicitly selected JDKs."),
    "native_installed_jdks": ("java::installed_jdks", "Native JAVA_HOME fallback; full platform installation enumeration remains injectable."),
    "native_validate_server_jdk": ("java_runtime::supports_java_bundles; java::java_execution_error", "Checks modular JDK files and executable permissions without launching Java; architecture/runtime probes require an adapter."),
    "native_workspace_typescript": ("discover::workspace_tsdk", "Native ancestor search for node_modules/typescript/lib with the language-service API."),
    "native_has_ts_api": ("npm::has_ts_api", "Native presence check for typescript.js."),
    "native_own_typescript": ("npm::own_typescript", "Native direct dependency lookup; package hoisting can be supplied by the resolver service."),
    "native_vue_project": ("vue::vue_project", "Native package.json Vue/CLI dependency check."),
    "native_ruby_gem_bins": ("ruby::gem_bin_dirs", "Conservative native executable-directory fallback; querying Ruby's Gem.bindir requires a supplied service."),
    "native_go_build": ("go::build_settings", "Native translation of the imported build-tag mapping used by this apply layer."),
    "native_go_modules": ("go::module_environment", "Copies explicit module environment; automatic vendor/workspace inference requires its service."),
    "native_php_level": ("php::language_level", "Uses explicit language level; Composer constraint inference requires its service."),
    "native_php_stubs": ("php::intelephense_stubs", "Uses explicit stubs when supplied; extension discovery remains external."),
    "native_php_includes": ("php::include_paths", "Resolves explicit include paths; external library discovery remains external."),
    "native_project_cache_path": ("ide_core::project_dir::path", "Native .openidea path fallback; a host can provide its migration-aware path resolver."),
    "native_gradle_script": ("include_str!(gradle-classpath.init.gradle)", "Returns the exact committed upstream script resource."),
    "config_owner": ("ide_run::scope::owner", "Native explicit extras.params.owner then cwd fallback; full detected owner inference remains a documented integration boundary."),
}

def generate() -> dict:
    manifest = json.loads((ROOT / "rust_ports.json").read_text())
    port = next(item for item in manifest["ports"] if item["module"] == "sdkapply")
    symbols = {}
    for file in sorted((ROOT / "sdkapply").glob("*.v")):
        for symbol in v_symbols(file.read_text()):
            symbols.setdefault(symbol["symbol"], []).append({**symbol, "file": file.relative_to(ROOT).as_posix()})

    def target(name):
        matches = symbols.get(name, [])
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one native definition for {name}: {len(matches)}")
        return {"file": matches[0]["file"], "symbol": name}

    functions = []
    for item in port["functions"]:
        name = item["name"]
        native = "test_" + name if "test_" + name in symbols else name
        targets = [target(native)]
        if name == "apply_to_run_configs_in":
            targets.append(target("apply_run_config"))
        functions.append({"rust_id": item["id"], "targets": targets, "status": "translated",
                          "notes": NOTES.get(name, "Native ownership-checked implementation of the selected control flow and data transformations.")})
    declarations = []
    for item in port["declarations"]:
        if item["kind"] == "mod":
            continue
        name = item["name"].lower() if item["kind"] == "const" else item["name"]
        declarations.append({"rust_id": item["id"], "targets": [target(name)], "status": "translated",
                             "notes": "Native V declaration. Embedded external resource text is retained exactly where the source includes it."})
    return {"source": port["source"], "upstream_commit": UPSTREAM_COMMIT, "source_counts": port["summary"],
            "ownership": "Mandatory -ownership. Settings and configuration inputs are borrowed; retained trees, runs, groups and results have explicit owned copies. No raw-pointer ownership bypass or owning closure capture.",
            "functions": functions, "declarations": declarations, "comment_ledger": "sdkapply/source_comments.v",
            "external_placeholders": [{"rust_symbol": rust, "reason": "Defined outside the selected Rust file.", "behavior": behavior,
                                       "targets": [target(name)]} for name, (rust, behavior) in DEPENDENCIES.items()]}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    output = ROOT / "sdkapply/translation.json"
    content = json.dumps(generate(), ensure_ascii=False, indent=2) + "\n"
    if args.check:
        if output.read_text() != content:
            raise SystemExit("sdkapply translation map differs from source/native definitions")
        print("SDK apply mapping matches all independently scanned definitions.")
    else:
        output.write_text(content)
