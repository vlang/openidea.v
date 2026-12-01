// Preserved comments from crates/ide-db/src/lib.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module dbmanager

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! Database tools: data sources ([`source`]), connections and statement
// @upstream-comment 2
// //! execution ([`conn`]), introspection, table data paging / editing ([`sql`])
// @upstream-comment 3
// //! and statement splitting ([`split`]), for SQLite, PostgreSQL and MySQL/MariaDB.
// @upstream-comment 4
// /// Schema objects other than tables and columns (Go to DDL, Drop).
// @upstream-comment 5
// /// `before`, `after`, `instead of`.
// @upstream-comment 6
// /// `insert`, `update or delete`…
// @upstream-comment 7
// /// `Function` or `Procedure`.
// @upstream-comment 8
// /// Result type of a function.
// @upstream-comment 9
// /// An Oracle package (its procedures and functions are not listed separately).
// @upstream-comment 10
// /// A schema's routines (procedures and functions), packages and sequences.
// @upstream-comment 11
// /// Objects of kinds only some databases have (Snowflake stages, streams, tasks…).
// @upstream-comment 12
// /// A schema object the tree lists by name under a folder of its kind.
// @upstream-comment 13
// /// `stage`, `stream`, `task`, `pipe`, `fileFormat`.
// @upstream-comment 14
// /// What the list says about it (a stage's type, a stream's table, a task's schedule).
// @upstream-comment 15
// /// The table's or view's comment; `None` when it has none, or the engine keeps no comments.
// @upstream-comment 16
// /// `None` when it has none, or the engine keeps no comments.
// @upstream-comment 17
// /// The key this index enforces; such an index is dropped with its constraint, not `drop index`.
// @upstream-comment 18
// /// `None` for a plain index, and on engines that don't tell.
// @upstream-comment 19
// /// A table key backed by an index.
// @upstream-comment 20
// /// The [`sql::indexes`] key column: `p` (primary key), `u` (unique constraint).
// @upstream-comment 21
// /// The table's comment; `None` when it has none, or the engine keeps no comments.
// @upstream-comment 22
// /// The role owning the table (PostgreSQL); `None` where the schema owns its tables.
// @upstream-comment 23
// /// The table's tablespace, the database's default one when it names none (PostgreSQL).
// @upstream-comment 24
// /// The table access method (PostgreSQL's `heap`, …); `None` for a partitioned table, and on
// @upstream-comment 25
// /// the engines without one.
// @upstream-comment 26
// /// The storage parameters set on the table, as `(name, value)`: PostgreSQL's reloptions,
// @upstream-comment 27
// /// its TOAST table's prefixed `toast.`. `None` on the engines without any.
// @upstream-comment 28
// /// The partition key (`RANGE (created)`); `None` when the table isn't partitioned.
// @upstream-comment 29
// /// Whether the table is logged, unlogged or temporary (PostgreSQL).
// @upstream-comment 30
// /// Whether a table's changes are written to the write-ahead log, and whether it outlives the session.
// @upstream-comment 31
// /// PostgreSQL's `pg_class.relpersistence`.
// @upstream-comment 32
// /// One object privilege on a table: `grantee` may run `privilege` (`SELECT`, …), granted
// @upstream-comment 33
// /// by `grantor` (unknown on MySQL), and may grant it on when `grantable`.
// @upstream-comment 34
// /// Has a default (or is generated): optional in INSERT.
// @upstream-comment 35
// /// The column's comment; `None` when it has none, or the engine keeps no comments.
// @upstream-comment 36
// /// `schema.table (columns) REFERENCES ref_schema.ref_table (ref_columns)`.
// @upstream-comment 37
// /// The schema model SQL completion and resolution work from.
// @upstream-comment 38
// /// Schema unqualified names resolve to.
// @upstream-comment 39
// /// What a Snowflake session computes with and acts as, and what it may switch to.
// @upstream-comment 40
// /// Empty: no warehouse is in use.
// @upstream-comment 41
// /// The database the data source connects to (its setting, or the server default).
// @upstream-comment 42
// /// Connections of one project's data sources, keyed by connection target (see [`split_target`]).
// @upstream-comment 43
// /// App-wide SSH connections and host-key trust.
// @upstream-comment 44
// /// Directory of the global data sources and their saved passwords ([`DbManager::with_global_sources`]).
// @upstream-comment 45
// /// What introspection read of each data source, kept between runs.
// @upstream-comment 46
// /// Records executed statements in the history off the async threads, in order.
// @upstream-comment 47
// /// Passwords entered this session (not saved, or not yet), by credential key.
// @upstream-comment 48
// /// Manual-commit data sources, each with the connection of its open
// @upstream-comment 49
// /// transaction (taken by the first statement after a commit / rollback).
// @upstream-comment 50
// /// Result pages read on from where the previous page stopped, not by running the statement again.
// @upstream-comment 51
// /// The data sources as last read from disk, for [`DbManager::reconcile_sources`]
// @upstream-comment 52
// /// (`None` until [`DbManager::watch_sources`]).
// @upstream-comment 53
// /// A SQL editor's connection identity within the owning project's lifetime.
// @upstream-comment 54
// /// Completion columns of the default schema, which are read without the shared cap.
// @upstream-comment 55
// /// Rows of catalog query `q`, run again as [`sql::postgres_legacy`] when a PostgreSQL server's
// @upstream-comment 56
// /// catalog lacks a column it reads (openGauss, PostgreSQL 9).
// @upstream-comment 57
// /// One [`sql::table_properties`] row into `details`.
// @upstream-comment 58
// /// Groups [`sql::foreign_keys`] rows into keys; a missing ref column (SQLite's
// @upstream-comment 59
// /// implicit primary key reference) takes the referenced table's primary key.
// @upstream-comment 60
// // Resolved by the caller (or dropped) when there is no table list.
// @upstream-comment 61
// /// Connection target: a data source id (its configured database), or
// @upstream-comment 62
// /// `<id>:<database>` for another database of the same server. Data source ids
// @upstream-comment 63
// /// never contain `:`.
// @upstream-comment 64
// /// Snowflake is HTTPS to a named host: a tunnel's local end cannot pass its certificate check.
// @upstream-comment 65
// /// The database host and port the SSH host forwards to.
// @upstream-comment 66
// // List empty schemas too and put all schema names before the bounded table rows.
// @upstream-comment 67
// /// Says which leg failed when the database is unreachable from the SSH host.
// @upstream-comment 68
// /// Options › Run keep-alive query: pings the pool until it is closed or dropped
// @upstream-comment 69
// /// (a dropped SSH tunnel or an idle-killing proxy stays alive meanwhile).
// @upstream-comment 70
// /// Rolls back a session's transaction and releases its connection.
// @upstream-comment 71
// /// `passwords` / `history` are the app-wide files of saved passwords
// @upstream-comment 72
// /// ([`SecretStore`]) and query history ([`HistoryStore`]).
// @upstream-comment 73
// // Beside the query history, in the app data directory.
// @upstream-comment 74
// /// Also lists the global data sources stored in `dir` (the app data directory).
// @upstream-comment 75
// /// The project's data sources, then the global ones (a project one wins on the same id).
// @upstream-comment 76
// /// Where the saved passwords of data source `id` live: app-wide for a global one.
// @upstream-comment 77
// /// The connection settings of target `target` ([`DataSource::resolved`]), with
// @upstream-comment 78
// /// its database for `<id>:<database>`.
// @upstream-comment 79
// /// Saves the data source list, preserving connections when only visibility rules change.
// @upstream-comment 80
// /// Global ones (`global`) go to the app-wide list, the others to the project's.
// @upstream-comment 81
// // Retain the credential scope even when URL-only settings supplied the old authenticator.
// @upstream-comment 82
// // Rewritten only when it changes: other projects' windows edit the same file.
// @upstream-comment 83
// // Made global or project-level: its saved passwords move along.
// @upstream-comment 84
// // Our own write is not reported as an edit on disk.
// @upstream-comment 85
// /// Updates one scope of a source's visibility against its latest saved rules.
// @upstream-comment 86
// /// Watches the data source files (the project's and the global one) for edits made
// @upstream-comment 87
// /// outside the IDE; `on_change` runs on a background thread once they settle, and
// @upstream-comment 88
// /// should call [`DbManager::reconcile_sources`]. Stops when the result is dropped.
// @upstream-comment 89
// /// Re-reads the data sources after their files changed on disk and closes affected
// @upstream-comment 90
// /// connections as on [`DbManager::save_sources`] (saved passwords stay, the source
// @upstream-comment 91
// /// may come back). Returns whether the list the tree
// @upstream-comment 92
// /// shows changed, or the files no longer parse (the tree reports the error).
// @upstream-comment 93
// /// Remembers `password` for the session, and in the saved passwords when
// @upstream-comment 94
// /// the data source saves passwords (`None` forgets it).
// @upstream-comment 95
// /// [`DbManager::set_password`] for the SSH password / key passphrase.
// @upstream-comment 96
// /// A data source using an SSH configuration sets that configuration's secret.
// @upstream-comment 97
// // The session copy still works; the user is asked again next time.
// @upstream-comment 98
// // The OS may wait for the user to unlock the credential store. A cancelled connection
// @upstream-comment 99
// // must be able to stop waiting without starting its helper when the prompt is answered.
// @upstream-comment 100
// /// Trusts the host key that failed the last connection of `id` (adds it to `known_hosts`).
// @upstream-comment 101
// /// Key of the unknown host keys of data source `id`'s own SSH settings.
// @upstream-comment 102
// /// How the SSH host of `ssh` is shown in errors.
// @upstream-comment 103
// /// The SSH session the tunnel of `source` goes through: its shared SSH configuration's, or one
// @upstream-comment 104
// /// opened with the settings typed in the data source.
// @upstream-comment 105
// /// Data Source › SSH/SSL › Test SSH Tunnel: logs in to the SSH host and checks that it reaches
// @upstream-comment 106
// /// the database host and port, without logging in to the database.
// @upstream-comment 107
// /// Connects with `source` as given (not necessarily saved): Test Connection.
// @upstream-comment 108
// // On the session the login opened: metadata has its own, which would sign in again.
// @upstream-comment 109
// /// Runs `job` with the client tool at `executable` against target `id`, connected like the
// @upstream-comment 110
// /// data source (through its SSH tunnel, with its SSL settings and password), until it exits
// @upstream-comment 111
// /// or `cancel` fires. Connects first, so a missing password fails the way it does for a
// @upstream-comment 112
// /// console. Returns the exit code.
// @upstream-comment 113
// // Keep the same route as the connected pool for the entire tool invocation.
// @upstream-comment 114
// // libpq gives PGHOSTADDR precedence over --host when choosing the TCP peer.
// @upstream-comment 115
// /// The command [`DbManager::run_tool`] would run, for the dialogs' preview: the data source's
// @upstream-comment 116
// /// own host and port (not a tunnel's local end), and no password.
// @upstream-comment 117
// /// The PostgreSQL server's `server_version_num` (`150013` for 15.13).
// @upstream-comment 118
// /// Creates a database on the server of data source `id` by running `statement` on the data
// @upstream-comment 119
// /// source's own database, after closing the IDE's connections to `template`, the database
// @upstream-comment 120
// /// the server copies (PostgreSQL and SQL Server refuse to copy one that has sessions).
// @upstream-comment 121
// /// Drops `database` of the server of data source `id` by running `statement` on the data
// @upstream-comment 122
// /// source's own database, after closing the IDE's connections to `database`.
// @upstream-comment 123
// /// Refuses the database the data source connects to and read-only data sources.
// @upstream-comment 124
// /// What databases this data source can see, including DuckDB's live attachments.
// @upstream-comment 125
// // `SHOW` needs no running warehouse and lists what the role may see. Columns: created_on, name…
// @upstream-comment 126
// /// The schemas of `database` with their tables and views for qualified SQL completion.
// @upstream-comment 127
// /// Snowflake's result is also saved ([`DbManager::saved_catalog`]) for the next run.
// @upstream-comment 128
// // Completion still has it for this run.
// @upstream-comment 129
// /// What earlier introspection of data source `id` saved (`None`: never introspected).
// @upstream-comment 130
// /// Read from disk: the data source is not connected to.
// @upstream-comment 131
// /// Drops the saved databases of data source `id` that are not in `databases` any more.
// @upstream-comment 132
// /// Credential key of the single sign-on ID token of data source `id`.
// @upstream-comment 133
// /// Hands the saved single sign-on token of `source` to the driver, so it signs in without the browser.
// @upstream-comment 134
// /// Keeps the token the last sign-in of `source` left in the credential store (or forgets a refused one).
// @upstream-comment 135
// /// The warehouse and role of the session of data source `id` (Snowflake), and its choices.
// @upstream-comment 136
// /// Every schema (the Schemas tab picks the ones the tree shows); system schemas
// @upstream-comment 137
// /// only with [`DbIntrospection::show_system`].
// @upstream-comment 138
// // SQLite keys that reference the primary key implicitly: look it up.
// @upstream-comment 139
// /// The object privileges granted on `table`; empty, without a query, on the engines
// @upstream-comment 140
// /// [`sql::table_grants`] doesn't cover.
// @upstream-comment 141
// /// The routines and sequences of `schema`.
// @upstream-comment 142
// /// The definition of a routine (every overload), package (spec and body), trigger or sequence.
// @upstream-comment 143
// // A spec-only package has no body: the spec alone still opens.
// @upstream-comment 144
// /// The DDL of table or view `name`: SQLite's stored statements, MySQL's
// @upstream-comment 145
// /// `SHOW CREATE`, PostgreSQL's generated from the catalog.
// @upstream-comment 146
// // Views answer to their own object type on some accounts.
// @upstream-comment 147
// // The default schema is read in full: under a shared row cap, a schema with many
// @upstream-comment 148
// // tables lost the columns of the tables sorting last (#6118). Other schemas share the cap.
// @upstream-comment 149
// // Foreign keys are a nicety (JOIN completion): a server that refuses the catalog query still completes.
// @upstream-comment 150
// /// Runs `statement` on `id` (in its open transaction in manual-commit mode),
// @upstream-comment 151
// /// recording it in the data source's query history.
// @upstream-comment 152
// /// Refuses transaction control anywhere in a guarded console script before running its first statement.
// @upstream-comment 153
// /// [`execute`](Self::execute), reading past the first `skip` rows without keeping
// @upstream-comment 154
// /// them: a later page of a result, where only that page is decoded and returned.
// @upstream-comment 155
// /// `schema` is a query console's active context: the connection that runs the
// @upstream-comment 156
// /// statement is put in it first, so unqualified names resolve there.
// @upstream-comment 157
// /// Executes in the originating editor's transaction or session when supported by the driver.
// @upstream-comment 158
// /// Row number `row` (from 0) of the result of `statement`, whole: what a page shows cut
// @upstream-comment 159
// /// short. It leaves the cursor of the result's pages where it stands, and is not recorded
// @upstream-comment 160
// /// in the history (the statement already was).
// @upstream-comment 161
// /// Closes the cursor that reads the pages of `statement` on `id` (its result tab was closed).
// @upstream-comment 162
// /// The query history of data source `id`, newest first.
// @upstream-comment 163
// /// Forgets statements of the query history of `id` (all of them for `None`).
// @upstream-comment 164
// /// The execution plan of `statement` (explained, not run), in the console's
// @upstream-comment 165
// /// active `schema` when it has one.
// @upstream-comment 166
// // The driver can execute a whole script. Have DuckDB count its statements before prefixing EXPLAIN.
// @upstream-comment 167
// // EXPLAIN PLAN writes PLAN_TABLE; the plan is read (and cleaned up) separately.
// @upstream-comment 168
// /// `paging`: whether the page may continue a cursor of `statement` (see `conn::cursor`).
// @upstream-comment 169
// // A cursor's open statement could keep this one waiting (a lock), and would show data from before it.
// @upstream-comment 170
// // Like `Pool::execute_from`, with the schema applied to the connection first.
// @upstream-comment 171
// /// Switches `id` between auto-commit and manual commit. Leaving manual
// @upstream-comment 172
// /// mode rolls back what was not committed.
// @upstream-comment 173
// /// Commits (or rolls back) the open transaction of a manual-commit data source.
// @upstream-comment 174
// /// Changes manual-commit mode for one PostgreSQL console. Returns whether it opened a new mode entry.
// @upstream-comment 175
// /// Commits or rolls back work held by this PostgreSQL console.
// @upstream-comment 176
// /// Applies the table editor's pending changes in one transaction.
// @upstream-comment 177
// // Test Connection can use the JDBC draft before the user saves it.
// @upstream-comment 178
// // Made global: listed in the other project too, with its saved password.
// @upstream-comment 179
// // Made project-level again: gone from the other project, the password stays with it.
// END UPSTREAM COMMENT AUDIT
