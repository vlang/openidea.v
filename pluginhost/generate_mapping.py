#!/usr/bin/env python3
"""Map the selected plugin-host source to independently scanned native V symbols.

Names follow the source unless an explicit override below explains a changed
ownership boundary or a factored closure. This inventory does not establish
behavioral equivalence; native regression tests and source review do that work.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from audit_rust_ports import UPSTREAM_COMMIT, v_symbols  # noqa: E402

OVERRIDES = {
    "L169:new": ("new_meta",),
    "L278:drop": ("BatchTicket.drop",),
    "L344:all": ("consent_all",),
    "L468:new": ("new_host_with_sink",),
    "L2180:wants": ("wants",),
    "L2511:deliver": ("PluginHost.deliver", "execute_event_delivery"),
    "L3108:ensure_active": ("PluginHost.ensure_active", "PluginHost.activate_locked"),
    "L3648:drop": ("HostCell.drop",),
    "L3739:go": ("glob_go",),
    "L3865:host_panics_stop_actor_and_reply_on_every_call_path": (
        "test_host_panics_stop_actor_and_reply_on_every_call_path",
    ),
    "L3929:globs": ("test_globs",),
    "L3939:event_dispatch_does_not_deadlock_with_concurrent_activation": (
        "test_event_dispatch_does_not_deadlock_with_concurrent_activation",
    ),
}

NOTES = {
    "L169:new": "V constructor uses the native Meta field defaults, with the source's disabled initial status.",
    "L278:drop": "The owned BatchTicket releases pending/running mailbox state and its Arc batch handle on every completion or discarded job.",
    "L344:all": "Native constructor preserves wildcard optional consent and signer-change approval.",
    "L468:new": "Native constructor owns the directory, service adapters, serialized state, Shared API state, and lifecycle gate; missing imported recovery is emitted as an explicit dependency warning.",
    "L2511:deliver": "The posted Rust closure is factored into execute_event_delivery. Queue/coalescing, generation checks, filtering, running-state publication, runtime call, and BatchTicket release occur at actor dequeue.",
    "L3108:ensure_active": "The activation gate and race retry remain in ensure_active; runtime instantiation and state publication are factored into activate_locked.",
    "L3648:drop": "HostCell owns the final-Arc destructor. Dropping a PluginHost clone only releases its handle; final owner shutdown stops actors and finishes native process cleanup.",
    "L3739:go": "The nested byte-wise glob recursion is a module-private V helper; glob_match delegates to it.",
    "L3865:host_panics_stop_actor_and_reply_on_every_call_path": "Native actor regression exercises typed trap replies. The imported Wasm/host runtime adapter must convert traps to ActorReply.trap; a V process panic itself is not catchable.",
    "L3929:globs": "Translated source glob cases execute against the production matcher.",
    "L3939:event_dispatch_does_not_deadlock_with_concurrent_activation": "The translated native concurrency regression exercises actual host event dispatch and activation with the seven source workspace methods supplied by TestWorkspace.",
}

# These targets implement dependencies defined outside the selected source.
# They must never also be counted as implementations of a selected-file body.
DEPENDENCIES = (
    ("missing_manifest", "ide_extension::Manifest::load", "Manifest/TOML reader", "Returns an explicit unavailable error."),
    ("missing_prepare", "ide_extension::ExtensionRegistry::prepare", "Extension preparation engine", "Returns an explicit unavailable error."),
    ("missing_commit", "ide_extension::ExtensionRegistry::commit", "External extension registry commit", "Returns an explicit unavailable error."),
    ("missing_compile", "ide_plugin::PluginEngine::compile_cached", "Wasm component compiler", "Returns an explicit unavailable error."),
    ("missing_precompile", "ide_plugin::PluginEngine::precompile", "Wasm component precompiler", "Returns an explicit unavailable error."),
    ("missing_activate", "ide_plugin::Runtime::instantiate", "Wasm runtime and host ABI", "Returns an explicit unavailable error; activation receives the actual owned pluginapi.PluginApi."),
    ("missing_runtime_call", "ide_plugin::Runtime exports", "Wasm export dispatcher", "Returns an explicit guest failure; configured adapters provide typed success, failure, cancellation, and trap replies."),
    ("missing_signature", "plugins::market signature verification", "Marketplace trust and signature engine", "Returns a signature problem; it never grants trust."),
    ("missing_package_hash", "ide_extension::ledger::package_hash", "Package content fingerprinting", "Returns an explicit unavailable error."),
    ("missing_install_version", "plugins::install::install_version", "Versioned package copying", "Returns an explicit unavailable error."),
    ("missing_activate_version", "plugins::install::activate_version", "Atomic package-version selection", "Returns an explicit unavailable error."),
    ("missing_copy_signature", "plugins::market::copy_signature", "Signature sidecar installation", "Returns an explicit unavailable error."),
    ("missing_prune_versions", "plugins::install::prune", "Obsolete package-version pruning", "Returns an explicit unavailable error."),
    ("missing_recover", "plugins::install::recover", "External install-journal recovery", "Returns an explicit unavailable error, surfaced by the native host constructor."),
    ("missing_database_cleanup", "plugins::database::remove_database_sources", "Database extension cleanup", "Returns an explicit unavailable error."),
    ("missing_relations", "plugins::dependencies", "Cross-plugin dependency analysis", "Returns an explicit unavailable error."),
    ("missing_cleanup", "plugin subsystem cleanup", "Imported language/debug/navigation/provider cleanup engines", "Returns an explicit unavailable error naming the subsystem hook."),
    ("missing_notify_skills", "workspace skill notifications", "Workspace/skills integration", "Returns an explicit unavailable error."),
    ("missing_commit_draft", "plugins::api::commit_draft", "Commit draft host integration", "Returns an explicit unavailable error."),
    ("missing_run_configurations", "plugins::run_detectors", "Run-configuration detection", "Returns an explicit unavailable error."),
    ("missing_migrate_ledger", "ide_extension::ledger::Ledger::migrate", "Legacy ledger migration engine", "Returns an explicit unavailable error; migration remains pending for a later retry."),
    ("dependency_dispose", "ide_extension::ExtensionRegistry::dispose", "External extension registration lifecycle", "No resources exist by default; a configured registry supplies its matching disposal callback."),
    ("dependency_prune_index", "ide_extension::ContributionIndex::prune", "External prepared-contribution cache", "No external cache exists by default; configured adapters supply pruning."),
    ("dependency_runtime_stop", "ide_plugin::Runtime stop/join", "Runtime interruption and release", "No runtime exists by default; a configured runtime must supply its matching stop/join callback."),
    ("dependency_event_filter", "plugins::event_paths::filter", "Compiled subscription path-glob matcher", "Clones unfiltered events only when no matching path subscription exists; otherwise returns a missing-matcher error."),
    ("dependency_relative_events", "plugins::event_paths::relative_events", "Project-relative event conversion", "Passes owned events through until a project-relative conversion adapter is supplied."),
    ("dependency_changed_settings", "plugins::settings::take_changed", "Imported settings-change tracker", "Returns no changes when no tracker is installed."),
    ("dependency_take_watches", "plugins::fs_watches::take_changes", "Native filesystem-watch backend", "Returns no watched changes when no watch backend is installed."),
    ("manifest_docs", "plugins::docs::PluginDocs::read", "Localized external documentation loader", "Provides manifest description/change notes; external files and locale variants require a supplied adapter."),
    ("manifest_icon", "ide_extension::package::PluginIcon::read", "External icon asset loader", "Provides the manifest icon reference; external asset validation/loading requires a supplied adapter."),
)


def generate() -> dict:
    manifest = json.loads((ROOT / "rust_ports.json").read_text())
    port = next(p for p in manifest["ports"] if p["module"] == "pluginhost")
    symbols: dict[str, list[dict]] = {}
    for file in sorted((ROOT / "pluginhost").glob("*.v")):
        for definition in v_symbols(file.read_text()):
            symbols.setdefault(definition["symbol"], []).append({
                **definition, "file": file.relative_to(ROOT).as_posix(),
            })

    def target(symbol: str) -> dict:
        matches = symbols.get(symbol, [])
        if len(matches) != 1:
            raise ValueError(f"Expected one native definition for {symbol!r}, found {len(matches)}")
        return {"file": matches[0]["file"], "symbol": symbol}

    functions = []
    for source in port["functions"]:
        key = source["id"]
        if key in OVERRIDES:
            names = OVERRIDES[key]
        else:
            enclosing = [s["name"] for s in source["scope"] if s["kind"] == "impl"]
            preferred = f"{enclosing[-1]}.{source['name']}" if enclosing else source["name"]
            if preferred not in symbols:
                matches = [name for name, definitions in symbols.items()
                           if any(d["kind"] == "function" and d["name"] == source["name"]
                                  for d in definitions)]
                if len(matches) != 1:
                    raise ValueError(f"Explicit mapping required for {key}: {matches}")
                preferred = matches[0]
            names = (preferred,)
        functions.append({
            "rust_id": key,
            "targets": [target(name) for name in names],
            "status": "translated",
            "notes": NOTES.get(key, "Native ownership-checked control flow; imported engines are separate service boundaries."),
        })

    declarations = []
    for source in port["declarations"]:
        if source["kind"] == "mod":
            continue
        name = source["name"].lower() if source["kind"] == "const" else source["name"]
        names = (name,)
        note = "Native V declaration; owned fields and explicit clone operations retain data at API boundaries."
        if name == "PluginHost":
            names = ("PluginHost", "HostCell", "HostState")
            note = "An Arc handle, its final-owner cell, and serialized mutable state split the Rust owner without translating UI widgets. Imported engines are Services adapters."
        elif name == "LoadedPlugin":
            names = ("LoadedPlugin", "PluginCell", "PluginState")
            note = "An explicit Arc handle owns immutable package data, serialized metadata/runtime state, activation gate, and batch state."
        elif name in {"QueueKey", "FilesQueueKey"}:
            note = "Named native key record replaces the Rust tuple; optional fields retain their presence discriminants."
        elif name == "SyntaxFn":
            note = "Typed CallKind alias and native dispatch replace the borrowed-runtime Rust function pointer."
        declarations.append({"rust_id": source["id"], "targets": [target(n) for n in names],
                             "status": "translated", "notes": note})

    return {
        "source": port["source"],
        "upstream_commit": UPSTREAM_COMMIT,
        "source_counts": port["summary"],
        "ownership": "Mandatory v -ownership; native Arc/Weak owners, serialized owned state, owned actor messages, explicit clones, and lifetime-bound borrowed accessors.",
        "functions": functions,
        "declarations": declarations,
        "comment_ledger": "pluginhost/source_comments.v",
        "external_placeholders": [
            {"rust_symbol": rust, "reason": f"{reason} is defined outside the selected source file.",
             "behavior": behavior, "targets": [target(symbol)]}
            for symbol, rust, reason, behavior in DEPENDENCIES
        ],
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    output = ROOT / "pluginhost" / "translation.json"
    text = json.dumps(generate(), ensure_ascii=False, indent=2) + "\n"
    if args.check:
        if output.read_text() != text:
            raise SystemExit("pluginhost/translation.json differs from the source/symbol mapping")
        print("Plugin-host mapping matches all independently scanned definitions.")
    else:
        output.write_text(text)
