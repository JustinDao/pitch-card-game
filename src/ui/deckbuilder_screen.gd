class_name DeckbuilderScreen
extends Control

signal back_to_menu_requested
signal battle_with_deck_requested(deck_id: String)

var hub_view: VBoxContainer
var editor_view: VBoxContainer

# Hub UI
var hub_back_btn: Button
var hub_hero_grid: GridContainer
var hub_saved_list: VBoxContainer

# Editor State
var editing_deck_id: String = ""
var editing_hero_id: StringName = &"sera"
var editing_counts: Dictionary = {} # StringName -> int
var filter_style: int = -1 # -1 = All
var filter_pitch: int = 0 # 0 = All, 1/2/3
var filter_type: int = -1 # -1 = All, CardType.ATTACK / CardType.TECHNIQUE
var filter_query: String = ""

# Editor UI
var ed_back_btn: Button
var ed_hero_port: TextureRect
var ed_hero_lbl: Label
var ed_style_pills: HBoxContainer
var ed_name_input: LineEdit
var ed_count_lbl: Label
var ed_save_btn: Button
var ed_save_battle_btn: Button
var ed_status_lbl: Label
var _keyword_tip_host: Control
var _keyword_tip_source: Control = null
var ed_filter_row: HBoxContainer
var ed_search_input: LineEdit
var ed_search_clear_btn: Button
var ed_pool_grid: GridContainer
var ed_sig_box: PanelContainer
var ed_sig_name_lbl: Label
var ed_sig_desc_rtl: RichTextLabel
var ed_curve_lbl: Label
var ed_decklist_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

	_keyword_tip_host = Control.new()
	_keyword_tip_host.visible = false
	_keyword_tip_host.z_index = 120
	_keyword_tip_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_keyword_tip_host)

	open_hub()


func open_hub() -> void:
	_hide_keyword_tip()
	hub_view.visible = true
	editor_view.visible = false
	_refresh_hub()
	if hub_back_btn != null and hub_back_btn.is_visible_in_tree():
		hub_back_btn.grab_focus()


func open_editor_new(hero_id: StringName, start_from_preset: bool) -> void:
	CardCatalog.ensure_initialized()
	editing_deck_id = ""
	editing_hero_id = hero_id
	editing_counts.clear()
	if start_from_preset:
		for cid: StringName in DeckStore.clone_preset_card_ids(hero_id):
			editing_counts[cid] = int(editing_counts.get(cid, 0)) + 1
	var h: HeroDef = CardCatalog.get_hero_def(hero_id)
	ed_name_input.text = "%s Custom" % (h.display_name if h != null else "Hero")
	ed_status_lbl.text = ""
	filter_style = -1
	filter_pitch = 0
	filter_type = -1
	filter_query = ""
	if ed_search_input != null:
		ed_search_input.text = ""
	if ed_search_clear_btn != null:
		ed_search_clear_btn.visible = false
	hub_view.visible = false
	editor_view.visible = true
	_refresh_editor()
	if ed_back_btn != null and ed_back_btn.is_visible_in_tree():
		ed_back_btn.grab_focus()


func open_editor_for_deck(deck_id: String) -> void:
	var d: Dictionary = DeckStore.get_deck_by_id(deck_id)
	if d.is_empty():
		open_hub()
		return
	editing_hero_id = StringName(String(d.get("hero_id", "sera")))
	var is_preset: bool = bool(d.get("is_preset", false))
	editing_deck_id = "" if is_preset else String(d.get("id", ""))
	editing_counts.clear()
	for cid: StringName in d.get("card_ids", []):
		editing_counts[cid] = int(editing_counts.get(cid, 0)) + 1
	ed_name_input.text = ("%s (Copy)" % String(d.get("name", ""))) if is_preset else String(d.get("name", ""))
	ed_status_lbl.text = ""
	filter_style = -1
	filter_pitch = 0
	filter_type = -1
	filter_query = ""
	if ed_search_input != null:
		ed_search_input.text = ""
	if ed_search_clear_btn != null:
		ed_search_clear_btn.visible = false
	hub_view.visible = false
	editor_view.visible = true
	_refresh_editor()
	if ed_back_btn != null and ed_back_btn.is_visible_in_tree():
		ed_back_btn.grab_focus()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.055, 0.095, 0.99)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 18)
	root_margin.add_theme_constant_override("margin_right", 18)
	root_margin.add_theme_constant_override("margin_top", 14)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(root_margin)

	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_child(stack)

	_build_hub_view(stack)
	_build_editor_view(stack)


