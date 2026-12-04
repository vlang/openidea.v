module dbclickhouse

import dbconn
import sync.arc
import time
import rand

// reqwest and ide_core proxy/TLS primitives. Contexts are retained by Arc owners;
// request/client numeric identities never replace an explicit backing owner.
pub interface TransportContext {
	description() string
}

pub struct MissingTransportContext {}

pub fn (_ MissingTransportContext) description() string {
	return 'unconfigured ClickHouse HTTP transport'
}

pub struct ClientConfig implements IClone {
pub:
	connect_timeout_secs     u64
	read_timeout_secs        u64
	max_idle_per_host        int = 4
	follow_redirects         bool
	user_agent               string = 'OpenIDEA'
	ca_pem                   []u8
	identity_pem             []u8
	custom_ca_only           bool
	accept_invalid_hostnames bool
	use_application_proxy    bool = true
}

pub struct Header implements IClone {
pub:
	name  string
	value string
}

pub struct Request implements IClone {
pub mut:
	endpoint           string
	user               string
	password           string
	content_type       string
	params             []dbconn.Parameter
	body               string
	total_timeout_secs u64
}

pub enum EventKind {
	pending
	connected
	headers
	chunk
	done
	failed
}

pub struct HttpFailure implements IError, IClone {
pub:
	timed_out           bool
	connect             bool
	message_without_url string
	sources             []string
}

pub fn (e &HttpFailure) msg() string { return e.message_without_url.clone() }

pub fn (e &HttpFailure) code() int { return if e.timed_out { 1 } else { 0 } }

pub struct TransportEvent implements IClone {
pub:
	kind    EventKind
	status  u16 = 200
	headers []Header
	bytes   []u8
	failure HttpFailure
}

// poll must be bounded/nonblocking. It reports connection establishment,
// complete response headers, each received body chunk, EOF, or a structured
// URL-free transport error. Timers and cancellation remain in native V below.
pub struct Dependencies {
pub:
	context           TransportContext                            = MissingTransportContext{}
	parse_endpoint    fn (&TransportContext, &string) !string     = missing_endpoint
	validate_ca       fn (&TransportContext, &[]u8) !int          = missing_ca
	validate_identity fn (&TransportContext, &[]u8) !             = missing_identity
	expand_path       fn (&TransportContext, &string) !string     = missing_expand
	client_open       fn (&TransportContext, &ClientConfig) !u64  = missing_open
	client_close      fn (&TransportContext, u64)                 = missing_close
	request_open      fn (&TransportContext, u64, &Request) !u64  = missing_request
	request_poll      fn (&TransportContext, u64) !TransportEvent = missing_poll
	request_close     fn (&TransportContext, u64)                 = missing_close
	now               fn (&TransportContext) i64                  = native_now
	pause             fn (&TransportContext)                      = native_pause
	query_id          fn (&TransportContext) string               = native_uuid
}

struct DependencyCell {
	value Dependencies
}

pub struct Services implements IClone, Drop {
	owner arc.Arc[DependencyCell]
}

pub fn services(dependencies Dependencies) Services {
	return Services{ owner: arc.new(DependencyCell{ value: dependencies }) }
}

pub fn (s &Services) clone() Services { return Services{ owner: s.owner.clone() } }

pub fn (mut s Services) drop() { s.owner.drop() }

fn (s &Services) deps() &Dependencies { return &s.owner.get().value }

fn native_now(_ &TransportContext) i64 { return time.sys_mono_now() }

fn native_pause(_ &TransportContext) { time.sleep(time.millisecond) }

fn native_uuid(_ &TransportContext) string { return rand.uuid_v4() }

fn missing_endpoint(_ &TransportContext, _ &string) !string {
	return dbconn.failure(.unavailable, 'reqwest URL parser adapter is unavailable')
}

fn missing_ca(_ &TransportContext, _ &[]u8) !int {
	return dbconn.failure(.unavailable, 'reqwest CA certificate parser adapter is unavailable')
}

fn missing_identity(_ &TransportContext, _ &[]u8) ! {
	return dbconn.failure(.unavailable, 'reqwest client TLS identity parser adapter is unavailable')
}

fn missing_expand(_ &TransportContext, _ &string) !string {
	return dbconn.failure(.unavailable, 'ide_ssh path expansion adapter is unavailable')
}

fn missing_open(_ &TransportContext, _ &ClientConfig) !u64 {
	return dbconn.failure(.unavailable, 'reqwest HTTP client adapter is unavailable')
}

fn missing_request(_ &TransportContext, _ u64, _ &Request) !u64 {
	return dbconn.failure(.unavailable, 'reqwest HTTP request adapter is unavailable')
}

fn missing_poll(_ &TransportContext, _ u64) !TransportEvent {
	return dbconn.failure(.unavailable, 'reqwest HTTP stream adapter is unavailable')
}

fn missing_close(_ &TransportContext, _ u64) {}

struct NativeClient implements Drop {
	services Services
	handle   u64
}

fn (mut c NativeClient) drop() {
	d := c.services.deps()
	d.client_close(&d.context, c.handle)
	c.services.drop()
}

struct Client implements IClone, Drop {
	owner arc.Arc[NativeClient]
}

fn (c &Client) clone() Client { return Client{ owner: c.owner.clone() } }

fn (mut c Client) drop() { c.owner.drop() }

struct OperationDeadline implements IError {}

fn (_ OperationDeadline) msg() string { return 'operation deadline elapsed' }

fn (_ OperationDeadline) code() int { return -1 }

struct Exchange implements Drop {
	client          Client
	cancel          dbconn.CancellationToken
	closed          dbconn.CancellationToken
	handle          u64
	read_timeout    u64
	connect_timeout u64
	started         i64
	deadline        i64
	ignore_closed   bool
mut:
	connected bool
	last_read i64
	live      bool = true
}

fn (mut e Exchange) drop() {
	if !e.live { return }
	d := e.client.owner.get().services.deps()
	d.request_close(&d.context, e.handle)
	e.live = false
	e.client.drop()
	e.cancel.drop()
	e.closed.drop()
}

fn (mut e Exchange) next() !TransportEvent {
	d := e.client.owner.get().services.deps()
	for {
		if e.cancel.is_cancelled() || (!e.ignore_closed && e.closed.is_cancelled()) {
			return dbconn.failure(.cancelled, 'cancelled')
		}
		now := d.now(&d.context)
		if e.deadline != 0 && now >= e.deadline { return OperationDeadline{} }
		if !e.connected && now - e.started >= seconds_ns(e.connect_timeout) {
			return HttpFailure{ timed_out: true, connect: true, message_without_url: 'connection timed out' }
		}
		if e.connected && now - e.last_read >= seconds_ns(e.read_timeout) {
			return HttpFailure{ timed_out: true, message_without_url: 'response timed out' }
		}
		event := d.request_poll(&d.context, e.handle) or { return err }
		match event.kind {
			.pending { d.pause(&d.context) }
			.connected {
				e.connected = true
				e.last_read = d.now(&d.context)
			}
			.failed { return event.failure.clone() }
			else {
				e.connected = true
				e.last_read = d.now(&d.context)
				return event.clone()
			}
		}
	}
	return error('unreachable HTTP poll')
}

fn seconds_ns(seconds u64) i64 {
	return if seconds > u64(max_i64 / 1000000000) { max_i64 } else { i64(seconds) * 1000000000 }
}

fn deadline_after(now i64, seconds u64) i64 {
	ns := seconds_ns(seconds)
	return if now > max_i64 - ns { max_i64 } else { now + ns }
}
