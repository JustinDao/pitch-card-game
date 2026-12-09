class_name DuelScreen
extends Control

const AI_STEP_DELAY_SEC: float = 0.85
const HUD_CTRL_H: float = 36.0
const ARENA_BACKDROP_SHADER: Shader = preload("res://assets/shaders/arena_backdrop.gdshader")
const PORTRAIT_FRAME_SHADER: Shader = preload("res://assets/shaders/portrait_frame.gdshader")

var HUMAN_IDX: int = 0
var AI_IDX: int = 1
var is_online_match: bool = false
var is_tutorial_match: bool = false
var tutorial_stage: int = 0
var _tutorial_intro_dismissed: bool = false
var _tutorial_intro_step: int = 0
var _tutorial_surge_cell_granted: bool = false
var _tutorial_expected_action: String = ""
var _tutorial_expected_uid: int = -1
var tutorial_overlay: TutorialOverlay
var net_mgr: DuelNetwork
var engine: DuelEngine = DuelEngine.new()
var ai_busy: bool = false
var fast_ai: bool = false
var ai_pace_scale: float = 1.0
var human_hero_id: StringName = &"sera"
var human_deck_card_ids: Array[StringName] = []
var ai_hero_id: StringName = &"kade"
var picked_rival_choice: StringName = &"random"
var human_goes_first: bool = true

const GAUNTLET_SAVE_PATH: String = "user://gauntlet_progress.json"

var is_gauntlet_run: bool = false
var gauntlet_rivals: Array[StringName] = []
var gauntlet_stage: int = 0

# Per-match telemetry for Post-Match Stats screen
var _stat_damage_dealt: int = 0
var _stat_damage_taken: int = 0
var _stat_full_blocks: int = 0
var _stat_turn_dmg_cur: int = 0
var _stat_biggest_turn_dmg: int = 0

var settings_music_slider: HSlider
var settings_music_lbl: Label
var settings_music_btn: Button

# Pending interactive UI selections
var selected_guard_hand_uids: Array[int] = []
var selected_guard_chamber: bool = false
var pending_channel_order_uids: Array[int] = []
var _channel_stack_row: HBoxContainer = null
var flush_chamber_checked: bool = false
var codex_filter_style: int = -1 # -1 = All
var codex_filter_type: int = -1 # -1 = All, 0 = Attack, 1 = Technique
var codex_filter_cost: int = -1 # -1 = Any, 0/1/2/3 (3 = 3+)
var codex_filter_charge: int = -1 # -1 = Any, 1/2/3
var codex_filter_keyword: String = ""
var codex_search_text: String = ""
var codex_style_btns: Dictionary = {}
var codex_search_edit: LineEdit
var codex_type_opt: OptionButton
var codex_cost_opt: OptionButton
var codex_charge_opt: OptionButton
var codex_kw_opt: OptionButton
var _codex_entries: Array[Dictionary] = []
var _codex_sorted_defs: Array[CardDef] = []
var _codex_warm_idx: int = 0
var _codex_warm_done: bool = false
var _codex_empty_lbl: Label = null

# UI Node references
var outer_margin: MarginContainer
var fx_layer: Control
var arena_backdrop_mat: ShaderMaterial
var opp_portrait_box: PanelContainer
var opp_portrait_tex: TextureRect
var opp_portrait_mat: ShaderMaterial
var player_portrait_box: PanelContainer
var player_portrait_tex: TextureRect
var player_portrait_mat: ShaderMaterial

var top_status_lbl: Label
var opp_deck_lbl: Label
var opp_status_pill: PanelContainer
var opp_status_lbl: Label
var top_stats_lbl: Label
var opp_hp_bar: ProgressBar
var opp_hp_val_lbl: Label
var opp_shield_badge: PanelContainer
var opp_shield_lbl: Label
var opp_pills_box: HBoxContainer
var opp_scrap_btn: Button
var log_toggle_btn: Button
var codex_btn: Button
var sidebar_toggle_btn: Button
var new_match_btn: Button
var menu_btn: Button

var right_sidebar_col: VBoxContainer
var _sidebar_user_pinned: bool = false
var drag_drop_overlay: HBoxContainer
var drag_play_zone: PanelContainer
var drag_play_lbl: Label
var drag_chan_zone: PanelContainer
var drag_chan_lbl: Label
var _dragging_hand_uid: int = -1

# Visual Turn History Carousel (left/right wings inside Arena)
var _turn_history: Array[Dictionary] = []
var _turn_history_turn: int = -1
var _turn_history_last_seq: int = -1
var _turn_history_view_idx: int = -1 # -1 = Live view
var _committed_channel_uids: Dictionary = {}
var _last_combat_commit_uid: int = -999
var turn_carousel_left_box: HBoxContainer
var turn_carousel_right_box: HBoxContainer

var phase_banner_lbl: Label
var arena_panel_ref: PanelContainer
var rival_hand_box: HBoxContainer
var _arena_embers_human: CPUParticles2D
var _arena_embers_rival: CPUParticles2D
var _last_combat_style_col: Color = Color("#f97316")
var arena_detail_box: VBoxContainer
var arena_action_row: HBoxContainer

var player_hero_lbl: Label
var player_hp_lbl: Label
var player_hp_bar: ProgressBar
var player_hp_val_lbl: Label
var player_shield_badge: PanelContainer
var player_shield_lbl: Label
var player_deck_lbl: Label
var player_status_pill: PanelContainer
var player_status_lbl: Label
var sig_btn: Button
var charge_box: HBoxContainer
var undo_channel_btn: Button
var player_scrap_btn: Button
var hand_box: HBoxContainer
var chamber_holder: VBoxContainer
var end_turn_btn: Button

# Right Sidebar: Rival Channel Sections + Current Turn Log + Player Cycle Tracker
var rival_cycle_header_lbl: Label
var rival_cycle_vbox: VBoxContainer
var turn_log_title_lbl: Label
var turn_log_rich_lbl: RichTextLabel
var _turn_log_turn_number: int = -1
var cycle_header_lbl: Label
var cycle_list_vbox: VBoxContainer

# Full-Screen Navigation Views (Splash -> Deckbuilder / Battle Setup -> Duel)
var splash_menu: SplashMenu
var heroes_screen: HeroesScreen
var deckbuilder_screen: DeckbuilderScreen
var battle_setup_screen: BattleSetupScreen

# Modals & Floating Hover Preview
var hero_select_modal: PanelContainer
var rival_picker_btns: Dictionary = {}
var scrap_modal: PanelContainer
var scrap_modal_title: Label
var scrap_modal_grid: HFlowContainer
var codex_modal: PanelContainer
var codex_title_lbl: Label
var codex_grid: HFlowContainer
var log_modal: PanelContainer
var log_rich_lbl: RichTextLabel
var menu_modal: PanelContainer
var menu_modal_title: Label
var menu_modal_body: Label
var settings_modal: PanelContainer
var settings_vol_slider: HSlider
var settings_vol_lbl: Label
var settings_mute_btn: Button
var settings_pace_btn: Button
var settings_relay_input: LineEdit

var hover_preview_panel: PanelContainer
var hover_preview_holder: VBoxContainer
var keyword_tooltip_vbox: VBoxContainer
var _hovered_keyword_source: Control = null
var _hovered_keyword_vertical: bool = false
var _keyword_tip_tween: Tween

# Portrait cache & Game-Feel state (trauma shake + hit-stop + audio + ghost preview)
var audio_mgr: DuelAudio
var _portrait_cache: Dictionary = {}
var trauma: float = 0.0
var _shake_time: float = 0.0
var _hit_stop_id: int = 0
var _juice_initialized: bool = false
var _prev_hp: Array[int] = [20, 20]
var _prev_shield: Array[int] = [0, 0]
var _prev_human_charge: int = 0
var _prev_phase: DuelTypes.TurnPhase = DuelTypes.TurnPhase.MAIN
var _prev_defender_idx: int = -1
var _prev_turn_number: int = -1
var _hud_act_pill: PanelContainer = null
var _hud_charge_orbs: Array[PanelContainer] = []
var _known_hand_uids: Dictionary = {}
var _last_animated_combat_card_uid: int = -999
var _last_animated_event_seq: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = DuelTheme.build_theme()

	audio_mgr = DuelAudio.new()
	add_child(audio_mgr)

	net_mgr = DuelNetwork.new()
	add_child(net_mgr)
	net_mgr.room_joined.connect(_on_online_room_joined)
	net_mgr.peer_joined.connect(_on_online_peer_joined)
	net_mgr.peer_left.connect(_on_online_peer_left)
	net_mgr.match_start_received.connect(start_online_match)
	net_mgr.remote_action_received.connect(_on_remote_action)
	net_mgr.network_error.connect(_on_online_network_error)

	_build_layout()
	engine.state_changed.connect(_on_engine_state_changed)
	engine.log_added.connect(_on_engine_log_added)

	if OS.get_cmdline_user_args().has("--preview-duel"):
		fast_ai = true
		start_selected_match(&"sera", true, &"kade")
		if not engine.players[0].hand.is_empty():
			engine.channel_card(0, engine.players[0].hand[0].uid)
		if not engine.players[0].hand.is_empty():
			engine.players[0].hand[0].apply_overclock()
		engine.players[0].shield = 2
		# Also simulate Rival having 1 channeled batch so screenshot previews Rival Channel Sections!
		if engine.players[1].deck.size() >= 2:
			var r1: CardInstance = engine.players[1].deck.pop_front()
			var r2: CardInstance = engine.players[1].deck.pop_front()
			r1.apply_overclock()
			r2.apply_overclock()
			engine.players[1].deck.append(r1)
			engine.players[1].deck.append(r2)
			engine.players[1].known_bottom_uids.append(r1.uid)
			engine.players[1].known_bottom_uids.append(r2.uid)
			engine._record_public_bottom_batch(engine.players[1], [r1, r2], true, "T2 Channel")
		_refresh_ui()
	elif OS.get_cmdline_user_args().has("--preview-combat"):
		fast_ai = true
		start_selected_match(&"lyra", true, &"vane")
		# Simulate Vane swinging an Overclocked Vendetta Lariat into Lyra's Guard step!
		engine.active_player = AI_IDX
		var atk_c := CardInstance.new(999, CardCatalog.get_card_def(&"vendetta_lariat"), AI_IDX)
		atk_c.apply_overclock()
		atk_c.zone = DuelTypes.Zone.HAND
		engine.players[AI_IDX].hand.append(atk_c)
		engine.players[AI_IDX].charge_pips = [DuelTypes.Style.BRAWL, DuelTypes.Style.SHADOW]
		engine.players[AI_IDX].took_hp_damage_since_last_turn = true
		engine.play_card(AI_IDX, atk_c.uid)
		_refresh_ui()
	elif OS.get_cmdline_user_args().has("--preview-clash"):
		fast_ai = true
		start_selected_match(&"sera", true, &"vane")
		# Simulate Sera swinging Core Slam (8 Pwr) into Vane guarding with Pit Clinch (3G) + Counter-Grapple (Chamber 3G)!
		var slam := CardInstance.new(991, CardCatalog.get_card_def(&"core_slam"), HUMAN_IDX)
		slam.zone = DuelTypes.Zone.HAND
		engine.players[HUMAN_IDX].hand.append(slam)
		engine.players[HUMAN_IDX].charge_pips = [DuelTypes.Style.HEX, DuelTypes.Style.BRAWL]
		engine.players[HUMAN_IDX].channeled_styles_this_turn = [DuelTypes.Style.HEX]
		var g1 := CardInstance.new(992, CardCatalog.get_card_def(&"pit_clinch"), AI_IDX)
		g1.zone = DuelTypes.Zone.HAND
		engine.players[AI_IDX].hand.append(g1)
		var g2 := CardInstance.new(993, CardCatalog.get_card_def(&"counter_grapple"), AI_IDX)
		g2.zone = DuelTypes.Zone.CHAMBER
		engine.players[AI_IDX].chamber = g2
		engine.play_card(HUMAN_IDX, slam.uid)
		engine.submit_guard(AI_IDX, [g1.uid], true)
		_refresh_ui()
	elif OS.get_cmdline_user_args().has("--preview-samples"):
		fast_ai = true
		start_selected_match(&"sera", true, &"kade")
		engine.players[HUMAN_IDX].hand.clear()
		var sample_ids: Array[StringName] = [&"volt_uppercut", &"iron_stance", &"monowire_slash", &"chem_injector"]
		var next_u: int = 950
		for sid: StringName in sample_ids:
			var sc := CardInstance.new(next_u, CardCatalog.get_card_def(sid), HUMAN_IDX)
			next_u += 1
			sc.zone = DuelTypes.Zone.HAND
			if sid == &"volt_uppercut" or sid == &"chem_injector":
				sc.apply_overclock()
			engine.players[HUMAN_IDX].hand.append(sc)
		engine.players[HUMAN_IDX].charge_pips = [
			DuelTypes.Style.HEX,
			DuelTypes.Style.BRAWL,
			DuelTypes.Style.SHADOW,
			DuelTypes.Style.CHEM,
			DuelTypes.Style.COMMON,
		]
		engine.players[HUMAN_IDX].channeled_styles_this_turn = [DuelTypes.Style.HEX]
		engine.players[HUMAN_IDX].shield = 2
		if engine.players[HUMAN_IDX].deck.size() >= 2:
			var b1: CardInstance = engine.players[HUMAN_IDX].deck[engine.players[HUMAN_IDX].deck.size() - 2]
			var b2: CardInstance = engine.players[HUMAN_IDX].deck[engine.players[HUMAN_IDX].deck.size() - 1]
			b1.apply_overclock()
			engine.players[HUMAN_IDX].known_bottom_uids = [b1.uid, b2.uid]
		if engine.players[AI_IDX].deck.size() >= 2:
			var r1: CardInstance = engine.players[AI_IDX].deck.pop_front()
			var r2: CardInstance = engine.players[AI_IDX].deck.pop_front()
			r1.apply_overclock()
			engine.players[AI_IDX].deck.append(r1)
			engine.players[AI_IDX].deck.append(r2)
			engine.players[AI_IDX].known_bottom_uids = [r1.uid, r2.uid]
			engine._record_public_bottom_batch(engine.players[AI_IDX], [r1, r2], true, "T2 Channel")
		_refresh_ui()
		if OS.get_cmdline_user_args().has("--preview-tooltip") and hand_box.get_child_count() >= 2:
			var sample_slot := hand_box.get_child(1) as Control
			if sample_slot != null and sample_slot.get_child_count() > 0:
				var sample_cw := sample_slot.get_child(0) as CardWidget
				if sample_cw != null:
					show_keyword_reminders_for_widget.call_deferred(sample_cw)
	else:
		show_splash_menu()


func _process(delta: float) -> void:
	if not _codex_warm_done and DisplayServer.get_name() != "headless" and codex_grid != null:
		_warm_codex_batch(4, 3000)
	if hover_preview_panel != null and hover_preview_panel.visible:
		_position_hover_preview()
	if trauma > 0.0 and outer_margin != null:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
		trauma = maxf(trauma - 1.55 * real_dt, 0.0)
		var shake: float = trauma * trauma
		_shake_time += real_dt * 32.0
		var dx: float = 11.0 * shake * sin(_shake_time * 1.7)
		var dy: float = 7.5 * shake * sin(_shake_time * 2.3)
		if trauma <= 0.0001:
			trauma = 0.0
			dx = 0.0
			dy = 0.0
		outer_margin.offset_left = dx
		outer_margin.offset_right = dx
		outer_margin.offset_top = dy
		outer_margin.offset_bottom = dy


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_hide_hover_preview()
		if settings_modal != null and settings_modal.visible:
			settings_modal.visible = false
			_restore_default_focus()
			accept_event()
		elif log_modal.visible:
			log_modal.visible = false
			_restore_default_focus()
			accept_event()
		elif codex_modal.visible:
			codex_modal.visible = false
			_restore_default_focus()
			accept_event()
		elif scrap_modal.visible:
			scrap_modal.visible = false
			_restore_default_focus()
			accept_event()
		elif deckbuilder_screen != null and deckbuilder_screen.visible:
			if deckbuilder_screen.editor_view != null and deckbuilder_screen.editor_view.visible:
				deckbuilder_screen.open_hub()
			else:
				show_splash_menu()
			accept_event()
		elif battle_setup_screen != null and battle_setup_screen.visible:
			show_splash_menu()
			accept_event()
		elif heroes_screen != null and heroes_screen.visible:
			show_splash_menu()
			accept_event()
		elif (splash_menu == null or not splash_menu.visible) and not hero_select_modal.visible:
			_toggle_menu_modal()
			accept_event()


func start_selected_match(
	p_human_hero: StringName,
	p_first: bool,
	p_forced_rival: StringName = &"",
	p_human_deck_ids: Array[StringName] = []
) -> void:
	is_online_match = false
	is_tutorial_match = false
	tutorial_stage = 0
	_tutorial_surge_cell_granted = false
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	HUMAN_IDX = 0
	AI_IDX = 1
	if net_mgr != null:
		net_mgr.disconnect_room()
	human_hero_id = p_human_hero
	human_deck_card_ids = p_human_deck_ids.duplicate()
	var rival_target: StringName = p_forced_rival if p_forced_rival != &"" else picked_rival_choice
	if rival_target == &"random" or rival_target == &"":
		var pool: Array[StringName] = []
		for h: HeroDef in CardCatalog.get_all_heroes():
			if h.id != p_human_hero:
				pool.append(h.id)
		var pick_idx: int = int(Time.get_ticks_usec() % maxi(1, pool.size()))
		ai_hero_id = pool[pick_idx] if not pool.is_empty() else &"kade"
	else:
		ai_hero_id = rival_target

	human_goes_first = p_first
	if splash_menu != null:
		splash_menu.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	hero_select_modal.visible = false
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	_hide_hover_preview()

	selected_guard_hand_uids.clear()
	selected_guard_chamber = false
	pending_channel_order_uids.clear()
	flush_chamber_checked = false
	_juice_initialized = false
	_stat_damage_dealt = 0
	_stat_damage_taken = 0
	_stat_full_blocks = 0
	_stat_turn_dmg_cur = 0
	_stat_biggest_turn_dmg = 0
	DuelAudio.set_ambient_tension(0.0)
	_known_hand_uids.clear()
	_turn_history.clear()
	_turn_history_turn = -1
	_turn_history_last_seq = -1
	_turn_history_view_idx = -1
	_committed_channel_uids.clear()
	_last_combat_commit_uid = -999
	_last_animated_combat_card_uid = -999
	_last_animated_event_seq = -1
	trauma = 0.0
	log_rich_lbl.clear()
	if turn_log_rich_lbl != null:
		turn_log_rich_lbl.clear()
	_turn_log_turn_number = -1

	var seed_val: int = int(Time.get_ticks_usec() % 1000000) + 100
	var start_idx: int = HUMAN_IDX if human_goes_first else AI_IDX
	engine.start_match(human_hero_id, ai_hero_id, seed_val, start_idx, human_deck_card_ids)
	log_toggle_btn.text = "Log (%d)" % engine.event_log.size()
	_update_arena_hero_ambience()
	_play_vs_intro_banner()
	if not human_goes_first:
		_pump_ai_if_needed()
	else:
		_restore_default_focus()


func start_online_match(cfg: Dictionary) -> void:
	is_online_match = true
	is_tutorial_match = false
	tutorial_stage = 0
	_tutorial_surge_cell_granted = false
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	HUMAN_IDX = clampi(net_mgr.local_seat if net_mgr != null else 0, 0, 1)
	AI_IDX = 1 - HUMAN_IDX

	var p0_hero := StringName(String(cfg.get("p0_hero", "sera")))
	var p1_hero := StringName(String(cfg.get("p1_hero", "kade")))
	var p0_deck: Array[StringName] = []
	for cid: Variant in (cfg.get("p0_deck", []) as Array):
		p0_deck.append(StringName(String(cid)))
	var p1_deck: Array[StringName] = []
	for cid: Variant in (cfg.get("p1_deck", []) as Array):
		p1_deck.append(StringName(String(cid)))
	var seed_val: int = int(cfg.get("seed", 1337))
	var start_idx: int = clampi(int(cfg.get("starting_player", 0)), 0, 1)

	human_hero_id = p0_hero if HUMAN_IDX == 0 else p1_hero
	ai_hero_id = p1_hero if HUMAN_IDX == 0 else p0_hero
	human_deck_card_ids = p0_deck.duplicate() if HUMAN_IDX == 0 else p1_deck.duplicate()
	human_goes_first = (start_idx == HUMAN_IDX)

	if splash_menu != null:
		splash_menu.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	hero_select_modal.visible = false
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	_hide_hover_preview()

	selected_guard_hand_uids.clear()
	selected_guard_chamber = false
	pending_channel_order_uids.clear()
	flush_chamber_checked = false
	_juice_initialized = false
	_stat_damage_dealt = 0
	_stat_damage_taken = 0
	_stat_full_blocks = 0
	_stat_turn_dmg_cur = 0
	_stat_biggest_turn_dmg = 0
	DuelAudio.set_ambient_tension(0.0)
	_known_hand_uids.clear()
	_turn_history.clear()
	_turn_history_turn = -1
	_turn_history_last_seq = -1
	_turn_history_view_idx = -1
	_committed_channel_uids.clear()
	_last_combat_commit_uid = -999
	_last_animated_combat_card_uid = -999
	_last_animated_event_seq = -1
	trauma = 0.0
	log_rich_lbl.clear()
	if turn_log_rich_lbl != null:
		turn_log_rich_lbl.clear()
	_turn_log_turn_number = -1

	engine.start_match(p0_hero, p1_hero, seed_val, start_idx, p0_deck, p1_deck)
	log_toggle_btn.text = "Log (%d)" % engine.event_log.size()
	_update_arena_hero_ambience()
	_play_vs_intro_banner()
	_restore_default_focus()


func start_tutorial_match() -> void:
	_leave_online_room_if_active()
	is_tutorial_match = true
	tutorial_stage = 0
	_tutorial_intro_dismissed = false
	_tutorial_intro_step = 0
	_tutorial_surge_cell_granted = false
	HUMAN_IDX = 0
	AI_IDX = 1
	human_hero_id = &"sera"
	ai_hero_id = &"sera"
	human_goes_first = true
	human_deck_card_ids.clear()

	if splash_menu != null:
		splash_menu.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	hero_select_modal.visible = false
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	_hide_hover_preview()

	selected_guard_hand_uids.clear()
	selected_guard_chamber = false
	pending_channel_order_uids.clear()
	flush_chamber_checked = false
	_juice_initialized = false
	_stat_damage_dealt = 0
	_stat_damage_taken = 0
	_stat_full_blocks = 0
	_stat_turn_dmg_cur = 0
	_stat_biggest_turn_dmg = 0
	DuelAudio.set_ambient_tension(0.0)
	_known_hand_uids.clear()
	_turn_history.clear()
	_turn_history_turn = -1
	_turn_history_last_seq = -1
	_turn_history_view_idx = -1
	_committed_channel_uids.clear()
	_last_combat_commit_uid = -999
	_last_animated_combat_card_uid = -999
	_last_animated_event_seq = -1
	trauma = 0.0
	log_rich_lbl.clear()
	if turn_log_rich_lbl != null:
		turn_log_rich_lbl.clear()
	_turn_log_turn_number = -1

	engine.start_tutorial_match()
	log_toggle_btn.text = "Log (%d)" % engine.event_log.size()
	_refresh_tutorial_overlay()
	_restore_default_focus()


func exit_tutorial() -> void:
	is_tutorial_match = false
	tutorial_stage = 0
	_tutorial_surge_cell_granted = false
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	show_splash_menu()


func _find_hand_card_widget(card_def_id: StringName) -> CardWidget:
	if hand_box == null:
		return null
	for i: int in range(hand_box.get_child_count()):
		var sl := hand_box.get_child(i) as Control
		if sl == null or sl.get_child_count() == 0:
			continue
		var cw := sl.get_child(0) as CardWidget
		if cw != null and cw.card != null and cw.card.def.id == card_def_id:
			return cw
	return null


func _is_tutorial_action_allowed(action_kind: String, card_uid: int = -1) -> bool:
	if not is_tutorial_match or tutorial_stage >= 10 or _tutorial_expected_action.is_empty():
		return true
	if action_kind != _tutorial_expected_action:
		if tutorial_overlay != null:
			tutorial_overlay.nudge()
		return false
	if _tutorial_expected_uid != -1 and card_uid != _tutorial_expected_uid:
		if tutorial_overlay != null:
			tutorial_overlay.nudge()
		return false
	return true


