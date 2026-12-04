#!/usr/bin/env python3
"""Inventory the pinned Rust inputs and independently audit their native V ports.

This scanner is deliberately self-contained. It understands Rust raw/byte
strings, character literals versus lifetimes, nested block comments, and
balanced item scopes. It inventories named functions in nested scopes as well
as trait declarations and default bodies. It is not a Rust type checker and
mechanical coverage is not a proof of semantic equivalence.
"""

from __future__ import annotations

import argparse
from bisect import bisect_right
from collections import Counter
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys


ROOT = Path(__file__).resolve().parent.parent
UPSTREAM_COMMIT = "37e2e250e935cbf0f8db9d00535bae027d5045f3"
SOURCES = (
    ("agentmanager", 2, "crates/ide-agent/src/lib.rs", "reference/ide_agent_lib.rs"),
    ("pluginapi", 3, "crates/ide-host/src/plugins/api.rs", "reference/ide_host_plugins_api.rs"),
    ("lspmanager", 4, "crates/ide-lsp/src/lib.rs", "reference/ide_lsp_lib.rs"),
    ("maven", 5, "crates/ide-build/src/maven.rs", "reference/ide_build_maven.rs"),
    ("pluginhost", 6, "crates/ide-host/src/plugins/mod.rs", "reference/ide_host_plugins_mod.rs"),
    ("windowmanager", 7, "src-tauri/src/windows.rs", "reference/tauri_windows.rs"),
    ("sdkapply", 8, "crates/ide-sdk/src/apply.rs", "reference/ide_sdk_apply.rs"),
    ("projecthost", 9, "crates/ide-host/src/project.rs", "reference/ide_host_project.rs"),
    ("withost", 10, "crates/ide-plugin/src/wit_host.rs", "reference/ide_plugin_wit_host.rs"),
    ("lsphost", 11, "crates/ide-host/src/ops/lsp.rs", "reference/ide_host_ops_lsp.rs"),
    ("pluginruntime", 12, "crates/ide-plugin/src/runtime.rs", "reference/ide_plugin_runtime.rs"),
    ("vcscommands", 13, "crates/ide-host/src/ops/vcs/commands.rs", "reference/ide_host_ops_vcs_commands.rs"),
    ("coresettings", 14, "crates/ide-core/src/settings.rs", "reference/ide_core_settings.rs"),
    ("dapmanager", 15, "crates/ide-dap/src/lib.rs", "reference/ide_dap_lib.rs"),
    ("tomcatrun", 16, "crates/ide-run/src/tomcat.rs", "reference/ide_run_tomcat.rs"),
    ("vcsrepo", 19, "crates/ide-vcs/src/lib.rs", "reference/ide_vcs_lib.rs"),
    ("dbmanager", 20, "crates/ide-db/src/lib.rs", "reference/ide_db_lib.rs"),
    ("vfswatch", 21, "crates/ide-vfs/src/watch.rs", "reference/ide_vfs_watch.rs"),
    ("vcswrite", 22, "crates/ide-vcs/src/write.rs", "reference/ide_vcs_write.rs"),
    ("sdkhost", 24, "sdk/rust/openidea-plugin/src/host.rs", "reference/openidea_plugin_host.rs"),
    ("sdkdiscover", 25, "crates/ide-sdk/src/discover.rs", "reference/ide_sdk_discover.rs"),
    ("dbconn", 26, "crates/ide-db/src/conn.rs", "reference/ide_db_conn.rs"),
    ("jdtls", 27, "crates/ide-lsp/src/jdtls.rs", "reference/ide_lsp_jdtls.rs"),
    ("javacompile", 28, "crates/ide-build/src/compile/mod.rs", "reference/ide_build_compile_mod.rs"),
    ("toolsmanager", 31, "crates/ide-tools/src/lib.rs", "reference/ide_tools_lib.rs"),
    ("agentworktree", 33, "crates/ide-agent/src/worktree.rs", "reference/ide_agent_worktree.rs"),
    ("javasdk", 34, "crates/ide-sdk/src/java.rs", "reference/ide_sdk_java.rs"),
    ("workspacesettings", 35, "crates/ide-workspace/src/settings.rs", "reference/ide_workspace_settings.rs"),
    ("dbsql", 36, "crates/ide-db/src/sql.rs", "reference/ide_db_sql.rs"),
    ("pluginsdk", 39, "sdk/rust/openidea-plugin/src/lib.rs", "reference/openidea_plugin_lib.rs"),
    ("pluginuipoints", 40, "crates/ide-host/src/plugins/ui_points.rs", "reference/ide_host_plugins_ui_points.rs"),
    ("agentmemory", 41, "crates/ide-agent/src/memory.rs", "reference/ide_agent_memory.rs"),
    ("dbclickhouse", 42, "crates/ide-db/src/clickhouse.rs", "reference/ide_db_clickhouse.rs"),
    ("agenthost", 43, "crates/ide-host/src/ops/agent.rs", "reference/ide_host_ops_agent.rs"),
    ("lspconvert", 57, "crates/ide-lsp/src/convert.rs", "reference/ide_lsp_convert.rs"),
    ("gradlemodel", 60, "crates/ide-build/src/gradle.rs", "reference/ide_build_gradle.rs"),
    ("childprocess", 65, "crates/ide-core/src/process.rs", "reference/ide_core_process.rs"),
    ("languageregistry", 67, "crates/ide-language/src/registry.rs", "reference/ide_language_registry.rs"),
    ("agentskills", 69, "crates/ide-agent/src/skills.rs", "reference/ide_agent_skills.rs"),
    ("runimport", 75, "crates/ide-run/src/import/jetbrains.rs", "reference/ide_run_import_jetbrains.rs"),
    ("toolregistry", 80, "crates/ide-tools/src/registry.rs", "reference/ide_tools_registry.rs"),
    ("lspserver", 87, "crates/ide-lsp/src/server.rs", "reference/ide_lsp_server.rs"),
    ("gitcli", 89, "crates/ide-vcs/src/cli.rs", "reference/ide_vcs_cli.rs"),
    ("pluginsandbox", 94, "crates/ide-plugin/src/sandbox.rs", "reference/ide_plugin_sandbox.rs"),
    ("javacbuild", 97, "crates/ide-build/src/compile/single.rs", "reference/ide_build_compile_single.rs"),
)
MANIFEST = ROOT / "rust_ports.json"
# Separately ranked Rust files can share a V module and its build entry point.
NATIVE_MODULES = {"agentskills": "agentmanager", "lspconvert": "lspmanager", "lspserver": "lspmanager"}
# The user explicitly excluded web UI and requested native ui2. These reviewed
# items configure only WebView2/WKWebView and have no native-window behavior.
# Exact source IDs prevent this exception becoming a blanket escape for logic.
UI_FUNCTION_EXCLUSIONS = {
    "windowmanager": {
        "L2531:webview_profile",
        "L2553:macos_webview_configuration",
        "L2743:macos_webview_configuration",
        "L2564:build_macos_webview_configuration",
        "L2571:build_macos_webview_configuration_with",
        "L2613:configure_macos_webview_configuration",
        "L2653:disable_macos_text_input_selection_updates",
        "L2692:suppress_window_writing_tools_affordance",
        "L2703:suppress_webview_class_writing_tools_affordance",
        "L2710:disallow_writing_tools_affordance",
        "L2837:macos_webview_configuration_disables_writing_tools",
        "L2915:macos_webview_configuration_handles_non_main_thread",
    },
}
UI_DECLARATION_EXCLUSIONS = {
    "windowmanager": {
        "L2574:ON_MAIN_TIMEOUT", "L2576:SendConfig",
        "L2709:AllowsAffordance", "L2904:AllowsAffordance",
    },
}
RAW_STRING = re.compile(r'(?:b|c)?r(#{0,255})"')
RUST_CHAR = re.compile(r"(?:b)?'(?:[^'\\\r\n]|\\(?:[nrt0\\'\"]|x[0-9a-fA-F]{2}|u\{[0-9a-fA-F_]+\}))'")
IDENT = re.compile(r"(?:r#)?[A-Za-z_][A-Za-z_0-9]*")
OPEN = {"(": ")", "[": "]", "{": "}"}
CLOSE = {value: key for key, value in OPEN.items()}


