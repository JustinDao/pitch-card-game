extends SceneTree

var passed: int = 0
var failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL: %s" % msg)
		printerr("FAIL: %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _pump(n: int = 2) -> void:
	for _i: int in range(n):
		await process_frame


func _run() -> void:
	var screen := DuelScreen.new()
	screen.fast_ai = true
	root.add_child(screen)
	await _pump(4)

	# 1. Verify Tutorial button exists on SplashMenu and launches tutorial
	_assert(screen.splash_menu != null and screen.splash_menu.tutorial_btn != null, "SplashMenu has Tutorial button")
	screen.splash_menu.tutorial_btn.pressed.emit()
	await _pump(3)

	_assert(screen.is_tutorial_match, "Tutorial button started tutorial match")
	_assert(screen.tutorial_overlay.visible, "TutorialOverlay is visible on Tour 1/12")
	_assert(screen.tutorial_overlay._title_lbl.text == "WELCOME TO OVERCLOCK", "Tour 1/12 opens with Goal spotlighting Rival HP")
	var pre_cap: CardWidget = screen._find_hand_card_widget(&"tut_power_spark")
	_assert(pre_cap != null, "Power Spark is in scripted Turn 1 Tutorial Mini-Set hand")
	screen._on_hand_card_primary_clicked(pre_cap.card.uid)
	await _pump(1)
	_assert(screen.engine.players[0].techniques_played_this_turn == 0, "Game actions are blocked until Tour finishes")
	# Step forward & test ← Back button!
	screen.tutorial_overlay.intro_continue_requested.emit()
	await _pump(1)
	_assert(screen.tutorial_overlay._title_lbl.text == "CARD COST (TOP-LEFT)", "Tour 2/12 spotlights CostPlate")
	screen.tutorial_overlay.intro_back_requested.emit()
	await _pump(1)
	_assert(screen.tutorial_overlay._title_lbl.text == "WELCOME TO OVERCLOCK", "Back button steps backward to Tour 1/12 cleanly")
	# Walk through all 12 single-element spotlight beats
	var expected_titles: Array[String] = [
		"CARD COST (TOP-LEFT)",
		"CHANNEL VALUE (TOP-RIGHT)",
		"ATTACK POWER (BOTTOM-LEFT)",
		"GUARD VALUE (BOTTOM-RIGHT)",
		"HERO SIGNATURE",
		"ACTIONS (⚡)",
		"CHARGE POOL (●)",
		"YOUR CHAMBER",
		"RIVAL STACK",
		"TURN LOG",
		"YOUR CYCLE & DRAW TO 4",
	]
	for t_title: String in expected_titles:
		screen.tutorial_overlay.intro_continue_requested.emit()
		await _pump(1)
		_assert(screen.tutorial_overlay._title_lbl.text == t_title, "Tour beat spotlights: %s" % t_title)
	screen.tutorial_overlay.intro_continue_requested.emit()
	await _pump(2)
	_assert(screen.tutorial_stage == 0, "Starts at Step 1 (Technique / +1 Action)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 1 spotlights Power Spark")

	# Step 1: Play Power Spark FIRST (Actions & +1 Action) — verify wrong actions & dragging are blocked!
	var cap_cw: CardWidget = screen._find_hand_card_widget(&"tut_power_spark")
	_assert(cap_cw != null, "Power Spark is in scripted Turn 1 hand")
	_assert(not cap_cw.allow_drag_to_play, "Drag-to-play is disabled during guided tutorial steps")
	screen._on_end_turn_pressed()
	await _pump(1)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.MAIN and screen.tutorial_stage == 0, "Tutorial guardrail blocks End Turn on Step 1")
	screen._on_hand_card_channel_clicked(cap_cw.card.uid)
	await _pump(1)
	_assert(screen.engine.players[0].total_charge() == 0, "Tutorial guardrail blocks Channeling Power Spark on Step 1")
	screen._on_hand_card_primary_clicked(cap_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_stage == 1, "Advanced to Step 2 (Channel for Charge)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 2 spotlights Surge Bolt Channel button")

	# Step 2: Channel Surge Bolt SECOND
	var v_cw: CardWidget = screen._find_hand_card_widget(&"tut_surge_bolt")
	_assert(v_cw != null, "Surge Bolt is in scripted Turn 1 hand")
	screen._on_hand_card_channel_clicked(v_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_stage == 2, "Advanced to Step 3 (Attack & Style Sync)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 3 spotlights Hex Slam")

	# Step 3: Attack with Hex Slam
	var slam_cw: CardWidget = screen._find_hand_card_widget(&"tut_hex_slam")
	_assert(slam_cw != null, "Hex Slam is in scripted Turn 1 hand")
	screen._on_hand_card_primary_clicked(slam_cw.card.uid)
	await _pump(4)
	_assert(screen.tutorial_stage == 3, "Advanced to Step 4 (End Turn)")
	_assert(screen.tutorial_overlay._target_ctrl == screen.end_turn_btn, "Step 4 spotlights End Turn button")

	# Step 4: End Turn -> Chamber Step
	screen._on_end_turn_pressed()
	await _pump(2)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.END_CHAMBER, "Entered END_CHAMBER phase")
	_assert(screen.tutorial_stage == 4, "Advanced to Step 5 (Chamber Ambush Blow)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 5 spotlights Ambush Blow")

	# Step 5: Stage Ambush Blow in Chamber -> Confirm via centerline button -> Rival Sera takes Turn 2!
	var hay_cw: CardWidget = screen._find_hand_card_widget(&"tut_ambush_blow")
	_assert(hay_cw != null, "Ambush Blow is in hand for Chamber step")
	var hay_uid: int = hay_cw.card.uid
	screen._on_hand_card_primary_clicked(hay_uid)
	await _pump(2)
	_assert(screen.pending_chamber_uid == hay_uid, "Clicking Ambush Blow stages it for Chamber confirmation")
	_assert(screen.tutorial_overlay._target_ctrl == screen.end_turn_btn, "Step 5b spotlights Confirm Chamber button on right centerline")
	screen._on_end_turn_pressed()
	await _pump(6)

	# Step 6: Single Multi-Card Guard against Rival Sera's Ambush Blow!
	_assert(screen.engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD, "Rival Sera attacked on Turn 2 entering COMBAT_GUARD")
	_assert(int(screen.engine.combat_ctx.get("attack_power", 0)) >= 4, "Rival Sera's tutorial attack is >= 4 Power")
	_assert(screen.tutorial_stage == 5, "Step 6 triggered during COMBAT_GUARD")
	var g1_cw: CardWidget = screen._find_hand_card_widget(&"tut_iron_shielding")
	_assert(g1_cw != null, "Iron Shielding is in hand for Guard #1")
	screen._on_hand_card_primary_clicked(g1_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._title_lbl.text == "MULTI-CARD GUARD", "Step 6b prompts Multi-Card Guard")
	var g2_cw: CardWidget = screen._find_hand_card_widget(&"tut_foundry_strike")
	_assert(g2_cw != null, "Foundry Strike is in hand for Guard #2")
	screen._on_hand_card_primary_clicked(g2_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._title_lbl.text == "CONFIRM YOUR GUARD", "Step 6c spotlights Confirm Guard button")
	screen._on_confirm_guard_pressed()
	await _pump(8)

	# Verify Rival Sera did NOT attack a second time — straight to Turn 3!
	_assert(screen.engine.turn_number == 3 and screen.engine.active_player == 0, "Rival Sera ended turn after 1 attack — straight to Player Turn 3")
	_assert(screen.tutorial_stage == 6, "Advanced to Step 7 (Going 2nd: Surge Cell)")
	var sc_cw: CardWidget = screen._find_hand_card_widget(&"surge_cell")
	_assert(sc_cw != null, "Practice Surge Cell is granted in hand for Step 7")
	_assert(screen.tutorial_overlay._title_lbl.text == "BONUS LESSON: SURGE CELL", "Step 7 title clearly frames practice Surge Cell")
	_assert(screen.tutorial_overlay._body_rtl.text.contains("Surge Cell") and screen.tutorial_overlay._body_rtl.text.contains("Ephemeral"), "Step 7 explains Surge Cell & Ephemeral rules")
	screen._on_hand_card_primary_clicked(sc_cw.card.uid)
	await _pump(1)
	_assert(screen._find_hand_card_widget(&"surge_cell") != null, "Tutorial guardrail blocks Playing Surge Cell instead of Channeling on Step 7")
	screen._on_hand_card_channel_clicked(sc_cw.card.uid)
	await _pump(2)
	_assert(screen.engine.players[0].total_charge() == 1, "Channeling Surge Cell grants +1 Charge")
	_assert(screen.tutorial_stage == 7, "Advanced to Step 8 (Signature)")
	var r_cw: CardWidget = screen._find_hand_card_widget(&"tut_surge_bolt")
	_assert(r_cw != null, "Surge Bolt (+3 Charge) is still in hand for Step 8")
	_assert(screen.tutorial_overlay._body_rtl.text.contains("Chan +3 on Surge Bolt"), "Step 8 text matches exact spotlighted card (Chan +3 on Surge Bolt)")
	screen._on_hand_card_channel_clicked(r_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._target_ctrl == screen.sig_btn, "Step 8b spotlights Signature button")
	screen._on_signature_pressed()
	await _pump(4)
	_assert(screen.tutorial_stage == 8, "Advanced to Step 9 (Channel Stack Setup) after Signature")
	_assert(screen.tutorial_overlay._title_lbl.text == "CHANNEL STACK SETUP", "Step 9a prompts Channeling a 2nd card to demonstrate Channel Stack")
	var st_cw: CardWidget = screen._get_first_hand_card_widget()
	_assert(st_cw != null, "Card available in hand for Step 9 Channel Stack setup")
	screen._on_hand_card_channel_clicked(st_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._title_lbl.text == "END TURN TO STACK", "Step 9b prompts End Turn once 2 cards are Channeled")
	screen._on_end_turn_pressed()
	await _pump(2)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.END_CHANNEL_STACK, "Entered END_CHANNEL_STACK phase with 2 Channeled cards")
	_assert(screen.tutorial_overlay._title_lbl.text == "ORDER YOUR CHANNEL STACK", "Step 9c teaches drag-to-order Channel Stack")
	var ok_stack_btn := screen.arena_action_row.find_child("ConfirmChannelStackBtn", true, false) as Button
	_assert(ok_stack_btn != null, "ConfirmChannelStackBtn is visible in END_CHANNEL_STACK")
	_assert(screen.tutorial_overlay._prefer_below, "Step 9 places tutorial popup below Channel Stack so cards stay unobstructed & draggable")
	ok_stack_btn.pressed.emit()
	await _pump(2)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.END_CHAMBER, "Entered END_CHAMBER after confirming Channel Stack")
	_assert(screen.tutorial_stage == 9, "Advanced to Step 10 (Flushing Your Chamber)")
	_assert(screen.tutorial_overlay._title_lbl.text == "FLUSHING YOUR CHAMBER", "Step 10 explains Chamber Flushing & Overclock rule")
	_assert(screen.tutorial_overlay._body_rtl.text.contains("NOT trigger Overclock"), "Step 10 clarifies Flushing does NOT trigger Overclock")
	_assert(screen.tutorial_overlay._target_ctrl == screen.end_turn_btn, "Step 10 spotlights centerline Done button")
	screen._on_end_turn_pressed()
	await _pump(4)
	_assert(screen.tutorial_stage == 10, "Advanced to Free Play stage after Step 10 Chamber Done")
	_assert(screen.tutorial_overlay._is_free_play, "TutorialOverlay switched to non-blocking free-play banner")

	# Verify Exit Tutorial works at any time
	screen.tutorial_overlay.exit_tutorial_requested.emit()
	await _pump(2)
	_assert(not screen.is_tutorial_match, "Exit Tutorial cleared tutorial mode")
	_assert(not screen.tutorial_overlay.visible, "Exit Tutorial hid TutorialOverlay")
	_assert(screen.splash_menu.visible, "Exit Tutorial returned cleanly to SplashMenu")

	print("============================================================")
	print("TUTORIAL E2E TEST SUMMARY: %d passed, %d failed" % [passed, failed])
	print("============================================================")
	quit(0 if failed == 0 else 1)
