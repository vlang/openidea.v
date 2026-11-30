#!/usr/bin/env python3
"""Refresh the rank-five source ledger and exact Rust-to-V definition inventory."""
from pathlib import Path
import importlib.util
import json
import sys

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("rust_port_audit", ROOT / "scripts/audit_rust_ports.py")
audit = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = audit
spec.loader.exec_module(audit)
manifest = json.loads((ROOT / "rust_ports.json").read_text())
port = next(item for item in manifest["ports"] if item["module"] == "maven")
symbols = {}
for file in sorted((ROOT / "maven").glob("*.v")):
    for symbol in audit.v_symbols(file.read_text()):
        symbols.setdefault(symbol["symbol"], []).append({"file": file.relative_to(ROOT).as_posix(), "symbol": symbol["symbol"]})
def target(name):
    candidates = symbols.get(name, [])
    if len(candidates) != 1:
        raise ValueError(f"Expected one target for {name}: {candidates}")
    return candidates[0]

special = {
    "merge_by": (["merge_properties", "merge_deps", "merge_profiles"], "The generic ordered overwrite merge is specialized for the three source element types; each preserves insertion position and replaces matching keys."),
    "Resolver::new": (["new_resolver"], "V construction is a named module function with the same owned repository and cloned profile inputs."),
    "Resolver::new_with_jdk": (["new_resolver_with_jdk"], "Native constructor retains the optional runtime JDK and owns the memo tables."),
    "project_inputs::roots": (["input_roots"], "The nested recursive helper becomes a module-private function with explicit borrowed inputs."),
    "descriptor_goals": (["descriptor_goals", "Cache.descriptor_goals"], "The convenience entry delegates to the same jar-keyed cache algorithm. Persistent callers retain a Cache; failed reads remain uncached."),
    "plugin": (["plugin", "Cache.plugin"], "The native Cache receiver shares descriptor results during a model load; the convenience API creates an independent owner."),
    "parse_effective_pom": (["parse_effective_pom", "parse_effective_pom_projects"], "The public entry directly calls the shared native parser and clones its result once. The explicit return boundary preserves ownership with the pinned compiler's loop-built-array inference limitation and avoids a second clone through the repository-aware public entry."),
    "parse_effective_pom_in": (["parse_effective_pom_in", "parse_effective_pom_projects"], "The public entry establishes an owned result with one deep clone; the private shared helper contains the complete effective-POM parsing, repository lookup, plugin and dependency logic. Both public entries retain ownership checking."),
    "reactor": (["reactor", "Cache.reactor"], "Rust's process-global memo becomes explicitly owned reusable Cache state with the same profile/root/unlinked key and timestamp/size validation."),
    "UnlinkedProjects::load": (["unlinked_load"], "V construction uses a module function; empty exclusions avoid loading the model."),
    "UnlinkedProjects::from_model": (["unlinked_from_model"], "V construction uses a module function; the same recursive closure of excluded POMs is retained."),
    "tests::canon": (["fixture_canon"], "Portable canonical-path fixture helper."),
    "tests::write_plugin_jar": (["write_plugin_jar"], "Native szip writer produces the same plugin descriptor fixture without a JVM or subprocess."),
    "tests::write": (["fixture_write"], "Native file fixture helper creates parent directories before writing."),
    "tests::at": (["click_at"], "The test helper locates a byte substring and converts its start to a UTF-16 position."),
    "tests::write_parent_child": (["write_parent_child"], "Parent/child files retain the default relative-parent layout."),
}
functions = []
for item in port["functions"]:
    qualified = item["qualified_name"]
    note = ""
    if qualified in special:
        names, note = special[qualified]
    elif item["is_test"]:
        names = ["test_" + item["name"]]
        note = "Native V regression translates this embedded Rust scenario using equivalent owned fixture data and assertions."
    else:
        names = [qualified.replace("::", ".")]
    record = {"rust_id": item["id"], "targets": [target(name) for name in names], "status": "translated"}
    if note:
        record["notes"] = note
    functions.append(record)

decl_special = {
    "LOCAL_REPO_TRACKING_ARG": ("local_repo_tracking_arg", ""),
    "LIFECYCLE": ("lifecycle", ""),
    "MAX_PARENT_DEPTH": ("max_parent_depth", ""),
    "MAX_PROJECTS": ("max_projects", ""),
    "DESCRIPTOR": ("Cache", "The jar descriptor map is owned by Cache and exclusively borrowed; no global mutable state or ownership bypass is introduced."),
    "reactor::Memo": ("ReactorMemo", "A native record retains the composite cache key and reactor value; Cache owns the records."),
    "reactor::MEMO": ("Cache", "The reactor memo is reusable explicitly owned state. Cache.reactor validates every observed POM timestamp and size."),
    "tests::PARENT": ("parent_fixture", "The exact source XML constant is embedded from fixtures/parent.xml."),
    "tests::CHILD_HEADER": ("child_header", "The exact source XML constant is embedded from fixtures/child_header.xml."),
    "tests::PARENT_HEADER": ("parent_header", "The exact source XML constant is embedded from fixtures/parent_header.xml."),
    "tests::verbose_annotations::Case": ("VerboseCase", "The source tuple case becomes a typed V record with the same five fields."),
}
declarations = []
for item in port["declarations"]:
    if item["kind"] == "mod":
        continue
    name, note = decl_special.get(item["qualified_name"], (item["name"], ""))
    record = {"rust_id": item["id"], "targets": [target(name)], "status": "translated"}
    if note:
        record["notes"] = note
    declarations.append(record)

mapping = {
    "source": port["source"],
    "upstream_commit": manifest["commit"],
    "source_sha256": port["sha256"],
    "source_counts": port["summary"],
    "ownership": "Requires v -ownership. Owned recursive DTOs and caches, borrowing accessors for Option<String>, explicit IClone copies, native archive cleanup, and an exclusively borrowed reusable cache replace Rust ownership and synchronized global cache access.",
    "functions": functions,
    "declarations": declarations,
    "external_placeholders": [],
    "native_dependency_adapters": {
        "ide_build::xml": "Byte-offset-preserving forgiving XML reader; iconv handles BOMs and declared encodings. Undeclared invalid UTF-8 uses Windows-1252 instead of external chardetng autodetection.",
        "ide_core::project_roots::discover": "Native bounded filesystem adapter retains source exclusion/depth/no-symlink rules.",
        "ide_core::settings::MavenSettings": "Typed subset for user settings, active profiles, linked and unlinked POMs.",
        "ide_build::gradle::normalize": "Native lexical path normalization.",
        "zip::ZipArchive": "V compress.szip with deterministic close_entry/close cleanup.",
        "dunce::canonicalize": "Native os.real_path for existing paths with the original fallback spelling for missing paths."
    },
    "comment_ledger": "maven/source_comments.v",
}
(ROOT / "maven/translation.json").write_text(json.dumps(mapping, ensure_ascii=False, indent=2)+"\n")
(ROOT / "maven/source_comments.v").write_text(audit.comment_ledger(port))
print(f"Maven: mapped {len(functions)} functions, {len(declarations)} declarations, {port['summary']['comments']} comments.")