class AuditError(ValueError):
    pass


@dataclass(frozen=True)
class Token:
    text: str
    start: int
    end: int
    line: int
    kind: str = "punctuation"


def digest(data: bytes | str) -> str:
    return hashlib.sha256(data.encode("utf-8") if isinstance(data, str) else data).hexdigest()


def scan(source: str, language: str = "rust") -> tuple[list[Token], list[dict]]:
    """Return code tokens plus exact comments; punctuation inside literals is opaque."""
    lines = [0] + [match.end() for match in re.finditer("\n", source)]
    tokens: list[Token] = []
    comments: list[dict] = []
    size = len(source)

    def line_at(offset: int) -> int:
        return bisect_right(lines, offset)

    def quoted(start: int, quote: str, raw: bool = False) -> int:
        cursor = start + 1
        while cursor < size:
            if source[cursor] == quote:
                return cursor + 1
            if not raw and source[cursor] == "\\":
                cursor += 2
                continue
            if language == "v" and not raw and source.startswith("${", cursor):
                cursor = interpolation(cursor + 1)
                continue
            cursor += 1
        raise AuditError(f"Unclosed {language} literal at line {line_at(start)}")

    def interpolation(start: int) -> int:
        depth = 1
        cursor = start + 1
        while cursor < size and depth:
            if source[cursor] in "'\"`":
                cursor = quoted(cursor, source[cursor])
                continue
            if source[cursor] == "{":
                depth += 1
            elif source[cursor] == "}":
                depth -= 1
            cursor += 1
        if depth:
            raise AuditError(f"Unclosed V interpolation at line {line_at(start)}")
        return cursor

    cursor = 0
    while cursor < size:
        start = cursor
        char = source[cursor]
        if char.isspace():
            cursor += 1
            continue
        if source.startswith("//", cursor):
            newline = source.find("\n", cursor)
            cursor = size if newline < 0 else newline
            text = source[start:cursor]
            comments.append({"id": len(comments) + 1, "line": line_at(start), "end_line": line_at(cursor),
                             "kind": "line", "text": text, "sha256": digest(text)})
            continue
        if source.startswith("/*", cursor):
            cursor += 2
            depth = 1
            while cursor < size and depth:
                if source.startswith("/*", cursor):
                    depth += 1
                    cursor += 2
                elif source.startswith("*/", cursor):
                    depth -= 1
                    cursor += 2
                else:
                    cursor += 1
            if depth:
                raise AuditError(f"Unclosed block comment at line {line_at(start)}")
            text = source[start:cursor]
            comments.append({"id": len(comments) + 1, "line": line_at(start), "end_line": line_at(cursor - 1),
                             "kind": "block", "text": text, "sha256": digest(text)})
            continue
        if language == "rust":
            match = RAW_STRING.match(source, cursor)
            if match:
                close = '"' + match.group(1)
                end = source.find(close, match.end())
                if end < 0:
                    raise AuditError(f"Unclosed raw string at line {line_at(start)}")
                cursor = end + len(close)
                tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "literal"))
                continue
            match = RUST_CHAR.match(source, cursor)
            if match:
                cursor = match.end()
                tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "literal"))
                continue
            if char == "'" and cursor + 1 < size and (source[cursor + 1].isalpha() or source[cursor + 1] == "_"):
                cursor += 2
                while cursor < size and (source[cursor].isalnum() or source[cursor] == "_"):
                    cursor += 1
                tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "lifetime"))
                continue
            if char == '"' or char in "bc" and source[cursor + 1:cursor + 2] == '"':
                cursor = quoted(cursor if char == '"' else cursor + 1, '"')
                tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "literal"))
                continue
        elif char == "'":
            match = IDENT.match(source, cursor + 1)
            if match and (
                (source[cursor - 1:cursor] == "&" and re.match(r"\s+(?:\[\]|[A-Za-z_])", source[match.end():]))
                or (source[cursor - 1:cursor] == "["
                    and source[match.end():match.end() + 1] == "]"
                    and source[match.end() + 1:match.end() + 2] != "'")
            ):
                cursor = match.end()
                tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "lifetime"))
                continue
            cursor = quoted(cursor, char)
            tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "literal"))
            continue
        elif char in "\"`" or char == "r" and source[cursor + 1:cursor + 2] in {"'", '"'}:
            raw = char == "r"
            position = cursor + 1 if raw else cursor
            cursor = quoted(position, source[position], raw)
            tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "literal"))
            continue
        match = IDENT.match(source, cursor)
        if match:
            cursor = match.end()
            tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "identifier"))
            continue
        if char.isdigit():
            cursor += 1
            while cursor < size and (source[cursor].isalnum() or source[cursor] == "_"):
                cursor += 1
            tokens.append(Token(source[start:cursor], start, cursor, line_at(start), "number"))
            continue
        operator = next((item for item in ("::", "->", "=>", ":=", "&&", "||", "..=", "..")
                         if source.startswith(item, cursor)), None)
        cursor += len(operator) if operator else 1
        tokens.append(Token(source[start:cursor], start, cursor, line_at(start)))
    return tokens, comments


