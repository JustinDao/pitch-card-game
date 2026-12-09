class_name SplashMenu
extends Control

const SPLASH_KEY_ART_PATH: String = "res://assets/art/ui/splash_clash.png"

signal battle_requested
signal heroes_requested
signal tutorial_requested
signal deckbuilder_requested
signal gallery_requested
signal settings_requested
signal quit_requested

var battle_btn: Button
var heroes_btn: Button
var tutorial_btn: Button
var deckbuilder_btn: Button
var gallery_btn: Button
var settings_btn: Button
var quit_btn: Button
var crown_badge_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func focus_default() -> void:
	if battle_btn != null and battle_btn.is_visible_in_tree():
		battle_btn.grab_focus()


func refresh_counts() -> void:
	if crown_badge_lbl == null:
		return
	var crowns: Dictionary = DuelScreen.get_gauntlet_crowns()
	var n_crowns: int = 0
	for k: Variant in crowns.keys():
		if bool(crowns[k]):
			n_crowns += 1
	var total_heroes: int = CardCatalog.get_all_heroes().size()
	crown_badge_lbl.visible = (n_crowns > 0)
	if n_crowns > 0:
		crown_badge_lbl.text = "👑  Gauntlet Crowns: %d / %d" % [n_crowns, total_heroes]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.095, 0.98)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var outer_panel := PanelContainer.new()
	outer_panel.custom_minimum_size = Vector2(1020, 0)
	var outer_sb := DuelTheme.make_box(Color("#0f1524"), DuelTheme.BORDER_BRASS, 2, 16, 28)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	outer_sb.shadow_size = 20
	outer_panel.add_theme_stylebox_override("panel", outer_sb)
	center.add_child(outer_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	outer_panel.add_child(vb)

	var disp_f: Font = DuelTheme.get_display_font()

	var title_vb := VBoxContainer.new()
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 4)
	vb.add_child(title_vb)

	var title_lbl := Label.new()
	title_lbl.text = "OVERCLOCK"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_lbl.add_theme_font_size_override("font_size", 62)
	title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	title_vb.add_child(title_lbl)

	var tagline_lbl := Label.new()
	tagline_lbl.text = "1v1 Arcane-Punk Tactical Card Battler"
	tagline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline_lbl.add_theme_font_size_override("font_size", 17)
	tagline_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	title_vb.add_child(tagline_lbl)

	crown_badge_lbl = Label.new()
	crown_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crown_badge_lbl.add_theme_font_size_override("font_size", 16)
	crown_badge_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	crown_badge_lbl.visible = false
	title_vb.add_child(crown_badge_lbl)

	# Widescreen Syndicate Clash Key-Art Banner (clean visual centerpiece, no Hero name clutter)
	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(960, 376)
	art_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art_frame.clip_contents = true
	var art_sb := DuelTheme.make_box(Color("#080c16"), DuelTheme.BORDER_BRASS, 2, 12, 0)
	art_sb.shadow_color = Color(0.22, 0.74, 0.97, 0.18)
	art_sb.shadow_size = 14
	art_frame.add_theme_stylebox_override("panel", art_sb)
	vb.add_child(art_frame)

	var art_tex: Texture2D = CardWidget.get_card_art_texture(SPLASH_KEY_ART_PATH)
	if art_tex != null:
		var tr := TextureRect.new()
		tr.texture = art_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(920, 344)
		art_frame.add_child(tr)

	# Row 1: Primary Game Modes (54px tactile CTAs)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	battle_btn = Button.new()
	battle_btn.text = "⚔  BATTLE"
	battle_btn.custom_minimum_size = Vector2(204, 54)
	battle_btn.add_theme_font_size_override("font_size", 19)
	DuelTheme.style_action_button(battle_btn, &"primary", true, 12, 18, 8)
	battle_btn.pressed.connect(func() -> void: battle_requested.emit())
	btn_row.add_child(battle_btn)

	heroes_btn = Button.new()
	heroes_btn.name = "HeroesBtn"
	heroes_btn.text = "★  HEROES"
	heroes_btn.custom_minimum_size = Vector2(180, 54)
	heroes_btn.add_theme_font_size_override("font_size", 18)
	DuelTheme.style_action_button(heroes_btn, &"info", true, 12, 16, 8)
	heroes_btn.pressed.connect(func() -> void: heroes_requested.emit())
	btn_row.add_child(heroes_btn)

	deckbuilder_btn = Button.new()
	deckbuilder_btn.text = "✦  DECKS"
	deckbuilder_btn.custom_minimum_size = Vector2(176, 54)
	deckbuilder_btn.add_theme_font_size_override("font_size", 18)
	DuelTheme.style_action_button(deckbuilder_btn, &"accent", true, 12, 16, 8)
	deckbuilder_btn.pressed.connect(func() -> void: deckbuilder_requested.emit())
	btn_row.add_child(deckbuilder_btn)

	gallery_btn = Button.new()
	gallery_btn.name = "GalleryBtn"
	gallery_btn.text = "▦  GALLERY"
	gallery_btn.custom_minimum_size = Vector2(180, 54)
	gallery_btn.add_theme_font_size_override("font_size", 18)
	DuelTheme.style_action_button(gallery_btn, &"arcane", true, 12, 16, 8)
	gallery_btn.pressed.connect(func() -> void: gallery_requested.emit())
	btn_row.add_child(gallery_btn)

	# Row 2: Secondary Utility Row (Tutorial, Settings, Quit — sleek 42px)
	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 12)
	vb.add_child(util_row)

	tutorial_btn = Button.new()
	tutorial_btn.name = "TutorialBtn"
	tutorial_btn.text = "?  Tutorial"
	tutorial_btn.custom_minimum_size = Vector2(152, 42)
	tutorial_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(tutorial_btn, &"neutral", false, 10, 14, 6)
	tutorial_btn.pressed.connect(func() -> void: tutorial_requested.emit())
	util_row.add_child(tutorial_btn)

	settings_btn = Button.new()
	settings_btn.text = "⚙  Settings"
	settings_btn.custom_minimum_size = Vector2(142, 42)
	settings_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(settings_btn, &"neutral", false, 10, 14, 6)
	settings_btn.pressed.connect(func() -> void: settings_requested.emit())
	util_row.add_child(settings_btn)

	quit_btn = Button.new()
	quit_btn.text = "Quit"
	quit_btn.custom_minimum_size = Vector2(110, 42)
	quit_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(quit_btn, &"neutral", false, 10, 14, 6)
	quit_btn.pressed.connect(func() -> void: quit_requested.emit())
	util_row.add_child(quit_btn)

	CardCatalog.ensure_initialized()
	refresh_counts()
