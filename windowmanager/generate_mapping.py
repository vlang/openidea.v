#!/usr/bin/env python3
"""Reproduce the reviewed window port mapping from independent V definitions."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
import sys
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from audit_rust_ports import UPSTREAM_COMMIT, v_symbols

EXCLUDED_FUNCTIONS = {
 'L2531:webview_profile': 'WebView2 browser profile storage has no role in native ui2 windows.',
 'L2553:macos_webview_configuration': 'WKWebView builder configuration is excluded by the native ui2 requirement.',
 'L2564:build_macos_webview_configuration': 'Creates a WKWebViewConfiguration, a browser-engine-only object.',
 'L2571:build_macos_webview_configuration_with': 'Schedules browser-only WKWebViewConfiguration creation; native window scheduling is separate.',
 'L2613:configure_macos_webview_configuration': 'Configures WebKit writing tools and browser user-font restrictions.',
 'L2653:disable_macos_text_input_selection_updates': 'Patches a WebKit-only selection-update preference.',
 'L2692:suppress_window_writing_tools_affordance': 'Accesses an embedded WKWebView to apply the WebKit workaround.',
 'L2703:suppress_webview_class_writing_tools_affordance': 'Patches Objective-C WKWebView subclass behavior; no browser is instantiated.',
 'L2710:disallow_writing_tools_affordance': 'Callback only for the excluded WKWebView Objective-C method patch.',
 'L2743:macos_webview_configuration': 'Non-macOS identity wrapper for the excluded WebKit builder configuration.',
 'L2837:macos_webview_configuration_disables_writing_tools': 'Test exclusively exercises excluded WebKit APIs and runtime method patches.',
 'L2915:macos_webview_configuration_handles_non_main_thread': 'Test exclusively creates excluded WKWebViewConfiguration objects.',
}
EXCLUDED_DECLARATIONS = {
 'L2574:ON_MAIN_TIMEOUT': 'Timeout local to browser-only WKWebViewConfiguration creation.',
 'L2576:SendConfig': 'Ownership wrapper exclusively for WKWebViewConfiguration.',
 'L2709:AllowsAffordance': 'Objective-C function-pointer alias exclusively for the WebKit affordance patch.',
 'L2904:AllowsAffordance': 'Test-only alias for the excluded WebKit affordance patch.',
}
OVERRIDES = {
 'L1683:opened_paths': ('opened_paths','url_file_path','ascii_drive_letter'),
 'L1396:of_remote': ('holds_of_remote',),
 'L2290:track_auxiliary_geometry': ('track_auxiliary_geometry','record_auxiliary_geometry','flush_auxiliary_geometry'),
 'L1851:drain_cli': ('drain_cli','drain_cli_worker'),
 'L1283:open_launch_window': ('open_launch_window','create_window_worker'),
}
NOTES = {
 'L1683:opened_paths': 'Serialized URL conversion preserves exactly-once percent decoding, empty authority normalization, nonlocal-host rejection on Unix, and native UNC/drive prefixes with UTF-8 validation on Windows.',
 'L1851:drain_cli': 'An owned App clone transfers to a native worker; the serialized FIFO finishes each window creation before the next request routes.',
 'L1283:open_launch_window': 'Waited requests create synchronously. Other requests transfer owned App/title/Launch values to a native worker.',
 'L2290:track_auxiliary_geometry': 'The native host registers a resize/close callback; record_auxiliary_geometry implements all visibility, main-thread, maximized and restored-size conditions, and flush_auxiliary_geometry writes the snapshot atomically.',
 'L2361:fit_over_parent': 'Native V computes Cocoa frame/minimum bounds. The ui2 application host must apply them on the UI thread and honor the 2-second synchronous timeout; the missing adapter reports unavailable.',
 'L2515:open_popup_in_browser': 'HTTP(S) documentation links delegate to the system opener; all requests deny an embedded browser window. No web UI is created.',
 'L1057:frame_color': 'The complete five-theme frame-color data was verified against the ranking baseline tokens.css; native V selects theme, OS preference and fallback.',
 'L1045:window_config': 'Reads native WindowConfig values supplied by the application host; the source main/first/error selection is preserved.',
}
DECLARATION_NAMES = {
 'MAIN': ('main_label',), 'FIT_ON_MAIN_TIMEOUT': ('fit_on_main_timeout_ms',),
 'ALL': ('all_aux_kinds',), 'CREATING': ('AppCell',), 'JOINING_GROUP': ('StateData',),
 'HEIGHT': ('titlebar_height',), 'COMPACT_HEIGHT': ('compact_height',), 'COMPACT_HEADER_HEIGHT': ('compact_header_height',),
 'WindowsState': ('WindowsState','StateCell','StateData'),
 'DiffSide': ('DiffSide','DiffKind'), 'MenuDestination': ('MenuDestination','MenuDestinationKind'),
 'OpenOutcome': ('OpenOutcome','OpenOutcomeKind'), 'Holds': ('Holds','HoldsKind'),
 'OpenStep': ('OpenStep','OpenStepKind'), 'ProjectTarget': ('ProjectTarget','ProjectTargetKind'),
}
DEPENDENCIES = [
 ('unavailable_create','native ui2 window creation and registry','Reports unavailable until the application host creates native windows and publishes snapshots.'),
 ('unavailable_operation','native ui2 OS window operations','Reports the missing operation; the host supplies focus, position, frame, close, UI-thread scheduling and exit.'),
 ('unavailable_emit','native ui2 event and dialog dispatch','Reports unavailable; events are native records and never JavaScript or HTML.'),
 ('no_windows','AppHandle window registry','Starts with no windows when a native registry has not been installed.'),
 ('no_project','AppState project lookup','No project is open until the application host supplies its project registry.'),
 ('no_remote','AppState remote development lookup','No remote connection exists until a remote host adapter is installed.'),
 ('default_appearance','SettingsStore appearance lookup','Returns explicit native default appearance until settings are supplied.'),
 ('no_plugin_frame','plugins startup frame','No plugin theme is installed by default; built-in native colors remain active.'),
 ('no_client_resources','plugins reopen_client','No plugin client resources exist by default; integrated hosts supply reopen behavior.'),
 ('no_monitor','native primary-monitor query','An unavailable monitor is represented as absence; geometry helpers preserve source fallback rules.'),
 ('unchanged_linux_geometry','linux_window_state::prepare','With no persisted native Linux geometry installed, retains supplied logical configuration.'),
 ('not_wayland','linux_window_state::is_wayland','No GTK/Tauri compositor assumption is made by the ui2 host contract.'),
 ('unavailable_group_select','window_groups::select','Reports unavailable so the source fallback unminimize/show/focus path runs.'),
 ('no_tab_target','macos::new_project_tab_target','No native tab-group target exists by default; a group host can supply one.'),
 ('unavailable_join_group','window_groups::join','Reports unavailable rather than claim a group was joined.'),
 ('unavailable_external_url','system external-URL opener','Reports unavailable until a native system opener is supplied.'),
 ('parse_cli','windows::cli::parse','Native argument adapter implements the imported parser, including positional/named paths and 1-based coordinates.'),
 ('cli_diff_paths','windows::cli::diff_paths','Native argument adapter retains the diff subcommand and end-of-options behavior.'),
 ('uri_component','remote_dev URI encoding','Native encodeURIComponent-compatible byte encoding for saved remote locations.'),
 ('builtin_frame','theme_frame::builtin_frame','Native constants preserve the five frame colors in the ranked source revision.'),
]

def generate():
 port=next(p for p in json.loads((ROOT/'rust_ports.json').read_text())['ports'] if p['module']=='windowmanager')
 symbols={}
 for file in sorted((ROOT/'windowmanager').glob('*.v')):
  for definition in v_symbols(file.read_text()):
   symbols.setdefault(definition['symbol'],[]).append({**definition,'file':file.relative_to(ROOT).as_posix()})
 def target(name):
  found=symbols.get(name,[])
  if len(found)!=1:raise ValueError(f'Expected one native definition for {name}: {found}')
  return {'file':found[0]['file'],'symbol':name}
 functions=[]
 for source in port['functions']:
  key=source['id']
  if key in EXCLUDED_FUNCTIONS:
   functions.append({'rust_id':key,'status':'excluded_ui','targets':[],'notes':EXCLUDED_FUNCTIONS[key]})
   continue
  owners=[s['name'] for s in source['scope'] if s['kind']=='impl']
  name=(owners[-1]+'.' if owners else '')+source['name']
  if '[test]' in source['attributes']:name='test_'+source['name']
  names=OVERRIDES.get(key,(name,))
  functions.append({'rust_id':key,'status':'translated','targets':[target(n) for n in names],
   'notes':NOTES.get(key,'Native ownership-checked implementation; imported application and operating-system services are explicit typed boundaries.')})
 declarations=[]
 for source in port['declarations']:
  if source['kind']=='mod':continue
  key=source['id']
  if key in EXCLUDED_DECLARATIONS:
   declarations.append({'rust_id':key,'status':'excluded_ui','targets':[],'notes':EXCLUDED_DECLARATIONS[key]})
   continue
  name=source['name']
  names=DECLARATION_NAMES.get(name,(name.lower() if source['kind']=='const' else name,))
  declarations.append({'rust_id':key,'status':'translated','targets':[target(n) for n in names],
   'notes':'Native V declaration; tagged records preserve the Rust variants and optional presence. Shared state and creation gates are owned by App/WindowsState rather than process globals.'})
 return {'source':port['source'],'upstream_commit':UPSTREAM_COMMIT,'source_counts':port['summary'],
  'ownership':'Mandatory v -ownership; Arc-owned serialized window state, independent launch snapshots, typed native messages and owned worker transfers.',
  'functions':functions,'declarations':declarations,'comment_ledger':'windowmanager/source_comments.v',
  'external_placeholders':[{'rust_symbol':rust,'reason':'Imported source dependency or native ui2 host capability outside the selected file.','behavior':behavior,'targets':[target(symbol)]} for symbol,rust,behavior in DEPENDENCIES]}

if __name__=='__main__':
 parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--check',action='store_true');args=parser.parse_args()
 destination=ROOT/'windowmanager/translation.json';text=json.dumps(generate(),ensure_ascii=False,indent=2)+'\n'
 if args.check:
  if destination.read_text()!=text:raise SystemExit('windowmanager/translation.json differs from native definitions')
  print('Windowmanager mapping matches all independently scanned definitions.')
 else:destination.write_text(text)
