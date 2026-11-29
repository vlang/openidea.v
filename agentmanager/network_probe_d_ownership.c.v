module agentmanager

import net
import os
import time

// The only FFI here is the platform socket interface already used by V's net
// module. Rust TcpStream's RAII is an owned Drop guard; no owned V allocation or
// reference is converted to a raw pointer to escape ownership checking.
struct ProbeSocket implements Drop {
	handle int
}

fn (mut socket ProbeSocket) drop() { net.close(socket.handle) or {} }

pub fn default_network_probe(provider &string) bool {
	timeout := 3 * time.second
	for key in ['HTTPS_PROXY', 'https_proxy', 'ALL_PROXY', 'all_proxy', 'HTTP_PROXY', 'http_proxy'] {
		raw := os.getenv_opt(key) or { continue }
		host_port := proxy_host_port(raw) or { continue }
		return tcp_reachable(host_port, timeout)
	}
	targets := match *provider {
		'copilot' { ['api.githubcopilot.com:443', 'github.com:443'] }
		'claude', 'claude-acp' { ['api.anthropic.com:443'] }
		'codex', 'codex-acp' { ['api.openai.com:443'] }
		else { ['github.com:443', '1.1.1.1:443'] }
	}
	for target in targets { if tcp_reachable(target, timeout) { return true } }
	return false
}

pub fn tcp_reachable(target &string, timeout time.Duration) bool {
	addresses := net.resolve_addrs(target, .unspec, .tcp) or { return false }
	for i, address in addresses {
		if i == 3 { break }
		if probe_connect_timeout(&address, timeout) { return true }
	}
	return false
}

fn probe_connect_timeout(address &net.Addr, timeout time.Duration) bool {
	if timeout <= 0 { return false }
	raw := C.socket(i32(address.family()), i32(net.SocketType.tcp), 0)
	if raw < 0 { return false }
	socket := ProbeSocket{ handle: raw }
	net.set_blocking(socket.handle, false) or { return false }
	result := C.connect(socket.handle, voidptr(address), address.len())
	if result == 0 { return true }
	error_code := net.error_code()
	$if windows {
		if error_code !in [C.WSAEWOULDBLOCK, C.WSAEINPROGRESS] { return false }
	} $else {
		if error_code !in [C.EINPROGRESS, C.EAGAIN, C.EINTR] { return false }
		if socket.handle >= C.FD_SETSIZE { return false }
	}
	started := time.sys_mono_now()
	for {
		elapsed := time.sys_mono_now() - started
		remaining := i64(timeout) - i64(elapsed)
		if remaining <= 0 { return false }
		read_set := C.fd_set{}
		write_set := C.fd_set{}
		except_set := C.fd_set{}
		C.FD_ZERO(&read_set)
		C.FD_ZERO(&write_set)
		C.FD_ZERO(&except_set)
		C.FD_SET(socket.handle, &write_set)
		C.FD_SET(socket.handle, &except_set)
		wait := C.timeval{ tv_sec: u64(remaining / i64(time.second)), tv_usec: u64((remaining % i64(time.second)) / i64(time.microsecond)) }
		ready := C.select(socket.handle + 1, &read_set, &write_set, &except_set, &wait)
		if ready < 0 {
			$if !windows {
				if net.error_code() == C.EINTR { continue }
			}
			return false
		}
		if ready == 0 { return false }
		mut pending := i32(0)
		mut length := u32(sizeof(i32))
		if C.getsockopt(socket.handle, C.SOL_SOCKET, C.SO_ERROR, &pending, &length) != 0 {
			return false
		}
		return pending == 0 && C.FD_ISSET(socket.handle, &write_set) != 0
	}
	return false
}
