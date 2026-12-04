class_name BattleSetupScreen
extends Control

signal back_to_menu_requested
signal open_deckbuilder_requested(deck_id: String)
signal start_duel_requested(hero_id: StringName, player_goes_first: bool, rival_hero_id: StringName, deck_card_ids: Array[StringName])

var selected_deck_id: String = "preset_sera"
var selected_rival_id: StringName = &"random"
var turn_order_mode: String = "first" # "first" | "second" | "random"

var back_btn: Button
var deck_list_vbox: VBoxContainer
var preview_box: PanelContainer
var preview_port: TextureRect
var preview_name_lbl: Label
var preview_hero_lbl: Label
var preview_pills_row: HBoxContainer
var preview_sig_lbl: RichTextLabel
var preview_curve_lbl: Label
var preview_edit_btn: Button
var rival_btns: Dictionary = {}
var order_btns: Dictionary = {}
var start_duel_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh_decks()


func focus_default() -> void:
	if start_duel_btn != null and not start_duel_btn.disabled and start_duel_btn.is_visible_in_tree():
		start_duel_btn.grab_focus()
	elif back_btn != null and back_btn.is_visible_in_tree():
		back_btn.grab_focus()


func refresh_decks(preselect_deck_id: String = "") -> void:
	CardCatalog.ensure_initialized()
	var all_decks: Array[Dictionary] = DeckStore.get_all_decks()
	if not preselect_deck_id.is_empty():
		selected_deck_id = preselect_deck_id

	var found: bool = false
	for d: Dictionary in all_decks:
		if String(d.get("id", "")) == selected_deck_id:
			found = true
			break
	if not found and not all_decks.is_empty():
		selected_deck_id = String(all_decks[0].get("id", "preset_sera"))

	_rebuild_deck_list(all_decks)
	_refresh_preview()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.095, 0.99)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# HEADER
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root.add_child(hdr)

	back_btn = Button.new()
	back_btn.name = "BattleBackBtn"
	back_btn.text = "← Menu"
	back_btn.pressed.connect(func() -> void: back_to_menu_requested.emit())
	hdr.add_child(back_btn)

	var title := Label.new()
	title.text = "BATTLE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr.add_child(title)

	var db_btn := Button.new()
	db_btn.text = "✦ Deckbuilder"
	db_btn.pressed.connect(func() -> void: open_deckbuilder_requested.emit(""))
	hdr.add_child(db_btn)

	# BODY SPLIT
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	root.add_child(split)

	# LEFT: DECK LIST
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.25
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 12))
	split.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vb)

	var left_hdr := Label.new()
	left_hdr.text = "DECKS"
	left_hdr.add_theme_font_size_override("font_size", 15)
	left_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	left_vb.add_child(left_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vb.add_child(sc)

	deck_list_vbox = VBoxContainer.new()
	deck_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_list_vbox.add_theme_constant_override("separation", 8)
	sc.add_child(deck_list_vbox)

	# RIGHT: SELECTED DECK + OPPONENT + TURN ORDER + LAUNCH
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	split.add_child(right_col)

	# 1. Selected Deck Preview
	preview_box = PanelContainer.new()
	preview_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 10, 14))
	right_col.add_child(preview_box)

	var prev_vb := VBoxContainer.new()
	prev_vb.add_theme_constant_override("separation", 8)
	preview_box.add_child(prev_vb)

	var prev_top := HBoxContainer.new()
	prev_top.add_theme_constant_override("separation", 12)
	prev_vb.add_child(prev_top)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(82, 82)
	port_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), DuelTheme.BORDER_BRASS, 2, 8, 2))
	prev_top.add_child(port_frame)

	preview_port = TextureRect.new()
	preview_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port_frame.add_child(preview_port)

	var prev_info := VBoxContainer.new()
	prev_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_info.add_theme_constant_override("separation", 4)
	prev_top.add_child(prev_info)

	preview_name_lbl = Label.new()
	preview_name_lbl.add_theme_font_size_override("font_size", 18)
	preview_name_lbl.clip_text = true
	prev_info.add_child(preview_name_lbl)

	preview_hero_lbl = Label.new()
	preview_hero_lbl.add_theme_font_size_override("font_size", 13)
	preview_hero_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	prev_info.add_child(preview_hero_lbl)

	preview_pills_row = HBoxContainer.new()
	preview_pills_row.add_theme_constant_override("separation", 6)
	prev_info.add_child(preview_pills_row)

	preview_sig_lbl = RichTextLabel.new()
	preview_sig_lbl.bbcode_enabled = true
	preview_sig_lbl.fit_content = true
	preview_sig_lbl.scroll_active = false
	preview_sig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_sig_lbl.add_theme_font_size_override("normal_font_size", 13)
	preview_sig_lbl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	prev_vb.add_child(preview_sig_lbl)

	preview_curve_lbl = Label.new()
	preview_curve_lbl.add_theme_font_size_override("font_size", 13)
	preview_curve_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	preview_curve_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prev_vb.add_child(preview_curve_lbl)

	var edit_row := HBoxContainer.new()
	prev_vb.add_child(edit_row)

	preview_edit_btn = Button.new()
	preview_edit_btn.text = "Edit"
	preview_edit_btn.pressed.connect(func() -> void: open_deckbuilder_requested.emit(selected_deck_id))
	edit_row.add_child(preview_edit_btn)

	# 2. Opponent Hero Picker
	var opp_panel := PanelContainer.new()
	opp_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 12))
	right_col.add_child(opp_panel)

	var opp_vb := VBoxContainer.new()
	opp_vb.add_theme_constant_override("separation", 8)
	opp_panel.add_child(opp_vb)

	var opp_lbl := Label.new()
	opp_lbl.text = "OPPONENT"
	opp_lbl.add_theme_font_size_override("font_size", 14)
	opp_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	opp_vb.add_child(opp_lbl)

	var opp_flow := HFlowContainer.new()
	opp_flow.add_theme_constant_override("h_separation", 8)
	opp_flow.add_theme_constant_override("v_separation", 6)
	opp_vb.add_child(opp_flow)

	rival_btns.clear()
	for opt: Dictionary in [
		{"id": &"random", "label": "Random"},
		{"id": &"sera", "label": "Sera"},
		{"id": &"kade", "label": "Kade"},
		{"id": &"lyra", "label": "Lyra"},
		{"id": &"vane", "label": "Vane"},
	]:
		var rid: StringName = opt["id"] as StringName
		var rb := Button.new()
		rb.text = String(opt["label"])
		rb.pressed.connect(func() -> void: _set_rival(rid))
		opp_flow.add_child(rb)
		rival_btns[rid] = rb
	_set_rival(&"random")

	# 3. Turn Order Picker
	var ord_panel := PanelContainer.new()
	ord_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 12))
	right_col.add_child(ord_panel)

	var ord_vb := VBoxContainer.new()
	ord_vb.add_theme_constant_override("separation", 8)
	ord_panel.add_child(ord_vb)

	var ord_lbl := Label.new()
	ord_lbl.text = "TURN ORDER"
	ord_lbl.add_theme_font_size_override("font_size", 13)
	ord_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	ord_vb.add_child(ord_lbl)

	var ord_row := HBoxContainer.new()
	ord_row.add_theme_constant_override("separation", 8)
	ord_vb.add_child(ord_row)

	order_btns.clear()
	for o_opt: Dictionary in [
		{"id": "first", "label": "Go 1st"},
		{"id": "second", "label": "2nd (+Surge)"},
		{"id": "random", "label": "Random"},
	]:
		var oid: String = String(o_opt["id"])
		var ob := Button.new()
		ob.text = String(o_opt["label"])
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.pressed.connect(func() -> void: _set_turn_order(oid))
		ord_row.add_child(ob)
		order_btns[oid] = ob
	_set_turn_order("first")

	# 4. START DUEL CTA
	start_duel_btn = Button.new()
	start_duel_btn.name = "StartDuelBtn"
	start_duel_btn.text = "⚔   START DUEL"
	start_duel_btn.custom_minimum_size = Vector2(0, 50)
	start_duel_btn.add_theme_font_size_override("font_size", 19)
	start_duel_btn.add_theme_stylebox_override("normal", DuelTheme.make_box(Color("#12362a"), DuelTheme.ACCENT_PLAYABLE, 2, 10, 10))
	start_duel_btn.add_theme_stylebox_override("hover", DuelTheme.make_box(Color("#1b4f3d"), DuelTheme.ACCENT_PLAYABLE.lightened(0.2), 2, 10, 10))
	start_duel_btn.add_theme_stylebox_override("focus", DuelTheme.make_box(Color("#1b4f3d"), DuelTheme.ACCENT_GOLD, 2, 10, 10))
	start_duel_btn.pressed.connect(_on_start_duel_pressed)
	right_col.add_child(start_duel_btn)


