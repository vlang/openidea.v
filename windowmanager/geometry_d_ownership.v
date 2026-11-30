module windowmanager

import math
import strconv

pub fn initial_titlebar_height(a &Appearance, opens_project bool) f64 {
	height := if opens_project && !a.show_main_toolbar {
		compact_header_height
	} else if a.compact_mode {
		compact_height
	} else {
		titlebar_height
	}
	return height * f64(math.min(300, math.max(50, a.zoom))) / 100
}

pub fn hex_color(hex &string) ?Color {
	if !hex.starts_with('#') { return none }
	value := (*hex)[1..]
	if value.len !in [3, 6, 8] { return none }
	for c in value.bytes() {
		if !(c >= `0` && c <= `9`) && !(c >= `a` && c <= `f`) && !(c >= `A` && c <= `F`) {
			return none
		}
	}
	n := strconv.parse_uint(value, 16, 32) or { return none }
	if value.len == 3 {
		return Color{u8((n >> 8) & 15) * 17, u8((n >> 4) & 15) * 17, u8(n & 15) * 17, 255}
	}
	if value.len == 6 { return Color{u8(n >> 16), u8(n >> 8), u8(n), 255} }
	return Color{u8(n >> 24), u8(n >> 16), u8(n >> 8), u8(n)}
}

pub fn builtin_frame(theme &string) ?Color {
	return match *theme {
		'light' { Color{0xe9, 0xea, 0xee, 255} }
		'dark' { Color{0x26, 0x28, 0x2c, 255} }
		'dark-hc' { Color{0x1a, 0x1b, 0x1e, 255} }
		'solarized-light' { Color{0xee, 0xe8, 0xd5, 255} }
		'solarized-dark' { Color{0x07, 0x36, 0x42, 255} }
		else { none }
	}
}

pub fn frame_color(appearance &Appearance, os_dark bool) Color {
	sync_os := appearance.sync_with_os || appearance.theme == 'system'
	theme := if !sync_os {
		appearance.theme.clone()
	} else if os_dark {
		appearance.preferred_dark_theme.clone()
	} else {
		appearance.preferred_light_theme.clone()
	}
	if color := builtin_frame(theme) { return color }
	fallback := if sync_os && os_dark { 'dark' } else { 'light' }
	return builtin_frame(fallback) or { Color{0xe9, 0xea, 0xee, 255} }
}

pub fn resolve_aux_geometry(saved ?AuxGeometry, default_size Size, min_size Size) AuxGeometry {
	if g := saved {
		if !math.is_nan(g.width) && !math.is_inf(g.width, 0) && !math.is_nan(g.height) && !math.is_inf(g.height, 0) && g.width > 0 && g.height > 0 {
			return AuxGeometry{ width: math.max(g.width, min_size.width), height: math.max(g.height, min_size.height), maximized: g.maximized }
		}
	}
	return AuxGeometry{ width: math.max(default_size.width, min_size.width), height: math.max(default_size.height, min_size.height) }
}

pub fn same_cocoa_frame(a Bounds, b Bounds) bool {
	return math.abs(a.x - b.x) <= 2 && math.abs(a.y - b.y) <= 2 && math.abs(a.width - b.width) <= 2 && math.abs(a.height - b.height) <= 2
}

pub fn centered(px f64, py f64, pw f64, ph f64, w f64, h f64) Point {
	return Point{px + (pw - w) / 2, py + math.max((ph - h) / 2, 0)}
}

pub fn fit_bounds(parent Bounds, size Size, min_size Size, work Bounds) Bounds {
	width := math.min(math.max(size.width, min_size.width), work.width)
	height := math.min(math.max(size.height, min_size.height), work.height)
	at := centered(parent.x, parent.y, parent.width, parent.height, width, height)
	return Bounds{work.x + math.min(math.max(at.x - work.x, 0), math.max(work.width - width, 0)), work.y + math.min(math.max(at.y - work.y, 0), math.max(work.height - height, 0)), width, height}
}

pub fn cocoa_fit_bounds(parent Bounds, size Size, min_size Size, visible Bounds) Bounds {
	fitted := fit_bounds(Bounds{parent.x, -(parent.y + parent.height), parent.width, parent.height}, size, min_size, Bounds{visible.x, -(visible.y + visible.height), visible.width, visible.height})
	return Bounds{fitted.x, -(fitted.y + fitted.height), fitted.width, fitted.height}
}

pub fn fit_new_window(size Size, min Size, area Size) (Size, Size) {
	if area.width <= 0 || area.height <= 0 { return size, min }
	next := Size{math.min(size.width, area.width), math.min(size.height, area.height)}
	return next, Size{math.min(min.width, next.width), math.min(min.height, next.height)}
}
