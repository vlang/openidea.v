module agentworktree

fn unicode_property(character rune, bounds &[]u32) bool {
	code := u32(character)
	mut low := 0
	mut high := bounds.len
	for low < high {
		middle := low + (high - low) / 2
		if code < bounds[middle] { high = middle } else { low = middle + 1 }
	}
	return low % 2 == 1
}

fn is_case_ignorable(character rune) bool {
	if character < 128 { return character in [rune(39), 46, 58, 94, 96] }
	return unicode_property(character, &case_ignorable_bounds)
}

fn is_cased(character rune) bool {
	if (character >= `a` && character <= `z`) || (character >= `A` && character <= `Z`) {
		return true
	}
	if character < 0xaa { return false }
	return unicode_property(character, &cased_bounds)
}

fn lowercase_scalar(character rune) rune {
	if character >= `A` && character <= `Z` { return character + 32 }
	mut low := 0
	mut high := lowercase_ranges.len
	for low < high {
		middle := low + (high - low) / 2
		row := lowercase_ranges[middle]
		if int(character) < row[0] {
			high = middle
		} else if int(character) > row[1] {
			low = middle + 1
		} else {
			if (int(character) - row[0]) % row[2] != 0 { return character }
			return rune((int(character) & ~0xffff) | ((int(character) + row[3]) & 0xffff))
		}
	}
	return character
}

// Rust's locale-independent str::to_lowercase includes dotted-I expansion and
// the contextual final-sigma rule. The context skips Case_Ignorable characters.
fn unicode_lower(text &string) string {
	runes := text.runes()
	mut output := []rune{cap: runes.len}
	for index, character in runes {
		if character == `İ` {
			output << [rune(0x69), 0x307]
			continue
		}
		if character != `Σ` {
			output << lowercase_scalar(character)
			continue
		}
		mut previous := false
		for i := index - 1; i >= 0; i-- {
			if is_case_ignorable(runes[i]) { continue }
			previous = is_cased(runes[i])
			break
		}
		mut following := false
		for i := index + 1; i < runes.len; i++ {
			if is_case_ignorable(runes[i]) { continue }
			following = is_cased(runes[i])
			break
		}
		output << if previous && !following { rune(0x3c2) } else { rune(0x3c3) }
	}
	return output.string()
}
