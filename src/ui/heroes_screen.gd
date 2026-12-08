class_name HeroesScreen
extends Control

signal back_to_menu_requested
signal battle_with_hero_requested(hero_id: StringName)
signal deckbuilder_for_hero_requested(hero_id: StringName)

var selected_hero_id: StringName = &"sera"

var back_btn: Button
var roster_vbox: VBoxContainer
var detail_panel: PanelContainer
var detail_vbox: VBoxContainer
var _roster_btns: Dictionary = {} # StringName -> PanelContainer
var _keyword_tip_host: Control = null
var _keyword_tip_source: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_screen(initial_hero_id: StringName = &"") -> void:
	CardCatalog.ensure_initialized()
	if not initial_hero_id.is_empty() and CardCatalog.get_hero_def(initial_hero_id) != null:
		selected_hero_id = initial_hero_id
	elif CardCatalog.get_hero_def(selected_hero_id) == null:
		var all_h: Array[HeroDef] = CardCatalog.get_all_heroes()
		if not all_h.is_empty():
			selected_hero_id = all_h[0].id
	_hide_keyword_tip()
	_refresh_roster()
	_refresh_detail()
	focus_default()


func focus_default() -> void:
	if back_btn != null and back_btn.is_visible_in_tree():
		back_btn.grab_focus()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.095, 0.99)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 16)
	margin.add_child(root_vb)

	# Top Header Bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	root_vb.add_child(top_bar)

	back_btn = Button.new()
	back_btn.name = "HeroesBackBtn"
	back_btn.text = "← Main Menu"
	back_btn.custom_minimum_size = Vector2(142, 42)
	back_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(back_btn, &"neutral", false, 10, 14, 6)
	back_btn.pressed.connect(func() -> void:
		_hide_keyword_tip()
		back_to_menu_requested.emit()
	)
	top_bar.add_child(back_btn)

	var title_lbl := Label.new()
	title_lbl.text = "HEROES OF OVERCLOCK"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	top_bar.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Syndicate Dossiers · Lore, Signatures & Playstyles"
	sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	top_bar.add_child(sub_lbl)

	# Main 2-Column Split: Left Roster (32%) | Right Dossier (68%)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root_vb.add_child(split)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.0
	left_panel.custom_minimum_size = Vector2(310, 0)
	left_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 12, 12))
	split.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(left_scroll)

	roster_vbox = VBoxContainer.new()
	roster_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_vbox.add_theme_constant_override("separation", 10)
	left_scroll.add_child(roster_vbox)

	detail_panel = PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 2.2
	detail_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#111726"), DuelTheme.BORDER_BRASS, 2, 14, 22))
	split.add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(detail_scroll)

	detail_vbox = VBoxContainer.new()
	detail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vbox.add_theme_constant_override("separation", 16)
	detail_scroll.add_child(detail_vbox)

	# Floating keyword reminder tooltip layer (mirrors Deckbuilder & DuelScreen)
	_keyword_tip_host = Control.new()
	_keyword_tip_host.visible = false
	_keyword_tip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keyword_tip_host.z_index = 95
	add_child(_keyword_tip_host)

	CardCatalog.ensure_initialized()
	_refresh_roster()
	_refresh_detail()


