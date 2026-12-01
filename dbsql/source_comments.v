// Preserved comments from crates/ide-db/src/sql.rs at 37e2e250e935cbf0f8db9d00535bae027d5045f3.
// Source declarations and their implementations are indexed in translation.json.
module dbsql

// BEGIN UPSTREAM COMMENT AUDIT
// @upstream-comment 1
// //! SQL text generation per dialect: quoting, introspection queries, table
// @upstream-comment 2
// //! pages and row edits. Pure functions, so they are unit-tested without a server.
// @upstream-comment 3
// /// PostgreSQL databases one can connect to; template databases only with `templates`.
// @upstream-comment 4
// /// Databases of managed services that their users cannot use (hidden unless connected to).
// @upstream-comment 5
// /// Databases available to this login; offline/restoring databases cannot be selected.
// @upstream-comment 6
// // `information_schema.schemata` lists only owned schemas before PostgreSQL 10 (and on servers
// @upstream-comment 7
// // built on such a core): a read-only account would see none. Any schema it may use is listed.
// @upstream-comment 8
// /// Rows: `name, kind, comment` where kind is `table`, `view` or `materialized view`.
// @upstream-comment 9
// /// A Snowflake column type with its size, from `information_schema.columns`.
// @upstream-comment 10
// /// Rows: `name, type, nullable (YES/NO or 0/1), default, is_pk (0/1)`, and the column's
// @upstream-comment 11
// /// comment on the engines that keep one (PostgreSQL, MySQL, Oracle, ClickHouse).
// @upstream-comment 12
// /// One row, one column: the table's comment (`NULL` or empty for none). `None` for the
// @upstream-comment 13
// /// engines whose comments the IDE doesn't read here (Snowflake reads it with `SHOW`).
// @upstream-comment 14
// // A view's `table_comment` is the word `VIEW`.
// @upstream-comment 15
// /// One row: `owner, tablespace, access method, storage options (name=value per line),
// @upstream-comment 16
// /// partition key, persistence (p/u/t)` of a table. `None` for the engines whose tables have none
// @upstream-comment 17
// /// of these the IDE reads (all but PostgreSQL).
// @upstream-comment 18
// // `reltablespace` 0 is the database's default tablespace; the TOAST table's options are
// @upstream-comment 19
// // set as `toast.name`.
// @upstream-comment 20
// /// Rows: `index name, unique (0/1), column, key` (one row per indexed column, in order); `key` is
// @upstream-comment 21
// /// `p` for the primary key's index, `u` for a unique constraint's, NULL otherwise (ClickHouse: absent).
// @upstream-comment 22
// // Key columns are paired from one series up to `max_index_keys` (the server's INDEX_MAX_KEYS, the
// @upstream-comment 23
// // most columns an index or key has): unlike a series per catalog row, it lets the planner find the
// @upstream-comment 24
// // table's rows through the catalog's index first.
// @upstream-comment 25
// /// Which schemas a [`completion_columns`] query reads.
// @upstream-comment 26
// /// Every non-system schema, capped at [`COMPLETION_ROW_CAP`] rows.
// @upstream-comment 27
// /// One schema, in full.
// @upstream-comment 28
// /// Every non-system schema but this one, capped at [`COMPLETION_ROW_CAP`] rows.
// @upstream-comment 29
// /// Rows a [`CompletionScope::All`] or [`CompletionScope::Except`] query returns at most.
// @upstream-comment 30
// /// Rows: `schema, table, kind (table/view), column, type, nullable (YES/NO), is_pk (0/1), has_default (0/1)`
// @upstream-comment 31
// /// for SQL completion, grouped by table in column order.
// @upstream-comment 32
// /// Rows: `schema, table, constraint, column, ref schema, ref table, ref column`
// @upstream-comment 33
// /// (one row per column pair, in key order). SQLite leaves the ref column NULL
// @upstream-comment 34
// /// when the key references the primary key implicitly.
// @upstream-comment 35
// /// [`foreign_keys`] rows of one table.
// @upstream-comment 36
// /// The schema unqualified names resolve to (`None`: always `main`).
// @upstream-comment 37
// // The login's default schema; the database is the console's target (IDEA's `database.schema`).
// @upstream-comment 38
// /// The statement that makes unqualified names resolve in `schema` on the
// @upstream-comment 39
// /// connection that runs it (a query console's active schema; `None`: the driver
// @upstream-comment 40
// /// has no schema to switch — SQLite's `main`, ClickHouse's `USE` differs, and SQL Server
// @upstream-comment 41
// /// cannot change a session's default schema, so its console schema only scopes resolution).
// @upstream-comment 42
// /// One page of a table: `limit + 1` rows so the caller knows whether more exist.
// @upstream-comment 43
// /// `None` is SQL NULL.
// @upstream-comment 44
// /// A pending change of the table editor. `key` identifies the row: its primary
// @upstream-comment 45
// /// key columns with their original values.
// @upstream-comment 46
// /// The DML statement for `edit`. Values are written as quoted literals, which
// @upstream-comment 47
// /// every supported database coerces to the column type.
// @upstream-comment 48
// // Oracle has no DEFAULT VALUES; without columns there is nothing to insert.
// @upstream-comment 49
// /// Rows: `sql` — the statements that created a SQLite table or view, then its indexes and triggers.
// @upstream-comment 50
// /// Rows: `oid, relkind, owner, comment` of a PostgreSQL relation.
// @upstream-comment 51
// /// Rows: `name, type, not null (0/1), default, comment` of relation `oid`.
// @upstream-comment 52
// /// Rows: `name, definition` of the constraints of relation `oid` (primary key first).
// @upstream-comment 53
// /// Rows: `CREATE INDEX …` of relation `oid`, except the indexes behind constraints.
// @upstream-comment 54
// /// Rows: `grantee` (`PUBLIC` for everyone), privileges (`insert, select`), grantable (0/1) of
// @upstream-comment 55
// /// the privileges relation `oid` grants beyond its owner's. A relation whose ACL was never
// @upstream-comment 56
// /// changed (`relacl` null) grants none.
// @upstream-comment 57
// /// Rows: `CREATE TRIGGER …` of the user triggers of relation `oid`.
// @upstream-comment 58
// /// Rows: `name, timing, events` of the triggers of a table (SQLite: `name, sql`).
// @upstream-comment 59
// /// `grantee, grantor, privilege, grantable` rows of `table`'s object privileges, for the
// @upstream-comment 60
// /// engines whose catalog keeps them per table: PostgreSQL's ACL (its implicit owner
// @upstream-comment 61
// /// privileges when `relacl` is null) and MySQL's `TABLE_PRIVILEGES` (no grantor). `None`
// @upstream-comment 62
// /// for the other engines, which then run no query.
// @upstream-comment 63
// /// `before`, `insert` of SQLite's `CREATE TRIGGER name BEFORE INSERT ON …` (its catalog keeps only the text).
// @upstream-comment 64
// /// PostgreSQL catalog query `sql` of this module for servers whose catalog predates a column
// @upstream-comment 65
// /// it reads: PostgreSQL before 11 (`prokind`), and the servers built on an older PostgreSQL
// @upstream-comment 66
// /// (openGauss, GaussDB). `None` when it reads none.
// @upstream-comment 67
// // Table access methods (PostgreSQL 12) and partitioned tables (10).
// @upstream-comment 68
// /// Rows: `name, kind (function/procedure), arguments, result` of a schema's routines (none in SQLite).
// @upstream-comment 69
// // Functions of extensions are left out, as in IDEA.
// @upstream-comment 70
// /// Rows: `name` of a schema's packages (Oracle only; their procedures and functions are not
// @upstream-comment 71
// /// listed separately, as in IDEA).
// @upstream-comment 72
// /// The statement reading a package's specification (`body` false) or body as DDL.
// @upstream-comment 73
// /// Rows: `name, data type` of a schema's sequences (PostgreSQL, Oracle).
// @upstream-comment 74
// // Every sequence is numeric; ALL_SEQUENCES has no data_type column before 18c.
// @upstream-comment 75
// /// The statement reading the definition of a routine (a row per overload), trigger
// @upstream-comment 76
// /// or sequence, and the column that holds it.
// @upstream-comment 77
// /// A column of [`postgres_table_ddl`].
// @upstream-comment 78
// /// What [`postgres_table_ddl`] adds after `create table` so the script rebuilds the table.
// @upstream-comment 79
// /// `grantee` (`PUBLIC` for everyone), privileges (`insert, select`), with grant option.
// @upstream-comment 80
// /// `CREATE TRIGGER …` statements.
// @upstream-comment 81
// /// `create table` of a PostgreSQL table from its catalog (the server has no `SHOW CREATE`).
// @upstream-comment 82
// // The order a script runs in: comments, owner and privileges, then indexes and triggers.
// @upstream-comment 83
// // Completion (the hover card of a table or column) carries them too, as the ninth field.
// @upstream-comment 84
// /// Under a case-sensitive or binary collation, catalog names only resolve as declared:
// @upstream-comment 85
// /// `INFORMATION_SCHEMA` views and their columns in upper case, `sys` views in lower case.
// @upstream-comment 86
// // Single-schema (SQLite) and not-yet-supported drivers: no dropdown, no switch.
// @upstream-comment 87
// // #6118: 5,000+ tables in one Oracle schema overflowed the shared cap, so tables
// @upstream-comment 88
// // sorting last had no columns.
// @upstream-comment 89
// // Neither LATERAL (9.3), WITH ORDINALITY (9.4) nor attidentity (10) in any metadata query:
// @upstream-comment 90
// // openGauss / GaussDB parse 9.2's grammar and catalog. `prokind` (11) has its legacy rerun.
// END UPSTREAM COMMENT AUDIT
