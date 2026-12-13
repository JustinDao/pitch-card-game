extends SceneTree

# Comprehensive UX, Interaction, Drag-and-Drop, Stat-Plate, Gallery, Symbol-Purity & Mechanics Regression Suite.
# Runs headlessly via: godot --headless --path . --script tests/test_ux_regressions.gd

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func _pump(frames: int = 2) -> void:
	for _i: int in range(frames):
		await process_frame


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	CardCatalog.ensure_initialized()
	root.size = Vector2i(1920, 1080)

	var screen := DuelScreen.new()
	screen.fast_ai = true
	root.add_child(screen)
	await _pump(3)

	# -----------------------------------------------------------------------
	# 1. DRAG-AND-DROP VISIBILITY & TOP_LEVEL ESCAPE (Never clipped by HandScroll!)
	# -----------------------------------------------------------------------
	screen.start_selected_match(&"sera", true, &"orin")
	await _pump(3)
	var human: PlayerState = screen.engine.players[0]
	_assert(screen.hand_box.get_child_count() == 4, "Match starts with 4 rendered cards in hand_box")

	# Pick a card in hand and begin drag -> MUST set top_level = true & z_index >= 90 to escape HandScroll clipping!
	var slot0 := screen.hand_box.get_child(0) as Control
	var cw0 := slot0.get_child(0) as CardWidget
	_assert(cw0 != null and cw0.allow_drag_to_play, "Main-phase hand card allows drag-to-play/channel")
	cw0._begin_drag(cw0.global_position + Vector2(20, 20))
	_assert(cw0.top_level, "Dragged CardWidget MUST set top_level = true to escape ScrollContainer clip_contents")
	_assert(cw0.z_index >= 90, "Dragged CardWidget MUST render above Arena drop overlay (z_index >= 90)")
	_assert(screen.drag_drop_overlay.visible, "Dragging hand card opens drag_drop_overlay")
	# Regression check: reordering hand while top_level=true MUST keep dragged card's global X (never jump to left edge!)
	var pre_reorder_gx: float = cw0.global_position.x
	screen.reorder_hand_visual(cw0.card.uid, 2)
	_assert(
		absf(cw0.global_position.x - pre_reorder_gx) < 1.0,
		"Reordering hand while top_level=true preserves dragged card global X (got %.1f vs %.1f)" % [cw0.global_position.x, pre_reorder_gx]
	)
	screen.reorder_hand_visual(cw0.card.uid, 0)

	# Verify Channel drop zone does NOT expand across Arena when card cannot be played!
	var unplayable_cw: CardWidget = null
	for i: int in range(screen.hand_box.get_child_count()):
		var sl := screen.hand_box.get_child(i) as Control
		var cand := sl.get_child(0) as CardWidget
		if cand != null and not screen.engine.can_play_card(0, cand.card.uid) and screen.engine.can_channel_card(0, cand.card.uid):
			unplayable_cw = cand
			break
	cw0._finish_drag()
	await _pump(1)
	_assert(not cw0.top_level, "Finishing drag restores top_level = false on CardWidget")
	if unplayable_cw != null:
		unplayable_cw._begin_drag(unplayable_cw.global_position + Vector2(20, 20))
		_assert(
			screen.drag_play_zone.visible and screen.drag_play_zone.modulate.a < 0.05 and screen.drag_chan_zone.visible,
			"Unplayable card keeps drag_play_zone space reserved (alpha=0) so Channel zone stays fixed width"
		)
		unplayable_cw._finish_drag()
		await _pump(1)

	# Verify Drag-to-Channel actually channels the card when dropped on drag_chan_zone!
	var pre_chg: int = human.total_charge()
	var drag_uid: int = cw0.card.uid
	var chan_center: Vector2 = screen.drag_chan_zone.get_global_rect().get_center()
	screen._on_hand_card_drag_started(drag_uid, cw0.global_position)
	screen._on_hand_card_drag_ended(drag_uid, chan_center)
	await _pump(2)
	_assert(human.total_charge() > pre_chg, "Dropping dragged card on drag_chan_zone channels it for Charge")

	# -----------------------------------------------------------------------
	# 2. DOUBLE-CLICK TO PLAY VS SINGLE-CLICK IN MAIN PHASE
	# -----------------------------------------------------------------------
	var playable_cw: CardWidget = null
	for i: int in range(screen.hand_box.get_child_count()):
		var sl := screen.hand_box.get_child(i) as Control
		var cand := sl.get_child(0) as CardWidget
		if cand != null and screen.engine.can_play_card(0, cand.card.uid):
			playable_cw = cand
			break
	if playable_cw != null:
		var pre_hand_n: int = human.hand.size()
		var mb_single := InputEventMouseButton.new()
		mb_single.button_index = MOUSE_BUTTON_LEFT
		mb_single.pressed = true
		mb_single.double_click = false
		mb_single.position = Vector2(40, 40)
		mb_single.global_position = playable_cw.global_position + Vector2(40, 40)
		playable_cw._gui_input(mb_single)
		var mb_rel := InputEventMouseButton.new()
		mb_rel.button_index = MOUSE_BUTTON_LEFT
		mb_rel.pressed = false
		mb_rel.position = Vector2(40, 40)
		playable_cw._gui_input(mb_rel)
		await _pump(1)
		_assert(human.hand.size() == pre_hand_n, "Single-clicking a hand card face in Main Phase does NOT accidentally play it")

		var mb_dbl := InputEventMouseButton.new()
		mb_dbl.button_index = MOUSE_BUTTON_LEFT
		mb_dbl.pressed = true
		mb_dbl.double_click = true
		mb_dbl.position = Vector2(40, 40)
		playable_cw._gui_input(mb_dbl)
		await _pump(2)
		_assert(human.hand.size() < pre_hand_n, "Double-clicking a playable hand card face plays it")

	# -----------------------------------------------------------------------
	# 3. STAGED GUARD ZONE, BIDIRECTIONAL DRAG-TO-GUARD, SHIELD & CHAMBER LOCK
	# -----------------------------------------------------------------------
	var ch_empty_sz: Vector2 = screen.chamber_holder.custom_minimum_size
	_assert(ch_empty_sz == Vector2(228, 378), "Chamber holder locked to 228x378")

	# Force a deterministic COMBAT_GUARD state with Shield + Chamber card to test all Guard UX!
	screen.engine.phase = DuelTypes.TurnPhase.COMBAT_GUARD
	screen.engine.active_player = 1
	human.shield = 2
	var sample_atk_def: CardDef = CardCatalog.get_card_def(&"core_slam")
	var sample_atk := CardInstance.new(9001, sample_atk_def, 1)
	screen.engine.combat_ctx = {
		"attacker_idx": 1,
		"defender_idx": 0,
		"card": sample_atk,
		"attack_name": "Core Slam",
		"attack_power": 8,
		"ignore_shield": false,
		"on_hit_summary": "",
	}
	screen.selected_guard_hand_uids.clear()
	screen.selected_guard_chamber = false
	screen._refresh_ui()
	await _pump(2)

	var hand_before_guard: int = screen.hand_box.get_child_count()
	_assert(hand_before_guard >= 1, "At least 1 hand card available during COMBAT_GUARD")
	var g_slot := screen.hand_box.get_child(0) as Control
	var g_cw := g_slot.get_child(0) as CardWidget
	var hand_scroll_n := screen.find_child("HandScroll", true, false) as Control
	_assert(
		hand_scroll_n != null and g_cw.get_global_rect().end.y <= hand_scroll_n.get_global_rect().end.y + 1.0,
		"Hand card bottom (including Guard button) is NOT clipped by HandScroll during COMBAT_GUARD"
	)
	var g_uid: int = g_cw.card.uid
	_assert(g_cw.allow_drag_to_play, "Hand card allows drag-to-guard during COMBAT_GUARD")

	# Drag-to-Guard into Arena
	var arena_mid: Vector2 = screen.arena_panel_ref.get_global_rect().get_center()
	screen._on_hand_card_drag_started(g_uid, g_cw.global_position)
	_assert(screen.drag_drop_overlay.visible and not screen.drag_chan_zone.visible, "COMBAT_GUARD drag shows single blue Guard drop zone")
	screen._on_hand_card_drag_ended(g_uid, arena_mid)
	await _pump(2)
	_assert(screen.selected_guard_hand_uids.has(g_uid), "Dropping hand card in Arena stages it to Guard")
	_assert(screen.hand_box.get_child_count() == hand_before_guard - 1, "Staged Guard card is visually removed from hand_box")

	# Verify Staged Guard card exists in Arena, is interactive, and drags back to hand!
	var staged_slot := screen.arena_detail_box.find_child("StagedGuardSlot_%d" % g_uid, true, false) as Control
	_assert(staged_slot != null and staged_slot.get_child_count() > 0, "Staged Guard card is rendered in Arena next to attacking card")
	var staged_cw := staged_slot.get_child(0) as CardWidget
	_assert(staged_cw.interactive_hover and staged_cw.allow_drag_anywhere, "Staged Guard card is interactive and draggable back to hand")
	staged_cw._begin_drag(staged_cw.global_position + Vector2(20, 20))
	_assert(staged_cw.top_level, "Dragging staged Guard card downward sets top_level = true")
	staged_cw.top_level = false
	staged_cw.is_being_dragged = false
	var below_arena := Vector2(arena_mid.x, screen.arena_panel_ref.get_global_rect().end.y + 80.0)
	screen._on_staged_guard_drag_ended(g_uid, below_arena, false)
	await _pump(2)
	_assert(not screen.selected_guard_hand_uids.has(g_uid), "Dragging staged Guard card below Arena returns it to hand")
	_assert(screen.hand_box.get_child_count() == hand_before_guard, "Returned Guard card reappears in hand_box")

	# -----------------------------------------------------------------------
	# 4. BUFFED / DISCOUNTED STAT PLATES (Cost -1, Power +2, Guard +1)
	# -----------------------------------------------------------------------
	var cs_inst := CardInstance.new(9100, CardCatalog.get_card_def(&"core_slam"), 0)
	var buff_cw := CardWidget.new()
	buff_cw.setup(cs_inst, 2, true, true, false, false, false, false, 1.0, false, 9, 4)
	root.add_child(buff_cw)
	await _pump(1)
	var cost_p: Control = buff_cw.find_child("CostPlate", true, false) as Control
	var pwr_p: Control = buff_cw.find_child("PowerPlate", true, false) as Control
	var grd_p: Control = buff_cw.find_child("GuardPlate", true, false) as Control
	_assert(cost_p != null and pwr_p != null and grd_p != null, "CardWidget exposes CostPlate, PowerPlate, GuardPlate")
	var found_cost_delta: bool = false
	var found_pwr_delta: bool = false
	var found_grd_delta: bool = false
	for l: Node in cost_p.find_children("*", "Label", true, false):
		if (l as Label).text == "-1":
			found_cost_delta = true
	for l: Node in pwr_p.find_children("*", "Label", true, false):
		if (l as Label).text == "+2":
			found_pwr_delta = true
	for l: Node in grd_p.find_children("*", "Label", true, false):
		if (l as Label).text == "+1":
			found_grd_delta = true
	_assert(found_cost_delta, "Discounted CostPlate renders -1 delta badge")
	_assert(found_pwr_delta, "Buffed PowerPlate renders +2 delta badge")
	_assert(found_grd_delta, "Buffed GuardPlate renders +1 delta badge")
	buff_cw.queue_free()

	# -----------------------------------------------------------------------
	# 5. CARD GALLERY POOLING, STATIC CARDS & LIVE FILTERS
	# -----------------------------------------------------------------------
	screen._open_codex_modal(-1)
	await _pump(2)
	_assert(screen.codex_modal.visible, "Card Gallery modal opens cleanly")
	_assert(
		screen._codex_entries.size() == CardCatalog.get_all_deck_cards().size() and screen._codex_entries.size() >= 135,
		"Card Gallery pools all %d deck-legal cards (excluding tutorial-only/ephemeral)" % CardCatalog.get_all_deck_cards().size()
	)
	var all_static: bool = true
	for entry: Dictionary in screen._codex_entries:
		var gc: CardWidget = entry["widget"] as CardWidget
		if gc.allow_hover_tilt:
			all_static = false
			break
	_assert(all_static, "All 136 Card Gallery widgets have allow_hover_tilt = false (static grid)")
	screen.codex_search_text = "iron buckler"
	screen._refresh_codex_grid()
	var vis_cnt: int = 0
	for entry: Dictionary in screen._codex_entries:
		if (entry["widget"] as CardWidget).visible:
			vis_cnt += 1
	_assert(vis_cnt == 1, "Gallery live search filters down to exact match (Iron Buckler)")
	screen.codex_search_text = ""
	screen.codex_filter_keyword = "Chain"
	screen._refresh_codex_grid()
	var chain_cnt: int = 0
	for entry: Dictionary in screen._codex_entries:
		if (entry["widget"] as CardWidget).visible:
			chain_cnt += 1
	_assert(chain_cnt >= 15, "Gallery Keyword filter ('Chain') finds Chain cards (%d)" % chain_cnt)
	screen.codex_filter_keyword = ""
	screen._refresh_codex_grid()
	screen.codex_modal.visible = false

	# -----------------------------------------------------------------------
	# 6. CORE MECHANICS REGRESSION CHECK (Sync, Chain, Overclock, Shield, Counter)
	# -----------------------------------------------------------------------
	var eng := DuelEngine.new()
	eng.start_tutorial_match()
	var p0: PlayerState = eng.players[0]
	_assert(p0.hero.id == &"sera" and eng.players[1].hero.id == &"sera", "Tutorial is Sera vs Rival Sera mirror match")
	_assert(p0.hand.size() + p0.deck.size() == 10 and eng.players[1].hand.size() + eng.players[1].deck.size() == 10, "Both Tutorial players use identical 10-card mini-decks")
	# Play Power Spark (Chain +1 Action, +1 Next Attack Power)
	var spark: CardInstance = null
	var bolt: CardInstance = null
	var slam: CardInstance = null
	for c: CardInstance in p0.hand:
		if c.def.id == &"tut_power_spark":
			spark = c
		elif c.def.id == &"tut_surge_bolt":
			bolt = c
		elif c.def.id == &"tut_hex_slam":
			slam = c
	_assert(spark != null and bolt != null and slam != null, "Tutorial Turn 1 hand contains Power Spark, Surge Bolt, Hex Slam")
	_assert(eng.play_card(0, spark.uid), "Power Spark plays for 0 Cost")
	_assert(p0.actions_remaining == 1 and p0.next_attack_bonus_power == 1, "Chain refunds Action and Power Spark grants +1 Next Attack Power")
	_assert(eng.channel_card(0, bolt.uid), "Surge Bolt channels for +3 Hex Charge")
	_assert(eng.get_card_effective_cost(0, slam) == 2, "Sync [Hex] discounts Hex Slam from 3 -> 2 Charge")
	_assert(eng.play_card(0, slam.uid), "Hex Slam plays with Sync discount")
	_assert(int(eng.combat_ctx.get("attack_power", 0)) == 8, "Hex Slam deals 7 + 1 = 8 Power with Power Spark buff")

	# -----------------------------------------------------------------------
	# 7. SYMBOL PURITY CHECK (No diamond ◆ anywhere in UI scripts!)
	# -----------------------------------------------------------------------
	var ui_files: Array[String] = [
		"res://src/ui/duel_screen.gd",
		"res://src/ui/card_widget.gd",
		"res://src/ui/battle_setup_screen.gd",
		"res://src/ui/deckbuilder_screen.gd",
		"res://src/ui/heroes_screen.gd",
		"res://src/ui/splash_menu.gd",
		"res://src/ui/ui_components.gd",
		"res://src/ui/hero_totem_widget.gd",
		"res://src/ui/card_gallery_modal.gd",
		"res://src/ui/duel_icon.gd",
	]
	var bad_syms: Array[String] = []
	for fp: String in ui_files:
		var txt: String = FileAccess.get_file_as_string(fp)
		if txt.contains("◆"):
			bad_syms.append(fp + " contains ◆")
	_assert(bad_syms.is_empty(), "Zero ◆ symbols remain in UI scripts (use ● for Charge): %s" % ", ".join(bad_syms))

	# 7b. TYPOGRAPHY FLOOR & ELLIPSIS LINT (Prevent tiny <=12px text or un-ellipsized hard clipping!)
	var tiny_font_hits: Array[String] = []
	var bad_clip_hits: Array[String] = []
	var tiny_re := RegEx.new()
	tiny_re.compile("font_size\"\\s*,\\s*(8|9|10|11|12)\\b")
	for fp: String in ui_files:
		var src: String = FileAccess.get_file_as_string(fp)
		var lines: PackedStringArray = src.split("\n")
		for li: int in range(lines.size()):
			var ln: String = lines[li]
			if fp != "res://src/ui/card_widget.gd" and tiny_re.search(ln) != null:
				tiny_font_hits.append("%s:%d (%s)" % [fp.get_file(), li + 1, ln.strip_edges()])
			if ln.contains(".clip_text = true"):
				var next_ln: String = lines[li + 1] if (li + 1 < lines.size()) else ""
				if not next_ln.contains("OVERRUN_TRIM_ELLIPSIS"):
					bad_clip_hits.append("%s:%d" % [fp.get_file(), li + 1])
	_assert(tiny_font_hits.is_empty(), "Zero sub-13px UI font_size overrides outside CardWidget (found: %s)" % ", ".join(tiny_font_hits))
	_assert(bad_clip_hits.is_empty(), "Every clip_text = true pairs with OVERRUN_TRIM_ELLIPSIS (missing: %s)" % ", ".join(bad_clip_hits))

	# -----------------------------------------------------------------------
	# 8. DRAG-TO-CHAMBER (END_CHAMBER) & DRAG-FROM-CHAMBER-TO-PLAY (MAIN)
	# -----------------------------------------------------------------------
	screen.start_selected_match(&"sera", true, &"orin")
	await _pump(2)
	var h_ch: PlayerState = screen.engine.players[0]
	screen.engine.phase = DuelTypes.TurnPhase.END_CHAMBER
	screen.engine.active_player = 0
	h_ch.chamber = null
	screen._refresh_ui()
	await _pump(2)
	var ch_cand_slot := screen.hand_box.get_child(0) as Control
	var ch_cand_cw := ch_cand_slot.get_child(0) as CardWidget
	var ch_cand_uid: int = ch_cand_cw.card.uid
	_assert(ch_cand_cw.allow_drag_to_play and ch_cand_cw.allow_drag_anywhere, "Hand card allows drag-to-Chamber during END_CHAMBER")
	var ch_center: Vector2 = screen.chamber_holder.get_global_rect().get_center()
	screen._on_hand_card_drag_started(ch_cand_uid, ch_cand_cw.global_position)
	screen._on_hand_card_drag_ended(ch_cand_uid, ch_center)
	await _pump(2)
	_assert(screen.pending_chamber_uid == ch_cand_uid, "Dragging hand card onto Chamber during END_CHAMBER stages it for confirmation")
	_assert(not screen.end_turn_btn.disabled and screen.end_turn_btn.text.contains("CONFIRM CHAMBER"), "Centerline End Turn button becomes CONFIRM CHAMBER")
	screen._on_end_turn_pressed()
	await _pump(2)
	_assert(h_ch.chamber != null and h_ch.chamber.uid == ch_cand_uid, "Confirming Chamber via centerline button stashes the staged card in Chamber")

	# Now test dragging a 0-cost card FROM Chamber into Arena to Play it during MAIN!
	var ch_play_card := CardInstance.new(9222, CardCatalog.get_card_def(&"arc_capacitor"), 0)
	ch_play_card.zone = DuelTypes.Zone.CHAMBER
	h_ch.chamber = ch_play_card
	screen.engine.phase = DuelTypes.TurnPhase.MAIN
	screen.engine.active_player = 0
	h_ch.actions_remaining = 1
	screen._refresh_ui()
	await _pump(2)
	var ch_slot_n := screen.chamber_holder.find_child("ChamberSlot_%d" % ch_play_card.uid, true, false) as Control
	_assert(ch_slot_n != null and ch_slot_n.get_child_count() > 0, "Chamber card renders in ChamberSlot")
	var ch_w := ch_slot_n.get_child(0) as CardWidget
	_assert(ch_w.allow_drag_reorder and ch_w.allow_drag_to_play, "Playable Chamber card allows drag-to-Play during MAIN")
	screen._on_hand_card_drag_started(ch_play_card.uid, ch_w.global_position)
	screen._on_hand_card_drag_ended(ch_play_card.uid, screen.arena_panel_ref.get_global_rect().get_center())
	await _pump(2)
	_assert(h_ch.chamber == null, "Dragging playable Chamber card into Arena plays it from Chamber")

	# -----------------------------------------------------------------------
	# 9. FULL NAVIGATION FLOW & Z-INDEX LAYERING AUDIT (No Arena Bleed-Through!)
	# -----------------------------------------------------------------------
	_assert(
		screen.splash_menu.z_index >= 50 and screen.heroes_screen.z_index >= 50
		and screen.deckbuilder_screen.z_index >= 50 and screen.battle_setup_screen.z_index >= 50,
		"All full-screen nav views have z_index >= 50 (above Arena carousel=18 & drop_margin=25)"
	)
	_assert(
		screen.menu_modal.z_index >= 60 and screen.log_modal.z_index >= 60
		and screen.scrap_modal.z_index >= 60 and screen.codex_modal.z_index >= 65
		and screen.settings_modal.z_index >= 90,
		"All modals layer cleanly above nav views and Arena widgets (menu/log/scrap>=60, gallery>=65, settings>=90)"
	)
	screen.show_splash_menu()
	await _pump(2)
	_assert(screen.splash_menu.visible and not screen.outer_margin.visible, "Battle -> Main Menu hides Duel Board completely (zero carousel bleed-through)")
	screen._open_codex_modal(-1)
	await _pump(1)
	_assert(screen.codex_modal.visible and screen.codex_modal.z_index > screen.splash_menu.z_index, "Main Menu -> Gallery opens cleanly above SplashMenu")
	screen.codex_modal.visible = false
	screen.show_heroes_screen()
	await _pump(1)
	_assert(screen.heroes_screen.visible and not screen.splash_menu.visible and not screen.outer_margin.visible, "Main Menu -> Heroes hides SplashMenu and Duel Board")
	screen.show_battle_setup()
	await _pump(1)
	_assert(screen.battle_setup_screen.visible and not screen.heroes_screen.visible and not screen.outer_margin.visible, "Heroes -> Battle Setup hides Heroes and Duel Board")
	screen.show_deckbuilder()
	await _pump(1)
	_assert(screen.deckbuilder_screen.visible and not screen.battle_setup_screen.visible and not screen.outer_margin.visible, "Battle Setup -> Deckbuilder hides Battle Setup and Duel Board")
	screen.start_selected_match(&"sera", true, &"orin")
	await _pump(2)
	_assert(screen.outer_margin.visible and not screen.deckbuilder_screen.visible and not screen.splash_menu.visible, "Starting a match restores Duel Board and hides all nav views")

	screen.queue_free()
	await _pump(2)

	print("============================================================")
	print("UX & MECHANICS REGRESSION SUMMARY: %d passed, %d failed" % [passed, failed])
	print("============================================================")
	quit(0 if failed == 0 else 1)