func _build_hub_view(parent: Control) -> void:
	hub_view = VBoxContainer.new()
	hub_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_view.add_theme_constant_override("separation", 12)
	parent.add_child(hub_view)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	hub_view.add_child(hdr)

	hub_back_btn = Button.new()
	hub_back_btn.text = "← Menu"
	hub_back_btn.custom_minimum_size = Vector2(104, 38)
	hub_back_btn.pressed.connect(func() -> void: back_to_menu_requested.emit())
	hdr.add_child(hub_back_btn)

	var title := Label.new()
	title.text = "DECKBUILDER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr.add_child(title)

	var battle_shortcut := Button.new()
	battle_shortcut.text = "⚔ Battle"
	battle_shortcut.custom_minimum_size = Vector2(118, 38)
	battle_shortcut.pressed.connect(func() -> void: battle_with_deck_requested.emit(""))
	hdr.add_child(battle_shortcut)

	# Main Split: Left = 4-Hero Picker, Right = Saved & Preset Decks
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	hub_view.add_child(split)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#111726"), DuelTheme.BORDER_SUBTLE, 1, 10, 14))
	split.add_child(left_panel)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_v)

	var pick_lbl := Label.new()
	pick_lbl.text = "NEW DECK"
	pick_lbl.add_theme_font_size_override("font_size", 15)
	pick_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	left_v.add_child(pick_lbl)

	var hero_scroll := ScrollContainer.new()
	hero_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(hero_scroll)

	hub_hero_grid = GridContainer.new()
	hub_hero_grid.columns = 2
	hub_hero_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_hero_grid.add_theme_constant_override("h_separation", 12)
	hub_hero_grid.add_theme_constant_override("v_separation", 12)
	hero_scroll.add_child(hub_hero_grid)

	# Right Sidebar: Saved Custom Decks + Presets
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(360, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#111726"), DuelTheme.BORDER_BRASS, 1, 10, 14))
	split.add_child(right_panel)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_v)

	var saved_lbl := Label.new()
	saved_lbl.text = "DECKS"
	saved_lbl.add_theme_font_size_override("font_size", 15)
	saved_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	right_v.add_child(saved_lbl)

	var saved_scroll := ScrollContainer.new()
	saved_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	saved_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_v.add_child(saved_scroll)

	hub_saved_list = VBoxContainer.new()
	hub_saved_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_saved_list.add_theme_constant_override("separation", 8)
	saved_scroll.add_child(hub_saved_list)


func _refresh_hub() -> void:
	for ch: Node in hub_hero_grid.get_children():
		ch.queue_free()
	for ch: Node in hub_saved_list.get_children():
		ch.queue_free()

	CardCatalog.ensure_initialized()
	for h: HeroDef in CardCatalog.get_all_heroes():
		var hp := PanelContainer.new()
		hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp.mouse_filter = Control.MOUSE_FILTER_PASS
		hp.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#171f33"), h.accent_color, 2, 10, 12))
		var h_hover: HeroDef = h
		hp.mouse_entered.connect(func() -> void: _show_hero_sig_tip(h_hover, hp))
		hp.mouse_exited.connect(func() -> void: _hide_keyword_tip(hp))
		hub_hero_grid.add_child(hp)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		hp.add_child(row)

		var pf := PanelContainer.new()
		pf.custom_minimum_size = Vector2(96, 96)
		pf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pf.clip_contents = true
		pf.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), h.accent_color, 2, 8, 0))
		row.add_child(pf)

		var tex: Texture2D = CardWidget.get_card_art_texture(h.portrait_path)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(96, 96)
			pf.add_child(tr)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 5)
		row.add_child(info)

		var nm := Label.new()
		nm.text = h.display_name.to_upper()
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", h.accent_color.lightened(0.25))
		info.add_child(nm)

		var pills := HBoxContainer.new()
		pills.add_theme_constant_override("separation", 6)
		info.add_child(pills)
		pills.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 12, 14.0))
		pills.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 12, 14.0))

		var sig_rtl := RichTextLabel.new()
		sig_rtl.bbcode_enabled = true
		sig_rtl.fit_content = true
		sig_rtl.scroll_active = false
		sig_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sig_rtl.add_theme_font_size_override("normal_font_size", 15)
		sig_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_MUTED)
		sig_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sig_rtl.text = DuelIcon.format_syndicate_bbcode(
			"[color=#%s]✦ %s[/color] — %s" % [DuelTheme.ACCENT_GOLD.to_html(false), h.signature_name, h.signature_text],
			12
		)
		info.add_child(sig_rtl)

		var btns := HBoxContainer.new()
		btns.add_theme_constant_override("separation", 8)
		info.add_child(btns)

		var hid: StringName = h.id
		var preset_btn := Button.new()
		preset_btn.text = "From Preset"
		preset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preset_btn.add_theme_font_size_override("font_size", 16)
		preset_btn.pressed.connect(func() -> void: open_editor_new(hid, true))
		btns.add_child(preset_btn)

		var blank_btn := Button.new()
		blank_btn.text = "Blank"
		blank_btn.add_theme_font_size_override("font_size", 16)
		blank_btn.pressed.connect(func() -> void: open_editor_new(hid, false))
		btns.add_child(blank_btn)

	# Saved Custom Decks first, then Starter Presets
	var customs: Array[Dictionary] = DeckStore.get_custom_decks()
	if not customs.is_empty():
		for d: Dictionary in customs:
			hub_saved_list.add_child(_make_hub_deck_row(d))
		hub_saved_list.add_child(HSeparator.new())

	for p: Dictionary in DeckStore.get_preset_decks():
		hub_saved_list.add_child(_make_hub_deck_row(p))


