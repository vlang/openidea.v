#!/usr/bin/env python3
"""Map rank 15's exact Rust source inventory to real native V definitions.

The inventory proves source/declaration/comment coverage; behavior is exercised
separately by native regression tests and reviewed imported-engine contracts.
"""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, rust_inventory, v_symbols

SOURCE = 'crates/ide-dap/src/lib.rs'
OVERRIDES = {
    'L353:new': 'session_owner',
    'L851:new': 'new',
    'L856:with_launcher': 'with_launcher',
    'L873:set_jvm_finder': 'DebugManager.set_jvm_finder',
}
NOTES = {
    'L353:new': 'The source constructor becomes a named V constructor. The owner retains an explicit shared event-sink context.',
    'L851:new': 'Creates the native manager with explicit unavailable imported adapter/connection engines; no Rust runtime or simulated successful debugger is installed.',
    'L856:with_launcher': 'The typed Dependencies record supplies imported primitives and owns its callback context. Manager/session state, IDs, ordering, breakpoints and lifetime control are native V.',
    'L873:set_jvm_finder': 'This cfg(test) function is a test-support setter, not an embedded #[test] body. Its native setter retains and replaces the owned finder context.',
    'L559:walk': 'The nested recursive Rust helper is a private top-level V function. One PortChoice caches the lazily selected port through the complete recursive traversal.',
    'L1230:start_session': 'Native validation, connection creation, session publication, started-before-events ordering, combined cancellation, configuration outcome and failed-start cleanup. Imported connection/event-loop callbacks are separate typed primitives.',
    'L1360:configure': 'Native request sequencing preserves initialize; independent send/await launch; initialized-versus-reply selection; GDB delayed launch; Kotlin/Unity differences; ordered parallel file-breakpoint results; exception gates and configurationDone. No whole-configuration callback exists.',
    'L1597:shutdown': 'Native termination/disconnect/signal choice, 10-second graceful wait, process-exit wait, six-second console drain, final close/removal and local Delve cleanup. Process signaling/waiting remain typed session primitives.',
    'L1947:variables': 'Native workers retain explicit Session owners and return one owned result per ordered channel, preserving join_all concurrency and output order.',
    'L2372:debugged_jvm_thread_dump': 'OptionalThreadsResult preserves absence separately from a successful typed JvmThreadsResult or a DapError. The pinned V compiler does not express Option<Result<T>> directly.',
    'L2396:set_jvm_inspector': 'The imported trivial setter is inlined: preserve ended-session rejection, retain the actual inspector owner and emit one Capabilities event after returning the state gate.',
    'L2435:set_stream_tracer': 'The imported trivial setter is inlined: preserve ended-session rejection, retain the actual tracer owner and emit one Capabilities event after returning the state gate.',
}
IMPORTED = {
    'resolve_adapter': 'ide_language::LanguageRegistry / adapter::{find_config,resolve}',
    'set_browser_profile': 'adapter::set_browser_profile',
    'require_debugpy_port': 'debugpy::require_free_port',
    'cargo_build': 'cargo::build',
    'enable_node_inspector': 'attach::enable_node_inspector',
    'launch': 'adapter::AdapterLauncher::launch / ProcessLauncher',
    'open_connection': 'connection::Connection::start_with_output',
    'release_io': 'adapter::AdapterIo native reader/writer/process resource release',
    'request': 'connection::Connection::request_timeout',
    'send_request': 'connection::Connection::send_request',
    'wait_reply': 'connection::Connection pending reply receiver',
    'wait_startup': 'watch::Receiver initialized signal / pending launch reply selection',
    'discard_reply': 'drop(pending configurationDone reply receiver)',
    'close_connection': 'connection::Connection::close',
    'kill_processes': 'session::Session::kill_processes',
    'stderr_tail': 'adapter stderr captured line buffer',
    'event_loop': 'session::event_loop',
    'drain_output': 'adapter::ProgramOutput stream',
    'session_operation': 'session::{shorten_java_analyzer_classpath,start_kotlin_debuggee,remember_debuggee,signal_debuggee,wait_for_debuggee}; SourceMirror::refresh; unity::{wait_for_threads,settle_startup}; JDWP link watching/release; stream_trace::release_done',
    'source_mirror': 'kotlin::SourceMirror::create',
    'attach_target': 'jvm_memory::attach_target',
    'local_jdwp_port': 'jvm_memory::local_jdwp_port',
    'listen_relay': 'jdwp::is_listen_relay',
    'find_attached_jvm': 'jvm_memory::find_attached_jvm',
    'start_jdwp_link': 'ide_jdwp::JdwpLink::start / LinkInspector',
    'send_breakpoints': 'session::Session::send_breakpoints',
    'send_function_breakpoints': 'session::Session::send_function_breakpoints',
    'send_data_breakpoints': 'session::Session::send_data_breakpoints',
    'exception_support': 'exception_classes::support',
    'arm_exception_classes': 'exception_classes::DebugManager::arm_exception_classes',
    'client_path': 'session::Session::client_path',
    'program_input': 'session::ProgramTerminal::write',
    'memory_block': 'memory::memory_block',
    'instructions': 'disassembly::instructions',
    'instruction_at': 'disassembly::at_index',
    'jvm_classes': 'jvm_memory::session_classes',
    'jvm_heap': 'jvm_memory::session_heap_dump',
    'jvm_threads': 'jvm_memory::session_thread_dump',
    'debugged_threads': 'jvm_memory::debugged_run_thread_dump',
    'attached_to_run': 'jvm_memory::attached_to_run',
    'debugs_jvm': 'jvm_memory::debugs_jvm',
    'jvm_instances': 'jvm_memory::instances',
    'jvm_fields': 'jvm_memory::fields',
    'jvm_referrers': 'jvm_memory::referrers',
    'trace_run': 'stream_trace::run',
    'trace_abort': 'stream_trace::abort',
}
ABSENT = {'attach_target', 'local_jdwp_port', 'listen_relay', 'exception_support', 'client_path', 'attached_to_run', 'debugs_jvm', 'stderr_tail'}

