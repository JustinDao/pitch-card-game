class_name HeroTotemWidget
extends PanelContainer

# Symmetric Hero Totem component used for BOTH Rival (Top-Left) and Player (Bottom-Left)
# in DuelScreen so portrait sizing, HP/Shield bars, typography, and spacing stay 100% identical.

var is_rival: bool = false
var portrait_box: PanelContainer
var portrait_tex: TextureRect
var portrait_mat: ShaderMaterial
var name_lbl: Label
var deck_lbl: Label
var status_pill: PanelContainer
var status_lbl: Label
var hp_bar: ProgressBar
var hp_val_lbl: Label
var shield_badge: PanelContainer
var shield_lbl: Label
var sig_btn: Button
var sig_card_panel: PanelContainer
var sig_art_tex: TextureRect
var sig_name_lbl: Label
var sig_cost_pill: PanelContainer
var sig_cost_dot: Panel
var sig_cost_lbl: Label
var sig_rules_lbl: Label
var pills_box: BoxContainer
var undo_btn: Button
var scrap_btn: Button


func build(p_is_rival: bool) -> void:
	is_rival = p_is_rival
	name = "RivalHeroTotem" if is_rival else "PlayerHeroTotem"
	var border_col: Color = DuelTheme.BORDER_SUBTLE if is_rival else DuelTheme.BORDER_BRASS
	add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, border_col, 2, 12, 10))

	var disp_f: Font = DuelTheme.get_display_font()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)

	# 1. Header: 80x80 Framed Portrait + Hero Name / Deck / Revenge
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	var port: Dictionary = UiComponents.make_hero_portrait(Vector2(80, 80), border_col, true, 8)
	portrait_box = port["box"] as PanelContainer
	portrait_tex = port["tex"] as TextureRect
	portrait_mat = port["mat"] as ShaderMaterial
	hdr.add_child(portrait_box)

	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	id_col.add_theme_constant_override("separation", 3)
	hdr.add_child(id_col)

	name_lbl = DuelTheme.make_label("Rival" if is_rival else "Sera", &"title", DuelTheme.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true)
	id_col.add_child(name_lbl)

	deck_lbl = DuelTheme.make_label("Deck 20", &"ui", DuelTheme.TEXT_MUTED)
	id_col.add_child(deck_lbl)

	status_pill = PanelContainer.new()
	status_pill.visible = false
	status_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#3b1220"), Color("#f43f5e"), 1, 6, 8, 2))
	status_lbl = Label.new()
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", Color("#fecdd3"))
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_pill.add_child(status_lbl)
	id_col.add_child(status_pill)

	# 2. HP Bar + Docked Shield Badge
	var hp_ui: Dictionary = UiComponents.make_hp_shield_cluster(132.0, 26.0)
	hp_bar = hp_ui["bar"] as ProgressBar
	hp_val_lbl = hp_ui["val_lbl"] as Label
	shield_badge = hp_ui["sh_badge"] as PanelContainer
	shield_lbl = hp_ui["sh_lbl"] as Label
	vb.add_child(hp_ui["row"] as Control)

	# 3. Prominent Visual Hero Signature Card (Art + Name + Cost Plate + Inline Rules + Activate CTA!)
	sig_card_panel = PanelContainer.new()
	sig_card_panel.name = "SignatureCardPanel"
	sig_card_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#101728"), Color("#2c3c5c"), 2, 10, 8))
	vb.add_child(sig_card_panel)

	var sig_vb := VBoxContainer.new()
	sig_vb.add_theme_constant_override("separation", 5)
	sig_vb.mouse_filter = Control.MOUSE_FILTER_PASS
	sig_card_panel.add_child(sig_vb)

	var sig_top := HBoxContainer.new()
	sig_top.add_theme_constant_override("separation", 8)
	sig_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_vb.add_child(sig_top)

	var sig_art_box := PanelContainer.new()
	sig_art_box.custom_minimum_size = Vector2(46, 46)
	sig_art_box.clip_contents = true
	sig_art_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sig_art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_art_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), DuelTheme.BORDER_BRASS.darkened(0.2), 1, 6, 0))
	sig_art_tex = TextureRect.new()
	sig_art_tex.custom_minimum_size = Vector2(46, 46)
	sig_art_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sig_art_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sig_art_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_art_box.add_child(sig_art_tex)
	sig_top.add_child(sig_art_box)

	var sig_meta := VBoxContainer.new()
	sig_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sig_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	sig_meta.add_theme_constant_override("separation", 2)
	sig_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_top.add_child(sig_meta)

	var sig_kicker := Label.new()
	sig_kicker.text = "SIGNATURE"
	if disp_f != null:
		sig_kicker.add_theme_font_override("font", disp_f)
	sig_kicker.add_theme_font_size_override("font_size", 13)
	sig_kicker.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	sig_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_meta.add_child(sig_kicker)

	sig_name_lbl = DuelTheme.make_label("Signature", &"ui", Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	if disp_f != null:
		sig_name_lbl.add_theme_font_override("font", disp_f)
	sig_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_meta.add_child(sig_name_lbl)

	sig_cost_pill = PanelContainer.new()
	sig_cost_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sig_cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_cost_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#172033"), DuelTheme.ACCENT_GOLD, 1, 8, 8, 3))
	var cp_h := HBoxContainer.new()
	cp_h.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_h.add_theme_constant_override("separation", 4)
	cp_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_cost_pill.add_child(cp_h)

	sig_cost_dot = Panel.new()
	sig_cost_dot.custom_minimum_size = Vector2(8.0, 8.0)
	sig_cost_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sig_cost_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = Color("#fef08a")
	dot_sb.set_corner_radius_all(4)
	sig_cost_dot.add_theme_stylebox_override("panel", dot_sb)
	cp_h.add_child(sig_cost_dot)

	sig_cost_lbl = Label.new()
	sig_cost_lbl.text = "2"
	sig_cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if disp_f != null:
		sig_cost_lbl.add_theme_font_override("font", disp_f)
	sig_cost_lbl.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
	sig_cost_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	sig_cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_h.add_child(sig_cost_lbl)
	sig_top.add_child(sig_cost_pill)

	sig_rules_lbl = Label.new()
	sig_rules_lbl.text = ""
	sig_rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_rules_lbl.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
	sig_rules_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	sig_rules_lbl.add_theme_constant_override("line_spacing", 2)
	sig_rules_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_vb.add_child(sig_rules_lbl)

	if not is_rival:
		sig_btn = Button.new()
		sig_btn.text = "Activate Signature"
		sig_btn.icon = DuelIcon.get_kind_texture(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 15)
		sig_btn.clip_text = true
		sig_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sig_btn.custom_minimum_size = Vector2(0.0, 36.0)
		sig_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if disp_f != null:
			sig_btn.add_theme_font_override("font", disp_f)
		sig_btn.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
		sig_vb.add_child(sig_btn)

	# 4. Resource Stack (Rival: HBox [Act | Charge], Player: VBox [Act | Charge] + Buffs)
	pills_box = HBoxContainer.new() if is_rival else VBoxContainer.new()
	pills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pills_box.add_theme_constant_override("separation", 6)
	vb.add_child(pills_box)

	# 5. Footer Utility Row (Rival Scrap | Player Undo + Scrap)
	if is_rival:
		scrap_btn = Button.new()
		scrap_btn.text = "Rival Scrap (0)"
		scrap_btn.custom_minimum_size = Vector2(0.0, 32.0)
		scrap_btn.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
		DuelTheme.style_action_button(scrap_btn, &"neutral", false, 8, 10, 4)
		vb.add_child(scrap_btn)
	else:
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", 6)
		vb.add_child(foot)

		undo_btn = Button.new()
		undo_btn.text = "↺ Undo"
		undo_btn.custom_minimum_size = Vector2(0.0, 32.0)
		undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		undo_btn.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
		DuelTheme.style_action_button(undo_btn, &"neutral", false, 8, 10, 4)
		foot.add_child(undo_btn)

		scrap_btn = Button.new()
		scrap_btn.text = "Scrap (0)"
		scrap_btn.custom_minimum_size = Vector2(0.0, 32.0)
		scrap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scrap_btn.add_theme_font_size_override("font_size", DuelTheme.FONT_BADGE)
		DuelTheme.style_action_button(scrap_btn, &"neutral", false, 8, 10, 4)
		foot.add_child(scrap_btn)


func update_signature_card(hero: HeroDef, eff_cost: int, can_activate: bool, used_this_turn: bool) -> void:
	if hero == null or sig_card_panel == null:
		return
	var accent: Color = hero.accent_color
	if sig_art_tex != null:
		sig_art_tex.texture = CardWidget.get_card_art_texture(hero.signature_art_path)
	if sig_name_lbl != null:
		sig_name_lbl.text = hero.signature_name
		sig_name_lbl.add_theme_color_override("font_color", Color("#fffbeb") if can_activate else (Color("#94a3b8") if used_this_turn else Color.WHITE))
	var show_dot: bool = (not used_this_turn and eff_cost > 0)
	if sig_cost_dot != null:
		sig_cost_dot.visible = show_dot
	var cost_str: String = "USED" if used_this_turn else ("FREE" if eff_cost == 0 else str(eff_cost))
	if sig_cost_lbl != null:
		sig_cost_lbl.text = cost_str
		sig_cost_lbl.add_theme_color_override("font_color", Color("#64748b") if used_this_turn else (Color("#86efac") if eff_cost == 0 else Color("#fef08a")))
	if sig_cost_pill != null:
		var cp_bd: Color = Color("#334155") if used_this_turn else (Color("#4ade80") if eff_cost == 0 else DuelTheme.ACCENT_GOLD)
		var cp_bg: Color = Color("#0f1522") if used_this_turn else (Color("#064e3b") if eff_cost == 0 else Color("#2a200d"))
		sig_cost_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(cp_bg, cp_bd, 1, 8, 8, 3))
	if sig_rules_lbl != null:
		# Strip redundant "Cost N: " prefix since the Cost Plate displays it boldly!
		var txt: String = hero.signature_text
		var colon_i: int = txt.find(": ")
		if txt.begins_with("Cost ") and colon_i > 0 and colon_i < 12:
			txt = txt.substr(colon_i + 2)
		sig_rules_lbl.text = txt
		sig_rules_lbl.add_theme_color_override("font_color", Color("#64748b") if used_this_turn else Color("#dbe4f3"))

	if can_activate:
		var sb := DuelTheme.make_beveled_box(
			accent.darkened(0.74),
			accent.lightened(0.20),
			3, 10, 8, 8,
			Color(accent.r, accent.g, accent.b, 0.36), 8
		)
		sig_card_panel.add_theme_stylebox_override("panel", sb)
	elif used_this_turn:
		sig_card_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c101b"), Color("#222c42"), 1, 10, 8))
	else:
		sig_card_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#11192b"), accent.darkened(0.32), 2, 10, 8))