func _make_hub_deck_row(d: Dictionary) -> PanelContainer:
	var hid: StringName = StringName(String(d.get("hero_id", "sera")))
	var h: HeroDef = CardCatalog.get_hero_def(hid)
	var is_preset: bool = bool(d.get("is_preset", false))
	var did: String = String(d.get("id", ""))
	var cids: Array[StringName] = d.get("card_ids", [])

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_box(Color("#161d2f"), h.accent_color.darkened(0.25) if h != null else DuelTheme.BORDER_SUBTLE, 1, 8, 8)
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	hb.add_child(vb)

	var nm := Label.new()
	nm.text = String(d.get("name", "Deck"))
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 16)
	nm.add_theme_color_override("font_color", h.accent_color.lightened(0.28) if h != null else DuelTheme.TEXT_PRIMARY)
	vb.add_child(nm)

	var meta := Label.new()
	meta.text = "%s  ·  %d/%d  ·  %s" % [
		h.display_name if h != null else String(hid),
		cids.size(),
		DuelTypes.DECK_SIZE,
		"PRESET" if is_preset else "CUSTOM"
	]
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	vb.add_child(meta)

	var edit_btn := Button.new()
	edit_btn.text = "Clone" if is_preset else "Edit"
	edit_btn.add_theme_font_size_override("font_size", 15)
	edit_btn.pressed.connect(func() -> void: open_editor_for_deck(did))
	hb.add_child(edit_btn)

	if not is_preset:
		var del_btn := Button.new()
		del_btn.text = "✕"
		del_btn.tooltip_text = "Delete custom deck"
		del_btn.add_theme_font_size_override("font_size", 15)
		del_btn.pressed.connect(func() -> void:
			DeckStore.delete_custom_deck(did)
			_refresh_hub()
		)
		hb.add_child(del_btn)

	return panel