def generate() -> dict:
    rust = rust_inventory((ROOT / 'reference/ide_dap_lib.rs').read_text())
    symbols: dict[str, list[dict]] = {}
    for path in sorted((ROOT / 'dapmanager').glob('*.v')):
        for symbol in v_symbols(path.read_text()):
            symbols.setdefault(symbol['symbol'], []).append({'file':path.relative_to(ROOT).as_posix(), 'symbol':symbol['symbol']})
    def target(name: str) -> dict:
        matches = symbols.get(name, [])
        if len(matches) != 1:
            raise ValueError(f'expected one native symbol {name!r}, found {len(matches)}')
        return matches[0]
    functions = []
    for source in rust['functions']:
        owners = [scope['name'] for scope in source['scope'] if scope['kind'] == 'impl']
        name = (owners[-1] + '.' if owners else '') + source['name']
        key = source['id']
        entry = {'rust_id':key, 'status':'translated', 'targets':[target(OVERRIDES.get(key, name))]}
        if source['name'] == 'start_with_cancel':
            entry['targets'].append(target('DebugManager.start_owned'))
            entry['notes'] = 'The owning public entry point scopes StartInputs cleanup around the borrowed native preparation helper. Preparation, adapter selection, Cargo handling and argument transformation remain native source-local behavior.'
        if source['name'] == 'send_exception_breakpoints':
            entry['targets'].append(target('DebugManager.send_exception_breakpoints_with_cancel'))
        if key in NOTES:
            entry['notes'] = NOTES[key]
        functions.append(entry)
    declarations = []
    for source in rust['declarations']:
        if source['kind'] == 'mod':
            continue
        name = source['name'].lower() if source['kind'] == 'const' else source['name']
        entry = {'rust_id':source['id'], 'status':'translated', 'targets':[target(name)]}
        if source['name'] == 'ConfigOutcome':
            entry['notes'] = 'Native enum plus typed DapError and failure flag preserve done(result), stopped and cancelled outcomes without an owning result nested inside a variant.'
        declarations.append(entry)
    external = []
    for name, symbol in IMPORTED.items():
        behavior = ('Absent optional target/provider/mapping; returns none, false, or an empty stderr tail. Installed backends supply the imported predicate or lookup.' if name in ABSENT else 'Returns an explicit unavailable error naming the missing primitive. Native manager policy still applies source-specific fatal, fallback, ignored-error or cleanup handling; no real debugger is started by a default adapter.')
        external.append({'rust_symbol':symbol, 'reason':'Defined outside the selected crates/ide-dap/src/lib.rs; typed native imported-engine boundary.', 'behavior':behavior, 'targets':[target('missing_'+name)]})
    external.append({'rust_symbol':'Imported connection, source-mirror and JDWP handle destructors', 'reason':'Native engine resources owned by the imported adapter.', 'behavior':'The unconfigured adapter cannot allocate resources. Installed adapters must release SessionResources handles idempotently; the native SessionCell destructor invokes this callback while its context is still alive.', 'targets':[target('absent_release_resources')]})
    return {'schema':1, 'source':SOURCE, 'upstream_commit':UPSTREAM_COMMIT, 'module':'dapmanager', 'comment_ledger':'dapmanager/source_comments.v', 'functions':functions, 'declarations':declarations, 'external_placeholders':external}

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    path = ROOT / 'dapmanager/translation.json'
    contents = json.dumps(generate(), ensure_ascii=False, indent=2) + '\n'
    if args.check:
        if not path.is_file() or path.read_text() != contents:
            print('dapmanager/translation.json is stale', file=sys.stderr)
            return 1
    else:
        path.write_text(contents)
    print('dapmanager translation inventory is current')
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