def pairs(tokens: list[Token]) -> dict[int, int]:
    result: dict[int, int] = {}
    stack: list[int] = []
    for index, token in enumerate(tokens):
        if token.kind == "literal":
            continue
        if token.text in OPEN:
            stack.append(index)
        elif token.text in CLOSE:
            if not stack or tokens[stack[-1]].text != CLOSE[token.text]:
                raise AuditError(f"Unbalanced {token.text!r} at line {token.line}")
            opening = stack.pop()
            result[opening] = index
            result[index] = opening
    if stack:
        raise AuditError(f"Unclosed delimiter at line {tokens[stack[-1]].line}")
    return result


def attributes_before(tokens: list[Token], paired: dict[int, int], index: int) -> tuple[int, list[str]]:
    """Strip item visibility/qualifiers, then collect its attached attributes."""
    start = index
    while start:
        previous = tokens[start - 1].text
        if previous in {"pub", "async", "unsafe", "const", "default", "extern"}:
            start -= 1
            continue
        if previous == ")":
            opening = paired[start - 1]
            if opening and tokens[opening - 1].text == "pub":
                start = opening - 1
                continue
        if tokens[start - 1].kind == "literal" and start >= 2 and tokens[start - 2].text == "extern":
            start -= 2
            continue
        break
    attributes: list[str] = []
    while start and tokens[start - 1].text == "]":
        opening = paired[start - 1]
        if not opening or tokens[opening - 1].text != "#":
            break
        attributes.insert(0, "".join(token.text for token in tokens[opening:start]))
        start = opening - 1
    return start, attributes