func _build_editor_view(parent: Control) -> void:
	editor_view = VBoxContainer.new()
	editor_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	editor_view.add_theme_constant_override("separation", 10)
	editor_view.visible = false
	parent.add_child(editor_view)

	# Top Editor Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	editor_view.add_child(top)

	ed_back_btn = Button.new()
	ed_back_btn.text = "← Back"
	ed_back_btn.custom_minimum_size = Vector2(90, 36)
	ed_back_btn.pressed.connect(open_hub)
	top.add_child(ed_back_btn)

	var pframe := PanelContainer.new()
	pframe.custom_minimum_size = Vector2(36, 36)
	pframe.clip_contents = true
	pframe.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), DuelTheme.BORDER_BRASS, 1, 6, 0))
	top.add_child(pframe)
	ed_hero_port = TextureRect.new()
	ed_hero_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ed_hero_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ed_hero_port.custom_minimum_size = Vector2(36, 36)
	pframe.add_child(ed_hero_port)

	ed_hero_lbl = Label.new()
	ed_hero_lbl.add_theme_font_size_override("font_size", 16)
	top.add_child(ed_hero_lbl)

	ed_style_pills = HBoxContainer.new()
	ed_style_pills.add_theme_constant_override("separation", 5)
	top.add_child(ed_style_pills)

	ed_name_input = LineEdit.new()
	ed_name_input.placeholder_text = "Deck Name..."
	ed_name_input.custom_minimum_size = Vector2(210, 36)
	ed_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ed_name_input)

	ed_count_lbl = Label.new()
	ed_count_lbl.text = "0 / 36"
	ed_count_lbl.add_theme_font_size_override("font_size", 17)
	top.add_child(ed_count_lbl)

	var reset_btn := Button.new()
	reset_btn.text = "Preset"
	reset_btn.tooltip_text = "Load this Hero's 36-card Starter Preset"
	reset_btn.pressed.connect(_on_reset_preset)
	top.add_child(reset_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear"
	clear_btn.pressed.connect(_on_clear_deck)
	top.add_child(clear_btn)

	ed_save_btn = Button.new()
	ed_save_btn.text = "Save"
	ed_save_btn.pressed.connect(func() -> void: _on_save_deck(false))
	top.add_child(ed_save_btn)

	ed_save_battle_btn = Button.new()
	ed_save_battle_btn.text = "⚔ Battle"
	ed_save_battle_btn.add_theme_stylebox_override("normal", DuelTheme.make_box(Color("#123c2d"), DuelTheme.ACCENT_PLAYABLE, 2, 6, 8))
	ed_save_battle_btn.add_theme_stylebox_override("hover", DuelTheme.make_box(Color("#19523e"), Color("#6ee7b7"), 2, 6, 8))
	ed_save_battle_btn.pressed.connect(func() -> void: _on_save_deck(true))
	top.add_child(ed_save_battle_btn)

	# Filter & Scryfall-Style Search Bar
	var filter_bar := HBoxContainer.new()
	filter_bar.add_theme_constant_override("separation", 10)
	editor_view.add_child(filter_bar)

	ed_filter_row = HBoxContainer.new()
	ed_filter_row.add_theme_constant_override("separation", 6)
	filter_bar.add_child(ed_filter_row)

	ed_search_input = LineEdit.new()
	ed_search_input.name = "DeckSearchInput"
	ed_search_input.placeholder_text = "Search (e.g. pwr:>2 cost:0 grd:>=3 is:chain)"
	ed_search_input.tooltip_text = "Scryfall-style search:\n• Numeric: pwr:>2  cost:<=1  grd:3  ch:>=2\n• Type/Style: t:atk  t:tech  s:hex  s:null  s:common\n• Keywords: is:chain  is:overclock  is:sync  is:chamber  is:counter  is:revenge\n• Text: o:shield  o:\"draw 2\"  • Negate with - (e.g. -t:tech)"
	ed_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_search_input.custom_minimum_size = Vector2(210, 32)
	ed_search_input.add_theme_font_size_override("font_size", 15)
	ed_search_input.text_changed.connect(func(new_q: String) -> void:
		filter_query = new_q
		if ed_search_clear_btn != null:
			ed_search_clear_btn.visible = not new_q.strip_edges().is_empty()
		_rebuild_pool_and_decklist()
	)
	filter_bar.add_child(ed_search_input)

	ed_search_clear_btn = Button.new()
	ed_search_clear_btn.text = "✕"
	ed_search_clear_btn.visible = false
	ed_search_clear_btn.custom_minimum_size = Vector2(30, 32)
	ed_search_clear_btn.tooltip_text = "Clear search"
	ed_search_clear_btn.pressed.connect(func() -> void:
		ed_search_input.text = ""
		filter_query = ""
		ed_search_clear_btn.visible = false
		_rebuild_pool_and_decklist()
	)
	filter_bar.add_child(ed_search_clear_btn)

	# Main Split: Left = Legal Card Pool, Right = Decklist & Curve
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	editor_view.add_child(split)

	var pool_panel := PanelContainer.new()
	pool_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pool_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0e1422"), DuelTheme.BORDER_SUBTLE, 1, 10, 10))
	split.add_child(pool_panel)

	var pool_scroll := ScrollContainer.new()
	pool_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pool_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pool_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pool_panel.add_child(pool_scroll)

	ed_pool_grid = GridContainer.new()
	ed_pool_grid.columns = 5
	ed_pool_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_pool_grid.add_theme_constant_override("h_separation", 10)
	ed_pool_grid.add_theme_constant_override("v_separation", 12)
	pool_scroll.add_child(ed_pool_grid)

	# Right Decklist Sidebar
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(316, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#111726"), DuelTheme.BORDER_BRASS, 1, 10, 10))
	split.add_child(side)

	var side_v := VBoxContainer.new()
	side_v.add_theme_constant_override("separation", 8)
	side.add_child(side_v)

	# Hero Signature Plaque pinned at top of Decklist Sidebar
	ed_sig_box = PanelContainer.new()
	ed_sig_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#151c2e"), DuelTheme.BORDER_BRASS, 1, 8, 8))
	side_v.add_child(ed_sig_box)

	var sig_v := VBoxContainer.new()
	sig_v.add_theme_constant_override("separation", 3)
	ed_sig_box.add_child(sig_v)

	var sig_hdr := HBoxContainer.new()
	sig_hdr.add_theme_constant_override("separation", 6)
	sig_v.add_child(sig_hdr)
	sig_hdr.add_child(DuelIcon.make_kind(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 14.0))

	ed_sig_name_lbl = Label.new()
	ed_sig_name_lbl.text = "SIGNATURE"
	ed_sig_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_sig_name_lbl.clip_text = true
	ed_sig_name_lbl.add_theme_font_size_override("font_size", 15)
	ed_sig_name_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	sig_hdr.add_child(ed_sig_name_lbl)

	ed_sig_desc_rtl = RichTextLabel.new()
	ed_sig_desc_rtl.bbcode_enabled = true
	ed_sig_desc_rtl.fit_content = true
	ed_sig_desc_rtl.scroll_active = false
	ed_sig_desc_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ed_sig_desc_rtl.add_theme_font_size_override("normal_font_size", 15)
	ed_sig_desc_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	ed_sig_desc_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sig_v.add_child(ed_sig_desc_rtl)

	ed_curve_lbl = Label.new()
	ed_curve_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ed_curve_lbl.add_theme_font_size_override("font_size", 15)
	ed_curve_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	side_v.add_child(ed_curve_lbl)

	side_v.add_child(HSeparator.new())

	var dl_scroll := ScrollContainer.new()
	dl_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dl_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_v.add_child(dl_scroll)

	ed_decklist_box = VBoxContainer.new()
	ed_decklist_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed_decklist_box.add_theme_constant_override("separation", 4)
	dl_scroll.add_child(ed_decklist_box)

	ed_status_lbl = Label.new()
	ed_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ed_status_lbl.add_theme_font_size_override("font_size", 15)
	ed_status_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	side_v.add_child(ed_status_lbl)


func _refresh_editor() -> void:
	var h: HeroDef = CardCatalog.get_hero_def(editing_hero_id)
	if h != null:
		ed_hero_port.texture = CardWidget.get_card_art_texture(h.portrait_path)
		ed_hero_lbl.text = h.display_name.to_upper()
		ed_hero_lbl.add_theme_color_override("font_color", h.accent_color.lightened(0.25))
		for ch: Node in ed_style_pills.get_children():
			ch.queue_free()
		ed_style_pills.add_child(DuelIcon.make_style_pill(h.primary_style, DuelTypes.style_name(h.primary_style).to_upper(), 10, 12.0))
		ed_style_pills.add_child(DuelIcon.make_style_pill(h.secondary_style, DuelTypes.style_name(h.secondary_style).to_upper(), 10, 12.0))
		if ed_sig_box != null:
			ed_sig_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#151c2e"), h.accent_color.darkened(0.15), 1, 8, 8))
		if ed_sig_name_lbl != null:
			ed_sig_name_lbl.text = "SIGNATURE · %s" % h.signature_name.to_upper()
		if ed_sig_desc_rtl != null:
			ed_sig_desc_rtl.text = DuelIcon.format_syndicate_bbcode(h.signature_text, 12)

	_rebuild_filter_bar(h)
	_rebuild_pool_and_decklist()


func _rebuild_filter_bar(h: HeroDef) -> void:
	for ch: Node in ed_filter_row.get_children():
		ch.queue_free()

	var style_opts: Array[Dictionary] = [{"label": "All", "val": -1}]
	if h != null:
		style_opts.append({"label": DuelTypes.style_name(h.primary_style), "val": int(h.primary_style)})
		style_opts.append({"label": DuelTypes.style_name(h.secondary_style), "val": int(h.secondary_style)})
	style_opts.append({"label": "Common", "val": int(DuelTypes.Style.COMMON)})

	var pill_idle := DuelTheme.make_pill_box(Color("#151e32"), DuelTheme.BORDER_SUBTLE, 2, 7, 10, 5)
	var pill_hover := DuelTheme.make_pill_box(Color("#1e2a45"), DuelTheme.BORDER_BRASS, 2, 7, 10, 5)

	for opt: Dictionary in style_opts:
		var val: int = int(opt["val"])
		var b := Button.new()
		b.text = String(opt["label"])
		b.add_theme_font_size_override("font_size", 15)
		var is_act: bool = (filter_style == val)
		b.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#2a2210"), DuelTheme.ACCENT_GOLD, 2, 7, 10, 5) if is_act else pill_idle)
		b.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#352b14"), DuelTheme.ACCENT_GOLD, 2, 7, 10, 5) if is_act else pill_hover)
		b.add_theme_stylebox_override("pressed", DuelTheme.make_pill_box(Color("#2a2210"), DuelTheme.ACCENT_GOLD, 2, 7, 10, 5))
		b.pressed.connect(func() -> void:
			filter_style = val
			_refresh_editor()
		)
		ed_filter_row.add_child(b)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(14, 0)
	ed_filter_row.add_child(sp)

	for p_opt: Array in [["All Ch", 0], ["● +1", 1], ["●● +2", 2], ["●●● +3", 3]]:
		var pv: int = int(p_opt[1])
		var pb := Button.new()
		pb.text = String(p_opt[0])
		pb.add_theme_font_size_override("font_size", 15)
		var is_pact: bool = (filter_pitch == pv)
		pb.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#123447"), Color("#22d3ee"), 2, 7, 10, 5) if is_pact else pill_idle)
		pb.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#18455e"), Color("#22d3ee"), 2, 7, 10, 5) if is_pact else pill_hover)
		pb.add_theme_stylebox_override("pressed", DuelTheme.make_pill_box(Color("#123447"), Color("#22d3ee"), 2, 7, 10, 5))
		pb.pressed.connect(func() -> void:
			filter_pitch = pv
			_refresh_editor()
		)
		ed_filter_row.add_child(pb)

	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(14, 0)
	ed_filter_row.add_child(sp2)

	for t_opt: Array in [
		["All Types", -1, Color("#e2e8f0")],
		["Attack", int(DuelTypes.CardType.ATTACK), Color("#f97316")],
		["Technique", int(DuelTypes.CardType.TECHNIQUE), Color("#f0abfc")],
	]:
		var tv: int = int(t_opt[1])
		var tcol: Color = t_opt[2] as Color
		var tb := Button.new()
		tb.text = String(t_opt[0])
		tb.add_theme_font_size_override("font_size", 15)
		var is_tact: bool = (filter_type == tv)
		tb.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(tcol.darkened(0.72), tcol, 2, 7, 10, 5) if is_tact else pill_idle)
		tb.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(tcol.darkened(0.62), tcol, 2, 7, 10, 5) if is_tact else pill_hover)
		tb.add_theme_stylebox_override("pressed", DuelTheme.make_pill_box(tcol.darkened(0.72), tcol, 2, 7, 10, 5))
		tb.pressed.connect(func() -> void:
			filter_type = tv
			_refresh_editor()
		)
		ed_filter_row.add_child(tb)


