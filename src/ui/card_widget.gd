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
var effective_power_override: int = -1
var effective_guard_override: int = -1
var can_play_now: bool = false
var can_channel_now: bool = false
var guard_mode: bool = false
var guard_selected: bool = false
var from_chamber_display: bool = false
var chamber_select_mode: bool = false
var interactive_hover: bool = true
var allow_hover_tilt: bool = true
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
	p_interactive_hover: bool = true,
	p_effective_power: int = -1,
	p_effective_guard: int = -1
) -> void:
	card = p_card
	effective_cost = p_effective_cost
	effective_power_override = p_effective_power
	effective_guard_override = p_effective_guard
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
	if allow_hover_tilt:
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
				if _is_hovered and not is_being_dragged and allow_hover_tilt:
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
			var desired_global: Vector2 = parent_ctrl.global_position + desired_local
			global_position = global_position.lerp(desired_global, clampf(delta * 30.0, 0.0, 1.0))
		var vx: float = (gmouse.x - _last_drag_global_x) / maxf(delta, 0.001)
		_last_drag_global_x = gmouse.x
		var target_rot: float = clampf(vx * 0.00018, -0.09, 0.09)
		rotation = lerpf(rotation, target_rot, clampf(delta * 18.0, 0.0, 1.0))
		drag_moved.emit(card.uid, gmouse)


func _begin_drag(gmouse: Vector2) -> void:
	is_being_dragged = true
	_last_drag_global_x = gmouse.x
	pivot_offset = size * 0.5
	# Escape ancestor ScrollContainer / PanelContainer clip_contents so dragged cards never disappear over the Arena!
	var start_gpos: Vector2 = global_position
	var start_sz: Vector2 = size
	top_level = true
	size = start_sz
	global_position = start_gpos
	z_index = 95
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
	var end_gpos: Vector2 = global_position
	var parent_ctrl := get_parent() as Control
	is_being_dragged = false
	_left_pressing = false
	top_level = false
	if parent_ctrl != null:
		position = end_gpos - parent_ctrl.global_position
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if interactive_hover else Control.CURSOR_ARROW
	drag_ended.emit(card.uid, drop_pos)
	if is_inside_tree():
		animate_snap_to_slot()