func _refresh_tutorial_overlay() -> void:
	_tutorial_expected_action = ""
	_tutorial_expected_uid = -1
	if tutorial_overlay == null:
		return
	if not is_tutorial_match or engine.players.size() < 2 or engine.winner != -1:
		tutorial_overlay.hide_overlay()
		return
	if menu_modal.visible or settings_modal.visible or codex_modal.visible or scrap_modal.visible or log_modal.visible:
		tutorial_overlay.visible = false
		return

	# Pre-game One-by-One Spotlighted Tour (12 single-element beats with ← Back / Next →!)
	if not _tutorial_intro_dismissed:
		_tutorial_expected_action = "intro_continue"
		_tutorial_expected_uid = -1
		var sample_cw: CardWidget = _find_hand_card_widget(&"tut_hex_slam")
		if sample_cw == null:
			sample_cw = _get_first_hand_card_widget()
		var sidebar_ok: bool = (right_sidebar_col != null and right_sidebar_col.visible)
		match _tutorial_intro_step:
			0:
				tutorial_overlay.show_step(
					"TOUR · 1 / 12",
					"WELCOME TO OVERCLOCK",
					"Drop Rival Sera's HP to 0 (or run her out of cards) to win. You both share the same simple 10-card starter deck!",
					opp_hp_bar.get_parent() as Control if opp_hp_bar != null else top_status_lbl,
					true,
					"Next →",
					false
				)
			1:
				var cost_n: Control = sample_cw.find_child("CostPlate", true, false) as Control if sample_cw != null else null
				tutorial_overlay.show_step(
					"TOUR · 2 / 12",
					"CARD COST (TOP-LEFT)",
					"Top-Left shows the ● Charge Cost to play this card. When discounted by a bonus, it turns bright green!",
					cost_n if cost_n != null else sample_cw,
					true,
					"Next →",
					true
				)
			2:
				var pitch_n: Control = sample_cw.find_child("PitchPlate", true, false) as Control if sample_cw != null else null
				tutorial_overlay.show_step(
					"TOUR · 3 / 12",
					"CHANNEL VALUE (TOP-RIGHT)",
					"Top-Right shows how much ● Charge you gain if you Channel this card from hand instead of playing it.",
					pitch_n if pitch_n != null else sample_cw,
					true,
					"Next →",
					true
				)
			3:
				var pwr_n: Control = sample_cw.find_child("PowerPlate", true, false) as Control if sample_cw != null else null
				tutorial_overlay.show_step(
					"TOUR · 4 / 12",
					"ATTACK POWER (BOTTOM-LEFT)",
					"Bottom-Left shows ⚔ Attack Power — or TECH for non-attack utility cards.",
					pwr_n if pwr_n != null else sample_cw,
					true,
					"Next →",
					true
				)
			4:
				var grd_n: Control = sample_cw.find_child("GuardPlate", true, false) as Control if sample_cw != null else null
				tutorial_overlay.show_step(
					"TOUR · 5 / 12",
					"GUARD VALUE (BOTTOM-RIGHT)",
					"Bottom-Right shows 🛡 Guard — how much incoming damage this card blocks when defending.",
					grd_n if grd_n != null else sample_cw,
					true,
					"Next →",
					true
				)
			5:
				tutorial_overlay.show_step(
					"TOUR · 6 / 12",
					"HERO SIGNATURE",
					"Your Hero's reusable Signature attack — fire it once per turn using ● Charge (no card from hand needed).",
					sig_btn,
					true,
					"Next →",
					true
				)
			6:
				tutorial_overlay.show_step(
					"TOUR · 7 / 12",
					"ACTIONS (⚡)",
					"You get 1 ⚡ Action per turn. Playing a card spends it, unless the card has ⚡ Chain!",
					_hud_act_pill if _hud_act_pill != null else charge_box,
					true,
					"Next →",
					true
				)
			7:
				var chg_n: Control = charge_box.find_child("ChargePanel", true, false) as Control if charge_box != null else null
				tutorial_overlay.show_step(
					"TOUR · 8 / 12",
					"CHARGE POOL (●)",
					"Your current ● Charge for this turn. Unspent Charge clears when your turn ends.",
					chg_n if chg_n != null else charge_box,
					true,
					"Next →",
					true
				)
			8:
				tutorial_overlay.show_step(
					"TOUR · 9 / 12",
					"YOUR CHAMBER",
					"Stash 1 card face-down here at end of turn to Play or Guard later. If full, you can Flush the old card to the bottom of your deck to swap it out.",
					chamber_holder,
					true,
					"Next →",
					true
				)
			9:
				var r_stack: Control = right_sidebar_col.find_child("RivalStackPanel", true, false) as Control if sidebar_ok else sidebar_toggle_btn
				tutorial_overlay.show_step(
					"TOUR · 10 / 12",
					"RIVAL STACK",
					"Tracks cards Rival Sera Channeled — so you can read what's cycling back into her deck.",
					r_stack,
					true,
					"Next →",
					true
				)
			10:
				var t_log: Control = right_sidebar_col.find_child("TurnLogPanel", true, false) as Control if sidebar_ok else sidebar_toggle_btn
				tutorial_overlay.show_step(
					"TOUR · 11 / 12",
					"TURN LOG",
					"Lists every play this turn. Hover any card name in the log to inspect it!",
					t_log,
					true,
					"Next →",
					true
				)
			_:
				var y_cyc: Control = right_sidebar_col.find_child("YourCyclePanel", true, false) as Control if sidebar_ok else sidebar_toggle_btn
				tutorial_overlay.show_step(
					"TOUR · 12 / 12",
					"YOUR CYCLE & DRAW TO 4",
					"Shows the exact order your Channeled cards return in Cycle 2. At end of turn, you always draw back up to 4 cards!",
					y_cyc,
					true,
					"Start Trial Match →",
					true
				)
		return

	var human: PlayerState = engine.players[HUMAN_IDX]

	# Step 6: Defending against Rival Sera's 5-Power attack with Multi-Card Guard!
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX and tutorial_stage < 10:
		tutorial_stage = maxi(tutorial_stage, 5)
		var atk_pwr: int = int(engine.combat_ctx.get("attack_power", 5))
		var sel_guard: int = _compute_selected_guard_total(human)
		if selected_guard_hand_uids.is_empty() and not selected_guard_chamber:
			var g_cw: CardWidget = _find_hand_card_widget(&"tut_iron_shielding")
			if g_cw == null:
				g_cw = _get_first_hand_card_widget()
			var g_name: String = g_cw.card.def.display_name if g_cw != null and g_cw.card != null else "a card"
			var g_val: int = g_cw.card.def.guard if g_cw != null and g_cw.card != null else 3
			_tutorial_expected_action = "guard_toggle"
			_tutorial_expected_uid = g_cw.card.uid if g_cw != null and g_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 6 / 10",
				"DEFEND WITH GUARD",
				"Rival Sera is attacking for %d Power! Most cards have a blue Guard value in the bottom-right. Click %s (%d Guard) to block part of the hit." % [atk_pwr, g_name, g_val],
				g_cw,
				true
			)
		elif sel_guard < atk_pwr and human.hand.size() > selected_guard_hand_uids.size():
			# Prompt a second card to teach Multi-Card Guard!
			var g2_cw: CardWidget = _find_hand_card_widget(&"tut_foundry_strike")
			if g2_cw == null or selected_guard_hand_uids.has(g2_cw.card.uid):
				g2_cw = null
				for i: int in range(hand_box.get_child_count()):
					var sl := hand_box.get_child(i) as Control
					if sl != null and sl.get_child_count() > 0:
						var cand := sl.get_child(0) as CardWidget
						if cand != null and cand.card != null and not selected_guard_hand_uids.has(cand.card.uid) and cand.card.def.id != &"tut_surge_bolt":
							g2_cw = cand
							break
			var g2_name: String = g2_cw.card.def.display_name if g2_cw != null and g2_cw.card != null else "another card"
			var g2_val: int = g2_cw.card.def.guard if g2_cw != null and g2_cw.card != null else 2
			_tutorial_expected_action = "guard_toggle"
			_tutorial_expected_uid = g2_cw.card.uid if g2_cw != null and g2_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 6 / 10",
				"MULTI-CARD GUARD",
				"You can block with more than 1 card! Click %s (%d Guard) too — together they reach %d Guard and block all %d damage." % [g2_name, g2_val, sel_guard + g2_val, atk_pwr],
				g2_cw,
				true
			)
		else:
			var confirm_b := arena_action_row.find_child("ConfirmGuardBtn", true, false) as Control
			_tutorial_expected_action = "confirm_guard"
			_tutorial_expected_uid = -1
			tutorial_overlay.show_step(
				"STEP 6 / 10",
				"CONFIRM YOUR GUARD",
				"Full block! Cards used to Guard go to your Scrap pile (not your deck), protecting your HP. Click Guard to commit your defense.",
				confirm_b,
				true
			)
		return

	# Rival's turn (non-guard): let player watch Rival Sera clearly
	if engine.active_player != HUMAN_IDX:
		tutorial_overlay.show_free_play("TUTORIAL · Rival Sera's turn — watch her move...")
		return

	# Step 9c: End-of-Turn Channel Stack Ordering (spotlight whole Arena so cards are draggable, popup sits below button!)
	if engine.phase == DuelTypes.TurnPhase.END_CHANNEL_STACK and tutorial_stage < 9:
		tutorial_stage = 8
		var stack_target: Control = arena_panel_ref if arena_panel_ref != null else _channel_stack_row
		_tutorial_expected_action = "channel_order"
		_tutorial_expected_uid = -1
		tutorial_overlay.show_step(
			"STEP 9 / 10",
			"ORDER YOUR CHANNEL STACK",
			"When you Channel 2+ cards in a turn, drag them left/right here to choose which card you'll draw FIRST in Cycle 2 (#1 is drawn first, tracked under YOUR CYCLE). Drag to reorder if you like, then click Confirm Channel Stack!",
			stack_target,
			true,
			"",
			false,
			true
		)
		return

	# Step 10: Chamber Flush Explanation (right after confirming Channel Stack on Turn 3!)
	if engine.phase == DuelTypes.TurnPhase.END_CHAMBER and tutorial_stage == 9:
		var done_b := arena_action_row.find_child("ChamberDoneBtn", true, false) as Control
		_tutorial_expected_action = "chamber_done"
		_tutorial_expected_uid = -1
		tutorial_overlay.show_step(
			"STEP 10 / 10",
			"FLUSHING YOUR CHAMBER",
			"Since your Chamber already holds Ambush Blow, you can click Flush to send it to the bottom of your deck so you can Chamber a new card instead (note: Flushing does NOT trigger Overclock). For this tutorial, we won't flush it — click Done to keep Ambush Blow!",
			done_b if done_b != null else arena_action_row,
			true,
			"",
			false,
			true
		)
		return

	# Step 5: End-of-Turn Chamber Step
	if engine.phase == DuelTypes.TurnPhase.END_CHAMBER and tutorial_stage < 5:
		tutorial_stage = 4
		var ch_cw: CardWidget = _find_hand_card_widget(&"tut_ambush_blow")
		if ch_cw == null:
			ch_cw = _get_first_hand_card_widget()
		_tutorial_expected_action = "chamber"
		_tutorial_expected_uid = ch_cw.card.uid if ch_cw != null and ch_cw.card != null else -1
		tutorial_overlay.show_step(
			"STEP 5 / 10",
			"STASH A CARD IN CHAMBER",
			"At end of turn, you may place 1 card face-down in your Chamber (if it's full, you can Flush the old card to the bottom of your deck to swap in a new one). Click Ambush Blow to Chamber it — its Chambered bonus gives +2 Power!",
			ch_cw,
			true
		)
		return

	# Free-play phase once all 10 core mechanics have been taught
	if tutorial_stage >= 10:
		tutorial_overlay.show_free_play("TUTORIAL · You've got it! Defeat Rival Sera to finish.")
		return

	# Turn 1 Main Phase guided beats (Step 1: Technique/+1 Action -> Step 2: Channel -> Step 3: Attack -> Step 4: End Turn)
	if engine.turn_number == 1 and engine.phase == DuelTypes.TurnPhase.MAIN:
		if human.techniques_played_this_turn == 0 and _find_hand_card_widget(&"tut_power_spark") != null:
			tutorial_stage = 0
			var cap_cw: CardWidget = _find_hand_card_widget(&"tut_power_spark")
			_tutorial_expected_action = "play"
			_tutorial_expected_uid = cap_cw.card.uid if cap_cw != null and cap_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 1 / 10",
				"ACTIONS & +1 ACTION",
				"You get 1 Action per turn. Playing a card normally spends it, but cards marked ⚡ Chain refund your Action so you can keep playing! Click Power Spark (0 Cost) to buff your next Attack (+1 Power).",
				cap_cw,
				true
			)
			return

		if human.total_charge() == 0 and human.attacks_played_this_turn == 0:
			tutorial_stage = 1
			var v_cw: CardWidget = _find_hand_card_widget(&"tut_surge_bolt")
			var ch_btn: Control = v_cw.find_child("ChannelBtn", true, false) as Control if v_cw != null else null
			_tutorial_expected_action = "channel"
			_tutorial_expected_uid = v_cw.card.uid if v_cw != null and v_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 2 / 10",
				"CHANNEL FOR CHARGE",
				"To pay for cards that cost Charge, you can Channel any card in hand. Click Chan +3 on Surge Bolt — Channeled cards cycle to the bottom of your deck, and Overclock cards come back permanently stronger in Cycle 2!",
				ch_btn if ch_btn != null else v_cw,
				true
			)
			return

		if human.attacks_played_this_turn == 0 and _find_hand_card_widget(&"tut_hex_slam") != null:
			tutorial_stage = 2
			var slam_cw: CardWidget = _find_hand_card_widget(&"tut_hex_slam")
			_tutorial_expected_action = "play"
			_tutorial_expected_uid = slam_cw.card.uid if slam_cw != null and slam_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 3 / 10",
				"ATTACK & STYLE SYNC",
				"Cards belong to a Syndicate Style (like Sera's Hex or Brawl). Sync [Hex] activates whenever you Channeled a Hex card this turn — cutting Hex Slam's cost from 3 to 2! Click Hex Slam to strike for 8 Power.",
				slam_cw,
				true
			)
			return

		tutorial_stage = 3
		_tutorial_expected_action = "end_turn"
		_tutorial_expected_uid = -1
		tutorial_overlay.show_step(
			"STEP 4 / 10",
			"END YOUR TURN & CYCLE",
			"You're out of Actions! Click End Turn — Channeled cards stack to the bottom of your deck (tracked under YOUR CYCLE on the right) and you draw back up to 4 cards.",
			end_turn_btn,
			true
		)
		return

	# Turn 3 (Player's 2nd turn): Teach Going-2nd Surge Cell, Hero Signature, Channel Stack Ordering, and Chamber Flushing!
	if engine.turn_number >= 3 and engine.phase == DuelTypes.TurnPhase.MAIN:
		if not _tutorial_surge_cell_granted:
			_tutorial_surge_cell_granted = true
			engine.grant_tutorial_surge_cell(HUMAN_IDX)
			return

		var sc_cw: CardWidget = _find_hand_card_widget(&"surge_cell")
		if sc_cw != null and tutorial_stage < 7:
			tutorial_stage = 6
			var sc_btn: Control = sc_cw.find_child("ChannelBtn", true, false) as Control
			_tutorial_expected_action = "channel"
			_tutorial_expected_uid = sc_cw.card.uid if sc_cw != null and sc_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 7 / 10",
				"BONUS LESSON: SURGE CELL",
				"We added a practice Surge Cell to your hand! In regular matches, only the player going 2nd starts with one — it's an Ephemeral card (vanishes after use, cannot be Chambered) worth 4 Guard or +1 Charge. Click Chan +1 on Surge Cell to try it!",
				sc_btn if sc_btn != null else sc_cw,
				true
			)
			return

		if human.signature_used_this_turn:
			tutorial_stage = 8
			var non_eph_chan: int = 0
			for cc: CardInstance in human.channel_zone:
				if not cc.def.is_ephemeral:
					non_eph_chan += 1
			if non_eph_chan < 2 and not human.hand.is_empty():
				var st_cw: CardWidget = _get_first_hand_card_widget()
				var st_btn: Control = st_cw.find_child("ChannelBtn", true, false) as Control if st_cw != null else null
				var st_name: String = st_cw.card.def.display_name if st_cw != null and st_cw.card != null else "a card"
				var st_chg: int = st_cw.card.def.charge if st_cw != null and st_cw.card != null else 1
				_tutorial_expected_action = "channel"
				_tutorial_expected_uid = st_cw.card.uid if st_cw != null and st_cw.card != null else -1
				tutorial_overlay.show_step(
					"STEP 9 / 10",
					"CHANNEL STACK SETUP",
					"Even after attacking, you can Channel cards to stack them on the bottom of your deck and draw fresh cards! Click Chan +%d on %s so you have 2 Channeled cards to order." % [st_chg, st_name],
					st_btn if st_btn != null else st_cw,
					true
				)
			else:
				_tutorial_expected_action = "end_turn"
				_tutorial_expected_uid = -1
				tutorial_overlay.show_step(
					"STEP 9 / 10",
					"END TURN TO STACK",
					"You Channeled 2 cards this turn! Click End Turn to choose their exact draw order on the bottom of your deck.",
					end_turn_btn,
					true
				)
			return
		tutorial_stage = 7
		if human.total_charge() < human.hero.signature_cost:
			var r_cw: CardWidget = _find_hand_card_widget(&"tut_surge_bolt")
			if r_cw == null:
				# Pick highest-Charge card currently in hand so the prompt always matches reality!
				var best_chg: int = -1
				for i: int in range(hand_box.get_child_count()):
					var sl := hand_box.get_child(i) as Control
					if sl != null and sl.get_child_count() > 0:
						var cand := sl.get_child(0) as CardWidget
						if cand != null and cand.card != null and cand.card.def.charge > best_chg:
							best_chg = cand.card.def.charge
							r_cw = cand
			var r_btn: Control = r_cw.find_child("ChannelBtn", true, false) as Control if r_cw != null else null
			var r_name: String = r_cw.card.def.display_name if r_cw != null and r_cw.card != null else "a card"
			var r_chg: int = r_cw.card.def.charge if r_cw != null and r_cw.card != null else 1
			_tutorial_expected_action = "channel"
			_tutorial_expected_uid = r_cw.card.uid if r_cw != null and r_cw.card != null else -1
			tutorial_overlay.show_step(
				"STEP 8 / 10",
				"POWER YOUR SIGNATURE",
				"Every Hero has a Signature — a special attack you can use once per turn without spending a card from hand. Click Chan +%d on %s to get Charge for Sera's Piston Jab!" % [r_chg, r_name],
				r_btn if r_btn != null else r_cw,
				true
			)
		else:
			_tutorial_expected_action = "signature"
			_tutorial_expected_uid = -1
			tutorial_overlay.show_step(
				"STEP 8 / 10",
				"UNLEASH YOUR SIGNATURE",
				"Click Signature to fire Piston Jab (3 Power) directly from your Hero!",
				sig_btn,
				true
			)
		return

	tutorial_overlay.show_free_play("TUTORIAL · Defeat Rival Sera to finish!")


# ---------------------------------------------------------------------------
# UI CONSTRUCTION (100% Container-Driven for Multi-Resolution Layout)
# ---------------------------------------------------------------------------

func _build_layout() -> void:
	var bg := ColorRect.new()
	bg.color = DuelTheme.BG_DARK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	outer_margin = MarginContainer.new()
	outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 14)
	outer_margin.add_theme_constant_override("margin_right", 14)
	outer_margin.add_theme_constant_override("margin_top", 12)
	outer_margin.add_theme_constant_override("margin_bottom", 12)
	add_child(outer_margin)

	var main_split := HBoxContainer.new()
	main_split.add_theme_constant_override("separation", 12)
	outer_margin.add_child(main_split)

	# LEFT ~75%: Duel Board
	var board_col := VBoxContainer.new()
	board_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_col.size_flags_stretch_ratio = 3.1
	board_col.add_theme_constant_override("separation", 10)
	main_split.add_child(board_col)

	_build_top_opponent_bar(board_col)
	_build_center_arena(board_col)
	_build_bottom_player_area(board_col)

	# RIGHT: Compact Fixed-Width Sidebar (Rival Stack + Turn Log + Your Cycle) so 4-card Hand + Chamber fit on MacBook screens!
	var side_col := VBoxContainer.new()
	right_sidebar_col = side_col
	side_col.size_flags_horizontal = Control.SIZE_FILL
	side_col.custom_minimum_size = Vector2(244, 0)
	side_col.add_theme_constant_override("separation", 10)
	main_split.add_child(side_col)

	_build_right_sidebar(side_col)
	call_deferred("_sync_responsive_sidebar")

	# OVERLAY MODALS & FLOATING FX LAYER
	fx_layer = Control.new()
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.z_index = 85
	add_child(fx_layer)

	_build_hero_select_modal()
	_build_navigation_screens()
	_build_scrap_modal()
	_build_codex_modal()
	_build_log_modal()
	_build_menu_modal()
	_build_settings_modal()
	tutorial_overlay = TutorialOverlay.new()
	tutorial_overlay.exit_tutorial_requested.connect(exit_tutorial)
	tutorial_overlay.intro_continue_requested.connect(func() -> void:
		_tutorial_intro_step += 1
		if _tutorial_intro_step >= 12:
			_tutorial_intro_dismissed = true
		DuelAudio.play(&"ui_click", 0.0, 0.04)
		_refresh_tutorial_overlay()
	)
	tutorial_overlay.intro_back_requested.connect(func() -> void:
		_tutorial_intro_step = maxi(0, _tutorial_intro_step - 1)
		DuelAudio.play(&"ui_click", 0.0, 0.04)
		_refresh_tutorial_overlay()
	)
	add_child(tutorial_overlay)
	_build_hover_preview_layer()


func _build_navigation_screens() -> void:
	splash_menu = SplashMenu.new()
	splash_menu.visible = false
	splash_menu.battle_requested.connect(func() -> void: show_battle_setup())
	splash_menu.heroes_requested.connect(func() -> void: show_heroes_screen())
	splash_menu.tutorial_requested.connect(start_tutorial_match)
	splash_menu.deckbuilder_requested.connect(func() -> void: show_deckbuilder())
	splash_menu.gallery_requested.connect(func() -> void: _open_codex_modal(-1))
	splash_menu.settings_requested.connect(_open_settings_modal)
	splash_menu.quit_requested.connect(func() -> void: get_tree().quit())
	add_child(splash_menu)

	heroes_screen = HeroesScreen.new()
	heroes_screen.visible = false
	heroes_screen.back_to_menu_requested.connect(show_splash_menu)
	heroes_screen.battle_with_hero_requested.connect(func(hid: StringName) -> void:
		show_battle_setup("starter_%s" % String(hid))
	)
	heroes_screen.deckbuilder_for_hero_requested.connect(func(hid: StringName) -> void:
		show_deckbuilder("starter_%s" % String(hid))
	)
	add_child(heroes_screen)

	deckbuilder_screen = DeckbuilderScreen.new()
	deckbuilder_screen.visible = false
	deckbuilder_screen.back_to_menu_requested.connect(show_splash_menu)
	deckbuilder_screen.battle_with_deck_requested.connect(func(deck_id: String) -> void: show_battle_setup(deck_id))
	add_child(deckbuilder_screen)

	battle_setup_screen = BattleSetupScreen.new()
	battle_setup_screen.visible = false
	battle_setup_screen.back_to_menu_requested.connect(show_splash_menu)
	battle_setup_screen.open_deckbuilder_requested.connect(func(deck_id: String) -> void: show_deckbuilder(deck_id))
	battle_setup_screen.start_duel_requested.connect(
		func(hid: StringName, go_first: bool, rival_id: StringName, deck_ids: Array[StringName]) -> void:
			is_gauntlet_run = false
			gauntlet_rivals.clear()
			gauntlet_stage = 0
			start_selected_match(hid, go_first, rival_id, deck_ids)
	)
	battle_setup_screen.start_gauntlet_requested.connect(start_gauntlet_run)
	battle_setup_screen.create_online_room_requested.connect(_on_create_online_room_requested)
	battle_setup_screen.join_online_room_requested.connect(_on_join_online_room_requested)
	battle_setup_screen.cancel_online_room_requested.connect(_on_cancel_online_room_requested)
	add_child(battle_setup_screen)


func _make_hp_and_shield_cluster() -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(168, 22)
	bar.min_value = 0.0
	bar.max_value = float(DuelTypes.STARTING_HP)
	bar.value = float(DuelTypes.STARTING_HP)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", DuelTheme.make_box(Color("#0c111d"), Color("#26334d"), 1, 6, 0))
	bar.add_theme_stylebox_override("fill", DuelTheme.make_box(Color("#10b981"), Color("#34d399"), 1, 6, 0))
	row.add_child(bar)

	var disp_f: Font = DuelTheme.get_display_font()
	var val_lbl := Label.new()
	val_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.text = "%d / %d" % [DuelTypes.STARTING_HP, DuelTypes.STARTING_HP]
	if disp_f != null:
		val_lbl.add_theme_font_override("font", disp_f)
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	val_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	val_lbl.add_theme_constant_override("shadow_offset_x", 1)
	val_lbl.add_theme_constant_override("shadow_offset_y", 1)
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(val_lbl)

	var sh_badge := PanelContainer.new()
	sh_badge.visible = false
	sh_badge.custom_minimum_size = Vector2(0.0, 22.0)
	sh_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh_badge.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#0c2a3e"), Color("#38bdf8"), 2, 6, 8, 1))
	var sh_h := HBoxContainer.new()
	sh_h.alignment = BoxContainer.ALIGNMENT_CENTER
	sh_h.add_theme_constant_override("separation", 4)
	sh_badge.add_child(sh_h)
	sh_h.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, Color("#7dd3fc"), 13.0))
	var sh_lbl := Label.new()
	sh_lbl.text = "0"
	sh_lbl.add_theme_font_size_override("font_size", 13)
	sh_lbl.add_theme_color_override("font_color", Color("#e0f2fe"))
	sh_h.add_child(sh_lbl)
	row.add_child(sh_badge)

	return {"row": row, "bar": bar, "val_lbl": val_lbl, "sh_badge": sh_badge, "sh_lbl": sh_lbl}


func _make_beveled_btn_box(
	bg: Color,
	border: Color,
	bottom_lip: int = 4,
	radius: int = 10,
	pad_x: int = 14,
	pad_y: int = 5,
	glow_col: Color = Color(0, 0, 0, 0),
	glow_sz: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = bottom_lip
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	if glow_sz > 0 and glow_col.a > 0.01:
		sb.shadow_color = glow_col
		sb.shadow_size = glow_sz
	return sb


func _style_hud_button(btn: Button, min_w: float = 0.0, low_noise: bool = false) -> void:
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(min_w, HUD_CTRL_H)
	btn.add_theme_font_size_override("font_size", 14)
	if low_noise:
		DuelTheme.style_action_button(btn, &"neutral", false, 8, 12, 4)


func _make_hud_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1.0, 26.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.color = Color("#26334d")
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


func _make_hud_chip(text: String, border_col: Color = Color("#26334d"), txt_col: Color = DuelTheme.TEXT_MUTED, tip: String = "", tip_title: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0.0, HUD_CTRL_H)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#121827"), border_col, 1, 7, 12, 4))
	if not tip.is_empty():
		_wire_hud_tooltip(p, tip_title if not tip_title.is_empty() else text, tip, txt_col)
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", txt_col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


func _update_hp_and_shield_cluster(
	bar: ProgressBar,
	val_lbl: Label,
	sh_badge: PanelContainer,
	sh_lbl: Label,
	hp: int,
	max_hp: int,
	shield: int
) -> void:
	bar.max_value = float(maxi(1, max_hp))
	var target_v: float = float(clampi(hp, 0, max_hp))
	if is_inside_tree() and not fast_ai and not is_equal_approx(bar.value, target_v):
		var tw: Tween = bar.create_tween()
		tw.tween_property(bar, "value", target_v, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		bar.value = target_v
	val_lbl.text = "%d / %d" % [hp, max_hp]

	var ratio: float = float(hp) / float(maxi(1, max_hp))
	var fill_bg: Color = Color("#10b981")
	var fill_bd: Color = Color("#34d399")
	if hp <= 6 or ratio <= 0.30:
		fill_bg = Color("#dc2626")
		fill_bd = Color("#f87171")
	elif ratio <= 0.55:
		fill_bg = Color("#d97706")
		fill_bd = Color("#fbbf24")
	var track_bd: Color = Color("#38bdf8") if shield > 0 else Color("#26334d")
	bar.add_theme_stylebox_override("background", DuelTheme.make_box(Color("#0c111d"), track_bd, 2 if shield > 0 else 1, 6, 0))
	bar.add_theme_stylebox_override("fill", DuelTheme.make_box(fill_bg, fill_bd, 1, 6, 0))

	sh_badge.visible = (shield > 0)
	if shield > 0:
		sh_lbl.text = str(shield)


func _build_top_opponent_bar(parent: VBoxContainer) -> void:
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 10, 10))
	parent.add_child(top_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top_panel.add_child(row)

	var opp_port: Dictionary = _make_framed_portrait(Vector2(50, 50), DuelTheme.BORDER_SUBTLE, true)
	opp_portrait_box = opp_port["box"] as PanelContainer
	opp_portrait_tex = opp_port["tex"] as TextureRect
	opp_portrait_mat = opp_port["mat"] as ShaderMaterial
	opp_portrait_box.mouse_filter = Control.MOUSE_FILTER_STOP
	opp_portrait_box.mouse_default_cursor_shape = Control.CURSOR_HELP
	opp_portrait_box.mouse_entered.connect(func() -> void: _show_signature_hover_preview(AI_IDX, opp_portrait_box))
	opp_portrait_box.mouse_exited.connect(_hide_signature_hover_preview)
	row.add_child(opp_portrait_box)

	var opp_id_col := VBoxContainer.new()
	opp_id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	opp_id_col.add_theme_constant_override("separation", 3)
	row.add_child(opp_id_col)

	var opp_name_row := HBoxContainer.new()
	opp_name_row.add_theme_constant_override("separation", 6)
	opp_id_col.add_child(opp_name_row)

	top_status_lbl = Label.new()
	top_status_lbl.text = "Rival"
	var top_disp_f: Font = DuelTheme.get_display_font()
	if top_disp_f != null:
		top_status_lbl.add_theme_font_override("font", top_disp_f)
	top_status_lbl.add_theme_font_size_override("font_size", 17)
	top_status_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	top_status_lbl.mouse_default_cursor_shape = Control.CURSOR_HELP
	top_status_lbl.mouse_entered.connect(func() -> void: _show_signature_hover_preview(AI_IDX, top_status_lbl))
	top_status_lbl.mouse_exited.connect(_hide_signature_hover_preview)
	opp_name_row.add_child(top_status_lbl)

	opp_deck_lbl = Label.new()
	opp_deck_lbl.text = "·  Deck 20"
	opp_deck_lbl.add_theme_font_size_override("font_size", 14)
	opp_deck_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	_wire_hud_tooltip(opp_deck_lbl, "Rival Deck", "Cards remaining in your rival's deck. Drawing from an empty deck deals fatigue damage.", DuelTheme.TEXT_PRIMARY)
	opp_name_row.add_child(opp_deck_lbl)

	opp_status_pill = PanelContainer.new()
	opp_status_pill.visible = false
	_wire_hud_tooltip(opp_status_pill, "Revenge", "Active because your rival lost HP on your last turn. Unlocks Revenge bonuses on Brawl cards.", Color("#f43f5e"))
	opp_status_pill.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#3b1220"), Color("#f43f5e"), 1, 5, 3))
	opp_status_lbl = Label.new()
	opp_status_lbl.add_theme_font_size_override("font_size", 13)
	opp_status_lbl.add_theme_color_override("font_color", Color("#fecdd3"))
	opp_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opp_status_pill.add_child(opp_status_lbl)
	opp_name_row.add_child(opp_status_pill)

	var opp_hp_ui: Dictionary = _make_hp_and_shield_cluster()
	opp_hp_bar = opp_hp_ui["bar"] as ProgressBar
	opp_hp_val_lbl = opp_hp_ui["val_lbl"] as Label
	opp_shield_badge = opp_hp_ui["sh_badge"] as PanelContainer
	opp_shield_lbl = opp_hp_ui["sh_lbl"] as Label
	opp_id_col.add_child(opp_hp_ui["row"] as Control)

	row.add_child(_make_hud_divider())

	opp_pills_box = HBoxContainer.new()
	opp_pills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opp_pills_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opp_pills_box.add_theme_constant_override("separation", 8)
	row.add_child(opp_pills_box)

	row.add_child(_make_hud_divider())

	opp_scrap_btn = Button.new()
	opp_scrap_btn.text = "Scrap (0)"
	_style_hud_button(opp_scrap_btn, 0.0, true)
	opp_scrap_btn.pressed.connect(func() -> void: _open_scrap_modal(AI_IDX))
	row.add_child(opp_scrap_btn)

	log_toggle_btn = Button.new()
	log_toggle_btn.text = "Log (0)"
	_style_hud_button(log_toggle_btn, 0.0, true)
	log_toggle_btn.pressed.connect(_toggle_log_modal)
	row.add_child(log_toggle_btn)

	codex_btn = Button.new()
	codex_btn.text = "Gallery"
	_style_hud_button(codex_btn, 0.0, true)
	codex_btn.pressed.connect(func() -> void: _open_codex_modal(-1))
	row.add_child(codex_btn)

	sidebar_toggle_btn = Button.new()
	sidebar_toggle_btn.text = "Panel ▸"
	_style_hud_button(sidebar_toggle_btn, 0.0, true)
	_wire_hud_tooltip(sidebar_toggle_btn, "Info Sidebar", "Toggle the Rival Stack, Turn Log, and Your Cycle side panel.", DuelTheme.ACCENT_GOLD)
	sidebar_toggle_btn.pressed.connect(_toggle_right_sidebar)
	row.add_child(sidebar_toggle_btn)

	menu_btn = Button.new()
	menu_btn.text = "Menu"
	_style_hud_button(menu_btn, 0.0, true)
	menu_btn.pressed.connect(_toggle_menu_modal)
	row.add_child(menu_btn)


func _build_center_arena(parent: VBoxContainer) -> void:
	var arena_panel := PanelContainer.new()
	arena_panel_ref = arena_panel
	arena_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arena_panel.clip_contents = true
	arena_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#101522"), DuelTheme.BORDER_SUBTLE, 2, 10, 0))
	parent.add_child(arena_panel)

	var backdrop_rect := ColorRect.new()
	backdrop_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backdrop_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_backdrop_mat = ShaderMaterial.new()
	arena_backdrop_mat.shader = ARENA_BACKDROP_SHADER
	backdrop_rect.material = arena_backdrop_mat
	arena_panel.add_child(backdrop_rect)

	# Atmospheric dual-Hero magitech ember particles drifting across the arena
	var ember_holder := Control.new()
	ember_holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ember_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_panel.add_child(ember_holder)

	_arena_embers_human = CPUParticles2D.new()
	_arena_embers_human.amount = 18
	_arena_embers_human.lifetime = 5.5
	_arena_embers_human.preprocess = 3.0
	_arena_embers_human.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_arena_embers_human.emission_rect_extents = Vector2(540.0, 180.0)
	_arena_embers_human.direction = Vector2(0.0, -1.0)
	_arena_embers_human.spread = 28.0
	_arena_embers_human.gravity = Vector2(0.0, -5.0)
	_arena_embers_human.initial_velocity_min = 8.0
	_arena_embers_human.initial_velocity_max = 20.0
	_arena_embers_human.scale_amount_min = 1.6
	_arena_embers_human.scale_amount_max = 3.6
	_arena_embers_human.color = Color(0.22, 0.74, 0.97, 0.22)
	ember_holder.add_child(_arena_embers_human)

	_arena_embers_rival = CPUParticles2D.new()
	_arena_embers_rival.amount = 14
	_arena_embers_rival.lifetime = 6.0
	_arena_embers_rival.preprocess = 3.0
	_arena_embers_rival.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_arena_embers_rival.emission_rect_extents = Vector2(540.0, 180.0)
	_arena_embers_rival.direction = Vector2(0.0, 1.0)
	_arena_embers_rival.spread = 32.0
	_arena_embers_rival.gravity = Vector2(0.0, 3.0)
	_arena_embers_rival.initial_velocity_min = 6.0
	_arena_embers_rival.initial_velocity_max = 16.0
	_arena_embers_rival.scale_amount_min = 1.5
	_arena_embers_rival.scale_amount_max = 3.2
	_arena_embers_rival.color = Color(0.94, 0.27, 0.27, 0.20)
	ember_holder.add_child(_arena_embers_rival)

	var arena_pad := MarginContainer.new()
	arena_pad.add_theme_constant_override("margin_left", 14)
	arena_pad.add_theme_constant_override("margin_right", 14)
	arena_pad.add_theme_constant_override("margin_top", 26)
	arena_pad.add_theme_constant_override("margin_bottom", 8)
	arena_panel.add_child(arena_pad)

	var center_vbox := VBoxContainer.new()
	center_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 6)
	arena_pad.add_child(center_vbox)

	# Top edge of arena: Rival's face-down fanned hand + chamber indicator (floating so it adds 0px min-height)
	var rival_hand_margin := MarginContainer.new()
	rival_hand_margin.add_theme_constant_override("margin_top", 0)
	rival_hand_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_panel.add_child(rival_hand_margin)

	rival_hand_box = HBoxContainer.new()
	rival_hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	rival_hand_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rival_hand_box.add_theme_constant_override("separation", -6)
	rival_hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rival_hand_margin.add_child(rival_hand_box)

	# Visual Turn History Carousel Wings (left & right of Arena center, 0px min-height impact)
	var carousel_margin := MarginContainer.new()
	carousel_margin.add_theme_constant_override("margin_left", 14)
	carousel_margin.add_theme_constant_override("margin_right", 14)
	carousel_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carousel_margin.z_index = 18
	arena_panel.add_child(carousel_margin)

	var carousel_split := HBoxContainer.new()
	carousel_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carousel_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carousel_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carousel_margin.add_child(carousel_split)

	turn_carousel_left_box = HBoxContainer.new()
	turn_carousel_left_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn_carousel_left_box.add_theme_constant_override("separation", 8)
	turn_carousel_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carousel_split.add_child(turn_carousel_left_box)

	var carousel_spacer := Control.new()
	carousel_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carousel_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carousel_split.add_child(carousel_spacer)

	turn_carousel_right_box = HBoxContainer.new()
	turn_carousel_right_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	turn_carousel_right_box.add_theme_constant_override("separation", 8)
	turn_carousel_right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carousel_split.add_child(turn_carousel_right_box)

	phase_banner_lbl = Label.new()
	phase_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		phase_banner_lbl.add_theme_font_override("font", disp_f)
	phase_banner_lbl.add_theme_font_size_override("font_size", 20)
	phase_banner_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	center_vbox.add_child(phase_banner_lbl)

	arena_detail_box = VBoxContainer.new()
	arena_detail_box.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_detail_box.add_theme_constant_override("separation", 8)
	center_vbox.add_child(arena_detail_box)

	arena_action_row = HBoxContainer.new()
	arena_action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_action_row.add_theme_constant_override("separation", 12)
	center_vbox.add_child(arena_action_row)

	# Drag-to-Play / Drag-to-Channel glowing drop zone overlay inside Arena
	var drop_margin := MarginContainer.new()
	drop_margin.add_theme_constant_override("margin_left", 18)
	drop_margin.add_theme_constant_override("margin_right", 18)
	drop_margin.add_theme_constant_override("margin_top", 56)
	drop_margin.add_theme_constant_override("margin_bottom", 18)
	drop_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_margin.z_index = 25
	arena_panel.add_child(drop_margin)

	drag_drop_overlay = HBoxContainer.new()
	drag_drop_overlay.visible = false
	drag_drop_overlay.add_theme_constant_override("separation", 14)
	drag_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_margin.add_child(drag_drop_overlay)

	drag_play_zone = PanelContainer.new()
	drag_play_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drag_play_zone.size_flags_stretch_ratio = 2.2
	drag_play_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_play_zone.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.06, 0.22, 0.16, 0.72), DuelTheme.ACCENT_PLAYABLE, 2, 12, 10))
	drag_play_lbl = Label.new()
	drag_play_lbl.text = "⚔  DROP HERE TO PLAY"
	drag_play_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_play_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if disp_f != null:
		drag_play_lbl.add_theme_font_override("font", disp_f)
	drag_play_lbl.add_theme_font_size_override("font_size", 20)
	drag_play_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
	drag_play_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_play_zone.add_child(drag_play_lbl)
	drag_drop_overlay.add_child(drag_play_zone)

	drag_chan_zone = PanelContainer.new()
	drag_chan_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drag_chan_zone.size_flags_stretch_ratio = 1.0
	drag_chan_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_chan_zone.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.06, 0.20, 0.28, 0.72), Color("#22d3ee"), 2, 12, 10))
	drag_chan_lbl = Label.new()
	drag_chan_lbl.text = "● CHANNEL"
	drag_chan_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_chan_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if disp_f != null:
		drag_chan_lbl.add_theme_font_override("font", disp_f)
	drag_chan_lbl.add_theme_font_size_override("font_size", 18)
	drag_chan_lbl.add_theme_color_override("font_color", Color("#67e8f9"))
	drag_chan_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_chan_zone.add_child(drag_chan_lbl)
	drag_drop_overlay.add_child(drag_chan_zone)