def test_attribute(attributes: list[str]) -> bool:
    return any(attribute == "[test]" or re.search(r"\bcfg\([^)]*\btest\b", attribute)
               for attribute in attributes)


def signature_end(tokens: list[Token], paired: dict[int, int], start: int) -> int:
    depth = 0
    index = start
    while index < len(tokens):
        text = tokens[index].text
        if text == "<":
            depth += 1
        elif text == ">":
            depth = max(0, depth - 1)
        elif text in {"(", "["} or text == "{" and depth:
            index = paired[index]
        elif text == "{" or text == ";":
            return index
        index += 1
    raise AuditError(f"Missing item body/terminator after line {tokens[start].line}")


def item_position(tokens: list[Token], paired: dict[int, int], index: int) -> bool:
    start, _ = attributes_before(tokens, paired, index)
    return start == 0 or tokens[start - 1].text in {"{", "}", ";"}


def impl_owner(header: list[Token]) -> tuple[str, str | None]:
    index = 1
    if index < len(header) and header[index].text == "<":
        depth = 0
        while index < len(header):
            if header[index].text == "<": depth += 1
            if header[index].text == ">": depth -= 1
            index += 1
            if depth == 0: break
    depth = 0
    split = None
    for cursor in range(index, len(header)):
        if header[cursor].text == "<": depth += 1
        if header[cursor].text == ">": depth -= 1
        if depth == 0 and header[cursor].text == "for": split = cursor
    target = header[split + 1:] if split is not None else header[index:]
    name = next((token.text for token in target if token.kind == "identifier" and token.text not in {"const", "mut"}), "<impl>")
    trait = "".join(token.text for token in header[index:split]) if split is not None else None
    return name, trait


def rust_inventory(source: str) -> dict:
    tokens, comments = scan(source)
    paired = pairs(tokens)
    scopes: list[dict] = []
    declarations: list[dict] = []
    functions: list[dict] = []
    for index, token in enumerate(tokens):
        if token.text == "fn" and index + 1 < len(tokens) and tokens[index + 1].kind == "identifier":
            name = tokens[index + 1].text
            cursor = index + 2
            angle = 0
            while cursor < len(tokens):
                text = tokens[cursor].text
                if text == "<": angle += 1
                elif text == ">": angle -= 1
                elif text == "(" and angle == 0: break
                cursor += 1
            if cursor == len(tokens):
                raise AuditError(f"Function {name} at line {token.line} has no parameters")
            params_end = paired[cursor]
            terminator = signature_end(tokens, paired, params_end + 1)
            body = tokens[terminator].text == "{"
            last = paired[terminator] if body else terminator
            item_start, attrs = attributes_before(tokens, paired, index)
            entry = {
                "id": f"L{token.line}:{name}", "name": name, "line": token.line,
                "end_line": tokens[last].line, "has_body": body,
                "signature": source[tokens[item_start].start:tokens[terminator].start].strip(),
                "body_sha256": digest(source[tokens[terminator].start:tokens[last].end]) if body else None,
                "attributes": attrs, "direct_test_attribute": test_attribute(attrs),
                "start": token.start, "end": tokens[last].end,
            }
            functions.append(entry)
            if body:
                scopes.append({"kind": "function", "name": name, "line": token.line,
                               "start": tokens[terminator].start, "end": tokens[last].end,
                               "test": test_attribute(attrs)})
        elif token.text == "impl" and item_position(tokens, paired, index):
            end = signature_end(tokens, paired, index + 1)
            if tokens[end].text != "{": continue
            name, trait = impl_owner(tokens[index:end])
            _, attrs = attributes_before(tokens, paired, index)
            scopes.append({"kind": "impl", "name": name, "trait": trait, "line": token.line,
                           "header": source[token.start:tokens[end].start].strip(),
                           "start": tokens[end].start, "end": tokens[paired[end]].end,
                           "test": test_attribute(attrs)})
        elif token.text in {"mod", "trait", "struct", "enum", "type", "const", "static"} and item_position(tokens, paired, index):
            if index + 1 >= len(tokens) or tokens[index + 1].kind != "identifier": continue
            name_at = index + 2 if token.text == "static" and tokens[index + 1].text == "mut" else index + 1
            if tokens[name_at].text in {"fn", "unsafe", "async"}: continue
            name = tokens[name_at].text
            cursor = name_at + 1
            if token.text in {"const", "static", "type"}:
                while cursor < len(tokens) and tokens[cursor].text != ";":
                    if tokens[cursor].text in OPEN: cursor = paired[cursor]
                    cursor += 1
                end = cursor
            else:
                end = signature_end(tokens, paired, cursor)
            if end >= len(tokens): raise AuditError(f"Unclosed {token.text} {name}")
            has_body = tokens[end].text == "{"
            last = paired[end] if has_body else end
            item_start, attrs = attributes_before(tokens, paired, index)
            entry = {"id": f"L{token.line}:{name}", "name": name, "kind": token.text, "line": token.line,
                     "end_line": tokens[last].line, "attributes": attrs, "direct_test_attribute": test_attribute(attrs),
                     "signature": source[tokens[item_start].start:tokens[end].start].strip(),
                     "has_body": has_body, "start": token.start, "end": tokens[last].end}
            declarations.append(entry)
            if token.text in {"mod", "trait"} and has_body:
                scopes.append({"kind": token.text, "name": name, "line": token.line,
                               "start": tokens[end].start, "end": tokens[last].end,
                               "test": test_attribute(attrs)})
    for entry in functions + declarations:
        parents = sorted((scope for scope in scopes if scope["start"] < entry["start"] < scope["end"]),
                         key=lambda scope: (scope["start"], -scope["end"]))
        entry["scope"] = [{key: scope[key] for key in ("kind", "name", "line", "trait") if key in scope}
                          for scope in parents]
        entry["qualified_name"] = "::".join([scope["name"] for scope in parents] + [entry["name"]])
        entry["is_test"] = entry.pop("direct_test_attribute") or any(scope["test"] for scope in parents)
        del entry["start"], entry["end"]
    summary = {
        "functions": len(functions), "function_bodies": sum(item["has_body"] for item in functions),
        "abstract_functions": sum(not item["has_body"] for item in functions),
        "test_functions": sum(item["is_test"] for item in functions),
        "production_functions": sum(not item["is_test"] for item in functions),
        "nested_functions": sum(any(scope["kind"] == "function" for scope in item["scope"]) for item in functions),
        "comments": len(comments), "declarations": dict(sorted(Counter(item["kind"] for item in declarations).items())),
    }
    return {"summary": summary, "functions": functions, "declarations": declarations, "comments": comments}