func _rebuild_deck_list(all_decks: Array[Dictionary]) -> void:
	for ch: Node in deck_list_vbox.get_children():
		deck_list_vbox.remove_child(ch)
		ch.queue_free()

	var custom_decks: Array[Dictionary] = []
	var preset_decks: Array[Dictionary] = []
	for d: Dictionary in all_decks:
		if bool(d.get("is_preset", false)):
			preset_decks.append(d)
		else:
			custom_decks.append(d)

	if not custom_decks.is_empty():
		var c_hdr := Label.new()
		c_hdr.text = "CUSTOM DECKS (%d)" % custom_decks.size()
		c_hdr.add_theme_font_size_override("font_size", 12)
		c_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
		deck_list_vbox.add_child(c_hdr)
		for cd: Dictionary in custom_decks:
			deck_list_vbox.add_child(_make_deck_row(cd))

	var p_hdr := Label.new()
	p_hdr.text = "STARTER PRESETS (%d)" % preset_decks.size()
	p_hdr.add_theme_font_size_override("font_size", 12)
	p_hdr.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	deck_list_vbox.add_child(p_hdr)
	for pd: Dictionary in preset_decks:
		deck_list_vbox.add_child(_make_deck_row(pd))


func _make_deck_row(deck_data: Dictionary) -> Control:
	var did: String = String(deck_data.get("id", ""))
	var is_selected: bool = (did == selected_deck_id)
	var is_preset: bool = bool(deck_data.get("is_preset", false))
	var hid: StringName = StringName(String(deck_data.get("hero_id", "sera")))
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	var col: Color = _hero_color(hid)

	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col: Color = DuelTheme.ACCENT_GOLD if is_selected else col.darkened(0.35)
	var bg_col: Color = Color(0.11, 0.14, 0.22, 0.98) if is_selected else Color(0.065, 0.085, 0.135, 0.96)
	p.add_theme_stylebox_override("panel", DuelTheme.make_box(bg_col, border_col, 2 if is_selected else 1, 8, 8))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)

	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(46, 46)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.texture = _load_portrait(hid)
	row.add_child(thumb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 6)
	info.add_child(top_line)

	var n_lbl := Label.new()
	n_lbl.text = String(deck_data.get("name", "Deck"))
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.clip_text = true
	n_lbl.add_theme_font_size_override("font_size", 15)
	n_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if is_selected else DuelTheme.TEXT_PRIMARY)
	top_line.add_child(n_lbl)

	var tag := Label.new()
	tag.text = "PRESET" if is_preset else "CUSTOM"
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED if is_preset else DuelTheme.ACCENT_PLAYABLE)
	top_line.add_child(tag)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	info.add_child(sub_row)
	if h != null:
		sub_row.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 11, 13.0))
		sub_row.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 11, 13.0))

	var sel_btn := Button.new()
	sel_btn.text = "✓" if is_selected else "Select"
	sel_btn.custom_minimum_size = Vector2(72, 34)
	sel_btn.pressed.connect(func() -> void:
		selected_deck_id = did
		_rebuild_deck_list(DeckStore.get_all_decks())
		_refresh_preview()
	)
	row.add_child(sel_btn)

	return p