func _build_bottom_player_area(parent: VBoxContainer) -> void:
	var bottom_panel := PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_BRASS, 2, 10, 10))
	parent.add_child(bottom_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	bottom_panel.add_child(vbox)

	var hud_row := HBoxContainer.new()
	hud_row.add_theme_constant_override("separation", 12)
	vbox.add_child(hud_row)

	var pl_port: Dictionary = _make_framed_portrait(Vector2(50, 50), DuelTheme.BORDER_BRASS, true)
	player_portrait_box = pl_port["box"] as PanelContainer
	player_portrait_tex = pl_port["tex"] as TextureRect
	player_portrait_mat = pl_port["mat"] as ShaderMaterial
	hud_row.add_child(player_portrait_box)

	var pl_id_col := VBoxContainer.new()
	pl_id_col.alignment = BoxContainer.ALIGNMENT_CENTER
	pl_id_col.add_theme_constant_override("separation", 3)
	hud_row.add_child(pl_id_col)

	var pl_name_row := HBoxContainer.new()
	pl_name_row.add_theme_constant_override("separation", 6)
	pl_id_col.add_child(pl_name_row)

	player_hero_lbl = Label.new()
	player_hero_lbl.text = "Sera"
	var pl_disp_f: Font = DuelTheme.get_display_font()
	if pl_disp_f != null:
		player_hero_lbl.add_theme_font_override("font", pl_disp_f)
	player_hero_lbl.add_theme_font_size_override("font_size", 17)
	pl_name_row.add_child(player_hero_lbl)

	player_deck_lbl = Label.new()
	player_deck_lbl.text = "Deck 20"
	player_deck_lbl.add_theme_font_size_override("font_size", 14)
	player_deck_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	_wire_hud_tooltip(player_deck_lbl, "Your Deck", "Cards remaining in your deck. Channeled cards cycle back to the bottom in the order you stack them.", DuelTheme.TEXT_PRIMARY)
	pl_name_row.add_child(player_deck_lbl)

	player_status_pill = PanelContainer.new()
	player_status_pill.visible = false
	_wire_hud_tooltip(player_status_pill, "Revenge", "Active because you lost HP on your rival's last turn. Unlocks Revenge bonuses on Brawl cards.", Color("#f43f5e"))
	player_status_pill.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#3b1220"), Color("#f43f5e"), 1, 5, 3))
	player_status_lbl = Label.new()
	player_status_lbl.add_theme_font_size_override("font_size", 13)
	player_status_lbl.add_theme_color_override("font_color", Color("#fecdd3"))
	player_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_status_pill.add_child(player_status_lbl)
	pl_name_row.add_child(player_status_pill)

	var pl_hp_ui: Dictionary = _make_hp_and_shield_cluster()
	player_hp_bar = pl_hp_ui["bar"] as ProgressBar
	player_hp_val_lbl = pl_hp_ui["val_lbl"] as Label
	player_shield_badge = pl_hp_ui["sh_badge"] as PanelContainer
	player_shield_lbl = pl_hp_ui["sh_lbl"] as Label
	pl_id_col.add_child(pl_hp_ui["row"] as Control)

	hud_row.add_child(_make_hud_divider())

	sig_btn = Button.new()
	sig_btn.text = "Signature"
	sig_btn.icon = DuelIcon.get_kind_texture(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 16)
	_style_hud_button(sig_btn)
	sig_btn.custom_minimum_size = Vector2(0.0, 40.0)
	var sig_disp_f: Font = DuelTheme.get_display_font()
	if sig_disp_f != null:
		sig_btn.add_theme_font_override("font", sig_disp_f)
	sig_btn.pressed.connect(_on_signature_pressed)
	sig_btn.mouse_entered.connect(_show_signature_hover_preview)
	sig_btn.mouse_exited.connect(_hide_signature_hover_preview)
	hud_row.add_child(sig_btn)

	charge_box = HBoxContainer.new()
	charge_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	charge_box.add_theme_constant_override("separation", 8)
	hud_row.add_child(charge_box)

	hud_row.add_child(_make_hud_divider())

	undo_channel_btn = Button.new()
	undo_channel_btn.text = "↺ Undo"
	_style_hud_button(undo_channel_btn, 0.0, true)
	undo_channel_btn.pressed.connect(_on_undo_channel_pressed)
	hud_row.add_child(undo_channel_btn)

	player_scrap_btn = Button.new()
	player_scrap_btn.text = "Scrap (0)"
	_style_hud_button(player_scrap_btn, 0.0, true)
	player_scrap_btn.pressed.connect(func() -> void: _open_scrap_modal(HUMAN_IDX))
	hud_row.add_child(player_scrap_btn)

	end_turn_btn = Button.new()
	end_turn_btn.text = "END TURN"
	_style_hud_button(end_turn_btn, 134.0)
	end_turn_btn.custom_minimum_size = Vector2(134.0, 40.0)
	var et_disp_f: Font = DuelTheme.get_display_font()
	if et_disp_f != null:
		end_turn_btn.add_theme_font_override("font", et_disp_f)
	end_turn_btn.add_theme_font_size_override("font_size", 15)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hud_row.add_child(end_turn_btn)

	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 8)
	vbox.add_child(cards_row)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.name = "HandScroll"
	hand_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size = Vector2(0, 372)
	cards_row.add_child(hand_scroll)

	# Compact headroom inside ScrollContainer (dragged cards use top_level=true so they never clip!)
	var hand_pad := MarginContainer.new()
	hand_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_pad.add_theme_constant_override("margin_top", 8)
	hand_pad.add_theme_constant_override("margin_bottom", 6)
	hand_pad.add_theme_constant_override("margin_left", 6)
	hand_pad.add_theme_constant_override("margin_right", 6)
	hand_scroll.add_child(hand_pad)

	hand_box = HBoxContainer.new()
	hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 8)
	hand_pad.add_child(hand_box)

	chamber_holder = VBoxContainer.new()
	chamber_holder.custom_minimum_size = Vector2(228, 378)
	chamber_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_child(chamber_holder)


func _build_right_sidebar(parent: VBoxContainer) -> void:
	# 1. TOP: Rival Public Channel Sections (Exact order inside each turn-section hidden!)
	var rival_panel := PanelContainer.new()
	rival_panel.name = "RivalStackPanel"
	rival_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rival_panel.size_flags_stretch_ratio = 1.05
	rival_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 8, 10))
	parent.add_child(rival_panel)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 5)
	rival_panel.add_child(r_vbox)

	var r_title := Label.new()
	r_title.text = "RIVAL STACK"
	r_title.add_theme_font_size_override("font_size", 15)
	r_title.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
	r_vbox.add_child(r_title)

	rival_cycle_header_lbl = Label.new()
	rival_cycle_header_lbl.text = "20 Deck · 0 Stacked"
	rival_cycle_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rival_cycle_header_lbl.add_theme_font_size_override("font_size", 14)
	r_vbox.add_child(rival_cycle_header_lbl)

	var r_scroll := ScrollContainer.new()
	r_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_vbox.add_child(r_scroll)

	rival_cycle_vbox = VBoxContainer.new()
	rival_cycle_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rival_cycle_vbox.add_theme_constant_override("separation", 6)
	r_scroll.add_child(rival_cycle_vbox)

	# 2. MIDDLE: Current Turn Combat Log (auto-resets each turn, hover card names to preview)
	var turn_log_panel := PanelContainer.new()
	turn_log_panel.name = "TurnLogPanel"
	turn_log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	turn_log_panel.size_flags_stretch_ratio = 0.85
	turn_log_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0e1422"), DuelTheme.BORDER_SUBTLE, 2, 8, 8))
	parent.add_child(turn_log_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 4)
	turn_log_panel.add_child(tl_vbox)

	turn_log_title_lbl = Label.new()
	turn_log_title_lbl.text = "TURN 1 LOG"
	turn_log_title_lbl.add_theme_font_size_override("font_size", 15)
	turn_log_title_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	tl_vbox.add_child(turn_log_title_lbl)

	turn_log_rich_lbl = RichTextLabel.new()
	turn_log_rich_lbl.bbcode_enabled = true
	turn_log_rich_lbl.scroll_following = true
	turn_log_rich_lbl.meta_underlined = true
	turn_log_rich_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	turn_log_rich_lbl.add_theme_font_size_override("normal_font_size", 15)
	turn_log_rich_lbl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	turn_log_rich_lbl.meta_hover_started.connect(_on_meta_hover_started)
	turn_log_rich_lbl.meta_hover_ended.connect(_on_meta_hover_ended)
	tl_vbox.add_child(turn_log_rich_lbl)

	# 3. BOTTOM: Personal Cycle Tracker Ribbon (Exact ordered stack!)
	var cycle_panel := PanelContainer.new()
	cycle_panel.name = "YourCyclePanel"
	cycle_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cycle_panel.size_flags_stretch_ratio = 1.05
	cycle_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_BRASS, 2, 8, 10))
	parent.add_child(cycle_panel)

	var cycle_vbox := VBoxContainer.new()
	cycle_vbox.add_theme_constant_override("separation", 5)
	cycle_panel.add_child(cycle_vbox)

	var cycle_title := Label.new()
	cycle_title.text = "YOUR CYCLE"
	cycle_title.add_theme_font_size_override("font_size", 15)
	cycle_title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	cycle_vbox.add_child(cycle_title)

	cycle_header_lbl = Label.new()
	cycle_header_lbl.text = "20 Deck · 0 Stacked"
	cycle_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cycle_header_lbl.add_theme_font_size_override("font_size", 14)
	cycle_vbox.add_child(cycle_header_lbl)

	var cycle_scroll := ScrollContainer.new()
	cycle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cycle_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cycle_vbox.add_child(cycle_scroll)

	cycle_list_vbox = VBoxContainer.new()
	cycle_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cycle_list_vbox.add_theme_constant_override("separation", 4)
	cycle_scroll.add_child(cycle_list_vbox)


func _build_hero_select_modal() -> void:
	hero_select_modal = PanelContainer.new()
	hero_select_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_select_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.95), DuelTheme.BORDER_BRASS, 2, 0, 20))
	add_child(hero_select_modal)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_select_modal.add_child(center)

	var card_box := PanelContainer.new()
	card_box.custom_minimum_size = Vector2(1060, 620)
	card_box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 12, 20))
	center.add_child(card_box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card_box.add_child(vbox)

	var hdr_row := HBoxContainer.new()
	vbox.add_child(hdr_row)

	var title := Label.new()
	title.text = "OVERCLOCK — CHOOSE YOUR DUELIST"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr_row.add_child(title)

	var browse_codex_btn := Button.new()
	browse_codex_btn.text = "Browse All %d Cards & Common Pool" % CardCatalog.get_all_deck_cards().size()
	browse_codex_btn.pressed.connect(func() -> void: _open_codex_modal(-1))
	hdr_row.add_child(browse_codex_btn)

	var rival_row := HBoxContainer.new()
	rival_row.add_theme_constant_override("separation", 8)
	vbox.add_child(rival_row)

	var r_lbl := Label.new()
	r_lbl.text = "Rival Opponent:"
	r_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	rival_row.add_child(r_lbl)

	rival_picker_btns.clear()
	var legacy_rival_opts: Array[Dictionary] = [{"id": &"random", "label": "Random Rival"}]
	for h_opt: HeroDef in CardCatalog.get_all_heroes():
		legacy_rival_opts.append({"id": h_opt.id, "label": "vs %s" % h_opt.display_name})
	for r_opt: Dictionary in legacy_rival_opts:
		var rid: StringName = r_opt["id"] as StringName
		var rb := Button.new()
		rb.text = String(r_opt["label"])
		rb.pressed.connect(func() -> void: _set_picked_rival(rid))
		rival_row.add_child(rb)
		rival_picker_btns[rid] = rb
	_set_picked_rival(&"random")

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)

	for h: HeroDef in CardCatalog.get_all_heroes():
		var title_line: String = "%s — %s (%s / %s)" % [
			h.display_name.to_upper(),
			h.subtitle,
			DuelTypes.style_name(h.primary_style).to_upper(),
			DuelTypes.style_name(h.secondary_style).to_upper(),
		]
		var desc_line: String = "Signature: %s — %s" % [h.signature_name, h.signature_text]
		_add_hero_choice_card(grid, h.id, title_line, desc_line, h.accent_color)


func _set_picked_rival(rid: StringName) -> void:
	picked_rival_choice = rid
	for k: Variant in rival_picker_btns.keys():
		var b: Button = rival_picker_btns[k] as Button
		if b == null:
			continue
		var selected: bool = (StringName(k) == rid)
		b.text = ("✓ " if selected else "") + _rival_btn_base_label(StringName(k))


func _rival_btn_base_label(rid: StringName) -> String:
	if rid == &"random":
		return "Random Rival"
	return "vs %s" % String(rid).capitalize()


func _add_hero_choice_card(parent: GridContainer, h_id: StringName, heading: String, desc: String, col: Color) -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, col, 2, 10, 14))
	parent.add_child(p)

	var main_h := HBoxContainer.new()
	main_h.add_theme_constant_override("separation", 14)
	p.add_child(main_h)

	var port_info: Dictionary = _make_framed_portrait(Vector2(114, 114), col, false)
	var port_tex: TextureRect = port_info["tex"] as TextureRect
	port_tex.texture = _get_hero_portrait(h_id)
	var port_box: PanelContainer = port_info["box"] as PanelContainer
	port_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main_h.add_child(port_box)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	main_h.add_child(vb)

	var h_lbl := Label.new()
	h_lbl.text = heading
	h_lbl.add_theme_font_size_override("font_size", 17)
	h_lbl.add_theme_color_override("font_color", col.lightened(0.25))
	vb.add_child(h_lbl)

	var hdef: HeroDef = CardCatalog.get_hero_def(h_id)
	if hdef != null:
		var badge_row := HBoxContainer.new()
		badge_row.add_theme_constant_override("separation", 6)
		vb.add_child(badge_row)
		badge_row.add_child(DuelIcon.make_style_pill(hdef.primary_style, DuelTypes.style_name(hdef.primary_style).to_upper(), 11, 14.0))
		badge_row.add_child(DuelIcon.make_style_pill(hdef.secondary_style, DuelTypes.style_name(hdef.secondary_style).to_upper(), 11, 14.0))

	var d_rtl := RichTextLabel.new()
	d_rtl.bbcode_enabled = true
	d_rtl.fit_content = true
	d_rtl.scroll_active = false
	d_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_rtl.add_theme_font_size_override("normal_font_size", 15)
	d_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	d_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d_rtl.text = DuelIcon.format_syndicate_bbcode(desc, 14)
	vb.add_child(d_rtl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vb.add_child(btn_row)

	var b_first := Button.new()
	b_first.name = "StartFirst_%s" % String(h_id)
	b_first.text = "Play %s (Go 1st +1 Chg)" % String(h_id).capitalize()
	b_first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_first.pressed.connect(func() -> void: start_selected_match(h_id, true))
	btn_row.add_child(b_first)

	var b_second := Button.new()
	b_second.text = "Go 2nd (+Surge Cell)"
	b_second.pressed.connect(func() -> void: start_selected_match(h_id, false))
	btn_row.add_child(b_second)


func _build_scrap_modal() -> void:
	scrap_modal = PanelContainer.new()
	scrap_modal.visible = false
	scrap_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrap_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.93), DuelTheme.BORDER_SUBTLE, 2, 0, 28))
	add_child(scrap_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	scrap_modal.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)

	scrap_modal_title = Label.new()
	scrap_modal_title.text = "Scrap Pile"
	scrap_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrap_modal_title.add_theme_font_size_override("font_size", 22)
	header.add_child(scrap_modal_title)

	var close_btn := Button.new()
	close_btn.name = "CloseScrapBtn"
	close_btn.text = "Close (Esc)"
	close_btn.pressed.connect(func() -> void:
		scrap_modal.visible = false
		_restore_default_focus()
	)
	header.add_child(close_btn)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	var scrap_pad := MarginContainer.new()
	scrap_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrap_pad.add_theme_constant_override("margin_top", 12)
	scrap_pad.add_theme_constant_override("margin_bottom", 12)
	scrap_pad.add_theme_constant_override("margin_left", 10)
	scrap_pad.add_theme_constant_override("margin_right", 10)
	sc.add_child(scrap_pad)

	scrap_modal_grid = HFlowContainer.new()
	scrap_modal_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrap_modal_grid.add_theme_constant_override("h_separation", 10)
	scrap_modal_grid.add_theme_constant_override("v_separation", 10)
	scrap_pad.add_child(scrap_modal_grid)


func _build_codex_modal() -> void:
	codex_modal = PanelContainer.new()
	codex_modal.visible = false
	codex_modal.z_index = 40
	codex_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.96), DuelTheme.BORDER_BRASS, 2, 0, 24))
	add_child(codex_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	codex_modal.add_child(vb)

	# Row 1: Title + Style Filters + Close
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vb.add_child(header)

	codex_title_lbl = Label.new()
	codex_title_lbl.text = "CARD GALLERY"
	codex_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		codex_title_lbl.add_theme_font_override("font", disp_f)
	codex_title_lbl.add_theme_font_size_override("font_size", 22)
	codex_title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	header.add_child(codex_title_lbl)

	codex_style_btns.clear()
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
		fb.pressed.connect(func() -> void: _open_codex_modal(st_val))
		header.add_child(fb)
		codex_style_btns[st_val] = fb

	var close_b := Button.new()
	close_b.name = "CloseCodexBtn"
	close_b.text = "Close (Esc)"
	close_b.custom_minimum_size = Vector2(0, 34)
	DuelTheme.style_action_button(close_b, &"neutral", false, 8, 12, 4)
	close_b.pressed.connect(func() -> void:
		codex_modal.visible = false
		_restore_default_focus()
	)
	header.add_child(close_b)

	# Row 2: Search + Type + Cost + Channel Charge + Keyword + Clear Filters
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	vb.add_child(filter_row)

	codex_search_edit = LineEdit.new()
	codex_search_edit.placeholder_text = "Search card name or text..."
	codex_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_search_edit.custom_minimum_size = Vector2(220, 34)
	codex_search_edit.text_changed.connect(func(new_t: String) -> void:
		codex_search_text = new_t.strip_edges().to_lower()
		_refresh_codex_grid()
	)
	filter_row.add_child(codex_search_edit)

	codex_type_opt = OptionButton.new()
	codex_type_opt.custom_minimum_size = Vector2(130, 34)
	codex_type_opt.add_item("All Types", -1)
	codex_type_opt.add_item("⚔ Attack", int(DuelTypes.CardType.ATTACK))
	codex_type_opt.add_item("✦ Technique", int(DuelTypes.CardType.TECHNIQUE))
	codex_type_opt.item_selected.connect(func(idx: int) -> void:
		codex_filter_type = codex_type_opt.get_item_id(idx)
		_refresh_codex_grid()
	)
	filter_row.add_child(codex_type_opt)

	codex_cost_opt = OptionButton.new()
	codex_cost_opt.custom_minimum_size = Vector2(118, 34)
	codex_cost_opt.add_item("Any Cost", -1)
	codex_cost_opt.add_item("● 0 Cost", 0)
	codex_cost_opt.add_item("● 1 Cost", 1)
	codex_cost_opt.add_item("● 2 Cost", 2)
	codex_cost_opt.add_item("● 3+ Cost", 3)
	codex_cost_opt.item_selected.connect(func(idx: int) -> void:
		codex_filter_cost = codex_cost_opt.get_item_id(idx)
		_refresh_codex_grid()
	)
	filter_row.add_child(codex_cost_opt)

	codex_charge_opt = OptionButton.new()
	codex_charge_opt.custom_minimum_size = Vector2(132, 34)
	codex_charge_opt.add_item("Any Channel", -1)
	codex_charge_opt.add_item("● +1 Charge", 1)
	codex_charge_opt.add_item("● +2 Charge", 2)
	codex_charge_opt.add_item("● +3 Charge", 3)
	codex_charge_opt.item_selected.connect(func(idx: int) -> void:
		codex_filter_charge = codex_charge_opt.get_item_id(idx)
		_refresh_codex_grid()
	)
	filter_row.add_child(codex_charge_opt)

	codex_kw_opt = OptionButton.new()
	codex_kw_opt.custom_minimum_size = Vector2(148, 34)
	var kw_opts: Array[String] = [
		"Any Keyword", "Chain", "Counter", "Overclock", "Sync",
		"Chambered", "On-Hit", "Shield", "Revenge", "Salvage", "Reforge", "Momentum",
	]
	for kw_s: String in kw_opts:
		codex_kw_opt.add_item(kw_s)
	codex_kw_opt.item_selected.connect(func(idx: int) -> void:
		codex_filter_keyword = "" if idx == 0 else kw_opts[idx]
		_refresh_codex_grid()
	)
	filter_row.add_child(codex_kw_opt)

	var clear_f_btn := Button.new()
	clear_f_btn.text = "Clear Filters"
	clear_f_btn.custom_minimum_size = Vector2(0, 34)
	DuelTheme.style_action_button(clear_f_btn, &"neutral", false, 8, 12, 4)
	clear_f_btn.pressed.connect(func() -> void:
		codex_filter_style = -1
		codex_filter_type = -1
		codex_filter_cost = -1
		codex_filter_charge = -1
		codex_filter_keyword = ""
		codex_search_text = ""
		if codex_search_edit != null:
			codex_search_edit.text = ""
		if codex_type_opt != null:
			codex_type_opt.select(0)
		if codex_cost_opt != null:
			codex_cost_opt.select(0)
		if codex_charge_opt != null:
			codex_charge_opt.select(0)
		if codex_kw_opt != null:
			codex_kw_opt.select(0)
		_refresh_codex_grid()
	)
	filter_row.add_child(clear_f_btn)

	var sub := RichTextLabel.new()
	sub.bbcode_enabled = true
	sub.fit_content = true
	sub.scroll_active = false
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("normal_font_size", 16)
	sub.add_theme_color_override("default_color", DuelTheme.TEXT_MUTED)
	sub.text = DuelIcon.format_syndicate_bbcode(
		"Deckbuilding Rule: Any Hero may equip cards from their 2 Syndicate Styles PLUS any Common card (Common Charge does not trigger Style Sync).",
		14
	)
	vb.add_child(sub)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	var codex_pad := MarginContainer.new()
	codex_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_pad.add_theme_constant_override("margin_top", 12)
	codex_pad.add_theme_constant_override("margin_bottom", 12)
	codex_pad.add_theme_constant_override("margin_left", 10)
	codex_pad.add_theme_constant_override("margin_right", 10)
	sc.add_child(codex_pad)

	codex_grid = HFlowContainer.new()
	codex_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_grid.add_theme_constant_override("h_separation", 10)
	codex_grid.add_theme_constant_override("v_separation", 10)
	codex_pad.add_child(codex_grid)


func _build_log_modal() -> void:
	log_modal = PanelContainer.new()
	log_modal.visible = false # Hidden by default per UX design!
	log_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	log_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.90), DuelTheme.BORDER_SUBTLE, 2, 0, 36))
	add_child(log_modal)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(780, 520)
	box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 12, 18))
	center.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	box.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var title := Label.new()
	title.text = "COMBAT LOG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr.add_child(title)

	var close_b := Button.new()
	close_b.name = "CloseLogBtn"
	close_b.text = "Close (Esc)"
	close_b.pressed.connect(_toggle_log_modal)
	hdr.add_child(close_b)

	log_rich_lbl = RichTextLabel.new()
	log_rich_lbl.bbcode_enabled = true
	log_rich_lbl.scroll_following = true
	log_rich_lbl.meta_underlined = true
	log_rich_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_rich_lbl.add_theme_font_size_override("normal_font_size", 15)
	log_rich_lbl.meta_hover_started.connect(_on_meta_hover_started)
	log_rich_lbl.meta_hover_ended.connect(_on_meta_hover_ended)
	vb.add_child(log_rich_lbl)


func _build_menu_modal() -> void:
	menu_modal = PanelContainer.new()
	menu_modal.visible = false
	menu_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.90), DuelTheme.BORDER_BRASS, 2, 0, 24))
	add_child(menu_modal)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 280)
	box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 12, 22))
	center.add_child(box)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	menu_modal_title = Label.new()
	menu_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_modal_title.add_theme_font_size_override("font_size", 24)
	menu_modal_title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	vb.add_child(menu_modal_title)

	menu_modal_body = Label.new()
	menu_modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(menu_modal_body)

	var concede_now_btn := Button.new()
	concede_now_btn.name = "ConcedeBtn"
	concede_now_btn.text = "Concede"
	DuelTheme.style_action_button(concede_now_btn, &"danger", false, 9, 14, 6)
	concede_now_btn.pressed.connect(func() -> void:
		if engine.winner == -1:
			if is_online_match and net_mgr != null:
				net_mgr.send_action("concede")
			engine.concede(HUMAN_IDX)
	)
	vb.add_child(concede_now_btn)

	var next_g_btn := Button.new()
	next_g_btn.name = "NextGauntletBtn"
	next_g_btn.text = "👑  Next Gauntlet Rival →"
	next_g_btn.visible = false
	DuelTheme.style_action_button(next_g_btn, &"accent", true, 10, 16, 7)
	next_g_btn.pressed.connect(_advance_gauntlet_stage)
	vb.add_child(next_g_btn)

	var rematch_btn := Button.new()
	rematch_btn.name = "RematchBtn"
	rematch_btn.text = "Rematch"
	rematch_btn.pressed.connect(func() -> void: start_selected_match(human_hero_id, human_goes_first, ai_hero_id, human_deck_card_ids))
	vb.add_child(rematch_btn)

	var settings_open_btn := Button.new()
	settings_open_btn.text = "⚙ Settings"
	settings_open_btn.pressed.connect(func() -> void:
		menu_modal.visible = false
		_open_settings_modal()
	)
	vb.add_child(settings_open_btn)

	var change_hero_btn := Button.new()
	change_hero_btn.text = "Battle Setup"
	change_hero_btn.pressed.connect(func() -> void: show_battle_setup())
	vb.add_child(change_hero_btn)

	var main_menu_btn := Button.new()
	main_menu_btn.text = "Main Menu"
	main_menu_btn.pressed.connect(show_splash_menu)
	vb.add_child(main_menu_btn)

	var resume_btn := Button.new()
	resume_btn.name = "ResumeBtn"
	resume_btn.text = "Resume"
	resume_btn.pressed.connect(func() -> void:
		menu_modal.visible = false
		_refresh_tutorial_overlay()
		_restore_default_focus()
	)
	vb.add_child(resume_btn)


func _build_settings_modal() -> void:
	settings_modal = PanelContainer.new()
	settings_modal.visible = false
	settings_modal.z_index = 95
	settings_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.90), DuelTheme.BORDER_BRASS, 2, 0, 24))
	add_child(settings_modal)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_modal.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_ELEVATED, DuelTheme.BORDER_BRASS, 2, 12, 24))
	center.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	box.add_child(vb)

	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		title.add_theme_font_override("font", disp_f)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	vb.add_child(title)

	# Master Volume Row
	var vol_hdr := HBoxContainer.new()
	vb.add_child(vol_hdr)

	var vol_name := Label.new()
	vol_name.text = "Master Volume"
	vol_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_name.add_theme_font_size_override("font_size", 15)
	vol_hdr.add_child(vol_name)

	settings_vol_lbl = Label.new()
	settings_vol_lbl.text = "%d%%" % int(round(DuelAudio.master_volume * 100.0))
	settings_vol_lbl.add_theme_font_size_override("font_size", 15)
	settings_vol_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	vol_hdr.add_child(settings_vol_lbl)

	settings_vol_slider = HSlider.new()
	settings_vol_slider.min_value = 0.0
	settings_vol_slider.max_value = 100.0
	settings_vol_slider.step = 5.0
	settings_vol_slider.value = round(DuelAudio.master_volume * 100.0)
	settings_vol_slider.value_changed.connect(func(v: float) -> void:
		DuelAudio.set_master_volume(v / 100.0)
		settings_vol_lbl.text = "%d%%" % int(round(v))
		if settings_mute_btn != null:
			settings_mute_btn.text = "Audio: Muted" if DuelAudio.muted else "Audio: On"
	)
	settings_vol_slider.drag_ended.connect(func(_changed: bool) -> void:
		DuelAudio.play(&"ui_click", 0.0, 0.0)
	)
	vb.add_child(settings_vol_slider)

	settings_mute_btn = Button.new()
	settings_mute_btn.text = "Audio: Muted" if DuelAudio.muted else "Audio: On"
	settings_mute_btn.pressed.connect(func() -> void:
		var now_m: bool = DuelAudio.toggle_mute()
		settings_mute_btn.text = "Audio: Muted" if now_m else "Audio: On"
		if not now_m:
			DuelAudio.play(&"ui_click", 0.0, 0.0)
	)
	vb.add_child(settings_mute_btn)

	# Ambient Music Row
	var mus_hdr := HBoxContainer.new()
	vb.add_child(mus_hdr)
	var mus_name := Label.new()
	mus_name.text = "Ambient Music"
	mus_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_name.add_theme_font_size_override("font_size", 15)
	mus_hdr.add_child(mus_name)
	settings_music_lbl = Label.new()
	settings_music_lbl.text = "%d%%" % int(round(DuelAudio.music_volume * 100.0))
	settings_music_lbl.add_theme_font_size_override("font_size", 15)
	settings_music_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	mus_hdr.add_child(settings_music_lbl)

	settings_music_slider = HSlider.new()
	settings_music_slider.min_value = 0.0
	settings_music_slider.max_value = 100.0
	settings_music_slider.step = 5.0
	settings_music_slider.value = round(DuelAudio.music_volume * 100.0)
	settings_music_slider.value_changed.connect(func(v: float) -> void:
		DuelAudio.set_music_volume(v / 100.0)
		settings_music_lbl.text = "%d%%" % int(round(v))
		if settings_music_btn != null:
			settings_music_btn.text = "Ambient Music: On" if DuelAudio.music_enabled else "Ambient Music: Off"
	)
	vb.add_child(settings_music_slider)

	settings_music_btn = Button.new()
	settings_music_btn.text = "Ambient Music: On" if DuelAudio.music_enabled else "Ambient Music: Off"
	settings_music_btn.pressed.connect(func() -> void:
		var now_on: bool = DuelAudio.toggle_music()
		settings_music_btn.text = "Ambient Music: On" if now_on else "Ambient Music: Off"
		DuelAudio.play(&"ui_click", 0.0, 0.0)
	)
	vb.add_child(settings_music_btn)

	settings_pace_btn = Button.new()
	settings_pace_btn.text = "AI Speed: Normal" if ai_pace_scale > 0.75 else "AI Speed: Fast"
	settings_pace_btn.pressed.connect(func() -> void:
		ai_pace_scale = 0.50 if ai_pace_scale > 0.75 else 1.0
		settings_pace_btn.text = "AI Speed: Normal" if ai_pace_scale > 0.75 else "AI Speed: Fast"
		DuelAudio.play(&"ui_click", 0.0, 0.0)
	)
	vb.add_child(settings_pace_btn)

	# Online Relay URL Row
	var relay_lbl := Label.new()
	relay_lbl.text = "Online Relay Server URL"
	relay_lbl.add_theme_font_size_override("font_size", 14)
	relay_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	vb.add_child(relay_lbl)

	DuelNetwork.ensure_settings_loaded()
	settings_relay_input = LineEdit.new()
	settings_relay_input.text = DuelNetwork.relay_base_url
	settings_relay_input.placeholder_text = DuelNetwork.DEFAULT_RELAY_URL
	settings_relay_input.add_theme_font_size_override("font_size", 14)
	settings_relay_input.text_submitted.connect(func(new_txt: String) -> void:
		DuelNetwork.set_relay_url(new_txt)
		settings_relay_input.text = DuelNetwork.relay_base_url
	)
	vb.add_child(settings_relay_input)

	var close_btn := Button.new()
	close_btn.name = "CloseSettingsBtn"
	close_btn.text = "Done"
	close_btn.pressed.connect(func() -> void:
		if settings_relay_input != null:
			DuelNetwork.set_relay_url(settings_relay_input.text)
		DuelAudio.play(&"ui_click", 0.0, 0.0)
		settings_modal.visible = false
		_restore_default_focus()
	)
	vb.add_child(close_btn)


func _open_settings_modal() -> void:
	_hide_hover_preview()
	DuelAudio.play(&"ui_click", 0.0, 0.0)
	if settings_vol_slider != null:
		settings_vol_slider.set_value_no_signal(round(DuelAudio.master_volume * 100.0))
	if settings_vol_lbl != null:
		settings_vol_lbl.text = "%d%%" % int(round(DuelAudio.master_volume * 100.0))
	if settings_mute_btn != null:
		settings_mute_btn.text = "Audio: Muted" if DuelAudio.muted else "Audio: On"
	if settings_music_slider != null:
		settings_music_slider.set_value_no_signal(round(DuelAudio.music_volume * 100.0))
	if settings_music_lbl != null:
		settings_music_lbl.text = "%d%%" % int(round(DuelAudio.music_volume * 100.0))
	if settings_music_btn != null:
		settings_music_btn.text = "Ambient Music: On" if DuelAudio.music_enabled else "Ambient Music: Off"
	if settings_pace_btn != null:
		settings_pace_btn.text = "AI Speed: Normal" if ai_pace_scale > 0.75 else "AI Speed: Fast"
	if settings_relay_input != null:
		DuelNetwork.ensure_settings_loaded()
		settings_relay_input.text = DuelNetwork.relay_base_url
	settings_modal.visible = true
	var cb := settings_modal.find_child("CloseSettingsBtn", true, false) as Button
	if cb != null:
		cb.grab_focus()


