class_name TutorialOverlay
extends Control

signal exit_tutorial_requested
signal intro_continue_requested
signal intro_back_requested

var _target_ctrl: Control = null
var _target_rect: Rect2 = Rect2()
var _has_target: bool = false
var _block_outside: bool = false
var _prefer_below: bool = false
var _is_free_play: bool = false
var _pulse_time: float = 0.0
var _nudge_flash: float = 0.0
var _arrow_from_top: bool = true

var _scrim_top: ColorRect
var _scrim_bottom: ColorRect
var _scrim_left: ColorRect
var _scrim_right: ColorRect
var _draw_layer: Control

var _coach_panel: PanelContainer
var _step_lbl: Label
var _title_lbl: Label
var _body_rtl: RichTextLabel
var _coach_exit_btn: Button
var _intro_nav_row: HBoxContainer
var _intro_back_btn: Button
var _intro_continue_btn: Button
var _is_intro_briefing: bool = false

var _top_banner: PanelContainer
var _top_banner_lbl: Label
var _top_exit_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 92
	visible = false
	_build_ui()


func _build_ui() -> void:
	# Subtle 22% scrim so the rest of the board (HP, Charge, Cycle, Rival) stays clearly readable
	var scrim_col := Color(0.02, 0.03, 0.07, 0.22)
	_scrim_top = _make_scrim_rect(scrim_col)
	_scrim_bottom = _make_scrim_rect(scrim_col)
	_scrim_left = _make_scrim_rect(scrim_col)
	_scrim_right = _make_scrim_rect(scrim_col)

	_draw_layer = Control.new()
	_draw_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_layer.draw.connect(_on_draw_spotlight)
	add_child(_draw_layer)

	# Always-visible compact top banner with Exit Tutorial button
	_top_banner = PanelContainer.new()
	_top_banner.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_pill_box(Color(0.08, 0.11, 0.19, 0.96), DuelTheme.ACCENT_GOLD, 2, 8, 12, 5)
	)
	add_child(_top_banner)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 12)
	_top_banner.add_child(top_h)

	_top_banner_lbl = Label.new()
	_top_banner_lbl.text = "TUTORIAL MODE"
	_top_banner_lbl.add_theme_font_size_override("font_size", 15)
	_top_banner_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	top_h.add_child(_top_banner_lbl)

	_top_exit_btn = Button.new()
	_top_exit_btn.name = "ExitTutorialTopBtn"
	_top_exit_btn.text = "✕ Exit Tutorial"
	_top_exit_btn.custom_minimum_size = Vector2(118, 28)
	_top_exit_btn.add_theme_font_size_override("font_size", 15)
	_top_exit_btn.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#2a131c"), Color("#f43f5e"), 1, 6, 10, 3))
	_top_exit_btn.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#441b2b"), Color("#fb7185"), 1, 6, 10, 3))
	_top_exit_btn.add_theme_color_override("font_color", Color("#fecdd3"))
	_top_exit_btn.pressed.connect(func() -> void: exit_tutorial_requested.emit())
	top_h.add_child(_top_exit_btn)

	# Floating Coach-Mark Card
	_coach_panel = PanelContainer.new()
	_coach_panel.custom_minimum_size = Vector2(400, 0)
	_coach_panel.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_box(Color(0.075, 0.10, 0.175, 0.98), DuelTheme.ACCENT_GOLD, 2, 12, 14)
	)
	add_child(_coach_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	_coach_panel.add_child(cvb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	cvb.add_child(hdr)

	_step_lbl = Label.new()
	_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_lbl.add_theme_font_size_override("font_size", 15)
	_step_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
	hdr.add_child(_step_lbl)

	_coach_exit_btn = Button.new()
	_coach_exit_btn.text = "Exit"
	_coach_exit_btn.custom_minimum_size = Vector2(54, 24)
	_coach_exit_btn.add_theme_font_size_override("font_size", 15)
	_coach_exit_btn.pressed.connect(func() -> void: exit_tutorial_requested.emit())
	hdr.add_child(_coach_exit_btn)

	_title_lbl = Label.new()
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	_title_lbl.add_theme_font_size_override("font_size", 17)
	_title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	cvb.add_child(_title_lbl)

	_body_rtl = RichTextLabel.new()
	_body_rtl.bbcode_enabled = true
	_body_rtl.fit_content = true
	_body_rtl.scroll_active = false
	_body_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_rtl.custom_minimum_size = Vector2(372, 0)
	_body_rtl.add_theme_font_size_override("normal_font_size", 16)
	_body_rtl.add_theme_font_size_override("bold_font_size", 16)
	var tut_bold_f: Font = DuelTheme.get_ui_bold_font()
	if tut_bold_f != null:
		_body_rtl.add_theme_font_override("bold_font", tut_bold_f)
	_body_rtl.add_theme_constant_override("line_separation", 4)
	_body_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	_body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cvb.add_child(_body_rtl)

	_intro_nav_row = HBoxContainer.new()
	_intro_nav_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_nav_row.add_theme_constant_override("separation", 10)
	_intro_nav_row.visible = false
	cvb.add_child(_intro_nav_row)

	_intro_back_btn = Button.new()
	_intro_back_btn.name = "TutorialBackBtn"
	_intro_back_btn.text = "← Back"
	_intro_back_btn.visible = false
	_intro_back_btn.custom_minimum_size = Vector2(104, 40)
	_intro_back_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(_intro_back_btn, &"secondary", false, 8, 14, 6)
	_intro_back_btn.pressed.connect(func() -> void: intro_back_requested.emit())
	_intro_nav_row.add_child(_intro_back_btn)

	_intro_continue_btn = Button.new()
	_intro_continue_btn.name = "TutorialStartBtn"
	_intro_continue_btn.text = "Start Trial Match →"
	_intro_continue_btn.custom_minimum_size = Vector2(190, 40)
	_intro_continue_btn.add_theme_font_size_override("font_size", 15)
	DuelTheme.style_action_button(_intro_continue_btn, &"primary", true, 10, 16, 6)
	_intro_continue_btn.pressed.connect(func() -> void: intro_continue_requested.emit())
	_intro_nav_row.add_child(_intro_continue_btn)


func _make_scrim_rect(col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.gui_input.connect(_on_scrim_clicked)
	add_child(r)
	return r


func nudge() -> void:
	_nudge_flash = 1.0
	DuelAudio.play(&"ui_click", -6.0, 0.05)


func _on_scrim_clicked(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		nudge()


func show_intro_briefing(title: String, body_text: String, btn_text: String = "Next →") -> void:
	visible = true
	_is_free_play = false
	_is_intro_briefing = true
	_target_ctrl = null
	_has_target = false
	_block_outside = true
	_step_lbl.text = "HOW TO PLAY · QUICK BRIEFING"
	_title_lbl.text = title
	_body_rtl.custom_minimum_size = Vector2(540, 0)
	_body_rtl.text = DuelIcon.format_syndicate_bbcode(body_text, 15)
	_top_banner_lbl.text = "TUTORIAL · BRIEFING"
	_coach_panel.custom_minimum_size = Vector2(580, 0)
	_coach_panel.visible = true
	if _intro_nav_row != null:
		_intro_nav_row.visible = true
	if _intro_back_btn != null:
		_intro_back_btn.visible = false
	if _intro_continue_btn != null:
		_intro_continue_btn.text = btn_text
		_intro_continue_btn.visible = true
	_update_layout()
	call_deferred("_update_layout")


func show_step(
	step_tag: String,
	title: String,
	body_text: String,
	target_ctrl: Control,
	block_outside: bool = true,
	continue_btn_text: String = "",
	show_back_btn: bool = false,
	prefer_below: bool = false
) -> void:
	visible = true
	_is_free_play = false
	_is_intro_briefing = false
	_target_ctrl = target_ctrl
	_block_outside = block_outside
	_prefer_below = prefer_below
	_step_lbl.text = step_tag
	_title_lbl.text = title
	_body_rtl.custom_minimum_size = Vector2(372, 0)
	_body_rtl.text = DuelIcon.format_syndicate_bbcode(body_text, 14)
	_top_banner_lbl.text = "TUTORIAL · %s" % step_tag
	_coach_panel.custom_minimum_size = Vector2(400, 0)
	_coach_panel.visible = true
	if _intro_nav_row != null:
		_intro_nav_row.visible = not continue_btn_text.is_empty()
	if _intro_back_btn != null:
		_intro_back_btn.visible = show_back_btn and not continue_btn_text.is_empty()
	if _intro_continue_btn != null:
		if not continue_btn_text.is_empty():
			_intro_continue_btn.text = continue_btn_text
			_intro_continue_btn.visible = true
		else:
			_intro_continue_btn.visible = false
	_update_layout()
	call_deferred("_update_layout")


func show_free_play(banner_text: String = "TUTORIAL · Defeat Rival Sera to finish!") -> void:
	visible = true
	_is_free_play = true
	_is_intro_briefing = false
	_target_ctrl = null
	_has_target = false
	_block_outside = false
	_top_banner_lbl.text = banner_text
	_coach_panel.visible = false
	if _intro_nav_row != null:
		_intro_nav_row.visible = false
	_set_scrims_visible(false)
	_update_layout()
	if _draw_layer != null:
		_draw_layer.queue_redraw()


func hide_overlay() -> void:
	visible = false
	_target_ctrl = null
	_has_target = false
	_set_scrims_visible(false)


func _set_scrims_visible(vis: bool) -> void:
	for r: ColorRect in [_scrim_top, _scrim_bottom, _scrim_left, _scrim_right]:
		if r != null:
			r.visible = vis
			r.mouse_filter = Control.MOUSE_FILTER_STOP if (vis and _block_outside) else Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse_time += delta
	if _nudge_flash > 0.0:
		_nudge_flash = maxf(0.0, _nudge_flash - delta * 3.0)
	_update_layout()
	if _draw_layer != null:
		_draw_layer.queue_redraw()


func _update_layout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	# Keep top banner centered near top edge
	var ban_sz: Vector2 = _top_banner.get_combined_minimum_size()
	_top_banner.size = ban_sz
	_top_banner.position = Vector2((vp.x - ban_sz.x) * 0.5, 8.0)

	if _is_free_play:
		_set_scrims_visible(false)
		return

	_has_target = (_target_ctrl != null and is_instance_valid(_target_ctrl) and _target_ctrl.is_visible_in_tree())
	if _has_target:
		var raw_r: Rect2 = _target_ctrl.get_global_rect()
		if raw_r.size.x < 4.0 or raw_r.size.y < 4.0:
			_has_target = false
		else:
			_target_rect = raw_r.grow(6.0)

	if not _has_target:
		if _is_intro_briefing:
			_set_scrims_visible(true)
			_scrim_top.position = Vector2.ZERO
			_scrim_top.size = vp
			_scrim_bottom.size = Vector2.ZERO
			_scrim_left.size = Vector2.ZERO
			_scrim_right.size = Vector2.ZERO
			var b_sz: Vector2 = _coach_panel.get_combined_minimum_size()
			_coach_panel.size = Vector2(maxf(580.0, b_sz.x), b_sz.y)
			_coach_panel.position = Vector2((vp.x - _coach_panel.size.x) * 0.5, maxf(68.0, (vp.y - _coach_panel.size.y) * 0.46))
			return
		_set_scrims_visible(false)
		var c_sz: Vector2 = _coach_panel.get_combined_minimum_size()
		_coach_panel.size = Vector2(maxf(360.0, c_sz.x), c_sz.y)
		_coach_panel.position = Vector2((vp.x - _coach_panel.size.x) * 0.5, 62.0)
		return

	# Position 4 scrim panels cleanly around the cutout _target_rect
	_set_scrims_visible(true)
	var x0: float = clampf(_target_rect.position.x, 0.0, vp.x)
	var y0: float = clampf(_target_rect.position.y, 0.0, vp.y)
	var x1: float = clampf(_target_rect.end.x, 0.0, vp.x)
	var y1: float = clampf(_target_rect.end.y, 0.0, vp.y)

	_scrim_top.position = Vector2(0.0, 0.0)
	_scrim_top.size = Vector2(vp.x, y0)

	_scrim_bottom.position = Vector2(0.0, y1)
	_scrim_bottom.size = Vector2(vp.x, maxf(0.0, vp.y - y1))

	_scrim_left.position = Vector2(0.0, y0)
	_scrim_left.size = Vector2(x0, maxf(0.0, y1 - y0))

	_scrim_right.position = Vector2(x1, y0)
	_scrim_right.size = Vector2(maxf(0.0, vp.x - x1), maxf(0.0, y1 - y0))

	# Position coach-mark card cleanly above or below the spotlighted target
	var coach_min: Vector2 = _coach_panel.get_combined_minimum_size()
	var coach_sz := Vector2(maxf(360.0, coach_min.x), maxf(96.0, coach_min.y))
	_coach_panel.size = coach_sz

	var cx: float = clampf(_target_rect.get_center().x - coach_sz.x * 0.5, 16.0, vp.x - coach_sz.x - 16.0)
	var arrow_gap: float = 42.0
	var place_above: bool = (not _prefer_below) and (_target_rect.get_center().y > vp.y * 0.45)
	if place_above and (y0 - arrow_gap - coach_sz.y) >= 54.0:
		_arrow_from_top = true
		_coach_panel.position = Vector2(cx, y0 - arrow_gap - coach_sz.y)
	else:
		_arrow_from_top = false
		_coach_panel.position = Vector2(cx, minf(vp.y - coach_sz.y - 16.0, y1 + arrow_gap))


func _on_draw_spotlight() -> void:
	if not visible or not _has_target or _is_free_play:
		return

	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 5.2)
	var border_col: Color = DuelTheme.ACCENT_GOLD.lightened(0.15 * pulse + 0.30 * _nudge_flash)
	var outer_glow := Color(border_col.r, border_col.g, border_col.b, 0.25 + 0.22 * pulse)

	# Soft outer halo + crisp inner gold spotlight border
	_draw_layer.draw_rect(_target_rect.grow(4.0 + 2.0 * pulse), outer_glow, false, 4.0)
	_draw_layer.draw_rect(_target_rect, border_col, false, 3.0)

	# Animated bouncing directional pointer arrow pointing straight at target
	var bounce: float = sin(_pulse_time * 6.5) * 5.0
	var tip_x: float = _target_rect.get_center().x
	var tip: Vector2
	var base_y: float
	var dir: float
	if _arrow_from_top:
		tip = Vector2(tip_x, _target_rect.position.y - 6.0 + bounce)
		dir = -1.0
		base_y = tip.y - 26.0
	else:
		tip = Vector2(tip_x, _target_rect.end.y + 6.0 - bounce)
		dir = 1.0
		base_y = tip.y + 26.0

	var head_y: float = tip.y + dir * 13.0
	var head_pts := PackedVector2Array([
		tip,
		Vector2(tip.x - 11.0, head_y),
		Vector2(tip.x + 11.0, head_y),
	])
	# Dark shadow outline for crisp contrast on any background
	_draw_layer.draw_line(Vector2(tip.x, base_y), Vector2(tip.x, head_y), Color(0.03, 0.05, 0.1, 0.9), 8.0)
	_draw_layer.draw_line(Vector2(tip.x, base_y), Vector2(tip.x, head_y), border_col, 4.5)
	_draw_layer.draw_colored_polygon(head_pts, border_col)
	_draw_layer.draw_polyline(PackedVector2Array([head_pts[0], head_pts[1], head_pts[2], head_pts[0]]), Color(0.05, 0.07, 0.12, 0.95), 2.0)