func _refresh_preview() -> void:
	var d: Dictionary = DeckStore.get_deck_by_id(selected_deck_id)
	if d.is_empty():
		start_duel_btn.disabled = true
		return

	var hid: StringName = StringName(String(d.get("hero_id", "sera")))
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	var col: Color = _hero_color(hid)
	var is_preset: bool = bool(d.get("is_preset", false))

	preview_box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, col, 2, 10, 14))
	preview_port.texture = _load_portrait(hid)
	preview_name_lbl.text = String(d.get("name", "Deck"))
	preview_name_lbl.add_theme_color_override("font_color", col.lightened(0.25))
	preview_hero_lbl.text = ("%s — %s" % [h.display_name, h.subtitle]) if h != null else String(hid)

	for ch: Node in preview_pills_row.get_children():
		preview_pills_row.remove_child(ch)
		ch.queue_free()
	if h != null:
		preview_pills_row.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 11, 13.0))
		preview_pills_row.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 11, 13.0))

	if h != null:
		preview_sig_lbl.text = DuelIcon.format_syndicate_bbcode(
			"Signature: %s (Cost %d) — %s" % [h.signature_name, h.signature_cost, h.signature_text], 13
		)
	else:
		preview_sig_lbl.text = ""

	var cids: Array[StringName] = _to_string_name_array(d.get("card_ids", []))
	var curve: Dictionary = DeckStore.summarize_curve(cids)
	var costs: Array = curve["costs"] as Array
	var pitches: Array = curve["pitches"] as Array
	var val: Dictionary = DeckStore.validate_deck(hid, cids)
	preview_curve_lbl.text = "0C:%d  1C:%d  2C:%d  3+:%d   ·   ● %d  ●● %d  ●●● %d" % [
		int(costs[0]), int(costs[1]), int(costs[2]), int(costs[3]),
		int(pitches[0]), int(pitches[1]), int(pitches[2])
	]
	preview_edit_btn.text = "✦ Clone Deck" if is_preset else "✦ Edit Deck"
	start_duel_btn.disabled = not bool(val["valid"])


