module dbclickhouse

import dbconn
import sync.arc

const select_one = 'SELECT 1'
const select_readonly = "SELECT getSetting('readonly')"

pub const format = 'JSONCompactEachRowWithNamesAndTypes'
pub const default_read_timeout = u64(600)
pub const session_lost = 'ClickHouse HTTP session expired or is missing on this node (code 372). Reconnect to start a new session. Behind a load balancer, use one node or session affinity, or set use_http_session=false in Advanced for independent queries.'

pub struct ConsoleId implements IClone {
pub:
	window string
	path   string
}

pub struct Session implements IClone {
pub mut:
	id               string
	initialized      bool
	strict_read_only bool
}

struct SessionValue implements IClone {
mut:
	present bool
	value   Session
}

struct SlotState implements Drop {
	value chan SessionValue
}

fn (mut s SlotState) drop() {
	value := <-s.value
	drop_owned(value)
	s.value.close()
}

struct SessionSlot implements IClone, Drop {
	owner arc.Arc[SlotState]
}

fn new_session_slot() SessionSlot {
	cell := chan SessionValue{cap: 1}
	cell <- SessionValue{}
	return SessionSlot{ owner: arc.new(SlotState{ value: cell }) }
}

fn (s &SessionSlot) clone() SessionSlot { return SessionSlot{ owner: s.owner.clone() } }

fn (mut s SessionSlot) drop() { s.owner.drop() }

struct ConsoleSession implements IClone {
	key  ConsoleId
	slot SessionSlot
}

struct ConsoleSlots {
mut:
	entries []ConsoleSession
}

struct State implements Drop {
	client             chan []Client
	endpoint           string
	user               string
	password           string
	database           string
	settings           []dbconn.Parameter
	read_only          bool
	connect_timeout    u64
	read_timeout       u64
	startup_statements []string
	use_http_session   bool
	session            SessionSlot
	console_sessions   chan ConsoleSlots
	closed             dbconn.CancellationToken
	services           Services
}

fn (mut s State) drop() {
	s.closed.cancel()
	clients := <-s.client
	drop_owned(clients)
	s.client.close()
	consoles := <-s.console_sessions
	drop_owned(consoles)
	s.console_sessions.close()
	s.session.drop()
	s.closed.drop()
	s.services.drop()
	drop_owned(s.endpoint)
	drop_owned(s.user)
	drop_owned(s.password)
	drop_owned(s.database)
	drop_owned(s.settings)
	drop_owned(s.startup_statements)
}

pub struct ClickhousePool implements IClone, Drop {
	state arc.Arc[State]
}

pub fn (p &ClickhousePool) clone() ClickhousePool {
	return ClickhousePool{ state: p.state.clone() }
}

pub fn (mut p ClickhousePool) drop() { p.state.drop() }

pub struct DecodedResult implements IClone {
pub:
	columns  []dbconn.ResultColumn
	rows     [][]dbconn.Cell
	has_more bool
}

struct TextOption implements IClone {
	present bool
	value   string
}

pub fn transaction_error() IError {
	return dbconn.failure(.invalid_input, 'ClickHouse HTTP does not support SQL transactions; use auto-commit and run writes directly')
}

fn invalid(message string) IError { return dbconn.failure(.invalid_input, message) }

fn protocol(message string) IError { return dbconn.failure(.protocol, message) }

fn error_kind(err &IError) dbconn.ErrorKind {
	if err is dbconn.DbError { return err.kind }
	return .io
}
