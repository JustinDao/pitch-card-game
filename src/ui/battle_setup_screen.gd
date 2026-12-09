class_name BattleSetupScreen
extends Control

signal back_to_menu_requested
signal open_deckbuilder_requested(deck_id: String)
signal start_duel_requested(hero_id: StringName, player_goes_first: bool, rival_hero_id: StringName, deck_card_ids: Array[StringName])
signal start_gauntlet_requested(hero_id: StringName, player_goes_first: bool, deck_card_ids: Array[StringName])
signal create_online_room_requested(room_code: String, hero_id: StringName, deck_card_ids: Array[StringName])
signal join_online_room_requested(room_code: String, hero_id: StringName, deck_card_ids: Array[StringName])
signal cancel_online_room_requested

var selected_deck_id: String = "preset_sera"
var selected_rival_id: StringName = &"random"
var turn_order_mode: String = "first" # "first" | "second" | "random"
var battle_mode: String = "ai" # "ai" | "online"
var active_room_code: String = ""

var back_btn: Button
var deck_list_vbox: VBoxContainer
var preview_box: PanelContainer
var preview_port: TextureRect
var preview_name_lbl: Label
var preview_hero_lbl: Label
var preview_pills_row: HBoxContainer
var preview_sig_tex: TextureRect
var preview_sig_lbl: RichTextLabel
var preview_cards_grid: GridContainer
var preview_deck_drawer: Control
var preview_inspect_btn: Button
var _decklist_expanded: bool = false
var preview_edit_btn: Button
var mode_btns: Dictionary = {}
var ai_mode_vbox: VBoxContainer
var opp_row_ref: Control
var opp_dropdown: OptionButton
var _rival_id_order: Array[StringName] = []
var gauntlet_info_panel: PanelContainer
var online_mode_panel: PanelContainer
var online_create_btn: Button
var online_code_box: PanelContainer
var online_code_lbl: Label
var online_copy_btn: Button
var online_cancel_btn: Button
var online_join_input: LineEdit
var online_join_btn: Button
var online_status_lbl: Label
var order_btns: Dictionary = {}
var start_duel_btn: Button
var _hover_card_host: Control
var _hover_card_source: Control = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh_decks()


func focus_default() -> void:
	if battle_mode == "online" and online_create_btn != null and not online_create_btn.disabled and online_create_btn.is_visible_in_tree():
		online_create_btn.grab_focus()
	elif start_duel_btn != null and not start_duel_btn.disabled and start_duel_btn.is_visible_in_tree():
		start_duel_btn.grab_focus()
	elif back_btn != null and back_btn.is_visible_in_tree():
		back_btn.grab_focus()


