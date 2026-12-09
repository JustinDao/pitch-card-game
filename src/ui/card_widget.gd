class_name CardWidget
extends PanelContainer

const OVERCLOCK_FOIL_SHADER: Shader = preload("res://assets/shaders/overclock_foil.gdshader")
const CARD_SHEEN_SHADER: Shader = preload("res://assets/shaders/card_sheen.gdshader")
const HOLD_TO_DRAG_MSEC: int = 160
const MOVE_TO_DRAG_PX: float = 7.0

static var _art_cache: Dictionary = {}
static var _last_hover_sfx_msec: int = 0

signal primary_clicked(card_uid: int)
signal channel_clicked(card_uid: int)
signal drag_started(card_uid: int, global_pos: Vector2)
signal drag_moved(card_uid: int, global_pos: Vector2)
signal drag_ended(card_uid: int, global_pos: Vector2)
signal card_hovered(card_widget: CardWidget)
signal card_unhovered(card_widget: CardWidget)

var card: CardInstance
var effective_cost: int = 0
var can_play_now: bool = false
var can_channel_now: bool = false
var guard_mode: bool = false
var guard_selected: bool = false
var from_chamber_display: bool = false
var chamber_select_mode: bool = false
var interactive_hover: bool = true
var allow_drag_reorder: bool = false
var allow_drag_to_play: bool = false
var allow_drag_anywhere: bool = false
var is_being_dragged: bool = false
var rest_rotation: float = 0.0
var rest_offset_y: float = 0.0

var _hover_tween: Tween
var _deal_tween: Tween
var _slide_tween: Tween
var _is_hovered: bool = false
var _sheen_mat: ShaderMaterial = null
var _hover_sheen_amount: float = 0.0
var _left_pressing: bool = false
var _press_global_pos: Vector2 = Vector2.ZERO
var _press_time_msec: int = 0
var _drag_grab_offset: Vector2 = Vector2.ZERO
var _last_drag_global_x: float = 0.0