func _rebuild_pool_and_decklist() -> void:
	for ch: Node in ed_pool_grid.get_children():
		ch.queue_free()
	for ch: Node in ed_decklist_box.get_children():
		ch.queue_free()

	# Adapt grid columns to viewport width so zero cards clip horizontally at 1280px+!
	var vp_w: float = get_viewport_rect().size.x
	var avail_w: float = maxf(600.0, vp_w - 400.0)
	ed_pool_grid.columns = maxi(3, int(floorf(avail_w / 244.0)))

	var legal_cards: Array[CardDef] = CardCatalog.get_legal_cards_for_hero(editing_hero_id)
	var uid_counter: int = 10000
	for cdef: CardDef in legal_cards:
		if filter_style != -1 and int(cdef.style) != filter_style:
			continue
		if filter_pitch != 0 and cdef.charge != filter_pitch:
			continue
		if filter_type != -1 and int(cdef.card_type) != filter_type:
			continue
		if not filter_query.strip_edges().is_empty() and not card_matches_query(cdef, filter_query):
			continue

		var cid: StringName = cdef.id
		var cur_cnt: int = int(editing_counts.get(cid, 0))

		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		ed_pool_grid.add_child(cell)

		var inst := CardInstance.new(uid_counter, cdef, 0)
		uid_counter += 1
		var cw := CardWidget.new()
		cw.allow_hover_tilt = false
		cw.setup(inst, cdef.cost, false, false, false, false, false, false, 1.0, true)
		cw.primary_clicked.connect(func(_u: int) -> void: _adjust_card(cid, 1))
		cw.card_hovered.connect(func(w: CardWidget) -> void: _show_keyword_tip(cdef, w))
		cw.card_unhovered.connect(func(w: CardWidget) -> void: _hide_keyword_tip(w))
		cell.add_child(cw)

		var ctrl_row := HBoxContainer.new()
		ctrl_row.alignment = BoxContainer.ALIGNMENT_CENTER
		ctrl_row.add_theme_constant_override("separation", 6)
		cell.add_child(ctrl_row)

		var minus_b := Button.new()
		minus_b.text = "−"
		minus_b.custom_minimum_size = Vector2(30, 26)
		minus_b.disabled = cur_cnt <= 0
		minus_b.pressed.connect(func() -> void: _adjust_card(cid, -1))
		ctrl_row.add_child(minus_b)

		var cnt_l := Label.new()
		cnt_l.text = "%d / %d" % [cur_cnt, DuelTypes.COPY_LIMIT]
		cnt_l.add_theme_font_size_override("font_size", 15)
		cnt_l.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE if cur_cnt > 0 else DuelTheme.TEXT_MUTED)
		ctrl_row.add_child(cnt_l)

		var plus_b := Button.new()
		plus_b.text = "+"
		plus_b.custom_minimum_size = Vector2(30, 26)
		plus_b.disabled = cur_cnt >= DuelTypes.COPY_LIMIT or _total_cards() >= DuelTypes.DECK_SIZE
		plus_b.pressed.connect(func() -> void: _adjust_card(cid, 1))
		ctrl_row.add_child(plus_b)

	# Build sorted Decklist sidebar
	var flat_ids: Array[StringName] = _flatten_counts()
	var total: int = flat_ids.size()
	var valid_res: Dictionary = DeckStore.validate_deck(editing_hero_id, flat_ids)
	var is_valid: bool = bool(valid_res.get("valid", false))

	ed_count_lbl.text = "%d / %d" % [total, DuelTypes.DECK_SIZE]
	ed_count_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE if is_valid else DuelTheme.ACCENT_GOLD)
	ed_save_btn.disabled = not is_valid
	ed_save_battle_btn.disabled = not is_valid

	var curve: Dictionary = DeckStore.summarize_curve(flat_ids)
	var co: Array = curve["costs"]
	var pi: Array = curve["pitches"]
	ed_curve_lbl.text = "0C:%d  1C:%d  2C:%d  3+:%d   ·   %dA / %dT\n● %d   ●● %d   ●●● %d" % [
		co[0], co[1], co[2], co[3], int(curve["attacks"]), int(curve["techs"]),
		pi[0], pi[1], pi[2]
	]

	var included_defs: Array[CardDef] = []
	for k: Variant in editing_counts.keys():
		var cid2: StringName = k as StringName
		if int(editing_counts[cid2]) > 0:
			var cd: CardDef = CardCatalog.get_card_def(cid2)
			if cd != null:
				included_defs.append(cd)
	included_defs.sort_custom(func(a: CardDef, b: CardDef) -> bool:
		if a.cost != b.cost:
			return a.cost < b.cost
		return a.display_name < b.display_name
	)

	for cd: CardDef in included_defs:
		var cid3: StringName = cd.id
		var cnt3: int = int(editing_counts[cid3])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var cd_hover: CardDef = cd
		row.mouse_entered.connect(func() -> void: _show_keyword_tip(cd_hover, row))
		row.mouse_exited.connect(func() -> void: _hide_keyword_tip(row))
		ed_decklist_box.add_child(row)

		var c_tag := Label.new()
		c_tag.text = "[%d]" % cd.cost
		c_tag.add_theme_font_size_override("font_size", 15)
		c_tag.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		row.add_child(c_tag)

		var n_lbl := Label.new()
		n_lbl.text = "%dx %s" % [cnt3, cd.display_name]
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_lbl.clip_text = true
		n_lbl.add_theme_font_size_override("font_size", 15)
		n_lbl.add_theme_color_override("font_color", DuelTypes.style_color(cd.style).lightened(0.30))
		row.add_child(n_lbl)

		var p_tag := Label.new()
		p_tag.text = "+%d" % cd.charge
		p_tag.add_theme_font_size_override("font_size", 15)
		p_tag.add_theme_color_override("font_color", Color("#22d3ee") if cd.charge >= 3 else (Color("#facc15") if cd.charge == 2 else Color("#fb923c")))
		row.add_child(p_tag)

		var rm_b := Button.new()
		rm_b.text = "−"
		rm_b.custom_minimum_size = Vector2(24, 22)
		rm_b.add_theme_font_size_override("font_size", 15)
		rm_b.pressed.connect(func() -> void: _adjust_card(cid3, -1))
		row.add_child(rm_b)

		var ad_b := Button.new()
		ad_b.text = "+"
		ad_b.custom_minimum_size = Vector2(24, 22)
		ad_b.add_theme_font_size_override("font_size", 15)
		ad_b.disabled = cnt3 >= DuelTypes.COPY_LIMIT or total >= DuelTypes.DECK_SIZE
		ad_b.pressed.connect(func() -> void: _adjust_card(cid3, 1))
		row.add_child(ad_b)

	if not is_valid:
		var rem: int = DuelTypes.DECK_SIZE - total
		ed_status_lbl.text = "Add %d more card%s to complete a legal 36-card deck." % [rem, "" if rem == 1 else "s"]
	elif ed_status_lbl.text.begins_with("Add "):
		ed_status_lbl.text = "Deck legal! Ready to save or battle."


