class_name CardGalleryModal
extends PanelContainer

# Standalone, self-contained Card Gallery modal with non-blocking frame-budget pre-warming
# and live Search, Style, Type, Cost, Channel Charge, and Keyword filters.

signal closed
signal card_widget_created(cw: CardWidget)

var filter_style: int = -1
var filter_type: int = -1
var filter_cost: int = -1
var filter_charge: int = -1
var filter_keyword: String = ""
var search_text: String = ""

var title_lbl: Label
var grid: HFlowContainer
var style_btns: Dictionary = {}
var search_edit: LineEdit
var type_opt: OptionButton
var cost_opt: OptionButton
var charge_opt: OptionButton
var kw_opt: OptionButton

var entries: Array[Dictionary] = []
var _sorted_defs: Array[CardDef] = []
var _warm_idx: int = 0
var warm_done: bool = false
var _empty_lbl: Label = null


func build() -> void:
	visible = false
	z_index = 65
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.96), DuelTheme.BORDER_BRASS, 2, 0, 24))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	# Row 1: Title + Style Filters + Close
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vb.add_child(header)

	title_lbl = DuelTheme.make_label("CARD GALLERY", &"title", DuelTheme.ACCENT_GOLD)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 22)
	header.add_child(title_lbl)

	style_btns.clear()
	for f_opt: Dictionary in [
		{"st": -1, "lbl": "All"},
		{"st": int(DuelTypes.Style.COMMON), "lbl": "Common"},
		{"st": int(DuelTypes.Style.HEX), "lbl": "Hex"},
		{"st": int(DuelTypes.Style.BRAWL), "lbl": "Brawl"},
		{"st": int(DuelTypes.Style.SHADOW), "lbl": "Shadow"},
		{"st": int(DuelTypes.Style.CHEM), "lbl": "Chem"},
		{"st": int(DuelTypes.Style.NULL_STYLE), "lbl": "Null"},
		{"st": int(DuelTypes.Style.FORGE), "lbl": "Forge"},
		{"st": int(DuelTypes.Style.PULSE), "lbl": "Pulse"},
	]:
		var st_val: int = int(f_opt["st"])
		var fb := Button.new()
		fb.text = String(f_opt["lbl"])
		fb.custom_minimum_size = Vector2(0, 34)
		if st_val >= 0:
			fb.icon = DuelIcon.get_style_texture(st_val as DuelTypes.Style, 14)
		fb.pressed.connect(func() -> void: open_with_style(st_val))
		header.add_child(fb)
		style_btns[st_val] = fb

	var close_b := Button.new()
	close_b.name = "CloseCodexBtn"
	close_b.text = "Close (Esc)"
	close_b.custom_minimum_size = Vector2(0, 34)
	DuelTheme.style_action_button(close_b, &"neutral", false, 8, 12, 4)
	close_b.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	header.add_child(close_b)

	# Row 2: Search + Type + Cost + Channel Charge + Keyword + Clear Filters
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	vb.add_child(filter_row)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Search card name or text..."
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.custom_minimum_size = Vector2(220, 34)
	search_edit.text_changed.connect(func(new_t: String) -> void:
		search_text = new_t.strip_edges().to_lower()
		refresh_grid()
	)
	filter_row.add_child(search_edit)

	type_opt = OptionButton.new()
	type_opt.custom_minimum_size = Vector2(130, 34)
	type_opt.add_item("All Types", -1)
	type_opt.add_item("⚔ Attack", int(DuelTypes.CardType.ATTACK))
	type_opt.add_item("✦ Technique", int(DuelTypes.CardType.TECHNIQUE))
	type_opt.item_selected.connect(func(idx: int) -> void:
		filter_type = type_opt.get_item_id(idx)
		refresh_grid()
	)
	filter_row.add_child(type_opt)

	cost_opt = OptionButton.new()
	cost_opt.custom_minimum_size = Vector2(118, 34)
	cost_opt.add_item("Any Cost", -1)
	cost_opt.add_item("● 0 Cost", 0)
	cost_opt.add_item("● 1 Cost", 1)
	cost_opt.add_item("● 2 Cost", 2)
	cost_opt.add_item("● 3+ Cost", 3)
	cost_opt.item_selected.connect(func(idx: int) -> void:
		filter_cost = cost_opt.get_item_id(idx)
		refresh_grid()
	)
	filter_row.add_child(cost_opt)

	charge_opt = OptionButton.new()
	charge_opt.custom_minimum_size = Vector2(132, 34)
	charge_opt.add_item("Any Channel", -1)
	charge_opt.add_item("● +1 Charge", 1)
	charge_opt.add_item("● +2 Charge", 2)
	charge_opt.add_item("● +3 Charge", 3)
	charge_opt.item_selected.connect(func(idx: int) -> void:
		filter_charge = charge_opt.get_item_id(idx)
		refresh_grid()
	)
	filter_row.add_child(charge_opt)

	kw_opt = OptionButton.new()
	kw_opt.custom_minimum_size = Vector2(148, 34)
	var kw_opts: Array[String] = [
		"Any Keyword", "Chain", "Counter", "Overclock", "Sync",
		"Chambered", "On-Hit", "Shield", "Revenge", "Salvage", "Reforge", "Momentum",
	]
	for kw_s: String in kw_opts:
		kw_opt.add_item(kw_s)
	kw_opt.item_selected.connect(func(idx: int) -> void:
		filter_keyword = "" if idx == 0 else kw_opts[idx]
		refresh_grid()
	)
	filter_row.add_child(kw_opt)

	var clear_f_btn := Button.new()
	clear_f_btn.text = "Clear Filters"
	clear_f_btn.custom_minimum_size = Vector2(0, 34)
	DuelTheme.style_action_button(clear_f_btn, &"neutral", false, 8, 12, 4)
	clear_f_btn.pressed.connect(clear_filters)
	filter_row.add_child(clear_f_btn)

	var sub := RichTextLabel.new()
	sub.bbcode_enabled = true
	sub.fit_content = true
	sub.scroll_active = false
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("normal_font_size", DuelTheme.FONT_BODY)
	sub.add_theme_color_override("default_color", DuelTheme.TEXT_MUTED)
	sub.text = DuelIcon.format_syndicate_bbcode(
		"Deckbuilding Rule: Any Hero may equip cards from their 2 Syndicate Styles PLUS any Common card (Common Charge does not trigger Style Sync).",
		14
	)
	vb.add_child(sub)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_top", 12)
	pad.add_theme_constant_override("margin_bottom", 12)
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	sc.add_child(pad)

	grid = HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	pad.add_child(grid)