func _refresh_roster() -> void:
	for ch: Node in roster_vbox.get_children():
		ch.queue_free()
	_roster_btns.clear()

	var crowns: Dictionary = DuelScreen.get_gauntlet_crowns()
	var disp_f: Font = DuelTheme.get_display_font()

	for h: HeroDef in CardCatalog.get_all_heroes():
		var is_sel: bool = (h.id == selected_hero_id)
		var card_p := PanelContainer.new()
		card_p.name = "HeroRoster_%s" % String(h.id)
		card_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_p.mouse_filter = Control.MOUSE_FILTER_STOP
		card_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bg_c: Color = h.accent_color.darkened(0.76) if is_sel else Color("#151c2e")
		var bd_c: Color = h.accent_color.lightened(0.15) if is_sel else h.accent_color.darkened(0.45)
		var sb := DuelTheme.make_box(bg_c, bd_c, 2 if is_sel else 1, 10, 10)
		if is_sel:
			sb.shadow_color = Color(h.accent_color.r, h.accent_color.g, h.accent_color.b, 0.30)
			sb.shadow_size = 7
		card_p.add_theme_stylebox_override("panel", sb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_p.add_child(row)

		var p_frame := PanelContainer.new()
		p_frame.custom_minimum_size = Vector2(64, 64)
		p_frame.clip_contents = true
		p_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), h.accent_color, 2, 8, 0))
		var tex: Texture2D = CardWidget.get_card_art_texture(h.portrait_path)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(64, 64)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p_frame.add_child(tr)
		row.add_child(p_frame)

		var info_vb := VBoxContainer.new()
		info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 4)
		info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(info_vb)

		var name_l := Label.new()
		var crown_prefix: String = "👑 " if bool(crowns.get(String(h.id), false)) else ""
		name_l.text = crown_prefix + h.display_name.to_upper()
		if disp_f != null:
			name_l.add_theme_font_override("font", disp_f)
		name_l.add_theme_font_size_override("font_size", 18)
		name_l.add_theme_color_override("font_color", h.accent_color.lightened(0.25))
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vb.add_child(name_l)

		var sub_l := Label.new()
		sub_l.text = "%s  ·  %s" % [h.subtitle, h.archetype]
		sub_l.add_theme_font_size_override("font_size", 14)
		sub_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_vb.add_child(sub_l)

		var pills := HBoxContainer.new()
		pills.add_theme_constant_override("separation", 6)
		pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pills.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 11, 13.0))
		pills.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 11, 13.0))
		info_vb.add_child(pills)

		var hid: StringName = h.id
		card_p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				selected_hero_id = hid
				DuelAudio.play(&"ui_click", 0.0, 0.04)
				_hide_keyword_tip()
				_refresh_roster()
				_refresh_detail()
		)
		roster_vbox.add_child(card_p)
		_roster_btns[h.id] = card_p


