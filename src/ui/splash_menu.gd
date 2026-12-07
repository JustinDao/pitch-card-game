class_name SplashMenu
extends Control

signal battle_requested
signal tutorial_requested
signal deckbuilder_requested
signal settings_requested
signal quit_requested

var battle_btn: Button
var tutorial_btn: Button
var deckbuilder_btn: Button
var settings_btn: Button
var quit_btn: Button
var _hero_name_labels: Dictionary = {} # StringName -> Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func focus_default() -> void:
	if battle_btn != null and battle_btn.is_visible_in_tree():
		battle_btn.grab_focus()


func refresh_counts() -> void:
	var crowns: Dictionary = DuelScreen.get_gauntlet_crowns()
	for h: HeroDef in CardCatalog.get_all_heroes():
		var lbl: Label = _hero_name_labels.get(h.id, null) as Label
		if lbl != null:
			var prefix: String = "👑 " if bool(crowns.get(String(h.id), false)) else ""
			lbl.text = prefix + h.display_name.to_upper()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.095, 0.98)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var outer_panel := PanelContainer.new()
	outer_panel.custom_minimum_size = Vector2(980, 0)
	outer_panel.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_box(Color("#0f1524"), DuelTheme.BORDER_BRASS, 2, 16, 32)
	)
	center.add_child(outer_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 24)
	outer_panel.add_child(vb)

	var title_lbl := Label.new()
	title_lbl.text = "OVERCLOCK"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_lbl.add_theme_font_size_override("font_size", 62)
	title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	vb.add_child(title_lbl)

	# 4-Hero Portrait Showcase Strip
	var hero_strip := HBoxContainer.new()
	hero_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_strip.add_theme_constant_override("separation", 16)
	vb.add_child(hero_strip)

	CardCatalog.ensure_initialized()
	_hero_name_labels.clear()
	var crowns: Dictionary = DuelScreen.get_gauntlet_crowns()
	for h: HeroDef in CardCatalog.get_all_heroes():
		var card_p := PanelContainer.new()
		card_p.custom_minimum_size = Vector2(166, 0)
		card_p.add_theme_stylebox_override(
			"panel",
			DuelTheme.make_box(Color("#151c2e"), h.accent_color.darkened(0.15), 2, 10, 12)
		)
		hero_strip.add_child(card_p)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 8)
		card_p.add_child(cv)

		var port_frame := PanelContainer.new()
		port_frame.custom_minimum_size = Vector2(134, 134)
		port_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		port_frame.clip_contents = true
		port_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), h.accent_color, 2, 8, 0))
		cv.add_child(port_frame)

		var tex: Texture2D = CardWidget.get_card_art_texture(h.portrait_path)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(134, 134)
			port_frame.add_child(tr)

		var h_name := Label.new()
		var crown_prefix: String = "👑 " if bool(crowns.get(String(h.id), false)) else ""
		h_name.text = crown_prefix + h.display_name.to_upper()
		h_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if disp_f != null:
			h_name.add_theme_font_override("font", disp_f)
		h_name.add_theme_font_size_override("font_size", 19)
		h_name.add_theme_color_override("font_color", h.accent_color.lightened(0.25))
		cv.add_child(h_name)
		_hero_name_labels[h.id] = h_name

		var pills := HBoxContainer.new()
		pills.alignment = BoxContainer.ALIGNMENT_CENTER
		pills.add_theme_constant_override("separation", 6)
		cv.add_child(pills)
		pills.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 12, 14.0))
		pills.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 12, 14.0))

	# Action Buttons Row
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	battle_btn = Button.new()
	battle_btn.text = "⚔  BATTLE"
	battle_btn.custom_minimum_size = Vector2(200, 56)
	battle_btn.add_theme_font_size_override("font_size", 20)
	DuelTheme.style_action_button(battle_btn, &"primary", true, 12, 18, 8)
	battle_btn.pressed.connect(func() -> void: battle_requested.emit())
	btn_row.add_child(battle_btn)

	tutorial_btn = Button.new()
	tutorial_btn.name = "TutorialBtn"
	tutorial_btn.text = "?  TUTORIAL"
	tutorial_btn.custom_minimum_size = Vector2(180, 56)
	tutorial_btn.add_theme_font_size_override("font_size", 19)
	DuelTheme.style_action_button(tutorial_btn, &"info", true, 12, 16, 8)
	tutorial_btn.pressed.connect(func() -> void: tutorial_requested.emit())
	btn_row.add_child(tutorial_btn)

	deckbuilder_btn = Button.new()
	deckbuilder_btn.text = "✦  DECKBUILDER"
	deckbuilder_btn.custom_minimum_size = Vector2(205, 56)
	deckbuilder_btn.add_theme_font_size_override("font_size", 19)
	DuelTheme.style_action_button(deckbuilder_btn, &"accent", true, 12, 16, 8)
	deckbuilder_btn.pressed.connect(func() -> void: deckbuilder_requested.emit())
	btn_row.add_child(deckbuilder_btn)

	settings_btn = Button.new()
	settings_btn.text = "⚙  Settings"
	settings_btn.custom_minimum_size = Vector2(138, 56)
	settings_btn.add_theme_font_size_override("font_size", 17)
	DuelTheme.style_action_button(settings_btn, &"neutral", false, 12, 14, 8)
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	btn_row.add_child(settings_btn)

	quit_btn = Button.new()
	quit_btn.text = "Quit"
	quit_btn.custom_minimum_size = Vector2(98, 56)
	quit_btn.add_theme_font_size_override("font_size", 17)
	DuelTheme.style_action_button(quit_btn, &"neutral", false, 12, 14, 8)
	quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	btn_row.add_child(quit_btn)
