#!/usr/bin/env python3
"""Regenerate the reviewed rank-28 source map and exact comment ledger."""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import audit_rust_ports as audit

ROOT = Path(__file__).resolve().parent.parent
SOURCE = "crates/ide-build/src/compile/mod.rs"
SNAPSHOT = ROOT / "reference/ide_build_compile_mod.rs"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = SNAPSHOT.read_bytes()
    if len(data) != 91422 or data.count(b"\n") != 2165:
        raise SystemExit("rank-28 snapshot no longer matches top100.txt")
    inventory = audit.rust_inventory(data.decode("utf-8"))
    definitions = {}
    for path in sorted((ROOT / "javacompile").glob("*.v")):
        for definition in audit.v_symbols(path.read_text()):
            definitions[definition["symbol"]] = str(path.relative_to(ROOT))

    def target(symbol):
        if symbol not in definitions:
            raise SystemExit(f"native symbol is absent: {symbol}")
        return {"file": definitions[symbol], "symbol": symbol}

    aliases = {
        "L88:new": "new_step", "L100:action": "action_step", "L106:cmake": "cmake_step",
        "L111:display": "BuildStep.display", "L566:new": "new_path_map",
        "L571:resolve": "PathMap.resolve", "L612:line": "Lines.line",
        "L832:new": "new_xcodebuild_messages", "L844:feed": "XcodebuildMessages.feed",
        "L859:finish": "XcodebuildMessages.finish", "L864:resolve": "XcodebuildMessages.resolve",
        "L914:walk": "walk_non_java", "L1814:push": "Events.push", "L1818:kinds": "Events.kinds",
    }
    helpers = {"write", "reactor_model"}
    functions = []
    for item in inventory["functions"]:
        symbol = aliases.get(item["id"], item["name"])
        if item["is_test"] and item["id"] not in aliases and item["name"] not in helpers:
            symbol = "test_" + symbol
        entry = {"rust_id": item["id"], "status": "translated", "targets": [target(symbol)]}
        if item["name"] == "plan":
            entry["targets"].append(target("plan_with"))
            entry["targets"].append(target("path_file_name"))
            entry["notes"] = "The ordinary entry point uses the explicit missing incremental-narrowing adapter; plan_with accepts the imported module-cache engine. Detection, precedence, scopes and all system planning decisions remain native."
        if item["name"] == "maven_steps":
            entry["targets"].append(target("MavenRecipe.step"))
            entry["notes"] = "MavenRecipe represents the source-local step closure, including command options, JaCoCo flags, environment and goals; the imported narrowing engine receives that exact recipe."
        if item["name"] == "go_steps":
            entry["targets"] += [target("read_work_modules"), target("canonical_path"), target("simplify_windows_canonical")]
        if item["name"] == "progress_of":
            entry["targets"].append(target("word_progress"))
        if item["name"] in {"normalize", "subdir"}:
            entry["targets"] += [target("components"), target("path_components")]
            entry["notes"] = "The shared native component parser preserves platform roots/prefixes and a leading relative dot. normalize enables the source's resolvable-parent removal, while subdir retains parent components after joining."
        if item["name"] in {"reactor_projects", "maven_reactor_dir", "reactor_projects_of", "maven_reactor", "maven_launch_projects"}:
            entry["notes"] = "Stable borrowed-model indices represent the source's borrowed project references; callers retain the model throughout traversal and materialize owned output paths."
        if item["name"] == "run":
            entry["targets"] += [target("emit_raws"), target("emit_error")]
            entry["notes"] = "The typed process stream replaces the imported callback pump; native source-local sequencing preserves parser finish/error precedence, event order, shared deduplication, fallback errors and cancellation."
        if item["is_test"] and "xcodebuild" in item["name"]:
            entry["notes"] = "A deterministic fixture supplies the unselected output parser; the selected Xcode message lifecycle, deduplication, terminal-result and symlink mapping are exercised against real temporary files."
        functions.append(entry)

    extras = {
        "BuildKind": ["build_kind_json", "decode_build_kind"],
        "BuildSystem": ["build_system_json", "decode_build_system"],
        "BuildMessage": ["message_json", "decode_message"],
        "BuildEvent": ["event_json", "decode_event"],
        "BuildResult": ["result_json", "decode_result"],
    }
    declarations = []
    for item in inventory["declarations"]:
        if item["kind"] == "mod":
            continue
        name = "diagnostics_source" if item["name"] == "DIAGNOSTICS_SOURCE" else item["name"]
        declarations.append({"rust_id": item["id"], "status": "translated", "targets": [target(name)] + [target(s) for s in extras.get(name, [])]})
    dependencies = [
        ("compile::parse::OutputParser", "The compiler-output dialect parsers are in the unselected compile/parse.rs sibling.", "ParserFactory creates a stateful native parser exposing exact optional console output, raw messages and finish semantics. MissingParser reports unavailable before a command starts; fixtures are explicitly test-only.", ["ParserFactory", "OutputParser", "MissingParser.new_parser"]),
        ("compile::modules::narrowed_maven_steps", "Module-scoped incremental cache/fingerprint planning is implemented in the unselected modules.rs sibling.", "MavenNarrowing receives the source-native MavenRecipe and cancellation token; present-empty steps differ from no narrowing. MissingMavenNarrowing fails explicitly when cache-aware incremental planning is requested.", ["MavenNarrowing", "MissingMavenNarrowing.narrowed_maven_steps"]),
        ("compile::structure::Action", "Project-structure file/archive actions are defined by the unselected structure.rs sibling.", "Action supplies display and cancellable run operations through an explicitly owned Arc context. The selected BuildStep and run implementations own title snapshots and retain exact action failure/event behavior.", ["Action", "ActionCell"]),
        ("crate::process::run_bounded", "The upstream process pump is a separate source file; ProcessFactory is its typed streaming boundary.", "NativeProcessFactory executes real argv with childprocess environments and process groups, bounded lines/capture and cancellation. A platform provider may replace it; no source-local build decisions are delegated.", ["ProcessFactory", "BuildProcess", "NativeProcessFactory.start"]),
    ]
    mapping = {
        "source": SOURCE, "upstream_commit": audit.UPSTREAM_COMMIT,
        "source_sha256": audit.digest(data), "source_counts": inventory["summary"],
        "ownership": "Requires v -ownership. Plans, events and diagnostics own their snapshots; inputs are borrowed. Action payloads retain explicit Arc owners, process instances own and close child/pipe resources, and cancellation shares the existing javacbuild Atomic token. Source-model indices borrow a live Maven model instead of escaping references from option extraction.",
        "functions": functions, "declarations": declarations,
        "external_placeholders": [{"rust_symbol": symbol, "reason": reason, "behavior": behavior, "targets": [target(s) for s in targets]} for symbol, reason, behavior, targets in dependencies],
        "comment_ledger": "javacompile/source_comments.v",
    }
    outputs = {
        ROOT / "javacompile/source_comments.v": audit.comment_ledger({"module": "javacompile", "source": SOURCE, **inventory}),
        ROOT / "javacompile/translation.json": json.dumps(mapping, ensure_ascii=False, indent=2) + "\n",
    }
    if args.check:
        stale = [str(path.relative_to(ROOT)) for path, expected in outputs.items() if not path.is_file() or path.read_text() != expected]
        if stale:
            raise SystemExit("stale javacompile mapping: " + ", ".join(stale))
    else:
        for path, content in outputs.items():
            path.write_text(content)
    print(f"javacompile {'current' if args.check else 'generated'}: {len(functions)} functions, {len(declarations)} declarations, {len(inventory['comments'])} comments")


if __name__ == "__main__":
    main()