func refresh_decks(preselect_deck_id: String = "") -> void:
	set_online_status("Ready to create or join a 4-letter room.", false, "")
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
	back_btn.custom_minimum_size = Vector2(116, 42)
	back_btn.add_theme_font_size_override("font_size", 18)
	DuelTheme.style_action_button(back_btn, &"neutral", false, 8, 14, 6)
	back_btn.pressed.connect(func() -> void: back_to_menu_requested.emit())
	hdr.add_child(back_btn)

	var title := Label.new()
	title.text = "BATTLE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr.add_child(title)

	var db_btn := Button.new()
	db_btn.text = "✦ Deckbuilder"
	db_btn.custom_minimum_size = Vector2(168, 42)
	db_btn.add_theme_font_size_override("font_size", 18)
	DuelTheme.style_action_button(db_btn, &"accent", false, 8, 16, 6)
	db_btn.pressed.connect(func() -> void: open_deckbuilder_requested.emit(""))
	hdr.add_child(db_btn)

	# BODY SPLIT
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root.add_child(split)

	# LEFT: CLEAN 2-COLUMN CLICKABLE DECK TILES
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.15
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 14))
	split.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vb)

	var left_hdr := Label.new()
	left_hdr.text = "CHOOSE DECK"
	if disp_f != null:
		left_hdr.add_theme_font_override("font", disp_f)
	left_hdr.add_theme_font_size_override("font_size", 18)
	left_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	left_vb.add_child(left_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vb.add_child(sc)

	deck_list_vbox = VBoxContainer.new()
	deck_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_list_vbox.add_theme_constant_override("separation", 12)
	sc.add_child(deck_list_vbox)

	# RIGHT: STREAMLINED MATCH LOBBY (Selected Hero + Collapsible Decklist + Unified Match Setup + Launch CTA)
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 14)
	split.add_child(right_col)

	# 1. Selected Hero & Deck Banner (Compact by default; expands cleanly when Inspect Deck is toggled!)
	preview_box = PanelContainer.new()
	preview_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	preview_box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 10, 16))
	right_col.add_child(preview_box)

	var prev_vb := VBoxContainer.new()
	prev_vb.add_theme_constant_override("separation", 12)
	preview_box.add_child(prev_vb)

	var prev_top := HBoxContainer.new()
	prev_top.add_theme_constant_override("separation", 12)
	prev_vb.add_child(prev_top)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(72, 72)
	port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), DuelTheme.BORDER_BRASS, 2, 8, 2))
	prev_top.add_child(port_frame)

	preview_port = TextureRect.new()
	preview_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port_frame.add_child(preview_port)

	var prev_info := VBoxContainer.new()
	prev_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_info.alignment = BoxContainer.ALIGNMENT_CENTER
	prev_info.add_theme_constant_override("separation", 4)
	prev_top.add_child(prev_info)

	preview_name_lbl = Label.new()
	if disp_f != null:
		preview_name_lbl.add_theme_font_override("font", disp_f)
	preview_name_lbl.add_theme_font_size_override("font_size", 24)
	preview_name_lbl.clip_text = true
	prev_info.add_child(preview_name_lbl)

	preview_hero_lbl = Label.new()
	preview_hero_lbl.add_theme_font_size_override("font_size", 18)
	preview_hero_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	prev_info.add_child(preview_hero_lbl)

	preview_pills_row = HBoxContainer.new()
	preview_pills_row.add_theme_constant_override("separation", 6)
	prev_info.add_child(preview_pills_row)

	var prev_btns_vb := VBoxContainer.new()
	prev_btns_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	prev_btns_vb.add_theme_constant_override("separation", 6)
	prev_top.add_child(prev_btns_vb)

	preview_edit_btn = Button.new()
	preview_edit_btn.text = "✦ Edit Deck"
	preview_edit_btn.custom_minimum_size = Vector2(174, 38)
	preview_edit_btn.add_theme_font_size_override("font_size", 16)
	DuelTheme.style_action_button(preview_edit_btn, &"neutral", false, 8, 12, 4)
	preview_edit_btn.pressed.connect(func() -> void: open_deckbuilder_requested.emit(selected_deck_id))
	prev_btns_vb.add_child(preview_edit_btn)

	preview_inspect_btn = Button.new()
	preview_inspect_btn.name = "InspectDeckBtn"
	preview_inspect_btn.text = "Inspect Deck (24) ▸"
	preview_inspect_btn.custom_minimum_size = Vector2(174, 38)
	preview_inspect_btn.add_theme_font_size_override("font_size", 16)
	DuelTheme.style_action_button(preview_inspect_btn, &"neutral", false, 8, 12, 4)
	preview_inspect_btn.pressed.connect(_toggle_decklist_drawer)
	prev_btns_vb.add_child(preview_inspect_btn)

	# Framed Signature Banner (Art Thumbnail + Clean Single-Line Rules, no duplicate Cost!)
	var sig_panel := PanelContainer.new()
	sig_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c1220"), Color("#26334d"), 1, 8, 10))
	prev_vb.add_child(sig_panel)

	var sig_row := HBoxContainer.new()
	sig_row.add_theme_constant_override("separation", 12)
	sig_panel.add_child(sig_row)

	var sig_art_frame := PanelContainer.new()
	sig_art_frame.custom_minimum_size = Vector2(104, 58)
	sig_art_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sig_art_frame.clip_contents = true
	sig_art_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), DuelTheme.BORDER_BRASS, 1, 6, 0))
	sig_row.add_child(sig_art_frame)

	preview_sig_tex = TextureRect.new()
	preview_sig_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_sig_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sig_art_frame.add_child(preview_sig_tex)

	preview_sig_lbl = RichTextLabel.new()
	preview_sig_lbl.bbcode_enabled = true
	preview_sig_lbl.fit_content = true
	preview_sig_lbl.scroll_active = false
	preview_sig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_sig_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_sig_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview_sig_lbl.add_theme_font_size_override("normal_font_size", 18)
	preview_sig_lbl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	sig_row.add_child(preview_sig_lbl)

	# Collapsible 2-Column Decklist Drawer (hidden by default for an airy lobby!)
	var cards_scroll := ScrollContainer.new()
	preview_deck_drawer = cards_scroll
	cards_scroll.visible = false
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.custom_minimum_size = Vector2(0, 220)
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prev_vb.add_child(cards_scroll)

	preview_cards_grid = GridContainer.new()
	preview_cards_grid.columns = 2
	preview_cards_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_cards_grid.add_theme_constant_override("h_separation", 8)
	preview_cards_grid.add_theme_constant_override("v_separation", 6)
	cards_scroll.add_child(preview_cards_grid)

	# 2. Unified Match Setup Card (Mode Tabs + Opponent Dropdown + Turn Order / Online Room inside 1 clean panel!)
	var setup_card := PanelContainer.new()
	setup_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	setup_card.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 16))
	right_col.add_child(setup_card)

	var setup_vb := VBoxContainer.new()
	setup_vb.add_theme_constant_override("separation", 14)
	setup_card.add_child(setup_vb)

	var mode_tray := PanelContainer.new()
	mode_tray.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090e1a"), Color("#1e2b45"), 1, 10, 4))
	setup_vb.add_child(mode_tray)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 4)
	mode_tray.add_child(mode_row)

	mode_btns.clear()
	for m_opt: Dictionary in [
		{"id": "ai", "label": "VS AI"},
		{"id": "online", "label": "Online 1v1"},
	]:
		var mid: String = String(m_opt["id"])
		var mb := Button.new()
		mb.name = "ModeBtn_%s" % mid
		mb.text = String(m_opt["label"])
		mb.custom_minimum_size = Vector2(0, 44)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.add_theme_font_size_override("font_size", 18)
		mb.pressed.connect(func() -> void: _set_battle_mode(mid))
		mode_row.add_child(mb)
		mode_btns[mid] = mb

	# 3A. AI Controls inside Unified Setup Card
	ai_mode_vbox = VBoxContainer.new()
	ai_mode_vbox.add_theme_constant_override("separation", 14)
	setup_vb.add_child(ai_mode_vbox)

	# Compact Opponent Dropdown Row (replaces 8 cluttered buttons!)
	var opp_row := HBoxContainer.new()
	opp_row_ref = opp_row
	opp_row.add_theme_constant_override("separation", 12)
	ai_mode_vbox.add_child(opp_row)

	var opp_lbl := Label.new()
	opp_lbl.text = "OPPONENT"
	opp_lbl.custom_minimum_size = Vector2(124, 0)
	opp_lbl.add_theme_font_size_override("font_size", 16)
	opp_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	opp_row.add_child(opp_lbl)

	opp_dropdown = OptionButton.new()
	opp_dropdown.name = "OpponentDropdown"
	opp_dropdown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opp_dropdown.custom_minimum_size = Vector2(0, 46)
	opp_dropdown.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opp_dropdown.add_theme_font_size_override("font_size", 18)
	_rival_id_order.clear()
	opp_dropdown.add_item("Random Opponent")
	_rival_id_order.append(&"random")
	for h_opt: HeroDef in CardCatalog.get_all_heroes():
		opp_dropdown.add_item("%s  —  %s" % [h_opt.display_name, h_opt.archetype])
		_rival_id_order.append(h_opt.id)
	opp_dropdown.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < _rival_id_order.size():
			_set_rival(_rival_id_order[idx])
	)
	opp_row.add_child(opp_dropdown)
	_set_rival(&"random")

	# Compact Turn Order Segmented Pill Tray
	var ord_row := HBoxContainer.new()
	ord_row.add_theme_constant_override("separation", 12)
	ai_mode_vbox.add_child(ord_row)

	var ord_lbl := Label.new()
	ord_lbl.text = "TURN ORDER"
	ord_lbl.custom_minimum_size = Vector2(124, 0)
	ord_lbl.add_theme_font_size_override("font_size", 16)
	ord_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	ord_row.add_child(ord_lbl)

	var ord_tray := PanelContainer.new()
	ord_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ord_tray.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090e1a"), Color("#1e2b45"), 1, 10, 4))
	ord_row.add_child(ord_tray)

	var ord_btns_hb := HBoxContainer.new()
	ord_btns_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ord_btns_hb.add_theme_constant_override("separation", 4)
	ord_tray.add_child(ord_btns_hb)

	order_btns.clear()
	for o_opt: Dictionary in [
		{"id": "first", "label": "Go 1st"},
		{"id": "second", "label": "2nd (+Surge)"},
		{"id": "random", "label": "Random"},
	]:
		var oid: String = String(o_opt["id"])
		var ob := Button.new()
		ob.text = String(o_opt["label"])
		ob.custom_minimum_size = Vector2(0, 42)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.add_theme_font_size_override("font_size", 17)
		ob.pressed.connect(func() -> void: _set_turn_order(oid))
		ord_btns_hb.add_child(ob)
		order_btns[oid] = ob
	_set_turn_order("first")

	# 3B. Online 1v1 Room Code Panel (inside Unified Setup Card)
	online_mode_panel = PanelContainer.new()
	online_mode_panel.visible = false
	online_mode_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c1220"), DuelTheme.BORDER_BRASS, 1, 8, 12))
	setup_vb.add_child(online_mode_panel)

	var on_vb := VBoxContainer.new()
	on_vb.add_theme_constant_override("separation", 10)
	online_mode_panel.add_child(on_vb)

	var on_hdr := Label.new()
	on_hdr.text = "ONLINE 1V1 — 4-LETTER ROOM CODE"
	on_hdr.add_theme_font_size_override("font_size", 15)
	on_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	on_vb.add_child(on_hdr)

	online_create_btn = Button.new()
	online_create_btn.name = "CreateRoomBtn"
	online_create_btn.text = "✦   CREATE ROOM"
	online_create_btn.custom_minimum_size = Vector2(0, 44)
	online_create_btn.add_theme_font_size_override("font_size", 16)
	DuelTheme.style_action_button(online_create_btn, &"primary", true, 10, 14, 6)
	online_create_btn.pressed.connect(_on_create_room_pressed)
	on_vb.add_child(online_create_btn)

	online_code_box = PanelContainer.new()
	online_code_box.visible = false
	online_code_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c1324"), DuelTheme.ACCENT_GOLD, 2, 8, 10))
	on_vb.add_child(online_code_box)

	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 10)
	online_code_box.add_child(code_row)

	online_code_lbl = Label.new()
	online_code_lbl.text = "----"
	online_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	online_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		online_code_lbl.add_theme_font_override("font", disp_f)
	online_code_lbl.add_theme_font_size_override("font_size", 28)
	online_code_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	code_row.add_child(online_code_lbl)

	online_copy_btn = Button.new()
	online_copy_btn.text = "Copy"
	online_copy_btn.custom_minimum_size = Vector2(72, 36)
	online_copy_btn.pressed.connect(_on_copy_room_code_pressed)
	code_row.add_child(online_copy_btn)

	online_cancel_btn = Button.new()
	online_cancel_btn.text = "Cancel"
	online_cancel_btn.custom_minimum_size = Vector2(76, 36)
	online_cancel_btn.pressed.connect(func() -> void: cancel_online_room_requested.emit())
	code_row.add_child(online_cancel_btn)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	on_vb.add_child(join_row)

	online_join_input = LineEdit.new()
	online_join_input.name = "JoinRoomInput"
	online_join_input.placeholder_text = "Enter 4-letter code..."
	online_join_input.max_length = 4
	online_join_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	online_join_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	online_join_input.custom_minimum_size = Vector2(0, 42)
	online_join_input.add_theme_font_size_override("font_size", 18)
	online_join_input.text_changed.connect(func(new_t: String) -> void:
		var up: String = new_t.to_upper()
		if up != new_t:
			var caret: int = online_join_input.caret_column
			online_join_input.text = up
			online_join_input.caret_column = caret
	)
	online_join_input.text_submitted.connect(func(_t: String) -> void: _on_join_room_pressed())
	join_row.add_child(online_join_input)

	online_join_btn = Button.new()
	online_join_btn.name = "JoinRoomBtn"
	online_join_btn.text = "Join Room"
	online_join_btn.custom_minimum_size = Vector2(124, 42)
	online_join_btn.pressed.connect(_on_join_room_pressed)
	join_row.add_child(online_join_btn)

	online_status_lbl = Label.new()
	online_status_lbl.text = "Ready to create or join a 4-letter room."
	online_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	online_status_lbl.add_theme_font_size_override("font_size", 14)
	online_status_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	on_vb.add_child(online_status_lbl)

	# START DUEL CTA (Anchored cleanly beneath Match Setup!)
	start_duel_btn = Button.new()
	start_duel_btn.name = "StartDuelBtn"
	start_duel_btn.text = "⚔   START DUEL"
	start_duel_btn.custom_minimum_size = Vector2(0, 60)
	start_duel_btn.add_theme_font_size_override("font_size", 22)
	DuelTheme.style_action_button(start_duel_btn, &"primary", true, 12, 18, 8)
	start_duel_btn.pressed.connect(_on_start_duel_pressed)
	right_col.add_child(start_duel_btn)

	_set_battle_mode("ai")

	_hover_card_host = Control.new()
	_hover_card_host.visible = false
	_hover_card_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_card_host.z_index = 100
	add_child(_hover_card_host)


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
		c_hdr.add_theme_font_size_override("font_size", 16)
		c_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
		deck_list_vbox.add_child(c_hdr)
		var c_grid := GridContainer.new()
		c_grid.columns = 2
		c_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_grid.add_theme_constant_override("h_separation", 10)
		c_grid.add_theme_constant_override("v_separation", 10)
		deck_list_vbox.add_child(c_grid)
		for cd: Dictionary in custom_decks:
			c_grid.add_child(_make_deck_row(cd))

	var p_hdr := Label.new()
	p_hdr.text = "STARTER DECKS (%d)" % preset_decks.size()
	p_hdr.add_theme_font_size_override("font_size", 16)
	p_hdr.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	deck_list_vbox.add_child(p_hdr)
	var p_grid := GridContainer.new()
	p_grid.columns = 2
	p_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_grid.add_theme_constant_override("h_separation", 10)
	p_grid.add_theme_constant_override("v_separation", 10)
	deck_list_vbox.add_child(p_grid)
	for pd: Dictionary in preset_decks:
		p_grid.add_child(_make_deck_row(pd))


