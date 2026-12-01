// Preserved comments from crates/ide-lsp/src/convert.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in lspconvert_translation.json.
module lspmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! `lsp-types` ⇄ IDE type mapping, including position-encoding conversion.
// @upstream-comment 2
// /// Converts server positions to IDE coordinates. For UTF-16 servers this is
// @upstream-comment 3
// /// the identity; otherwise line text comes from open documents or disk.
// @upstream-comment 4
// /// Non-`file:` targets (library classes from `jdt://` and the like) are
// @upstream-comment 5
// /// kept as virtual locations rather than dropped.
// @upstream-comment 6
// /// IDE → server for positions inside an open document.
// @upstream-comment 7
// // ---------------------------------------------------------------- kinds
// @upstream-comment 8
// // ---------------------------------------------------------------- markup
// @upstream-comment 9
// // ---------------------------------------------------------------- completion
// @upstream-comment 10
// /// Applies `CompletionList.itemDefaults` (LSP 3.17) to a raw item.
// @upstream-comment 11
// /// Parses a `textDocument/completion` result (array, list, or null).
// @upstream-comment 12
// /// Writes the fields present in `item` onto `out`. With `full`, absent fields
// @upstream-comment 13
// /// reset to defaults (fresh items); otherwise they keep `out`'s values (resolve).
// @upstream-comment 14
// /// Rebuilds the server-side item for `completionItem/resolve`.
// @upstream-comment 15
// // ---------------------------------------------------------------- inline completion
// @upstream-comment 16
// /// `InlineCompletionList | InlineCompletionItem[] | null` → items (malformed ones skipped).
// @upstream-comment 17
// /// The text a snippet inserts with every placeholder at its default:
// @upstream-comment 18
// /// `foo(${1:a}, $2)$0` → `foo(a, )`; a choice takes its first option.
// @upstream-comment 19
// // `${1}`, or a variable without a default.
// @upstream-comment 20
// // ---------------------------------------------------------------- commands & actions
// @upstream-comment 21
// /// Merges a resolved action into the original, keeping fields the server omitted.
// @upstream-comment 22
// // ---------------------------------------------------------------- workspace edits
// @upstream-comment 23
// // An operation its `ignoreIfExists` / `ignoreIfNotExists` makes a no-op is
// @upstream-comment 24
// // left out (vtsls' extractions "create" the file they then edit).
// @upstream-comment 25
// /// Adds the changes of `extra`, another server's edit for the same request, to
// @upstream-comment 26
// /// `edit` where they leave its own alone: what only the other server sees
// @upstream-comment 27
// /// (Angular templates next to vtsls's TypeScript).
// @upstream-comment 28
// // Conflicting versions cannot describe one consistent edit. Keep both
// @upstream-comment 29
// // operations so transaction preflight rejects them instead of dropping a guard.
// @upstream-comment 30
// // ---------------------------------------------------------------- navigation
// @upstream-comment 31
// // Containers first: by start, then larger extent first.
// @upstream-comment 32
// /// Builds a tree from flat items sorted by (start asc, end desc) using range containment.
// @upstream-comment 33
// // byte offset in label
// @upstream-comment 34
// // ---------------------------------------------------------------- decorations
// @upstream-comment 35
// /// Decodes relative semantic token data into absolute UTF-16 quintuples, sorted by position.
// @upstream-comment 36
// /// Deltas are read as signed because some servers (JDT LS) emit tokens out of order; tokens that
// @upstream-comment 37
// /// land before the document start are dropped and exact duplicates removed.
// @upstream-comment 38
// /// Without its own edit, a presentation's label replaces the color.
// @upstream-comment 39
// /// A `TypeHierarchyItem` from JSON; `tags` is dropped since lsp-types expects
// @upstream-comment 40
// /// a single tag where the protocol (and jdtls) sends an array.
// @upstream-comment 41
// // ---------------------------------------------------------------- diagnostics
// @upstream-comment 42
// // vtsls renames a shorthand property with an alias; the Angular server
// @upstream-comment 43
// // renames it plainly and adds the template.
// @upstream-comment 44
// // Flat document symbols of a virtual document match by URI.
// @upstream-comment 45
// // Round trip for resolve.
// @upstream-comment 46
// // JDT.LS 1.63: request after `System.out.` or `System.out.Print`.
// @upstream-comment 47
// // The list shows `print (Object obj)` and `void`; the long signature is only for the docs panel.
// @upstream-comment 48
// // UTF-8 server: "😀ab" token "ab" at byte 4 len 2 → utf16 col 2 len 2.
// @upstream-comment 49
// // JDT LS for `public class Repro<T extends Number> extends\n        ArrayList<T> {`: the bound's
// @upstream-comment 50
// // `extends` comes after `Number`, the superclass is emitted twice and the line goes backwards.
// @upstream-comment 51
// // A token that would start before the document is dropped rather than wrapped.
// END UPSTREAM COMMENT AUDIT
