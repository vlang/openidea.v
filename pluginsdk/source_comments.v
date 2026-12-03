// Preserved comments from sdk/rust/openidea-plugin/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module pluginsdk

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! SDK for OpenIDEA plugins written in Rust (plugin API 1.0).
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! ```ignore
// @upstream-comment 4
// //! use openidea_plugin::{Error, Invocation, Plugin, register_plugin};
// @upstream-comment 5
// //!
// @upstream-comment 6
// //! #[derive(Default)]
// @upstream-comment 7
// //! struct Shout;
// @upstream-comment 8
// //!
// @upstream-comment 9
// //! impl Plugin for Shout {
// @upstream-comment 10
// //!     fn run_command(&mut self, id: &str, ctx: &Invocation, _arg: Option<&str>) -> Result<Option<String>, Error> {
// @upstream-comment 11
// //!         match id {
// @upstream-comment 12
// //!             "shout" => {
// @upstream-comment 13
// //!                 let editor = ctx.editor().ok_or("no editor is focused")?;
// @upstream-comment 14
// //!                 editor.transform_selections(|s| s.to_uppercase())?;
// @upstream-comment 15
// //!                 Ok(None)
// @upstream-comment 16
// //!             }
// @upstream-comment 17
// //!             _ => Err(Error::NotFound(format!("command {id}"))),
// @upstream-comment 18
// //!         }
// @upstream-comment 19
// //!     }
// @upstream-comment 20
// //! }
// @upstream-comment 21
// //!
// @upstream-comment 22
// //! register_plugin!(Shout);
// @upstream-comment 23
// //! ```
// @upstream-comment 24
// //!
// @upstream-comment 25
// //! On `wasm32-wasip2` the [`host`] functions and handles call the IDE through
// @upstream-comment 26
// //! the `openidea:plugin@1.0.0` WIT world. On any other target they call the
// @upstream-comment 27
// //! [`mock`] host, so plugin logic is tested with plain `cargo test`:
// @upstream-comment 28
// //!
// @upstream-comment 29
// //! ```ignore
// @upstream-comment 30
// //! let host = openidea_plugin::mock::MockHost::install();
// @upstream-comment 31
// //! host.open_editor("/project/a.txt", "rust", "hi there", &[(0, 0, 0, 2)]);
// @upstream-comment 32
// //! Shout.run_command("shout", &host.invocation(), None).unwrap();
// @upstream-comment 33
// //! assert_eq!(host.editor_text(), "HI there");
// @upstream-comment 34
// //! ```
// @upstream-comment 35
// //!
// @upstream-comment 36
// //! Instance memory is a cache: the instance is dropped after a crash or when
// @upstream-comment 37
// //! idle. Keep what must survive in [`host::storage`].
// @upstream-comment 38
// //!
// @upstream-comment 39
// //! Build with `openidea-plugin build` (or `cargo build --release --target
// @upstream-comment 40
// //! wasm32-wasip2`); see `plugins/README.md`.
// @upstream-comment 41
// /// The `syntax` world: only the `syntax-provider` export, merged with
// @upstream-comment 42
// /// `plugin` into one component (world `plugin-syntax`).
// @upstream-comment 43
// /// The optional `hover-actions` export: clickable actions shown at the
// @upstream-comment 44
// /// left edge of a line while the pointer is in its trigger strip.
// @upstream-comment 45
// /// The optional `completion-list-provider` export (API 1.16): completion that
// @upstream-comment 46
// /// can mark its list incomplete.
// @upstream-comment 47
// /// The `editor-providers` world: only the `providers` export, merged with
// @upstream-comment 48
// /// `plugin` (world `plugin-providers`).
// @upstream-comment 49
// /// The `views-provider` world: only the `view-provider` export, merged with
// @upstream-comment 50
// /// `plugin` (world `plugin-views`).
// @upstream-comment 51
// /// The plugin API version this SDK targets.
// @upstream-comment 52
// /// A plugin. One instance lives as long as the plugin's Wasm instance (until
// @upstream-comment 53
// /// it is disabled, crashes or is reclaimed when idle).
// @upstream-comment 54
// /// Called once when the instance is created: subscribe to events and
// @upstream-comment 55
// /// restore state from [`host::storage`]. An error fails the activation.
// @upstream-comment 56
// /// Called before the instance is dropped.
// @upstream-comment 57
// /// Runs one of the plugin's commands; `Ok(Some(text))` is shown to the user.
// @upstream-comment 58
// /// A plain message (`Err("…".into())`, or `?` on a `String` error) is
// @upstream-comment 59
// /// [`Error::Failed`]; return [`Error::Cancelled`] when the user gave up.
// @upstream-comment 60
// /// A batch of subscribed events (see [`host::subscribe`]), oldest first.
// @upstream-comment 61
// /// Exports `T` (a [`Plugin`] + `Default`) as the plugin's component. With
// @upstream-comment 62
// /// `syntax`, `T` is also a [`syntax::SyntaxProvider`] for its languages.
// @upstream-comment 63
// // Natively (tests) nothing is exported; keep the type "used".
// @upstream-comment 64
// /// `register_plugin!(T, providers, completion_list)`: `T` also exports
// @upstream-comment 65
// /// [`Providers::completion_list`](crate::providers::Providers::completion_list).
// @upstream-comment 66
// /// `register_plugin!(T, hover_actions)`: `T` also exports
// @upstream-comment 67
// /// [`HoverActions`](crate::HoverActions).
// @upstream-comment 68
// /// `register_plugin!(T, providers)`: `T` is also a [`providers::Providers`].
// @upstream-comment 69
// /// `register_plugin!(T, views)`: `T` is also a [`views::Views`].
// @upstream-comment 70
// /// `register_plugin!(T, details)`: `T` is also a [`details::Details`].
// @upstream-comment 71
// /// `register_plugin!(T, commit_checks)`: `T` is also a [`commit::CommitChecks`].
// @upstream-comment 72
// //! The single plugin instance behind the exports.
// @upstream-comment 73
// // ---- providers ----
// @upstream-comment 74
// /// A completion item in the bindings of `$m` (`providers` or `completion-list-provider`).
// @upstream-comment 75
// // ---- views ----
// @upstream-comment 76
// /// Embedded-language range providers (API 1.4).
// @upstream-comment 77
// /// Implements tools declared in contributes.mcpTools. Arguments/results are JSON/text.
// END UPSTREAM COMMENT AUDIT
