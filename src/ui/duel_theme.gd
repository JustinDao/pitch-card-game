class_name DuelTheme
extends RefCounted

const BG_DARK: Color = Color("#0b0e16")
const PANEL_BG: Color = Color("#131826")
const PANEL_ELEVATED: Color = Color("#1b2236")
const BORDER_BRASS: Color = Color("#c8963e")
const BORDER_SUBTLE: Color = Color("#2c3754")
const TEXT_PRIMARY: Color = Color("#eef2fb")
const TEXT_MUTED: Color = Color("#9aa7c2")
const ACCENT_GOLD: Color = Color("#ffbe0b")
const ACCENT_GUARD: Color = Color("#38bdf8")
const ACCENT_PLAYABLE: Color = Color("#34d399")
const ACCENT_DANGER: Color = Color("#ef4444")


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16

	# Default Label color
	t.set_color("font_color", "Label", TEXT_PRIMARY)

	# PanelContainer style
	var panel_sb := make_box(PANEL_BG, BORDER_SUBTLE, 1, 8, 10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons
	var btn_normal := make_box( Color("#1f2942"), BORDER_BRASS, 1, 6, 10 )
	var btn_hover := make_box( Color("#2b395c"), ACCENT_GOLD, 2, 6, 10 )
	var btn_pressed := make_box( Color("#161d30"), ACCENT_GOLD, 2, 6, 10 )
	var btn_disabled := make_box( Color("#141926"), Color("#252d42"), 1, 6, 10 )
	var btn_focus := make_box( Color(0, 0, 0, 0), Color("#fde047"), 3, 6, 10 )

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_color("font_color", "Button", TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", Color("#ffffff"))
	t.set_color("font_pressed_color", "Button", ACCENT_GOLD)
	t.set_color("font_disabled_color", "Button", Color("#56617a"))

	return t


static func make_box(
	bg: Color,
	border: Color,
	border_width: int = 2,
	corner_radius: int = 8,
	content_margin: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = float(content_margin)
	sb.content_margin_right = float(content_margin)
	sb.content_margin_top = float(content_margin)
	sb.content_margin_bottom = float(content_margin)
	return sb