func _make_deck_row(deck_data: Dictionary) -> Control:
	var did: String = String(deck_data.get("id", ""))
	var is_selected: bool = (did == selected_deck_id)
	var is_preset: bool = bool(deck_data.get("is_preset", false))
	var hid: StringName = StringName(String(deck_data.get("hero_id", "sera")))
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	var col: Color = _hero_color(hid)

	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var idle_border: Color = DuelTheme.ACCENT_GOLD if is_selected else col.darkened(0.40)
	var idle_bg: Color = Color(0.11, 0.15, 0.24, 0.98) if is_selected else Color(0.065, 0.085, 0.135, 0.96)
	var idle_sb := DuelTheme.make_box(idle_bg, idle_border, 2 if is_selected else 1, 8, 10)
	var hov_sb := DuelTheme.make_box(Color(0.13, 0.18, 0.29, 0.98), DuelTheme.ACCENT_GOLD if is_selected else col, 2, 8, 10)
	p.add_theme_stylebox_override("panel", idle_sb)
	p.mouse_entered.connect(func() -> void: p.add_theme_stylebox_override("panel", hov_sb))
	p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", idle_sb))
	p.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			selected_deck_id = did
			_rebuild_deck_list(DeckStore.get_all_decks())
			_refresh_preview()
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)

	var thumb := TextureRect.new()
	thumb.custom_minimum_size = Vector2(52, 52)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.texture = _load_portrait(hid)
	row.add_child(thumb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 4)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)

	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 6)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_line)

	var n_lbl := Label.new()
	n_lbl.text = String(deck_data.get("name", "Deck")).replace(" — Starter", "")
	n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n_lbl.clip_text = true
	n_lbl.add_theme_font_size_override("font_size", 18)
	n_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if is_selected else DuelTheme.TEXT_PRIMARY)
	n_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.add_child(n_lbl)

	if not is_preset:
		var c_tag := Label.new()
		c_tag.text = "CUSTOM"
		c_tag.add_theme_font_size_override("font_size", 11)
		c_tag.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
		c_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_child(c_tag)

	if is_selected:
		var chk := Label.new()
		chk.text = "✓"
		chk.add_theme_font_size_override("font_size", 16)
		chk.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_line.add_child(chk)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(sub_row)
	if h != null:
		sub_row.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 10, 12.0))
		sub_row.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 10, 12.0))

	return p