static func get_card_art_texture(art_path: String) -> Texture2D:
	if art_path.is_empty():
		return null
	if _art_cache.has(art_path):
		return _art_cache[art_path] as Texture2D
	if ResourceLoader.exists(art_path):
		var loaded: Texture2D = load(art_path) as Texture2D
		if loaded != null:
			_art_cache[art_path] = loaded
			return loaded
	var abs_path: String = ProjectSettings.globalize_path(art_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_art_cache[art_path] = tex
			return tex
	return null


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

	custom_minimum_size = Vector2(roundf(228.0 * compact_scale), roundf(356.0 * compact_scale))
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


func apply_fan_pose(rot_rad: float, offset_y: float, instant: bool = false) -> void:
	rest_rotation = rot_rad
	rest_offset_y = offset_y
	if is_being_dragged or _is_hovered:
		return
	if instant or not is_inside_tree():
		rotation = rot_rad
		position.y = offset_y
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "rotation", rot_rad, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", offset_y, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_hover_enter() -> void:
	if not interactive_hover or is_being_dragged or not is_inside_tree():
		return
	_is_hovered = true
	pivot_offset = size * 0.5
	z_index = 18
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel(true)
	_hover_tween.tween_property(self, "scale", Vector2(1.055, 1.055), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if absf(rest_rotation) > 0.001 or absf(rest_offset_y) > 0.5:
		_hover_tween.tween_property(self, "position:y", rest_offset_y - 16.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_hover_sfx_msec >= 65:
		_last_hover_sfx_msec = now_ms
		DuelAudio.play(&"card_hover", 0.0, 0.06)
	card_hovered.emit(self)


func _on_hover_exit() -> void:
	_is_hovered = false
	if is_being_dragged:
		return
	z_index = 0
	card_unhovered.emit(self)
	if not is_inside_tree():
		scale = Vector2.ONE
		rotation = rest_rotation
		position.y = rest_offset_y
		return
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel(true)
	_hover_tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "rotation", rest_rotation, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "position:y", rest_offset_y, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	# Tactile 3D hover-tilt & dynamic specular sheen
	if _sheen_mat != null:
		var target_sheen: float = 1.0 if (_is_hovered or is_being_dragged) else 0.0
		if absf(_hover_sheen_amount - target_sheen) > 0.004 or target_sheen > 0.0:
			_hover_sheen_amount = lerpf(_hover_sheen_amount, target_sheen, clampf(delta * 14.0, 0.0, 1.0))
			_sheen_mat.set_shader_parameter("hover_amount", _hover_sheen_amount)
			if (_is_hovered or is_being_dragged) and size.x > 1.0 and size.y > 1.0:
				var local_m: Vector2 = get_local_mouse_position()
				var uv := Vector2(clampf(local_m.x / size.x, 0.0, 1.0), clampf(local_m.y / size.y, 0.0, 1.0))
				_sheen_mat.set_shader_parameter("mouse_uv", uv)
				if _is_hovered and not is_being_dragged:
					var tilt_target: float = (uv.x - 0.5) * 0.068
					rotation = lerpf(rotation, tilt_target, clampf(delta * 16.0, 0.0, 1.0))

	if not _left_pressing and not is_being_dragged:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if is_being_dragged:
			_finish_drag()
		else:
			_left_pressing = false
		return

	var gmouse: Vector2 = get_global_mouse_position()
	if _left_pressing and not is_being_dragged and allow_drag_reorder:
		if gmouse.distance_to(_press_global_pos) >= MOVE_TO_DRAG_PX or (Time.get_ticks_msec() - _press_time_msec) >= HOLD_TO_DRAG_MSEC:
			_begin_drag(gmouse)

	if is_being_dragged:
		var parent_ctrl := get_parent() as Control
		if parent_ctrl != null:
			var desired_local: Vector2 = (gmouse - _drag_grab_offset) - parent_ctrl.global_position
			if allow_drag_anywhere:
				desired_local.y = clampf(desired_local.y, -520.0, 520.0)
			elif allow_drag_to_play:
				desired_local.y = clampf(desired_local.y - 10.0, -520.0, 24.0)
			else:
				desired_local.y = clampf(desired_local.y - 10.0, -18.0, 8.0)
			position = position.lerp(desired_local, clampf(delta * 30.0, 0.0, 1.0))
		var vx: float = (gmouse.x - _last_drag_global_x) / maxf(delta, 0.001)
		_last_drag_global_x = gmouse.x
		var target_rot: float = clampf(vx * 0.00018, -0.09, 0.09)
		rotation = lerpf(rotation, target_rot, clampf(delta * 18.0, 0.0, 1.0))
		drag_moved.emit(card.uid, gmouse)


func _begin_drag(gmouse: Vector2) -> void:
	is_being_dragged = true
	_last_drag_global_x = gmouse.x
	pivot_offset = size * 0.5
	z_index = 45
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	if _slide_tween != null:
		_slide_tween.kill()
	if _hover_tween != null:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "scale", Vector2(1.065, 1.065), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	drag_started.emit(card.uid, gmouse)


func _finish_drag() -> void:
	var drop_pos: Vector2 = get_global_mouse_position()
	is_being_dragged = false
	_left_pressing = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive_hover else Control.CURSOR_ARROW
	drag_ended.emit(card.uid, drop_pos)
	if is_inside_tree():
		animate_snap_to_slot()


func animate_snap_to_slot() -> void:
	if not is_inside_tree():
		position = Vector2(0.0, rest_offset_y)
		rotation = rest_rotation
		scale = Vector2.ONE
		z_index = 0
		return
	if _slide_tween != null:
		_slide_tween.kill()
	if _hover_tween != null:
		_hover_tween.kill()
	_slide_tween = create_tween().set_parallel(true)
	_slide_tween.tween_property(self, "position", Vector2(0.0, rest_offset_y), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(self, "rotation", rest_rotation, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(self, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_slide_tween.chain().tween_callback(func() -> void: z_index = 0)


func animate_neighbor_slide(from_offset_x: float) -> void:
	if not is_inside_tree() or absf(from_offset_x) < 0.5:
		position.x = 0.0
		return
	if _slide_tween != null:
		_slide_tween.kill()
	position.x = from_offset_x
	_slide_tween = create_tween()
	_slide_tween.tween_property(self, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func _get_live_rules_text(ci: CardInstance) -> String:
	var raw: String = ci.def.rules_text
	if ci.overclock_stacks <= 0 or raw.is_empty():
		return raw
	var oc: int = ci.overclock_stacks
	var updated: String = raw
	var scaled_inline: bool = false
	for op_dict: Dictionary in ci.def.ops:
		var op_name: String = String(op_dict.get("op", ""))
		if bool(op_dict.get("add_overclock_buff", false)):
			var base_amt: int = int(op_dict.get("amount", 0))
			var total_amt: int = base_amt + oc * ci.def.overclock_buff_per_stack
			if ci.def.rules_text.contains("max +3"):
				total_amt = mini(3, total_amt)
			if op_name == "buff_next_attack":
				var old_tok: String = "Next Attack +%d Power" % base_amt
				if updated.contains(old_tok):
					updated = updated.replace(old_tok, "Next Attack [color=#ffbe0b]+%d Power[/color]" % total_amt)
					scaled_inline = true
			elif op_name == "heal":
				var old_h: String = "Restore %d HP" % base_amt
				if updated.contains(old_h):
					updated = updated.replace(old_h, "[color=#ffbe0b]Restore %d HP[/color]" % total_amt)
					scaled_inline = true
		elif bool(op_dict.get("add_overclock_shield", false)) and op_name == "shield":
			var base_s: int = int(op_dict.get("amount", 0))
			var per_s: int = int(op_dict.get("overclock_shield_per_stack", 1))
			var total_s: int = base_s + oc * per_s
			var old_s: String = "Gain Shield %d" % base_s
			if updated.contains(old_s):
				updated = updated.replace(old_s, "[color=#ffbe0b]Gain Shield %d[/color]" % total_s)
				scaled_inline = true
	if ci.def.overclock_shield_on_play > 0 and updated.contains("Gain Shield 1."):
		var tot_sh: int = 1 + oc * ci.def.overclock_shield_on_play
		updated = updated.replace("Gain Shield 1.", "[color=#ffbe0b]Gain Shield %d.[/color]" % tot_sh)
		scaled_inline = true
	if not scaled_inline and ci.def.overclock_power_per_stack == 0 and updated.contains("Overclock:"):
		updated = updated.replace("Overclock:", "[color=#ffbe0b]Overclock (Active):[/color]")
	return updated


func _rebuild_visuals(compact_scale: float) -> void:
	for child: Node in get_children():
		child.queue_free()

	var style_col: Color = DuelTypes.style_color(card.def.style)
	var border_col: Color = style_col.darkened(0.10)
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

	var card_sb := DuelTheme.make_box(bg_col, border_col, border_w, 9, 6)
	if can_play_now and not guard_mode and not chamber_select_mode:
		card_sb.shadow_color = Color(0.65, 0.96, 0.85, 0.32)
		card_sb.shadow_size = 7
	add_theme_stylebox_override("panel", card_sb)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 2)
	root_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root_vbox)

	# Full-card tactile specular sheen overlay (tracks mouse UV on hover, zero layout impact)
	_sheen_mat = null
	_hover_sheen_amount = 0.0
	if interactive_hover:
		var sheen_rect := ColorRect.new()
		sheen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen_rect.color = Color.WHITE
		sheen_rect.z_index = 2
		_sheen_mat = ShaderMaterial.new()
		_sheen_mat.shader = CARD_SHEEN_SHADER
		_sheen_mat.set_shader_parameter("tint_color", style_col.lightened(0.45))
		_sheen_mat.set_shader_parameter("hover_amount", 0.0)
		sheen_rect.material = _sheen_mat
		add_child(sheen_rect)

	# 0. Top Pitch Strip (FaB 3-Tier: Cyan = +3 Battery, Gold = +2 Hybrid, Ember = +1 Payoff)
	var pitch_col: Color
	var pitch_bg: Color
	var pitch_txt_col: Color
	var pips: String
	if card.def.charge >= 3:
		pitch_col = Color("#22d3ee")
		pitch_bg = Color("#0e3a4d")
		pitch_txt_col = Color("#67e8f9")
		pips = "●●●"
	elif card.def.charge == 2:
		pitch_col = Color("#facc15")
		pitch_bg = Color("#423007")
		pitch_txt_col = Color("#fef08a")
		pips = "●●"
	else:
		pitch_col = Color("#fb923c")
		pitch_bg = Color("#431f0c")
		pitch_txt_col = Color("#fed7aa")
		pips = "●"

	var pitch_strip := Panel.new()
	pitch_strip.custom_minimum_size = Vector2(0.0, maxf(3.0, roundf(3.0 * compact_scale)))
	pitch_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip_sb := StyleBoxFlat.new()
	strip_sb.bg_color = pitch_col
	strip_sb.corner_radius_top_left = 4
	strip_sb.corner_radius_top_right = 4
	strip_sb.corner_radius_bottom_left = 2
	strip_sb.corner_radius_bottom_right = 2
	pitch_strip.add_theme_stylebox_override("panel", strip_sb)
	root_vbox.add_child(pitch_strip)

	# 1. Top 4-Corner Header Bar: [COST Plate] | Title + Style | [PITCH Plate]
	var disp_f: Font = DuelTheme.get_display_font()
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 5)
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	root_vbox.add_child(top_bar)

	# Top-Left: Bold Cost Plate (Static 4-step Heat Ramp, no "COST" text)
	var cost_w: float = maxf(30.0, roundf(36.0 * compact_scale))
	var cost_h: float = maxf(30.0, roundf(34.0 * compact_scale))
	var orb_bg: Color
	var orb_border: Color
	match effective_cost:
		0:
			orb_bg = Color("#334155")
			orb_border = Color("#cbd5e1")
		1:
			orb_bg = Color("#a16207")
			orb_border = Color("#fef08a")
		2:
			orb_bg = Color("#c2410c")
			orb_border = Color("#fed7aa")
		_:
			orb_bg = Color("#b91c1c")
			orb_border = Color("#fecaca")
	var cost_plate := PanelContainer.new()
	cost_plate.custom_minimum_size = Vector2(cost_w, cost_h)
	cost_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(orb_bg, orb_border, 2, 7, 0))
	cost_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cost_lbl := Label.new()
	cost_lbl.text = "%d" % effective_cost
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if disp_f != null:
		cost_lbl.add_theme_font_override("font", disp_f)
	cost_lbl.add_theme_font_size_override("font_size", maxi(15, int(roundf(21.0 * compact_scale))))
	cost_lbl.add_theme_color_override("font_color", Color.WHITE)
	cost_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	cost_lbl.add_theme_constant_override("shadow_offset_y", 2)
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_plate.add_child(cost_lbl)
	top_bar.add_child(cost_plate)

	# Top-Center: Card Name + Syndicate Style Row
	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(title_vb)

	var title_lbl := Label.new()
	title_lbl.text = card.def.display_name
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	var name_len: int = card.def.display_name.length()
	var base_title_sz: float = 14.5
	if name_len >= 18:
		base_title_sz = 12.0
	elif name_len >= 15:
		base_title_sz = 13.0
	title_lbl.add_theme_font_size_override("font_size", maxi(11, int(roundf(base_title_sz * compact_scale))))
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(title_lbl)

	var style_row := HBoxContainer.new()
	style_row.alignment = BoxContainer.ALIGNMENT_CENTER
	style_row.add_theme_constant_override("separation", 3)
	style_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(style_row)

	var sub_font_sz: int = maxi(9, int(roundf(10.5 * compact_scale)))
	var icon_sz: float = maxf(10.0, roundf(12.0 * compact_scale))
	style_row.add_child(DuelIcon.make_style(card.def.style, icon_sz))
	var style_lbl := Label.new()
	style_lbl.text = DuelTypes.style_name(card.def.style).to_upper()
	style_lbl.add_theme_font_size_override("font_size", sub_font_sz)
	style_lbl.add_theme_color_override("font_color", style_col.lightened(0.28))
	style_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_row.add_child(style_lbl)

	if card.def.has_chamber_counter():
		style_row.add_child(DuelIcon.make_kind(DuelIcon.Kind.TYPE_COUNTER, DuelTheme.ACCENT_GOLD, icon_sz))
	if card.overclock_stacks > 0:
		var oc_lbl := Label.new()
		oc_lbl.text = "⚡+%d" % card.overclock_stacks
		oc_lbl.add_theme_font_size_override("font_size", maxi(9, int(roundf(10.0 * compact_scale))))
		oc_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		oc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		style_row.add_child(oc_lbl)

	# Top-Right: Bold Channel / Pitch Plate (+N + Pips)
	var pitch_w: float = maxf(32.0, roundf(38.0 * compact_scale))
	var pitch_plate := PanelContainer.new()
	pitch_plate.custom_minimum_size = Vector2(pitch_w, cost_h)
	pitch_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pitch_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(pitch_bg, pitch_col, 2, 7, 1))
	pitch_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pitch_vb := VBoxContainer.new()
	pitch_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	pitch_vb.add_theme_constant_override("separation", -2)
	pitch_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_plate.add_child(pitch_vb)

	var pitch_num := Label.new()
	pitch_num.text = "+%d" % card.def.charge
	pitch_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		pitch_num.add_theme_font_override("font", disp_f)
	pitch_num.add_theme_font_size_override("font_size", maxi(13, int(roundf(16.5 * compact_scale))))
	pitch_num.add_theme_color_override("font_color", Color.WHITE)
	pitch_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	pitch_num.add_theme_constant_override("shadow_offset_y", 1)
	pitch_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_vb.add_child(pitch_num)

	var pitch_pips := Label.new()
	pitch_pips.text = pips
	pitch_pips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch_pips.add_theme_font_size_override("font_size", maxi(7, int(roundf(8.5 * compact_scale))))
	pitch_pips.add_theme_color_override("font_color", pitch_txt_col)
	pitch_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pitch_vb.add_child(pitch_pips)
	top_bar.add_child(pitch_plate)

	# 3. Widescreen Art Plate (Near-exact 16:9 512x288 fit at 214px width = 116px tall!)
	var art_h: float = roundf(116.0 * compact_scale)
	var art_frame := PanelContainer.new()
	art_frame.clip_contents = true
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_border_col: Color = DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else style_col.darkened(0.08)
	art_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b101b"), art_border_col, 1, 6, 0))
	root_vbox.add_child(art_frame)

	var art_stack := Control.new()
	art_stack.custom_minimum_size = Vector2(0.0, art_h)
	art_stack.clip_contents = true
	art_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_child(art_stack)

	var art_tex: Texture2D = get_card_art_texture(card.def.art_path)
	if art_tex != null:
		var tex_rect := TextureRect.new()
		tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex_rect.texture = art_tex
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_stack.add_child(tex_rect)
	else:
		var emblem := CardEmblem.new()
		emblem.setup(card.def, card.overclock_stacks, art_h)
		emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_stack.add_child(emblem)

	if card.overclock_stacks > 0 or card.def.is_ephemeral:
		var foil_rect := ColorRect.new()
		foil_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		foil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var smat := ShaderMaterial.new()
		smat.shader = OVERCLOCK_FOIL_SHADER
		smat.set_shader_parameter("foil_color_b", style_col.lightened(0.30))
		smat.set_shader_parameter("intensity", 0.85 if card.def.is_ephemeral else (0.95 + 0.40 * float(card.overclock_stacks)))
		foil_rect.material = smat
		art_stack.add_child(foil_rect)

	# Floating Sync [Style] corner chip over bottom-left of art plate when card has a Sync trigger
	if card.def.sync_style != DuelTypes.Style.COMMON:
		var sync_col: Color = DuelTypes.style_color(card.def.sync_style)
		var sync_margin := MarginContainer.new()
		sync_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sync_margin.add_theme_constant_override("margin_left", 4)
		sync_margin.add_theme_constant_override("margin_bottom", 4)
		sync_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_stack.add_child(sync_margin)

		var sync_pill := PanelContainer.new()
		sync_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sync_pill.size_flags_vertical = Control.SIZE_SHRINK_END
		sync_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sync_pill.add_theme_stylebox_override(
			"panel",
			DuelTheme.make_box(Color(0.05, 0.08, 0.14, 0.88), sync_col, 1, 4, 3)
		)
		var sync_h := HBoxContainer.new()
		sync_h.add_theme_constant_override("separation", 3)
		sync_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sync_pill.add_child(sync_h)
		sync_h.add_child(DuelIcon.make_style(card.def.sync_style, maxf(9.0, roundf(11.5 * compact_scale))))
		var sync_l := Label.new()
		sync_l.text = "SYNC"
		sync_l.add_theme_font_size_override("font_size", maxi(8, int(roundf(9.5 * compact_scale))))
		sync_l.add_theme_color_override("font_color", sync_col.lightened(0.32))
		sync_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sync_h.add_child(sync_l)
		sync_margin.add_child(sync_pill)

	# 4. Rules Text Box (Fixed-height box so every card has 100% uniform height!)
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.clip_contents = true
	body_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#101522"), Color("#222b42"), 1, 5, 3))
	body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(body_panel)

	var eff_rules_len: int = card.def.rules_text.length() + (10 if card.def.grants_action else 0)
	var base_rules_sz: float = 13.5
	if eff_rules_len >= 66:
		base_rules_sz = 12.0
	elif eff_rules_len >= 48:
		base_rules_sz = 12.5
	var rules_font_sz: int = maxi(11, int(roundf(base_rules_sz * compact_scale)))
	var rules_icon_sz: int = maxi(12, int(roundf(14.0 * compact_scale)))
	var rules_rtl := RichTextLabel.new()
	rules_rtl.name = "RulesRTL"
	rules_rtl.bbcode_enabled = true
	rules_rtl.fit_content = false
	rules_rtl.scroll_active = false
	rules_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules_rtl.custom_minimum_size = Vector2(roundf(200.0 * compact_scale), 0.0)
	rules_rtl.add_theme_font_size_override("normal_font_size", rules_font_sz)
	rules_rtl.add_theme_constant_override("line_separation", 0)
	rules_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	rules_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var live_raw_rules: String = _get_live_rules_text(card)
	var formatted_rules: String = DuelIcon.format_syndicate_bbcode(live_raw_rules, rules_icon_sz, true)
	if card.def.grants_action:
		var act_prefix: String = "[color=#6ee7b7]⚡ Chain[/color]"
		formatted_rules = (act_prefix + " · " + formatted_rules) if not formatted_rules.is_empty() else act_prefix
	rules_rtl.text = formatted_rules
	body_panel.add_child(rules_rtl)

	# 5. Bottom 4-Corner Stat Bar: [PWR Plate] | Type Label | [GRD Plate] (sleek 32px height)
	var eff_grd: int = card.get_effective_guard(from_chamber_display)
	var foot_h: float = maxf(28.0, roundf(32.0 * compact_scale))
	var stat_w: float = maxf(44.0, roundf(54.0 * compact_scale))
	var stat_num_sz: int = maxi(15, int(roundf(19.0 * compact_scale)))
	var stat_ico_sz: float = maxf(11.0, roundf(13.0 * compact_scale))

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 4)
	footer_row.custom_minimum_size = Vector2(0.0, foot_h)
	footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(footer_row)

	# Bottom-Left: Bold Power (or Tech) Corner Plate (icon + large numeral side-by-side)
	var pwr_plate := PanelContainer.new()
	pwr_plate.custom_minimum_size = Vector2(stat_w, foot_h)
	pwr_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pwr_hb := HBoxContainer.new()
	pwr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pwr_hb.add_theme_constant_override("separation", 4)
	pwr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pwr_plate.add_child(pwr_hb)

	if card.def.card_type == DuelTypes.CardType.ATTACK:
		var pwr_bd: Color = DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color("#fb923c")
		var pwr_bg: Color = Color("#5c3a08") if card.overclock_stacks > 0 else Color("#5c200b")
		pwr_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(pwr_bg, pwr_bd, 2, 7, 2))
		var pwr_ico := DuelIcon.make_card_type(DuelTypes.CardType.ATTACK, stat_ico_sz)
		pwr_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pwr_hb.add_child(pwr_ico)
		var pwr_num := Label.new()
		pwr_num.text = "%d" % card.get_base_power()
		pwr_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if disp_f != null:
			pwr_num.add_theme_font_override("font", disp_f)
		pwr_num.add_theme_font_size_override("font_size", stat_num_sz)
		pwr_num.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color.WHITE)
		pwr_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		pwr_num.add_theme_constant_override("shadow_offset_y", 2)
		pwr_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwr_hb.add_child(pwr_num)
	else:
		var tech_col: Color = DuelIcon.color_for_card_type(DuelTypes.CardType.TECHNIQUE)
		pwr_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#083329"), tech_col, 2, 7, 2))
		var tech_ico := DuelIcon.make_card_type(DuelTypes.CardType.TECHNIQUE, stat_ico_sz)
		tech_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pwr_hb.add_child(tech_ico)
		var tech_lbl := Label.new()
		tech_lbl.text = "TECH"
		if disp_f != null:
			tech_lbl.add_theme_font_override("font", disp_f)
		tech_lbl.add_theme_font_size_override("font_size", maxi(9, int(roundf(10.5 * compact_scale))))
		tech_lbl.add_theme_color_override("font_color", tech_col.lightened(0.25))
		tech_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwr_hb.add_child(tech_lbl)
	footer_row.add_child(pwr_plate)

	var type_lbl := Label.new()
	type_lbl.text = "ATTACK" if card.def.card_type == DuelTypes.CardType.ATTACK else "TECHNIQUE"
	type_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	type_lbl.add_theme_font_size_override("font_size", maxi(9, int(roundf(10.0 * compact_scale))))
	type_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	type_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_row.add_child(type_lbl)

	# Bottom-Right: Bold Guard Corner Plate (shield icon + large numeral side-by-side)
	var grd_plate := PanelContainer.new()
	grd_plate.custom_minimum_size = Vector2(stat_w, foot_h)
	grd_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#122d5c"), DuelTheme.ACCENT_GUARD, 2, 7, 2))
	grd_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grd_hb := HBoxContainer.new()
	grd_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	grd_hb.add_theme_constant_override("separation", 4)
	grd_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_plate.add_child(grd_hb)

	var grd_ico := DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, DuelTheme.ACCENT_GUARD.lightened(0.2), stat_ico_sz)
	grd_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grd_hb.add_child(grd_ico)

	var grd_num := Label.new()
	grd_num.text = "%d" % eff_grd
	grd_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		grd_num.add_theme_font_override("font", disp_f)
	grd_num.add_theme_font_size_override("font_size", stat_num_sz)
	grd_num.add_theme_color_override("font_color", Color.WHITE)
	grd_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	grd_num.add_theme_constant_override("shadow_offset_y", 2)
	grd_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_hb.add_child(grd_num)
	footer_row.add_child(grd_plate)

	# 6. Full-Width Context Action Row (wide, comfortable side-by-side click targets!)
	if guard_mode:
		var g_btn := Button.new()
		g_btn.text = "✕ Return" if guard_selected else ("Guard (%d)" % eff_grd)
		g_btn.icon = DuelIcon.get_kind_texture(DuelIcon.Kind.STAT_GUARD, DuelTheme.ACCENT_GUARD, 14)
		g_btn.custom_minimum_size = Vector2(0.0, maxf(24.0, roundf(28.0 * compact_scale)))
		g_btn.add_theme_font_size_override("font_size", 13)
		g_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		root_vbox.add_child(g_btn)
	elif chamber_select_mode:
		var ch_btn := Button.new()
		ch_btn.text = "Set in Chamber"
		ch_btn.custom_minimum_size = Vector2(0.0, maxf(24.0, roundf(28.0 * compact_scale)))
		ch_btn.add_theme_font_size_override("font_size", 13)
		ch_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		root_vbox.add_child(ch_btn)
	elif can_play_now or can_channel_now:
		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 5)
		root_vbox.add_child(act_row)

		var btn_h: float = maxf(24.0, roundf(28.0 * compact_scale))
		var play_btn := Button.new()
		play_btn.text = "Attack" if card.def.card_type == DuelTypes.CardType.ATTACK else "Play"
		play_btn.icon = DuelIcon.get_kind_texture(
			DuelIcon.kind_for_card_type(card.def.card_type),
			DuelIcon.color_for_card_type(card.def.card_type),
			14
		)
		play_btn.disabled = not can_play_now
		play_btn.custom_minimum_size = Vector2(0.0, btn_h)
		play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play_btn.add_theme_font_size_override("font_size", 13)
		play_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		act_row.add_child(play_btn)

		if can_channel_now:
			var channel_btn := Button.new()
			channel_btn.name = "ChannelBtn"
			channel_btn.text = "Chan +%d" % card.def.charge
			channel_btn.tooltip_text = "Channel %s for +%d %s Charge (stacks to bottom of Deck)" % [
				card.def.display_name, card.def.charge, DuelTypes.style_name(card.def.style)
			]
			channel_btn.icon = DuelIcon.get_style_texture(card.def.style, 14)
			channel_btn.custom_minimum_size = Vector2(0.0, btn_h)
			channel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			channel_btn.add_theme_font_size_override("font_size", 13)
			var chan_norm := DuelTheme.make_box(pitch_bg, pitch_col.darkened(0.12), 1, 7, 4)
			chan_norm.content_margin_left = 6.0
			chan_norm.content_margin_right = 6.0
			var chan_hov := DuelTheme.make_box(pitch_bg.lightened(0.16), pitch_col, 2, 7, 4)
			chan_hov.content_margin_left = 6.0
			chan_hov.content_margin_right = 6.0
			var chan_prs := DuelTheme.make_box(pitch_bg.darkened(0.12), pitch_col, 1, 7, 4)
			chan_prs.content_margin_left = 6.0
			chan_prs.content_margin_right = 6.0
			channel_btn.add_theme_stylebox_override("normal", chan_norm)
			channel_btn.add_theme_stylebox_override("hover", chan_hov)
			channel_btn.add_theme_stylebox_override("pressed", chan_prs)
			channel_btn.add_theme_stylebox_override("focus", chan_hov)
			channel_btn.add_theme_color_override("font_color", pitch_txt_col)
			channel_btn.add_theme_color_override("font_hover_color", Color.WHITE)
			channel_btn.add_theme_color_override("font_pressed_color", pitch_txt_col)
			channel_btn.pressed.connect(func() -> void: channel_clicked.emit(card.uid))
			act_row.add_child(channel_btn)


