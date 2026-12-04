// Preserved comments from crates/ide-db/src/clickhouse.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module dbclickhouse

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// /// The response format: a names line, a types line, then one JSON array per row, so rows past
// @upstream-comment 2
// /// the grid's limit are skipped without being parsed.
// @upstream-comment 3
// // Every request still sends readonly=1, regardless of which node answers.
// @upstream-comment 4
// // Only rely on the server's write protection after proving strict read-only
// @upstream-comment 5
// // in this same named session. The rejected probe may have used a different node.
// @upstream-comment 6
// // A named session needs USE once so later queries inherit the database and may change it.
// @upstream-comment 7
// // A running query already keeps its session active.
// @upstream-comment 8
// /// `max_rows`: the rows the server may send (the skipped ones included).
// @upstream-comment 9
// /// [`execute`](Self::execute), reading past the first `skip` rows without parsing or keeping them.
// @upstream-comment 10
// // Stateless requests use the setup's read-only flags, and have no server session to lock.
// @upstream-comment 11
// /// Dedicated workspace sessions consume the response before any grid truncation or formatting.
// @upstream-comment 12
// /// Decodes a streamed [`FORMAT`] body. Reads past the first `skip` rows unparsed (a later
// @upstream-comment 13
// /// page), then keeps `max_rows` rows; later rows only set `has_more` and are read past
// @upstream-comment 14
// /// unparsed, so a grid limit bounds memory even if a strict read-only server does not allow
// @upstream-comment 15
// /// per-query result limits. A line that is not a JSON array starts the exception ClickHouse
// @upstream-comment 16
// /// writes when a query fails mid-stream.
// @upstream-comment 17
// /// Whether a server message reports a named HTTP session this node doesn't have.
// @upstream-comment 18
// /// The server's message in a failed response: rows already streamed and the
// @upstream-comment 19
// /// `__exception__` block markers ClickHouse wraps a mid-stream error in are dropped.
// @upstream-comment 20
// // The line before the closing marker is `<length> <tag>`.
// @upstream-comment 21
// // SET DEFAULT ROLE persists a user's default roles outside the current session.
// @upstream-comment 22
// // A query-level setting and a persistent role change both still reach the server.
// END UPSTREAM COMMENT AUDIT