func _set_rival(rid: StringName) -> void:
	selected_rival_id = rid
	for k: Variant in rival_btns.keys():
		var b: Button = rival_btns[k] as Button
		if b == null:
			continue
		var key_id: StringName = StringName(k)
		var base: String = "Random" if key_id == &"random" else String(key_id).capitalize()
		var sel: bool = (key_id == rid)
		b.text = ("✓ " + base) if sel else base


func _set_turn_order(mode: String) -> void:
	turn_order_mode = mode
	var labels: Dictionary = {
		"first": "Go 1st",
		"second": "2nd (+Surge)",
		"random": "Random",
	}
	for k: Variant in order_btns.keys():
		var b: Button = order_btns[k] as Button
		if b == null:
			continue
		var ks: String = String(k)
		var sel: bool = (ks == mode)
		b.text = ("✓ " + String(labels[ks])) if sel else String(labels[ks])


func _on_start_duel_pressed() -> void:
	var d: Dictionary = DeckStore.get_deck_by_id(selected_deck_id)
	if d.is_empty():
		return
	var hid: StringName = StringName(String(d.get("hero_id", "sera")))
	var cids: Array[StringName] = _to_string_name_array(d.get("card_ids", []))
	var go_first: bool = true
	if turn_order_mode == "second":
		go_first = false
	elif turn_order_mode == "random":
		go_first = (Time.get_ticks_usec() % 2) == 0
	start_duel_requested.emit(hid, go_first, selected_rival_id, cids)


func _to_string_name_array(raw: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if raw is Array:
		for item: Variant in raw:
			out.append(StringName(String(item)))
	return out


func _hero_color(hid: StringName) -> Color:
	match hid:
		&"sera": return Color("#e07a2f")
		&"kade": return Color("#9d4edd")
		&"lyra": return Color("#2ec4b6")
		&"vane": return Color("#e11d48")
		_: return DuelTheme.ACCENT_GOLD


func _load_portrait(hid: StringName) -> Texture2D:
	var path: String = "res://assets/portraits/%s.png" % String(hid)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