func _gui_input(event: InputEvent) -> void:
	if not interactive_hover:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var instant_select_mode: bool = guard_mode or chamber_select_mode
				if mb.double_click and not instant_select_mode:
					_left_pressing = false
					primary_clicked.emit(card.uid)
					accept_event()
					return
				if allow_drag_reorder:
					_left_pressing = true
					_press_global_pos = mb.global_position
					_press_time_msec = Time.get_ticks_msec()
					_drag_grab_offset = mb.global_position - global_position
					accept_event()
				elif instant_select_mode:
					primary_clicked.emit(card.uid)
					accept_event()
			else:
				if is_being_dragged:
					_finish_drag()
					accept_event()
				elif _left_pressing:
					_left_pressing = false
					if (guard_mode or chamber_select_mode) and Rect2(Vector2.ZERO, size).grow(10.0).has_point(mb.position):
						primary_clicked.emit(card.uid)
					accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and can_channel_now and not is_being_dragged:
			channel_clicked.emit(card.uid)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _left_pressing and not is_being_dragged and allow_drag_reorder:
			if mm.global_position.distance_to(_press_global_pos) >= MOVE_TO_DRAG_PX:
				_begin_drag(mm.global_position)
				accept_event()
	elif event.is_action_pressed("ui_accept"):
		primary_clicked.emit(card.uid)
		accept_event()
