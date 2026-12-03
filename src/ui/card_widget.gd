class_name CardWidget
extends PanelContainer

const OVERCLOCK_FOIL_SHADER: Shader = preload("res://assets/shaders/overclock_foil.gdshader")

signal primary_clicked(card_uid: int)
signal channel_clicked(card_uid: int)

var card: CardInstance
var effective_cost: int = 0
var can_play_now: bool = false
var can_channel_now: bool = false
var guard_mode: bool = false
var guard_selected: bool = false
var from_chamber_display: bool = false
var chamber_select_mode: bool = false
var interactive_hover: bool = true

var _hover_tween: Tween
var _deal_tween: Tween


func setup(
	p_card: CardInstance,
	p_effective_cost: int,
	p_can_play: bool,
	p_can_channel: bool,
	p_guard_mode: bool = false,
	p_guard_selected: bool = false,
	p_from_chamber: bool = false,
	p_chamber_select_mode: bool = false,
	compact_scale: float = 1.0,
	p_interactive_hover: bool = true
) -> void:
	card = p_card
	effective_cost = p_effective_cost
	can_play_now = p_can_play
	can_channel_now = p_can_channel
	guard_mode = p_guard_mode
	guard_selected = p_guard_selected
	from_chamber_display = p_from_chamber
	chamber_select_mode = p_chamber_select_mode
	interactive_hover = p_interactive_hover

	custom_minimum_size = Vector2(roundf(188.0 * compact_scale), roundf(250.0 * compact_scale))
	focus_mode = Control.FOCUS_ALL if interactive_hover else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive_hover else Control.CURSOR_ARROW

	if interactive_hover and not mouse_entered.is_connected(_on_hover_enter):
		mouse_entered.connect(_on_hover_enter)
		mouse_exited.connect(_on_hover_exit)

	_rebuild_visuals(compact_scale)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		pivot_offset = size * 0.5