func animate_snap_to_slot() -> void:
	top_level = false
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

	# Top-Left: Bold Cost Plate (Static 4-step Heat Ramp; turns bright Emerald Green with -N tag when discounted, Crimson with +N when taxed!)
	var base_cost: int = card.get_base_cost()
	var is_discounted: bool = (effective_cost < base_cost)
	var is_taxed: bool = (effective_cost > base_cost)
	var cost_w: float = maxf(30.0, roundf(36.0 * compact_scale))
	var cost_h: float = maxf(30.0, roundf(34.0 * compact_scale))
	var orb_bg: Color
	var orb_border: Color
	var cost_txt_col: Color = Color.WHITE
	if is_discounted:
		orb_bg = Color("#065f46")
		orb_border = Color("#4ade80")
		cost_txt_col = Color("#86efac")
	elif is_taxed:
		orb_bg = Color("#7f1d1d")
		orb_border = Color("#f87171")
		cost_txt_col = Color("#fecaca")
	else:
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
	cost_plate.name = "CostPlate"
	cost_plate.custom_minimum_size = Vector2(cost_w, cost_h)
	cost_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(orb_bg, orb_border, 2, 7, 0))
	cost_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_discounted or is_taxed:
		var cost_vb := VBoxContainer.new()
		cost_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_vb.add_theme_constant_override("separation", -3)
		cost_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cost_lbl := Label.new()
		cost_lbl.text = "%d" % effective_cost
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if disp_f != null:
			cost_lbl.add_theme_font_override("font", disp_f)
		cost_lbl.add_theme_font_size_override("font_size", maxi(13, int(roundf(17.0 * compact_scale))))
		cost_lbl.add_theme_color_override("font_color", cost_txt_col)
		cost_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		cost_lbl.add_theme_constant_override("shadow_offset_y", 1)
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_vb.add_child(cost_lbl)
		var delta_lbl := Label.new()
		delta_lbl.text = ("-%d" % (base_cost - effective_cost)) if is_discounted else ("+%d" % (effective_cost - base_cost))
		delta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		delta_lbl.add_theme_font_size_override("font_size", maxi(8, int(roundf(9.5 * compact_scale))))
		delta_lbl.add_theme_color_override("font_color", Color("#bbf7d0") if is_discounted else Color("#fca5a5"))
		delta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_vb.add_child(delta_lbl)
		cost_plate.add_child(cost_vb)
	else:
		var cost_lbl := Label.new()
		cost_lbl.text = "%d" % effective_cost
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if disp_f != null:
			cost_lbl.add_theme_font_override("font", disp_f)
		cost_lbl.add_theme_font_size_override("font_size", maxi(15, int(roundf(21.0 * compact_scale))))
		cost_lbl.add_theme_color_override("font_color", cost_txt_col)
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
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
		oc_lbl.text = "★+%d" % card.overclock_stacks
		oc_lbl.add_theme_font_size_override("font_size", maxi(9, int(roundf(10.0 * compact_scale))))
		oc_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		oc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		style_row.add_child(oc_lbl)

	# Top-Right: Bold Channel / Pitch Plate (+N + Pips)
	var pitch_w: float = maxf(32.0, roundf(38.0 * compact_scale))
	var pitch_plate := PanelContainer.new()
	pitch_plate.name = "PitchPlate"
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
	var art_h: float = roundf(100.0 * compact_scale)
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

	# 4. Rules Text Box (Hearthstone-style: centered, bold keywords, clear paragraph breaks between clauses!)
	var body_panel := PanelContainer.new()
	body_panel.name = "RulesBodyPanel"
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.clip_contents = true
	var body_sb := DuelTheme.make_box(Color("#101522"), Color("#222b42"), 1, 5, 4)
	body_sb.content_margin_left = 6.0
	body_sb.content_margin_right = 6.0
	body_panel.add_theme_stylebox_override("panel", body_sb)
	body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(body_panel)

	var body_clip := Control.new()
	body_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_clip.clip_contents = true
	body_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_panel.add_child(body_clip)

	var body_center := VBoxContainer.new()
	body_center.alignment = BoxContainer.ALIGNMENT_CENTER
	body_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_clip.add_child(body_center)

	var live_raw_rules: String = _get_live_rules_text(card)
	var formatted_rules: String = DuelIcon.format_syndicate_bbcode(live_raw_rules, maxi(12, int(roundf(14.0 * compact_scale))), true)
	var base_paras: int = formatted_rules.count("\n") + (0 if formatted_rules.is_empty() else 1)
	if card.def.grants_action:
		var act_prefix: String = "[b][color=#6ee7b7]⚡ Chain[/color][/b]"
		if formatted_rules.is_empty():
			formatted_rules = act_prefix
		elif base_paras >= 2 or card.def.rules_text.length() >= 44:
			formatted_rules = act_prefix + " · " + formatted_rules
		else:
			formatted_rules = act_prefix + "\n" + formatted_rules

	var has_action_row: bool = guard_mode or chamber_select_mode or can_play_now or can_channel_now
	var inline_icons: int = formatted_rules.count("[img=")
	var eff_rules_len: int = card.def.rules_text.length() + (12 if card.def.grants_action else 0) + (inline_icons * 8)
	var para_count: int = formatted_rules.count("\n") + 1
	var base_rules_sz: float = 16.0
	var line_sep: int = 1
	var para_sep: int = 5
	if eff_rules_len >= 70 or para_count >= 3:
		base_rules_sz = 11.5
		line_sep = 0
		para_sep = 1
	elif eff_rules_len >= 62:
		base_rules_sz = 12.5
		line_sep = 0
		para_sep = 2
	elif eff_rules_len >= 46 or para_count >= 2:
		base_rules_sz = 14.0
		para_sep = 4
	elif eff_rules_len >= 32:
		base_rules_sz = 15.0
		para_sep = 4
	if not has_action_row:
		base_rules_sz = minf(17.0, base_rules_sz + 1.5)
		para_sep = maxi(para_sep, 4)
	var rules_font_sz: int = maxi(10, int(roundf(base_rules_sz * compact_scale)))
	var rules_rtl := RichTextLabel.new()
	rules_rtl.name = "RulesRTL"
	rules_rtl.bbcode_enabled = true
	rules_rtl.fit_content = true
	rules_rtl.scroll_active = false
	rules_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_rtl.custom_minimum_size = Vector2(roundf(196.0 * compact_scale), 0.0)
	rules_rtl.add_theme_font_size_override("normal_font_size", rules_font_sz)
	rules_rtl.add_theme_font_size_override("bold_font_size", rules_font_sz)
	var bold_f: Font = DuelTheme.get_ui_bold_font()
	if bold_f != null:
		rules_rtl.add_theme_font_override("bold_font", bold_f)
	rules_rtl.add_theme_constant_override("line_separation", line_sep)
	rules_rtl.add_theme_constant_override("paragraph_separation", maxi(1, int(roundf(float(para_sep) * compact_scale))))
	rules_rtl.add_theme_color_override("default_color", Color("#edf2f7"))
	rules_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules_rtl.text = "[center]" + formatted_rules + "[/center]"
	body_center.add_child(rules_rtl)

	# 5. Bottom 4-Corner Stat Bar: [PWR Plate] | Type Label | [GRD Plate] (sleek 32px height)
	var base_grd: int = card.def.guard
	var eff_grd: int = effective_guard_override if effective_guard_override >= 0 else card.get_effective_guard(from_chamber_display)
	var grd_delta: int = eff_grd - base_grd
	var foot_h: float = maxf(28.0, roundf(32.0 * compact_scale))
	var stat_w: float = maxf(44.0, roundf(54.0 * compact_scale))
	var stat_num_sz: int = maxi(15, int(roundf(19.0 * compact_scale)))
	var stat_ico_sz: float = maxf(11.0, roundf(13.0 * compact_scale))

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 4)
	footer_row.custom_minimum_size = Vector2(0.0, foot_h)
	footer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(footer_row)

	# Bottom-Left: Bold Power (or Tech) Corner Plate (turns Emerald Green with +N when buffed, Crimson with -N when debuffed!)
	var pwr_plate := PanelContainer.new()
	pwr_plate.name = "PowerPlate"
	pwr_plate.custom_minimum_size = Vector2(stat_w, foot_h)
	pwr_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pwr_hb := HBoxContainer.new()
	pwr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pwr_hb.add_theme_constant_override("separation", 3)
	pwr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pwr_plate.add_child(pwr_hb)

	if card.def.card_type == DuelTypes.CardType.ATTACK:
		var base_pwr: int = card.def.power
		var eff_pwr: int = effective_power_override if effective_power_override >= 0 else card.get_base_power()
		var pwr_delta: int = eff_pwr - base_pwr
		var pwr_bd: Color = Color("#4ade80") if pwr_delta > 0 else (Color("#f87171") if pwr_delta < 0 else (DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color("#fb923c")))
		var pwr_bg: Color = Color("#065f46") if pwr_delta > 0 else (Color("#7f1d1d") if pwr_delta < 0 else (Color("#5c3a08") if card.overclock_stacks > 0 else Color("#5c200b")))
		var pwr_txt_col: Color = Color("#86efac") if pwr_delta > 0 else (Color("#fecaca") if pwr_delta < 0 else (DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color.WHITE))
		pwr_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(pwr_bg, pwr_bd, 2, 7, 2))
		var pwr_ico := DuelIcon.make_card_type(DuelTypes.CardType.ATTACK, stat_ico_sz)
		pwr_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pwr_hb.add_child(pwr_ico)
		if pwr_delta != 0:
			var pwr_vb := VBoxContainer.new()
			pwr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
			pwr_vb.add_theme_constant_override("separation", -4)
			pwr_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pwr_num := Label.new()
			pwr_num.text = "%d" % eff_pwr
			pwr_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if disp_f != null:
				pwr_num.add_theme_font_override("font", disp_f)
			pwr_num.add_theme_font_size_override("font_size", maxi(13, int(roundf(16.0 * compact_scale))))
			pwr_num.add_theme_color_override("font_color", pwr_txt_col)
			pwr_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
			pwr_num.add_theme_constant_override("shadow_offset_y", 1)
			pwr_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pwr_vb.add_child(pwr_num)
			var pwr_dl := Label.new()
			pwr_dl.text = ("+%d" % pwr_delta) if pwr_delta > 0 else ("%d" % pwr_delta)
			pwr_dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pwr_dl.add_theme_font_size_override("font_size", maxi(8, int(roundf(9.0 * compact_scale))))
			pwr_dl.add_theme_color_override("font_color", Color("#bbf7d0") if pwr_delta > 0 else Color("#fca5a5"))
			pwr_dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pwr_vb.add_child(pwr_dl)
			pwr_hb.add_child(pwr_vb)
		else:
			var pwr_num := Label.new()
			pwr_num.text = "%d" % eff_pwr
			pwr_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if disp_f != null:
				pwr_num.add_theme_font_override("font", disp_f)
			pwr_num.add_theme_font_size_override("font_size", stat_num_sz)
			pwr_num.add_theme_color_override("font_color", pwr_txt_col)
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

	# Bottom-Right: Bold Guard Corner Plate (turns Emerald Green with +N when buffed, Crimson with -N when debuffed!)
	var grd_plate := PanelContainer.new()
	grd_plate.name = "GuardPlate"
	grd_plate.custom_minimum_size = Vector2(stat_w, foot_h)
	var grd_bd: Color = Color("#4ade80") if grd_delta > 0 else (Color("#f87171") if grd_delta < 0 else DuelTheme.ACCENT_GUARD)
	var grd_bg: Color = Color("#065f46") if grd_delta > 0 else (Color("#7f1d1d") if grd_delta < 0 else Color("#122d5c"))
	var grd_txt_col: Color = Color("#86efac") if grd_delta > 0 else (Color("#fecaca") if grd_delta < 0 else Color.WHITE)
	grd_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(grd_bg, grd_bd, 2, 7, 2))
	grd_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grd_hb := HBoxContainer.new()
	grd_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	grd_hb.add_theme_constant_override("separation", 3)
	grd_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_plate.add_child(grd_hb)

	var grd_ico := DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, grd_bd.lightened(0.2), stat_ico_sz)
	grd_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grd_hb.add_child(grd_ico)

	if grd_delta != 0:
		var grd_vb := VBoxContainer.new()
		grd_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		grd_vb.add_theme_constant_override("separation", -4)
		grd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var grd_num := Label.new()
		grd_num.text = "%d" % eff_grd
		grd_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if disp_f != null:
			grd_num.add_theme_font_override("font", disp_f)
		grd_num.add_theme_font_size_override("font_size", maxi(13, int(roundf(16.0 * compact_scale))))
		grd_num.add_theme_color_override("font_color", grd_txt_col)
		grd_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
		grd_num.add_theme_constant_override("shadow_offset_y", 1)
		grd_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grd_vb.add_child(grd_num)
		var grd_dl := Label.new()
		grd_dl.text = ("+%d" % grd_delta) if grd_delta > 0 else ("%d" % grd_delta)
		grd_dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grd_dl.add_theme_font_size_override("font_size", maxi(8, int(roundf(9.0 * compact_scale))))
		grd_dl.add_theme_color_override("font_color", Color("#bbf7d0") if grd_delta > 0 else Color("#fca5a5"))
		grd_dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grd_vb.add_child(grd_dl)
		grd_hb.add_child(grd_vb)
	else:
		var grd_num := Label.new()
		grd_num.text = "%d" % eff_grd
		grd_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if disp_f != null:
			grd_num.add_theme_font_override("font", disp_f)
		grd_num.add_theme_font_size_override("font_size", stat_num_sz)
		grd_num.add_theme_color_override("font_color", grd_txt_col)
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