func _build_hover_preview_layer() -> void:
	hover_preview_panel = PanelContainer.new()
	hover_preview_panel.visible = false
	hover_preview_panel.z_index = 100
	hover_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_preview_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#090d16"), DuelTheme.ACCENT_GOLD, 2, 10, 6))
	add_child(hover_preview_panel)

	hover_preview_holder = VBoxContainer.new()
	hover_preview_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_preview_panel.add_child(hover_preview_holder)

	keyword_tooltip_vbox = VBoxContainer.new()
	keyword_tooltip_vbox.visible = false
	keyword_tooltip_vbox.z_index = 110
	keyword_tooltip_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keyword_tooltip_vbox.add_theme_constant_override("separation", 6)
	add_child(keyword_tooltip_vbox)


# ---------------------------------------------------------------------------
# HOVER QUICK-INSPECT PREVIEW, KEYWORD REMINDERS & BBCODE LINKIFY
# ---------------------------------------------------------------------------

func _wire_keyword_tooltip(cw: CardWidget) -> void:
	if cw == null:
		return
	if not cw.card_hovered.is_connected(show_keyword_reminders_for_widget):
		cw.card_hovered.connect(show_keyword_reminders_for_widget)
		cw.card_unhovered.connect(_on_card_widget_unhovered)


func show_keyword_reminders_for_widget(cw: CardWidget) -> void:
	if cw == null or cw.card == null or cw.is_being_dragged:
		return
	DuelAudio.play(&"card_hover", 0.0, 0.08)
	_hovered_keyword_source = cw
	_show_keyword_reminders_beside(cw.get_global_rect(), cw.card.def)
	_preview_card_spend(cw)


func _on_card_widget_unhovered(cw: CardWidget) -> void:
	if _hovered_keyword_source == cw:
		_hide_keyword_reminders()
	_clear_card_spend_preview()


func _preview_card_spend(cw: CardWidget) -> void:
	_clear_card_spend_preview()
	if cw == null or cw.card == null or not cw.can_play_now:
		return
	if engine.phase != DuelTypes.TurnPhase.MAIN or engine.active_player != HUMAN_IDX:
		return
	var cost: int = cw.effective_cost
	var dimmed: int = 0
	for i: int in range(_hud_charge_orbs.size() - 1, -1, -1):
		if dimmed >= cost:
			break
		var orb: PanelContainer = _hud_charge_orbs[i]
		if is_instance_valid(orb):
			orb.modulate = Color(1.0, 1.0, 1.0, 0.28)
			dimmed += 1
	if _hud_act_pill != null and is_instance_valid(_hud_act_pill):
		if not cw.card.def.grants_action:
			_hud_act_pill.modulate = Color(1.0, 1.0, 1.0, 0.42)
		else:
			_hud_act_pill.modulate = Color(1.25, 1.25, 1.25, 1.0)


func _clear_card_spend_preview() -> void:
	for orb: PanelContainer in _hud_charge_orbs:
		if is_instance_valid(orb):
			orb.modulate = Color.WHITE
	if _hud_act_pill != null and is_instance_valid(_hud_act_pill):
		_hud_act_pill.modulate = Color.WHITE


func _wire_hud_tooltip(ctrl: Control, title: String, body: String, accent_col: Color = DuelTheme.ACCENT_GOLD) -> void:
	if ctrl == null:
		return
	ctrl.tooltip_text = ""
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	if not (ctrl is Button):
		ctrl.mouse_default_cursor_shape = Control.CURSOR_HELP
	ctrl.mouse_entered.connect(func() -> void:
		if not is_instance_valid(ctrl):
			return
		_hovered_keyword_source = ctrl
		_hovered_keyword_vertical = true
		var rems: Array[Dictionary] = [{"title": title, "body": body, "color": accent_col}]
		_show_reminders_list_beside(ctrl.get_global_rect(), rems, true)
	)
	ctrl.mouse_exited.connect(func() -> void:
		if _hovered_keyword_source == ctrl:
			_hide_keyword_reminders()
	)


func _show_keyword_reminders_beside(anchor_rect: Rect2, def: CardDef) -> void:
	if keyword_tooltip_vbox == null or def == null:
		return
	var reminders: Array[Dictionary] = DuelIcon.get_card_keyword_reminders(def)
	if reminders.is_empty():
		_hide_keyword_reminders()
		return
	_hovered_keyword_vertical = false
	_show_reminders_list_beside(anchor_rect, reminders, false)


func _show_reminders_list_beside(anchor_rect: Rect2, reminders: Array[Dictionary], prefer_vertical: bool = false) -> void:
	if keyword_tooltip_vbox == null or reminders.is_empty():
		return

	_clear_children(keyword_tooltip_vbox)
	var card_p := PanelContainer.new()
	card_p.custom_minimum_size = Vector2(248.0, 0.0)
	card_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_sb: StyleBoxFlat = DuelTheme.make_pill_box(Color(0.055, 0.075, 0.13, 0.97), Color("#3b4a6b"), 1, 10, 12, 10)
	tip_sb.shadow_size = 10
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	tip_sb.shadow_offset = Vector2(0.0, 4.0)
	card_p.add_theme_stylebox_override("panel", tip_sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_p.add_child(vb)

	for r_idx: int in range(reminders.size()):
		if r_idx > 0:
			var div := ColorRect.new()
			div.custom_minimum_size = Vector2(0.0, 1.0)
			div.color = Color(0.24, 0.30, 0.44, 0.55)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(div)

		var rem: Dictionary = reminders[r_idx]
		var col: Color = rem["color"] as Color
		var entry_vb := VBoxContainer.new()
		entry_vb.add_theme_constant_override("separation", 2)
		entry_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(entry_vb)

		var title_rtl := RichTextLabel.new()
		title_rtl.bbcode_enabled = true
		title_rtl.fit_content = true
		title_rtl.scroll_active = false
		title_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_rtl.custom_minimum_size = Vector2(224.0, 0.0)
		title_rtl.add_theme_font_size_override("normal_font_size", 15)
		title_rtl.add_theme_color_override("default_color", col)
		title_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_rtl.text = DuelIcon.format_syndicate_bbcode(String(rem["title"]), 13)
		entry_vb.add_child(title_rtl)

		var body_rtl := RichTextLabel.new()
		body_rtl.bbcode_enabled = true
		body_rtl.fit_content = true
		body_rtl.scroll_active = false
		body_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_rtl.custom_minimum_size = Vector2(224.0, 0.0)
		body_rtl.add_theme_font_size_override("normal_font_size", 15)
		body_rtl.add_theme_color_override("default_color", Color("#cbd5e1"))
		body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_rtl.text = DuelIcon.format_syndicate_bbcode(String(rem["body"]), 12)
		entry_vb.add_child(body_rtl)

	keyword_tooltip_vbox.add_child(card_p)

	keyword_tooltip_vbox.visible = true
	_position_keyword_reminders(anchor_rect, prefer_vertical)
	call_deferred("_reposition_active_keyword_reminders")

	if not fast_ai and is_inside_tree():
		if _keyword_tip_tween != null:
			_keyword_tip_tween.kill()
		keyword_tooltip_vbox.modulate.a = 0.0
		_keyword_tip_tween = create_tween()
		_keyword_tip_tween.tween_property(keyword_tooltip_vbox, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		keyword_tooltip_vbox.modulate.a = 1.0


func _reposition_active_keyword_reminders() -> void:
	if _hovered_keyword_source != null and is_instance_valid(_hovered_keyword_source) and keyword_tooltip_vbox != null and keyword_tooltip_vbox.visible:
		_position_keyword_reminders(_hovered_keyword_source.get_global_rect(), _hovered_keyword_vertical)


func _position_keyword_reminders(anchor_rect: Rect2, prefer_vertical: bool = false) -> void:
	if keyword_tooltip_vbox == null or not keyword_tooltip_vbox.visible:
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	var min_sz: Vector2 = keyword_tooltip_vbox.get_combined_minimum_size()
	var tip_sz: Vector2 = Vector2(maxf(234.0, min_sz.x), maxf(64.0, min_sz.y))
	keyword_tooltip_vbox.size = tip_sz

	if prefer_vertical:
		# HUD pill/badge tooltip: place cleanly below top-bar badges or above bottom-bar badges
		var x: float = clampf(anchor_rect.position.x, 8.0, maxf(8.0, vp_sz.x - tip_sz.x - 8.0))
		var y: float
		if anchor_rect.position.y < vp_sz.y * 0.5:
			y = anchor_rect.end.y + 8.0
		else:
			y = anchor_rect.position.y - tip_sz.y - 8.0
		y = clampf(y, 8.0, maxf(8.0, vp_sz.y - tip_sz.y - 8.0))
		keyword_tooltip_vbox.position = Vector2(x, y)
		return

	# Prefer right side of the card (Hearthstone style); flip left if near right screen edge
	var cx: float = anchor_rect.end.x + 12.0
	if cx + tip_sz.x > vp_sz.x - 10.0:
		cx = anchor_rect.position.x - tip_sz.x - 12.0
	cx = clampf(cx, 8.0, maxf(8.0, vp_sz.x - tip_sz.x - 8.0))
	var cy: float = clampf(anchor_rect.position.y, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 12.0))
	keyword_tooltip_vbox.position = Vector2(cx, cy)


func _hide_keyword_reminders() -> void:
	_hovered_keyword_source = null
	if keyword_tooltip_vbox != null:
		keyword_tooltip_vbox.visible = false


func _show_hover_preview_for_instance(c: CardInstance) -> void:
	if c == null:
		return
	_clear_children(hover_preview_holder)
	var cw := CardWidget.new()
	cw.setup(c, c.get_base_cost(), false, false, false, false, false, false, 1.02, false)
	cw.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_set_mouse_ignore_recursive(cw)
	hover_preview_holder.add_child(cw)
	hover_preview_panel.custom_minimum_size = Vector2.ZERO
	hover_preview_panel.size = Vector2(212.0, 286.0)
	hover_preview_panel.visible = true
	_position_hover_preview()
	_hovered_keyword_source = hover_preview_panel
	_show_keyword_reminders_beside(hover_preview_panel.get_global_rect(), c.def)


func _show_hover_preview_by_id(card_id: StringName, overclock_stacks: int = 0) -> void:
	var cdef: CardDef = CardCatalog.get_card_def(card_id)
	if cdef == null:
		return
	var dummy := CardInstance.new(0, cdef, 0)
	dummy.overclock_stacks = overclock_stacks
	_show_hover_preview_for_instance(dummy)


func _show_signature_hover_preview(target_idx: int = -1, anchor_ctrl: Control = null) -> void:
	var p_idx: int = HUMAN_IDX if target_idx < 0 else target_idx
	if engine.players.size() <= p_idx or keyword_tooltip_vbox == null:
		return
	var ps: PlayerState = engine.players[p_idx]
	var h: HeroDef = ps.hero
	if h == null:
		return
	var src_ctrl: Control = anchor_ctrl if anchor_ctrl != null else sig_btn
	var is_rival_tip: bool = (p_idx != HUMAN_IDX)

	var eff_cost: int = ps.get_signature_cost()
	var eff_pwr: int = h.signature_power
	match h.signature_id:
		&"piston_jab":
			if ps.attacks_played_this_turn >= 1:
				eff_pwr += 1
		&"arcane_volley":
			eff_pwr = mini(2, h.signature_power + ps.cards_channeled_this_turn)
		&"grudge_hook":
			if ps.took_hp_damage_since_last_turn:
				eff_pwr += 1
		&"static_verdict":
			eff_pwr += ps.signature_bonus_power
	eff_pwr += ps.next_attack_bonus_power

	var prefix: String = "[color=#%s]%s's Signature[/color]\n" % [h.accent_color.lightened(0.25).to_html(false), h.display_name] if is_rival_tip else ""
	var title_txt: String = "%s%s  ·  Cost %d  ·  %d PWR" % [prefix, h.signature_name, eff_cost, eff_pwr]
	var body_parts: Array[String] = []
	if h.signature_grants_action:
		body_parts.append("[color=#34d399]⚡ Chain[/color] [color=#94a3b8](+1 Action)[/color]")
	body_parts.append(h.signature_text.replace("⚡ Chain · ", ""))
	if ps.signature_used_this_turn:
		body_parts.append("[color=#f87171]Already used this turn.[/color]")

	_clear_children(keyword_tooltip_vbox)
	var card_p := PanelContainer.new()
	card_p.custom_minimum_size = Vector2(264.0, 0.0)
	card_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_border: Color = h.accent_color if is_rival_tip else Color("#3b4a6b")
	var tip_sb: StyleBoxFlat = DuelTheme.make_pill_box(Color(0.055, 0.075, 0.13, 0.98), tip_border, 1, 10, 12, 10)
	tip_sb.shadow_size = 10
	tip_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	tip_sb.shadow_offset = Vector2(0.0, 4.0)
	card_p.add_theme_stylebox_override("panel", tip_sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_p.add_child(vb)

	var title_rtl := RichTextLabel.new()
	title_rtl.bbcode_enabled = true
	title_rtl.fit_content = true
	title_rtl.scroll_active = false
	title_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_rtl.custom_minimum_size = Vector2(240.0, 0.0)
	title_rtl.add_theme_font_size_override("normal_font_size", 15)
	title_rtl.add_theme_color_override("default_color", DuelTheme.ACCENT_GOLD)
	title_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_rtl.text = title_txt
	vb.add_child(title_rtl)

	var body_rtl := RichTextLabel.new()
	body_rtl.bbcode_enabled = true
	body_rtl.fit_content = true
	body_rtl.scroll_active = false
	body_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_rtl.custom_minimum_size = Vector2(240.0, 0.0)
	body_rtl.add_theme_font_size_override("normal_font_size", 15)
	body_rtl.add_theme_color_override("default_color", Color("#cbd5e1"))
	body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_rtl.text = DuelIcon.format_syndicate_bbcode("\n".join(body_parts), 12)
	vb.add_child(body_rtl)

	keyword_tooltip_vbox.add_child(card_p)
	keyword_tooltip_vbox.visible = true
	keyword_tooltip_vbox.modulate.a = 1.0
	_hovered_keyword_source = src_ctrl

	var anchor: Rect2 = src_ctrl.get_global_rect()
	var vp_sz: Vector2 = get_viewport_rect().size
	var min_sz: Vector2 = keyword_tooltip_vbox.get_combined_minimum_size()
	var tip_sz := Vector2(maxf(264.0, min_sz.x), maxf(54.0, min_sz.y))
	keyword_tooltip_vbox.size = tip_sz
	var tx: float = clampf(anchor.position.x, 10.0, maxf(10.0, vp_sz.x - tip_sz.x - 10.0))
	var raw_ty: float = (anchor.position.y + anchor.size.y + 8.0) if is_rival_tip else (anchor.position.y - tip_sz.y - 8.0)
	var ty: float = clampf(raw_ty, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 10.0))
	keyword_tooltip_vbox.position = Vector2(roundf(tx), roundf(ty))

	# Also preview Charge/Action ghost spend when the player's own Signature is ready!
	if not is_rival_tip:
		_clear_card_spend_preview()
		if engine.can_activate_signature(HUMAN_IDX):
			var dimmed: int = 0
			for i: int in range(_hud_charge_orbs.size() - 1, -1, -1):
				if dimmed >= eff_cost:
					break
				var orb: PanelContainer = _hud_charge_orbs[i]
				if is_instance_valid(orb):
					orb.modulate = Color(1.0, 1.0, 1.0, 0.28)
					dimmed += 1
			if _hud_act_pill != null and is_instance_valid(_hud_act_pill):
				_hud_act_pill.modulate = Color(1.25, 1.25, 1.25, 1.0) if h.signature_grants_action else Color(1.0, 1.0, 1.0, 0.42)


func _hide_signature_hover_preview() -> void:
	if _hovered_keyword_source == sig_btn:
		_hide_keyword_reminders()
	_clear_card_spend_preview()


func _hide_hover_preview() -> void:
	if hover_preview_panel != null:
		hover_preview_panel.visible = false
	_hide_keyword_reminders()


func _position_hover_preview() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	var mpos: Vector2 = get_local_mouse_position()
	var min_sz: Vector2 = hover_preview_panel.get_combined_minimum_size()
	if min_sz.x > 10.0 and min_sz.y > 10.0 and min_sz.y <= 390.0:
		hover_preview_panel.size = min_sz
	var psize: Vector2 = hover_preview_panel.size
	if psize.x < 10.0:
		psize = Vector2(206.0, 268.0)
	var pos: Vector2 = mpos + Vector2(18.0, -40.0)
	if pos.x + psize.x > vp_size.x - 10.0:
		pos.x = mpos.x - psize.x - 18.0
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vp_size.x - psize.x - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, vp_size.y - psize.y - 8.0))
	hover_preview_panel.position = pos
	if _hovered_keyword_source == hover_preview_panel and keyword_tooltip_vbox != null and keyword_tooltip_vbox.visible:
		_position_keyword_reminders(Rect2(pos, psize))


func _set_mouse_ignore_recursive(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).focus_mode = Control.FOCUS_NONE
	for ch: Node in n.get_children():
		_set_mouse_ignore_recursive(ch)


func _wire_card_hover(ctrl: Control, c: CardInstance) -> void:
	if ctrl is CardWidget:
		ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
		ctrl.mouse_default_cursor_shape = Control.CURSOR_HELP
		ctrl.mouse_entered.connect(func() -> void:
			_hovered_keyword_source = ctrl
			_show_keyword_reminders_beside(ctrl.get_global_rect(), c.def)
		)
		ctrl.mouse_exited.connect(func() -> void:
			if _hovered_keyword_source == ctrl:
				_hide_keyword_reminders()
		)
		return
	ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ctrl.mouse_entered.connect(func() -> void: _show_hover_preview_for_instance(c))
	ctrl.mouse_exited.connect(_hide_hover_preview)


func _on_meta_hover_started(meta: Variant) -> void:
	var s: String = String(meta)
	if s.begins_with("card:"):
		var parts: PackedStringArray = s.split(":")
		if parts.size() >= 2:
			var cid := StringName(parts[1])
			var oc: int = int(parts[2]) if parts.size() >= 3 else 0
			_show_hover_preview_by_id(cid, oc)


func _on_meta_hover_ended(_meta: Variant) -> void:
	_hide_hover_preview()


func _linkify_log_entry(plain: String) -> String:
	var escaped: String = plain
	for cdef: CardDef in CardCatalog.get_all_deck_cards():
		var nm: String = cdef.display_name
		if escaped.contains(nm):
			var col_hex: String = DuelTypes.style_color(cdef.style).lightened(0.25).to_html(false)
			for oc: int in [2, 1]:
				var oc_token: String = "%s [+%d OC]" % [nm, oc]
				if escaped.contains(oc_token):
					escaped = escaped.replace(
						oc_token,
						"[color=#%s][url=card:%s:%d]%s[/url][/color]" % [col_hex, String(cdef.id), oc, oc_token]
					)
			# Replace plain card name when not already inside a url tag
			if not escaped.contains("url=card:%s:" % String(cdef.id)):
				escaped = escaped.replace(
					nm,
					"[color=#%s][url=card:%s:0]%s[/url][/color]" % [col_hex, String(cdef.id), nm]
				)
	escaped = DuelIcon.format_syndicate_bbcode(escaped, 14)
	return "• " + escaped + "\n"


# ---------------------------------------------------------------------------
# PORTRAITS, SHADERS, & GAME-FEEL FEEDBACK
# ---------------------------------------------------------------------------

func _get_hero_portrait(hero_id: StringName) -> Texture2D:
	if _portrait_cache.has(hero_id):
		return _portrait_cache[hero_id] as Texture2D
	var hdef: HeroDef = CardCatalog.get_hero_def(hero_id)
	if hdef != null and not hdef.portrait_path.is_empty() and ResourceLoader.exists(hdef.portrait_path):
		var tex: Texture2D = load(hdef.portrait_path) as Texture2D
		if tex != null:
			_portrait_cache[hero_id] = tex
			return tex
	return null


func _make_framed_portrait(sz: Vector2, border_col: Color, with_shader: bool = false) -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), border_col, 2, 7, 2))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tex := TextureRect.new()
	tex.custom_minimum_size = sz
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tex)

	var smat: ShaderMaterial = null
	if with_shader:
		var overlay := ColorRect.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		smat = ShaderMaterial.new()
		smat.shader = PORTRAIT_FRAME_SHADER
		overlay.material = smat
		tex.add_child(overlay)

	return {"box": box, "tex": tex, "mat": smat}


func _make_arena_hero_badge(p: PlayerState, ignore_sh: bool = false) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 5)

	var port: Dictionary = _make_framed_portrait(Vector2(76, 76), p.hero.accent_color, true)
	(port["tex"] as TextureRect).texture = _get_hero_portrait(p.hero.id)
	var pmat: ShaderMaterial = port["mat"] as ShaderMaterial
	if pmat != null:
		pmat.set_shader_parameter("shield_glow", 1.0 if (p.shield > 0 and not ignore_sh) else 0.0)
	var pbox: PanelContainer = port["box"] as PanelContainer
	pbox.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(pbox)

	if p.shield > 0:
		var sh_pill := PanelContainer.new()
		sh_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var sh_col := Color("#ef4444") if ignore_sh else Color("#38bdf8")
		var sh_bg := Color("#241118") if ignore_sh else Color("#0a2238")
		sh_pill.add_theme_stylebox_override("panel", DuelTheme.make_box(sh_bg, sh_col, 1, 6, 3))
		var sh_hb := HBoxContainer.new()
		sh_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		sh_hb.add_theme_constant_override("separation", 4)
		sh_hb.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, sh_col, 12.0))
		var sh_lbl := Label.new()
		sh_lbl.text = ("%d IGNORED" % p.shield) if ignore_sh else ("%d SHD" % p.shield)
		sh_lbl.add_theme_font_size_override("font_size", 11)
		sh_lbl.add_theme_color_override("font_color", Color("#fca5a5") if ignore_sh else Color("#7dd3fc"))
		sh_hb.add_child(sh_lbl)
		sh_pill.add_child(sh_hb)
		vb.add_child(sh_pill)

	return vb


func _make_arena_shield_tile(shield_val: int, ignore_sh: bool) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(96, 136)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var border_col := Color("#ef4444") if ignore_sh else Color("#38bdf8")
	var bg_col := Color("#1e1017") if ignore_sh else Color("#0a1d32")
	tile.add_theme_stylebox_override("panel", DuelTheme.make_box(bg_col, border_col, 2, 10, 8))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	tile.add_child(vb)

	var ico_wrap := HBoxContainer.new()
	ico_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	ico_wrap.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, border_col, 26.0))
	vb.add_child(ico_wrap)

	var num_lbl := Label.new()
	num_lbl.text = ("%d" % shield_val) if ignore_sh else ("+%d" % shield_val)
	num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		num_lbl.add_theme_font_override("font", disp_f)
	num_lbl.add_theme_font_size_override("font_size", 26)
	num_lbl.add_theme_color_override("font_color", Color("#fca5a5") if ignore_sh else Color("#7dd3fc"))
	vb.add_child(num_lbl)

	var ttl := Label.new()
	ttl.text = "SHIELD"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 11)
	ttl.add_theme_color_override("font_color", Color("#fca5a5") if ignore_sh else Color("#bae6fd"))
	vb.add_child(ttl)

	var sub := Label.new()
	sub.text = "Ignored!" if ignore_sh else "Auto-Blocks"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color("#f87171") if ignore_sh else Color("#64748b"))
	vb.add_child(sub)

	return tile


func _make_signature_plaque(hero: HeroDef, atk_name: String, atk_pwr: int, sz: Vector2) -> PanelContainer:
	var plaque := PanelContainer.new()
	plaque.custom_minimum_size = Vector2(maxf(sz.x, 228.0), maxf(sz.y, 356.0))
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.clip_contents = true
	plaque.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#121726"), hero.accent_color, 2, 10, 5))

	var disp_f: Font = DuelTheme.get_display_font()
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_theme_constant_override("separation", 3)
	plaque.add_child(vb)

	# 1. Top Bar: [Cost Plate] | [Title + ✦ SIGNATURE] (matches CardWidget 4-corner frame!)
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 5)
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(top_bar)

	var orb_bg: Color
	var orb_border: Color
	match hero.signature_cost:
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
	cost_plate.custom_minimum_size = Vector2(36.0, 34.0)
	cost_plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(orb_bg, orb_border, 2, 7, 0))
	var cost_lbl := Label.new()
	cost_lbl.text = "%d" % hero.signature_cost
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if disp_f != null:
		cost_lbl.add_theme_font_override("font", disp_f)
	cost_lbl.add_theme_font_size_override("font_size", 21)
	cost_lbl.add_theme_color_override("font_color", Color.WHITE)
	cost_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	cost_lbl.add_theme_constant_override("shadow_offset_y", 2)
	cost_plate.add_child(cost_lbl)
	top_bar.add_child(cost_plate)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 1)
	top_bar.add_child(title_vb)

	var sn := Label.new()
	sn.text = atk_name
	sn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		sn.add_theme_font_override("font", disp_f)
	sn.add_theme_font_size_override("font_size", 14)
	sn.add_theme_color_override("font_color", Color.WHITE)
	title_vb.add_child(sn)

	var sub_row := HBoxContainer.new()
	sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_row.add_theme_constant_override("separation", 4)
	sub_row.add_child(DuelIcon.make_kind(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 12.0))
	sub_row.add_child(DuelIcon.make_style(hero.primary_style, 11.0))
	var tag := Label.new()
	tag.text = hero.display_name.to_upper()
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	sub_row.add_child(tag)
	title_vb.add_child(sub_row)

	# Symmetry spacer on top-right so title stays dead-center
	var right_sp := Control.new()
	right_sp.custom_minimum_size = Vector2(18.0, 1.0)
	top_bar.add_child(right_sp)

	# 2. Full 16:9 Art Plate (116px tall, matching CardWidget!)
	var sig_tex: Texture2D = CardWidget.get_card_art_texture(hero.signature_art_path)
	if sig_tex != null:
		var art_frame := PanelContainer.new()
		art_frame.clip_contents = true
		art_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b101b"), hero.accent_color.darkened(0.15), 1, 6, 0))
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(0.0, 116.0)
		tr.texture = sig_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_frame.add_child(tr)
		vb.add_child(art_frame)

	# 3. Hearthstone-Style Centered Rules Box
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.clip_contents = true
	var body_sb := DuelTheme.make_box(Color("#101522"), Color("#222b42"), 1, 5, 4)
	body_sb.content_margin_left = 6.0
	body_sb.content_margin_right = 6.0
	body_panel.add_theme_stylebox_override("panel", body_sb)
	vb.add_child(body_panel)

	var body_center := VBoxContainer.new()
	body_center.alignment = BoxContainer.ALIGNMENT_CENTER
	body_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_child(body_center)

	var rules_rtl := RichTextLabel.new()
	rules_rtl.bbcode_enabled = true
	rules_rtl.fit_content = true
	rules_rtl.scroll_active = false
	rules_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_rtl.custom_minimum_size = Vector2(196.0, 0.0)
	rules_rtl.add_theme_font_size_override("normal_font_size", 14)
	rules_rtl.add_theme_font_size_override("bold_font_size", 14)
	var bold_f: Font = DuelTheme.get_ui_bold_font()
	if bold_f != null:
		rules_rtl.add_theme_font_override("bold_font", bold_f)
	rules_rtl.add_theme_constant_override("line_separation", 2)
	rules_rtl.add_theme_constant_override("paragraph_separation", 5)
	rules_rtl.add_theme_color_override("default_color", Color("#edf2f7"))
	var clean_sig_txt: String = hero.signature_text.replace("⚡ Chain · ", "")
	var formatted_sig: String = DuelIcon.format_syndicate_bbcode(clean_sig_txt, 14, true)
	if hero.signature_grants_action:
		formatted_sig = "[b][color=#6ee7b7]⚡ Chain[/color][/b]\n" + formatted_sig
	rules_rtl.text = "[center]" + formatted_sig + "[/center]"
	body_center.add_child(rules_rtl)

	# 4. Bottom Stat Bar: [Bold Power Plate] | SIGNATURE
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 4)
	footer_row.custom_minimum_size = Vector2(0.0, 32.0)
	vb.add_child(footer_row)

	var pwr_plate := PanelContainer.new()
	pwr_plate.custom_minimum_size = Vector2(54.0, 32.0)
	pwr_plate.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#7c2d12"), Color("#fb923c"), 2, 7, 0))
	var pwr_hb := HBoxContainer.new()
	pwr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pwr_hb.add_theme_constant_override("separation", 4)
	pwr_hb.add_child(DuelIcon.make_kind(DuelIcon.Kind.TYPE_ATTACK, Color("#fdba74"), 13.0))
	var pwr_num := Label.new()
	pwr_num.text = "%d" % atk_pwr
	if disp_f != null:
		pwr_num.add_theme_font_override("font", disp_f)
	pwr_num.add_theme_font_size_override("font_size", 19)
	pwr_num.add_theme_color_override("font_color", Color.WHITE)
	pwr_num.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	pwr_num.add_theme_constant_override("shadow_offset_y", 2)
	pwr_hb.add_child(pwr_num)
	pwr_plate.add_child(pwr_hb)
	footer_row.add_child(pwr_plate)

	var foot_lbl := Label.new()
	foot_lbl.text = "SIGNATURE"
	foot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_lbl.add_theme_font_size_override("font_size", 10)
	foot_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	footer_row.add_child(foot_lbl)

	var foot_sp := Control.new()
	foot_sp.custom_minimum_size = Vector2(54.0, 1.0)
	footer_row.add_child(foot_sp)

	return plaque


func add_trauma(amount: float) -> void:
	if fast_ai:
		return
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _flash_portrait(smat: ShaderMaterial) -> void:
	if smat == null or fast_ai or not is_inside_tree():
		return
	smat.set_shader_parameter("hit_flash", 1.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: smat.set_shader_parameter("hit_flash", v), 1.0, 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _spawn_popup(anchor_ctrl: Control, text: String, col: Color, font_sz: int = 20, offset: Vector2 = Vector2.ZERO) -> void:
	if fast_ai or fx_layer == null or anchor_ctrl == null or not is_inside_tree():
		return
	var r: Rect2 = anchor_ctrl.get_global_rect()
	if r.size.x <= 1.0:
		return
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.05, 0.07, 0.12, 0.90), col, 2, 7, 5))
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(lbl)
	fx_layer.add_child(pill)

	var start_pos: Vector2 = r.position + Vector2(r.size.x * 0.5 - 42.0, r.size.y * 0.15) + offset
	var vp_sz: Vector2 = get_viewport_rect().size
	start_pos.x = clampf(start_pos.x, 16.0, maxf(16.0, vp_sz.x - 160.0))
	start_pos.y = clampf(start_pos.y, 16.0, maxf(16.0, vp_sz.y - 80.0))
	pill.position = start_pos
	pill.scale = Vector2(0.75, 0.75)

	var tw: Tween = pill.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "position:y", maxf(8.0, start_pos.y - 38.0), 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 0.0, 0.32).set_delay(0.46)
	tw.chain().tween_callback(pill.queue_free)


func trigger_hit_stop(duration: float = 0.055, slow: float = 0.08) -> void:
	if fast_ai or DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_hit_stop_id += 1
	var my_id: int = _hit_stop_id
	Engine.time_scale = slow
	await get_tree().create_timer(duration, true, false, true).timeout
	if my_id == _hit_stop_id:
		Engine.time_scale = 1.0


func _update_arena_hero_ambience() -> void:
	if engine == null or engine.players.size() < 2:
		return
	var h_col: Color = engine.players[HUMAN_IDX].hero.accent_color
	var r_col: Color = engine.players[AI_IDX].hero.accent_color
	if _arena_embers_human != null:
		_arena_embers_human.color = Color(h_col.r, h_col.g, h_col.b, 0.24)
	if _arena_embers_rival != null:
		_arena_embers_rival.color = Color(r_col.r, r_col.g, r_col.b, 0.22)


func _refresh_rival_hand(rival: PlayerState) -> void:
	if rival_hand_box == null:
		return
	_clear_children(rival_hand_box)
	var n: int = rival.hand.size()
	var accent: Color = rival.hero.accent_color
	for i: int in range(n):
		var back := PanelContainer.new()
		back.custom_minimum_size = Vector2(28.0, 34.0)
		back.pivot_offset = Vector2(14.0, 17.0)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := DuelTheme.make_box(Color("#12192b"), accent.darkened(0.18), 1, 5, 2)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		sb.shadow_size = 3
		back.add_theme_stylebox_override("panel", sb)
		var inner := Label.new()
		inner.text = "●"
		inner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		inner.add_theme_font_size_override("font_size", 11)
		inner.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.55))
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(inner)
		if n > 1:
			var t: float = (float(i) / float(n - 1)) * 2.0 - 1.0
			back.rotation = deg_to_rad(-t * minf(5.5, 1.8 * float(n - 1)))
		rival_hand_box.add_child(back)
	if rival.chamber != null:
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(16.0, 1.0)
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rival_hand_box.add_child(spacer)
		var ch_back := PanelContainer.new()
		ch_back.custom_minimum_size = Vector2(36.0, 34.0)
		_wire_hud_tooltip(ch_back, "Rival Chamber", "1 hidden card set in Chamber. Your rival can play it on their turn or flip it as a Counter when Guarding.", DuelTheme.ACCENT_GOLD)
		ch_back.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#1d1a10"), DuelTheme.ACCENT_GOLD.darkened(0.12), 1, 5, 2))
		var ch_lbl := Label.new()
		ch_lbl.text = "CHM"
		ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ch_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ch_lbl.add_theme_font_size_override("font_size", 10)
		ch_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		ch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ch_back.add_child(ch_lbl)
		rival_hand_box.add_child(ch_back)


