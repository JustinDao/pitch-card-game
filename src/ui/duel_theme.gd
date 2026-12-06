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


const FONT_UI_PATH: String = "res://assets/fonts/Inter-Variable.ttf"
const FONT_DISPLAY_PATH: String = "res://assets/fonts/ChakraPetch-Bold.ttf"

static var _ui_font_cache: Font = null
static var _display_font_cache: Font = null


static func get_ui_font() -> Font:
	if _ui_font_cache == null and ResourceLoader.exists(FONT_UI_PATH):
		_ui_font_cache = load(FONT_UI_PATH) as Font
	return _ui_font_cache


static func get_display_font() -> Font:
	if _display_font_cache == null and ResourceLoader.exists(FONT_DISPLAY_PATH):
		_display_font_cache = load(FONT_DISPLAY_PATH) as Font
	return _display_font_cache


static func build_theme() -> Theme:
	var t := Theme.new()
	var ui_f: Font = get_ui_font()
	if ui_f != null:
		t.default_font = ui_f
	t.default_font_size = 15

	# Default Label color
	t.set_color("font_color", "Label", TEXT_PRIMARY)

	# PanelContainer style
	var panel_sb := make_box(PANEL_BG, BORDER_SUBTLE, 1, 8, 10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Buttons (asymmetric H/V padding so buttons breathe horizontally without bloating vertically)
	var btn_normal := make_pill_box(Color("#1f2942"), BORDER_BRASS, 1, 7, 14, 6)
	var btn_hover := make_pill_box(Color("#2b395c"), ACCENT_GOLD, 2, 7, 14, 6)
	var btn_pressed := make_pill_box(Color("#161d30"), ACCENT_GOLD, 2, 7, 14, 6)
	var btn_disabled := make_pill_box(Color("#141926"), Color("#252d42"), 1, 7, 14, 6)
	var btn_focus := make_pill_box(Color(0, 0, 0, 0), Color("#fde047"), 3, 7, 14, 6)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_stylebox("focus", "Button", btn_focus)
	t.set_color("font_color", "Button", TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", Color("#ffffff"))
	t.set_color("font_pressed_color", "Button", ACCENT_GOLD)
	t.set_color("font_disabled_color", "Button", Color("#56617a"))

	# Native hover Tooltips (obsidian glass, crisp 1px rim, soft drop shadow, generous padding)
	var tip_sb := make_pill_box(Color(0.055, 0.075, 0.13, 0.97), Color("#3b4a6b"), 1, 8, 12, 8)
	tip_sb.shadow_size = 8
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	tip_sb.shadow_offset = Vector2(0.0, 3.0)
	t.set_stylebox("panel", "TooltipPanel", tip_sb)
	t.set_color("font_color", "TooltipLabel", TEXT_PRIMARY)
	t.set_font_size("font_size", "TooltipLabel", 14)

	return t


static func make_box(
	bg: Color,
	border: Color,
	border_width: int = 2,
	corner_radius: int = 8,
	content_margin: int = 8
) -> StyleBoxFlat:
	return make_pill_box(bg, border, border_width, corner_radius, content_margin, content_margin)


static func make_pill_box(
	bg: Color,
	border: Color,
	border_width: int = 2,
	corner_radius: int = 8,
	pad_x: int = 12,
	pad_y: int = 5
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb
