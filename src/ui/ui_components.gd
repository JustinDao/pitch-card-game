class_name UiComponents
extends RefCounted

# Shared, design-system-enforced UI components for OVERCLOCK.
# Centralizes Hero portraits, HP/Shield clusters, Style pairs, and section headers
# so typography, contrast, padding, and truncation stay 100% consistent across every screen.

const PORTRAIT_FRAME_SHADER: Shader = preload("res://assets/shaders/portrait_frame.gdshader")


static func make_section_header(text: String, col: Color = DuelTheme.TEXT_MUTED) -> Label:
	return DuelTheme.make_label(text, &"badge", col, HORIZONTAL_ALIGNMENT_LEFT, true)


static func make_style_pair(hero: HeroDef, font_sz: int = DuelTheme.FONT_BADGE) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hero != null:
		row.add_child(DuelIcon.make_style_pill(hero.primary_style, "", font_sz))
		row.add_child(DuelIcon.make_style_pill(hero.secondary_style, "", font_sz))
	return row


static func make_hero_portrait(
	sz: Vector2,
	border_col: Color,
	with_shader: bool = false,
	radius: int = 8
) -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), border_col, 2, radius, 2))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tex := TextureRect.new()
	tex.custom_minimum_size = sz
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tex)

	var smat: ShaderMaterial = null
	if with_shader:
		var overlay := ColorRect.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		smat = ShaderMaterial.new()
		smat.shader = PORTRAIT_FRAME_SHADER
		overlay.material = smat
		tex.add_child(overlay)

	return {"box": box, "tex": tex, "mat": smat}


static func make_hp_shield_cluster(min_bar_w: float = 132.0, bar_h: float = 26.0) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(min_bar_w, bar_h)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.min_value = 0.0
	bar.max_value = float(DuelTypes.STARTING_HP)
	bar.value = float(DuelTypes.STARTING_HP)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", DuelTheme.make_box(Color("#0c111d"), Color("#26334d"), 1, 6, 0))
	bar.add_theme_stylebox_override("fill", DuelTheme.make_box(Color("#10b981"), Color("#34d399"), 1, 6, 0))
	row.add_child(bar)

	var disp_f: Font = DuelTheme.get_display_font()
	var val_lbl := Label.new()
	val_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.text = "%d / %d" % [DuelTypes.STARTING_HP, DuelTypes.STARTING_HP]
	if disp_f != null:
		val_lbl.add_theme_font_override("font", disp_f)
	val_lbl.add_theme_font_size_override("font_size", DuelTheme.FONT_UI)
	val_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	val_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	val_lbl.add_theme_constant_override("shadow_offset_x", 1)
	val_lbl.add_theme_constant_override("shadow_offset_y", 1)
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(val_lbl)

	var sh_badge := PanelContainer.new()
	sh_badge.visible = false
	sh_badge.custom_minimum_size = Vector2(0.0, bar_h)
	sh_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh_badge.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#0c2a3e"), Color("#38bdf8"), 2, 6, 8, 1))
	var sh_h := HBoxContainer.new()
	sh_h.alignment = BoxContainer.ALIGNMENT_CENTER
	sh_h.add_theme_constant_override("separation", 4)
	sh_badge.add_child(sh_h)
	sh_h.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, Color("#7dd3fc"), 14.0))
	var sh_lbl := Label.new()
	sh_lbl.text = "0"
	if disp_f != null:
		sh_lbl.add_theme_font_override("font", disp_f)
	sh_lbl.add_theme_font_size_override("font_size", DuelTheme.FONT_UI)
	sh_lbl.add_theme_color_override("font_color", Color("#e0f2fe"))
	sh_h.add_child(sh_lbl)
	row.add_child(sh_badge)

	return {"row": row, "bar": bar, "val_lbl": val_lbl, "sh_badge": sh_badge, "sh_lbl": sh_lbl}


static func update_hp_shield_cluster(
	bar: ProgressBar,
	val_lbl: Label,
	sh_badge: PanelContainer,
	sh_lbl: Label,
	hp: int,
	max_hp: int,
	shield: int,
	animate: bool = true
) -> void:
	bar.max_value = float(maxi(1, max_hp))
	var target_v: float = float(clampi(hp, 0, max_hp))
	if animate and bar.is_inside_tree() and not is_equal_approx(bar.value, target_v):
		var tw: Tween = bar.create_tween()
		tw.tween_property(bar, "value", target_v, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		bar.value = target_v
	val_lbl.text = "%d / %d" % [hp, max_hp]

	var ratio: float = float(hp) / float(maxi(1, max_hp))
	var fill_bg: Color = Color("#10b981")
	var fill_bd: Color = Color("#34d399")
	if hp <= 6 or ratio <= 0.30:
		fill_bg = Color("#dc2626")
		fill_bd = Color("#f87171")
	elif ratio <= 0.55:
		fill_bg = Color("#d97706")
		fill_bd = Color("#fbbf24")
	var track_bd: Color = Color("#38bdf8") if shield > 0 else Color("#26334d")
	bar.add_theme_stylebox_override("background", DuelTheme.make_box(Color("#0c111d"), track_bd, 2 if shield > 0 else 1, 6, 0))
	bar.add_theme_stylebox_override("fill", DuelTheme.make_box(fill_bg, fill_bd, 1, 6, 0))

	sh_badge.visible = (shield > 0)
	if shield > 0:
		sh_lbl.text = str(shield)
