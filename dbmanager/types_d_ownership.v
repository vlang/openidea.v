module dbmanager

import dbsql

pub type DbDriver = dbsql.DbDriver
pub type DbObjectKind = dbsql.DbObjectKind
pub type DbRowEdit = dbsql.DbRowEdit
pub type SortKey = dbsql.SortKey
pub type CellValue = dbsql.CellValue

pub enum DbTableKind {
	table
	view
	materialized_view
}

pub enum DbKeyKind {
	primary
	unique
}

pub enum DbPersistence {
	permanent
	unlogged
	temporary
}

pub struct TriggerInfo implements IClone {
pub mut:
	name   string
	timing string
	events string
}

pub struct RoutineInfo implements IClone {
pub mut:
	name      string
	kind      DbObjectKind
	arguments string
	returns   ?string
}

pub struct SequenceInfo implements IClone {
pub mut:
	name      string
	data_type string
}

pub struct PackageInfo implements IClone {
pub mut:
	name string
}

pub struct SchemaObjects implements IClone {
pub mut:
	routines  []RoutineInfo
	packages  []PackageInfo
	sequences []SequenceInfo
	others    []SchemaObject
}

pub struct SchemaObject implements IClone {
pub mut:
	kind   string
	name   string
	detail string
}

pub struct TableInfo implements IClone {
pub mut:
	name    string
	kind    DbTableKind
	comment ?string
}

pub struct ColumnInfo implements IClone {
pub mut:
	name          string
	data_type     string
	nullable      bool
	default_value ?string
	primary_key   bool
	comment       ?string
}

pub struct IndexInfo implements IClone {
pub mut:
	name    string
	unique  bool
	columns []string
	key     ?DbKeyKind
}

pub struct TableDetails implements IClone {
pub mut:
	comment         ?string
	columns         []ColumnInfo
	indexes         []IndexInfo
	foreign_keys    []ForeignKey
	triggers        []TriggerInfo
	owner           ?string
	tablespace      ?string
	access_method   ?string
	storage_options ?[]StorageOption
	partitioning    ?string
	persistence     ?DbPersistence
}

pub struct TableGrant implements IClone {
pub mut:
	grantee   string
	grantor   ?string
	privilege string
	grantable bool
}

pub struct CompletionColumn implements IClone {
pub mut:
	name        string
	data_type   string
	nullable    bool
	primary_key bool
	has_default bool
	comment     ?string
}

pub struct CompletionTable implements IClone {
pub mut:
	schema  string
	name    string
	kind    DbTableKind
	columns []CompletionColumn
}

pub struct ForeignKey implements IClone {
pub mut:
	schema      string
	table       string
	columns     []string
	ref_schema  string
	ref_table   string
	ref_columns []string
}

pub struct CompletionModel implements IClone {
pub mut:
	default_schema string
	tables         []CompletionTable
	foreign_keys   []ForeignKey
}

pub struct TablePage implements IClone {
pub mut:
	result  QueryResult
	details TableDetails
	offset  f64
}

pub struct SessionContext implements IClone {
pub mut:
	warehouse  string
	role       string
	warehouses []string
	roles      []string
}

pub struct Databases implements IClone {
pub mut:
	current string
	names   []string
}

pub struct StorageOption implements IClone {
pub:
	name  string
	value string
}
