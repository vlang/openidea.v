module agentmanager

import sync.arc
import x.json2

// Answers the agent's requests on behalf of one task. Weak ownership prevents
// the task -> peer -> callbacks -> task cycle present with a strong capture.
struct Client {
	task           arc.Weak[Task]
	epoch          u64
	opening_config shared OpeningConfigSlot
}

// Config replays belong to the candidate connection until its model and
// settings are confirmed.
struct OpeningConfig implements IClone {
mut:
	session string
	options ?json2.Any
}

struct OpeningConfigSlot {
mut:
	value ?OpeningConfig
}

fn (slot &OpeningConfigSlot) copy_value() ?OpeningConfig {
	if value := slot.value { return value.clone() }
	return none
}

// Rust L5799: Client::new. The returned Arc owns callback state; only Weak<Task>
// is captured, so dropping the task leaves requests with a normal RPC error.
fn new_client(task &Task, epoch u64, opening_session ?string) !arc.Arc[Client] {
	weak := task.weak() or { return error('task closed') }
	mut opening := ?OpeningConfig(none)
	if id := opening_session { opening = OpeningConfig{ session: id.clone() } }
	return arc.new(Client{
		task:           weak
		epoch:          epoch
		opening_config: OpeningConfigSlot{ value: opening }
	})
}

// Rust L5809: Client::take_opening_config. Taking clears the slot atomically.
fn (client &Client) take_opening_config() ?json2.Any {
	lock client.opening_config {
		if stored := client.opening_config.copy_value() {
			mut opening := stored.clone()
			if options := opening.options {
				out := j_clone(&options)
				opening.options = none
				client.opening_config.value = opening
				return out
			}
		}
	}
	return none
}

fn (client &Client) finish_opening() {
	lock client.opening_config {
		client.opening_config.value = none
	}
}

fn client_callbacks(owner &arc.Arc[Client]) ClientCallbacks {
	notification_owner := owner.clone()
	request_owner := owner.clone()
	raw_owner := owner.clone()
	return ClientCallbacks{
		notification: fn [notification_owner] (method string, params json2.Any) {
			client := notification_owner.get()
			client.on_notification(method, params)
		}
		request:      fn [request_owner] (method string, params json2.Any) !json2.Any {
			client := request_owner.get()
			return client.on_request(method, params)
		}
		request_raw:  fn [raw_owner] (method string, params json2.Any, raw []u8) !json2.Any {
			client := raw_owner.get()
			return client.on_request_raw(method, params, raw)
		}
	}
}

// Rust L5815: Handler for Client::on_notification.
fn (client &Client) on_notification(method string, params json2.Any) {
	if method == warning_notification {
		if mut owner := client.task.upgrade() {
			defer { owner.drop() }
			task := owner.get()
			common := task.common.get()
			if !common.shut_down_since(client.epoch) {
				if message := j_text(&params, 'message') {
					if message.trim_space() != '' {
						task.push_entry(AgentEntry(AgentEntryError{ message: message.clone() }))
						task.persist_soon_for_epoch(client.epoch)
					}
				}
			}
		}
		return
	}
	if method != 'session/update' { return }
	mut owner := client.task.upgrade() or { return }
	defer { owner.drop() }
	update := j_get(&params, 'update') or { return }
	task := owner.get()
	common := task.common.get()
	if common.shut_down_since(client.epoch) { return }
	if (j_text(&update, 'sessionUpdate') or { '' }) == 'config_option_update' {
		lock client.opening_config {
			if stored := client.opening_config.copy_value() {
				mut opening := stored.clone()
				if j_text(&params, 'sessionId') == ?string(opening.session) {
					opening.options = j_clone(&update)
					client.opening_config.value = opening
				}
				return
			}
		}
	}
	task.on_update_for_epoch(j_text(&params, 'sessionId'), &update, client.epoch)
}

// Rust L5844: Handler for Client::on_request.
fn (client &Client) on_request(method string, params json2.Any) !json2.Any {
	mut owner := client.task.upgrade() or {
		return RpcError{ code: -32603, message: 'task closed' }
	}
	defer { owner.drop() }
	task := owner.get()
	match method {
		'session/request_permission' { return task.ask_permission(&params, client.epoch) }
		'elicitation/create' {
			response := task.elicit(&params, none, client.epoch) or {
				return RpcError{ code: -32602, message: err.msg() }
			}
			return response
		}
		else { return RpcError{ code: -32601, message: 'unsupported method ${method}' } }
	}
}

// Rust L5853: Handler for Client::on_request_raw. The raw bytes are retained
// only for schema order; ordinary methods share the typed request path.
fn (client &Client) on_request_raw(method string, params json2.Any, raw []u8) !json2.Any {
	if method != 'elicitation/create' { return client.on_request(method, params) }
	mut owner := client.task.upgrade() or {
		return RpcError{ code: -32603, message: 'task closed' }
	}
	defer { owner.drop() }
	task := owner.get()
	response := task.elicit(&params, raw, client.epoch) or {
		return RpcError{ code: -32602, message: err.msg() }
	}
	return response
}

struct SessionOpenError implements IClone {
	message            string
	allow_acp_fallback bool
}

fn (err &SessionOpenError) msg() string { return err.message.clone() }

fn (err &SessionOpenError) code() int { return 0 }

// Registers an opening peer on task.live.connecting_peer so kill() can
// terminate it mid-handshake, and kills it on early error return.
// The Task borrow cannot escape open_session; the guard owns its Peer handle.
struct OpeningPeer implements Drop {
	task &Task
mut:
	peer ?Peer
}

// Rust L6654: OpeningPeer::register.
fn register_opening_peer(task &Task, peer Peer, epoch u64) ?OpeningPeer {
	common := task.common.get()
	lock task.live {
		if common.shut_down_since(epoch) {
			peer.kill()
			return none
		}
		task.live.connecting_peer = peer.clone()
	}
	return OpeningPeer{ task: task, peer: peer }
}

// Rust L6667: OpeningPeer::hand_off. Hands ownership to ensure_session, which
// clears connecting_peer right after publishing live so kill() cannot miss it.
fn (mut opening OpeningPeer) hand_off() {
	opening.peer = none
}

// Rust L6673: Drop for OpeningPeer::drop. The same idempotent cleanup is invoked
// by open_session's lexical defer so an Option-unwrapped guard is also covered
// on early Result returns by the pinned ownership compiler.
fn (mut opening OpeningPeer) drop() { opening.cleanup() }

fn (mut opening OpeningPeer) cleanup() {
	if peer := opening.peer {
		lock opening.task.live {
			opening.task.live.connecting_peer = none
		}
		peer.kill()
		opening.peer = none
	}
}