func _play_vs_intro_banner() -> void:
	if fast_ai or is_tutorial_match or DisplayServer.get_name() == "headless" or fx_layer == null or not is_inside_tree():
		return
	if engine == null or engine.players.size() < 2:
		return
	var human_h: HeroDef = engine.players[HUMAN_IDX].hero
	var rival_h: HeroDef = engine.players[AI_IDX].hero
	var vp_sz: Vector2 = get_viewport_rect().size
	if vp_sz.x < 200.0:
		return

	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.custom_minimum_size = Vector2(minf(620.0, vp_sz.x - 48.0), 116.0)
	var b_sb := DuelTheme.make_box(Color(0.05, 0.08, 0.15, 0.94), DuelTheme.ACCENT_GOLD, 2, 14, 14)
	b_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.65)
	b_sb.shadow_size = 18
	banner.add_theme_stylebox_override("panel", b_sb)
	fx_layer.add_child(banner)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(hbox)

	var disp_f: Font = DuelTheme.get_display_font()

	# Left Hero (Human)
	var l_row := HBoxContainer.new()
	l_row.add_theme_constant_override("separation", 10)
	l_row.alignment = BoxContainer.ALIGNMENT_CENTER
	l_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(l_row)
	var l_port: Dictionary = _make_framed_portrait(Vector2(72, 72), human_h.accent_color, false)
	var l_tex: TextureRect = l_port["tex"] as TextureRect
	l_tex.texture = CardWidget.get_card_art_texture(human_h.portrait_path)
	l_row.add_child(l_port["box"] as Control)
	var l_col := VBoxContainer.new()
	l_col.alignment = BoxContainer.ALIGNMENT_CENTER
	l_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l_name := Label.new()
	l_name.text = human_h.display_name.to_upper()
	if disp_f != null:
		l_name.add_theme_font_override("font", disp_f)
	l_name.add_theme_font_size_override("font_size", 22)
	l_name.add_theme_color_override("font_color", human_h.accent_color.lightened(0.25))
	l_col.add_child(l_name)
	var l_sub := Label.new()
	l_sub.text = human_h.subtitle
	l_sub.add_theme_font_size_override("font_size", 15)
	l_sub.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	l_col.add_child(l_sub)
	l_row.add_child(l_col)

	# Center VS
	var vs_lbl := Label.new()
	vs_lbl.text = "VS"
	if disp_f != null:
		vs_lbl.add_theme_font_override("font", disp_f)
	vs_lbl.add_theme_font_size_override("font_size", 32)
	vs_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	vs_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(vs_lbl)

	# Right Hero (Rival)
	var r_row := HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 10)
	r_row.alignment = BoxContainer.ALIGNMENT_CENTER
	r_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(r_row)
	var r_col := VBoxContainer.new()
	r_col.alignment = BoxContainer.ALIGNMENT_CENTER
	r_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_name := Label.new()
	r_name.text = rival_h.display_name.to_upper()
	r_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if disp_f != null:
		r_name.add_theme_font_override("font", disp_f)
	r_name.add_theme_font_size_override("font_size", 22)
	r_name.add_theme_color_override("font_color", rival_h.accent_color.lightened(0.25))
	r_col.add_child(r_name)
	var r_sub := Label.new()
	r_sub.text = rival_h.subtitle
	r_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r_sub.add_theme_font_size_override("font_size", 15)
	r_sub.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	r_col.add_child(r_sub)
	r_row.add_child(r_col)
	var r_port: Dictionary = _make_framed_portrait(Vector2(72, 72), rival_h.accent_color, false)
	var r_tex: TextureRect = r_port["tex"] as TextureRect
	r_tex.texture = CardWidget.get_card_art_texture(rival_h.portrait_path)
	r_row.add_child(r_port["box"] as Control)

	var b_w: float = banner.custom_minimum_size.x
	var b_h: float = banner.custom_minimum_size.y
	banner.position = Vector2((vp_sz.x - b_w) * 0.5, (vp_sz.y - b_h) * 0.42)
	banner.pivot_offset = Vector2(b_w * 0.5, b_h * 0.5)
	banner.scale = Vector2(0.86, 0.86)
	banner.modulate.a = 0.0

	var tw := banner.create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(banner, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.55)
	tw.chain().set_parallel(true)
	tw.tween_property(banner, "scale", Vector2(1.06, 0.92), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(banner, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(banner.queue_free)


func _spawn_phase_ribbon(title: String, col: Color) -> void:
	if fast_ai or DisplayServer.get_name() == "headless" or fx_layer == null or not is_inside_tree():
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	if vp_sz.x < 200.0:
		return
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_w: float = 280.0
	var r_h: float = 44.0
	ribbon.custom_minimum_size = Vector2(r_w, r_h)
	var r_sb := DuelTheme.make_box(Color(0.05, 0.08, 0.15, 0.92), col, 2, 10, 6)
	r_sb.shadow_color = Color(col.r, col.g, col.b, 0.35)
	r_sb.shadow_size = 10
	ribbon.add_theme_stylebox_override("panel", r_sb)
	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", col.lightened(0.25))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(lbl)
	fx_layer.add_child(ribbon)

	var target_x: float = (vp_sz.x - r_w) * 0.5
	var y_pos: float = vp_sz.y * 0.27
	ribbon.position = Vector2(target_x - 70.0, y_pos)
	ribbon.modulate.a = 0.0
	var tw := ribbon.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ribbon, "position:x", target_x, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ribbon, "modulate:a", 1.0, 0.14)
	tw.chain().tween_interval(0.32)
	tw.chain().set_parallel(true)
	tw.tween_property(ribbon, "position:x", target_x + 70.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(ribbon, "modulate:a", 0.0, 0.20)
	tw.chain().tween_callback(ribbon.queue_free)


func _spawn_style_hit_burst(anchor_ctrl: Control, style_col: Color, dmg: int) -> void:
	if fast_ai or DisplayServer.get_name() == "headless" or fx_layer == null or anchor_ctrl == null or not is_inside_tree():
		return
	var r: Rect2 = anchor_ctrl.get_global_rect()
	if r.size.x <= 1.0:
		return
	var center: Vector2 = r.position + r.size * 0.5

	# Radial Syndicate spark burst
	var burst := CPUParticles2D.new()
	burst.position = center
	burst.emitting = true
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = clampi(14 + dmg * 4, 16, 36)
	burst.lifetime = 0.42
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 90.0)
	burst.initial_velocity_min = 75.0
	burst.initial_velocity_max = 185.0 + float(dmg) * 14.0
	burst.scale_amount_min = 3.0
	burst.scale_amount_max = 6.5
	burst.color = style_col.lightened(0.25)
	fx_layer.add_child(burst)

	# Expanding Syndicate impact ring
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.custom_minimum_size = Vector2(44.0, 44.0)
	ring.size = Vector2(44.0, 44.0)
	ring.pivot_offset = Vector2(22.0, 22.0)
	ring.position = center - Vector2(22.0, 22.0)
	var ring_sb := StyleBoxFlat.new()
	ring_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ring_sb.border_color = style_col.lightened(0.30)
	ring_sb.set_border_width_all(3)
	ring_sb.set_corner_radius_all(22)
	ring.add_theme_stylebox_override("panel", ring_sb)
	fx_layer.add_child(ring)

	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(2.4, 2.4), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(ring.queue_free)

	var cleanup := get_tree().create_timer(0.55)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free()
	)


func _emit_state_juice() -> void:
	if engine.players.size() < 2:
		return
	var human: PlayerState = engine.players[HUMAN_IDX]
	var rival: PlayerState = engine.players[AI_IDX]

	if not _juice_initialized:
		_juice_initialized = true
		_prev_hp = [human.hp, rival.hp]
		_prev_shield = [human.shield, rival.shield]
		_prev_human_charge = human.total_charge()
		_prev_phase = engine.phase
		_prev_defender_idx = int(engine.combat_ctx.get("defender_idx", -1)) if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD else -1
		_prev_turn_number = engine.turn_number
		return

	var h_dmg: int = _prev_hp[0] - human.hp
	var r_dmg: int = _prev_hp[1] - rival.hp
	var h_heal: int = human.hp - _prev_hp[0]
	var r_heal: int = rival.hp - _prev_hp[1]
	var h_sh_gain: int = human.shield - _prev_shield[0]
	var r_sh_gain: int = rival.shield - _prev_shield[1]
	var h_sh_broke: bool = (_prev_shield[0] > 0 and human.shield == 0 and h_dmg >= 0 and _prev_phase == DuelTypes.TurnPhase.COMBAT_GUARD)
	var r_sh_broke: bool = (_prev_shield[1] > 0 and rival.shield == 0 and r_dmg >= 0 and _prev_phase == DuelTypes.TurnPhase.COMBAT_GUARD)
	var chg_gain: int = human.total_charge() - _prev_human_charge

	if engine.turn_number != _prev_turn_number:
		_stat_turn_dmg_cur = 0
	if engine.turn_number != _prev_turn_number and engine.active_player == HUMAN_IDX and engine.winner == -1:
		DuelAudio.play(&"turn_start", 0.0, 0.0)
		_spawn_phase_ribbon("YOUR TURN", DuelTheme.ACCENT_GOLD)

	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and _prev_phase != DuelTypes.TurnPhase.COMBAT_GUARD:
		DuelAudio.play(&"attack_swing", 0.0, 0.06)
		var atk_c: CardInstance = engine.combat_ctx.get("attack_card", null) as CardInstance
		var atk_idx: int = int(engine.combat_ctx.get("attacker_idx", -1))
		if atk_c != null:
			_last_combat_style_col = DuelTypes.style_color(atk_c.def.style)
		elif atk_idx >= 0 and atk_idx < engine.players.size():
			_last_combat_style_col = engine.players[atk_idx].hero.accent_color
		if int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX and engine.winner == -1:
			_spawn_phase_ribbon("DEFEND!", Color("#fb923c"))

	var max_dmg: int = maxi(h_dmg, r_dmg)
	if h_dmg > 0:
		_stat_damage_taken += h_dmg
		_flash_portrait(player_portrait_mat)
		_spawn_popup(player_portrait_box, "-%d HP" % h_dmg, Color("#ff4d6d"), 22, Vector2(24.0, -14.0))
		_spawn_style_hit_burst(player_portrait_box, _last_combat_style_col, h_dmg)
		add_trauma(0.72 if h_dmg >= 6 else (0.44 if h_dmg >= 3 else 0.24))
	elif h_heal > 0:
		_spawn_popup(player_portrait_box, "+%d HP" % h_heal, DuelTheme.ACCENT_PLAYABLE, 19, Vector2(24.0, -12.0))

	if r_dmg > 0:
		_stat_damage_dealt += r_dmg
		_stat_turn_dmg_cur += r_dmg
		_stat_biggest_turn_dmg = maxi(_stat_biggest_turn_dmg, _stat_turn_dmg_cur)
		_flash_portrait(opp_portrait_mat)
		_spawn_popup(opp_portrait_box, "-%d HP" % r_dmg, Color("#ff4d6d"), 22, Vector2(24.0, 12.0))
		_spawn_style_hit_burst(opp_portrait_box, _last_combat_style_col, r_dmg)
		add_trauma(0.68 if r_dmg >= 6 else (0.40 if r_dmg >= 3 else 0.20))
	elif r_heal > 0:
		_spawn_popup(opp_portrait_box, "+%d HP" % r_heal, DuelTheme.ACCENT_PLAYABLE, 19, Vector2(24.0, 12.0))

	DuelAudio.set_ambient_tension(1.0 if mini(human.hp, rival.hp) <= 8 else 0.0)

	if max_dmg > 0:
		DuelAudio.play(&"hit_impact", 0.0, 0.06)
		if max_dmg >= 3:
			trigger_hit_stop(0.065 if max_dmg >= 5 else 0.04, 0.08)

	if h_sh_broke or r_sh_broke:
		DuelAudio.play(&"shield_break", 0.0, 0.05)

	# Full-block feedback when exiting COMBAT_GUARD with 0 HP lost by defender
	if _prev_phase == DuelTypes.TurnPhase.COMBAT_GUARD and engine.phase != DuelTypes.TurnPhase.COMBAT_GUARD:
		if _prev_defender_idx == HUMAN_IDX and h_dmg <= 0:
			_stat_full_blocks += 1
			_spawn_popup(player_portrait_box, "BLOCKED!", DuelTheme.ACCENT_GUARD, 19, Vector2(28.0, -14.0))
			DuelAudio.play(&"shield_block", 0.0, 0.05)
			add_trauma(0.14)
		elif _prev_defender_idx == AI_IDX and r_dmg <= 0:
			_spawn_popup(opp_portrait_box, "BLOCKED!", DuelTheme.ACCENT_GUARD, 19, Vector2(28.0, 12.0))
			DuelAudio.play(&"shield_block", 0.0, 0.05)
			add_trauma(0.14)

	if h_sh_gain > 0:
		_spawn_popup(player_portrait_box, "+%d SHIELD" % h_sh_gain, DuelTheme.ACCENT_GUARD, 17, Vector2(60.0, -8.0))
	if r_sh_gain > 0:
		_spawn_popup(opp_portrait_box, "+%d SHIELD" % r_sh_gain, DuelTheme.ACCENT_GUARD, 17, Vector2(60.0, 14.0))
	if chg_gain > 0:
		_spawn_popup(charge_box, "+%d CHARGE" % chg_gain, DuelTheme.ACCENT_GOLD, 16, Vector2(0.0, -12.0))
		DuelAudio.play(&"channel", 0.0, 0.05)

	_prev_hp = [human.hp, rival.hp]
	_prev_shield = [human.shield, rival.shield]
	_prev_human_charge = human.total_charge()
	_prev_phase = engine.phase
	_prev_defender_idx = int(engine.combat_ctx.get("defender_idx", -1)) if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD else -1
	_prev_turn_number = engine.turn_number


# ---------------------------------------------------------------------------
# RENDERING & EVENT HANDLERS
# ---------------------------------------------------------------------------

func _on_engine_state_changed() -> void:
	_hide_hover_preview()
	if engine.phase != DuelTypes.TurnPhase.COMBAT_GUARD:
		selected_guard_hand_uids.clear()
		selected_guard_chamber = false
	if engine.phase == DuelTypes.TurnPhase.END_CHANNEL_STACK and pending_channel_order_uids.is_empty():
		for c: CardInstance in engine.players[HUMAN_IDX].channel_zone:
			pending_channel_order_uids.append(c.uid)
	elif engine.phase != DuelTypes.TurnPhase.END_CHANNEL_STACK:
		pending_channel_order_uids.clear()

	if engine.phase != DuelTypes.TurnPhase.END_CHAMBER:
		flush_chamber_checked = false

	_refresh_ui()
	_emit_state_juice()
	if engine.winner != -1:
		_show_game_over_modal()
	else:
		_pump_ai_if_needed()


func _on_engine_log_added(entry: String) -> void:
	var linked: String = _linkify_log_entry(entry)
	if log_rich_lbl != null:
		log_rich_lbl.append_text(linked)
	if turn_log_rich_lbl != null:
		if engine.turn_number != _turn_log_turn_number:
			_turn_log_turn_number = engine.turn_number
			turn_log_rich_lbl.clear()
			if turn_log_title_lbl != null:
				turn_log_title_lbl.text = "TURN %d LOG" % engine.turn_number
		turn_log_rich_lbl.append_text(linked)
	if log_toggle_btn != null:
		log_toggle_btn.text = "Log (%d)" % engine.event_log.size()


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _refresh_ui() -> void:
	if engine.players.size() < 2:
		return

	var human: PlayerState = engine.players[HUMAN_IDX]
	var rival: PlayerState = engine.players[AI_IDX]
	var prio: int = engine.get_priority_player()
	_hide_keyword_reminders()

	# 1. Rival Top Bar + Portrait & Backdrop Shaders
	if opp_portrait_tex != null:
		opp_portrait_tex.texture = _get_hero_portrait(rival.hero.id)
	if opp_portrait_box != null:
		opp_portrait_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), rival.hero.accent_color, 2, 7, 2))
	if opp_portrait_mat != null:
		opp_portrait_mat.set_shader_parameter("shield_glow", 1.0 if rival.shield > 0 else 0.0)

	if player_portrait_tex != null:
		player_portrait_tex.texture = _get_hero_portrait(human.hero.id)
	if player_portrait_box != null:
		player_portrait_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b0f19"), human.hero.accent_color, 2, 7, 2))
	if player_portrait_mat != null:
		player_portrait_mat.set_shader_parameter("shield_glow", 1.0 if human.shield > 0 else 0.0)

	if arena_backdrop_mat != null:
		arena_backdrop_mat.set_shader_parameter("top_accent", rival.hero.accent_color)
		arena_backdrop_mat.set_shader_parameter("bottom_accent", human.hero.accent_color)

	var g_prefix: String = ("👑 %d/%d  " % [gauntlet_stage + 1, maxi(1, gauntlet_rivals.size())]) if is_gauntlet_run else ""
	top_status_lbl.text = g_prefix + rival.hero.display_name + ("  ●" if prio == AI_IDX and engine.winner == -1 else "")
	top_status_lbl.add_theme_color_override("font_color", rival.hero.accent_color.lightened(0.25))
	if opp_deck_lbl != null:
		opp_deck_lbl.text = "·  Deck %d" % rival.deck.size()
	_update_hp_and_shield_cluster(
		opp_hp_bar, opp_hp_val_lbl, opp_shield_badge, opp_shield_lbl,
		rival.hp, rival.max_hp, rival.shield
	)
	var rival_has_brawl: bool = (rival.hero.primary_style == DuelTypes.Style.BRAWL or rival.hero.secondary_style == DuelTypes.Style.BRAWL)
	if opp_status_pill != null:
		if rival.took_hp_damage_since_last_turn and rival_has_brawl:
			opp_status_pill.visible = true
			opp_status_lbl.text = "REVENGE"
		else:
			opp_status_pill.visible = false

	# Mirrored Rival Resource Strip: [Signature Medallion] [Action Gem] [Charge Core Rail] [Turn Badge]
	_clear_children(opp_pills_box)
	var opp_disp_f: Font = DuelTheme.get_display_font()

	# 1. Rival Signature Medallion (mirrors Player Signature button + hover preview!)
	var r_accent: Color = rival.hero.accent_color
	var r_sig_cost: int = rival.get_signature_cost()
	var r_can_sig: bool = engine.can_activate_signature(AI_IDX)
	var r_sig_cost_str: String = "FREE" if r_sig_cost == 0 else ("●%d" % r_sig_cost)
	var r_sig_pill := PanelContainer.new()
	r_sig_pill.custom_minimum_size = Vector2(0.0, 40.0)
	r_sig_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_sig_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	r_sig_pill.mouse_default_cursor_shape = Control.CURSOR_HELP
	r_sig_pill.mouse_entered.connect(func() -> void: _show_signature_hover_preview(AI_IDX, r_sig_pill))
	r_sig_pill.mouse_exited.connect(_hide_signature_hover_preview)
	if r_can_sig:
		r_sig_pill.add_theme_stylebox_override(
			"panel",
			DuelTheme.make_beveled_box(
				r_accent.darkened(0.68),
				r_accent.lightened(0.15),
				3, 18, 12, 4,
				Color(r_accent.r, r_accent.g, r_accent.b, 0.36), 7
			)
		)
	else:
		r_sig_pill.add_theme_stylebox_override(
			"panel",
			DuelTheme.make_beveled_box(Color("#121724"), Color("#26324a"), 2, 18, 12, 4)
		)
	var r_sig_h := HBoxContainer.new()
	r_sig_h.alignment = BoxContainer.ALIGNMENT_CENTER
	r_sig_h.add_theme_constant_override("separation", 6)
	r_sig_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_sig_pill.add_child(r_sig_h)
	var r_sig_ico := TextureRect.new()
	r_sig_ico.texture = DuelIcon.get_kind_texture(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD if r_can_sig else Color("#64748b"), 15)
	r_sig_ico.custom_minimum_size = Vector2(15, 15)
	r_sig_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_sig_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_sig_h.add_child(r_sig_ico)
	var r_sig_lbl := Label.new()
	r_sig_lbl.text = ("%s  ✓" % rival.hero.signature_name.to_upper()) if rival.signature_used_this_turn else ("%s  [%s]" % [rival.hero.signature_name.to_upper(), r_sig_cost_str])
	if opp_disp_f != null:
		r_sig_lbl.add_theme_font_override("font", opp_disp_f)
	r_sig_lbl.add_theme_font_size_override("font_size", 14)
	r_sig_lbl.add_theme_color_override("font_color", Color("#fffbeb") if r_can_sig else Color("#64748b"))
	r_sig_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_sig_h.add_child(r_sig_lbl)
	opp_pills_box.add_child(r_sig_pill)

	# 2. Rival Action Gem (mirrors Player Action Gem)
	var r_has_act: bool = (rival.actions_remaining > 0 and engine.active_player == AI_IDX)
	var r_act_pill := PanelContainer.new()
	r_act_pill.custom_minimum_size = Vector2(58.0, 40.0)
	r_act_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wire_hud_tooltip(r_act_pill, "Rival Actions", "Actions your rival has left this turn. Non-Chain cards spend 1 Action.", DuelTheme.ACCENT_PLAYABLE)
	r_act_pill.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_beveled_box(
			Color("#0e3f2f") if r_has_act else Color("#121724"),
			Color("#34d399") if r_has_act else Color("#26324a"),
			3 if r_has_act else 2,
			20, 12, 4,
			Color(0.20, 0.92, 0.65, 0.35) if r_has_act else Color(0, 0, 0, 0),
			7 if r_has_act else 0
		)
	)
	var r_act_lbl := Label.new()
	r_act_lbl.text = "⚡ %d" % rival.actions_remaining
	r_act_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if opp_disp_f != null:
		r_act_lbl.add_theme_font_override("font", opp_disp_f)
	r_act_lbl.add_theme_font_size_override("font_size", 16)
	r_act_lbl.add_theme_color_override("font_color", Color("#a7f3d0") if r_has_act else Color("#64748b"))
	r_act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_act_pill.add_child(r_act_lbl)
	opp_pills_box.add_child(r_act_pill)

	# 3. Rival Charge Core Rail (mirrors Player Charge Core Rail + glowing Style orbs!)
	var r_tot_chg: int = rival.total_charge()
	var r_chg_panel := PanelContainer.new()
	r_chg_panel.custom_minimum_size = Vector2(0.0, 40.0)
	r_chg_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wire_hud_tooltip(r_chg_panel, "Rival Charge (%d)" % r_tot_chg, "Floating Charge your rival has available to pay for cards or Signature this turn.", Color("#38bdf8"))
	r_chg_panel.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_pill_box(
			Color("#0d1526") if r_tot_chg > 0 else Color("#0c101c"),
			Color("#38bdf8").darkened(0.25) if r_tot_chg > 0 else Color("#24304a"),
			2 if r_tot_chg > 0 else 1, 20, 12, 4
		)
	)
	var r_chg_h := HBoxContainer.new()
	r_chg_h.alignment = BoxContainer.ALIGNMENT_CENTER
	r_chg_h.add_theme_constant_override("separation", 6)
	r_chg_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_chg_panel.add_child(r_chg_h)
	var r_chg_num := Label.new()
	r_chg_num.text = "%d CHG" % r_tot_chg if r_tot_chg == 0 else "%d" % r_tot_chg
	r_chg_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if opp_disp_f != null:
		r_chg_num.add_theme_font_override("font", opp_disp_f)
	r_chg_num.add_theme_font_size_override("font_size", 14 if r_tot_chg == 0 else 16)
	r_chg_num.add_theme_color_override("font_color", Color("#7dd3fc") if r_tot_chg > 0 else Color("#64748b"))
	r_chg_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_chg_h.add_child(r_chg_num)
	for st: DuelTypes.Style in rival.charge_pips:
		var r_orb := PanelContainer.new()
		var r_scol: Color = DuelTypes.style_color(st)
		r_orb.custom_minimum_size = Vector2(26, 26)
		r_orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_wire_hud_tooltip(r_orb, "%s Charge" % DuelTypes.style_name(st), "1 %s Charge available to pay costs or trigger Sync [%s]." % [DuelTypes.style_name(st), DuelTypes.style_name(st)], r_scol.lightened(0.25))
		var r_orb_sb := DuelTheme.make_box(r_scol.darkened(0.32), r_scol.lightened(0.25), 2, 13, 2)
		r_orb_sb.shadow_color = Color(r_scol.r, r_scol.g, r_scol.b, 0.55)
		r_orb_sb.shadow_size = 5
		r_orb.add_theme_stylebox_override("panel", r_orb_sb)
		var r_orb_c := CenterContainer.new()
		r_orb_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r_orb_c.add_child(DuelIcon.make_style(st, 13.0))
		r_orb.add_child(r_orb_c)
		r_chg_h.add_child(r_orb)
	opp_pills_box.add_child(r_chg_panel)

	# 4. Compact Turn Counter Chip
	opp_pills_box.add_child(_make_hud_chip(
		"T%d" % engine.turn_number, Color("#26334d"), DuelTheme.TEXT_MUTED,
		"Current match turn number."
	))
	opp_scrap_btn.text = "Scrap (%d)" % rival.scrap.size()
	log_toggle_btn.text = "Log (%d)" % engine.event_log.size()

	# 2. Player Bottom HUD
	player_hero_lbl.text = human.hero.display_name
	player_hero_lbl.add_theme_color_override("font_color", human.hero.accent_color.lightened(0.25))
	player_deck_lbl.text = "·  Deck %d" % human.deck.size()
	_update_hp_and_shield_cluster(
		player_hp_bar, player_hp_val_lbl, player_shield_badge, player_shield_lbl,
		human.hp, human.max_hp, human.shield
	)
	var human_has_brawl: bool = (human.hero.primary_style == DuelTypes.Style.BRAWL or human.hero.secondary_style == DuelTypes.Style.BRAWL)
	if human.took_hp_damage_since_last_turn and human_has_brawl:
		player_status_pill.visible = true
		player_status_lbl.text = "REVENGE"
	else:
		player_status_pill.visible = false

	var can_sig: bool = engine.can_activate_signature(HUMAN_IDX)
	var eff_sig_cost: int = human.get_signature_cost()
	var h_accent: Color = human.hero.accent_color
	var sig_cost_str: String = "FREE" if eff_sig_cost == 0 else ("●%d" % eff_sig_cost)
	sig_btn.text = "%s  [%s]" % [human.hero.signature_name.to_upper(), sig_cost_str]
	if human.signature_used_this_turn:
		sig_btn.text = "%s  ✓" % human.hero.signature_name.to_upper()
	sig_btn.tooltip_text = ""
	sig_btn.disabled = not can_sig
	if can_sig:
		var sig_bg: Color = h_accent.darkened(0.68)
		var sig_hov_bg: Color = h_accent.darkened(0.50)
		var sig_glow := Color(h_accent.r, h_accent.g, h_accent.b, 0.42)
		sig_btn.add_theme_stylebox_override("normal", _make_beveled_btn_box(sig_bg, h_accent.lightened(0.15), 4, 18, 14, 5, sig_glow, 8))
		sig_btn.add_theme_stylebox_override("hover", _make_beveled_btn_box(sig_hov_bg, DuelTheme.ACCENT_GOLD, 4, 18, 14, 5, Color(1.0, 0.82, 0.28, 0.48), 10))
		sig_btn.add_theme_stylebox_override("pressed", _make_beveled_btn_box(sig_bg.darkened(0.2), h_accent, 2, 18, 14, 5))
		sig_btn.add_theme_color_override("font_color", Color("#fffbeb"))
		sig_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	else:
		sig_btn.add_theme_stylebox_override("disabled", _make_beveled_btn_box(Color("#121724"), Color("#26324a"), 2, 18, 14, 5))
		sig_btn.add_theme_stylebox_override("normal", _make_beveled_btn_box(Color("#121724"), Color("#26324a"), 2, 18, 14, 5))
		sig_btn.add_theme_color_override("font_color", Color("#64748b"))
		sig_btn.add_theme_color_override("font_disabled_color", Color("#64748b"))

	var can_undo: bool = engine.can_undo_channel(HUMAN_IDX)
	undo_channel_btn.disabled = not can_undo
	if can_undo:
		var undo_count: int = human.undoable_channels.size()
		var last_rec: Dictionary = human.undoable_channels[undo_count - 1]
		var last_card: CardInstance = human.find_in_channel(int(last_rec.get("card_uid", -1)))
		var last_name: String = last_card.def.display_name if last_card != null else "last card"
		undo_channel_btn.text = "↺ Undo (%d)" % undo_count
		undo_channel_btn.tooltip_text = "Return %s to hand." % last_name
		undo_channel_btn.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#3d2c0d"), DuelTheme.ACCENT_GOLD, 2, 7, 12, 5))
		undo_channel_btn.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#543d12"), Color("#fde047"), 2, 7, 12, 5))
		undo_channel_btn.add_theme_color_override("font_color", Color("#fef3c7"))
	else:
		undo_channel_btn.text = "↺ Undo"
		undo_channel_btn.tooltip_text = "Undo a Channel before playing a card."
		undo_channel_btn.remove_theme_stylebox_override("normal")
		undo_channel_btn.remove_theme_stylebox_override("hover")
		undo_channel_btn.remove_theme_color_override("font_color")
	player_scrap_btn.text = "Scrap (%d)" % human.scrap.size()
	var can_end_turn: bool = (engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX and engine.winner == -1)
	end_turn_btn.disabled = not can_end_turn
	if not can_end_turn:
		end_turn_btn.text = "RIVAL TURN" if (engine.active_player == AI_IDX and engine.winner == -1) else "END TURN"
		end_turn_btn.add_theme_stylebox_override("disabled", _make_beveled_btn_box(Color("#121724"), Color("#26324a"), 2, 10, 14, 5))
		end_turn_btn.add_theme_stylebox_override("normal", _make_beveled_btn_box(Color("#121724"), Color("#26324a"), 2, 10, 14, 5))
		end_turn_btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
	elif human.actions_remaining <= 0:
		# Vivid glowing emerald CTA when out of Actions (Hearthstone / Slay the Spire cue)
		end_turn_btn.text = "END TURN ▸"
		end_turn_btn.add_theme_stylebox_override("normal", _make_beveled_btn_box(Color("#115e45"), Color("#34d399"), 4, 10, 14, 5, Color(0.20, 0.92, 0.65, 0.45), 9))
		end_turn_btn.add_theme_stylebox_override("hover", _make_beveled_btn_box(Color("#167a59"), Color("#6ee7b7"), 4, 10, 14, 5, Color(0.30, 0.98, 0.72, 0.55), 11))
		end_turn_btn.add_theme_stylebox_override("pressed", _make_beveled_btn_box(Color("#0d4734"), Color("#34d399"), 2, 10, 14, 5))
		end_turn_btn.add_theme_color_override("font_color", Color("#ecfdf5"))
		end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	else:
		# Warm brass-amber tactile button when still holding Actions
		end_turn_btn.text = "END TURN"
		end_turn_btn.add_theme_stylebox_override("normal", _make_beveled_btn_box(Color("#2a2214"), Color("#b4832c"), 4, 10, 14, 5))
		end_turn_btn.add_theme_stylebox_override("hover", _make_beveled_btn_box(Color("#3d311a"), DuelTheme.ACCENT_GOLD, 4, 10, 14, 5, Color(1.0, 0.78, 0.22, 0.25), 6))
		end_turn_btn.add_theme_stylebox_override("pressed", _make_beveled_btn_box(Color("#1f190e"), Color("#b4832c"), 2, 10, 14, 5))
		end_turn_btn.add_theme_color_override("font_color", Color("#fde68a"))
		end_turn_btn.add_theme_color_override("font_hover_color", Color.WHITE)

	# Tactile Action Gem + Arcane-Punk Energy Core Rail
	_clear_children(charge_box)
	_hud_charge_orbs.clear()
	var hud_disp_f: Font = DuelTheme.get_display_font()

	var act_pill := PanelContainer.new()
	_hud_act_pill = act_pill
	act_pill.custom_minimum_size = Vector2(58.0, 40.0)
	act_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wire_hud_tooltip(act_pill, "Actions", "Spend 1 Action to play a card or Signature. Cards with ⚡ Chain refund +1 Action.", DuelTheme.ACCENT_PLAYABLE)
	var has_act: bool = (human.actions_remaining > 0 and engine.active_player == HUMAN_IDX)
	act_pill.add_theme_stylebox_override(
		"panel",
		_make_beveled_btn_box(
			Color("#0e3f2f") if has_act else Color("#121724"),
			Color("#34d399") if has_act else Color("#26324a"),
			3 if has_act else 2,
			20,
			12,
			4,
			Color(0.20, 0.92, 0.65, 0.35) if has_act else Color(0, 0, 0, 0),
			7 if has_act else 0
		)
	)
	var act_lbl := Label.new()
	act_lbl.text = "⚡ %d" % human.actions_remaining
	act_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if hud_disp_f != null:
		act_lbl.add_theme_font_override("font", hud_disp_f)
	act_lbl.add_theme_font_size_override("font_size", 16)
	act_lbl.add_theme_color_override("font_color", Color("#a7f3d0") if has_act else Color("#64748b"))
	act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_pill.add_child(act_lbl)
	charge_box.add_child(act_pill)

	# Physical Charge Energy Core Rail (4 glowing sockets, expands if Charge > 4)
	var tot_chg: int = human.total_charge()
	var chg_panel := PanelContainer.new()
	chg_panel.name = "ChargePanel"
	chg_panel.custom_minimum_size = Vector2(0.0, 40.0)
	chg_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wire_hud_tooltip(chg_panel, "Charge (%d)" % tot_chg, "Channel cards from your hand to generate Charge cores and pay card or Signature costs.", Color("#38bdf8"))
	var chg_rail_sb := DuelTheme.make_pill_box(
		Color("#0d1526") if tot_chg > 0 else Color("#0c101c"),
		Color("#38bdf8").darkened(0.25) if tot_chg > 0 else Color("#24304a"),
		2 if tot_chg > 0 else 1,
		20,
		12,
		4
	)
	chg_panel.add_theme_stylebox_override("panel", chg_rail_sb)
	var chg_h := HBoxContainer.new()
	chg_h.alignment = BoxContainer.ALIGNMENT_CENTER
	chg_h.add_theme_constant_override("separation", 6)
	chg_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chg_panel.add_child(chg_h)

	var chg_num := Label.new()
	chg_num.text = "%d CHG" % tot_chg if tot_chg == 0 else "%d" % tot_chg
	chg_num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if hud_disp_f != null:
		chg_num.add_theme_font_override("font", hud_disp_f)
	chg_num.add_theme_font_size_override("font_size", 14 if tot_chg == 0 else 16)
	chg_num.add_theme_color_override("font_color", Color("#7dd3fc") if tot_chg > 0 else Color("#64748b"))
	chg_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chg_h.add_child(chg_num)

	for st: DuelTypes.Style in human.charge_pips:
		var orb := PanelContainer.new()
		var scol: Color = DuelTypes.style_color(st)
		orb.custom_minimum_size = Vector2(26, 26)
		orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_wire_hud_tooltip(orb, "%s Charge" % DuelTypes.style_name(st), "1 %s Charge available to pay costs or trigger Sync [%s]." % [DuelTypes.style_name(st), DuelTypes.style_name(st)], scol.lightened(0.25))
		var orb_sb := DuelTheme.make_box(scol.darkened(0.32), scol.lightened(0.25), 2, 13, 2)
		orb_sb.shadow_color = Color(scol.r, scol.g, scol.b, 0.55)
		orb_sb.shadow_size = 5
		orb.add_theme_stylebox_override("panel", orb_sb)
		var orb_c := CenterContainer.new()
		orb_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		orb_c.add_child(DuelIcon.make_style(st, 13.0))
		orb.add_child(orb_c)
		chg_h.add_child(orb)
		_hud_charge_orbs.append(orb)
	charge_box.add_child(chg_panel)

	if human.next_attack_bonus_power > 0:
		charge_box.add_child(_make_hud_chip("+%d PWR" % human.next_attack_bonus_power, DuelTheme.ACCENT_GOLD, DuelTheme.ACCENT_GOLD))
	if human.techniques_played_this_turn > 0 and human.hero.id == &"lyra":
		charge_box.add_child(_make_hud_chip(
			"WEAVE", Color("#2ec4b6"), Color("#99f6e4"),
			"Spell-Weave Active: You played a Technique this turn — unlocks Spell-Weave bonuses on Hex cards."
		))

	# 3. Center Arena Context
	_refresh_center_arena(human, rival)

	# 4. Player Hand & Chamber
	_refresh_hand_and_chamber(human)
	_refresh_rival_hand(rival)

	# 5. Right Sidebar: Rival Channel Sections + Your Cycle Tracker
	_refresh_rival_channel_tracker(rival)
	_refresh_cycle_tracker(human)
	_refresh_tutorial_overlay()
	_restore_default_focus.call_deferred()