func _refresh_detail() -> void:
	for ch: Node in detail_vbox.get_children():
		ch.queue_free()

	var h: HeroDef = CardCatalog.get_hero_def(selected_hero_id)
	if h == null:
		return

	var disp_f: Font = DuelTheme.get_display_font()
	var crowns: Dictionary = DuelScreen.get_gauntlet_crowns()
	var crowned: bool = bool(crowns.get(String(h.id), false))

	detail_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#111726"), h.accent_color, 2, 14, 22))

	# 1. Hero Identity Header
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 18)
	detail_vbox.add_child(hdr_row)

	var big_port := PanelContainer.new()
	big_port.custom_minimum_size = Vector2(138, 138)
	big_port.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	big_port.clip_contents = true
	var port_sb := DuelTheme.make_box(Color("#0b0f19"), h.accent_color, 2, 12, 0)
	port_sb.shadow_color = Color(h.accent_color.r, h.accent_color.g, h.accent_color.b, 0.35)
	port_sb.shadow_size = 10
	big_port.add_theme_stylebox_override("panel", port_sb)
	var p_tex: Texture2D = CardWidget.get_card_art_texture(h.portrait_path)
	if p_tex != null:
		var ptr := TextureRect.new()
		ptr.texture = p_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ptr.custom_minimum_size = Vector2(138, 138)
		big_port.add_child(ptr)
	hdr_row.add_child(big_port)

	var id_vb := VBoxContainer.new()
	id_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	id_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_vb.add_theme_constant_override("separation", 6)
	hdr_row.add_child(id_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	id_vb.add_child(title_row)

	var h_name := Label.new()
	h_name.text = ("👑 " if crowned else "") + h.display_name.to_upper()
	if disp_f != null:
		h_name.add_theme_font_override("font", disp_f)
	h_name.add_theme_font_size_override("font_size", 34)
	h_name.add_theme_color_override("font_color", h.accent_color.lightened(0.25))
	title_row.add_child(h_name)

	var arch_pill := PanelContainer.new()
	arch_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arch_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(h.accent_color.darkened(0.70), h.accent_color, 1, 8, 10, 4))
	var arch_l := Label.new()
	arch_l.text = h.archetype.to_upper()
	arch_l.add_theme_font_size_override("font_size", 14)
	arch_l.add_theme_color_override("font_color", Color.WHITE)
	arch_pill.add_child(arch_l)
	title_row.add_child(arch_pill)

	var sub_l := Label.new()
	sub_l.text = "%s  ·  %s" % [h.subtitle, h.difficulty]
	sub_l.add_theme_font_size_override("font_size", 17)
	sub_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	id_vb.add_child(sub_l)

	var style_row := HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 8)
	style_row.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 13, 15.0))
	style_row.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 13, 15.0))
	if crowned:
		var c_pill := PanelContainer.new()
		c_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#362810"), DuelTheme.ACCENT_GOLD, 1, 8, 10, 3))
		var c_l := Label.new()
		c_l.text = "👑 GAUNTLET CHAMPION"
		c_l.add_theme_font_size_override("font_size", 13)
		c_l.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		c_pill.add_child(c_l)
		style_row.add_child(c_pill)
	id_vb.add_child(style_row)

	# 2 & 3. Lore + Playstyle side-by-side (caps measure to ~58-68 chars/line per better-typography!)
	var bio_row := HBoxContainer.new()
	bio_row.add_theme_constant_override("separation", 14)
	detail_vbox.add_child(bio_row)

	var lore_box := _make_dossier_section("SYNDICATE DOSSIER", h.lore, DuelTheme.ACCENT_GOLD)
	lore_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio_row.add_child(lore_box)

	var play_box := _make_dossier_section("PLAYSTYLE & GAMEPLAN", h.playstyle, h.accent_color.lightened(0.25))
	play_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio_row.add_child(play_box)

	# 4. Signature Move Showcase (Art + Cost + Power + Rules — hover shows keyword reminders)
	var sig_panel := PanelContainer.new()
	sig_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	sig_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0d1322"), DuelTheme.BORDER_BRASS, 2, 12, 14))
	detail_vbox.add_child(sig_panel)

	var sig_row := HBoxContainer.new()
	sig_row.add_theme_constant_override("separation", 16)
	sig_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_panel.add_child(sig_row)

	var sig_art_frame := PanelContainer.new()
	sig_art_frame.custom_minimum_size = Vector2(224, 126)
	sig_art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sig_art_frame.clip_contents = true
	sig_art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_art_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), h.accent_color, 2, 8, 0))
	var sig_tex: Texture2D = CardWidget.get_card_art_texture(h.signature_art_path)
	if sig_tex != null:
		var str_rect := TextureRect.new()
		str_rect.texture = sig_tex
		str_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		str_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		str_rect.custom_minimum_size = Vector2(224, 126)
		str_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sig_art_frame.add_child(str_rect)
	sig_row.add_child(sig_art_frame)

	var sig_info := VBoxContainer.new()
	sig_info.alignment = BoxContainer.ALIGNMENT_CENTER
	sig_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sig_info.add_theme_constant_override("separation", 6)
	sig_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_row.add_child(sig_info)

	var sig_kicker := Label.new()
	sig_kicker.text = "SIGNATURE MOVE"
	sig_kicker.add_theme_font_size_override("font_size", 14)
	sig_kicker.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	sig_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_info.add_child(sig_kicker)

	var sig_title := Label.new()
	sig_title.text = "%s   ·   Cost %d   ·   %d PWR" % [h.signature_name.to_upper(), h.signature_cost, h.signature_power]
	if disp_f != null:
		sig_title.add_theme_font_override("font", disp_f)
	sig_title.add_theme_font_size_override("font_size", 22)
	sig_title.add_theme_color_override("font_color", Color.WHITE)
	sig_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_info.add_child(sig_title)

	var sig_rtl := RichTextLabel.new()
	sig_rtl.bbcode_enabled = true
	sig_rtl.fit_content = true
	sig_rtl.scroll_active = false
	sig_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_rtl.add_theme_font_size_override("normal_font_size", 17)
	sig_rtl.add_theme_constant_override("line_separation", 5)
	sig_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	sig_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_rtl.text = DuelIcon.format_syndicate_bbcode(h.signature_text, 17, true)
	sig_info.add_child(sig_rtl)

	var h_sig: HeroDef = h
	sig_panel.mouse_entered.connect(func() -> void: _show_hero_sig_tip(h_sig, sig_panel))
	sig_panel.mouse_exited.connect(func() -> void: _hide_keyword_tip(sig_panel))

	# 5. Footer CTA Row
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 12)
	detail_vbox.add_child(cta_row)

	var play_btn := Button.new()
	play_btn.name = "BattleAsHeroBtn"
	play_btn.text = "⚔  BATTLE AS %s" % h.display_name.to_upper()
	play_btn.custom_minimum_size = Vector2(230, 48)
	play_btn.add_theme_font_size_override("font_size", 17)
	DuelTheme.style_action_button(play_btn, &"primary", true, 12, 18, 8)
	var hid_cta: StringName = h.id
	play_btn.pressed.connect(func() -> void:
		_hide_keyword_tip()
		battle_with_hero_requested.emit(hid_cta)
	)
	cta_row.add_child(play_btn)

	var deck_btn := Button.new()
	deck_btn.text = "✦  BUILD %s DECK" % h.display_name.to_upper()
	deck_btn.custom_minimum_size = Vector2(210, 48)
	deck_btn.add_theme_font_size_override("font_size", 16)
	DuelTheme.style_action_button(deck_btn, &"accent", true, 12, 16, 8)
	deck_btn.pressed.connect(func() -> void:
		_hide_keyword_tip()
		deckbuilder_for_hero_requested.emit(hid_cta)
	)
	cta_row.add_child(deck_btn)


