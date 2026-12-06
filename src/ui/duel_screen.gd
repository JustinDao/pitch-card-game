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

# Pending interactive UI selections
var selected_guard_hand_uids: Array[int] = []
var selected_guard_chamber: bool = false
var pending_channel_order_uids: Array[int] = []
var _channel_stack_row: HBoxContainer = null
var flush_chamber_checked: bool = false
var codex_filter_style: int = -1 # -1 = All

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
var top_stats_lbl: Label
var opp_hp_bar: ProgressBar
var opp_hp_val_lbl: Label
var opp_shield_badge: PanelContainer
var opp_shield_lbl: Label
var opp_pills_box: HBoxContainer
var opp_scrap_btn: Button
var log_toggle_btn: Button
var codex_btn: Button
var new_match_btn: Button
var menu_btn: Button

var phase_banner_lbl: Label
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
	_known_hand_uids.clear()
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
	if not human_goes_first:
		_pump_ai_if_needed()
	else:
		_restore_default_focus()


func start_online_match(cfg: Dictionary) -> void:
	is_online_match = true
	is_tutorial_match = false
	tutorial_stage = 0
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
	_known_hand_uids.clear()
	_last_animated_combat_card_uid = -999
	_last_animated_event_seq = -1
	trauma = 0.0
	log_rich_lbl.clear()
	if turn_log_rich_lbl != null:
		turn_log_rich_lbl.clear()
	_turn_log_turn_number = -1

	engine.start_match(p0_hero, p1_hero, seed_val, start_idx, p0_deck, p1_deck)
	log_toggle_btn.text = "Log (%d)" % engine.event_log.size()
	_restore_default_focus()


func start_tutorial_match() -> void:
	_leave_online_room_if_active()
	is_tutorial_match = true
	tutorial_stage = 0
	HUMAN_IDX = 0
	AI_IDX = 1
	human_hero_id = &"sera"
	ai_hero_id = &"kade"
	human_goes_first = true
	human_deck_card_ids.clear()

	if splash_menu != null:
		splash_menu.visible = false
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
	_known_hand_uids.clear()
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