func _commit_pending_channels_to_history(actor_idx: int) -> void:
	if engine == null or actor_idx < 0 or actor_idx >= engine.players.size():
		return
	var actor: PlayerState = engine.players[actor_idx]
	var newly_committed: Array[CardInstance] = []
	var total_chg: int = 0
	var names: Array[String] = []
	for c: CardInstance in actor.channel_zone:
		if not _committed_channel_uids.has(c.uid):
			_committed_channel_uids[c.uid] = true
			newly_committed.append(c)
			total_chg += c.def.charge
			names.append(c.get_title_with_overclock())
	if newly_committed.is_empty():
		return
	var first_c: CardInstance = newly_committed[0]
	var sc: Color = DuelTypes.style_color(first_c.def.style)
	var tile_title: String = first_c.get_title_with_overclock() if newly_committed.size() == 1 else ("Channeled %d Cards" % newly_committed.size())
	_turn_history.append({
		"kind": "channel",
		"actor_idx": actor_idx,
		"title": tile_title,
		"badge": "+%d CHG" % total_chg,
		"badge_col": Color("#67e8f9") if total_chg >= 3 else sc.lightened(0.25),
		"card": first_c,
		"cards": newly_committed,
		"art_path": first_c.def.art_path,
		"accent": sc,
		"summary": "%s Channeled %s (+%d Charge)" % [actor.hero.display_name, ", ".join(names), total_chg],
	})


func _record_turn_history_step() -> void:
	if engine == null or engine.players.size() < 2:
		return
	if engine.turn_number != _turn_history_turn:
		_turn_history.clear()
		_committed_channel_uids.clear()
		_last_combat_commit_uid = -999
		_turn_history_turn = engine.turn_number
		_turn_history_view_idx = -1

	# Commit pending Channels as soon as an Attack locks them in (entering COMBAT_GUARD)
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD:
		var atk_i: int = int(engine.combat_ctx.get("attacker_idx", -1))
		var atk_c: CardInstance = engine.combat_ctx.get("card", null) as CardInstance
		var c_uid: int = atk_c.uid if atk_c != null else (-100 - engine.turn_number)
		if c_uid != _last_combat_commit_uid and atk_i >= 0:
			_last_combat_commit_uid = c_uid
			_commit_pending_channels_to_history(atk_i)

	if engine.last_event.is_empty():
		return
	var ev: Dictionary = engine.last_event
	var seq: int = int(ev.get("seq", -1))
	if seq == _turn_history_last_seq or seq < 0:
		return
	_turn_history_last_seq = seq

	var kind: String = String(ev.get("kind", ""))
	# Never record Channels until a play commits them (so Undo never leaves ghost history!)
	if kind == "channel":
		return

	_turn_history_view_idx = -1 # snap to live on any new committed play

	if kind == "combat_resolved":
		var atk_idx: int = int(ev.get("attacker_idx", 0))
		_commit_pending_channels_to_history(atk_idx)
		var atk_p: PlayerState = engine.players[atk_idx]
		var atk_card: CardInstance = ev.get("atk_card", null) as CardInstance
		var atk_name: String = String(ev.get("attack_name", "Attack"))
		var hp_dmg: int = int(ev.get("hp_damage", 0))
		var badge_txt: String = ("-%d HP" % hp_dmg) if hp_dmg > 0 else "BLOCKED"
		var badge_col: Color = Color("#ff4d6d") if hp_dmg > 0 else DuelTheme.ACCENT_GUARD
		var art_p: String = atk_card.def.art_path if atk_card != null else atk_p.hero.signature_art_path
		var acc_c: Color = DuelTypes.style_color(atk_card.def.style) if atk_card != null else atk_p.hero.accent_color
		_turn_history.append({
			"kind": "combat",
			"actor_idx": atk_idx,
			"title": atk_card.get_title_with_overclock() if atk_card != null else atk_name,
			"badge": badge_txt,
			"badge_col": badge_col,
			"card": atk_card,
			"art_path": art_p,
			"accent": acc_c,
			"summary": "%s (%d PWR) → %s" % [atk_name, int(ev.get("attack_power", 0)), badge_txt],
		})
	elif kind == "technique" or kind == "tech":
		var act_idx: int = int(ev.get("actor_idx", 0))
		_commit_pending_channels_to_history(act_idx)
		var t_card: CardInstance = ev.get("card", null) as CardInstance
		if t_card != null:
			var sc: Color = DuelTypes.style_color(t_card.def.style)
			_turn_history.append({
				"kind": "tech",
				"actor_idx": act_idx,
				"title": t_card.get_title_with_overclock(),
				"badge": "TECH",
				"badge_col": DuelIcon.color_for_card_type(DuelTypes.CardType.TECHNIQUE),
				"card": t_card,
				"art_path": t_card.def.art_path,
				"accent": sc,
				"summary": "%s played %s" % [engine.players[act_idx].hero.display_name, t_card.get_title_with_overclock()],
			})