func _adjust_card(cid: StringName, delta: int) -> void:
	var cur: int = int(editing_counts.get(cid, 0))
	var next_val: int = clampi(cur + delta, 0, DuelTypes.COPY_LIMIT)
	if delta > 0 and _total_cards() >= DuelTypes.DECK_SIZE:
		return
	if next_val <= 0:
		editing_counts.erase(cid)
	else:
		editing_counts[cid] = next_val
	_rebuild_pool_and_decklist()


func _total_cards() -> int:
	var s: int = 0
	for v: Variant in editing_counts.values():
		s += int(v)
	return s


func _flatten_counts() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in editing_counts.keys():
		var cid: StringName = k as StringName
		for _i: int in range(int(editing_counts[cid])):
			out.append(cid)
	return out


func _on_reset_preset() -> void:
	editing_counts.clear()
	for cid: StringName in DeckStore.clone_preset_card_ids(editing_hero_id):
		editing_counts[cid] = int(editing_counts.get(cid, 0)) + 1
	ed_status_lbl.text = "Loaded Starter Preset."
	_rebuild_pool_and_decklist()


func _on_clear_deck() -> void:
	editing_counts.clear()
	ed_status_lbl.text = "Deck cleared."
	_rebuild_pool_and_decklist()


func _on_save_deck(go_battle: bool) -> void:
	var flat_ids: Array[StringName] = _flatten_counts()
	var valid_res: Dictionary = DeckStore.validate_deck(editing_hero_id, flat_ids)
	if not bool(valid_res.get("valid", false)):
		ed_status_lbl.text = ", ".join(valid_res.get("errors", []))
		return
	var saved: Dictionary = DeckStore.save_custom_deck(
		editing_deck_id, ed_name_input.text, editing_hero_id, flat_ids
	)
	editing_deck_id = String(saved.get("id", ""))
	ed_status_lbl.text = "Saved '%s'!" % String(saved.get("name", ""))
	if go_battle:
		battle_with_deck_requested.emit(editing_deck_id)