func clear_filters() -> void:
	filter_style = -1
	filter_type = -1
	filter_cost = -1
	filter_charge = -1
	filter_keyword = ""
	search_text = ""
	if search_edit != null:
		search_edit.text = ""
	if type_opt != null:
		type_opt.select(0)
	if cost_opt != null:
		cost_opt.select(0)
	if charge_opt != null:
		charge_opt.select(0)
	if kw_opt != null:
		kw_opt.select(0)
	refresh_grid()


func open_with_style(style_f: int = -1) -> void:
	filter_style = style_f
	refresh_grid()
	visible = true
	var close_b := find_child("CloseCodexBtn", true, false) as Button
	if close_b != null:
		close_b.grab_focus()


func warm_batch(batch_size: int, max_usec: int = 0) -> void:
	if warm_done or grid == null:
		return
	var start_usec: int = Time.get_ticks_usec()
	if _sorted_defs.is_empty():
		_sorted_defs = CardCatalog.get_all_deck_cards()
		_sorted_defs.sort_custom(func(a: CardDef, b: CardDef) -> bool:
			var a_has_art: bool = not a.art_path.is_empty()
			var b_has_art: bool = not b.art_path.is_empty()
			if a_has_art != b_has_art:
				return a_has_art
			if a.style != b.style:
				return int(a.style) < int(b.style)
			if a.cost != b.cost:
				return a.cost < b.cost
			return a.display_name < b.display_name
		)
	var end_idx: int = mini(_warm_idx + batch_size, _sorted_defs.size())
	while _warm_idx < end_idx:
		var cdef: CardDef = _sorted_defs[_warm_idx]
		var dummy := CardInstance.new(0, cdef, 0)
		var cw := CardWidget.new()
		cw.allow_hover_tilt = false
		cw.setup(dummy, cdef.cost, false, false, false, false, false, false, 1.0, false)
		card_widget_created.emit(cw)
		grid.add_child(cw)
		entries.append({
			"def": cdef,
			"widget": cw,
			"hay": (cdef.display_name + " " + cdef.rules_text + " " + DuelTypes.style_name(cdef.style)).to_lower(),
			"rules_lower": cdef.rules_text.to_lower(),
		})
		_warm_idx += 1
		if max_usec > 0 and (Time.get_ticks_usec() - start_usec) >= max_usec:
			break
	if _warm_idx >= _sorted_defs.size():
		_empty_lbl = DuelTheme.make_label(
			"No cards match your current filters — click Clear Filters to see all %d cards." % _sorted_defs.size(),
			&"body", DuelTheme.TEXT_MUTED
		)
		_empty_lbl.visible = false
		grid.add_child(_empty_lbl)
		warm_done = true


func ensure_built() -> void:
	if not warm_done:
		warm_batch(999)


func refresh_grid() -> void:
	ensure_built()
	for st_key: Variant in style_btns.keys():
		var sb: Button = style_btns[st_key] as Button
		if sb != null:
			var is_sel: bool = (int(st_key) == filter_style)
			DuelTheme.style_action_button(sb, &"accent" if is_sel else &"neutral", is_sel, 7, 10, 4)

	var kw_lower: String = filter_keyword.to_lower()
	var shown: int = 0
	for entry: Dictionary in entries:
		var cdef: CardDef = entry["def"] as CardDef
		var cw: CardWidget = entry["widget"] as CardWidget
		var ok: bool = true
		if filter_style >= 0 and int(cdef.style) != filter_style:
			ok = false
		elif filter_type >= 0 and int(cdef.card_type) != filter_type:
			ok = false
		elif filter_cost >= 0:
			if filter_cost == 3:
				if cdef.cost < 3:
					ok = false
			elif cdef.cost != filter_cost:
				ok = false
		if ok and filter_charge >= 0 and cdef.charge != filter_charge:
			ok = false
		if ok and not kw_lower.is_empty():
			if filter_keyword == "Chain":
				if not cdef.grants_action:
					ok = false
			elif not String(entry["rules_lower"]).contains(kw_lower):
				ok = false
		if ok and not search_text.is_empty():
			if not String(entry["hay"]).contains(search_text):
				ok = false
		cw.visible = ok
		if ok:
			shown += 1

	if _empty_lbl != null:
		_empty_lbl.visible = (shown == 0)

	var filter_name: String = "All Styles" if filter_style < 0 else DuelTypes.style_name(filter_style as DuelTypes.Style)
	title_lbl.text = "CARD GALLERY — %s (%d / %d)" % [filter_name, shown, entries.size()]
