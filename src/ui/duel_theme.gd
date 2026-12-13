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

# Semantic PC 1080p Type Scale (single source of truth; hard 14px badge floor outside CardWidget)
const FONT_DISPLAY: int = 28
const FONT_TITLE: int = 20
const FONT_BODY: int = 16
const FONT_UI: int = 15
const FONT_BADGE: int = 14

static var _ui_font_cache: Font = null
static var _ui_bold_font_cache: Font = null
static var _display_font_cache: Font = null


static func make_label(
	text: String,
	role: StringName = &"body",
	col: Color = TEXT_PRIMARY,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	clip_ellipsis: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_color_override("font_color", col)
	var disp_f: Font = get_display_font()
	match role:
		&"display":
			if disp_f != null:
				lbl.add_theme_font_override("font", disp_f)
			lbl.add_theme_font_size_override("font_size", FONT_DISPLAY)
		&"title":
			if disp_f != null:
				lbl.add_theme_font_override("font", disp_f)
			lbl.add_theme_font_size_override("font_size", FONT_TITLE)
		&"ui":
			lbl.add_theme_font_size_override("font_size", FONT_UI)
		&"badge":
			if disp_f != null:
				lbl.add_theme_font_override("font", disp_f)
			lbl.add_theme_font_size_override("font_size", FONT_BADGE)
		_:
			lbl.add_theme_font_size_override("font_size", FONT_BODY)
	if clip_ellipsis:
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return lbl


static func get_ui_font() -> Font:
	if _ui_font_cache == null and ResourceLoader.exists(FONT_UI_PATH):
		_ui_font_cache = load(FONT_UI_PATH) as Font
	return _ui_font_cache


static func get_ui_bold_font() -> Font:
	if _ui_bold_font_cache == null:
		var base_f: Font = get_ui_font()
		if base_f != null:
			var fv := FontVariation.new()
			fv.base_font = base_f
			# OpenType 'wght' tag (0x77676874 = 2003265652) = 700 Bold
			fv.variation_opentype = { 2003265652: 700 }
			_ui_bold_font_cache = fv
	return _ui_bold_font_cache


static func get_display_font() -> Font:
	if _display_font_cache == null and ResourceLoader.exists(FONT_DISPLAY_PATH):
		_display_font_cache = load(FONT_DISPLAY_PATH) as Font
	return _display_font_cache


static func build_theme() -> Theme:
	var t := Theme.new()
	var ui_f: Font = get_ui_font()
	if ui_f != null:
		t.default_font = ui_f
	t.default_font_size = 18

	# Default Label color & comfortable body line-spacing (better-typography 1.5x reading rhythm)
	t.set_color("font_color", "Label", TEXT_PRIMARY)
	t.set_constant("line_spacing", "Label", 5)

	# PanelContainer style
	var panel_sb := make_box(PANEL_BG, BORDER_SUBTLE, 1, 8, 10)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Tactile Beveled Buttons (consistent across every screen: 3D bottom lip depresses on click)
	var btn_normal := make_beveled_box(Color("#1d263e"), BORDER_BRASS.darkened(0.10), 3, 8, 14, 5)
	var btn_hover := make_beveled_box(Color("#2a3759"), ACCENT_GOLD, 3, 8, 14, 5, Color(1.0, 0.78, 0.22, 0.22), 5)
	var btn_pressed := make_beveled_box(Color("#131a2b"), ACCENT_GOLD, 1, 8, 14, 6)
	var btn_disabled := make_beveled_box(Color("#121724"), Color("#252d42"), 1, 8, 14, 5)
	var btn_focus := make_pill_box(Color(0, 0, 0, 0), Color("#fde047"), 2, 8, 14, 5)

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
	t.set_font_size("font_size", "TooltipLabel", 16)

	# Polished OptionButton dropdowns & PopupMenus (Xbox Accessibility Guideline 101: >=18px PC game floor)
	var opt_norm := make_pill_box(Color("#0e1526"), Color("#2c3c5c"), 1, 8, 14, 8)
	var opt_hov := make_pill_box(Color("#152038"), Color("#4b6796"), 1, 8, 14, 8)
	var opt_prs := make_pill_box(Color("#0a101d"), ACCENT_GOLD, 1, 8, 14, 8)
	t.set_stylebox("normal", "OptionButton", opt_norm)
	t.set_stylebox("hover", "OptionButton", opt_hov)
	t.set_stylebox("pressed", "OptionButton", opt_prs)
	t.set_stylebox("focus", "OptionButton", opt_hov)
	t.set_font_size("font_size", "OptionButton", 18)
	t.set_color("font_color", "OptionButton", TEXT_PRIMARY)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)
	t.set_color("font_pressed_color", "OptionButton", ACCENT_GOLD)

	var pop_bg := make_pill_box(Color(0.055, 0.08, 0.14, 0.98), Color("#33466b"), 1, 8, 8, 8)
	pop_bg.shadow_size = 10
	pop_bg.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	pop_bg.shadow_offset = Vector2(0.0, 4.0)
	var pop_hov := make_pill_box(Color("#1a2b4a"), Color("#38bdf8"), 1, 6, 12, 6)
	t.set_stylebox("panel", "PopupMenu", pop_bg)
	t.set_stylebox("hover", "PopupMenu", pop_hov)
	t.set_font_size("font_size", "PopupMenu", 18)
	t.set_color("font_color", "PopupMenu", TEXT_PRIMARY)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_constant("v_separation", "PopupMenu", 10)

	var le_norm := make_pill_box(Color("#0c1220"), Color("#2c3c5c"), 1, 8, 14, 8)
	var le_foc := make_pill_box(Color("#10182b"), ACCENT_GUARD, 1, 8, 14, 8)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_foc)
	t.set_font_size("font_size", "LineEdit", 18)
	t.set_color("font_color", "LineEdit", TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", Color("#64748b"))

	return t


static func style_segment_button(btn: Button, is_selected: bool, accent_col: Color = ACCENT_GUARD) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_selected:
		var sel_bg := accent_col.darkened(0.72)
		sel_bg.a = 0.98
		var sel_sb := make_pill_box(sel_bg, accent_col, 1, 7, 12, 5)
		btn.add_theme_stylebox_override("normal", sel_sb)
		btn.add_theme_stylebox_override("hover", sel_sb)
		btn.add_theme_stylebox_override("pressed", sel_sb)
		btn.add_theme_stylebox_override("focus", sel_sb)
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
	else:
		var idle_sb := make_pill_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 7, 12, 5)
		var hov_sb := make_pill_box(Color("#131d33"), Color("#233252"), 1, 7, 12, 5)
		btn.add_theme_stylebox_override("normal", idle_sb)
		btn.add_theme_stylebox_override("hover", hov_sb)
		btn.add_theme_stylebox_override("pressed", hov_sb)
		btn.add_theme_stylebox_override("focus", hov_sb)
		btn.add_theme_color_override("font_color", Color("#8fa1c2"))
		btn.add_theme_color_override("font_hover_color", Color("#e2e8f0"))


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


static func make_beveled_box(
	bg: Color,
	border: Color,
	bottom_lip: int = 4,
	corner_radius: int = 10,
	pad_x: int = 14,
	pad_y: int = 5,
	glow_col: Color = Color(0, 0, 0, 0),
	glow_sz: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2 if bottom_lip >= 4 else 1
	sb.border_width_right = 2 if bottom_lip >= 4 else 1
	sb.border_width_top = 2 if bottom_lip >= 4 else 1
	sb.border_width_bottom = bottom_lip
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	if glow_sz > 0 and glow_col.a > 0.01:
		sb.shadow_color = glow_col
		sb.shadow_size = glow_sz
	return sb


static func style_action_button(
	btn: Button,
	variant: StringName = &"neutral",
	use_display_font: bool = false,
	corner_radius: int = 10,
	pad_x: int = 14,
	pad_y: int = 6
) -> void:
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if use_display_font:
		var df: Font = get_display_font()
		if df != null:
			btn.add_theme_font_override("font", df)
	var bg: Color
	var hov_bg: Color
	var prs_bg: Color
	var bd: Color
	var hov_bd: Color
	var txt: Color
	var glow: Color = Color(0, 0, 0, 0)
	var glow_sz: int = 0
	var lip: int = 4
	match variant:
		&"primary":
			bg = Color("#115e45")
			hov_bg = Color("#167a59")
			prs_bg = Color("#0c4432")
			bd = ACCENT_PLAYABLE
			hov_bd = Color("#6ee7b7")
			txt = Color("#ecfdf5")
			glow = Color(0.20, 0.92, 0.65, 0.36)
			glow_sz = 8
		&"accent":
			bg = Color("#362810")
			hov_bg = Color("#4d3916")
			prs_bg = Color("#241a0a")
			bd = ACCENT_GOLD
			hov_bd = Color("#fde047")
			txt = Color("#fef3c7")
			glow = Color(1.0, 0.78, 0.22, 0.28)
			glow_sz = 7
		&"info":
			bg = Color("#122e4a")
			hov_bg = Color("#19426a")
			prs_bg = Color("#0c2034")
			bd = ACCENT_GUARD
			hov_bd = Color("#7dd3fc")
			txt = Color("#e0f2fe")
			glow = Color(0.22, 0.74, 0.97, 0.26)
			glow_sz = 7
		&"arcane":
			bg = Color("#2a1742")
			hov_bg = Color("#3b215c")
			prs_bg = Color("#1c0f2d")
			bd = Color("#c084fc")
			hov_bd = Color("#e9d5ff")
			txt = Color("#f3e8ff")
			glow = Color(0.75, 0.52, 0.99, 0.28)
			glow_sz = 7
		&"danger":
			bg = Color("#45151c")
			hov_bg = Color("#631d27")
			prs_bg = Color("#2e0d12")
			bd = ACCENT_DANGER
			hov_bd = Color("#fca5a5")
			txt = Color("#fee2e2")
			glow = Color(0.94, 0.27, 0.27, 0.30)
			glow_sz = 7
		_:
			bg = Color("#192238")
			hov_bg = Color("#24314f")
			prs_bg = Color("#111726")
			bd = Color("#3b4c70")
			hov_bd = BORDER_BRASS
			txt = TEXT_PRIMARY
			lip = 3

	btn.add_theme_stylebox_override("normal", make_beveled_box(bg, bd, lip, corner_radius, pad_x, pad_y, glow, glow_sz))
	btn.add_theme_stylebox_override("hover", make_beveled_box(hov_bg, hov_bd, lip, corner_radius, pad_x, pad_y, glow, glow_sz + 2 if glow_sz > 0 else 0))
	btn.add_theme_stylebox_override("pressed", make_beveled_box(prs_bg, hov_bd, 1, corner_radius, pad_x, pad_y + 1))
	btn.add_theme_stylebox_override("disabled", make_beveled_box(Color("#121724"), Color("#252d42"), 1, corner_radius, pad_x, pad_y))
	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", txt)
	btn.add_theme_color_override("font_disabled_color", Color("#56617a"))