func _make_dossier_section(heading: String, body_text: String, heading_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0d1322"), Color("#24304a"), 1, 12, 18))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	p.add_child(vb)

	var hdr := Label.new()
	hdr.text = heading
	var df: Font = DuelTheme.get_display_font()
	if df != null:
		hdr.add_theme_font_override("font", df)
	hdr.add_theme_font_size_override("font_size", 15)
	hdr.add_theme_color_override("font_color", heading_col)
	vb.add_child(hdr)

	var body := Label.new()
	body.text = body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 17)
	body.add_theme_constant_override("line_spacing", 6)
	body.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY)
	vb.add_child(body)
	return p


func _show_hero_sig_tip(h: HeroDef, anchor: Control) -> void:
	if _keyword_tip_host == null or h == null or anchor == null:
		return
	var rem_p: PanelContainer = DuelIcon.build_hero_signature_reminder_panel(h)
	if rem_p == null:
		_hide_keyword_tip()
		return
	for ch: Node in _keyword_tip_host.get_children():
		_keyword_tip_host.remove_child(ch)
		ch.queue_free()
	_keyword_tip_host.add_child(rem_p)
	var min_sz: Vector2 = rem_p.get_combined_minimum_size()
	var tip_sz := Vector2(maxf(256.0, min_sz.x), maxf(64.0, min_sz.y))
	rem_p.size = tip_sz
	_keyword_tip_host.size = tip_sz

	var vp_sz: Vector2 = get_viewport_rect().size
	var a_rect: Rect2 = anchor.get_global_rect()
	var tx: float
	var ty: float
	if a_rect.end.x + 12.0 + tip_sz.x <= vp_sz.x - 10.0:
		tx = a_rect.end.x + 12.0
		ty = clampf(a_rect.position.y, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 12.0))
	elif a_rect.end.y + 10.0 + tip_sz.y <= vp_sz.y - 10.0:
		tx = clampf(a_rect.position.x + 240.0, 10.0, maxf(10.0, vp_sz.x - tip_sz.x - 10.0))
		ty = a_rect.end.y + 10.0
	else:
		tx = clampf(a_rect.position.x - tip_sz.x - 12.0, 8.0, maxf(8.0, vp_sz.x - tip_sz.x - 8.0))
		ty = clampf(a_rect.position.y, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 12.0))
	_keyword_tip_host.position = Vector2(roundf(tx), roundf(ty))
	_keyword_tip_source = anchor
	_keyword_tip_host.visible = true


func _hide_keyword_tip(source: Control = null) -> void:
	if source != null and _keyword_tip_source != null and source != _keyword_tip_source:
		return
	_keyword_tip_source = null
	if _keyword_tip_host != null:
		_keyword_tip_host.visible = false