func _refresh_tutorial_overlay() -> void:
	if tutorial_overlay == null:
		return
	if not is_tutorial_match or engine.players.size() < 2 or engine.winner != -1:
		tutorial_overlay.hide_overlay()
		return
	if menu_modal.visible or settings_modal.visible or codex_modal.visible or scrap_modal.visible or log_modal.visible:
		tutorial_overlay.visible = false
		return

	var human: PlayerState = engine.players[HUMAN_IDX]

	# Step 6: Defending against Kade's 5-Power attack with Multi-Card Guard!
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX and tutorial_stage < 7:
		tutorial_stage = maxi(tutorial_stage, 5)
		var atk_pwr: int = int(engine.combat_ctx.get("attack_power", 5))
		var sel_guard: int = _compute_selected_guard_total(human)
		if selected_guard_hand_uids.is_empty() and not selected_guard_chamber:
			var g_cw: CardWidget = _find_hand_card_widget(&"iron_stance")
			if g_cw == null:
				g_cw = _get_first_hand_card_widget()
			var g_name: String = g_cw.card.def.display_name if g_cw != null and g_cw.card != null else "a card"
			var g_val: int = g_cw.card.def.guard if g_cw != null and g_cw.card != null else 3
			tutorial_overlay.show_step(
				"STEP 6 / 7",
				"DEFEND WITH GUARD",
				"Kade is attacking for %d Power! Most cards have a blue Guard value in the bottom-right. Click %s (%d Guard) to block part of the hit." % [atk_pwr, g_name, g_val],
				g_cw,
				true
			)
		elif sel_guard < atk_pwr and human.hand.size() > selected_guard_hand_uids.size():
			# Prompt a second card to teach Multi-Card Guard!
			var g2_cw: CardWidget = _find_hand_card_widget(&"knuckle_check")
			if g2_cw == null or selected_guard_hand_uids.has(g2_cw.card.uid):
				g2_cw = null
				for i: int in range(hand_box.get_child_count()):
					var sl := hand_box.get_child(i) as Control
					if sl != null and sl.get_child_count() > 0:
						var cand := sl.get_child(0) as CardWidget
						if cand != null and cand.card != null and not selected_guard_hand_uids.has(cand.card.uid) and cand.card.def.id != &"reactor_vent":
							g2_cw = cand
							break
			var g2_name: String = g2_cw.card.def.display_name if g2_cw != null and g2_cw.card != null else "another card"
			var g2_val: int = g2_cw.card.def.guard if g2_cw != null and g2_cw.card != null else 3
			tutorial_overlay.show_step(
				"STEP 6 / 7",
				"MULTI-CARD GUARD",
				"You can block with more than 1 card! Click %s (%d Guard) too — together they reach %d Guard and block all %d damage." % [g2_name, g2_val, sel_guard + g2_val, atk_pwr],
				g2_cw,
				true
			)
		else:
			var confirm_b := arena_action_row.find_child("ConfirmGuardBtn", true, false) as Control
			tutorial_overlay.show_step(
				"STEP 6 / 7",
				"CONFIRM YOUR GUARD",
				"Full block! Cards used to Guard go to your Scrap pile (not your deck), protecting your HP. Click Guard to commit your defense.",
				confirm_b,
				true
			)
		return

	# Rival's turn (non-guard): let player watch Kade clearly
	if engine.active_player != HUMAN_IDX:
		tutorial_overlay.show_free_play("TUTORIAL · Kade's turn — watch his move...")
		return

	# Step 5: End-of-Turn Chamber Step
	if engine.phase == DuelTypes.TurnPhase.END_CHAMBER and tutorial_stage < 5:
		tutorial_stage = 4
		var ch_cw: CardWidget = _find_hand_card_widget(&"haymaker")
		if ch_cw == null:
			ch_cw = _get_first_hand_card_widget()
		tutorial_overlay.show_step(
			"STEP 5 / 7",
			"STASH A CARD IN CHAMBER",
			"At end of turn, you may place 1 card face-down in your Chamber (a 1-card reserve slot you can play or Guard with later). Click Haymaker to Chamber it — its Chambered bonus gives +2 Power!",
			ch_cw,
			true
		)
		return

	# Free-play phase once all 7 core mechanics have been taught
	if tutorial_stage >= 7:
		tutorial_overlay.show_free_play("TUTORIAL · You've got it! Defeat Kade to finish.")
		return

	# Turn 1 Main Phase guided beats (Step 1: Technique/+1 Action -> Step 2: Channel -> Step 3: Attack -> Step 4: End Turn)
	if engine.turn_number == 1 and engine.phase == DuelTypes.TurnPhase.MAIN:
		if human.techniques_played_this_turn == 0 and _find_hand_card_widget(&"arc_capacitor") != null:
			tutorial_stage = 0
			var cap_cw: CardWidget = _find_hand_card_widget(&"arc_capacitor")
			tutorial_overlay.show_step(
				"STEP 1 / 7",
				"ACTIONS & +1 ACTION",
				"You get 1 Action per turn. Playing a card normally spends it, but cards marked ⚡ Chain (some Techniques and some Attacks) refund your Action so you can chain combos! Click Arc Capacitor (0 Cost) to buff your next Attack (+1 Power).",
				cap_cw,
				true
			)
			return

		if human.total_charge() == 0 and human.attacks_played_this_turn == 0:
			tutorial_stage = 1
			var v_cw: CardWidget = _find_hand_card_widget(&"volt_uppercut")
			var ch_btn: Control = v_cw.find_child("ChannelBtn", true, false) as Control if v_cw != null else null
			tutorial_overlay.show_step(
				"STEP 2 / 7",
				"CHANNEL FOR CHARGE",
				"To pay for cards that cost Charge, you can Channel any card in hand. Click Chan +3 on Volt Uppercut — Channeled cards cycle to the bottom of your deck, and cards with Overclock get permanently stronger when they return!",
				ch_btn if ch_btn != null else v_cw,
				true
			)
			return

		if human.attacks_played_this_turn == 0 and _find_hand_card_widget(&"core_slam") != null:
			tutorial_stage = 2
			var slam_cw: CardWidget = _find_hand_card_widget(&"core_slam")
			tutorial_overlay.show_step(
				"STEP 3 / 7",
				"ATTACK & STYLE SYNC",
				"Cards have a Syndicate Style (like Hex or Brawl). Sync [Hex] activates a bonus whenever you Channeled a Hex card this turn — cutting Core Slam's cost from 3 to 2! Click Core Slam to strike for 8 Power.",
				slam_cw,
				true
			)
			return

		tutorial_stage = 3
		tutorial_overlay.show_step(
			"STEP 4 / 7",
			"END YOUR TURN & CYCLE",
			"You're out of Actions! Click End Turn — Channeled cards stack to the bottom of your deck (tracked under YOUR CYCLE on the right) and you draw back up to 4 cards.",
			end_turn_btn,
			true
		)
		return

	# Turn 3 (Player's 2nd turn): Teach Hero Signature, then take training wheels off!
	if engine.turn_number >= 3 and engine.phase == DuelTypes.TurnPhase.MAIN:
		if human.signature_used_this_turn:
			tutorial_stage = 7
			tutorial_overlay.show_free_play("TUTORIAL · You've got it! Defeat Kade to finish.")
			return
		tutorial_stage = 6
		if human.total_charge() < human.hero.signature_cost:
			var r_cw: CardWidget = _find_hand_card_widget(&"reactor_vent")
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
			tutorial_overlay.show_step(
				"STEP 7 / 7",
				"POWER YOUR SIGNATURE",
				"Every Hero has a Signature — a special attack you can use once per turn without spending a card from hand. Click Chan +%d on %s to get Charge for Sera's Piston Jab!" % [r_chg, r_name],
				r_btn if r_btn != null else r_cw,
				true
			)
		else:
			tutorial_overlay.show_step(
				"STEP 7 / 7",
				"UNLEASH YOUR SIGNATURE",
				"Click Signature to fire Piston Jab (3 Power) directly from your Hero! After this, the training wheels come off — use Channel, Sync, Guard, and Chamber to defeat Kade.",
				sig_btn,
				true
			)
		return

	tutorial_overlay.show_free_play("TUTORIAL · Defeat Kade to finish!")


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

	# RIGHT ~25%: Rival Channel Sections + Personal Cycle Tracker (Combat Log hidden by default!)
	var side_col := VBoxContainer.new()
	side_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_col.size_flags_stretch_ratio = 1.0
	side_col.custom_minimum_size = Vector2(305, 0)
	side_col.add_theme_constant_override("separation", 10)
	main_split.add_child(side_col)

	_build_right_sidebar(side_col)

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
	add_child(tutorial_overlay)
	_build_hover_preview_layer()


func _build_navigation_screens() -> void:
	splash_menu = SplashMenu.new()
	splash_menu.visible = false
	splash_menu.battle_requested.connect(func() -> void: show_battle_setup())
	splash_menu.tutorial_requested.connect(start_tutorial_match)
	splash_menu.deckbuilder_requested.connect(func() -> void: show_deckbuilder())
	splash_menu.settings_requested.connect(_open_settings_modal)
	splash_menu.quit_requested.connect(func() -> void: get_tree().quit())
	add_child(splash_menu)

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
			start_selected_match(hid, go_first, rival_id, deck_ids)
	)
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


func _style_hud_button(btn: Button, min_w: float = 0.0, low_noise: bool = false) -> void:
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(min_w, HUD_CTRL_H)
	btn.add_theme_font_size_override("font_size", 14)
	if low_noise:
		btn.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#141a2b"), Color("#2c3754"), 1, 7, 12, 5))
		btn.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#1e2840"), DuelTheme.BORDER_BRASS, 1, 7, 12, 5))
		btn.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
		btn.add_theme_color_override("font_hover_color", DuelTheme.TEXT_PRIMARY)


func _make_hud_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1.0, 26.0)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.color = Color("#26334d")
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