def inventory(upstream: Path) -> dict:
    ports = []
    for module, rank, path, snapshot in SOURCES:
        data = subprocess.check_output(["git", "-C", str(upstream), "show", f"{UPSTREAM_COMMIT}:{path}"])
        text = data.decode("utf-8")
        target = ROOT / snapshot
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        ports.append({"module": module, "rank": rank, "source": path, "snapshot": snapshot,
                      "bytes": len(data), "lines": data.count(b"\n") + int(bool(data) and not data.endswith(b"\n")),
                      "sha256": digest(data), **rust_inventory(text)})
    manifest = {"schema": 1, "repository": "https://github.com/l0ng-ai/openidea", "commit": UPSTREAM_COMMIT,
                "inventory_method": "stdlib lexical scanner with balanced Rust item scopes; not a type or semantic checker",
                "ports": ports}
    MANIFEST.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return manifest


def comment_ledger(port: dict) -> str:
    module = NATIVE_MODULES.get(port["module"], port["module"])
    mapping = "translation.json" if module == port["module"] else f"{port['module']}_translation.json"
    lines = [f"// Preserved comments from {port['source']} at {UPSTREAM_COMMIT}.",
             f"// Source declarations and their implementations are indexed in {mapping}.",
             f"module {module}", "", "// BEGIN UPSTREAM COMMENT AUDIT"]
    for comment in port["comments"]:
        lines.append(f"// @upstream-comment {comment['id']}")
        lines.extend("// " + line for line in comment["text"].split("\n"))
    lines.extend(["// END UPSTREAM COMMENT AUDIT", ""])
    return "\n".join(lines)