func _toggle_decklist_drawer() -> void:
	_decklist_expanded = not _decklist_expanded
	if preview_deck_drawer != null:
		preview_deck_drawer.visible = _decklist_expanded
	if preview_box != null:
		preview_box.size_flags_vertical = Control.SIZE_EXPAND_FILL if _decklist_expanded else Control.SIZE_SHRINK_BEGIN
	_update_inspect_btn_label()


func _update_inspect_btn_label() -> void:
	if preview_inspect_btn != null:
		var d: Dictionary = DeckStore.get_deck_by_id(selected_deck_id)
		var n: int = (d.get("card_ids", []) as Array).size()
		preview_inspect_btn.text = ("Hide Deck (%d) ▾" % n) if _decklist_expanded else ("Inspect Deck (%d) ▸" % n)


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
		if preview_sig_tex != null:
			preview_sig_tex.texture = CardWidget.get_card_art_texture(h.signature_art_path)
		preview_sig_lbl.text = DuelIcon.format_syndicate_bbcode(
			"[color=#ffbe0b]✦ %s[/color]\n%s" % [h.signature_name, h.signature_text], 13
		)
	else:
		if preview_sig_tex != null:
			preview_sig_tex.texture = null
		preview_sig_lbl.text = ""

	var cids: Array[StringName] = _to_string_name_array(d.get("card_ids", []))
	var val: Dictionary = DeckStore.validate_deck(hid, cids)
	_update_inspect_btn_label()

	# Populate 2-column compact card preview rows (hover shows full CardWidget!)
	_hide_card_hover()
	if preview_cards_grid != null:
		for ch: Node in preview_cards_grid.get_children():
			preview_cards_grid.remove_child(ch)
			ch.queue_free()
		var counts: Dictionary = {}
		for cid: StringName in cids:
			counts[cid] = int(counts.get(cid, 0)) + 1
		var unique_defs: Array[CardDef] = []
		for cid_v: Variant in counts.keys():
			var cdef: CardDef = CardCatalog.get_card_def(cid_v as StringName)
			if cdef != null:
				unique_defs.append(cdef)
		unique_defs.sort_custom(func(a: CardDef, b: CardDef) -> bool:
			if a.cost != b.cost:
				return a.cost < b.cost
			return a.display_name < b.display_name
		)
		for cdef: CardDef in unique_defs:
			var cnt: int = int(counts.get(cdef.id, 1))
			var row_p := PanelContainer.new()
			row_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_p.mouse_filter = Control.MOUSE_FILTER_STOP
			row_p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var st_col: Color = DuelTypes.style_color(cdef.style)
			var idle_sb := DuelTheme.make_pill_box(Color("#121827"), st_col.darkened(0.35), 1, 6, 8, 5)
			var hov_sb := DuelTheme.make_pill_box(Color("#1b2540"), st_col, 1, 6, 8, 5)
			row_p.add_theme_stylebox_override("panel", idle_sb)
			row_p.mouse_entered.connect(func() -> void:
				row_p.add_theme_stylebox_override("panel", hov_sb)
				_show_card_hover(cdef, row_p)
			)
			row_p.mouse_exited.connect(func() -> void:
				row_p.add_theme_stylebox_override("panel", idle_sb)
				_hide_card_hover(row_p)
			)
			var rh := HBoxContainer.new()
			rh.add_theme_constant_override("separation", 6)
			rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_p.add_child(rh)

			var orb_bg: Color = Color("#475569") if cdef.cost == 0 else (Color("#ca8a04") if cdef.cost == 1 else (Color("#ea580c") if cdef.cost == 2 else Color("#dc2626")))
			var orb_bd: Color = Color("#cbd5e1") if cdef.cost == 0 else (Color("#fef08a") if cdef.cost == 1 else (Color("#fed7aa") if cdef.cost == 2 else Color("#fecaca")))
			var c_orb := PanelContainer.new()
			c_orb.custom_minimum_size = Vector2(24, 24)
			c_orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			c_orb.add_theme_stylebox_override("panel", DuelTheme.make_box(orb_bg, orb_bd, 1, 12, 0))
			c_orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var c_lbl := Label.new()
			c_lbl.text = "%d" % cdef.cost
			c_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			c_lbl.add_theme_font_size_override("font_size", 14)
			c_lbl.add_theme_color_override("font_color", Color.WHITE)
			c_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c_orb.add_child(c_lbl)
			rh.add_child(c_orb)

			var st_ic: Control = DuelIcon.make_style(cdef.style, 16.0)
			st_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(st_ic)

			var nm_lbl := Label.new()
			nm_lbl.text = cdef.display_name
			nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm_lbl.clip_text = true
			nm_lbl.add_theme_font_size_override("font_size", 15)
			nm_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY)
			nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(nm_lbl)

			var p_bg: Color = Color("#0e3a4d") if cdef.charge >= 3 else (Color("#423007") if cdef.charge == 2 else Color("#431f0c"))
			var p_bd: Color = Color("#22d3ee") if cdef.charge >= 3 else (Color("#facc15") if cdef.charge == 2 else Color("#fb923c"))
			var p_tx: Color = Color("#67e8f9") if cdef.charge >= 3 else (Color("#fef08a") if cdef.charge == 2 else Color("#fed7aa"))
			var ch_pill := PanelContainer.new()
			ch_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ch_pill.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(p_bg, p_bd, 1, 6, 5, 1))
			ch_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ch_lbl := Label.new()
			ch_lbl.text = "●+%d" % cdef.charge
			ch_lbl.add_theme_font_size_override("font_size", 13)
			ch_lbl.add_theme_color_override("font_color", p_tx)
			ch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ch_pill.add_child(ch_lbl)
			rh.add_child(ch_pill)

			var cnt_lbl := Label.new()
			cnt_lbl.text = "×%d" % cnt
			cnt_lbl.add_theme_font_size_override("font_size", 15)
			cnt_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
			cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rh.add_child(cnt_lbl)

			preview_cards_grid.add_child(row_p)
	preview_edit_btn.text = "✦ Clone Deck" if is_preset else "✦ Edit Deck"
	var valid_deck: bool = bool(val["valid"])
	start_duel_btn.disabled = not valid_deck
	if online_create_btn != null:
		online_create_btn.disabled = not valid_deck
	if online_join_btn != null:
		online_join_btn.disabled = not valid_deck