func _make_hud_chip(text: String, border_col: Color = Color("#26334d"), txt_col: Color = DuelTheme.TEXT_MUTED, tip: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(0.0, HUD_CTRL_H)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#121827"), border_col, 1, 7, 12, 4))
	if not tip.is_empty():
		p.tooltip_text = tip
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = Control.CURSOR_HELP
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
	top_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 8, 8))
	parent.add_child(top_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	top_panel.add_child(row)

	var opp_port: Dictionary = _make_framed_portrait(Vector2(48, 48), DuelTheme.BORDER_SUBTLE, true)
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

	top_status_lbl = Label.new()
	top_status_lbl.text = "Rival"
	top_status_lbl.add_theme_font_size_override("font_size", 16)
	top_status_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	top_status_lbl.mouse_default_cursor_shape = Control.CURSOR_HELP
	top_status_lbl.mouse_entered.connect(func() -> void: _show_signature_hover_preview(AI_IDX, top_status_lbl))
	top_status_lbl.mouse_exited.connect(_hide_signature_hover_preview)
	opp_id_col.add_child(top_status_lbl)

	var opp_hp_ui: Dictionary = _make_hp_and_shield_cluster()
	opp_hp_bar = opp_hp_ui["bar"] as ProgressBar
	opp_hp_val_lbl = opp_hp_ui["val_lbl"] as Label
	opp_shield_badge = opp_hp_ui["sh_badge"] as PanelContainer
	opp_shield_lbl = opp_hp_ui["sh_lbl"] as Label
	opp_id_col.add_child(opp_hp_ui["row"] as Control)

	opp_pills_box = HBoxContainer.new()
	opp_pills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opp_pills_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	opp_pills_box.add_theme_constant_override("separation", 8)
	row.add_child(opp_pills_box)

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
	codex_btn.text = "Codex"
	_style_hud_button(codex_btn, 0.0, true)
	codex_btn.pressed.connect(func() -> void: _open_codex_modal(-1))
	row.add_child(codex_btn)

	menu_btn = Button.new()
	menu_btn.text = "Menu"
	_style_hud_button(menu_btn, 0.0, true)
	menu_btn.pressed.connect(_toggle_menu_modal)
	row.add_child(menu_btn)


func _build_center_arena(parent: VBoxContainer) -> void:
	var arena_panel := PanelContainer.new()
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

	# Atmospheric magitech ember particles drifting across the arena
	var ember_holder := Control.new()
	ember_holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ember_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_panel.add_child(ember_holder)
	var embers := CPUParticles2D.new()
	embers.amount = 24
	embers.lifetime = 5.5
	embers.preprocess = 3.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(560.0, 220.0)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 28.0
	embers.gravity = Vector2(0.0, -6.0)
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 22.0
	embers.scale_amount_min = 1.6
	embers.scale_amount_max = 3.6
	embers.color = Color(1.0, 0.85, 0.45, 0.18)
	ember_holder.add_child(embers)

	var arena_pad := MarginContainer.new()
	arena_pad.add_theme_constant_override("margin_left", 14)
	arena_pad.add_theme_constant_override("margin_right", 14)
	arena_pad.add_theme_constant_override("margin_top", 12)
	arena_pad.add_theme_constant_override("margin_bottom", 12)
	arena_panel.add_child(arena_pad)

	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 10)
	arena_pad.add_child(center_vbox)

	phase_banner_lbl = Label.new()
	phase_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phase_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		phase_banner_lbl.add_theme_font_override("font", disp_f)
	phase_banner_lbl.add_theme_font_size_override("font_size", 22)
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
	player_hero_lbl.add_theme_font_size_override("font_size", 16)
	pl_name_row.add_child(player_hero_lbl)

	player_deck_lbl = Label.new()
	player_deck_lbl.text = "Deck 20"
	player_deck_lbl.add_theme_font_size_override("font_size", 13)
	player_deck_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	pl_name_row.add_child(player_deck_lbl)

	player_status_pill = PanelContainer.new()
	player_status_pill.visible = false
	player_status_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	player_status_pill.mouse_default_cursor_shape = Control.CURSOR_HELP
	player_status_pill.tooltip_text = "Revenge Active: You lost HP on your rival's last turn — unlocks Revenge bonuses on Brawl cards and Grudge Hook."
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
	sig_btn.icon = DuelIcon.get_kind_texture(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 15)
	_style_hud_button(sig_btn)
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
	end_turn_btn.text = "End Turn"
	_style_hud_button(end_turn_btn, 118.0)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hud_row.add_child(end_turn_btn)

	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 12)
	vbox.add_child(cards_row)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.name = "HandScroll"
	hand_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hand_scroll.custom_minimum_size = Vector2(0, 308)
	cards_row.add_child(hand_scroll)

	# Margin headroom inside ScrollContainer so hover/drag lift & tilt never clip top/bottom card borders!
	var hand_pad := MarginContainer.new()
	hand_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_pad.add_theme_constant_override("margin_top", 22)
	hand_pad.add_theme_constant_override("margin_bottom", 14)
	hand_pad.add_theme_constant_override("margin_left", 10)
	hand_pad.add_theme_constant_override("margin_right", 10)
	hand_scroll.add_child(hand_pad)

	hand_box = HBoxContainer.new()
	hand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 10)
	hand_pad.add_child(hand_box)

	chamber_holder = VBoxContainer.new()
	chamber_holder.custom_minimum_size = Vector2(202, 308)
	chamber_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_child(chamber_holder)


