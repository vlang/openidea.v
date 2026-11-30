module windowmanager

// Rust DefaultHasher::new uses SipHash-1-3 with zero keys. Keeping this small
// native implementation preserves its byte hashing and incremental prefix
// checks without retaining text buffers or calling a Rust runtime.
struct DiffHasher {
mut:
	v0         u64 = 0x736f6d6570736575
	v1         u64 = 0x646f72616e646f6d
	v2         u64 = 0x6c7967656e657261
	v3         u64 = 0x7465646279746573
	tail       u64
	tail_bytes u32
	length     u64
}

fn diff_rotate(value u64, count u32) u64 { return (value << count) | (value >> (64 - count)) }

fn (mut h DiffHasher) round() {
	h.v0 += h.v1
	h.v1 = diff_rotate(h.v1, 13)
	h.v1 ^= h.v0
	h.v0 = diff_rotate(h.v0, 32)
	h.v2 += h.v3
	h.v3 = diff_rotate(h.v3, 16)
	h.v3 ^= h.v2
	h.v0 += h.v3
	h.v3 = diff_rotate(h.v3, 21)
	h.v3 ^= h.v0
	h.v2 += h.v1
	h.v1 = diff_rotate(h.v1, 17)
	h.v1 ^= h.v2
	h.v2 = diff_rotate(h.v2, 32)
}

fn (mut h DiffHasher) block(value u64) {
	h.v3 ^= value
	h.round()
	h.v0 ^= value
}

fn (mut h DiffHasher) write(text &string) {
	h.length += u64(text.len)
	for b in text.bytes() {
		h.tail |= u64(b) << (8 * h.tail_bytes)
		h.tail_bytes++
		if h.tail_bytes == 8 {
			h.block(h.tail)
			h.tail = 0
			h.tail_bytes = 0
		}
	}
}

fn (hasher &DiffHasher) finish() u64 {
	mut h := *hasher
	h.block(h.tail | ((h.length & 0xff) << 56))
	h.v2 ^= 0xff
	for _ in 0 .. 3 { h.round() }
	return h.v0 ^ h.v1 ^ h.v2 ^ h.v3
}

fn (mut h DiffHasher) integer(value u64) {
	mut bytes := []u8{len: 8}
	for i in 0 .. 8 { bytes[i] = u8(value >> (8 * i)) }
	h.write(bytes.bytestr())
}

fn (mut h DiffHasher) text(value &string) {
	h.write(value)
	h.write([u8(255)].bytestr())
}

fn (mut h DiffHasher) optional_text(value ?string) {
	if text := value {
		h.integer(1)
		h.text(text)
	} else {
		h.integer(0)
	}
}

fn (mut h DiffHasher) side(side &DiffSide) {
	h.integer(u64(side.kind))
	match side.kind {
		.rev {
			h.text(side.rev)
			h.optional_text(side.path)
			h.optional_text(side.label)
		}
		.worktree {
			h.optional_text(side.label)
			h.optional_text(side.label_detail)
		}
		.file {
			h.text(side.path or { '' })
			h.optional_text(side.label)
		}
		.text {
			h.text(side.text)
			h.text(side.label or { '' })
			h.optional_text(side.label_detail)
		}
		.history {
			h.text(side.id)
			h.text(side.label or { '' })
		}
	}
}

pub fn diff_window_id(diff &DiffLaunch) u64 {
	mut h := DiffHasher{}
	h.text(diff.path)
	h.side(diff.left)
	if side := diff.middle {
		h.integer(1)
		h.side(side)
	} else {
		h.integer(0)
	}
	h.side(diff.right)
	return h.finish()
}
