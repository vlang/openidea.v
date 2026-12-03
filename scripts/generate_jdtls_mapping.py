#!/usr/bin/env python3
"""Regenerate rank-27 provenance, exact comment ledger and reviewed symbol map."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = "crates/ide-lsp/src/jdtls.rs"
SNAPSHOT = ROOT / "reference/ide_lsp_jdtls.rs"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if the mapping or comment ledger is stale; do not write files")
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    inventory = audit.rust_inventory(data.decode("utf-8"))
    if len(data) != 91685 or data.count(b"\n") != 1941:
        raise SystemExit("rank-27 snapshot no longer matches top100.txt")
    port = {"module": "jdtls", "source": SOURCE, **inventory}
    ledger = audit.comment_ledger(port)
    definitions: dict[str, str] = {}
    for path in sorted((ROOT / "jdtls").glob("*.v")):
        for symbol in audit.v_symbols(path.read_text()):
            definitions[symbol["symbol"]] = str(path.relative_to(ROOT))

    def target(symbol: str) -> list[dict]:
        if symbol not in definitions:
            raise SystemExit(f"native symbol is absent: {symbol}")
        return [{"file": definitions[symbol], "symbol": symbol}]

    aliases = {
        "from_code": "java_build_status_from_code", "drop": "JavaExternalBuild.drop",
        "new": "new_launch_scope", "includes": "LaunchScope.includes",
    }
    methods = {
        "java_configure_compiler", "prewarm_java_configuration", "java_import_ready",
        "java_projects_updated", "sync_maven_generated_sources", "sync_generated_sources",
        "jdtls", "jdtls_request", "jdtls_command", "jdtls_command_cancellable",
        "jdtls_project_command", "unconfigured_module", "running_java_projects",
        "java_update_project_configs", "java_refresh_archives", "java_external_build",
        "java_build", "java_classpath", "java_vm_location", "java_launch",
        "java_compile_errors", "archive_class", "java_class_file", "java_debug_server",
        "java_debug_server_module", "report_gradle_sync_failure", "report_import_failure",
    }
    workers = {
        "prewarm_java_configuration": "prewarm_worker", "java_import_ready": "import_ready_worker",
        "java_projects_updated": "projects_updated_worker", "report_gradle_sync_failure": "gradle_failure_worker",
        "report_import_failure": "import_failure_worker",
    }
    functions = []
    for item in inventory["functions"]:
        name = item["name"]
        if item["is_test"]:
            symbol = name if name in {"java_config", "error_at"} else "test_" + name
        elif name in aliases:
            symbol = aliases[name]
        elif name in methods:
            symbol = "Manager." + name
        else:
            symbol = name
        entry = {"rust_id": item["id"], "targets": target(symbol), "status": "translated"}
        if name in workers:
            entry["targets"] += target(workers[name])
            entry["notes"] = "The native entry point transfers an owned strong/weak manager handle to its worker; the worker retains the original asynchronous ordering and generation checks."
        if name == "java_launch":
            entry["targets"] += target("Manager.launch_context") + target("Manager.refresh_launch_classpath")
            entry["notes"] = "Typed helpers preserve the build-lock lifetime, cancellation/build-problem precedence, fallback classpath and one-time missing-output rebuild."
        if name == "jdtls_request":
            entry["notes"] = "The native request resolves/starts the server and propagates its result. The typed Host transport contract requires cancellation and the supplied deadline; it owns the imported JSON-RPC timer/error conversion."
        if name == "java_config":
            entry["notes"] = "Test helper constructs the exact Java initialization-options defaults from the pinned languages/java.toml, avoiding an unrelated language-definition TOML adapter."
        functions.append(entry)

    const_aliases = {
        "SERVER": "server_name", "GENERATED_SOURCES": "generated_sources", "READY_TIMEOUT": "ready_timeout",
        "BUILD_TIMEOUT": "build_timeout", "COMMAND_TIMEOUT": "command_timeout", "IMPORT_WAIT": "import_wait",
        "MAX_LAUNCH_ERRORS": "max_launch_errors", "ERRORS_WAIT": "errors_wait", "ACCESS_OPTIONS": "access_options",
        "LEVEL_OPTIONS": "level_options", "GRADLE_TOOLING_FAILURES": "gradle_tooling_failures",
        "BUILD_FILES": "build_files", "WARMUP": "warmup_command", "UPDATE": "update_command",
        "BUILD_PLAN_FIX": "build_plan_fix", "GRADLE_JDK_MESSAGE_WAIT": "gradle_jdk_message_wait",
    }
    inlined = {"UNRESOLVED": ("unresolved_build_plugin", "The exact marker remains a function-local immutable string."),
               "MAX": ("gradle_sync_failure", "The 500-character limit is applied to Unicode runes before adding the ellipsis.")}
    declarations = []
    for item in inventory["declarations"]:
        if item["kind"] == "mod":
            continue
        name = item["name"]
        if name in inlined:
            symbol, notes = inlined[name]
            declarations.append({"rust_id": item["id"], "status": "inlined", "targets": target(symbol), "notes": notes})
        else:
            declarations.append({"rust_id": item["id"], "status": "translated", "targets": target(const_aliases.get(name, name))})

    dependencies = [
        ("crate::LspManager / server::{Server, Running} / ide_jsonrpc::Peer", "The existing manager's private live registry, RPC peer, diagnostics, shared build/reconfiguration locks and event sink are imported dependencies.", "Host supplies typed, generation-aware server snapshots and bounded cancellable transport operations. MissingHost fails required operations with unavailable errors; server() supplies effective settings including autobuild suspension.", "Host"),
        ("generated::scan", "The generated-source scanner is a separate, unselected Rust sibling module.", "Host.generated_scan returns typed Maven/output-root data; failures skip this best-effort extension request.", "Host.generated_scan"),
        ("crate::virtual_doc::pick_class", "Archive-handle selection belongs to an unselected sibling; JDT handles must come from its live model.", "Host.pick_class receives actual workspace-symbol URIs and exact archive/package/outer-class constraints; missing or absent resolution fails instead of inventing a URI.", "Host.pick_class"),
        ("reserved_names::import_failure_hint", "Windows reserved-device-name detection is a separate unselected sibling module.", "Host.import_failure_hint returns an optional owned message; this module performs deduplication and asynchronous event dispatch.", "Host.import_failure_hint"),
    ]
    mapping = {
        "source": SOURCE, "upstream_commit": audit.UPSTREAM_COMMIT,
        "source_sha256": audit.digest(data), "source_counts": inventory["summary"],
        "ownership": "Requires v -ownership. Native managers retain explicit Arc/Weak host owners, cancellation tokens share an Atomic, channel state serializes absent-output/debug/message maps, and JavaExternalBuild releases suspension and the shared host build lock on every completed/failing preparation path. Owned results clone borrowed JSON/path inputs.",
        "functions": functions, "declarations": declarations,
        "external_placeholders": [{"rust_symbol": symbol, "reason": reason, "behavior": behavior, "targets": target(native)} for symbol, reason, behavior, native in dependencies],
        "comment_ledger": "jdtls/source_comments.v",
    }
    outputs = {
        ROOT / "jdtls/source_comments.v": ledger,
        ROOT / "jdtls/translation.json": json.dumps(mapping, ensure_ascii=False, indent=2) + "\n",
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, expected in outputs.items()
                 if not path.is_file() or path.read_text(encoding="utf-8") != expected]
        if stale:
            raise SystemExit("stale JDTLS generated files: " + ", ".join(stale))
    else:
        for path, content in outputs.items():
            path.write_text(content, encoding="utf-8")
    mode = "current" if args.check else "generated"
    print(f"jdtls {mode}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")


if __name__ == "__main__":
    main()