func _build_right_sidebar(parent: VBoxContainer) -> void:
	# 1. TOP: Rival Public Channel Sections (Exact order inside each turn-section hidden!)
	var rival_panel := PanelContainer.new()
	rival_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rival_panel.size_flags_stretch_ratio = 1.05
	rival_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_SUBTLE, 2, 8, 10))
	parent.add_child(rival_panel)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 5)
	rival_panel.add_child(r_vbox)

	var r_title := Label.new()
	r_title.text = "RIVAL STACK"
	r_title.add_theme_font_size_override("font_size", 14)
	r_title.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
	r_vbox.add_child(r_title)

	rival_cycle_header_lbl = Label.new()
	rival_cycle_header_lbl.text = "20 Deck · 0 Stacked"
	rival_cycle_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rival_cycle_header_lbl.add_theme_font_size_override("font_size", 13)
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
	turn_log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	turn_log_panel.size_flags_stretch_ratio = 0.85
	turn_log_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0e1422"), DuelTheme.BORDER_SUBTLE, 2, 8, 8))
	parent.add_child(turn_log_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 4)
	turn_log_panel.add_child(tl_vbox)

	turn_log_title_lbl = Label.new()
	turn_log_title_lbl.text = "TURN 1 LOG"
	turn_log_title_lbl.add_theme_font_size_override("font_size", 13)
	turn_log_title_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
	tl_vbox.add_child(turn_log_title_lbl)

	turn_log_rich_lbl = RichTextLabel.new()
	turn_log_rich_lbl.bbcode_enabled = true
	turn_log_rich_lbl.scroll_following = true
	turn_log_rich_lbl.meta_underlined = true
	turn_log_rich_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	turn_log_rich_lbl.add_theme_font_size_override("normal_font_size", 13)
	turn_log_rich_lbl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	turn_log_rich_lbl.meta_hover_started.connect(_on_meta_hover_started)
	turn_log_rich_lbl.meta_hover_ended.connect(_on_meta_hover_ended)
	tl_vbox.add_child(turn_log_rich_lbl)

	# 3. BOTTOM: Personal Cycle Tracker Ribbon (Exact ordered stack!)
	var cycle_panel := PanelContainer.new()
	cycle_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cycle_panel.size_flags_stretch_ratio = 1.05
	cycle_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(DuelTheme.PANEL_BG, DuelTheme.BORDER_BRASS, 2, 8, 10))
	parent.add_child(cycle_panel)

	var cycle_vbox := VBoxContainer.new()
	cycle_vbox.add_theme_constant_override("separation", 5)
	cycle_panel.add_child(cycle_vbox)

	var cycle_title := Label.new()
	cycle_title.text = "YOUR CYCLE"
	cycle_title.add_theme_font_size_override("font_size", 14)
	cycle_title.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	cycle_vbox.add_child(cycle_title)

	cycle_header_lbl = Label.new()
	cycle_header_lbl.text = "20 Deck · 0 Stacked"
	cycle_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cycle_header_lbl.add_theme_font_size_override("font_size", 13)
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
	d_rtl.add_theme_font_size_override("normal_font_size", 13)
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
	codex_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	codex_modal.add_theme_stylebox_override("panel", DuelTheme.make_box(Color(0.04, 0.05, 0.09, 0.95), DuelTheme.BORDER_BRASS, 2, 0, 24))
	add_child(codex_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	codex_modal.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)

	codex_title_lbl = Label.new()
	codex_title_lbl.text = "CARD CODEX"
	codex_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codex_title_lbl.add_theme_font_size_override("font_size", 22)
	codex_title_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	header.add_child(codex_title_lbl)

	for f_opt: Dictionary in [
		{"st": -1, "lbl": "All"},
		{"st": int(DuelTypes.Style.COMMON), "lbl": "Common (Any Hero)"},
		{"st": int(DuelTypes.Style.HEX), "lbl": "Hex"},
		{"st": int(DuelTypes.Style.BRAWL), "lbl": "Brawl"},
		{"st": int(DuelTypes.Style.SHADOW), "lbl": "Shadow"},
		{"st": int(DuelTypes.Style.CHEM), "lbl": "Chem"},
		{"st": int(DuelTypes.Style.NULL_STYLE), "lbl": "Null"},
	]:
		var st_val: int = int(f_opt["st"])
		var fb := Button.new()
		fb.text = String(f_opt["lbl"])
		if st_val >= 0:
			fb.icon = DuelIcon.get_style_texture(st_val as DuelTypes.Style, 15)
		fb.pressed.connect(func() -> void: _open_codex_modal(st_val))
		header.add_child(fb)

	var close_b := Button.new()
	close_b.name = "CloseCodexBtn"
	close_b.text = "Close (Esc)"
	close_b.pressed.connect(func() -> void:
		codex_modal.visible = false
		_restore_default_focus()
	)
	header.add_child(close_b)

	var sub := RichTextLabel.new()
	sub.bbcode_enabled = true
	sub.fit_content = true
	sub.scroll_active = false
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("normal_font_size", 14)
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
	concede_now_btn.pressed.connect(func() -> void:
		if engine.winner == -1:
			if is_online_match and net_mgr != null:
				net_mgr.send_action("concede")
			engine.concede(HUMAN_IDX)
	)
	vb.add_child(concede_now_btn)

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


func _show_keyword_reminders_beside(anchor_rect: Rect2, def: CardDef) -> void:
	if keyword_tooltip_vbox == null or def == null:
		return
	var reminders: Array[Dictionary] = DuelIcon.get_card_keyword_reminders(def)
	if reminders.is_empty():
		_hide_keyword_reminders()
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
		title_rtl.add_theme_font_size_override("normal_font_size", 13)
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
		body_rtl.add_theme_font_size_override("normal_font_size", 13)
		body_rtl.add_theme_color_override("default_color", Color("#cbd5e1"))
		body_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_rtl.text = DuelIcon.format_syndicate_bbcode(String(rem["body"]), 12)
		entry_vb.add_child(body_rtl)

	keyword_tooltip_vbox.add_child(card_p)

	keyword_tooltip_vbox.visible = true
	_position_keyword_reminders(anchor_rect)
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
		_position_keyword_reminders(_hovered_keyword_source.get_global_rect())


func _position_keyword_reminders(anchor_rect: Rect2) -> void:
	if keyword_tooltip_vbox == null or not keyword_tooltip_vbox.visible:
		return
	var vp_sz: Vector2 = get_viewport_rect().size
	var min_sz: Vector2 = keyword_tooltip_vbox.get_combined_minimum_size()
	var tip_sz: Vector2 = Vector2(maxf(234.0, min_sz.x), maxf(64.0, min_sz.y))
	keyword_tooltip_vbox.size = tip_sz

	# Prefer right side of the card (Hearthstone style); flip left if near right screen edge
	var x: float = anchor_rect.end.x + 12.0
	if x + tip_sz.x > vp_sz.x - 10.0:
		x = anchor_rect.position.x - tip_sz.x - 12.0
	x = clampf(x, 8.0, maxf(8.0, vp_sz.x - tip_sz.x - 8.0))
	var y: float = clampf(anchor_rect.position.y, 10.0, maxf(10.0, vp_sz.y - tip_sz.y - 12.0))
	keyword_tooltip_vbox.position = Vector2(x, y)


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
	title_rtl.add_theme_font_size_override("normal_font_size", 13)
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
	body_rtl.add_theme_font_size_override("normal_font_size", 13)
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