# ---------------------------------------------------------------------------
# SCRYFALL-STYLE CARD QUERY PARSER
# ---------------------------------------------------------------------------

static func card_matches_query(cdef: CardDef, query: String) -> bool:
	var tokens: Array[String] = _tokenize_query(query)
	for raw_tok: String in tokens:
		var tok: String = raw_tok.strip_edges()
		if tok.is_empty():
			continue
		var negate: bool = false
		if tok.begins_with("-") and tok.length() > 1:
			negate = true
			tok = tok.substr(1)
		var matched: bool = _eval_query_token(cdef, tok)
		if negate:
			matched = not matched
		if not matched:
			return false
	return true


static func _tokenize_query(query: String) -> Array[String]:
	var out: Array[String] = []
	var cur: String = ""
	var in_quotes: bool = false
	for i: int in range(query.length()):
		var ch: String = query[i]
		if ch == "\"":
			in_quotes = not in_quotes
			continue
		if (ch == " " or ch == "\t") and not in_quotes:
			if not cur.is_empty():
				out.append(cur)
				cur = ""
		else:
			cur += ch
	if not cur.is_empty():
		out.append(cur)
	return out


static func _eval_query_token(cdef: CardDef, tok: String) -> bool:
	var low: String = tok.to_lower()
	if low == "chain" or low == "+action" or low == "+1action":
		return cdef.grants_action or cdef.sync_grants_action

	# Check for operator separator: ":", ">=", "<=", "!=", ">", "<", "="
	var key: String = ""
	var op: String = ""
	var val: String = ""

	var colon_idx: int = low.find(":")
	if colon_idx > 0:
		key = low.substr(0, colon_idx)
		var rhs: String = low.substr(colon_idx + 1)
		if rhs.begins_with(">="):
			op = ">="
			val = rhs.substr(2)
		elif rhs.begins_with("<="):
			op = "<="
			val = rhs.substr(2)
		elif rhs.begins_with("!="):
			op = "!="
			val = rhs.substr(2)
		elif rhs.begins_with(">"):
			op = ">"
			val = rhs.substr(1)
		elif rhs.begins_with("<"):
			op = "<"
			val = rhs.substr(1)
		elif rhs.begins_with("="):
			op = "="
			val = rhs.substr(1)
		else:
			op = "="
			val = rhs
	else:
		for cmp_op: String in [">=", "<=", "!=", ">", "<", "="]:
			var idx: int = low.find(cmp_op)
			if idx > 0:
				key = low.substr(0, idx)
				op = cmp_op
				val = low.substr(idx + cmp_op.length())
				break

	if not key.is_empty() and not val.is_empty():
		match key:
			"pwr", "power", "p":
				return _eval_numeric_cmp(cdef.power, op, val)
			"cost", "c":
				return _eval_numeric_cmp(cdef.cost, op, val)
			"grd", "guard", "g":
				return _eval_numeric_cmp(cdef.guard, op, val)
			"ch", "chg", "charge", "pitch":
				return _eval_numeric_cmp(cdef.charge, op, val)
			"t", "type":
				var t_str: String = "attack" if cdef.card_type == DuelTypes.CardType.ATTACK else "technique"
				if val == "atk":
					return cdef.card_type == DuelTypes.CardType.ATTACK
				if val == "tech":
					return cdef.card_type == DuelTypes.CardType.TECHNIQUE
				return t_str.contains(val)
			"s", "style":
				return DuelTypes.style_name(cdef.style).to_lower().contains(val)
			"o", "text", "oracle":
				return cdef.rules_text.to_lower().contains(val)
			"is", "kw", "keyword":
				match val:
					"chain", "action", "+action", "goagain":
						return cdef.grants_action or cdef.sync_grants_action
					"overclock", "oc":
						return cdef.has_overclock()
					"sync":
						return cdef.sync_style != DuelTypes.Style.COMMON
					"chamber", "chambered":
						return cdef.chambered_bonus_power > 0 or cdef.chambered_cost_reduction > 0 or cdef.chambered_shield > 0
					"counter", "trap":
						return cdef.is_chamber_counter()
					"revenge":
						return cdef.bonus_power_if_damaged_last_turn > 0
					"onhit", "on-hit":
						return cdef.rules_text.to_lower().contains("on-hit")
					"shield":
						return cdef.rules_text.to_lower().contains("shield")
					"draw":
						return cdef.rules_text.to_lower().contains("draw")
					"reclaim":
						return cdef.rules_text.to_lower().contains("reclaim")
					"mill":
						return cdef.rules_text.to_lower().contains("scrap top")
					_:
						return cdef.rules_text.to_lower().contains(val)

	# Bare word: search card name, rules text, style, and type
	var haystack: String = "%s %s %s %s %s" % [
		cdef.display_name.to_lower(),
		cdef.rules_text.to_lower(),
		DuelTypes.style_name(cdef.style).to_lower(),
		"attack" if cdef.card_type == DuelTypes.CardType.ATTACK else "technique",
		"chain +1 action" if (cdef.grants_action or cdef.sync_grants_action) else "",
	]
	return haystack.contains(low)