func _set_battle_mode(mode: String) -> void:
	if mode == "gauntlet":
		mode = "ai"
	if battle_mode == "online" and mode != "online" and not active_room_code.is_empty():
		cancel_online_room_requested.emit()
	battle_mode = mode
	if ai_mode_vbox != null:
		ai_mode_vbox.visible = (mode == "ai")
	if opp_row_ref != null:
		opp_row_ref.visible = (mode == "ai")
	if start_duel_btn != null:
		start_duel_btn.visible = (mode == "ai")
		start_duel_btn.text = "⚔   START DUEL"
		DuelTheme.style_action_button(start_duel_btn, &"primary", true, 12, 18, 8)
	if online_mode_panel != null:
		online_mode_panel.visible = (mode == "online")
	var labels: Dictionary = {"ai": "VS AI", "online": "Online 1v1"}
	for k: Variant in mode_btns.keys():
		var b: Button = mode_btns[k] as Button
		if b == null:
			continue
		var ks: String = String(k)
		var sel: bool = (ks == mode)
		b.text = String(labels.get(ks, ks))
		DuelTheme.style_segment_button(b, sel, DuelTheme.ACCENT_GOLD)


func set_online_status(msg: String, is_error: bool = false, room_code: String = "") -> void:
	active_room_code = room_code
	if online_status_lbl != null:
		online_status_lbl.text = msg
		online_status_lbl.add_theme_color_override(
			"font_color",
			DuelTheme.ACCENT_DANGER if is_error else (DuelTheme.ACCENT_PLAYABLE if not room_code.is_empty() else DuelTheme.TEXT_MUTED)
		)
	if online_code_box != null:
		online_code_box.visible = not room_code.is_empty()
	if online_code_lbl != null and not room_code.is_empty():
		var spaced: String = ""
		for i: int in range(room_code.length()):
			if i > 0:
				spaced += " "
			spaced += room_code[i]
		online_code_lbl.text = spaced
	if online_copy_btn != null:
		online_copy_btn.text = "Copy"