func _make_signature_plaque(hero: HeroDef, atk_name: String, atk_pwr: int, sz: Vector2) -> PanelContainer:
	var plaque := PanelContainer.new()
	plaque.custom_minimum_size = sz
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.clip_contents = true
	plaque.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#141b2c"), hero.accent_color, 2, 10, 7))

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_theme_constant_override("separation", 5)
	plaque.add_child(vb)

	# 1. Header: Signature Badge + Style Icon + Power
	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 5)
	vb.add_child(hdr)
	hdr.add_child(DuelIcon.make_kind(DuelIcon.Kind.TYPE_SIGNATURE, DuelTheme.ACCENT_GOLD, 14.0))
	hdr.add_child(DuelIcon.make_style(hero.primary_style, 13.0))
	var tag := Label.new()
	tag.text = "SIGNATURE"
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	hdr.add_child(tag)

	var hdr_sp := Control.new()
	hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hdr_sp)

	var pwr_lbl := Label.new()
	pwr_lbl.text = "%d PWR" % atk_pwr
	var disp_f: Font = DuelTheme.get_display_font()
	if disp_f != null:
		pwr_lbl.add_theme_font_override("font", disp_f)
	pwr_lbl.add_theme_font_size_override("font_size", 14)
	pwr_lbl.add_theme_color_override("font_color", Color("#fb923c"))
	hdr.add_child(pwr_lbl)

	# 2. Title
	var sn := Label.new()
	sn.text = atk_name
	sn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if disp_f != null:
		sn.add_theme_font_override("font", disp_f)
	sn.add_theme_font_size_override("font_size", 15)
	sn.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(sn)

	# 3. Art Plate
	var sig_tex: Texture2D = CardWidget.get_card_art_texture(hero.signature_art_path)
	if sig_tex != null:
		var art_frame := PanelContainer.new()
		art_frame.clip_contents = true
		art_frame.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0b101b"), hero.accent_color.darkened(0.15), 1, 6, 0))
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(0.0, 60.0)
		tr.texture = sig_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art_frame.add_child(tr)
		vb.add_child(art_frame)

	# 4. Rules Box (explicit width + fixed height so RichTextLabel never inflates vertically)
	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0c1220"), Color("#1e2b45"), 1, 6, 5))
	vb.add_child(body_panel)

	var rules_rtl := RichTextLabel.new()
	rules_rtl.bbcode_enabled = true
	rules_rtl.fit_content = false
	rules_rtl.scroll_active = false
	rules_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_rtl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules_rtl.custom_minimum_size = Vector2(maxf(140.0, sz.x - 28.0), 56.0)
	rules_rtl.add_theme_font_size_override("normal_font_size", 13)
	rules_rtl.add_theme_color_override("default_color", DuelTheme.TEXT_PRIMARY)
	var clean_sig_txt: String = hero.signature_text.replace("⚡ Chain · ", "")
	var formatted_sig: String = DuelIcon.format_syndicate_bbcode(clean_sig_txt, 12, true)
	if hero.signature_grants_action:
		formatted_sig = "[color=#6ee7b7]⚡ Chain[/color]\n" + formatted_sig
	rules_rtl.text = formatted_sig
	body_panel.add_child(rules_rtl)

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

	if engine.turn_number != _prev_turn_number and engine.active_player == HUMAN_IDX and engine.winner == -1:
		DuelAudio.play(&"turn_start", 0.0, 0.0)

	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and _prev_phase != DuelTypes.TurnPhase.COMBAT_GUARD:
		DuelAudio.play(&"attack_swing", 0.0, 0.06)

	var max_dmg: int = maxi(h_dmg, r_dmg)
	if h_dmg > 0:
		_flash_portrait(player_portrait_mat)
		_spawn_popup(player_portrait_box, "-%d HP" % h_dmg, Color("#ff4d6d"), 22, Vector2(24.0, -14.0))
		add_trauma(0.72 if h_dmg >= 6 else (0.44 if h_dmg >= 3 else 0.24))
	elif h_heal > 0:
		_spawn_popup(player_portrait_box, "+%d HP" % h_heal, DuelTheme.ACCENT_PLAYABLE, 19, Vector2(24.0, -12.0))

	if r_dmg > 0:
		_flash_portrait(opp_portrait_mat)
		_spawn_popup(opp_portrait_box, "-%d HP" % r_dmg, Color("#ff4d6d"), 22, Vector2(24.0, 12.0))
		add_trauma(0.68 if r_dmg >= 6 else (0.40 if r_dmg >= 3 else 0.20))
	elif r_heal > 0:
		_spawn_popup(opp_portrait_box, "+%d HP" % r_heal, DuelTheme.ACCENT_PLAYABLE, 19, Vector2(24.0, 12.0))

	if max_dmg > 0:
		DuelAudio.play(&"hit_impact", 0.0, 0.06)
		if max_dmg >= 3:
			trigger_hit_stop(0.065 if max_dmg >= 5 else 0.04, 0.08)

	if h_sh_broke or r_sh_broke:
		DuelAudio.play(&"shield_break", 0.0, 0.05)

	# Full-block feedback when exiting COMBAT_GUARD with 0 HP lost by defender
	if _prev_phase == DuelTypes.TurnPhase.COMBAT_GUARD and engine.phase != DuelTypes.TurnPhase.COMBAT_GUARD:
		if _prev_defender_idx == HUMAN_IDX and h_dmg <= 0:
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

	top_status_lbl.text = rival.hero.display_name + ("  ●" if prio == AI_IDX and engine.winner == -1 else "")
	top_status_lbl.add_theme_color_override("font_color", rival.hero.accent_color.lightened(0.2))
	_update_hp_and_shield_cluster(
		opp_hp_bar, opp_hp_val_lbl, opp_shield_badge, opp_shield_lbl,
		rival.hp, rival.max_hp, rival.shield
	)
	_clear_children(opp_pills_box)
	var rival_chg: int = rival.total_charge()
	if rival_chg > 0 or engine.active_player == AI_IDX:
		var chg_border: Color = Color("#22d3ee") if rival_chg > 0 else Color("#26334d")
		var chg_txt_c: Color = Color("#67e8f9") if rival_chg > 0 else DuelTheme.TEXT_MUTED
		opp_pills_box.add_child(_make_hud_chip(
			"⚡ %d Chg" % rival_chg, chg_border, chg_txt_c,
			"Rival's Floating Charge: Unspent energy available for cards or Signature this turn."
		))
	if engine.active_player == AI_IDX:
		var act_border: Color = Color("#34d399") if rival.actions_remaining > 0 else Color("#26334d")
		var act_txt_c: Color = Color("#6ee7b7") if rival.actions_remaining > 0 else DuelTheme.TEXT_MUTED
		opp_pills_box.add_child(_make_hud_chip(
			"Act %d" % rival.actions_remaining, act_border, act_txt_c,
			"Rival's Actions Remaining: Playing a non-Chain card spends 1 Action."
		))
	opp_pills_box.add_child(_make_hud_chip(
		"Hand %d" % rival.hand.size(), Color("#2c3c5e"), DuelTheme.TEXT_PRIMARY,
		"Cards currently in your rival's hand."
	))
	opp_pills_box.add_child(_make_hud_chip(
		"Deck %d" % rival.deck.size(), Color("#26334d"), DuelTheme.TEXT_MUTED,
		"Cards remaining in your rival's deck (0 cards causes fatigue damage)."
	))
	if rival.chamber != null:
		opp_pills_box.add_child(_make_hud_chip(
			"Chamber", DuelTheme.BORDER_BRASS, DuelTheme.ACCENT_GOLD,
			"Rival has a face-down card in Chamber: can be played on their turn or flipped as a Counter when Guarding."
		))
	var rival_has_brawl: bool = (rival.hero.primary_style == DuelTypes.Style.BRAWL or rival.hero.secondary_style == DuelTypes.Style.BRAWL)
	if rival.took_hp_damage_since_last_turn and rival_has_brawl:
		opp_pills_box.add_child(_make_hud_chip(
			"REVENGE", Color("#f43f5e"), Color("#fecdd3"),
			"Revenge Active: Rival lost HP last turn — unlocks Revenge bonuses on Brawl cards and Grudge Hook."
		))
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
	sig_btn.text = "%s (%d)" % [
		human.hero.signature_name,
		human.get_signature_cost(),
	]
	sig_btn.tooltip_text = ""
	sig_btn.disabled = not can_sig
	if can_sig:
		sig_btn.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#2b210e"), DuelTheme.ACCENT_GOLD, 2, 7, 12, 5))
		sig_btn.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#3d2f14"), Color("#fde047"), 2, 7, 12, 5))
		sig_btn.add_theme_color_override("font_color", Color("#fef3c7"))
	else:
		sig_btn.remove_theme_stylebox_override("normal")
		sig_btn.remove_theme_stylebox_override("hover")
		sig_btn.remove_theme_color_override("font_color")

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
	if can_end_turn and human.actions_remaining <= 0:
		# Primary green CTA pulse when out of Actions (Slay the Spire / Hearthstone cue)
		end_turn_btn.add_theme_stylebox_override("normal", DuelTheme.make_pill_box(Color("#123c2d"), DuelTheme.ACCENT_PLAYABLE, 2, 7, 14, 5))
		end_turn_btn.add_theme_stylebox_override("hover", DuelTheme.make_pill_box(Color("#19523e"), Color("#6ee7b7"), 2, 7, 14, 5))
		end_turn_btn.add_theme_color_override("font_color", Color("#ecfdf5"))
	else:
		end_turn_btn.remove_theme_stylebox_override("normal")
		end_turn_btn.remove_theme_stylebox_override("hover")
		end_turn_btn.remove_theme_color_override("font_color")

	# Action Point + Compact Charge Orbs (all locked to exact HUD_CTRL_H = 36px height!)
	_clear_children(charge_box)
	_hud_charge_orbs.clear()
	var act_pill := PanelContainer.new()
	_hud_act_pill = act_pill
	act_pill.custom_minimum_size = Vector2(0.0, HUD_CTRL_H)
	act_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var has_act: bool = (human.actions_remaining > 0 and engine.active_player == HUMAN_IDX)
	act_pill.add_theme_stylebox_override(
		"panel",
		DuelTheme.make_pill_box(
			Color("#12362a") if has_act else Color("#141926"),
			DuelTheme.ACCENT_PLAYABLE if has_act else DuelTheme.BORDER_SUBTLE,
			2 if has_act else 1, 7, 12, 4
		)
	)
	var act_lbl := Label.new()
	act_lbl.text = "⚡ %d" % human.actions_remaining
	act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	act_lbl.tooltip_text = "Actions remaining this turn"
	act_lbl.add_theme_font_size_override("font_size", 14)
	act_lbl.add_theme_color_override("font_color", Color("#a7f3d0") if has_act else DuelTheme.TEXT_MUTED)
	act_pill.add_child(act_lbl)
	charge_box.add_child(act_pill)

	var chg_panel := PanelContainer.new()
	chg_panel.custom_minimum_size = Vector2(0.0, HUD_CTRL_H)
	chg_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chg_panel.add_theme_stylebox_override("panel", DuelTheme.make_pill_box(Color("#101624"), Color("#26334d"), 1, 7, 12, 4))
	var chg_h := HBoxContainer.new()
	chg_h.alignment = BoxContainer.ALIGNMENT_CENTER
	chg_h.add_theme_constant_override("separation", 6)
	chg_panel.add_child(chg_h)

	var chg_lbl := Label.new()
	chg_lbl.text = "Charge %d" % human.total_charge()
	chg_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chg_lbl.add_theme_font_size_override("font_size", 14)
	chg_lbl.add_theme_color_override("font_color", DuelTheme.TEXT_PRIMARY if human.total_charge() > 0 else DuelTheme.TEXT_MUTED)
	chg_h.add_child(chg_lbl)

	for st: DuelTypes.Style in human.charge_pips:
		var orb := PanelContainer.new()
		var scol: Color = DuelTypes.style_color(st)
		orb.custom_minimum_size = Vector2(22, 22)
		orb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		orb.tooltip_text = "%s Charge" % DuelTypes.style_name(st)
		orb.add_theme_stylebox_override("panel", DuelTheme.make_box(scol.darkened(0.45), scol, 2, 11, 2))
		var orb_c := CenterContainer.new()
		orb_c.add_child(DuelIcon.make_style(st, 12.0))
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

	# 5. Right Sidebar: Rival Channel Sections + Your Cycle Tracker
	_refresh_rival_channel_tracker(rival)
	_refresh_cycle_tracker(human)
	_refresh_tutorial_overlay()
	_restore_default_focus.call_deferred()