func play_deal_pop(delay_sec: float = 0.0) -> void:
	if not is_inside_tree():
		return
	if _deal_tween != null:
		_deal_tween.kill()
	pivot_offset = custom_minimum_size * 0.5
	scale = Vector2(0.88, 0.88)
	modulate.a = 0.0
	_deal_tween = create_tween()
	if delay_sec > 0.0:
		_deal_tween.tween_interval(delay_sec)
	_deal_tween.set_parallel(true)
	_deal_tween.tween_property(self, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_deal_tween.tween_property(self, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_hover_enter() -> void:
	if not interactive_hover or not is_inside_tree():
		return
	pivot_offset = size * 0.5
	z_index = 12
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", Vector2(1.045, 1.045), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_hover_exit() -> void:
	z_index = 0
	if not is_inside_tree():
		scale = Vector2.ONE
		return
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _rebuild_visuals(compact_scale: float) -> void:
	for child: Node in get_children():
		child.queue_free()

	var style_col: Color = DuelTypes.style_color(card.def.style)
	var border_col: Color = style_col.darkened(0.12)
	var bg_col: Color = Color("#182032")
	var border_w: int = 2

	if guard_mode:
		if guard_selected:
			border_col = DuelTheme.ACCENT_GUARD
			bg_col = Color("#17304a")
			border_w = 3
		else:
			border_col = DuelTheme.ACCENT_GUARD.darkened(0.35)
	elif chamber_select_mode:
		border_col = DuelTheme.ACCENT_GOLD
		border_w = 2
	elif can_play_now:
		border_col = DuelTheme.ACCENT_PLAYABLE
		border_w = 3
	elif card.overclock_stacks > 0:
		border_col = DuelTheme.ACCENT_GOLD
		border_w = 2

	add_theme_stylebox_override("panel", DuelTheme.make_box(bg_col, border_col, border_w, 9, 7))

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 3)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# 1. Top Header: Cost | Name | Channel Charge
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 5)
	top_row.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_row)

	var cost_badge := PanelContainer.new()
	var cost_discounted: bool = effective_cost < card.def.cost
	cost_badge.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_box(
			Color("#0f5132") if cost_discounted else Color("#0f172a"),
			DuelTheme.ACCENT_PLAYABLE if cost_discounted else DuelTheme.BORDER_BRASS,
			1, 5, 3
		)
	)
	cost_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost_lbl := Label.new()
	cost_lbl.text = "%d" % effective_cost
	cost_lbl.add_theme_font_size_override("font_size", 15)
	cost_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if not cost_discounted else DuelTheme.ACCENT_PLAYABLE)
	cost_badge.add_child(cost_lbl)
	top_row.add_child(cost_badge)

	var title_lbl := Label.new()
	title_lbl.text = card.def.display_name
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	title_lbl.add_theme_font_size_override("font_size", int(roundf(13.5 * compact_scale)) if compact_scale < 0.95 else 14)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(title_lbl)

	var chg_badge := PanelContainer.new()
	chg_badge.add_theme_stylebox_override("panel", DuelTheme.make_box(style_col.darkened(0.55), style_col, 1, 5, 3))
	chg_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var chg_lbl := Label.new()
	chg_lbl.text = "+%d" % card.def.charge
	chg_lbl.add_theme_font_size_override("font_size", 13)
	chg_lbl.add_theme_color_override("font_color", Color.WHITE)
	chg_badge.add_child(chg_lbl)
	top_row.add_child(chg_badge)

	# 2. Style & Type strip + Overclock stacks
	var sub_row := HBoxContainer.new()
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(sub_row)

	var type_str: String = "ATK" if card.def.card_type == DuelTypes.CardType.ATTACK else "TECH"
	var sub_lbl := Label.new()
	sub_lbl.text = "%s · %s" % [DuelTypes.style_name(card.def.style).to_upper(), type_str]
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", style_col.lightened(0.25))
	sub_row.add_child(sub_lbl)

	if card.overclock_stacks > 0:
		var oc_lbl := Label.new()
		oc_lbl.text = "⚡ OC +%d" % card.overclock_stacks
		oc_lbl.add_theme_font_size_override("font_size", 11)
		oc_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		sub_row.add_child(oc_lbl)

	# 3. Illustrated Vector Emblem Art Plate + Optional Holographic Foil Shader
	var emblem := CardEmblem.new()
	emblem.setup(card.def, card.overclock_stacks, roundf(44.0 * compact_scale))
	root_vbox.add_child(emblem)

	if card.overclock_stacks > 0 or card.def.is_ephemeral:
		var foil_rect := ColorRect.new()
		foil_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		foil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var smat := ShaderMaterial.new()
		smat.shader = OVERCLOCK_FOIL_SHADER
		smat.set_shader_parameter("foil_color_b", style_col.lightened(0.30))
		smat.set_shader_parameter("intensity", 0.85 if card.def.is_ephemeral else (0.95 + 0.40 * float(card.overclock_stacks)))
		foil_rect.material = smat
		emblem.add_child(foil_rect)

	# 4. Rules Text Box
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#101522"), Color("#222b42"), 1, 5, 5))
	body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(body_panel)

	var rules_lbl := Label.new()
	rules_lbl.text = card.def.rules_text
	rules_lbl.custom_minimum_size = Vector2(roundf(156.0 * compact_scale), 0.0)
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_lbl.add_theme_font_size_override("font_size", 12)
	rules_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY)
	body_panel.add_child(rules_lbl)

	# 5. Stats Row: Power | Guard
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(stats_row)

	var pwr_lbl := Label.new()
	if card.def.card_type == DuelTypes.CardType.ATTACK:
		pwr_lbl.text = "PWR %d" % card.get_base_power()
		pwr_lbl.add_theme_color_override(
			"font_color",
			DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color("#fb923c")
		)
	else:
		pwr_lbl.text = "TECH"
		pwr_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	pwr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pwr_lbl.add_theme_font_size_override("font_size", 14)
	stats_row.add_child(pwr_lbl)

	var eff_grd: int = card.get_effective_guard(from_chamber_display)
	var grd_lbl := Label.new()
	grd_lbl.text = "GRD %d" % eff_grd
	grd_lbl.add_theme_font_size_override("font_size", 14)
	grd_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
	stats_row.add_child(grd_lbl)

	# 6. Context Action Row
	if guard_mode:
		var g_btn := Button.new()
		g_btn.text = "✓ GUARDING" if guard_selected else ("Guard (%d)" % eff_grd)
		g_btn.add_theme_font_size_override("font_size", 12)
		g_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		root_vbox.add_child(g_btn)
	elif chamber_select_mode:
		var ch_btn := Button.new()
		ch_btn.text = "Set in Chamber"
		ch_btn.add_theme_font_size_override("font_size", 12)
		ch_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		root_vbox.add_child(ch_btn)
	elif can_play_now or can_channel_now:
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 4)
		root_vbox.add_child(act_row)

		var play_btn := Button.new()
		play_btn.text = "Play"
		play_btn.disabled = not can_play_now
		play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_btn.add_theme_font_size_override("font_size", 12)
		play_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		act_row.add_child(play_btn)

		if can_channel_now:
			var channel_btn := Button.new()
			channel_btn.text = "Channel +%d" % card.def.charge
			channel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			channel_btn.add_theme_font_size_override("font_size", 12)
			channel_btn.pressed.connect(func() -> void: channel_clicked.emit(card.uid))
			act_row.add_child(channel_btn)


func _gui_input(event: InputEvent) -> void:
	if not interactive_hover:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				primary_clicked.emit(card.uid)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and can_channel_now:
				channel_clicked.emit(card.uid)
				accept_event()
	elif event.is_action_pressed("ui_accept"):
		primary_clicked.emit(card.uid)
		accept_event()
