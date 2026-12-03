// Preserved comments from crates/ide-db/src/conn.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module dbconn

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Live connections (one small pool per data source) and statement execution.
// @upstream-comment 2
// //!
// @upstream-comment 3
// //! Statements run through `raw_sql` (PostgreSQL's simple query protocol,
// @upstream-comment 4
// //! MySQL's text protocol), so every value arrives as text and is shown as is,
// @upstream-comment 5
// //! whatever its type.
// @upstream-comment 6
// /// Cell text; `None` is SQL NULL. Binary values are `0x…` hex.
// @upstream-comment 7
// /// Rows changed by a DML statement (`None` for queries).
// @upstream-comment 8
// /// More rows exist beyond the limit.
// @upstream-comment 9
// /// Until the server's first answer; the rest of `elapsed_ms` is fetching.
// @upstream-comment 10
// /// Cells of `rows` cut short by [`QueryResult::cap_cells`], in row order.
// @upstream-comment 11
// /// A cell of a [`QueryResult`] whose text was cut to a prefix.
// @upstream-comment 12
// /// Length of the whole value in UTF-16 code units (what a JavaScript string counts).
// @upstream-comment 13
// /// FNV-1a (32 bits) of the whole value's UTF-16 code units, each taken as one 16-bit step,
// @upstream-comment 14
// /// so a client that reads the value again can tell whether it is the one that was cut.
// @upstream-comment 15
// /// FNV-1a over UTF-16 code units, one step per unit (the same on the client: see `cutCells.ts`).
// @upstream-comment 16
// /// Cuts every cell longer than `limit` UTF-16 code units to its first `limit` (never inside a
// @upstream-comment 17
// /// surrogate pair) and lists it in `truncated`, so a page's size no longer depends on how
// @upstream-comment 18
// /// wide its values are. The full value is read again, one row at a time, when it is needed.
// @upstream-comment 19
// // A UTF-16 length never exceeds the UTF-8 one.
// @upstream-comment 20
// /// Session context belongs to the physical connection, including across pool checkouts.
// @upstream-comment 21
// // A pooler can silently discard startup options. Check before giving the startup script a connection.
// @upstream-comment 22
// // Keep an empty slot when a connection is discarded after cancellation or rollback failure.
// @upstream-comment 23
// // Preserve the single redirect supported by the previous pool adapter.
// @upstream-comment 24
// // Statements that `USE` another database must not move the pooled connection for good.
// @upstream-comment 25
// /// Some servers and proxies (e.g. Aliyun RDS for MySQL 5.6) advertise `CLIENT_DEPRECATE_EOF` but
// @upstream-comment 26
// /// still end result sets with legacy EOF packets, which sqlx then fails to read as OK packets.
// @upstream-comment 27
// /// A TLS handshake that failed, e.g. with a server limited to TLS 1.0/1.1. SSL mode Prefer means
// @upstream-comment 28
// /// TLS when it works, else a plain connection, as libpq's `sslmode=prefer` and MySQL clients'
// @upstream-comment 29
// /// PREFERRED do; sqlx only goes plain when the server offers no TLS, so such errors are retried.
// @upstream-comment 30
// // Wrong password: PostgreSQL 28P01, MySQL 1045 (SQLSTATE 28000).
// @upstream-comment 31
// // Wrong login: SQL Server 18456.
// @upstream-comment 32
// /// Tiberius requires TLS when a TLS backend is enabled. `trust_cert` only skips
// @upstream-comment 33
// /// certificate checks, so Disable has to turn encryption off.
// @upstream-comment 34
// /// Formats a proleptic Gregorian date given days since `0001-01-01`.
// @upstream-comment 35
// // Beyond ~9e11, money precision is limited by the driver's f64 decoding.
// @upstream-comment 36
// /// How [`cell`] shows a value whose bytes are not text.
// @upstream-comment 37
// /// Result grids: binary values as `0x…` hex.
// @upstream-comment 38
// /// Catalog queries: names and definitions, so bytes are read as UTF-8 whatever the
// @upstream-comment 39
// /// column's type (MySQL flags `utf8mb3_bin` catalog columns BINARY, and sends every
// @upstream-comment 40
// /// column as binary under `character_set_results = binary`).
// @upstream-comment 41
// /// Whether a value of type `ty` is binary data (see [`binary_type`]).
// @upstream-comment 42
// /// A BLOB / BINARY type that the driver does not read as text: MySQL flags text in a
// @upstream-comment 43
// /// binary collation (`utf8mb4_bin`) BINARY too, and only the `binary` collation is bytes.
// @upstream-comment 44
// /// Bytes as text: UTF-8, else hex (grids) or with invalid sequences replaced (catalog names).
// @upstream-comment 45
// /// The text of column `i` of `row`.
// @upstream-comment 46
// /// How far a statement's stream has been read: the columns seen so far, and the row that
// @upstream-comment 47
// /// showed more were coming, which the next read starts with.
// @upstream-comment 48
// /// Rows pulled from statement streams on this thread (tests count what paging reads).
// @upstream-comment 49
// /// Reads on from `stream`: past the next `skip` rows without decoding them, then keeping at
// @upstream-comment 50
// /// most `max` rows with their cells read as `mode`. `rows_affected` reads a command's count.
// @upstream-comment 51
// /// Streams the results of `$sql` on executor `$exec`, reading past the first `$skip`
// @upstream-comment 52
// /// rows without decoding them, then keeping at most `$max` rows with their cells read as `$mode`.
// @upstream-comment 53
// /// Columns, rows, rows affected, more rows beyond the limit, time of the first answer.
// @upstream-comment 54
// // Transaction control must be a batch: sp_executesql rejects a changed transaction count.
// @upstream-comment 55
// /// Like [`fetch!`] for SQL Server: the first `skip` rows are read past without decoding.
// @upstream-comment 56
// /// The server-side id of a connection (to cancel its statement from another one).
// @upstream-comment 57
// /// Whether the pages of `sql`'s result can be read by a cursor (see [`cursor`]): a query that
// @upstream-comment 58
// /// leaves the session as it was.
// @upstream-comment 59
// /// A [`QueryResult`] of what `fetched` read of `sql`, run since `started`.
// @upstream-comment 60
// // Session control, scripts and PostgreSQL set_config can invalidate the tracked context.
// @upstream-comment 61
// /// sqlx's handshake flags for `sql_mode`: with either enabled it sends
// @upstream-comment 62
// /// `SET sql_mode=(SELECT CONCAT(...))`, a non-constant subquery that MySQL-protocol
// @upstream-comment 63
// /// servers like StarRocks reject (#2452), so the StarRocks preset turns both off.
// @upstream-comment 64
// /// A MySQL `SET` value: numbers and keywords as they are, anything else quoted.
// @upstream-comment 65
// /// How the Options and Advanced tabs reach a connection.
// @upstream-comment 66
// /// PostgreSQL run-time parameters (startup `options`), SQLite pragmas.
// @upstream-comment 67
// /// Run on every new connection: MySQL session settings, then the startup script.
// @upstream-comment 68
// /// The keep-alive ping (Oracle needs a FROM clause).
// @upstream-comment 69
// /// Keep-alive: one cheap round trip on the session.
// @upstream-comment 70
// /// Opens a pool and one connection (so bad settings fail here).
// @upstream-comment 71
// // Runs the session statements (startup script…) on every new connection.
// @upstream-comment 72
// // Remove only the option supplied by the Read-only checkbox on a retry.
// @upstream-comment 73
// // Open once directly so authentication failures retain their database error.
// @upstream-comment 74
// /// Whether a later page of a result can be read from a cursor instead of by running the statement
// @upstream-comment 75
// /// again: the drivers whose rows stream from one connection that can wait for the next page.
// @upstream-comment 76
// // The target owns its backend until cancellation finishes; all regular pool slots may be busy.
// @upstream-comment 77
// // Never queue a late cancel after giving up the backend whose PID it names.
// @upstream-comment 78
// /// Runs `sql` (no row limit beyond `max`), for introspection: cells are text (see [`Cells::Text`]).
// @upstream-comment 79
// // Do not send a PID-based cancel once a pooler may have released this backend.
// @upstream-comment 80
// /// Runs one statement and keeps at most `max_rows` rows. Cancelling stops
// @upstream-comment 81
// /// the statement on the server (PostgreSQL, MySQL) and drops the connection.
// @upstream-comment 82
// /// [`execute`](Self::execute), reading past the first `skip` rows without keeping them
// @upstream-comment 83
// /// (a later page of a result: only that page is decoded and returned).
// @upstream-comment 84
// /// Runs `statements` in one transaction; each must change `expect_one`
// @upstream-comment 85
// /// row when flagged (table editor submits).
// @upstream-comment 86
// // A failed rollback must never return an open transaction to the pool.
// @upstream-comment 87
// // An open transaction must never return to the pool with the connection.
// @upstream-comment 88
// /// A connection taken out of a pool: for one statement, or held by a
// @upstream-comment 89
// /// manual-commit console across statements with its transaction open.
// @upstream-comment 90
// /// The shared session, and the schema this holder's statements run in.
// @upstream-comment 91
// // Applied with each statement, while it holds the shared session.
// @upstream-comment 92
// // MySQL cannot USE an absent database. Re-open with the original options.
// @upstream-comment 93
// /// Restore before a manual session returns its physical connection to the pool.
// @upstream-comment 94
// /// Runs a statement without results (`BEGIN`, `COMMIT`, `ROLLBACK`).
// @upstream-comment 95
// // Oracle transactions open implicitly.
// @upstream-comment 96
// /// Closes the connection instead of returning it to the pool (its statement was
// @upstream-comment 97
// /// interrupted; an open transaction is rolled back by the server).
// @upstream-comment 98
// /// Runs one statement on this connection (see [`Pool::execute`]); after a
// @upstream-comment 99
// /// cancellation the caller must [`discard`](Self::discard) it.
// @upstream-comment 100
// /// [`execute`](Self::execute), reading past the first `skip` rows without keeping them
// @upstream-comment 101
// /// (see [`Pool::execute_from`]).
// @upstream-comment 102
// // `$id`: the query naming the server process, `$kill`: how another connection stops it.
// @upstream-comment 103
// // Tiberius has no attention/cancel API; stop reading and discard the connection.
// @upstream-comment 104
// /// The statement opening a transaction.
// @upstream-comment 105
// // opens implicitly with autocommit off
// @upstream-comment 106
// // Fixed values: the client (`cutCells.ts`) computes the same hash to recognise a value it reads again.
// @upstream-comment 107
// // 4 units, 4 units (two pairs), 3 units in 6 bytes.
// @upstream-comment 108
// // "a😀b": units a=1, 😀=2, b=1. A cut inside the pair falls back to before it.
// @upstream-comment 109
// // What is kept is a prefix of the whole value, measured in UTF-16 units.
// @upstream-comment 110
// // What a server limited to old TLS versions gives: rustls's alert inside the I/O error.
// @upstream-comment 111
// // Unreachable servers, protocol errors and wrong passwords keep their error.
// @upstream-comment 112
// // MySQL and its other wire-compatible presets keep sqlx's defaults.
// @upstream-comment 113
// // (type name as the driver reports it, the driver reads it as text, binary)
// @upstream-comment 114
// // MySQL catalog columns (`utf8mb3_bin`) and `utf8mb4_bin` text: flagged BINARY.
// @upstream-comment 115
// // `oi_数据` as MySQL sends it under `character_set_results = binary`.
// END UPSTREAM COMMENT AUDIT
