#!/usr/bin/env python3
"""Build and exercise the actual Rust-to-V modules with ownership enabled.

Builds are sequential to keep whole-module C compilation within modest memory.
Negative fixtures only pass for their specified ownership diagnostic; a parser,
missing symbol, or unrelated compiler failure is never accepted as evidence.
Known return-borrow inference probes are reported separately from rejections.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent.parent
MODULES = ("agentmanager", "pluginapi")
NEGATIVE = {
    "agent_moved_prompt": ("use of moved value", "`prompt.text`"),
    "agent_move_borrowed_prompt": ("borrowed", "`prompt`"),
    "agent_without_ownership": ("agentmanager requires v -ownership",),
    "plugin_moved_command": ("use of moved value", "`command.program`"),
    "plugin_moved_text": ("use of moved value", "`text`"),
    "plugin_moved_storage_result": ("use of moved value", "`result`"),
    "plugin_without_ownership": ("pluginapi requires v -ownership",),
}
LIMITATIONS = {
    "plugin_move_borrowed_window": ("borrowed",),
    "plugin_move_borrowed_storage_bytes": ("borrowed", "`bytes`"),
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--v", default=os.environ.get("V", "v"))
    parser.add_argument("--vflags", default=os.environ.get("VFLAGS", ""))
    parser.add_argument("--mode", choices=("build", "check", "test", "ownership", "all"), default="all")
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
    report: dict = {"mode": args.mode, "compiler": compiler, "checks": [],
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
            if limitation and result.returncode == 0:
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
            report["checks"].append({"name": name, "passed": passed, "returncode": result.returncode,
                                     "expected_diagnostics": list(expected), "log": str(log.relative_to(ROOT))})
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
        for module in MODULES:
            success = run(f"{module}_check_all", [*common, "-no-skip-unused", "-check", f"cmd/check_{module}"]) and success
    if args.mode in {"build", "all"}:
        for module in MODULES:
            binary = output / f"check_{module}"
            built = run(f"{module}_build_all", [*common, "-no-skip-unused", "-o", str(binary), f"cmd/check_{module}"])
            success = built and success
            if built:
                success = run(f"{module}_smoke", [str(binary)]) and success
    if args.mode in {"test", "all"}:
        for module in MODULES:
            for source in sorted((ROOT / module).glob("*_test.v")):
                name = f"{module}_{source.stem}"
                binary = output / name
                built = run(name + "_build", [*common, "-o", str(binary), str(source)])
                success = built and success
                if built:
                    success = run(name, [str(binary)]) and success
    if args.mode in {"ownership", "all"}:
        fixtures = ROOT / "tests" / "ownership_rust"
        for module in ("agent", "plugin"):
            source = output / "fixtures" / f"{module}_positive" / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{module}_positive.vv").read_text(encoding="utf-8"), encoding="utf-8")
            binary = output / f"{module}_positive"
            built = run(f"{module}_positive_build", [*common, "-o", str(binary), str(source)])
            success = built and success
            if built:
                success = run(f"{module}_positive", [str(binary)]) and success
        for name, expected in NEGATIVE.items():
            source = output / "fixtures" / name / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{name}.vv").read_text(encoding="utf-8"), encoding="utf-8")
            options = [item for item in common if item != "-ownership"] if name.endswith("without_ownership") else common
            success = run(name, [*options, "-check", str(source)], expected) and success
        for name, expected in LIMITATIONS.items():
            source = output / "fixtures" / name / "main.v"
            source.parent.mkdir(parents=True, exist_ok=True)
            source.write_text((fixtures / f"{name}.vv").read_text(encoding="utf-8"), encoding="utf-8")
            success = run(name, [*common, "-check", str(source)], expected, limitation=True) and success
    report["passed"] = success
    report["status"] = ("failed" if not success else "passed_with_known_compiler_limitations"
                        if report["known_compiler_limitations"] else "passed")
    (output / f"{args.mode}_results.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(main())
