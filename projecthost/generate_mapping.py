#!/usr/bin/env python3
"""Index the rank-9 implementation and factored Rust closures by real V symbols.

This is an inventory, not a behavioral proof. The runtime tests separately
exercise source scenarios and ownership, hook, scope, and lifecycle regressions.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from audit_rust_ports import UPSTREAM_COMMIT, v_symbols

OVERRIDES = {
    "L2283:new": ["new_history_observer"],
    "L2981:git": ["run_git"],
    "L100:open_project": ["Host.open_project", "install_lsp_hooks", "Project.configure_server_hook",
        "Project.prepare_server_hook", "Project.project_files_changed", "ProjectHooks.configure",
        "ProjectHooks.prepare", "ProjectHooks.servers", "ProjectHooks.apply_edit",
        "ProjectHooks.shared_workspace", "ProjectHooks.watch_roots", "ProjectHooks.candidates", "ProjectHooks.project_excludes", "prune_history",
        "scan_repositories_owned", "github_auth", "ProjectHooks.agent_security", "ProjectHooks.workspace_roots",
        "ProjectHooks.git_executable", "ProjectHooks.git_enabled"],
    "L802:project_services": ["Host.project_services", "ProjectHooks.new_task_approvals",
        "ProjectHooks.recovery_settings", "ProjectHooks.skills_policy", "ProjectHooks.memory_policy",
        "ProjectHooks.session_mcp_servers", "ProjectHooks.mcp_executable", "ProjectHooks.env_secrets"],
    "L1082:db_sources_watch": ["db_sources_watch", "ProjectHooks.db_sources_changed", "reconcile_db"],
    "L1100:light_watcher": ["light_watcher", "Project.light_files_changed"],
    "L1925:content_root_watcher": ["content_root_watcher", "Project.content_files_changed"],
    "L2493:git_metadata_watch": ["git_metadata_watch", "WatchCallback.changed"],
    "L2325:saved": ["DeployObserver.saved", "upload_saved"],
    "L2339:delete_deployed": ["delete_deployed", "delete_worker"],
}

NOTES = {
    "L100:open_project": "The native constructor preserves manifest-before-close, warm reuse, environment-before-children, per-window opening serialization, carried untitled buffers, native LSP initialization and startup order. Owning weak contexts replace the Rust closures; the complete config/prepare/server-selection/watch closure bodies are named helper targets. Imported operations have typed service adapters.",
    "L802:project_services": "Native paths and live project hook methods preserve per-project service configuration, workspace trust, approvals/recovery and skills/memory policy snapshots. Database/HTTP/agent engine creation is an external adapter receiving those paths and settings; available backend modules can be connected without replacing this orchestration.",
    "L2283:new": "Named V constructor initializes the shared edited-document set and a weak project context for the external history engine.",
    "L2981:git": "The test helper uses a native process and argv; it never sends test arguments through a shell.",
    "L1082:db_sources_watch": "The backend owns a weak project callback; native reconciliation emits the source notification after the dependency completes.",
    "L1100:light_watcher": "The native flat-watcher registration and factored callback retain document-sync and local-history ordering.",
    "L1925:content_root_watcher": "Registration owns a weak callback; the native content-root callback preserves index, PHP/TypeScript, documents, history and VCS routing.",
    "L2493:git_metadata_watch": "The metadata callback uses the selected file's VCS suppression predicate and native notification routing; the OS metadata watcher is an imported dependency.",
    "L2325:saved": "The observer checks trust synchronously and transfers an owned project handle/path to the native upload worker.",
    "L2339:delete_deployed": "The spawning wrapper transfers ownership to the native worker, which resolves the first removed path and reports only applicable failed transfers.",
    "L1790:navigation_roots": "Cache storage is owned per project, with the source's absent initial Option state. The selected Rust file never initializes its CACHE to Some; the V cache-enabled bit therefore also defaults false. TTL, capacity and insertion branches remain present without changing normal lookup freshness.",
    "L2692:status_write_is_suppressed_but_external_index_and_refs_refresh": "Real Git staging changes the index. The imported own-index-write detector is injected with the identity of an acknowledged IDE write; native suppression is exercised twice and rejects subsequent external edits/deletion.",
    "L2729:status_write_in_a_linked_worktree_is_suppressed": "Creates a real linked Git worktree, injects the imported index-write identity, and tests the selected native metadata predicate.",
    "L2769:rename_via_symlink_updates_the_open_document_once": "The actual native LSP apply-edit hook delegates to a document-engine fixture that canonicalizes aliases. Both paths read the single transformed file; the unported workspace document engine remains an explicit adapter.",
    "L2994:external_commits_refresh_vcs_wherever_the_git_dir_lives": "Creates real repositories/worktrees and commits, then delivers their metadata paths through the registered native weak watch callback. OS event detection belongs to the external metadata-watch adapter and is not claimed by this test.",
}

DEPENDENCIES = {
    "missing_workspace": ("ide_workspace::workspace::Workspace::load", "Workspace manifest parser", "Returns an explicit unavailable error; project opening stops before replacing the existing project."),
    "default_settings": ("ide_workspace::SettingsStore", "Settings-file parsing and effective layer resolution", "Returns the documented default settings snapshot until an adapter supplies settings; the full SDK JSON snapshot is retained."),
    "restricted_trust": ("ide_core::trust", "Persistent workspace trust store", "Projects remain restricted until an adapter establishes trust."),
    "missing_detect_roots": ("ide_workspace::roots::detect", "Build-file source-root detection", "No auto-detected roots are supplied; explicit roots and the selected root-scope logic still run."),
    "missing_gradle_roots": ("ide_build::gradle_source_roots", "Gradle sync source-set reader", "No reported roots until the adapter supplies its typed source sets."),
    "missing_gradle_external": ("ide_build::gradle_external_roots", "Gradle linked-build sync cache", "No Gradle external roots until the adapter supplies them."),
    "native_gradle_projects": ("ide_build::gradle::load_linked", "Full imported Gradle model", "Native adapter honors explicit linked directories and the current root's build files; additional static/synced Gradle model discovery requires the full adapter."),
    "missing_walk_skips": ("ide_index::walk_skips", "Index ignored-directory engine", "No extra ignored nested members are reported by default; external members and configured dependencies still participate."),
    "missing_discover_repos": ("ide_vcs::Repos::discover_roots", "Repository discovery engine and Unity/ignored-name skip policy", "Returns explicit unavailable; an adapter receives roots and complete effective settings."),
    "missing_discover_repo": ("ide_vcs::Repo::discover", "Single repository discovery", "Returns explicit unavailable; external logs never pretend to open successfully."),
    "no_own_index_write": ("ide_vcs::is_own_index_write", "Index-write identity tracking", "Suppresses no events until a tracking adapter is installed."),
    "missing_engine": ("Project imported engines", "Documents, index, history, syntax, database, notebook, deployment configuration, plugin and host services defined outside project.rs", "Typed requests name the exact operation and owned inputs. Required initialization fails explicitly; best-effort operations emit a dependency warning."),
    "missing_search_candidates": ("ide_search::files_with_word", "Word-search engine with language and unsaved-buffer filters", "Returns explicit unavailable; the adapter borrows the project and real cancellation token and receives the selected root, full query, language filter, limit and native exclusions."),
    "missing_bind_hooks": ("Imported project service hook setters", "Agent/plugin/project service integration", "Reports unavailable until an adapter accepts the owned weak hook context; selected hook logic remains native."),
    "missing_start_watch": ("ide_vfs::Watcher::start_with", "Native OS filesystem watcher", "Fails explicitly; an installed backend owns a typed weak callback and returns a handle released on scope changes or final project drop."),
    "missing_metadata_watch": ("ide_vcs::MetadataWatch::new", "External Git-directory watcher", "Reports unavailable; native event routing is implemented separately."),
    "missing_db_watch": ("ide_db::DbManager::watch_sources", "Database source watcher", "Reports unavailable; the native weak callback performs reconciliation and notification."),
    "missing_server_step": ("Unported language server configuration siblings", "JSON schema/style/Java runtime/profile/storage/workspace-specific imported operations", "Returns an explicit unavailable error for the exact ServerStep. Implemented SDK operations use the real sdkapply module by default."),
    "missing_prepare_java": ("crate::java_runtime::prepare", "Managed Java runtime preparation", "Reports unavailable; receives the actual borrowed cancellation token and resolved context."),
    "missing_java_bundles": ("ide_sdk::java bundle helpers", "Managed Java extension bundle registry", "Supplies no optional bundles until an adapter is installed."),
    "missing_jdtls_min_java": ("ide_sdk::java::jdtls_min_java", "JDTLS installation minimum-Java inspection", "Fails explicitly; the native hook records launch_error."),
    "missing_java_jdks": ("ide_sdk::java::jdtls_jdks", "Installed-JDK scan", "Supplies no installed JDKs until an adapter is installed; explicit SDK selection still executes natively."),
    "missing_lombok": ("ide_sdk::lombok::lombok_agent", "Lombok agent resolver", "Reports an unavailable warning and no agent; native hook ordering and problem reporting are preserved."),
    "missing_deployment": ("ide_remote::RemoteService", "Saved-file upload and removed-file deployment", "Reports unavailable; failures use the native selected-file notification logic."),
    "missing_secret_get": ("crate::agent_secrets::AgentSecrets::get", "Native secure secret storage", "Returns absent until storage is supplied."),
    "missing_secret_set": ("crate::agent_secrets::AgentSecrets::set", "Native secure secret storage", "Fails explicitly; it never claims persistence without a store."),
    "missing_secret_delete": ("crate::agent_secrets::AgentSecrets::delete", "Native secure secret storage", "No store exists by default; a configured adapter supplies deletion."),
    "missing_secret_keys": ("crate::agent_secrets::AgentSecrets::keys", "Native secure secret storage", "Returns an empty key list without a configured store."),
    "missing_trusted_attachments": ("crate::mcp::trusted_attachments", "Workspace trust-filtered attachments", "No extra trusted roots are exposed without an adapter."),
    "missing_plugin_skill_dirs": ("plugins::PluginHost::skill_dirs", "Per-workspace plugin skill discovery", "No plugin skill directories are exposed without an adapter."),
}

def generate() -> dict:
    manifest = json.loads((ROOT / "rust_ports.json").read_text())
    port = next(p for p in manifest["ports"] if p["module"] == "projecthost")
    symbols: dict[str, list[dict]] = {}
    for path in sorted((ROOT / "projecthost").glob("*.v")):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol["symbol"], []).append({"file": path.relative_to(ROOT).as_posix(), "symbol": symbol["symbol"]})

    def target(name: str) -> dict:
        matches = symbols.get(name, [])
        if len(matches) != 1:
            raise ValueError(f"expected one native {name!r}, found {len(matches)}")
        return matches[0]

    functions = []
    for source in port["functions"]:
        key = source["id"]
        owner = [scope["name"] for scope in source["scope"] if scope["kind"] == "impl"]
        default = ("test_" + source["name"]) if source["is_test"] else ((owner[-1] + ".") if owner else "") + source["name"]
        names = OVERRIDES.get(key, [default])
        entry = {"rust_id": key, "status": "translated", "targets": [target(name) for name in names]}
        if key in NOTES:
            entry["notes"] = NOTES[key]
        functions.append(entry)

    replacements = {"HISTORY_BATCH_LIMIT": "history_batch_limit", "CACHE": "ProjectState", "TTL": "navigation_ttl", "CAP": "navigation_capacity"}
    declarations = []
    for source in port["declarations"]:
        if source["kind"] == "mod":
            continue
        name = replacements.get(source["name"], source["name"])
        entry = {"rust_id": source["id"], "status": "translated", "targets": [target(name)]}
        if source["name"] == "Project":
            entry["targets"].append(target("ProjectCell"))
            entry["targets"].append(target("ProjectState"))
        if source["name"] == "CACHE":
            entry["notes"] = "Owned per-project navigation_cache plus navigation_cache_enabled preserves the source's initially absent Option state and avoids a process-global mutable owner."
        declarations.append(entry)
    dependencies = [{"rust_symbol": data[0], "reason": data[1], "behavior": data[2], "targets": [target(name)]} for name, data in DEPENDENCIES.items()]
    return {"schema": 1, "source": port["source"], "upstream_commit": UPSTREAM_COMMIT,
            "module": "projecthost", "comment_ledger": "projecthost/source_comments.v",
            "functions": functions, "declarations": declarations, "external_placeholders": dependencies}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    path = ROOT / "projecthost" / "translation.json"
    text = json.dumps(generate(), indent=2, ensure_ascii=False) + "\n"
    if args.check:
        if not path.is_file() or path.read_text() != text:
            print("projecthost/translation.json is stale", file=sys.stderr)
            return 1
    else:
        path.write_text(text)
    print("projecthost translation inventory is current")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
