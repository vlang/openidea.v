#!/usr/bin/env python3
"""Build and exercise the actual Rust-to-V modules with ownership enabled.

Builds are sequential to keep whole-module C compilation within modest memory.
Negative fixtures only pass for their specified ownership diagnostic; a parser,
missing symbol, or unrelated compiler failure is never accepted as evidence.
Known return-borrow inference probes are reported separately from rejections.
Native runtime/positive builds retain all definitions: the pinned compiler can
otherwise prune a private Drop method invoked only by a generic Arc destructor.
Allocator double-free diagnostics fail the gate even if a process exits zero.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
MODULES = (
    "agentmanager",
    "pluginapi",
    "lspmanager",
    "maven",
    "pluginhost",
    "windowmanager",
    "sdkapply",
    "projecthost",
    "withost",
    "lsphost",
    "pluginruntime",
    "vcscommands",
    "coresettings",
    "dapmanager",
    "tomcatrun",
    "vcsrepo",
    "dbmanager",
    "vfswatch",
    "vcswrite",
    "sdkhost",
    "sdkdiscover",
    "dbconn",
    "jdtls",
    "dbsql",
    "gradlemodel",
    "childprocess",
    "languageregistry",
    "runimport",
    "toolregistry",
    "gitcli",
    "pluginsandbox",
    "javacbuild",
    "toolsmanager",
    "javacompile",
    "agentworktree",
    "pluginsdk",
    "javasdk",
    "workspacesettings",
    "pluginuipoints",
    "agentmemory",
    "dbclickhouse",
    "agenthost",
)
OWNERSHIP_PREFIXES = {
    "agentmanager": "agent",
    "pluginapi": "plugin",
    "lspmanager": "lsp",
    "maven": "maven",
    "pluginhost": "pluginhost",
    "windowmanager": "window",
    "sdkapply": "sdk",
    "projecthost": "project",
    "withost": "withost",
    "lsphost": "lsphost",
    "pluginruntime": "pluginruntime",
    "vcscommands": "vcscommands",
    "coresettings": "coresettings",
    "dapmanager": "dapmanager",
    "tomcatrun": "tomcatrun",
    "vcsrepo": "vcsrepo",
    "dbmanager": "dbmanager",
    "vfswatch": "vfswatch",
    "vcswrite": "vcswrite",
    "sdkhost": "sdkhost",
    "sdkdiscover": "sdkdiscover",
    "dbconn": "dbconn",
    "jdtls": "jdtls",
    "dbsql": "dbsql",
    "gradlemodel": "gradlemodel",
    "childprocess": "childprocess",
    "languageregistry": "languageregistry",
    "runimport": "runimport",
    "toolregistry": "toolregistry",
    "gitcli": "gitcli",
    "pluginsandbox": "pluginsandbox",
    "javacbuild": "javacbuild",
    "toolsmanager": "toolsmanager",
    "javacompile": "javacompile",
    "agentworktree": "agentworktree",
    "pluginsdk": "pluginsdk",
    "javasdk": "javasdk",
    "workspacesettings": "workspacesettings",
    "pluginuipoints": "pluginuipoints",
    "agentmemory": "agentmemory",
    "dbclickhouse": "dbclickhouse",
    "agenthost": "agenthost",
}
NEGATIVE = {
    "agenthost_moved_request": ('use of moved value', '`request`'),
    "dbclickhouse_moved_spec": ('use of moved value', '`setup`'),
    "dbclickhouse_without_ownership": ('dbclickhouse requires v -ownership',),
    "agenthost_without_ownership": ('agenthost requires v -ownership',),
    "workspacesettings_moved_storage": ('use of moved value', '`storage`'),
    "agentmemory_moved_entries": ('use of moved value', '`entries`'),
    "pluginuipoints_moved_decl": ('use of moved value', '`decl.key`'),
    "workspacesettings_without_ownership": ('workspacesettings requires v -ownership',),
    "pluginuipoints_without_ownership": ('pluginuipoints requires v -ownership',),
    "agentmemory_without_ownership": ('agentmemory requires v -ownership',),
    "javasdk_without_ownership": ('javasdk requires v -ownership',),
    "javasdk_bad_move": ('use of moved value', '`jdk.home`'),
    "pluginsdk_without_ownership": ('pluginsdk requires v -ownership',),
    "pluginsdk_moved_context": ('use of moved value', '`context.plugin_id`'),
    "agentworktree_without_ownership": ('agentworktree requires v -ownership',),
    "agentworktree_moved_root": ('use of moved value', '`root`'),
    "javacompile_without_ownership": ('javacompile requires v -ownership',),
    "javacompile_moved_plan": ('use of moved value', '`plan.title`'),
    "toolsmanager_without_ownership": ('toolsmanager requires v -ownership',),
    "toolsmanager_moved_info": ('use of moved value', '`info.name`'),
    "sdkdiscover_moved_sdk": ("use of moved value", "`sdk.name`"),
    "sdkdiscover_without_ownership": ("sdkdiscover requires v -ownership",),
    "jdtls_moved_root": ("use of moved value", "`root`"),
    "jdtls_without_ownership": ("jdtls requires v -ownership",),
    "dbconn_moved_result": ("use of moved value", "`fetched`"),
    "dbconn_without_ownership": ("dbconn requires v -ownership",),
    "vcswrite_moved_repository": ("use of moved value", "`repository`"),
    "vcswrite_without_ownership": ("vcswrite requires v -ownership",),
    "vfswatch_moved_path": ("use of moved value", "`path`"),
    "vfswatch_without_ownership": ("vfswatch requires v -ownership",),
    "sdkhost_moved_command": ("use of moved value", "`command`"),
    "sdkhost_without_ownership": ("sdkhost requires v -ownership",),
    "tomcatrun_moved_config": ("use of moved value", "`config.name`"),
    "tomcatrun_without_ownership": ("tomcatrun requires v -ownership",),
    "vcsrepo_moved_root": ("use of moved value", "`root`"),
    "vcsrepo_without_ownership": ("vcsrepo requires v -ownership",),
    "dbmanager_moved_sources": ("use of moved value", "`sources`"),
    "dbmanager_without_ownership": ("dbmanager requires v -ownership",),
    "agent_moved_prompt": ("use of moved value", "`prompt.text`"),
    "agent_move_borrowed_prompt": ("borrowed", "`prompt`"),
    "agent_without_ownership": ("agentmanager requires v -ownership",),
    "plugin_moved_command": ("use of moved value", "`command.program`"),
    "plugin_moved_text": ("use of moved value", "`text`"),
    "plugin_moved_storage_result": ("use of moved value", "`result`"),
    "plugin_without_ownership": ("pluginapi requires v -ownership",),
    "lsp_without_ownership": ("lspmanager requires v -ownership",),
    "lsp_moved_root": ("use of moved value", "`root`"),
    "maven_without_ownership": ("maven requires v -ownership",),
    "maven_moved_result": ("use of moved value", "`projects`"),
    "maven_moved_repository_result": ("use of moved value", "`projects`"),
    "pluginhost_without_ownership": ("pluginhost requires v -ownership",),
    "pluginhost_moved_dir": ("use of moved value", "`directory`"),
    "window_without_ownership": ("windowmanager requires v -ownership",),
    "window_moved_launch": ("use of moved value", "`launch`"),
    "sdk_without_ownership": ("sdkapply requires v -ownership",),
    "sdk_moved_run": ("use of moved value", "`run.command`"),
    "project_without_ownership": ("projecthost requires v -ownership",),
    "project_moved_host_path": ("use of moved value", "`directory`"),
    "withost_moved_command": ("use of moved value", "`command.program`"),
    "withost_without_ownership": ("withost requires v -ownership",),
    "pluginruntime_moved_setup": ("use of moved value", "`setup.plugin_id`"),
    "pluginruntime_moved_services": ("use of moved value", "`services`"),
    "pluginruntime_without_ownership": ("pluginruntime requires v -ownership",),
    "lsphost_moved_root": ("use of moved value", "`root`"),
    "lsphost_without_ownership": ("lsphost requires v -ownership",),
    "vcscommands_moved_paths": ("use of moved value", "`paths`"),
    "vcscommands_without_ownership": ("vcscommands requires v -ownership",),
    "coresettings_moved_settings": ("use of moved value", "`settings.keymap`"),
    "coresettings_moved_decoded": ("use of moved value", "`settings`"),
    "coresettings_without_ownership": ("coresettings requires v -ownership",),
    "dapmanager_moved_config": ("use of moved value", "`config.name`"),
    "dapmanager_without_ownership": ("dapmanager requires v -ownership",),
    "dbsql_moved_query_input": ("use of moved value", "`table`"),
    "dbsql_without_ownership": ("dbsql requires v -ownership",),
    "gradlemodel_moved_settings": ("use of moved value", "`model`"),
    "gradlemodel_without_ownership": ("gradlemodel requires v -ownership",),
    "childprocess_moved_vars": ("use of moved value", "`vars`"),
    "childprocess_without_ownership": ("childprocess requires v -ownership",),
    "languageregistry_moved_config": ("use of moved value", "`config`"),
    "languageregistry_without_ownership": ("languageregistry requires v -ownership",),
    "runimport_moved_entry": ("use of moved value", "`entry.name`"),
    "runimport_without_ownership": ("runimport requires v -ownership",),
    "toolregistry_without_ownership": ("toolregistry requires v -ownership",),
    "gitcli_moved_command": ("use of moved value", "`cmd.program`"),
    "gitcli_without_ownership": ("gitcli requires v -ownership",),
    "pluginsandbox_without_ownership": ("pluginsandbox requires v -ownership",),
    "pluginsandbox_moved_path": ("use of moved value", "`resolved`"),
    "javacbuild_moved_step": ("use of moved value", "`step.program`"),
    "javacbuild_without_ownership": ("javacbuild requires v -ownership",),
}
LIMITATIONS = {
    "plugin_move_borrowed_window": ("borrowed",),
    "plugin_move_borrowed_storage_bytes": ("borrowed", "`bytes`"),
}
RUNTIME_DIAGNOSTICS = (
    "double string.free() detected",
    "double array.free() detected",
    "double map.free() detected",
)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--v", default=os.environ.get("V", "v"))
    parser.add_argument("--vflags", default=os.environ.get("VFLAGS", ""))
    parser.add_argument("--mode", choices=("build", "check", "test", "ownership", "all"), default="all")
    parser.add_argument("--modules", nargs="+", choices=MODULES, default=MODULES,
                        help="select ports to validate (all translated Rust modules by default)")
    parser.add_argument("--timeout", type=int, default=600)
    args = parser.parse_args()
    compiler = shutil.which(args.v) or str(Path(args.v).resolve())
    if not Path(compiler).is_file():
        parser.error(f"V compiler does not exist: {args.v}")
    flags = shlex.split(args.vflags)
    output = ROOT / "bin" / "rust_ports"
    output.mkdir(parents=True, exist_ok=True)
    environment = os.environ.copy()
    environment["NO_COLOR"] = "1"
    report: dict = {"mode": args.mode, "modules": list(args.modules), "compiler": compiler, "checks": [],
                    "known_compiler_limitations": [], "passed": False}

    def run(name: str, command: list[str], expected: tuple[str, ...] = (), limitation: bool = False) -> bool:
        print(f"{name} ...", flush=True)
        try:
            result = subprocess.run(command, cwd=ROOT, env=environment, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    timeout=args.timeout, check=False)
            text = re.sub(r"\x1b\[[0-9;]*m", "", result.stdout)
            log = output / f"{name}.log"
            log.write_text(text, encoding="utf-8")
            runtime_diagnostics = [diagnostic for diagnostic in RUNTIME_DIAGNOSTICS if diagnostic in text]
            if limitation and result.returncode == 0 and not runtime_diagnostics:
                report["known_compiler_limitations"].append(name)
                report["checks"].append({"name": name, "passed": None, "returncode": 0,
                    "result": "known compiler limitation reproduced: returned borrow does not retain move protection",
                    "log": str(log.relative_to(ROOT))})
                print(f"{name}: KNOWN COMPILER LIMITATION (not an ownership rejection)", flush=True)
                return True
            if expected:
                errors = re.findall(r"\berror:\s*([^\n]+)", text)
                passed = (result.returncode != 0 and all(term in text for term in expected)
                          and bool(errors) and all(expected[0] in error for error in errors))
            else:
                passed = result.returncode == 0
            passed = passed and not runtime_diagnostics
            report["checks"].append({"name": name, "passed": passed, "returncode": result.returncode,
                                     "expected_diagnostics": list(expected),
                                     "runtime_diagnostics": runtime_diagnostics,
                                     "log": str(log.relative_to(ROOT))})
            print(f"{name}: {'PASS' if passed else 'FAIL'}", flush=True)
            if not passed:
                print(text[-16000:], file=sys.stderr)
            return passed
        except subprocess.TimeoutExpired as error:
            text = error.stdout or b""
            if isinstance(text, bytes):
                text = text.decode("utf-8", errors="replace")
            (output / f"{name}.log").write_text(text, encoding="utf-8")
            report["checks"].append({"name": name, "passed": False, "timeout": args.timeout})
            print(f"{name}: TIMEOUT", file=sys.stderr, flush=True)
            return False

    common = [compiler, "-nocache", "-ownership", "-path", f"@vlib|{ROOT}|@vmodules", *flags]
    success = True
    if args.mode in {"check", "all"}:
        for module in args.modules:
            success = run(f"{module}_check_all", [*common, "-no-skip-unused", "-check", f"cmd/check_{module}"]) and success
    if args.mode in {"build", "all"}:
        for module in args.modules:
            binary = output / f"check_{module}"
            built = run(f"{module}_build_all", [*common, "-no-skip-unused", "-o", str(binary), f"cmd/check_{module}"])
            success = built and success
            if built:
                success = run(f"{module}_smoke", [str(binary)]) and success
    if args.mode in {"test", "all"}:
        for module in args.modules:
            for source in sorted((ROOT / module).glob("*_test.v")):
                name = f"{module}_{source.stem}"
                binary = output / name
                built = run(name + "_build", [*common, "-no-skip-unused", "-o", str(binary), str(source)])
                success = built and success
                if built:
                    success = run(name, [str(binary)]) and success
    if args.mode in {"ownership", "all"}:
        fixtures = ROOT / "tests" / "ownership_rust"
        selected_prefixes = {OWNERSHIP_PREFIXES[module] for module in args.modules}
        for module in sorted(selected_prefixes):
            source = output / "fixtures" / f"{module}_positive" / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{module}_positive.vv").read_text(encoding="utf-8"), encoding="utf-8")
            binary = output / f"{module}_positive"
            built = run(f"{module}_positive_build", [*common, "-no-skip-unused", "-o", str(binary), str(source)])
            success = built and success
            if built:
                success = run(f"{module}_positive", [str(binary)]) and success
        for name, expected in NEGATIVE.items():
            if name.split("_", 1)[0] not in selected_prefixes:
                continue
            source = output / "fixtures" / name / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{name}.vv").read_text(encoding="utf-8"), encoding="utf-8")
            options = [item for item in common if item != "-ownership"] if name.endswith("without_ownership") else common
            success = run(name, [*options, "-check", str(source)], expected) and success
        for name, expected in LIMITATIONS.items():
            if name.split("_", 1)[0] not in selected_prefixes:
                continue
            source = output / "fixtures" / name / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{name}.vv").read_text(encoding="utf-8"), encoding="utf-8")
            success = run(name, [*common, "-check", str(source)], expected, limitation=True) and success
    report["passed"] = success
    report["status"] = ("failed" if not success else "passed_with_known_compiler_limitations"
                        if report["known_compiler_limitations"] else "passed")
    report_text = json.dumps(report, indent=2) + "\n"
    (output / f"{args.mode}_results.json").write_text(report_text, encoding="utf-8")
    # Retain results for independently verified subsets instead of overwriting
    # the evidence when the remaining modules are checked later.
    selected = "-".join(args.modules)
    filename = f"{args.mode}_{selected}_results.json"
    if len(filename.encode("utf-8")) > 255:
        fingerprint = hashlib.sha256(selected.encode("utf-8")).hexdigest()[:16]
        filename = f"{args.mode}_modules_{fingerprint}_results.json"
    (output / filename).write_text(report_text, encoding="utf-8")
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(main())