func _on_create_room_pressed() -> void:
	var d: Dictionary = DeckStore.get_deck_by_id(selected_deck_id)
	if d.is_empty():
		return
	var hid: StringName = StringName(String(d.get("hero_id", "sera")))
	var cids: Array[StringName] = _to_string_name_array(d.get("card_ids", []))
	var code: String = DuelNetwork.generate_room_code()
	create_online_room_requested.emit(code, hid, cids)


func _on_join_room_pressed() -> void:
	var d: Dictionary = DeckStore.get_deck_by_id(selected_deck_id)
	if d.is_empty():
		return
	var code: String = online_join_input.text.strip_edges().to_upper() if online_join_input != null else ""
	if code.length() != 4:
		set_online_status("Enter a 4-letter room code first.", true, "")
		return
	var hid: StringName = StringName(String(d.get("hero_id", "sera")))
	var cids: Array[StringName] = _to_string_name_array(d.get("card_ids", []))
	join_online_room_requested.emit(code, hid, cids)


func _on_copy_room_code_pressed() -> void:
	if active_room_code.is_empty():
		return
	DisplayServer.clipboard_set(active_room_code)
	if online_copy_btn != null:
		online_copy_btn.text = "Copied!"


func _set_rival(rid: StringName) -> void:
	selected_rival_id = rid
	if opp_dropdown != null:
		var idx: int = _rival_id_order.find(rid)
		if idx >= 0 and opp_dropdown.selected != idx:
			opp_dropdown.select(idx)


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
		b.text = String(labels[ks])
		DuelTheme.style_segment_button(b, sel, DuelTheme.ACCENT_GUARD)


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
	if battle_mode == "gauntlet":
		start_gauntlet_requested.emit(hid, go_first, cids)
	else:
		start_duel_requested.emit(hid, go_first, selected_rival_id, cids)