def v_symbols(source: str) -> list[dict]:
    """Read actual V definitions, including receivers and interface methods."""
    tokens, _ = scan(source, "v")
    paired = pairs(tokens)
    result: list[dict] = []
    for index, token in enumerate(tokens):
        if token.text == "fn":
            cursor = index + 1
            receiver = None
            if cursor < len(tokens) and tokens[cursor].text == "(":
                close = paired[cursor]
                # A named lifetime is not the receiver type: (&'a PluginApi)
                # must index PluginApi.id rather than a.id. Walk tokens rather
                # than editing text so comments/strings cannot affect it.
                receiver_tokens = tokens[cursor + 1:close]
                words = []
                part = 0
                while part < len(receiver_tokens):
                    item = receiver_tokens[part]
                    if item.text == "^" and part + 1 < len(receiver_tokens) and receiver_tokens[part + 1].kind == "identifier":
                        part += 2
                        continue
                    if item.kind == "identifier":
                        words.append(item.text)
                    part += 1
                words = [word for word in words if word not in {"mut", "shared"}]
                if len(words) < 2:
                    continue  # A function type, rather than a method receiver.
                receiver = words[1]
                cursor = close + 1
            if cursor >= len(tokens) or tokens[cursor].kind != "identifier":
                continue
            name = tokens[cursor].text
            if tokens[cursor + 1].text == ".":
                continue  # An external C/JS prototype is not a native V body.
            cursor += 1
            if tokens[cursor].text == "[": cursor = paired[cursor] + 1
            if tokens[cursor].text != "(": continue
            cursor = paired[cursor] + 1
            while cursor < len(tokens) and tokens[cursor].text != "{":
                if tokens[cursor].text in {"(", "["}: cursor = paired[cursor]
                cursor += 1
            if cursor >= len(tokens):
                raise AuditError(f"Native V function {name} has no body")
            end = paired[cursor]
            body = tokens[cursor + 1:end]
            result.append({"symbol": f"{receiver}.{name}" if receiver else name, "name": name,
                           "kind": "function", "line": token.line, "end_line": tokens[end].line,
                           "has_body": True, "body": source[tokens[cursor].start:tokens[end].end],
                           "token_count": len(body), "tokens": [item.text for item in body]})
        elif token.text in {"struct", "enum", "interface"} and index + 1 < len(tokens) and tokens[index + 1].kind == "identifier":
            name = tokens[index + 1].text
            cursor = index + 2
            while cursor < len(tokens) and tokens[cursor].text != "{": cursor += 1
            if cursor >= len(tokens): continue
            end = paired[cursor]
            result.append({"symbol": name, "name": name, "kind": token.text,
                           "line": token.line, "end_line": tokens[end].line, "has_body": False,
                           "body": source[tokens[cursor].start:tokens[end].end], "token_count": end - cursor - 1})
            if token.text == "interface":
                member = cursor + 1
                while member < end:
                    if tokens[member].kind == "identifier" and tokens[member + 1].text == "(":
                        close = paired[member + 1]
                        method = tokens[member].text
                        result.append({"symbol": f"{name}.{method}", "name": method, "kind": "interface_method",
                                       "line": tokens[member].line, "end_line": tokens[close].line,
                                       "has_body": False, "body": "", "token_count": 0})
                        member = close + 1
                    elif tokens[member].text in OPEN:
                        member = paired[member] + 1
                    else:
                        member += 1
        elif token.text == "type" and index + 1 < len(tokens) and tokens[index + 1].kind == "identifier":
            result.append({"symbol": tokens[index + 1].text, "name": tokens[index + 1].text,
                           "kind": "type", "line": token.line, "end_line": token.line,
                           "has_body": False, "body": "", "token_count": 0})
        elif token.text == "__global" and index + 1 < len(tokens) and tokens[index + 1].kind == "identifier":
            result.append({"symbol": tokens[index + 1].text, "name": tokens[index + 1].text,
                           "kind": "global", "line": token.line, "end_line": token.line,
                           "has_body": False, "body": "", "token_count": 0})
        elif token.text == "const" and index + 1 < len(tokens):
            if tokens[index + 1].kind == "identifier":
                result.append({"symbol": tokens[index + 1].text, "name": tokens[index + 1].text,
                               "kind": "const", "line": token.line, "end_line": token.line,
                               "has_body": False, "body": "", "token_count": 0})
            elif tokens[index + 1].text == "(":
                end = paired[index + 1]
                for cursor in range(index + 2, end - 1):
                    if tokens[cursor].kind == "identifier" and tokens[cursor + 1].text == "=":
                        result.append({"symbol": tokens[cursor].text, "name": tokens[cursor].text,
                                       "kind": "const", "line": tokens[cursor].line, "end_line": tokens[cursor].line,
                                       "has_body": False, "body": "", "token_count": 0})
    return result


def normalized_comment(comment: str) -> str:
    return " ".join(comment.split())


def audit_comments(port: dict, path: Path) -> None:
    text = path.read_text(encoding="utf-8")
    start = text.find("// BEGIN UPSTREAM COMMENT AUDIT")
    end = text.find("// END UPSTREAM COMMENT AUDIT")
    if start < 0 or end < start:
        raise AuditError(f"{path.relative_to(ROOT)} has no complete comment ledger")
    comments: list[str] = []
    ids: list[int] = []
    current: list[str] | None = None
    for line in text[start:].split("\n")[1:]:
        if line == "// END UPSTREAM COMMENT AUDIT": break
        marker = re.fullmatch(r"// @upstream-comment (\d+)", line)
        if marker:
            if current is not None: comments.append("\n".join(current))
            current = []
            ids.append(int(marker.group(1)))
        elif current is not None and line.startswith("// "):
            current.append(line[3:])
        elif line.strip():
            raise AuditError(f"Unexpected content in {path.relative_to(ROOT)} comment ledger")
    if current is not None: comments.append("\n".join(current))
    expected = [normalized_comment(comment["text"]) for comment in port["comments"]]
    actual = [normalized_comment(comment) for comment in comments]
    if ids != list(range(1, len(expected) + 1)) or actual != expected:
        raise AuditError(f"{path.relative_to(ROOT)} comment count, content or source order differs")


