#!/usr/bin/env python3
"""Verify ownership contracts against the actual translated V API.

The positive fixture must compile and run. Each negative fixture must fail with
its specific ownership diagnostic; unrelated syntax or toolchain failures do not
count as success. Separate probes report the pinned V checker's known loss of
ownership after postfix result unwrapping (`!`); they are not counted as
successful ownership rejections. Fixtures use .vv so ordinary V test discovery
never builds the intentional compile failures. Temporary .v files, binaries and logs
are placed in the ignored bin/ownership directory.

Rules: https://github.com/vlang/v/blob/master/doc/ownership.md
Reviewed guide revision: c23cc1e8421aef547fe555768709e7408c9e2eea
"""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


NEGATIVE_CASES = {
    "moved_command_argument": ("use of moved value", "`task`"),
    "moved_aggregate_argument": ("use of moved value", "`answer`"),
    "move_while_borrowed": ("borrowed", "`task`"),
    "moved_decoded_result": ("use of moved value", "`decoded`"),
    "moved_command_result": ("use of moved value", "`shell`"),
    "moved_decoded_array": ("use of moved value", "`decoded`"),
    "moved_decoded_map": ("use of moved value", "`decoded`"),
}
LIMITATION_CASES = {
    "compiler_limitation_result_unwrap": ("use of moved value", "`decoded`"),
    "compiler_limitation_array_unwrap": ("use of moved value", "`decoded`"),
    "compiler_limitation_map_unwrap": ("use of moved value", "`decoded`"),
}
ANSI = re.compile(r"\x1b\[[0-9;]*m")


def run(command: list[str], root: Path, timeout: int) -> subprocess.CompletedProcess[str]:
    environment = os.environ.copy()
    environment["NO_COLOR"] = "1"
    return subprocess.run(
        command, cwd=root, env=environment, text=True,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout,
        check=False,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--v", default=os.environ.get("V", "v"), help="V compiler executable")
    parser.add_argument("--timeout", type=int, default=600, help="per-command timeout in seconds")
    parser.add_argument("--jobs", type=int, default=2, help="parallel compiler checks (default: 2)")
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be at least 1")
    root = Path(__file__).resolve().parent.parent
    compiler = shutil.which(args.v)
    if not compiler:
        candidate = Path(args.v).expanduser().resolve()
        if candidate.is_file():
            compiler = str(candidate)
    if not compiler:
        raise SystemExit(f"V compiler not found: {args.v}")
    compiler = str(Path(compiler).resolve())

    build = root / "bin" / "ownership"
    build.mkdir(parents=True, exist_ok=True)
    report_file = build / "results.json"
    report_file.unlink(missing_ok=True)
    fixtures = root / "tests" / "ownership"
    # Explicitly include this repository, even when invoked from another cwd.
    common = [compiler, "-nocache", "-ownership", "-path", f"@vlib|{root}|@vmodules"]
    results: list[dict[str, object]] = []
    failures: list[str] = []
    known_limitations: list[str] = []

    version = run([compiler, "version"], root, args.timeout)

    positive_dir = build / "positive"
    positive_dir.mkdir(exist_ok=True)
    positive_source = positive_dir / "main.v"
    positive_source.write_bytes((fixtures / "positive.vv").read_bytes())
    binary = positive_dir / ("probe.exe" if os.name == "nt" else "probe")
    compiled = run(common + ["-o", str(binary), str(positive_source)], root, args.timeout)
    (positive_dir / "compile.log").write_text(compiled.stdout)
    if compiled.returncode:
        print(compiled.stdout, file=sys.stderr)
        raise SystemExit("Ownership positive fixture failed to compile")
    executed = run([str(binary)], root, args.timeout)
    (positive_dir / "run.log").write_text(executed.stdout)
    if executed.returncode:
        print(executed.stdout, file=sys.stderr)
        raise SystemExit("Ownership positive fixture failed at runtime")
    results.append({"fixture": "positive", "result": "compiled and ran"})
    print("PASS positive: clones, borrows, mutable receiver reuse, owned returns and scalar copies", flush=True)

    negative_cases = [(name, expected, common) for name, expected in NEGATIVE_CASES.items()]
    negative_cases.append((
        "without_ownership",
        ("OpenIDEA bindings require V ownership mode",),
        [argument for argument in common if argument != "-ownership"],
    ))

    def compile_case(name: str, compiler_args: list[str]) -> tuple[int, str]:
        case_dir = build / name
        case_dir.mkdir(exist_ok=True)
        source = case_dir / "main.v"
        source.write_bytes((fixtures / f"{name}.vv").read_bytes())
        checked = run(compiler_args + ["-check", str(source)], root, args.timeout)
        (case_dir / "compile.log").write_text(checked.stdout)
        return checked.returncode, ANSI.sub("", checked.stdout)

    # Each checker receives its own source directory and disables shared caches.
    # Parallel checks keep the real-API fixtures practical as the port grows.
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        pending = {
            pool.submit(compile_case, name, compiler_args): (name, expected, False)
            for name, expected, compiler_args in negative_cases
        }
        pending.update({
            pool.submit(compile_case, name, common): (name, expected, True)
            for name, expected in LIMITATION_CASES.items()
        })
        for completed in as_completed(pending):
            name, expected, is_limitation = pending[completed]
            returncode, diagnostics = completed.result()
            matching = [line for line in diagnostics.splitlines()
                        if "error:" in line and all(fragment in line for fragment in expected)]
            if is_limitation and returncode == 0:
                known_limitations.append(name)
                results.append({
                    "fixture": name,
                    "result": "known compiler limitation reproduced",
                    "limitation": "compiler accepted moved-value reuse after postfix result unwrap",
                    "supported_pattern": "unwrap the result with an explicit or block",
                })
                print(f"LIMITATION {name}: compiler accepted moved-value reuse after `!`", flush=True)
            elif returncode != 0 and matching:
                result = ("upstream limitation resolved: expected ownership rejection"
                          if is_limitation else "expected ownership rejection")
                results.append({"fixture": name, "result": result, "diagnostic": matching[0]})
                label = "RESOLVED" if is_limitation else "PASS"
                print(f"{label} {name}: {result}", flush=True)
            else:
                print(diagnostics, file=sys.stderr)
                reason = ("unexpected error while checking known compiler limitation"
                          if is_limitation else f"expected ownership rejection containing {expected!r}")
                failure = f"{name}: {reason}"
                failures.append(failure)
                results.append({"fixture": name, "result": "failed", "reason": failure})
                print(f"FAIL {failure}", file=sys.stderr, flush=True)

    results.sort(key=lambda result: str(result["fixture"]))
    known_limitations.sort()
    failures.sort()

    report = {
        "status": ("failed" if failures else "passed_with_known_compiler_limitations"
                   if known_limitations else "passed"),
        "compiler": version.stdout.strip(),
        "positive_fixtures": 1,
        "negative_fixtures": len(negative_cases),
        "known_compiler_limitations": known_limitations,
        "failures": failures,
        "guide_revision": "c23cc1e8421aef547fe555768709e7408c9e2eea",
        "results": results,
    }
    report_file.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
