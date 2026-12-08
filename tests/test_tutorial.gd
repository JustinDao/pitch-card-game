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
	_assert(screen.tutorial_overlay.visible, "TutorialOverlay is visible on Intro Briefing")
	_assert(screen.tutorial_overlay._is_intro_briefing, "Starts with pre-game Intro Briefing before any action")
	_assert(
		screen.tutorial_overlay._body_rtl.text.contains("Goal")
		and screen.tutorial_overlay._body_rtl.text.contains("Charge")
		and screen.tutorial_overlay._body_rtl.text.contains("Signature")
		and screen.tutorial_overlay._body_rtl.text.contains("draw back up to 4"),
		"Intro Briefing calls out Goal, Charge, Signature, and Draw back up to 4"
	)
	var pre_cap: CardWidget = screen._find_hand_card_widget(&"arc_capacitor")
	screen._on_hand_card_primary_clicked(pre_cap.card.uid)
	await _pump(1)
	_assert(screen.engine.players[0].techniques_played_this_turn == 0, "Game actions are blocked until Intro Briefing is dismissed")
	screen.tutorial_overlay.intro_continue_requested.emit()
	await _pump(2)
	_assert(not screen.tutorial_overlay._is_intro_briefing, "Clicking Start Trial Match dismisses Intro Briefing")
	_assert(screen.tutorial_stage == 0, "Starts at Step 1 (Technique / +1 Action)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 1 spotlights Arc Capacitor")

	# Step 1: Play Arc Capacitor FIRST (Actions & +1 Action) — verify wrong actions & dragging are blocked!
	var cap_cw: CardWidget = screen._find_hand_card_widget(&"arc_capacitor")
	_assert(cap_cw != null, "Arc Capacitor is in scripted Turn 1 hand")
	_assert(not cap_cw.allow_drag_to_play, "Drag-to-play is disabled during guided tutorial steps")
	screen._on_end_turn_pressed()
	await _pump(1)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.MAIN and screen.tutorial_stage == 0, "Tutorial guardrail blocks End Turn on Step 1")
	screen._on_hand_card_channel_clicked(cap_cw.card.uid)
	await _pump(1)
	_assert(screen.engine.players[0].total_charge() == 0, "Tutorial guardrail blocks Channeling Arc Capacitor on Step 1")
	screen._on_hand_card_primary_clicked(cap_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_stage == 1, "Advanced to Step 2 (Channel for Charge)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 2 spotlights Volt Uppercut Channel button")

	# Step 2: Channel Volt Uppercut SECOND
	var v_cw: CardWidget = screen._find_hand_card_widget(&"volt_uppercut")
	_assert(v_cw != null, "Volt Uppercut is in scripted Turn 1 hand")
	screen._on_hand_card_channel_clicked(v_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_stage == 2, "Advanced to Step 3 (Attack & Style Sync)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 3 spotlights Core Slam")

	# Step 3: Attack with Core Slam
	var slam_cw: CardWidget = screen._find_hand_card_widget(&"core_slam")
	_assert(slam_cw != null, "Core Slam is in scripted Turn 1 hand")
	screen._on_hand_card_primary_clicked(slam_cw.card.uid)
	await _pump(4)
	_assert(screen.tutorial_stage == 3, "Advanced to Step 4 (End Turn)")
	_assert(screen.tutorial_overlay._target_ctrl == screen.end_turn_btn, "Step 4 spotlights End Turn button")

	# Step 4: End Turn -> Chamber Step
	screen._on_end_turn_pressed()
	await _pump(2)
	_assert(screen.engine.phase == DuelTypes.TurnPhase.END_CHAMBER, "Entered END_CHAMBER phase")
	_assert(screen.tutorial_stage == 4, "Advanced to Step 5 (Chamber Haymaker)")
	_assert(screen.tutorial_overlay._target_ctrl != null, "Step 5 spotlights Haymaker")

	# Step 5: Chamber Haymaker -> Kade takes Turn 2 and attacks Sera ONCE with 5-Power Quickdraw Lunge
	var hay_cw: CardWidget = screen._find_hand_card_widget(&"haymaker")
	_assert(hay_cw != null, "Haymaker is in hand for Chamber step")
	screen._on_hand_card_primary_clicked(hay_cw.card.uid)
	await _pump(6)

	# Step 6: Single Multi-Card Guard against Kade's Quickdraw Lunge!
	_assert(screen.engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD, "Kade attacked on Turn 2 entering COMBAT_GUARD")
	_assert(int(screen.engine.combat_ctx.get("attack_power", 0)) >= 4, "Kade's tutorial attack is >= 4 Power")
	_assert(screen.tutorial_stage == 5, "Step 6 triggered during COMBAT_GUARD")
	var g1_cw: CardWidget = screen._find_hand_card_widget(&"iron_stance")
	_assert(g1_cw != null, "Iron Stance is in hand for Guard #1")
	screen._on_hand_card_primary_clicked(g1_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._title_lbl.text == "MULTI-CARD GUARD", "Step 6b prompts Multi-Card Guard")
	var g2_cw: CardWidget = screen._find_hand_card_widget(&"knuckle_check")
	_assert(g2_cw != null, "Knuckle Check is in hand for Guard #2")
	screen._on_hand_card_primary_clicked(g2_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._title_lbl.text == "CONFIRM YOUR GUARD", "Step 6c spotlights Confirm Guard button")
	screen._on_confirm_guard_pressed()
	await _pump(8)

	# Verify Kade did NOT attack a second time — straight to Turn 3!
	_assert(screen.engine.turn_number == 3 and screen.engine.active_player == 0, "Kade ended turn after 1 attack — straight to Player Turn 3")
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
	var r_cw: CardWidget = screen._find_hand_card_widget(&"reactor_vent")
	_assert(r_cw != null, "Reactor Vent (+3 Charge) is still in hand for Step 8")
	_assert(screen.tutorial_overlay._body_rtl.text.contains("Chan +3 on Reactor Vent"), "Step 8 text matches exact spotlighted card (Chan +3 on Reactor Vent)")
	screen._on_hand_card_channel_clicked(r_cw.card.uid)
	await _pump(2)
	_assert(screen.tutorial_overlay._target_ctrl == screen.sig_btn, "Step 8b spotlights Signature button")
	screen._on_signature_pressed()
	await _pump(4)
	_assert(screen.tutorial_stage == 8, "Advanced to Free Play stage after Signature")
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