static func _eval_numeric_cmp(actual: int, op: String, val_str: String) -> bool:
	if not val_str.is_valid_int():
		return false
	var target: int = int(val_str)
	match op:
		"=": return actual == target
		"!=": return actual != target
		">": return actual > target
		">=": return actual >= target
		"<": return actual < target
		"<=": return actual <= target
		_: return false


func _show_hero_sig_tip(h: HeroDef, anchor: Control) -> void:
	if _keyword_tip_host == null or h == null or anchor == null:
		return
	var rem_p: PanelContainer = DuelIcon.build_hero_signature_reminder_panel(h)
	if rem_p == null:
		_hide_keyword_tip()
		return
	_present_tip_panel(rem_p, anchor)


func _show_keyword_tip(cdef: CardDef, anchor: Control) -> void:
	if _keyword_tip_host == null or cdef == null or anchor == null:
		return
	var rem_p: PanelContainer = DuelIcon.build_keyword_reminder_panel(cdef)
	if rem_p == null:
		_hide_keyword_tip()
		return
	_present_tip_panel(rem_p, anchor)


func _present_tip_panel(rem_p: PanelContainer, anchor: Control) -> void:
	for ch: Node in _keyword_tip_host.get_children():
		_keyword_tip_host.remove_child(ch)
		ch.queue_free()
	_keyword_tip_host.add_child(rem_p)
	var min_sz: Vector2 = rem_p.get_combined_minimum_size()
	var tip_sz := Vector2(maxf(248.0, min_sz.x), maxf(64.0, min_sz.y))
	rem_p.size = tip_sz
	_keyword_tip_host.size = tip_sz

	var vp_sz: Vector2 = get_viewport_rect().size
	var a_rect: Rect2 = anchor.get_global_rect()
	var tx: float = a_rect.end.x + 12.0
	if tx + tip_sz.x > vp_sz.x - 10.0:
		tx = a_rect.position.x - tip_sz.x - 12.0
	tx = clampf(tx, 8.0, maxf(8.0, vp_sz.x - tip_sz.x - 8.0))
	var ty: float = clampf(a_rect.position.y, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 12.0))
	_keyword_tip_host.position = Vector2(roundf(tx), roundf(ty))
	_keyword_tip_source = anchor
	_keyword_tip_host.visible = true


func _hide_keyword_tip(source: Control = null) -> void:
	if source != null and _keyword_tip_source != null and source != _keyword_tip_source:
		return
	_keyword_tip_source = null
	if _keyword_tip_host != null:
		_keyword_tip_host.visible = false
