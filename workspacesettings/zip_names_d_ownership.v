module workspacesettings

import encoding.utf8
import hash.crc32
import strings

// ZIP 9.2.3 at d1f1ed9d970a343acaead2e0ddf806e6c851cd54:
// src/types.rs::ZipFileData::name tries UTF-8 first, then IBM CP437;
// src/extra_fields/extra_field.rs::apply_extra_fields applies valid 0x7075
// fields against the original name CRC. The CP437 mapping is Unicode data.
const zip_cp437_high = [
	u32(0xc7),
	0xfc,
	0xe9,
	0xe2,
	0xe4,
	0xe0,
	0xe5,
	0xe7,
	0xea,
	0xeb,
	0xe8,
	0xef,
	0xee,
	0xec,
	0xc4,
	0xc5,
	0xc9,
	0xe6,
	0xc6,
	0xf4,
	0xf6,
	0xf2,
	0xfb,
	0xf9,
	0xff,
	0xd6,
	0xdc,
	0xa2,
	0xa3,
	0xa5,
	0x20a7,
	0x192,
	0xe1,
	0xed,
	0xf3,
	0xfa,
	0xf1,
	0xd1,
	0xaa,
	0xba,
	0xbf,
	0x2310,
	0xac,
	0xbd,
	0xbc,
	0xa1,
	0xab,
	0xbb,
	0x2591,
	0x2592,
	0x2593,
	0x2502,
	0x2524,
	0x2561,
	0x2562,
	0x2556,
	0x2555,
	0x2563,
	0x2551,
	0x2557,
	0x255d,
	0x255c,
	0x255b,
	0x2510,
	0x2514,
	0x2534,
	0x252c,
	0x251c,
	0x2500,
	0x253c,
	0x255e,
	0x255f,
	0x255a,
	0x2554,
	0x2569,
	0x2566,
	0x2560,
	0x2550,
	0x256c,
	0x2567,
	0x2568,
	0x2564,
	0x2565,
	0x2559,
	0x2558,
	0x2552,
	0x2553,
	0x256b,
	0x256a,
	0x2518,
	0x250c,
	0x2588,
	0x2584,
	0x258c,
	0x2590,
	0x2580,
	0x3b1,
	0xdf,
	0x393,
	0x3c0,
	0x3a3,
	0x3c3,
	0xb5,
	0x3c4,
	0x3a6,
	0x398,
	0x3a9,
	0x3b4,
	0x221e,
	0x3c6,
	0x3b5,
	0x2229,
	0x2261,
	0xb1,
	0x2265,
	0x2264,
	0x2320,
	0x2321,
	0xf7,
	0x2248,
	0xb0,
	0x2219,
	0xb7,
	0x221a,
	0x207f,
	0xb2,
	0x25a0,
	0xa0,
]

fn zip_decode_name(bytes &[]u8) string {
	text := bytes.clone().bytestr()
	if utf8.validate_str(text.clone()) { return text.clone() }
	mut decoded := strings.new_builder(bytes.len)
	for byte in bytes {
		decoded.write_rune(if byte < 128 {
			rune(byte)
		} else {
			rune(zip_cp437_high[int(byte) - 128])
		})
	}
	return decoded.str()
}

fn zip_u16(bytes &[]u8, offset int) u16 {
	return u16(bytes[offset]) | (u16(bytes[offset + 1]) << 8)
}

fn zip_u32(bytes &[]u8, offset int) u32 {
	return u32(bytes[offset]) | (u32(bytes[offset + 1]) << 8) | (u32(bytes[offset + 2]) << 16) | (u32(bytes[offset + 3]) << 24)
}

fn zip_effective_name(raw &[]u8, extra &[]u8) ![]u8 {
	mut effective := raw.clone()
	original_crc := crc32.sum(raw.clone())
	mut offset := 0
	for offset + 2 <= extra.len {
		kind := zip_u16(extra, offset)
		if offset + 4 > extra.len {
			if kind in [u16(0x7075), 0x6375] {
				return error('ZIP Unicode extra field header truncated')
			}
			break
		}
		length := int(zip_u16(extra, offset + 2))
		offset += 4
		if length > extra.len - offset { return error('ZIP extra field content truncated') }
		if kind in [u16(0x7075), 0x6375] && length < 5 {
			return error('ZIP Unicode extra field is too small')
		}
		if kind == 0x7075 && zip_u32(extra, offset + 1) == original_crc {
			candidate := extra[offset + 5..offset + length].clone()
			if utf8.validate_str(candidate.clone().bytestr()) { effective = candidate.clone() }
		}
		offset += length
	}
	return effective
}