func _refresh_center_arena(human: PlayerState, rival: PlayerState) -> void:
	_clear_children(arena_detail_box)
	_clear_children(arena_action_row)

	if engine.winner != -1:
		phase_banner_lbl.text = engine.win_reason
		return

	match engine.phase:
		DuelTypes.TurnPhase.MAIN:
			var showed_spotlight: bool = _render_last_event_spotlight(human, rival)
			if engine.active_player == HUMAN_IDX:
				if not showed_spotlight:
					phase_banner_lbl.text = "YOUR TURN"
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

			# Visual Combat Clash Row: Attacker Portrait -> Attack Card / Signature Plaque -> Defender Portrait
			var clash_row := HBoxContainer.new()
			clash_row.alignment = BoxContainer.ALIGNMENT_CENTER
			clash_row.add_theme_constant_override("separation", 18)
			arena_detail_box.add_child(clash_row)

			var atk_port: Dictionary = _make_framed_portrait(Vector2(76, 76), atk_p.hero.accent_color, false)
			(atk_port["tex"] as TextureRect).texture = _get_hero_portrait(atk_p.hero.id)
			(atk_port["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			clash_row.add_child(atk_port["box"] as PanelContainer)

			var sword_lbl := Label.new()
			sword_lbl.text = "%d PWR ▶" % atk_pwr
			sword_lbl.add_theme_font_size_override("font_size", 18)
			sword_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
			clash_row.add_child(sword_lbl)

			if atk_card != null:
				var atk_cw := CardWidget.new()
				atk_cw.setup(atk_card, atk_card.get_base_cost(), false, false, false, false, false, false, 1.0, false)
				_wire_card_hover(atk_cw, atk_card)
				var do_lunge: bool = (not fast_ai and _last_animated_combat_card_uid != atk_card.uid)
				if do_lunge:
					_last_animated_combat_card_uid = atk_card.uid
				clash_row.add_child(_wrap_animated_slot(atk_cw, atk_cw.custom_minimum_size, Vector2(-34.0, 0.0), Vector2(14.0, 0.0), do_lunge))
			else:
				var sig_plaque: PanelContainer = _make_signature_plaque(atk_p.hero, atk_name, atk_pwr, Vector2(228, 320))
				clash_row.add_child(_wrap_animated_slot(sig_plaque, sig_plaque.custom_minimum_size, Vector2(-30.0, 0.0), Vector2(12.0, 0.0), not fast_ai))

			var vs_lbl := Label.new()
			vs_lbl.text = "▶"
			vs_lbl.add_theme_font_size_override("font_size", 18)
			vs_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GUARD)
			clash_row.add_child(vs_lbl)

			var def_port: Dictionary = _make_framed_portrait(Vector2(76, 76), def_p.hero.accent_color, false)
			(def_port["tex"] as TextureRect).texture = _get_hero_portrait(def_p.hero.id)
			(def_port["box"] as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			clash_row.add_child(def_port["box"] as PanelContainer)

			if def_idx == HUMAN_IDX:
				var sel_guard: int = _compute_selected_guard_total(human)
				var eff_shield: int = 0 if ignore_sh else human.shield
				var net_dmg: int = maxi(0, maxi(0, atk_pwr - sel_guard) - eff_shield)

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
				confirm_btn.text = "Guard (%d)" % sel_guard if sel_guard > 0 else "Take Hit"
				confirm_btn.custom_minimum_size = Vector2(180, 40)
				confirm_btn.pressed.connect(_on_confirm_guard_pressed)
				arena_action_row.add_child(confirm_btn)

				if not selected_guard_hand_uids.is_empty() or selected_guard_chamber:
					var clear_btn := Button.new()
					clear_btn.text = "Clear"
					clear_btn.pressed.connect(func() -> void:
						selected_guard_hand_uids.clear()
						selected_guard_chamber = false
						_refresh_ui()
					)
					arena_action_row.add_child(clear_btn)
			else:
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
				ok_btn.text = "Confirm Channel Stack"
				ok_btn.pressed.connect(func() -> void:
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
					flush_btn.pressed.connect(func() -> void:
						flush_chamber_checked = not flush_chamber_checked
						_refresh_ui()
					)
					arena_action_row.add_child(flush_btn)

				var skip_btn := Button.new()
				skip_btn.text = "Done"
				skip_btn.custom_minimum_size = Vector2(120, 38)
				skip_btn.pressed.connect(func() -> void:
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
			acw.setup(atk_card, atk_card.get_base_cost(), false, false, false, false, false, false, 1.0, false)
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
		tcw.setup(t_card, t_card.get_base_cost(), false, false, false, false, false, false, 1.0, false)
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
		var cw := CardWidget.new()
		cw.allow_drag_reorder = true
		var eff_cost: int = engine.get_card_effective_cost(HUMAN_IDX, c)
		var can_play: bool = engine.can_play_card(HUMAN_IDX, c.uid)
		var can_channel: bool = engine.can_channel_card(HUMAN_IDX, c.uid)
		var g_sel: bool = selected_guard_hand_uids.has(c.uid)
		var can_chamber_this: bool = is_chamber_pick and engine.can_chamber_card(HUMAN_IDX, c.uid)
		cw.setup(c, eff_cost, can_play, can_channel, is_human_guard, g_sel, false, can_chamber_this, 1.0)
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

	var ch_lbl := Label.new()
	ch_lbl.text = "CHAMBER"
	ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch_lbl.add_theme_font_size_override("font_size", 13)
	ch_lbl.add_theme_color_override("font_color", DuelTheme.ACCENT_GOLD)
	chamber_holder.add_child(ch_lbl)

	if human.chamber == null:
		var empty_box := PanelContainer.new()
		empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_box.add_theme_stylebox_override("panel", DuelTheme.make_box(Color("#0e1320"), DuelTheme.BORDER_SUBTLE, 1, 8, 8))
		var el := Label.new()
		el.text = "Empty"
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		el.add_theme_font_size_override("font_size", 14)
		el.add_theme_color_override("font_color", DuelTheme.TEXT_MUTED)
		empty_box.add_child(el)
		chamber_holder.add_child(empty_box)
	else:
		var ch_w := CardWidget.new()
		var ch_cost: int = engine.get_card_effective_cost(HUMAN_IDX, human.chamber)
		var ch_play: bool = engine.can_play_card(HUMAN_IDX, human.chamber.uid)
		ch_w.setup(human.chamber, ch_cost, ch_play, false, is_human_guard, selected_guard_chamber, true, false, 1.0)
		ch_w.primary_clicked.connect(_on_chamber_card_clicked)
		_wire_keyword_tooltip(ch_w)
		chamber_holder.add_child(ch_w)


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
		if selected_guard_hand_uids.has(card_uid):
			selected_guard_hand_uids.erase(card_uid)
		else:
			selected_guard_hand_uids.append(card_uid)
		_refresh_ui()
		return

	if engine.phase == DuelTypes.TurnPhase.END_CHAMBER and engine.active_player == HUMAN_IDX:
		if (human.chamber == null or flush_chamber_checked) and engine.can_chamber_card(HUMAN_IDX, card_uid):
			var fl: bool = flush_chamber_checked
			if engine.submit_chamber_step(HUMAN_IDX, fl, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("chamber_step", {"flush": fl, "uid": card_uid})
		return

	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if engine.can_play_card(HUMAN_IDX, card_uid):
			if engine.play_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("play", {"uid": card_uid})


func _on_hand_card_drag_started(_card_uid: int, _gpos: Vector2) -> void:
	_hide_hover_preview()


func _on_hand_card_drag_moved(card_uid: int, _gpos: Vector2) -> void:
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


func _on_hand_card_drag_ended(_card_uid: int) -> void:
	pass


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


func _on_channel_card_drag_ended(_card_uid: int) -> void:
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
			cw_i.position.x = prev_gx - sl.global_position.x
		else:
			cw_i.animate_neighbor_slide(prev_gx - sl.global_position.x)
	if not fast_ai:
		DuelAudio.play(&"card_shuffle", 0.0, 0.08)
	return true


func _on_hand_card_channel_clicked(card_uid: int) -> void:
	if engine.can_channel_card(HUMAN_IDX, card_uid):
		if engine.channel_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
			net_mgr.send_action("channel", {"uid": card_uid})


func _on_chamber_card_clicked(card_uid: int) -> void:
	if engine.winner != -1:
		return
	if engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD and int(engine.combat_ctx.get("defender_idx", -1)) == HUMAN_IDX:
		selected_guard_chamber = not selected_guard_chamber
		_refresh_ui()
		return
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if engine.can_play_card(HUMAN_IDX, card_uid):
			if engine.play_card(HUMAN_IDX, card_uid) and is_online_match and net_mgr != null:
				net_mgr.send_action("play", {"uid": card_uid})


func _on_signature_pressed() -> void:
	if engine.can_activate_signature(HUMAN_IDX):
		if engine.activate_signature(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("signature")


func _on_undo_channel_pressed() -> void:
	if engine.can_undo_channel(HUMAN_IDX):
		if engine.undo_last_channel(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("undo_channel")


func _on_end_turn_pressed() -> void:
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == HUMAN_IDX:
		if engine.begin_end_phase(HUMAN_IDX) and is_online_match and net_mgr != null:
			net_mgr.send_action("end_phase")


func _on_confirm_guard_pressed() -> void:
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
	# Script Kade's Turn 2 so he always launches ONE clean 5-Power Quickdraw Lunge (multi-card Guard lesson) and ends turn.
	if engine.phase == DuelTypes.TurnPhase.MAIN and engine.active_player == AI_IDX:
		var ai_p: PlayerState = engine.players[AI_IDX]
		if ai_p.attacks_played_this_turn == 0:
			var lunge: CardInstance = null
			var fuel: CardInstance = null
			for c: CardInstance in ai_p.hand:
				if c.def.id == &"quickdraw_lunge" and lunge == null:
					lunge = c
				elif fuel == null or c.def.charge > fuel.def.charge:
					fuel = c
			if lunge != null:
				if engine.can_play_card(AI_IDX, lunge.uid):
					return engine.play_card(AI_IDX, lunge.uid)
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
	if splash_menu != null:
		splash_menu.refresh_counts()
		_fade_in_screen(splash_menu)
		splash_menu.focus_default()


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
	_clear_children(codex_grid)
	var all_defs: Array[CardDef] = CardCatalog.get_all_deck_cards()
	all_defs.sort_custom(func(a: CardDef, b: CardDef) -> bool:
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
	var shown: int = 0
	for cdef: CardDef in all_defs:
		if style_filter >= 0 and int(cdef.style) != style_filter:
			continue
		var dummy := CardInstance.new(0, cdef, 0)
		var cw := CardWidget.new()
		cw.setup(dummy, cdef.cost, false, false, false, false, false, false, 1.0)
		_wire_keyword_tooltip(cw)
		codex_grid.add_child(cw)
		shown += 1

	var filter_name: String = "All Styles" if style_filter < 0 else DuelTypes.style_name(style_filter as DuelTypes.Style)
	codex_title_lbl.text = "CARD CODEX — %s (%d cards)" % [filter_name, shown]
	codex_modal.visible = true
	var close_b := codex_modal.find_child("CloseCodexBtn", true, false) as Button
	if close_b != null:
		close_b.grab_focus()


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
	var rem_m_btn := menu_modal.find_child("RematchBtn", true, false) as Button
	if rem_m_btn != null:
		rem_m_btn.visible = not is_online_match
	menu_modal.visible = true
	var r_btn := menu_modal.find_child("ResumeBtn", true, false) as Button
	if r_btn != null:
		r_btn.grab_focus()


func _show_game_over_modal() -> void:
	_hide_hover_preview()
	if tutorial_overlay != null:
		tutorial_overlay.hide_overlay()
	var human_won: bool = (engine.winner == HUMAN_IDX)
	DuelAudio.play(&"victory" if human_won else &"defeat", 0.0, 0.0)
	if is_tutorial_match:
		menu_modal_title.text = "TUTORIAL COMPLETE!" if human_won else "TUTORIAL ENDED"
	else:
		menu_modal_title.text = "VICTORY!" if human_won else "DEFEAT"
	menu_modal_title.add_theme_color_override(
		"font_color",
		DuelTheme.ACCENT_PLAYABLE if human_won else DuelTheme.ACCENT_DANGER
	)
	menu_modal_body.text = "%s\nCompleted in %d half-turns (~%d rounds)." % [
		engine.win_reason, engine.turn_number, maxi(1, engine.turn_number / 2)
	]
	var c_btn := menu_modal.find_child("ConcedeBtn", true, false) as Button
	if c_btn != null:
		c_btn.visible = false
	var rem_btn := menu_modal.find_child("RematchBtn", true, false) as Button
	if rem_btn != null:
		rem_btn.visible = not is_online_match
	menu_modal.visible = true
	if rem_btn != null and rem_btn.visible:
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