func setup_guard_plaque(
	p_card: CardInstance,
	p_from_chamber: bool = false,
	p_show_return: bool = true,
	p_interactive: bool = true
) -> void:
	card = p_card
	effective_cost = p_card.get_base_cost()
	can_play_now = false
	can_channel_now = false
	guard_mode = true
	guard_selected = p_show_return
	chamber_select_mode = false
	interactive_hover = p_interactive
	allow_hover_tilt = false
	allow_drag_to_play = false
	if not allow_drag_reorder:
		_left_pressing = false
		is_being_dragged = false
		top_level = false
		z_index = 0
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	var plaque_sz := Vector2(184.0, 114.0 if p_show_return else 94.0)
	custom_minimum_size = plaque_sz
	size = plaque_sz
	pivot_offset = plaque_sz * 0.5
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS

	var style_col: Color = DuelTypes.style_color(card.def.style)
	var eff_grd: int = card.get_effective_guard(p_from_chamber)
	var base_grd: int = card.def.guard
	var grd_delta: int = eff_grd - base_grd

	var sb := DuelTheme.make_box(Color("#0f1b33"), DuelTheme.ACCENT_GUARD, 2, 10, 6)
	sb.shadow_color = Color(0.22, 0.74, 0.97, 0.28)
	sb.shadow_size = 6
	add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(vb)

	# Top Art Strip + Guard Badge
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 6)
	top_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_h)

	var art_p := PanelContainer.new()
	art_p.custom_minimum_size = Vector2(96.0, 52.0)
	art_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_p.clip_contents = true
	art_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_p.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0a0e18"), style_col.darkened(0.2), 1, 6, 0))
	var art_tex: Texture2D = get_card_art_texture(card.def.art_path)
	if art_tex != null:
		var tr := TextureRect.new()
		tr.texture = art_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(96.0, 52.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_p.add_child(tr)
	top_h.add_child(art_p)

	# Bold Guard Plate (emerald if Counter-buffed!)
	var disp_f: Font = DuelTheme.get_display_font()
	var grd_bd: Color = Color("#4ade80") if grd_delta > 0 else DuelTheme.ACCENT_GUARD
	var grd_bg: Color = Color("#065f46") if grd_delta > 0 else Color("#122d5c")
	var grd_plate := PanelContainer.new()
	grd_plate.name = "GuardPlate"
	grd_plate.custom_minimum_size = Vector2(58.0, 52.0)
	grd_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(grd_bg, grd_bd, 2, 8, 2))
	var grd_vb := VBoxContainer.new()
	grd_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	grd_vb.add_theme_constant_override("separation", -2)
	grd_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_plate.add_child(grd_vb)
	var grd_row := HBoxContainer.new()
	grd_row.alignment = BoxContainer.ALIGNMENT_CENTER
	grd_row.add_theme_constant_override("separation", 3)
	grd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_row.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, grd_bd.lightened(0.2), 14.0))
	var grd_num := Label.new()
	grd_num.text = "%d" % eff_grd
	if disp_f != null:
		grd_num.add_theme_font_override("font", disp_f)
	grd_num.add_theme_font_size_override("font_size", 20)
	grd_num.add_theme_color_override("font_color", Color("#86efac") if grd_delta > 0 else Color.WHITE)
	grd_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grd_row.add_child(grd_num)
	grd_vb.add_child(grd_row)
	if grd_delta > 0:
		var dl := Label.new()
		dl.text = "+%d CTR" % grd_delta
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.add_theme_font_size_override("font_size", 9)
		dl.add_theme_color_override("font_color", Color("#bbf7d0"))
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grd_vb.add_child(dl)
	top_h.add_child(grd_plate)

	# Full unclipped Card Name
	var name_l := Label.new()
	name_l.text = card.get_title_with_overclock() + (" · CHM" if p_from_chamber else "")
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 13)
	name_l.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if card.overclock_stacks > 0 else Color.WHITE)
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_l)

	# Bottom Return Button (when staging in COMBAT_GUARD)
	if p_show_return:
		var ret_btn := Button.new()
		ret_btn.text = "✕ Return"
		ret_btn.custom_minimum_size = Vector2(0.0, 22.0)
		ret_btn.add_theme_font_size_override("font_size", 11)
		DuelTheme.style_action_button(ret_btn, &"neutral", false, 6, 8, 2)
		ret_btn.pressed.connect(func() -> void: primary_clicked.emit(card.uid))
		vb.add_child(ret_btn)