func _make_carousel_tile(step_num: int, item: Dictionary, target_view_idx: int) -> PanelContainer:
	var acc: Color = item.get("accent", DuelTheme.BORDER_BRASS) as Color
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(128.0, 146.0)
	tile.modulate = Color(1.0, 1.0, 1.0, 0.80)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.07, 0.10, 0.17, 0.92), acc.darkened(0.15), 2, 10, 6))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)
	var step_lbl := Label.new()
	step_lbl.text = "#%d" % step_num
	step_lbl.add_theme_font_size_override("font_size", 13)
	step_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(step_lbl)
	var b_lbl := Label.new()
	b_lbl.text = String(item.get("badge", ""))
	b_lbl.add_theme_font_size_override("font_size", 13)
	b_lbl.add_theme_color_override("font_color", item.get("badge_col", DuelTheme.ACCENT_GOLD) as Color)
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(b_lbl)

	var art_p := PanelContainer.new()
	art_p.custom_minimum_size = Vector2(0.0, 64.0)
	art_p.clip_contents = true
	art_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_p.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0a0e18"), acc.darkened(0.25), 1, 5, 0))
	var art_tex: Texture2D = CardWidget.get_card_art_texture(String(item.get("art_path", "")))
	if art_tex != null:
		var tr := TextureRect.new()
		tr.texture = art_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(110.0, 64.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_p.add_child(tr)
	vb.add_child(art_p)

	var title_l := Label.new()
	title_l.text = String(item.get("title", ""))
	title_l.clip_text = true
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.add_theme_font_size_override("font_size", 14)
	title_l.add_theme_color_override("font_color", Color.WHITE)
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title_l)

	var actor_idx: int = int(item.get("actor_idx", 0))
	var actor_l := Label.new()
	actor_l.text = engine.players[actor_idx].hero.display_name if actor_idx < engine.players.size() else ""
	actor_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actor_l.add_theme_font_size_override("font_size", 13)
	actor_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	actor_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(actor_l)

	var ci: CardInstance = item.get("card", null) as CardInstance
	tile.mouse_entered.connect(func() -> void:
		tile.modulate = Color.WHITE
		if ci != null:
			_show_hover_preview_for_instance(ci)
	)
	tile.mouse_exited.connect(func() -> void:
		tile.modulate = Color(1.0, 1.0, 1.0, 0.80)
		_hide_hover_preview()
	)
	tile.gui_input.connect(func(ev_in: InputEvent) -> void:
		if ev_in is InputEventMouseButton and (ev_in as InputEventMouseButton).pressed and (ev_in as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_set_turn_history_view(target_view_idx)
	)
	return tile


func _set_turn_history_view(new_idx: int) -> void:
	_hide_hover_preview()
	if _turn_history.is_empty():
		_turn_history_view_idx = -1
	elif new_idx < 0 or new_idx >= _turn_history.size():
		_turn_history_view_idx = -1
	else:
		_turn_history_view_idx = new_idx
	DuelAudio.play(&"ui_click", 0.0, 0.04)
	_refresh_center_arena(engine.players[HUMAN_IDX], engine.players[AI_IDX])


func _refresh_turn_carousel() -> void:
	if turn_carousel_left_box == null or turn_carousel_right_box == null:
		return
	_clear_children(turn_carousel_left_box)
	_clear_children(turn_carousel_right_box)
	if _turn_history.is_empty() or engine.winner != -1:
		return
	if arena_panel_ref != null and arena_panel_ref.size.x > 1.0 and arena_panel_ref.size.x < 820.0:
		return

	var total: int = _turn_history.size()
	var is_live: bool = (_turn_history_view_idx < 0)
	# When Live during COMBAT_GUARD, the current attack isn't in _turn_history yet, so previous is total - 1.
	# When Live during MAIN, the latest event IS already shown in center, so previous is total - 2 (or total - 1 if center is idle).
	var in_combat: bool = (engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD)
	var prev_idx: int
	var next_idx: int = -1
	if is_live:
		prev_idx = (total - 1) if in_combat else (total - 2 if total >= 2 else (0 if engine.active_player == HUMAN_IDX and total == 1 and String(_turn_history[0].get("kind", "")) == "channel" else -1))
	else:
		prev_idx = _turn_history_view_idx - 1
		next_idx = _turn_history_view_idx + 1 # if == total, means Live!

	if prev_idx >= 0 and prev_idx < total:
		var prev_btn := Button.new()
		prev_btn.text = "◀"
		prev_btn.custom_minimum_size = Vector2(36.0, 66.0)
		prev_btn.add_theme_font_size_override("font_size", 18)
		DuelTheme.style_action_button(prev_btn, &"neutral", true, 10, 6, 6)
		prev_btn.pressed.connect(func() -> void: _set_turn_history_view(prev_idx))
		turn_carousel_left_box.add_child(prev_btn)
		turn_carousel_left_box.add_child(_make_carousel_tile(prev_idx + 1, _turn_history[prev_idx], prev_idx))

	if not is_live:
		if next_idx >= 0 and next_idx < total:
			turn_carousel_right_box.add_child(_make_carousel_tile(next_idx + 1, _turn_history[next_idx], next_idx))
		var next_btn := Button.new()
		next_btn.text = "▶"
		next_btn.custom_minimum_size = Vector2(36.0, 66.0)
		next_btn.add_theme_font_size_override("font_size", 18)
		DuelTheme.style_action_button(next_btn, &"accent" if next_idx >= total else &"neutral", true, 10, 6, 6)
		next_btn.pressed.connect(func() -> void: _set_turn_history_view(-1 if next_idx >= total else next_idx))
		turn_carousel_right_box.add_child(next_btn)


func _render_turn_history_view() -> void:
	var item: Dictionary = _turn_history[_turn_history_view_idx]
	phase_banner_lbl.text = "TURN %d HISTORY  #%d / %d  —  %s" % [
		engine.turn_number,
		_turn_history_view_idx + 1,
		_turn_history.size(),
		String(item.get("summary", ""))
	]
	var cards_to_show: Array[CardInstance] = []
	if item.has("cards") and item["cards"] is Array:
		for c_v: Variant in item["cards"]:
			if c_v is CardInstance:
				cards_to_show.append(c_v as CardInstance)
	else:
		var ci: CardInstance = item.get("card", null) as CardInstance
		if ci != null:
			cards_to_show.append(ci)

	if not cards_to_show.is_empty():
		var hrow := HBoxContainer.new()
		hrow.alignment = BoxContainer.ALIGNMENT_CENTER
		hrow.add_theme_constant_override("separation", 14)
		arena_detail_box.add_child(hrow)

		var actor_idx: int = int(item.get("actor_idx", 0))
		if actor_idx >= 0 and actor_idx < engine.players.size():
			var act_p: PlayerState = engine.players[actor_idx]
			var hport: Dictionary = _make_framed_portrait(Vector2(64, 64), act_p.hero.accent_color, false)
			(hport["tex"] as TextureRect).texture = _get_hero_portrait(act_p.hero.id)
			(hport["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hrow.add_child(hport["box"] as PanelContainer)

		for card_item: CardInstance in cards_to_show:
			var hcw := CardWidget.new()
			hcw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			hcw.setup(card_item, card_item.get_base_cost(), false, false, false, false, false, false, 1.0, false)
			_wire_card_hover(hcw, card_item)
			hrow.add_child(hcw)
	var live_btn := Button.new()
	live_btn.text = "Return to Live ▶"
	DuelTheme.style_action_button(live_btn, &"accent", true, 10, 16, 6)
	live_btn.pressed.connect(func() -> void: _set_turn_history_view(-1))
	arena_action_row.add_child(live_btn)


func _refresh_center_arena(human: PlayerState, rival: PlayerState) -> void:
	_record_turn_history_step()
	_clear_children(arena_detail_box)
	_clear_children(arena_action_row)

	if engine.winner != -1:
		phase_banner_lbl.text = engine.win_reason
		_refresh_turn_carousel()
		return

	if _turn_history_view_idx >= 0 and _turn_history_view_idx < _turn_history.size():
		_render_turn_history_view()
		_refresh_turn_carousel()
		return

	_refresh_turn_carousel()

	match engine.phase:
		DuelTypes.TurnPhase.MAIN:
			var showed_spotlight: bool = _render_last_event_spotlight(human, rival)
			if engine.active_player == HUMAN_IDX:
				if not showed_spotlight:
					phase_banner_lbl.text = "YOUR TURN"
					var hint_lbl := Label.new()
					hint_lbl.text = "Drag a card up to Play or Channel — or click its buttons below"
					hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					hint_lbl.add_theme_font_size_override("font_size", 16)
					hint_lbl.add_theme_color_override("font_color", Color("#7e92b5"))
					arena_detail_box.add_child(hint_lbl)
			else:
				if not showed_spotlight:
					phase_banner_lbl.text = "%s'S TURN" % rival.hero.display_name.to_upper()

		DuelTypes.TurnPhase.COMBAT_GUARD:
			var atk_name: String = String(engine.combat_ctx.get("attack_name", "Attack"))
			var atk_pwr: int = int(engine.combat_ctx.get("attack_power", 0))
			var on_hit_txt: String = String(engine.combat_ctx.get("on_hit_summary", ""))
			var ignore_sh: bool = bool(engine.combat_ctx.get("ignore_shield", false))
			var atk_card: CardInstance = engine.combat_ctx.get("card", null) as CardInstance
			var atk_idx: int = int(engine.combat_ctx.get("attacker_idx", 0))
			var def_idx: int = int(engine.combat_ctx.get("defender_idx", 1))
			var atk_p: PlayerState = engine.players[atk_idx]
			var def_p: PlayerState = engine.players[def_idx]

			# Visual Combat Clash Row: Attacker Portrait -> Attack Card / Signature Plaque -> Staged Guard & Shield -> Defender Portrait
			var clash_row := HBoxContainer.new()
			clash_row.alignment = BoxContainer.ALIGNMENT_CENTER
			clash_row.add_theme_constant_override("separation", 14)
			arena_detail_box.add_child(clash_row)

			clash_row.add_child(_make_arena_hero_badge(atk_p, false))

			var sword_lbl := Label.new()
			sword_lbl.text = "%d PWR ▶" % atk_pwr
			sword_lbl.add_theme_font_size_override("font_size", 18)
			sword_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
			clash_row.add_child(sword_lbl)

			if atk_card != null:
				var atk_cw := CardWidget.new()
				atk_cw.setup(atk_card, engine.get_card_effective_cost(atk_idx, atk_card), false, false, false, false, false, false, 0.84, false, atk_pwr)
				_wire_card_hover(atk_cw, atk_card)
				var do_lunge: bool = (not fast_ai and _last_animated_combat_card_uid != atk_card.uid)
				if do_lunge:
					_last_animated_combat_card_uid = atk_card.uid
				clash_row.add_child(_wrap_animated_slot(atk_cw, atk_cw.custom_minimum_size, Vector2(-34.0, 0.0), Vector2(14.0, 0.0), do_lunge))
			else:
				var sig_plaque: PanelContainer = _make_signature_plaque(atk_p.hero, atk_name, atk_pwr, Vector2(210, 300))
				clash_row.add_child(_wrap_animated_slot(sig_plaque, sig_plaque.custom_minimum_size, Vector2(-30.0, 0.0), Vector2(12.0, 0.0), not fast_ai))

			var vs_lbl := Label.new()
			vs_lbl.text = "▶"
			vs_lbl.add_theme_font_size_override("font_size", 18)
			vs_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
			clash_row.add_child(vs_lbl)

			if def_idx == HUMAN_IDX:
				# Staged Guard Zone right next to the Attacking Card!
				var sel_guard: int = _compute_selected_guard_total(human)
				var eff_shield: int = 0 if ignore_sh else human.shield
				var net_dmg: int = maxi(0, maxi(0, atk_pwr - sel_guard) - eff_shield)

				var staged_items: Array[Dictionary] = []
				for g_uid: int in selected_guard_hand_uids:
					var gc: CardInstance = human.find_in_hand(g_uid)
					if gc != null:
						staged_items.append({"card": gc, "from_chamber": false})
				if selected_guard_chamber and human.chamber != null:
					staged_items.append({"card": human.chamber, "from_chamber": true})

				var guard_stage_box := PanelContainer.new()
				guard_stage_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				var has_defense: bool = (not staged_items.is_empty() or eff_shield > 0)
				guard_stage_box.add_theme_stylebox_override(
					"panel",
					DuelTheme.make_box(
						Color("#0b1528") if has_defense else Color("#091120"),
						DuelTheme.ACCENT_GUARD if has_defense else Color("#2b456d"),
						2,
						10,
						8
					)
				)
				var stage_vb := VBoxContainer.new()
				stage_vb.alignment = BoxContainer.ALIGNMENT_CENTER
				stage_vb.add_theme_constant_override("separation", 6)
				guard_stage_box.add_child(stage_vb)

				var stage_hdr := Label.new()
				var tot_block: int = sel_guard + eff_shield
				stage_hdr.text = ("🛡 GUARDING (+%d)" % tot_block) if tot_block > 0 else "🛡 GUARD ZONE"
				stage_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				stage_hdr.add_theme_font_size_override("font_size", 12)
				stage_hdr.add_theme_color_override("font_color", Color("#93c5fd") if tot_block > 0 else Color("#64748b"))
				stage_vb.add_child(stage_hdr)

				var stage_row := HBoxContainer.new()
				stage_row.alignment = BoxContainer.ALIGNMENT_CENTER
				stage_row.add_theme_constant_override("separation", 8)
				stage_vb.add_child(stage_row)

				if staged_items.is_empty():
					var empty_guard := PanelContainer.new()
					empty_guard.custom_minimum_size = Vector2(144, 136)
					empty_guard.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					empty_guard.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c1424"), Color("#294066"), 1, 8, 10))
					var eg_vb := VBoxContainer.new()
					eg_vb.alignment = BoxContainer.ALIGNMENT_CENTER
					eg_vb.add_theme_constant_override("separation", 6)
					empty_guard.add_child(eg_vb)
					var eg_ico := HBoxContainer.new()
					eg_ico.alignment = BoxContainer.ALIGNMENT_CENTER
					eg_ico.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, Color("#3b82f6"), 22.0))
					eg_vb.add_child(eg_ico)
					var eg_lbl := Label.new()
					eg_lbl.text = "Click or drag\ncards to Guard"
					eg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					eg_lbl.add_theme_font_size_override("font_size", 12)
					eg_lbl.add_theme_color_override("font_color", Color("#7e92b5"))
					eg_vb.add_child(eg_lbl)
					stage_row.add_child(empty_guard)
				else:
					var g_scale: float = 0.80 if staged_items.size() <= 2 else (0.72 if staged_items.size() == 3 else 0.64)
					var allow_unstage_drag: bool = not (is_tutorial_match and tutorial_stage < 9)
					for item: Dictionary in staged_items:
						var sc: CardInstance = item["card"] as CardInstance
						var from_ch: bool = bool(item["from_chamber"])
						var scw := CardWidget.new()
						scw.allow_drag_reorder = allow_unstage_drag
						scw.allow_drag_anywhere = allow_unstage_drag
						scw.setup(sc, sc.get_base_cost(), false, false, true, true, from_ch, false, g_scale, true)
						scw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
						scw.tooltip_text = "Click or drag back to %s" % ("Chamber" if from_ch else "Hand")
						if from_ch:
							scw.primary_clicked.connect(_on_chamber_card_clicked)
						else:
							scw.primary_clicked.connect(_on_hand_card_primary_clicked)
						if allow_unstage_drag:
							scw.drag_started.connect(_on_staged_guard_drag_started)
							scw.drag_ended.connect(_on_staged_guard_drag_ended.bind(from_ch))
						_wire_card_hover(scw, sc)
						_wire_keyword_tooltip(scw)

						var sg_slot := Control.new()
						sg_slot.name = "StagedGuardSlot_%d" % sc.uid
						sg_slot.mouse_filter = Control.MOUSE_FILTER_PASS
						sg_slot.add_child(scw)
						stage_row.add_child(sg_slot)
						var sync_sg_fn: Callable = func() -> void:
							if is_instance_valid(sg_slot) and is_instance_valid(scw):
								var msz: Vector2 = scw.get_combined_minimum_size()
								sg_slot.custom_minimum_size = msz
								scw.size = msz
						scw.minimum_size_changed.connect(sync_sg_fn)
						sync_sg_fn.call()

				if human.shield > 0:
					stage_row.add_child(_make_arena_shield_tile(human.shield, ignore_sh))

				clash_row.add_child(guard_stage_box)

				var vs2_lbl := Label.new()
				vs2_lbl.text = "▶"
				vs2_lbl.add_theme_font_size_override("font_size", 18)
				vs2_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
				clash_row.add_child(vs2_lbl)

				clash_row.add_child(_make_arena_hero_badge(def_p, ignore_sh))

				phase_banner_lbl.text = "DEFEND"

				var sh_part: String = ("  −  %d SHD" % eff_shield) if eff_shield > 0 else (" (Shield Ignored)" if ignore_sh and human.shield > 0 else "")
				var sub := Label.new()
				sub.text = "%d PWR  −  %d GRD%s  →  %d DMG" % [atk_pwr, sel_guard, sh_part, net_dmg]
				sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				sub.add_theme_font_size_override("font_size", 16)
				sub.add_theme_color_override("font_color", DuelTheme.ACCENT_DANGER if net_dmg > 0 else DuelTheme.ACCENT_PLAYABLE)
				arena_detail_box.add_child(sub)

				var confirm_btn := Button.new()
				confirm_btn.name = "ConfirmGuardBtn"
				confirm_btn.text = ("🛡  Guard (%d)" % sel_guard) if sel_guard > 0 else "Take Hit"
				confirm_btn.custom_minimum_size = Vector2(180, 42)
				confirm_btn.add_theme_font_size_override("font_size", 15)
				DuelTheme.style_action_button(confirm_btn, &"info" if sel_guard > 0 else &"danger", true, 10, 16, 6)
				confirm_btn.pressed.connect(_on_confirm_guard_pressed)
				arena_action_row.add_child(confirm_btn)

				if not selected_guard_hand_uids.is_empty() or selected_guard_chamber:
					var clear_btn := Button.new()
					clear_btn.text = "Clear"
					clear_btn.custom_minimum_size = Vector2(88, 42)
					DuelTheme.style_action_button(clear_btn, &"neutral", false, 10, 12, 6)
					clear_btn.pressed.connect(func() -> void:
						selected_guard_hand_uids.clear()
						selected_guard_chamber = false
						_refresh_ui()
					)
					arena_action_row.add_child(clear_btn)
			else:
				if def_p.shield > 0:
					clash_row.add_child(_make_arena_shield_tile(def_p.shield, ignore_sh))
					var vs_ai_lbl := Label.new()
					vs_ai_lbl.text = "▶"
					vs_ai_lbl.add_theme_font_size_override("font_size", 18)
					vs_ai_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
					clash_row.add_child(vs_ai_lbl)
				clash_row.add_child(_make_arena_hero_badge(def_p, ignore_sh))
				phase_banner_lbl.text = "%s DEFENDING..." % rival.hero.display_name.to_upper()

		DuelTypes.TurnPhase.FLICKER_PEEK:
			if engine.active_player == HUMAN_IDX and not human.deck.is_empty():
				var peek_c: CardInstance = human.deck[0]
				phase_banner_lbl.text = "FLICKER CUT ON-HIT — Top Card of Your Deck: %s" % peek_c.get_title_with_overclock()
				var p_chip := PanelContainer.new()
				p_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				p_chip.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#1d2842"), DuelTheme.ACCENT_GOLD, 1, 6, 6))
				var pl := Label.new()
				pl.text = "🔍 Hover to Inspect: %s — %s" % [peek_c.get_title_with_overclock(), peek_c.def.rules_text]
				p_chip.add_child(pl)
				_wire_card_hover(p_chip, peek_c)
				arena_detail_box.add_child(p_chip)

				var channel_btm_btn := Button.new()
				channel_btm_btn.text = "Channel to Bottom%s" % (" (+Overclock!)" if peek_c.def.has_overclock() else "")
				channel_btm_btn.pressed.connect(func() -> void:
					if engine.resolve_flicker_peek(HUMAN_IDX, true) and is_online_match and net_mgr != null:
						net_mgr.send_action("flicker_peek", {"to_bottom": true})
				)
				arena_action_row.add_child(channel_btm_btn)

				var keep_top_btn := Button.new()
				keep_top_btn.text = "Keep on Top"
				keep_top_btn.pressed.connect(func() -> void:
					if engine.resolve_flicker_peek(HUMAN_IDX, false) and is_online_match and net_mgr != null:
						net_mgr.send_action("flicker_peek", {"to_bottom": false})
				)
				arena_action_row.add_child(keep_top_btn)
			else:
				phase_banner_lbl.text = "%s is resolving Flicker Cut..." % rival.hero.display_name

		DuelTypes.TurnPhase.END_CHANNEL_STACK:
			if engine.active_player == HUMAN_IDX:
				phase_banner_lbl.text = "DRAG TO ORDER CHANNEL STACK (1st → Last)"
				var row := HBoxContainer.new()
				row.alignment = BoxContainer.ALIGNMENT_CENTER
				row.add_theme_constant_override("separation", 12)
				arena_detail_box.add_child(row)
				_channel_stack_row = row

				for i: int in range(pending_channel_order_uids.size()):
					var uid: int = pending_channel_order_uids[i]
					var pc: CardInstance = human.find_in_channel(uid)
					if pc == null:
						continue
					var slot_v := VBoxContainer.new()
					slot_v.name = "ChannelSlot_%d" % uid
					slot_v.alignment = BoxContainer.ALIGNMENT_CENTER
					slot_v.add_theme_constant_override("separation", 4)
					slot_v.mouse_filter = Control.MOUSE_FILTER_PASS

					var badge_p := PanelContainer.new()
					badge_p.name = "OrderBadge"
					badge_p.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#182032"), DuelTheme.ACCENT_GOLD, 1, 7, 10, 3))
					var lbl := Label.new()
					lbl.name = "OrderLbl"
					lbl.text = "#%d" % (i + 1)
					lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					lbl.add_theme_font_size_override("font_size", 13)
					lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
					badge_p.add_child(lbl)
					slot_v.add_child(badge_p)

					var cw := CardWidget.new()
					cw.setup(pc, pc.get_base_cost(), false, false, false, false, false, false, 1.0, true)
					cw.allow_drag_reorder = true
					cw.drag_moved.connect(_on_channel_card_drag_moved)
					cw.drag_ended.connect(_on_channel_card_drag_ended)
					_wire_keyword_tooltip(cw)

					var card_slot := Control.new()
					card_slot.name = "CardHolder"
					card_slot.mouse_filter = Control.MOUSE_FILTER_PASS
					var msz: Vector2 = cw.get_combined_minimum_size()
					card_slot.custom_minimum_size = msz
					cw.size = msz
					card_slot.add_child(cw)
					slot_v.add_child(card_slot)
					row.add_child(slot_v)

				var ok_btn := Button.new()
				ok_btn.name = "ConfirmChannelStackBtn"
				ok_btn.text = "Confirm Channel Stack"
				ok_btn.custom_minimum_size = Vector2(210, 42)
				ok_btn.add_theme_font_size_override("font_size", 15)
				DuelTheme.style_action_button(ok_btn, &"primary", true, 10, 16, 6)
				ok_btn.pressed.connect(func() -> void:
					if is_tutorial_match and tutorial_stage == 8:
						tutorial_stage = 9
					var uids_copy: Array[int] = pending_channel_order_uids.duplicate()
					if engine.submit_channel_order(HUMAN_IDX, uids_copy) and is_online_match and net_mgr != null:
						net_mgr.send_action("channel_order", {"uids": uids_copy})
				)
				arena_action_row.add_child(ok_btn)

		DuelTypes.TurnPhase.END_CHAMBER:
			if engine.active_player == HUMAN_IDX:
				phase_banner_lbl.text = "CHAMBER STEP"
				if human.chamber != null:
					var flush_btn := Button.new()
					flush_btn.text = (
						"✓ Flush %s" % human.chamber.def.display_name
						if flush_chamber_checked else
						"Flush %s" % human.chamber.def.display_name
					)
					flush_btn.custom_minimum_size = Vector2(0, 40)
					DuelTheme.style_action_button(flush_btn, &"danger" if flush_chamber_checked else &"neutral", false, 10, 14, 6)
					flush_btn.pressed.connect(func() -> void:
						if is_tutorial_match and tutorial_stage == 9:
							if tutorial_overlay != null:
								tutorial_overlay.nudge()
							return
						flush_chamber_checked = not flush_chamber_checked
						_refresh_ui()
					)
					arena_action_row.add_child(flush_btn)

				var skip_btn := Button.new()
				skip_btn.name = "ChamberDoneBtn"
				skip_btn.text = "Done"
				skip_btn.custom_minimum_size = Vector2(128, 40)
				skip_btn.add_theme_font_size_override("font_size", 15)
				DuelTheme.style_action_button(skip_btn, &"primary", true, 10, 16, 6)
				skip_btn.pressed.connect(func() -> void:
					if is_tutorial_match and tutorial_stage == 9:
						tutorial_stage = 10
					var fl: bool = flush_chamber_checked
					if engine.submit_chamber_step(HUMAN_IDX, fl, -1) and is_online_match and net_mgr != null:
						net_mgr.send_action("chamber_step", {"flush": fl, "uid": -1})
				)
				arena_action_row.add_child(skip_btn)


func _wrap_animated_slot(
	ctrl: Control,
	slot_size: Vector2,
	start_offset: Vector2,
	strike_offset: Vector2,
	animate: bool
) -> Control:
	var min_sz: Vector2 = ctrl.get_combined_minimum_size()
	var final_sz := Vector2(maxf(slot_size.x, min_sz.x), maxf(slot_size.y, min_sz.y))
	var slot := Control.new()
	slot.custom_minimum_size = final_sz
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	ctrl.size = final_sz
	slot.add_child(ctrl)
	if animate and is_inside_tree():
		ctrl.position = start_offset
		ctrl.modulate.a = 0.25
		var tw: Tween = ctrl.create_tween()
		tw.tween_property(ctrl, "modulate:a", 1.0, 0.10)
		tw.parallel().tween_property(ctrl, "position", strike_offset, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(ctrl, "position", Vector2.ZERO, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		ctrl.position = Vector2.ZERO
	return slot


func _render_last_event_spotlight(_human: PlayerState, _rival: PlayerState) -> bool:
	if engine.last_event.is_empty():
		return false
	var ev: Dictionary = engine.last_event
	var seq: int = int(ev.get("seq", -1))
	var kind: String = String(ev.get("kind", ""))
	var should_anim: bool = (not fast_ai and seq != _last_animated_event_seq)

	# During player's own Main Phase, skip spotlighting player's own routine channels so prompt stays clean
	if kind == "channel" and int(ev.get("actor_idx", -1)) == HUMAN_IDX:
		return false

	if should_anim:
		_last_animated_event_seq = seq

	if kind == "combat_resolved":
		var atk_idx: int = int(ev["attacker_idx"])
		var def_idx: int = int(ev["defender_idx"])
		var atk_p: PlayerState = engine.players[atk_idx]
		var def_p: PlayerState = engine.players[def_idx]
		var atk_card: CardInstance = ev.get("atk_card", null) as CardInstance
		var atk_name: String = String(ev.get("attack_name", "Attack"))
		var atk_pwr: int = int(ev.get("attack_power", 0))
		var guard_cards: Array = ev.get("guard_cards", [])
		var ch_card: CardInstance = ev.get("chamber_card", null) as CardInstance
		var tot_grd: int = int(ev.get("total_guard", 0))
		var sh_abs: int = int(ev.get("shield_absorbed", 0))
		var hp_dmg: int = int(ev.get("hp_damage", 0))
		var cc_dmg: int = int(ev.get("counter_damage", 0))

		var outcome_txt: String = ("%s takes %d HP DMG!" % [def_p.hero.display_name, hp_dmg]) if hp_dmg > 0 else "FULL BLOCK (0 HP DMG)!"
		var turn_hint: String = "  ·  YOUR MAIN PHASE" if engine.active_player == HUMAN_IDX else ""
		phase_banner_lbl.text = "COMBAT RESOLVED — %s (%d PWR) vs %d GUARD → %s%s" % [
			atk_name, atk_pwr, tot_grd + sh_abs, outcome_txt, turn_hint
		]

		var clash := HBoxContainer.new()
		clash.alignment = BoxContainer.ALIGNMENT_CENTER
		clash.add_theme_constant_override("separation", 14)
		arena_detail_box.add_child(clash)

		# 1. Attacker Portrait + Attack Card lunging right
		var atk_port: Dictionary = _make_framed_portrait(Vector2(64, 64), atk_p.hero.accent_color, false)
		(atk_port["tex"] as TextureRect).texture = _get_hero_portrait(atk_p.hero.id)
		(atk_port["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		clash.add_child(atk_port["box"] as PanelContainer)

		if atk_card != null:
			var acw := CardWidget.new()
			acw.setup(atk_card, engine.get_card_effective_cost(atk_idx, atk_card), false, false, false, false, false, false, 1.0, false, atk_pwr)
			_wire_card_hover(acw, atk_card)
			clash.add_child(_wrap_animated_slot(acw, acw.custom_minimum_size, Vector2(-36.0, 0.0), Vector2(16.0, 0.0), should_anim))
		else:
			var sig_box: PanelContainer = _make_signature_plaque(atk_p.hero, atk_name, atk_pwr, Vector2(228, 320))
			clash.add_child(_wrap_animated_slot(sig_box, sig_box.custom_minimum_size, Vector2(-30.0, 0.0), Vector2(14.0, 0.0), should_anim))

		# 2. Central Clash Outcome Badge
		var badge := PanelContainer.new()
		var hit_col: Color = Color("#ff4d6d") if hp_dmg > 0 else DuelTheme.ACCENT_GUARD
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0d1322"), hit_col, 2, 9, 10))
		var bl := Label.new()
		var lines := PackedStringArray()
		if hp_dmg > 0:
			lines.append("-%d HP HIT!" % hp_dmg)
		else:
			lines.append("BLOCKED!")
		lines.append("%d PWR vs %d GRD" % [atk_pwr, tot_grd])
		if sh_abs > 0:
			lines.append("+%d Shield Absorbed" % sh_abs)
		if cc_dmg > 0:
			lines.append("Counter: -%d HP!" % cc_dmg)
		bl.text = "\n".join(lines)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_size_override("font_size", 14)
		bl.add_theme_color_override("font_color", hit_col)
		badge.add_child(bl)
		clash.add_child(badge)
		if should_anim and is_inside_tree():
			badge.scale = Vector2(0.55, 0.55)
			var btw: Tween = badge.create_tween()
			btw.tween_property(badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		# 3. Committed Guard Card(s) & Chamber Counter Card slamming left + Defender Portrait
		var all_guards: Array[CardInstance] = []
		for gc_v: Variant in guard_cards:
			var gc: CardInstance = gc_v as CardInstance
			if gc != null:
				all_guards.append(gc)
		if ch_card != null:
			all_guards.append(ch_card)

		if all_guards.is_empty():
			var no_g := PanelContainer.new()
			no_g.custom_minimum_size = Vector2(138, 76)
			no_g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			no_g.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#141b2c"), DuelTheme.BORDER_SUBTLE, 1, 8, 8))
			var nl := Label.new()
			nl.text = "No Guard\n(0 GRD)"
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			nl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
			no_g.add_child(nl)
			clash.add_child(no_g)
		else:
			var g_scale: float = 1.0 if all_guards.size() <= 2 else 0.88
			var shown_g: int = mini(3, all_guards.size())
			for gi: int in range(shown_g):
				var gc_inst: CardInstance = all_guards[gi]
				var gcw := CardWidget.new()
				gcw.setup(gc_inst, gc_inst.get_base_cost(), false, false, false, false, gc_inst == ch_card, false, g_scale, false)
				_wire_card_hover(gcw, gc_inst)
				clash.add_child(_wrap_animated_slot(gcw, gcw.custom_minimum_size, Vector2(36.0, 0.0), Vector2(-14.0, 0.0), should_anim))
			if all_guards.size() > 3:
				var more_l := Label.new()
				more_l.text = "+%d more" % (all_guards.size() - 3)
				clash.add_child(more_l)

		var def_port: Dictionary = _make_framed_portrait(Vector2(64, 64), def_p.hero.accent_color, false)
		(def_port["tex"] as TextureRect).texture = _get_hero_portrait(def_p.hero.id)
		(def_port["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		clash.add_child(def_port["box"] as PanelContainer)
		return true

	if kind == "technique":
		var act_idx: int = int(ev["actor_idx"])
		var act_p: PlayerState = engine.players[act_idx]
		var t_card: CardInstance = ev.get("card", null) as CardInstance
		if t_card == null:
			return false
		var turn_tag: String = "  ·  YOUR MAIN PHASE" if engine.active_player == HUMAN_IDX else ""
		phase_banner_lbl.text = "%s PLAYED TECHNIQUE: %s!%s" % [
			act_p.hero.display_name.to_upper(), t_card.get_title_with_overclock(), turn_tag
		]
		var trow := HBoxContainer.new()
		trow.alignment = BoxContainer.ALIGNMENT_CENTER
		trow.add_theme_constant_override("separation", 16)
		arena_detail_box.add_child(trow)

		var aport: Dictionary = _make_framed_portrait(Vector2(68, 68), act_p.hero.accent_color, false)
		(aport["tex"] as TextureRect).texture = _get_hero_portrait(act_p.hero.id)
		(aport["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		trow.add_child(aport["box"] as PanelContainer)

		var tcw := CardWidget.new()
		tcw.setup(t_card, engine.get_card_effective_cost(act_p.idx, t_card), false, false, false, false, false, false, 1.0, false)
		_wire_card_hover(tcw, t_card)
		trow.add_child(_wrap_animated_slot(tcw, tcw.custom_minimum_size, Vector2(0.0, 24.0), Vector2(0.0, -6.0), should_anim))
		return true

	if kind == "channel":
		var ch_actor: int = int(ev["actor_idx"])
		var ch_p: PlayerState = engine.players[ch_actor]
		var ch_c: CardInstance = ev.get("card", null) as CardInstance
		if ch_c == null:
			return false
		var st: DuelTypes.Style = ev["style"] as DuelTypes.Style
		var chg: int = int(ev["charge"])
		phase_banner_lbl.text = "%s CHANNELED %s → +%d %s CHARGE" % [
			ch_p.hero.display_name.to_upper(),
			ch_c.get_title_with_overclock(),
			chg,
			DuelTypes.style_name(st).to_upper(),
		]
		var crow := HBoxContainer.new()
		crow.alignment = BoxContainer.ALIGNMENT_CENTER
		crow.add_theme_constant_override("separation", 16)
		arena_detail_box.add_child(crow)

		var cport: Dictionary = _make_framed_portrait(Vector2(64, 64), ch_p.hero.accent_color, false)
		(cport["tex"] as TextureRect).texture = _get_hero_portrait(ch_p.hero.id)
		(cport["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crow.add_child(cport["box"] as PanelContainer)

		var ccw := CardWidget.new()
		ccw.setup(ch_c, ch_c.get_base_cost(), false, false, false, false, false, false, 1.0, false)
		_wire_card_hover(ccw, ch_c)
		crow.add_child(_wrap_animated_slot(ccw, ccw.custom_minimum_size, Vector2(0.0, -22.0), Vector2(0.0, 4.0), should_anim))

		var scol: Color = DuelTypes.style_color(st)
		var cbadge := PanelContainer.new()
		cbadge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cbadge.add_theme_stylebox_override("panel", DuelTheme.make_box(scol.darkened(0.55), scol, 2, 8, 10))
		var cb_row := HBoxContainer.new()
		cb_row.add_theme_constant_override("separation", 8)
		cbadge.add_child(cb_row)
		cb_row.add_child(DuelIcon.make_style(st, 24.0))
		var cl := Label.new()
		cl.text = "+%d %s\nCHARGE" % [chg, DuelTypes.style_name(st).to_upper()]
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.add_theme_color_override("font_color", Color.WHITE)
		cb_row.add_child(cl)
		crow.add_child(cbadge)
		return true

	return false


func _preview_card_power(p: PlayerState, c: CardInstance, from_chamber: bool) -> int:
	if c == null or c.def.card_type != DuelTypes.CardType.ATTACK:
		return -1
	var pwr: int = c.get_base_power()
	if from_chamber and c.def.chambered_bonus_power > 0:
		pwr += c.def.chambered_bonus_power
	if engine != null and engine.active_player == p.idx and engine.phase == DuelTypes.TurnPhase.MAIN and p.next_attack_bonus_power > 0:
		pwr += p.next_attack_bonus_power
	return pwr


func _refresh_hand_and_chamber(human: PlayerState) -> void:
	_clear_children(hand_box)
	_clear_children(chamber_holder)

	var is_human_guard: bool = (
		engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD
		and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX
		and engine.winner == -1
	)
	var is_chamber_pick: bool = (
		engine.phase == DuelTypes.TurnPhase.END_CHAMBER
		and engine.active_player == HUMAN_IDX
		and (human.chamber == null or flush_chamber_checked)
		and engine.winner == -1
	)

	var next_hand_uids: Dictionary = {}
	var deal_idx: int = 0
	for c: CardInstance in human.hand:
		next_hand_uids[c.uid] = true
		var g_sel: bool = selected_guard_hand_uids.has(c.uid)
		# Staged Guard cards visually move out of hand and appear next to the attacking card in the Arena!
		if is_human_guard and g_sel:
			continue
		var cw := CardWidget.new()
		cw.allow_drag_reorder = true
		var eff_cost: int = engine.get_card_effective_cost(HUMAN_IDX, c)
		var can_play: bool = engine.can_play_card(HUMAN_IDX, c.uid)
		var can_channel: bool = engine.can_channel_card(HUMAN_IDX, c.uid)
		cw.allow_drag_to_play = ((can_play or can_channel) or is_human_guard) and not is_chamber_pick and not (is_tutorial_match and tutorial_stage < 9)
		var can_chamber_this: bool = is_chamber_pick and engine.can_chamber_card(HUMAN_IDX, c.uid)
		cw.setup(c, eff_cost, can_play, can_channel, is_human_guard, false, false, can_chamber_this, 1.0, true, _preview_card_power(human, c, false))
		cw.primary_clicked.connect(_on_hand_card_primary_clicked)
		cw.channel_clicked.connect(_on_hand_card_channel_clicked)
		cw.drag_started.connect(_on_hand_card_drag_started)
		cw.drag_moved.connect(_on_hand_card_drag_moved)
		cw.drag_ended.connect(_on_hand_card_drag_ended)
		_wire_keyword_tooltip(cw)

		var slot := Control.new()
		slot.name = "HandSlot_%d" % c.uid
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		slot.add_child(cw)
		hand_box.add_child(slot)
		var sync_slot_fn: Callable = func() -> void:
			if is_instance_valid(slot) and is_instance_valid(cw):
				var msz: Vector2 = cw.get_combined_minimum_size()
				slot.custom_minimum_size = msz
				cw.size = msz
		cw.minimum_size_changed.connect(sync_slot_fn)
		sync_slot_fn.call()

		if not fast_ai and not _known_hand_uids.has(c.uid):
			cw.play_deal_pop(float(deal_idx) * 0.045)
			deal_idx += 1
	_known_hand_uids = next_hand_uids
	_apply_hand_fan(true)

	var ch_lbl := Label.new()
	ch_lbl.text = "CHAMBER"
	ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch_lbl.add_theme_font_size_override("font_size", 13)
	ch_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	chamber_holder.add_child(ch_lbl)

	if human.chamber == null:
		var empty_box := PanelContainer.new()
		empty_box.custom_minimum_size = Vector2(228, 356)
		empty_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		empty_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var empty_sb := DuelTheme.make_box(Color("#0c111e"), Color("#2c3854"), 2, 10, 14)
		empty_box.add_theme_stylebox_override("panel", empty_sb)
		var empty_vb := VBoxContainer.new()
		empty_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		empty_vb.add_theme_constant_override("separation", 8)
		empty_box.add_child(empty_vb)

		var reticle := Label.new()
		reticle.text = "◎"
		reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reticle.add_theme_font_size_override("font_size", 34)
		reticle.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22, 0.42))
		empty_vb.add_child(reticle)

		var el := Label.new()
		el.text = "CHAMBER"
		var ch_disp_f: Font = DuelTheme.get_display_font()
		if ch_disp_f != null:
			el.add_theme_font_override("font", ch_disp_f)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.add_theme_font_size_override("font_size", 15)
		el.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
		empty_vb.add_child(el)

		var eh := Label.new()
		eh.text = "Set 1 card at end of turn\nto Play or Guard later"
		eh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		eh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eh.add_theme_font_size_override("font_size", 14)
		eh.add_theme_color_override("font_color", Color("#64748b"))
		empty_vb.add_child(eh)
		chamber_holder.add_child(empty_box)
	elif is_human_guard and selected_guard_chamber:
		var staged_ch_box := PanelContainer.new()
		staged_ch_box.custom_minimum_size = Vector2(228, 356)
		staged_ch_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		staged_ch_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		staged_ch_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b1629"), DuelTheme.ACCENT_GUARD, 2, 10, 14))
		staged_ch_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sch_vb := VBoxContainer.new()
		sch_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		sch_vb.add_theme_constant_override("separation", 8)
		staged_ch_box.add_child(sch_vb)

		var sch_ico := HBoxContainer.new()
		sch_ico.alignment = BoxContainer.ALIGNMENT_CENTER
		sch_ico.add_child(DuelIcon.make_kind(DuelIcon.Kind.STAT_GUARD, DuelTheme.ACCENT_GUARD, 28.0))
		sch_vb.add_child(sch_ico)

		var sch_ttl := Label.new()
		sch_ttl.text = "STAGED TO GUARD"
		sch_ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sch_ttl.add_theme_font_size_override("font_size", 13)
		sch_ttl.add_theme_color_override("font_color", Color("#93c5fd"))
		sch_vb.add_child(sch_ttl)

		var sch_ret := Button.new()
		sch_ret.text = "✕ Return"
		sch_ret.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sch_ret.pressed.connect(func() -> void: _on_chamber_card_clicked(human.chamber.uid))
		sch_vb.add_child(sch_ret)
		chamber_holder.add_child(staged_ch_box)
	else:
		var ch_w := CardWidget.new()
		var ch_cost: int = engine.get_card_effective_cost(HUMAN_IDX, human.chamber)
		var ch_play: bool = engine.can_play_card(HUMAN_IDX, human.chamber.uid)
		var allow_ch_drag: bool = is_human_guard and not (is_tutorial_match and tutorial_stage < 9)
		ch_w.allow_drag_reorder = allow_ch_drag
		ch_w.allow_drag_to_play = allow_ch_drag
		ch_w.setup(human.chamber, ch_cost, ch_play, false, is_human_guard, false, true, false, 1.0, true, _preview_card_power(human, human.chamber, true))
		ch_w.primary_clicked.connect(_on_chamber_card_clicked)
		if allow_ch_drag:
			ch_w.drag_started.connect(_on_hand_card_drag_started)
			ch_w.drag_moved.connect(_on_hand_card_drag_moved)
			ch_w.drag_ended.connect(_on_hand_card_drag_ended)
		_wire_keyword_tooltip(ch_w)

		var ch_slot := Control.new()
		ch_slot.name = "ChamberSlot_%d" % human.chamber.uid
		ch_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ch_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch_slot.mouse_filter = Control.MOUSE_FILTER_PASS
		ch_slot.add_child(ch_w)
		chamber_holder.add_child(ch_slot)
		var sync_ch_fn: Callable = func() -> void:
			if is_instance_valid(ch_slot) and is_instance_valid(ch_w):
				var msz: Vector2 = ch_w.get_combined_minimum_size()
				ch_slot.custom_minimum_size = msz
				ch_w.size = msz
		ch_w.minimum_size_changed.connect(sync_ch_fn)
		sync_ch_fn.call()


func _refresh_rival_channel_tracker(rival: PlayerState) -> void:
	_clear_children(rival_cycle_vbox)

	var unknown_n: int = rival.public_unknown_top_deck_count()
	var stacked_n: int = rival.public_stacked_bottom_count()

	if rival.deck.is_empty():
		rival_cycle_header_lbl.text = "Deck Empty"
		rival_cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_DANGER)
	elif unknown_n == 0:
		rival_cycle_header_lbl.text = "CYCLE 2 · %d left" % stacked_n
		rival_cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
	else:
		rival_cycle_header_lbl.text = "%d Deck · %d Stacked" % [unknown_n, stacked_n]
		rival_cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY)

	if not rival.channel_zone.is_empty():
		var live_hdr := Label.new()
		live_hdr.text = "Channeling (%d)" % rival.channel_zone.size()
		live_hdr.add_theme_font_size_override("font_size", 13)
		live_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
		rival_cycle_vbox.add_child(live_hdr)
		for rc: CardInstance in rival.channel_zone:
			rival_cycle_vbox.add_child(_make_hover_card_row("• " + rc.get_title_with_overclock(), rc))

	if rival.public_channel_batches.is_empty():
		if rival.channel_zone.is_empty():
			var empty_l := Label.new()
			empty_l.text = "Empty"
			empty_l.add_theme_font_size_override("font_size", 13)
			empty_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
			rival_cycle_vbox.add_child(empty_l)
		return

	for b_idx: int in range(rival.public_channel_batches.size()):
		var batch: Dictionary = rival.public_channel_batches[b_idx]
		var slots: Array = batch.get("slot_uids", [])
		var rem_count: int = slots.size()
		var tot_count: int = int(batch.get("total_count", rem_count))
		var is_face_up: bool = bool(batch.get("is_face_up", true))
		var sec_lbl: String = String(batch.get("label", "Section"))

		var sec_box := PanelContainer.new()
		sec_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#141b2d"), Color("#2c3c5e"), 1, 6, 6))
		var sec_v := VBoxContainer.new()
		sec_v.add_theme_constant_override("separation", 3)
		sec_box.add_child(sec_v)

		var hdr_l := Label.new()
		if not is_face_up:
			hdr_l.text = "%s · %d Face-Down" % [sec_lbl, rem_count]
			hdr_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
			hdr_l.add_theme_font_size_override("font_size", 13)
			sec_v.add_child(hdr_l)
		else:
			hdr_l.text = "%s · %d left" % [sec_lbl, rem_count]
			hdr_l.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
			hdr_l.add_theme_font_size_override("font_size", 13)
			sec_v.add_child(hdr_l)

			var b_cards: Array = batch.get("cards", [])
			for bc_var: Variant in b_cards:
				var bc: CardInstance = bc_var as CardInstance
				if bc != null:
					sec_v.add_child(_make_hover_card_row("  ◦ " + bc.get_title_with_overclock(), bc))

		rival_cycle_vbox.add_child(sec_box)


func _refresh_cycle_tracker(human: PlayerState) -> void:
	_clear_children(cycle_list_vbox)

	var unknown_n: int = human.unknown_top_deck_count()
	var bottom_cards: Array[CardInstance] = human.get_known_bottom_cards()

	if human.deck.is_empty():
		cycle_header_lbl.text = "Deck Empty"
		cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_DANGER)
	elif unknown_n == 0:
		cycle_header_lbl.text = "CYCLE 2 · %d left" % bottom_cards.size()
		cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	else:
		cycle_header_lbl.text = "%d Deck · %d Stacked" % [unknown_n, bottom_cards.size()]
		cycle_header_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY)

	if not human.channel_zone.is_empty():
		var staged_hdr := Label.new()
		staged_hdr.text = "Channeled (%d)" % human.channel_zone.size()
		staged_hdr.add_theme_font_size_override("font_size", 13)
		staged_hdr.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
		cycle_list_vbox.add_child(staged_hdr)
		for sc_card: CardInstance in human.channel_zone:
			var will_oc: bool = sc_card.def.has_overclock() and sc_card.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS
			var tag: String = " → [+OC]" if will_oc else (" → [Vanishes]" if sc_card.def.is_ephemeral else "")
			cycle_list_vbox.add_child(_make_hover_card_row("  + %s%s" % [sc_card.get_title_with_overclock(), tag], sc_card))

	if bottom_cards.is_empty():
		if human.channel_zone.is_empty():
			var empty_l := Label.new()
			empty_l.text = "Empty"
			empty_l.add_theme_font_size_override("font_size", 13)
			empty_l.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
			cycle_list_vbox.add_child(empty_l)
		return

	for i: int in range(bottom_cards.size()):
		var c: CardInstance = bottom_cards[i]
		cycle_list_vbox.add_child(_make_hover_card_row("#%d %s" % [i + 1, c.get_title_with_overclock()], c))


func _make_hover_card_row(label_txt: String, c: CardInstance) -> PanelContainer:
	var scol: Color = DuelTypes.style_color(c.def.style)
	var row_p := PanelContainer.new()
	row_p.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#171f33"), scol.darkened(0.25), 1, 5, 4))
	var row_h := HBoxContainer.new()
	row_h.add_theme_constant_override("separation", 5)
	row_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_p.add_child(row_h)

	row_h.add_child(DuelIcon.make_style(c.def.style, 14.0))
	row_h.add_child(DuelIcon.make_card_type(c.def.card_type, 13.0))

	var idx_l := Label.new()
	idx_l.text = label_txt
	idx_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idx_l.clip_text = true
	idx_l.add_theme_font_size_override("font_size", 13)
	idx_l.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD if c.overclock_stacks > 0 else DuelTheme.TEXT_PRIMARY)
	idx_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_h.add_child(idx_l)

	var stat_l := Label.new()
	if c.def.card_type == DuelTypes.CardType.ATTACK:
		stat_l.text = "%dP/%dG" % [c.get_base_power(), c.def.guard]
	else:
		stat_l.text = "+%dC/%dG" % [c.def.charge, c.def.guard]
	stat_l.add_theme_font_size_override("font_size", 13)
	stat_l.add_theme_color_override("font_color", scol.lightened(0.3))
	stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_h.add_child(stat_l)

	_wire_card_hover(row_p, c)
	return row_p


# ---------------------------------------------------------------------------
# PLAYER INPUT CALLBACKS & AI TURN DRIVER
# ---------------------------------------------------------------------------

func _on_hand_card_primary_clicked(card_uid: int) -> void:
	if engine.winner != -1:
		return
	var human: PlayerState = engine.players[HUMAN_IDX]

	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX:
		if not _is_tutorial_action_allowed("guard_toggle", card_uid):
			return
		if selected_guard_hand_uids.has(card_uid):
			selected_guard_hand_uids.erase(card_uid)
		else:
			selected_guard_hand_uids.append(card_uid)
		_refresh_ui()
		return

	if engine.phase == DuelTypes.TurnPhase.END_CHAMBER and engine.active_player == HUMAN_IDX:
		if not _is_tutorial_action_allowed("chamber", card_uid):
			return
		if (human.chamber == null or flush_chamber_checked) and engine.can_chamber_card(HUMAN_IDX, card_uid):
			var fl: bool = flush_chamber_checked
			if engine.submit_chamber_step(HUMAN_IDX, fl, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("chamber_step", {"flush": fl, "uid": card_uid})
		return

	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if not _is_tutorial_action_allowed("play", card_uid):
			return
		if engine.can_play_card(HUMAN_IDX, card_uid):
			if engine.play_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("play", {"uid": card_uid})


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_responsive_sidebar()


func _toggle_right_sidebar() -> void:
	if right_sidebar_col == null:
		return
	_sidebar_user_pinned = true
	right_sidebar_col.visible = not right_sidebar_col.visible
	if sidebar_toggle_btn != null:
		sidebar_toggle_btn.text = "Panel ▸" if right_sidebar_col.visible else "Panel ◂"


func _sync_responsive_sidebar() -> void:
	if right_sidebar_col == null or _sidebar_user_pinned:
		return
	var should_show: bool = size.x >= 1100.0 or size.x <= 1.0
	right_sidebar_col.visible = should_show
	if sidebar_toggle_btn != null:
		sidebar_toggle_btn.text = "Panel ▸" if should_show else "Panel ◂"


func _on_hand_card_drag_started(card_uid: int, _gpos: Vector2) -> void:
	if is_tutorial_match and tutorial_stage < 9:
		if tutorial_overlay != null:
			tutorial_overlay.nudge()
		return
	_hide_hover_preview()
	_dragging_hand_uid = card_uid
	if drag_drop_overlay == null or engine == null or engine.winner != -1:
		return
	var human: PlayerState = engine.players[HUMAN_IDX]
	var is_human_guard: bool = (
		engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD
		and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX
	)
	if is_human_guard:
		var is_ch: bool = (human.chamber != null and human.chamber.uid == card_uid)
		var g_ci: CardInstance = human.chamber if is_ch else human.find_in_hand(card_uid)
		if g_ci == null:
			drag_drop_overlay.visible = false
			return
		drag_drop_overlay.visible = true
		drag_play_zone.visible = true
		drag_play_zone.modulate.a = 1.0
		drag_chan_zone.visible = false
		if drag_play_lbl != null:
			drag_play_lbl.text = "🛡  DROP HERE TO GUARD (+%d)" % g_ci.get_effective_guard(is_ch)
			drag_play_lbl.add_theme_color_override("font_color", Color("#93c5fd"))
		_update_drag_drop_highlight(Vector2(-9999.0, -9999.0))
		return

	var can_p: bool = engine.can_play_card(HUMAN_IDX, card_uid)
	var can_c: bool = engine.can_channel_card(HUMAN_IDX, card_uid)
	if not can_p and not can_c:
		drag_drop_overlay.visible = false
		return
	drag_drop_overlay.visible = true
	drag_play_zone.visible = true
	drag_chan_zone.visible = true
	drag_play_zone.modulate.a = 1.0 if can_p else 0.0
	drag_chan_zone.modulate.a = 1.0 if can_c else 0.0
	if drag_play_lbl != null:
		drag_play_lbl.text = "⚔  DROP HERE TO PLAY"
		drag_play_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_PLAYABLE)
	var ci: CardInstance = human.find_in_hand(card_uid)
	if ci != null and drag_chan_lbl != null:
		drag_chan_lbl.text = "● CHANNEL +%d" % ci.def.charge
	_update_drag_drop_highlight(Vector2(-9999.0, -9999.0))


func _update_drag_drop_highlight(gpos: Vector2) -> void:
	if drag_drop_overlay == null or not drag_drop_overlay.visible:
		return
	var is_human_guard: bool = (
		engine != null
		and engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD
		and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX
	)
	var play_active: bool = drag_play_zone.visible and drag_play_zone.modulate.a > 0.5
	var chan_active: bool = drag_chan_zone.visible and drag_chan_zone.modulate.a > 0.5
	var over_play: bool = play_active and drag_play_zone.get_global_rect().has_point(gpos)
	var over_chan: bool = chan_active and drag_chan_zone.get_global_rect().has_point(gpos)
	if play_active:
		if is_human_guard:
			var g_bg := Color(0.08, 0.24, 0.44, 0.90) if over_play else Color(0.05, 0.14, 0.28, 0.72)
			drag_play_zone.add_theme_stylebox_override("panel", DuelTheme.make_box(g_bg, DuelTheme.ACCENT_GUARD, 3 if over_play else 2, 12, 10))
		else:
			var p_bg := Color(0.08, 0.34, 0.22, 0.90) if over_play else Color(0.05, 0.18, 0.13, 0.68)
			drag_play_zone.add_theme_stylebox_override("panel", DuelTheme.make_box(p_bg, DuelTheme.ACCENT_PLAYABLE, 3 if over_play else 2, 12, 10))
	if chan_active:
		var c_bg := Color(0.08, 0.30, 0.42, 0.90) if over_chan else Color(0.05, 0.16, 0.24, 0.68)
		drag_chan_zone.add_theme_stylebox_override("panel", DuelTheme.make_box(c_bg, Color("#22d3ee"), 3 if over_chan else 2, 12, 10))


func _on_hand_card_drag_moved(card_uid: int, gpos: Vector2) -> void:
	if drag_drop_overlay != null and drag_drop_overlay.visible:
		_update_drag_drop_highlight(gpos)
		if arena_panel_ref != null and arena_panel_ref.get_global_rect().has_point(gpos):
			return
	var n_slots: int = hand_box.get_child_count()
	if n_slots <= 1:
		return
	var cur_slot_idx: int = _find_hand_slot_index(card_uid)
	if cur_slot_idx < 0:
		return
	var dragged_slot := hand_box.get_child(cur_slot_idx) as Control
	if dragged_slot == null or dragged_slot.get_child_count() == 0:
		return
	var dragged_cw := dragged_slot.get_child(0) as CardWidget
	if dragged_cw == null:
		return

	var drag_center_x: float = dragged_cw.global_position.x + dragged_cw.size.x * 0.5
	var target_idx: int = 0
	for i: int in range(n_slots):
		var sl := hand_box.get_child(i) as Control
		var sl_center_x: float = sl.global_position.x + sl.size.x * 0.5
		if drag_center_x > sl_center_x:
			target_idx = i + 1
	if target_idx > cur_slot_idx:
		target_idx -= 1
	target_idx = clampi(target_idx, 0, n_slots - 1)
	if target_idx != cur_slot_idx:
		reorder_hand_visual(card_uid, target_idx)


func _apply_hand_fan(instant: bool = false) -> void:
	for i: int in range(hand_box.get_child_count()):
		var sl := hand_box.get_child(i) as Control
		if sl == null or sl.get_child_count() == 0:
			continue
		var cw := sl.get_child(0) as CardWidget
		if cw != null:
			cw.apply_fan_pose(0.0, 0.0, instant)


func _on_hand_card_drag_ended(card_uid: int, gpos: Vector2) -> void:
	var was_overlay_vis: bool = (drag_drop_overlay != null and drag_drop_overlay.visible)
	var chan_active: bool = was_overlay_vis and drag_chan_zone.visible and drag_chan_zone.modulate.a > 0.5
	var play_active: bool = was_overlay_vis and drag_play_zone.visible and drag_play_zone.modulate.a > 0.5
	var over_chan: bool = chan_active and drag_chan_zone.get_global_rect().has_point(gpos)
	var over_play: bool = play_active and (
		drag_play_zone.get_global_rect().has_point(gpos)
		or (not over_chan and arena_panel_ref != null and arena_panel_ref.get_global_rect().has_point(gpos))
	)
	if drag_drop_overlay != null:
		drag_drop_overlay.visible = false
	_dragging_hand_uid = -1

	var is_human_guard: bool = (
		engine != null
		and engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD
		and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX
	)
	if is_human_guard:
		if over_play:
			var human: PlayerState = engine.players[HUMAN_IDX]
			if human.chamber != null and human.chamber.uid == card_uid:
				_on_chamber_card_clicked(card_uid)
			else:
				_on_hand_card_primary_clicked(card_uid)
		return

	if over_chan and engine.can_channel_card(HUMAN_IDX, card_uid):
		_on_hand_card_channel_clicked(card_uid)
	elif over_play and engine.can_play_card(HUMAN_IDX, card_uid):
		_on_hand_card_primary_clicked(card_uid)


func _on_staged_guard_drag_started(_card_uid: int, _gpos: Vector2) -> void:
	_hide_hover_preview()
	if arena_panel_ref != null:
		arena_panel_ref.clip_contents = false


func _on_staged_guard_drag_ended(card_uid: int, gpos: Vector2, from_chamber: bool) -> void:
	if arena_panel_ref != null:
		arena_panel_ref.clip_contents = true
	if engine == null or engine.winner != -1:
		return
	if engine.phase != DuelTypes.TurnPhase.COMBAT_GUARD or int(engine.combat_ctx.get("defender_idx", -1)) != HUMAN_IDX:
		return
	var dropped_back: bool = false
	if arena_panel_ref != null:
		var ar: Rect2 = arena_panel_ref.get_global_rect()
		dropped_back = (gpos.y > ar.end.y - 16.0) or not ar.has_point(gpos)
	if dropped_back:
		if from_chamber:
			_on_chamber_card_clicked(card_uid)
		else:
			_on_hand_card_primary_clicked(card_uid)


func _find_channel_slot_index(card_uid: int) -> int:
	if _channel_stack_row == null or not is_instance_valid(_channel_stack_row):
		return -1
	var target_name: String = "ChannelSlot_%d" % card_uid
	for i: int in range(_channel_stack_row.get_child_count()):
		var ch := _channel_stack_row.get_child(i)
		if ch != null and ch.name == target_name:
			return i
	return -1


func _on_channel_card_drag_moved(card_uid: int, _gpos: Vector2) -> void:
	if _channel_stack_row == null or not is_instance_valid(_channel_stack_row):
		return
	var n_slots: int = _channel_stack_row.get_child_count()
	if n_slots <= 1:
		return
	var cur_idx: int = _find_channel_slot_index(card_uid)
	if cur_idx < 0:
		return
	var dragged_slot := _channel_stack_row.get_child(cur_idx) as Control
	if dragged_slot == null:
		return
	var holder := dragged_slot.get_node_or_null("CardHolder") as Control
	if holder == null or holder.get_child_count() == 0:
		return
	var dragged_cw := holder.get_child(0) as CardWidget
	if dragged_cw == null:
		return

	var drag_center_x: float = dragged_cw.global_position.x + dragged_cw.size.x * 0.5
	var target_idx: int = 0
	for i: int in range(n_slots):
		var sl := _channel_stack_row.get_child(i) as Control
		var sl_center_x: float = sl.global_position.x + sl.size.x * 0.5
		if drag_center_x > sl_center_x:
			target_idx = i + 1
	if target_idx > cur_idx:
		target_idx -= 1
	target_idx = clampi(target_idx, 0, n_slots - 1)
	if target_idx == cur_idx:
		return

	_channel_stack_row.move_child(dragged_slot, target_idx)
	var moved_uid: int = pending_channel_order_uids[cur_idx]
	pending_channel_order_uids.remove_at(cur_idx)
	pending_channel_order_uids.insert(target_idx, moved_uid)
	for i: int in range(_channel_stack_row.get_child_count()):
		var sl := _channel_stack_row.get_child(i)
		var lbl := sl.find_child("OrderLbl", true, false) as Label
		if lbl != null:
			lbl.text = "#%d" % (i + 1)


func _on_channel_card_drag_ended(_card_uid: int, _gpos: Vector2) -> void:
	pass


func _find_hand_slot_index(card_uid: int) -> int:
	for i: int in range(hand_box.get_child_count()):
		var sl := hand_box.get_child(i) as Control
		if sl != null and sl.get_child_count() > 0:
			var cw := sl.get_child(0) as CardWidget
			if cw != null and cw.card != null and cw.card.uid == card_uid:
				return i
	return -1


func reorder_hand_visual(card_uid: int, target_idx: int) -> bool:
	var cur_slot_idx: int = _find_hand_slot_index(card_uid)
	var n_slots: int = hand_box.get_child_count()
	if cur_slot_idx < 0 or n_slots <= 1:
		return false
	var clamped_target: int = clampi(target_idx, 0, n_slots - 1)
	if cur_slot_idx == clamped_target:
		return true

	# 1. First: capture visual global X of every card before moving container slots
	var old_visual_gx: Dictionary = {}
	for i: int in range(n_slots):
		var sl := hand_box.get_child(i) as Control
		if sl != null and sl.get_child_count() > 0:
			var cw_i := sl.get_child(0) as CardWidget
			if cw_i != null and cw_i.card != null:
				old_visual_gx[cw_i.card.uid] = cw_i.global_position.x

	# 2. Last: reorder PlayerState.hand and HBoxContainer slot, then synchronously sort slots
	var dragged_slot := hand_box.get_child(cur_slot_idx) as Control
	engine.reorder_hand_card(HUMAN_IDX, card_uid, clamped_target)
	hand_box.move_child(dragged_slot, clamped_target)
	hand_box.notification(Container.NOTIFICATION_SORT_CHILDREN)

	# 3. Invert & Play: keep dragged card under cursor, smoothly tween displaced neighbors to 0
	for i: int in range(n_slots):
		var sl := hand_box.get_child(i) as Control
		if sl == null or sl.get_child_count() == 0:
			continue
		var cw_i := sl.get_child(0) as CardWidget
		if cw_i == null or cw_i.card == null or not old_visual_gx.has(cw_i.card.uid):
			continue
		var prev_gx: float = float(old_visual_gx[cw_i.card.uid])
		if cw_i.card.uid == card_uid:
			if cw_i.top_level:
				cw_i.global_position.x = prev_gx
			else:
				cw_i.position.x = prev_gx - sl.global_position.x
		else:
			cw_i.animate_neighbor_slide(prev_gx - sl.global_position.x)
	_apply_hand_fan(false)
	if not fast_ai:
		DuelAudio.play(&"card_shuffle", 0.0, 0.08)
	return true


func _on_hand_card_channel_clicked(card_uid: int) -> void:
	if not _is_tutorial_action_allowed("channel", card_uid):
		return
	if engine.can_channel_card(HUMAN_IDX, card_uid):
		if engine.channel_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
			net_mgr.send_action("channel", {"uid": card_uid})


func _on_chamber_card_clicked(card_uid: int) -> void:
	if engine.winner != -1:
		return
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX:
		if not _is_tutorial_action_allowed("guard_toggle", card_uid):
			return
		selected_guard_chamber = not selected_guard_chamber
		_refresh_ui()
		return
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if not _is_tutorial_action_allowed("play", card_uid):
			return
		if engine.can_play_card(HUMAN_IDX, card_uid):
			if engine.play_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("play", {"uid": card_uid})


func _on_signature_pressed() -> void:
	if not _is_tutorial_action_allowed("signature"):
		return
	if engine.can_activate_signature(HUMAN_IDX):
		if engine.activate_signature(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("signature")


func _on_undo_channel_pressed() -> void:
	if is_tutorial_match and tutorial_stage < 9:
		if tutorial_overlay != null:
			tutorial_overlay.nudge()
		return
	if engine.can_undo_channel(HUMAN_IDX):
		if engine.undo_last_channel(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("undo_channel")


func _on_end_turn_pressed() -> void:
	if not _is_tutorial_action_allowed("end_turn"):
		return
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if engine.begin_end_phase(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("end_phase")


func _on_confirm_guard_pressed() -> void:
	if not _is_tutorial_action_allowed("confirm_guard"):
		return
	var uids_copy: Array[int] = selected_guard_hand_uids.duplicate()
	var use_ch: bool = selected_guard_chamber
	if engine.submit_guard(HUMAN_IDX, uids_copy, use_ch) and is_online_match and net_mgr != null:
		net_mgr.send_action("guard", {"uids": uids_copy, "chamber": use_ch})


func _swap_channel_order(idx_a: int, idx_b: int) -> void:
	if idx_a < 0 or idx_b < 0 or idx_a >= pending_channel_order_uids.size() or idx_b >= pending_channel_order_uids.size():
		return
	var tmp: int = pending_channel_order_uids[idx_a]
	pending_channel_order_uids[idx_a] = pending_channel_order_uids[idx_b]
	pending_channel_order_uids[idx_b] = tmp
	_refresh_ui()


func _compute_selected_guard_total(human: PlayerState) -> int:
	var total: int = 0
	for uid: int in selected_guard_hand_uids:
		var c: CardInstance = human.find_in_hand(uid)
		if c != null:
			total += c.get_effective_guard(false)
	if selected_guard_chamber and human.chamber != null:
		total += human.chamber.get_effective_guard(true)
	return total


func _pump_ai_if_needed() -> void:
	if is_online_match or ai_busy or engine.winner != -1:
		return
	if engine.get_priority_player() != AI_IDX:
		_restore_default_focus()
		return

	ai_busy = true
	_run_ai_loop()


# ---------------------------------------------------------------------------
# ONLINE 1V1 ROOM & REMOTE ACTION SYNC
# ---------------------------------------------------------------------------

func _on_create_online_room_requested(code: String, hero_id: StringName, deck_ids: Array[StringName]) -> void:
	if net_mgr == null:
		return
	if battle_setup_screen != null:
		battle_setup_screen.set_online_status("Connecting to relay...", false, code)
	net_mgr.connect_to_room(code, hero_id, deck_ids)


func _on_join_online_room_requested(code: String, hero_id: StringName, deck_ids: Array[StringName]) -> void:
	if net_mgr == null:
		return
	if battle_setup_screen != null:
		battle_setup_screen.set_online_status("Joining room %s..." % code, false, code)
	net_mgr.connect_to_room(code, hero_id, deck_ids)


func _on_cancel_online_room_requested() -> void:
	if net_mgr != null:
		net_mgr.disconnect_room()
	if battle_setup_screen != null:
		battle_setup_screen.set_online_status("Ready to create or join a 4-letter room.", false, "")


func _on_online_room_joined(room_code: String, seat: int, peer_count: int) -> void:
	if battle_setup_screen == null:
		return
	if peer_count >= 2:
		battle_setup_screen.set_online_status("Opponent found! Starting match...", false, room_code)
	elif seat == 0:
		battle_setup_screen.set_online_status("Room %s live — waiting for opponent..." % room_code, false, room_code)
	else:
		battle_setup_screen.set_online_status("Joined %s — waiting for host..." % room_code, false, room_code)


func _on_online_peer_joined() -> void:
	if battle_setup_screen != null and battle_setup_screen.visible:
		battle_setup_screen.set_online_status("Opponent connected! Syncing decks...", false, net_mgr.active_room_code)


func _on_online_network_error(msg: String) -> void:
	if battle_setup_screen != null and battle_setup_screen.visible:
		battle_setup_screen.set_online_status(msg, true, "")
	elif is_online_match and engine.winner == -1:
		engine.concede(AI_IDX)


func _on_online_peer_left() -> void:
	if is_online_match and engine.winner == -1:
		engine.concede(AI_IDX)
		if menu_modal_body != null:
			menu_modal_body.text = "Opponent disconnected.\n" + menu_modal_body.text
	elif battle_setup_screen != null and battle_setup_screen.visible:
		battle_setup_screen.set_online_status("Opponent disconnected.", true, "")


func _on_remote_action(op: String, payload: Dictionary) -> void:
	if not is_online_match or engine.winner != -1:
		return
	match op:
		"play":
			engine.play_card(AI_IDX, int(payload.get("uid", -1)))
		"channel":
			engine.channel_card(AI_IDX, int(payload.get("uid", -1)))
		"undo_channel":
			engine.undo_last_channel(AI_IDX)
		"signature":
			engine.activate_signature(AI_IDX)
		"end_phase":
			engine.begin_end_phase(AI_IDX)
		"guard":
			var raw_uids: Array = payload.get("uids", []) as Array
			var uids: Array[int] = []
			for u: Variant in raw_uids:
				uids.append(int(u))
			var use_ch: bool = bool(payload.get("chamber", false))
			engine.submit_guard(AI_IDX, uids, use_ch)
		"flicker_peek":
			engine.resolve_flicker_peek(AI_IDX, bool(payload.get("to_bottom", false)))
		"channel_order":
			var raw_order: Array = payload.get("uids", []) as Array
			var order: Array[int] = []
			for u: Variant in raw_order:
				order.append(int(u))
			engine.submit_channel_order(AI_IDX, order)
		"chamber_step":
			engine.submit_chamber_step(AI_IDX, bool(payload.get("flush", false)), int(payload.get("uid", -1)))
		"concede":
			engine.concede(AI_IDX)


func _compute_ai_step_delay() -> float:
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD:
		return 0.95 * ai_pace_scale # Let player see their Attack card on the table while AI picks Guard
	if engine.phase == DuelTypes.TurnPhase.MAIN:
		var last_kind: String = String(engine.last_event.get("kind", ""))
		match last_kind:
			"combat_resolved":
				return 1.45 * ai_pace_scale # Hold the Attack-vs-Guard Clash animation clearly!
			"technique":
				return 1.15 * ai_pace_scale # Let player read the Technique card the AI played
			"channel":
				return 0.90 * ai_pace_scale # Let player see which card the AI channeled for Charge
			_:
				return 0.85 * ai_pace_scale # Start-of-turn thinking beat
	return 0.55 * ai_pace_scale


func _run_ai_loop() -> void:
	while is_inside_tree() and engine.winner == -1 and engine.get_priority_player() == AI_IDX:
		if not fast_ai:
			await get_tree().create_timer(_compute_ai_step_delay()).timeout
			if not is_inside_tree() or engine.winner != -1 or engine.get_priority_player() != AI_IDX:
				break
		var acted: bool = _step_tutorial_ai() if (is_tutorial_match and engine.turn_number == 2) else DuelAI.step(engine, AI_IDX)
		if not acted:
			break
	ai_busy = false
	if is_inside_tree():
		_restore_default_focus()


func _step_tutorial_ai() -> bool:
	# Script Rival Sera's Turn 2 so she always launches ONE clean 5-Power Ambush Blow (multi-card Guard lesson) and ends turn.
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == AI_IDX:
		var ai_p: PlayerState = engine.players[AI_IDX]
		if ai_p.attacks_played_this_turn == 0:
			var striker: CardInstance = null
			var fuel: CardInstance = null
			for c: CardInstance in ai_p.hand:
				if c.def.id == &"tut_ambush_blow" and striker == null:
					striker = c
			if striker == null:
				# Fallback to highest-Power Attack in hand
				for c: CardInstance in ai_p.hand:
					if c.def.card_type == DuelTypes.CardType.ATTACK and (striker == null or c.def.power > striker.def.power):
						striker = c
			for c: CardInstance in ai_p.hand:
				if c != striker and (fuel == null or c.def.charge > fuel.def.charge):
					fuel = c
			if striker != null:
				if engine.can_play_card(AI_IDX, striker.uid):
					return engine.play_card(AI_IDX, striker.uid)
				if fuel != null and engine.can_channel_card(AI_IDX, fuel.uid):
					return engine.channel_card(AI_IDX, fuel.uid)
		return engine.begin_end_phase(AI_IDX)
	return DuelAI.step(engine, AI_IDX)


# ---------------------------------------------------------------------------
# MODALS & GAMEPAD/KEYBOARD FOCUS MANAGEMENT
# ---------------------------------------------------------------------------

func _fade_in_screen(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.visible = true
	if fast_ai or DisplayServer.get_name() == "headless" or not is_inside_tree():
		ctrl.modulate.a = 1.0
		return
	ctrl.modulate.a = 0.0
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _leave_online_room_if_active() -> void:
	if net_mgr != null and (net_mgr.peer != null or not net_mgr.active_room_code.is_empty()):
		net_mgr.disconnect_room()
	is_online_match = false
	is_tutorial_match = false
	tutorial_stage = 0
	_tutorial_surge_cell_granted = false
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	HUMAN_IDX = 0
	AI_IDX = 1


func show_splash_menu() -> void:
	_leave_online_room_if_active()
	_hide_hover_preview()
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	hero_select_modal.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if splash_menu != null:
		splash_menu.refresh_counts()
		_fade_in_screen(splash_menu)
		splash_menu.focus_default()


func show_heroes_screen(initial_hero_id: StringName = &"") -> void:
	_leave_online_room_if_active()
	_hide_hover_preview()
	DuelAudio.play(&"ui_click", 0.0)
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	hero_select_modal.visible = false
	if splash_menu != null:
		splash_menu.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	if heroes_screen != null:
		heroes_screen.open_screen(initial_hero_id)
		_fade_in_screen(heroes_screen)
		heroes_screen.focus_default()


func show_deckbuilder(deck_id: String = "") -> void:
	_leave_online_room_if_active()
	_hide_hover_preview()
	DuelAudio.play(&"ui_click", 0.0)
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	hero_select_modal.visible = false
	if splash_menu != null:
		splash_menu.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.visible = false
	if deckbuilder_screen != null:
		_fade_in_screen(deckbuilder_screen)
		if deck_id.is_empty():
			deckbuilder_screen.open_hub()
		else:
			deckbuilder_screen.open_editor_for_deck(deck_id)


func show_battle_setup(preselect_deck_id: String = "") -> void:
	_leave_online_room_if_active()
	_hide_hover_preview()
	DuelAudio.play(&"ui_click", 0.0)
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	hero_select_modal.visible = false
	if splash_menu != null:
		splash_menu.visible = false
	if heroes_screen != null:
		heroes_screen.visible = false
	if deckbuilder_screen != null:
		deckbuilder_screen.visible = false
	if battle_setup_screen != null:
		battle_setup_screen.refresh_decks(preselect_deck_id)
		_fade_in_screen(battle_setup_screen)
		battle_setup_screen.focus_default()


func _open_hero_select_modal() -> void:
	_hide_hover_preview()
	menu_modal.visible = false
	scrap_modal.visible = false
	codex_modal.visible = false
	log_modal.visible = false
	hero_select_modal.visible = true
	var first_btn := hero_select_modal.find_child("StartFirst_sera", true, false) as Button
	if first_btn != null:
		first_btn.grab_focus()


func _open_scrap_modal(p_idx: int) -> void:
	if engine.players.size() <= p_idx:
		return
	_hide_hover_preview()
	var p: PlayerState = engine.players[p_idx]
	scrap_modal_title.text = "%s's Scrap Pile (%d cards)" % [p.hero.display_name, p.scrap.size()]
	_clear_children(scrap_modal_grid)
	for c: CardInstance in p.scrap:
		var cw := CardWidget.new()
		cw.setup(c, c.get_base_cost(), false, false, false, false, false, false, 1.0)
		_wire_keyword_tooltip(cw)
		scrap_modal_grid.add_child(cw)
	scrap_modal.visible = true
	var close_b := scrap_modal.find_child("CloseScrapBtn", true, false) as Button
	if close_b != null:
		close_b.grab_focus()


func _open_codex_modal(style_filter: int) -> void:
	_hide_hover_preview()
	codex_filter_style = style_filter
	_refresh_codex_grid()
	codex_modal.visible = true
	var close_b := codex_modal.find_child("CloseCodexBtn", true, false) as Button
	if close_b != null:
		close_b.grab_focus()


func _warm_codex_batch(batch_size: int, max_usec: int = 0) -> void:
	if _codex_warm_done or codex_grid == null:
		return
	var start_usec: int = Time.get_ticks_usec()
	if _codex_sorted_defs.is_empty():
		_codex_sorted_defs = CardCatalog.get_all_deck_cards()
		_codex_sorted_defs.sort_custom(func(a: CardDef, b: CardDef) -> bool:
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
	var end_idx: int = mini(_codex_warm_idx + batch_size, _codex_sorted_defs.size())
	while _codex_warm_idx < end_idx:
		var cdef: CardDef = _codex_sorted_defs[_codex_warm_idx]
		var dummy := CardInstance.new(0, cdef, 0)
		var cw := CardWidget.new()
		cw.allow_hover_tilt = false
		cw.setup(dummy, cdef.cost, false, false, false, false, false, false, 1.0, false)
		_wire_keyword_tooltip(cw)
		codex_grid.add_child(cw)
		_codex_entries.append({
			"def": cdef,
			"widget": cw,
			"hay": (cdef.display_name + " " + cdef.rules_text + " " + DuelTypes.style_name(cdef.style)).to_lower(),
			"rules_lower": cdef.rules_text.to_lower(),
		})
		_codex_warm_idx += 1
		if max_usec > 0 and (Time.get_ticks_usec() - start_usec) >= max_usec:
			break
	if _codex_warm_idx >= _codex_sorted_defs.size():
		_codex_empty_lbl = Label.new()
		_codex_empty_lbl.text = "No cards match your current filters — click Clear Filters to see all %d cards." % _codex_sorted_defs.size()
		_codex_empty_lbl.add_theme_font_size_override("font_size", 16)
		_codex_empty_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
		_codex_empty_lbl.visible = false
		codex_grid.add_child(_codex_empty_lbl)
		_codex_warm_done = true


func _ensure_codex_cards_built() -> void:
	if not _codex_warm_done:
		_warm_codex_batch(999)


func _refresh_codex_grid() -> void:
	_ensure_codex_cards_built()
	for st_key: Variant in codex_style_btns.keys():
		var sb: Button = codex_style_btns[st_key] as Button
		if sb != null:
			var is_sel: bool = (int(st_key) == codex_filter_style)
			DuelTheme.style_action_button(sb, &"accent" if is_sel else &"neutral", is_sel, 7, 10, 4)

	var kw_lower: String = codex_filter_keyword.to_lower()
	var shown: int = 0
	for entry: Dictionary in _codex_entries:
		var cdef: CardDef = entry["def"] as CardDef
		var cw: CardWidget = entry["widget"] as CardWidget
		var ok: bool = true
		if codex_filter_style >= 0 and int(cdef.style) != codex_filter_style:
			ok = false
		elif codex_filter_type >= 0 and int(cdef.card_type) != codex_filter_type:
			ok = false
		elif codex_filter_cost >= 0:
			if codex_filter_cost == 3:
				if cdef.cost < 3:
					ok = false
			elif cdef.cost != codex_filter_cost:
				ok = false
		if ok and codex_filter_charge >= 0 and cdef.charge != codex_filter_charge:
			ok = false
		if ok and not kw_lower.is_empty():
			if codex_filter_keyword == "Chain":
				if not cdef.grants_action:
					ok = false
			elif not String(entry["rules_lower"]).contains(kw_lower):
				ok = false
		if ok and not codex_search_text.is_empty():
			if not String(entry["hay"]).contains(codex_search_text):
				ok = false
		cw.visible = ok
		if ok:
			shown += 1

	if _codex_empty_lbl != null:
		_codex_empty_lbl.visible = (shown == 0)

	var filter_name: String = "All Styles" if codex_filter_style < 0 else DuelTypes.style_name(codex_filter_style as DuelTypes.Style)
	codex_title_lbl.text = "CARD GALLERY — %s (%d / %d)" % [filter_name, shown, _codex_entries.size()]


func _toggle_log_modal() -> void:
	_hide_hover_preview()
	log_modal.visible = not log_modal.visible
	if log_modal.visible:
		var close_b := log_modal.find_child("CloseLogBtn", true, false) as Button
		if close_b != null:
			close_b.grab_focus()
	else:
		_restore_default_focus()


func _toggle_menu_modal() -> void:
	_hide_hover_preview()
	if menu_modal.visible:
		menu_modal.visible = false
		_refresh_tutorial_overlay()
		_restore_default_focus()
		return
	if tutorial_overlay != null:
		tutorial_overlay.visible = false
	menu_modal_title.text = "TUTORIAL PAUSED" if is_tutorial_match else "MENU"
	menu_modal_body.text = ("Online Room %s · Turn %d" % [net_mgr.active_room_code, engine.turn_number]) if is_online_match and net_mgr != null else ("Turn %d" % engine.turn_number)
	var c_btn := menu_modal.find_child("ConcedeBtn", true, false) as Button
	if c_btn != null:
		c_btn.visible = (engine.winner == -1)
	var ng_m_btn := menu_modal.find_child("NextGauntletBtn", true, false) as Button
	if ng_m_btn != null:
		ng_m_btn.visible = false
	var rem_m_btn := menu_modal.find_child("RematchBtn", true, false) as Button
	if rem_m_btn != null:
		rem_m_btn.visible = not is_online_match
	menu_modal.visible = true
	var r_btn := menu_modal.find_child("ResumeBtn", true, false) as Button
	if r_btn != null:
		r_btn.grab_focus()


static func get_gauntlet_crowns() -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(GAUNTLET_SAVE_PATH)
	if not FileAccess.file_exists(abs_p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_p))
	return parsed as Dictionary if parsed is Dictionary else {}


static func save_gauntlet_crown(hero_id: StringName) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var crowns: Dictionary = get_gauntlet_crowns()
	crowns[String(hero_id)] = true
	var abs_p: String = ProjectSettings.globalize_path(GAUNTLET_SAVE_PATH)
	var f: FileAccess = FileAccess.open(abs_p, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(crowns, "\t"))
		f.close()


func start_gauntlet_run(p_hero_id: StringName, p_go_first: bool, p_deck_ids: Array[StringName]) -> void:
	CardCatalog.ensure_initialized()
	gauntlet_rivals.clear()
	for h: HeroDef in CardCatalog.get_all_heroes():
		if h.id != p_hero_id:
			gauntlet_rivals.append(h.id)
	gauntlet_rivals.shuffle()
	gauntlet_stage = 0
	is_gauntlet_run = true
	var first_rival: StringName = gauntlet_rivals[0] if not gauntlet_rivals.is_empty() else &"kade"
	start_selected_match(p_hero_id, p_go_first, first_rival, p_deck_ids)


func _advance_gauntlet_stage() -> void:
	if not is_gauntlet_run:
		return
	gauntlet_stage += 1
	if gauntlet_stage >= gauntlet_rivals.size():
		is_gauntlet_run = false
		show_battle_setup()
		return
	var next_rival: StringName = gauntlet_rivals[gauntlet_stage]
	start_selected_match(human_hero_id, human_goes_first, next_rival, human_deck_card_ids)


func _count_human_overclocked_cards() -> int:
	if engine == null or engine.players.size() <= HUMAN_IDX:
		return 0
	var p: PlayerState = engine.players[HUMAN_IDX]
	var total: int = 0
	for arr: Array[CardInstance] in [p.hand, p.deck, p.scrap, p.channel_zone]:
		for ci: CardInstance in arr:
			if ci.overclock_stacks > 0:
				total += 1
	if p.chamber != null and p.chamber.overclock_stacks > 0:
		total += 1
	return total


func _show_game_over_modal() -> void:
	_hide_hover_preview()
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	DuelAudio.set_ambient_tension(0.0)
	var human_won: bool = (engine.winner == HUMAN_IDX)
	DuelAudio.play(&"victory" if human_won else &"defeat", 0.0, 0.0)

	var has_next_gauntlet: bool = false
	if is_tutorial_match:
		menu_modal_title.text = "TUTORIAL COMPLETE!" if human_won else "TUTORIAL ENDED"
	elif is_gauntlet_run and human_won:
		if gauntlet_stage + 1 < gauntlet_rivals.size():
			has_next_gauntlet = true
			menu_modal_title.text = "👑 STAGE %d/%d CLEARED!" % [gauntlet_stage + 1, gauntlet_rivals.size()]
		else:
			save_gauntlet_crown(human_hero_id)
			if splash_menu != null:
				splash_menu.refresh_counts()
			menu_modal_title.text = "👑 GAUNTLET CONQUERED!"
	else:
		menu_modal_title.text = "VICTORY!" if human_won else "DEFEAT"

	menu_modal_title.add_theme_color_override(
		"font_color",
		DuelTheme.ACCENT_GOLD if (is_gauntlet_run and human_won) else (DuelTheme.ACCENT_PLAYABLE if human_won else DuelTheme.ACCENT_DANGER)
	)
	var oc_count: int = _count_human_overclocked_cards()
	menu_modal_body.text = "%s\nCompleted in %d half-turns (~%d rounds).\n\n⚔ Damage Dealt: %d   •   💥 Biggest Turn: %d\n🛡 Full Blocks: %d   •   ★ Overclocked Cards: %d" % [
		engine.win_reason,
		engine.turn_number,
		maxi(1, engine.turn_number / 2),
		_stat_damage_dealt,
		_stat_biggest_turn_dmg,
		_stat_full_blocks,
		oc_count
	]
	var c_btn := menu_modal.find_child("ConcedeBtn", true, false) as Button
	if c_btn != null:
		c_btn.visible = false
	var ng_btn := menu_modal.find_child("NextGauntletBtn", true, false) as Button
	if ng_btn != null:
		ng_btn.visible = has_next_gauntlet
		if has_next_gauntlet:
			var next_h: HeroDef = CardCatalog.get_hero_def(gauntlet_rivals[gauntlet_stage + 1])
			var next_name: String = next_h.display_name if next_h != null else String(gauntlet_rivals[gauntlet_stage + 1])
			ng_btn.text = "👑  Next Rival: %s (Stage %d/%d) →" % [next_name, gauntlet_stage + 2, gauntlet_rivals.size()]
	var rem_btn := menu_modal.find_child("RematchBtn", true, false) as Button
	if rem_btn != null:
		rem_btn.visible = (not is_online_match) and (not has_next_gauntlet)
	menu_modal.visible = true
	if ng_btn != null and ng_btn.visible:
		ng_btn.grab_focus()
	elif rem_btn != null and rem_btn.visible:
		rem_btn.grab_focus()
	else:
		var r_btn := menu_modal.find_child("ResumeBtn", true, false) as Button
		if r_btn != null:
			r_btn.grab_focus()


func _restore_default_focus() -> void:
	if not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() != null and vp.gui_get_focus_owner().is_visible_in_tree():
		return
	if codex_modal.visible:
		var cb := codex_modal.find_child("CloseCodexBtn", true, false) as Button
		if cb != null:
			cb.grab_focus()
		return
	if log_modal.visible:
		var lb := log_modal.find_child("CloseLogBtn", true, false) as Button
		if lb != null:
			lb.grab_focus()
		return
	if splash_menu != null and splash_menu.visible:
		splash_menu.focus_default()
		return
	if heroes_screen != null and heroes_screen.visible:
		heroes_screen.focus_default()
		return
	if battle_setup_screen != null and battle_setup_screen.visible:
		battle_setup_screen.focus_default()
		return
	if deckbuilder_screen != null and deckbuilder_screen.visible:
		if deckbuilder_screen.editor_view != null and deckbuilder_screen.editor_view.visible and deckbuilder_screen.ed_back_btn != null:
			deckbuilder_screen.ed_back_btn.grab_focus()
		elif deckbuilder_screen.hub_back_btn != null:
			deckbuilder_screen.hub_back_btn.grab_focus()
		return
	if hero_select_modal.visible:
		var fb := hero_select_modal.find_child("StartFirst_sera", true, false) as Button
		if fb != null:
			fb.grab_focus()
		return
	var first_hand_cw: CardWidget = _get_first_hand_card_widget()
	if first_hand_cw != null:
		first_hand_cw.grab_focus()
		return
	if not end_turn_btn.disabled:
		end_turn_btn.grab_focus()
	else:
		menu_btn.grab_focus()


func _get_first_hand_card_widget() -> CardWidget:
	if hand_box == null or hand_box.get_child_count() == 0:
		return null
	var first_child: Node = hand_box.get_child(0)
	if first_child is CardWidget:
		return first_child as CardWidget
	if first_child != null and first_child.get_child_count() > 0 and first_child.get_child(0) is CardWidget:
		return first_child.get_child(0) as CardWidget
	return null