func _to_string_name_array(raw: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if raw is Array:
		for item: Variant in raw:
			out.append(StringName(String(item)))
	return out


func _show_card_hover(cdef: CardDef, anchor: Control) -> void:
	if _hover_card_host == null or cdef == null or anchor == null:
		return
	for ch: Node in _hover_card_host.get_children():
		_hover_card_host.remove_child(ch)
		ch.queue_free()

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_card_host.add_child(hb)

	var rem_p: PanelContainer = DuelIcon.build_keyword_reminder_panel(cdef)
	if rem_p != null:
		hb.add_child(rem_p)

	var ci := CardInstance.new(99999, cdef, 0)
	var cw := CardWidget.new()
	cw.setup(ci, cdef.cost, false, false, false, false, false, false, 1.0, false)
	cw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(cw)

	var csz: Vector2 = hb.get_combined_minimum_size()
	hb.size = csz
	_hover_card_host.size = csz

	var vp_sz: Vector2 = get_viewport_rect().size
	var a_rect: Rect2 = anchor.get_global_rect()
	var box_rect: Rect2 = preview_box.get_global_rect() if preview_box != null else a_rect
	# Place cleanly to the left of the Deck Preview panel so neither card nor reminders cover the decklist
	var tx: float = box_rect.position.x - csz.x - 14.0
	if tx < 10.0:
		tx = clampf(a_rect.position.x + a_rect.size.x + 12.0, 10.0, maxf(10.0, vp_sz.x - csz.x - 10.0))
	var ty: float = clampf(a_rect.position.y - csz.y * 0.35, 12.0, maxf(12.0, vp_sz.y - csz.y - 12.0))
	_hover_card_host.position = Vector2(roundf(tx), roundf(ty))
	_hover_card_source = anchor
	_hover_card_host.visible = true


func _hide_card_hover(source: Control = null) -> void:
	if source != null and _hover_card_source != null and source != _hover_card_source:
		return
	_hover_card_source = null
	if _hover_card_host != null:
		_hover_card_host.visible = false


func _hero_color(hid: StringName) -> Color:
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	return h.accent_color if h != null else DuelTheme.ACCENT_GOLD


func _load_portrait(hid: StringName) -> Texture2D:
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	if h != null and not h.portrait_path.is_empty():
		return CardWidget.get_card_art_texture(h.portrait_path)
	return null