def audit(manifest: dict) -> dict:
    errors: list[str] = []
    warnings: list[str] = []
    ports: list[dict] = []
    ranking = {int(row[0]): row for row in (line.split("\t") for line in (ROOT / "top100.txt").read_text().splitlines())}
    for port in manifest["ports"]:
        module = port["module"]
        native_module = NATIVE_MODULES.get(module, module)
        source = (ROOT / port["snapshot"]).read_bytes()
        actual_inventory = rust_inventory(source.decode("utf-8"))
        for field in ("functions", "declarations", "comments", "summary"):
            if actual_inventory[field] != port[field]:
                errors.append(f"{module}: stale or modified {field} inventory")
        if digest(source) != port["sha256"] or len(source) != port["bytes"]:
            errors.append(f"{module}: source snapshot hash/size mismatch")
        row = ranking.get(port["rank"], [])
        if row != [str(port["rank"]), str(port["bytes"]), str(port["lines"]), port["source"]]:
            errors.append(f"{module}: selected source differs from top100 rank {port['rank']}")
        mapping_name = "translation.json" if native_module == module else f"{module}_translation.json"
        mapping_path = ROOT / native_module / mapping_name
        if not mapping_path.exists():
            errors.append(f"{module}: missing {mapping_path.relative_to(ROOT)}")
            ports.append({"module": module, "source": port["summary"], "mapped_functions": 0})
            continue
        mapping = json.loads(mapping_path.read_text(encoding="utf-8"))
        if mapping.get("source") != port["source"]:
            errors.append(f"{module}: mapping must identify its exact source path")
        symbol_cache: dict[str, dict[str, list[dict]]] = {}

        def targets(entry: dict, owner: str) -> list[dict]:
            found: list[dict] = []
            declared = entry.get("targets", [])
            if not isinstance(declared, list) or not declared:
                errors.append(f"{module}:{owner}: missing native target definitions")
                return found
            for target in declared:
                name = target.get("file", "")
                symbol = target.get("symbol", "")
                path = ROOT / name
                if not name.startswith(native_module + "/") or not name.endswith(".v") or ".." in Path(name).parts:
                    errors.append(f"{module}:{owner}: target must be a V file inside {native_module}/: {name}")
                    continue
                if not path.is_file():
                    errors.append(f"{module}:{owner}: target file is missing: {name}")
                    continue
                if name not in symbol_cache:
                    by_name: dict[str, list[dict]] = {}
                    for definition in v_symbols(path.read_text(encoding="utf-8")):
                        by_name.setdefault(definition["symbol"], []).append(definition)
                    symbol_cache[name] = by_name
                definitions = symbol_cache[name].get(symbol, [])
                if not definitions:
                    errors.append(f"{module}:{owner}: no native definition {name}:{symbol}")
                else:
                    found.extend(dict(definition, file=name) for definition in definitions)
            return found

        function_mappings = mapping.get("functions", [])
        if not isinstance(function_mappings, list):
            errors.append(f"{module}: functions mapping must be an array")
            function_mappings = []
        function_counts = Counter(entry.get("rust_id") for entry in function_mappings)
        source_ids = {entry["id"] for entry in port["functions"]}
        for unknown in set(function_counts) - source_ids:
            errors.append(f"{module}: unknown source function mapping {unknown}")
        by_source = {entry.get("rust_id"): entry for entry in function_mappings}
        shared_targets: dict[tuple[str, str], list[dict]] = {}
        translated = 0
        excluded_functions: list[str] = []
        for function in port["functions"]:
            key = function["id"]
            if function_counts[key] != 1:
                errors.append(f"{module}:{key}: expected one mapping, found {function_counts[key]}")
                continue
            entry = by_source[key]
            status = entry.get("status")
            if status == "excluded_ui":
                if key not in UI_FUNCTION_EXCLUSIONS.get(module, set()):
                    errors.append(f"{module}:{key}: source body is not a reviewed browser-only UI exclusion")
                if not entry.get("notes", "").strip() or entry.get("targets") != []:
                    errors.append(f"{module}:{key}: UI exclusion requires an explicit reason and an empty target array")
                excluded_functions.append(key)
                continue
            if status not in {"translated", "inlined", "abstract"}:
                errors.append(f"{module}:{key}: source logic cannot be counted as {status!r}")
            if status == "abstract" and function["has_body"]:
                errors.append(f"{module}:{key}: a Rust body cannot be replaced by an abstract declaration")
            if status == "inlined" and not entry.get("notes", "").strip():
                errors.append(f"{module}:{key}: inlining requires an explicit semantic explanation")
            definitions = targets(entry, key)
            if status == "translated" and function["has_body"] and not any(item["has_body"] for item in definitions):
                errors.append(f"{module}:{key}: translated Rust body has no native V function body")
            if function["has_body"] and not function["is_test"] and not any(
                not item["file"].endswith("_test.v") for item in definitions
            ):
                errors.append(f"{module}:{key}: production Rust body has no production V definition")
            for definition in definitions:
                shared_targets.setdefault((definition["file"], definition["symbol"]), []).append(entry)
                body = definition["body"].lower()
                if function["has_body"] and definition["token_count"] < 35 and re.search(r"not (?:yet )?(?:translated|implemented)|todo|placeholder|unimplemented", body):
                    errors.append(f"{module}:{key}: native target appears to be a source-body placeholder")
                if function["has_body"] and function["end_line"] - function["line"] > 25 and definition["has_body"] and definition["token_count"] < 25:
                    warnings.append(
                        f"{module}:{key}: mapping includes short native target "
                        f"{definition['file']}:{definition['symbol']} "
                        f"({definition['token_count']} tokens); review the full target group "
                        "and its delegation/inlining notes"
                    )
            translated += bool(definitions)
        for (file, symbol), entries in shared_targets.items():
            unique = {entry["rust_id"]: entry for entry in entries}
            if len(unique) > 1 and any(not entry.get("notes", "").strip() for entry in unique.values()):
                errors.append(f"{module}: shared target {file}:{symbol} needs explanations for every mapped Rust body")

        declarations = mapping.get("declarations", [])
        declaration_counts = Counter(entry.get("rust_id") for entry in declarations)
        declaration_by_id = {entry.get("rust_id"): entry for entry in declarations}
        mapped_declarations = 0
        excluded_declarations: list[str] = []
        for declaration in port["declarations"]:
            if declaration["kind"] == "mod": continue  # Module organization/imports need not mirror Rust files.
            key = declaration["id"]
            if declaration_counts[key] != 1:
                errors.append(f"{module}:{key}: expected one declaration mapping, found {declaration_counts[key]}")
                continue
            entry = declaration_by_id[key]
            if entry.get("status") == "excluded_ui":
                if key not in UI_DECLARATION_EXCLUSIONS.get(module, set()):
                    errors.append(f"{module}:{key}: declaration is not a reviewed browser-only UI exclusion")
                if not entry.get("notes", "").strip() or entry.get("targets") != []:
                    errors.append(f"{module}:{key}: UI exclusion requires an explicit reason and an empty target array")
                excluded_declarations.append(key)
                continue
            if entry.get("status") not in {"translated", "inlined"}:
                errors.append(f"{module}:{key}: selected-file declaration cannot be an external placeholder")
            if entry.get("status") == "inlined" and not entry.get("notes", "").strip():
                errors.append(f"{module}:{key}: inlined declaration needs a semantic explanation")
            mapped_declarations += bool(targets(entry, key))

        placeholders = mapping.get("external_placeholders", [])
        if not isinstance(placeholders, list):
            errors.append(f"{module}: external_placeholders must be an array")
            placeholders = []
        for placeholder in placeholders:
            if not placeholder.get("rust_symbol") or not placeholder.get("reason") or not placeholder.get("behavior"):
                errors.append(f"{module}: external placeholder needs rust_symbol, reason and behavior")
            definitions = targets(placeholder, "external:" + placeholder.get("rust_symbol", "?"))
            for definition in definitions:
                if (definition["file"], definition["symbol"]) in shared_targets:
                    errors.append(f"{module}: external placeholder overlaps translated source body {definition['symbol']}")
        ledger = ROOT / mapping.get("comment_ledger", f"{module}/source_comments.v")
        try:
            audit_comments(port, ledger)
        except (OSError, AuditError) as error:
            errors.append(str(error))
        ports.append({"module": module, "source": port["summary"], "mapped_functions": translated,
                      "excluded_ui_functions": excluded_functions,
                      "mapped_declarations": mapped_declarations,
                      "excluded_ui_declarations": excluded_declarations,
                      "external_placeholders": len(placeholders)})
    report = {"status": "failed" if errors else "passed", "commit": UPSTREAM_COMMIT,
              "scope": "source identity, native declaration coverage, explicit reviewed browser-only exclusions, dependency stubs and comment preservation; not semantic equivalence",
              "ports": ports, "errors": errors, "review_warnings": warnings}
    destination = ROOT / "bin" / "rust_port_audit.json"
    destination.parent.mkdir(exist_ok=True)
    destination.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inventory", action="store_true", help="refresh exact source snapshots and Rust inventories")
    parser.add_argument("--upstream", type=Path, default=ROOT.parent / "openidea-upstream")
    parser.add_argument("--comment-ledger", choices=[item[0] for item in SOURCES], help="print a complete V comment ledger")
    args = parser.parse_args()
    manifest = inventory(args.upstream) if args.inventory else json.loads(MANIFEST.read_text(encoding="utf-8"))
    if args.comment_ledger:
        print(comment_ledger(next(port for port in manifest["ports"] if port["module"] == args.comment_ledger)), end="")
    elif args.inventory:
        print(json.dumps({port["module"]: port["summary"] for port in manifest["ports"]}, indent=2))
    else:
        report = audit(manifest)
        print(json.dumps({**report, "errors": report["errors"][:80],
                          "total_errors": len(report["errors"]),
                          "complete_report": "bin/rust_port_audit.json"}, indent=2))
        return int(bool(report["errors"]))
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (AuditError, OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"Rust port audit failed: {error}", file=sys.stderr)
        raise SystemExit(1)
