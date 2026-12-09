extends SceneTree

# Fast headless UI & Build Smoke Test.
# Mounts every major UI screen, starts real matches across all 5 Heroes, exercises
# CardWidget, Deckbuilder/Codex, opponent HUD chips, combat, and Signature plaques.
# Designed to catch runtime GDScript errors (e.g. invalid property access in _refresh_ui)
# in ~2 seconds before launching or shipping.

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
	CardCatalog.ensure_initialized()
	var heroes: Array[HeroDef] = CardCatalog.get_all_heroes()
	var all_cards: Array[CardDef] = CardCatalog.get_all_deck_cards()
	_assert(heroes.size() >= 5, "Catalog has >= 5 Heroes (got %d)" % heroes.size())
	_assert(all_cards.size() >= 100, "Catalog has >= 100 unique cards (got %d)" % all_cards.size())

	# 1. Mount DuelScreen & verify SplashMenu / BattleSetup / Deckbuilder boot cleanly
	var screen := DuelScreen.new()
	screen.fast_ai = true
	root.add_child(screen)
	await _pump(4)

	_assert(screen.splash_menu != null and screen.splash_menu.visible, "SplashMenu mounts cleanly")
	_assert(screen.battle_setup_screen != null, "BattleSetupScreen mounts cleanly")
	_assert(screen.deckbuilder_screen != null, "DeckbuilderScreen mounts cleanly")

	# 1b. Single-source-of-truth & distinct Hero accent color checks
	for hi: int in range(heroes.size()):
		var h_i: HeroDef = heroes[hi]
		_assert(
			screen.battle_setup_screen._hero_color(h_i.id) == h_i.accent_color,
			"BattleSetupScreen._hero_color(%s) matches CardCatalog accent_color" % String(h_i.id)
		)
		for hj: int in range(hi + 1, heroes.size()):
			var ca: Color = h_i.accent_color
			var cb: Color = heroes[hj].accent_color
			var rgb_dist: float = Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length()
			_assert(
				rgb_dist >= 0.25,
				"Hero accent colors distinct: %s vs %s (dist=%.3f)" % [String(h_i.id), String(heroes[hj].id), rgb_dist]
			)

	# 2. Open Deckbuilder & verify it opens and closes cleanly
	screen.show_deckbuilder()
	await _pump(3)
	_assert(screen.deckbuilder_screen.visible, "DeckbuilderScreen opens cleanly")
	screen.deckbuilder_screen.back_to_menu_requested.emit()
	await _pump(2)

	# 3. Start a standard AI match (Sera vs Kade) and verify hand & HUD render
	screen.start_selected_match(&"sera", true, &"kade", [])
	await _pump(4)
	_assert(screen.hand_box.get_child_count() >= 4, "Sera vs Kade renders >= 4 hand CardWidgets (got %d)" % screen.hand_box.get_child_count())
	_assert(screen.opp_pills_box.get_child_count() >= 2, "Opponent HUD pills render cleanly (got %d)" % screen.opp_pills_box.get_child_count())
	screen._show_signature_hover_preview(screen.AI_IDX, screen.opp_portrait_box)
	_assert(screen.keyword_tooltip_vbox.visible, "Hovering enemy Hero portrait shows rival Signature tooltip")
	screen._hide_signature_hover_preview()

	# 4. Exercise Signature plaque rendering for every Hero (ensures rules box + Chain formatting work)
	for h: HeroDef in heroes:
		var plaque: PanelContainer = screen._make_signature_plaque(h, h.signature_name, h.signature_power, Vector2(204, 210))
		_assert(plaque != null, "Signature plaque builds cleanly for %s" % h.display_name)
		plaque.free()

	# 5. Start a match as Vex vs Lyra, channel a card, verify floating Charge & Signature hover
	screen.start_selected_match(&"vex", true, &"lyra", [])
	await _pump(4)
	_assert(screen.hand_box.get_child_count() >= 4, "Vex vs Lyra renders >= 4 hand CardWidgets (got %d)" % screen.hand_box.get_child_count())
	var first_ci: CardInstance = screen.engine.players[0].hand[0] as CardInstance
	var first_cw: CardWidget = screen._find_hand_card_widget(first_ci.def.id)
	_assert(first_cw != null and first_cw.card != null, "First hand widget has valid CardInstance")
	screen._on_hand_card_channel_clicked(first_ci.uid)
	await _pump(2)
	_assert(screen.engine.players[0].total_charge() > 0, "Channeling from UI grants Charge")

	# 6. End turn so AI takes Turn 2 (exercises rival.total_charge(), Act chip, and COMBAT_GUARD UI)
	screen._on_end_turn_pressed()
	await _pump(2)
	if screen.engine.phase == DuelTypes.TurnPhase.END_CHAMBER:
		screen._on_end_turn_pressed() # Skip chamber
	await _pump(8)
	_assert(screen.opp_pills_box.get_child_count() >= 2, "Opponent HUD pills render cleanly during/after AI turn")

	# 7. Instantiate every CardDef in CardWidget & assert IDENTICAL pixel dimensions + zero text clipping across all 112 cards!
	var cw_ok: int = 0
	var size_mismatches: Array[String] = []
	var clip_mismatches: Array[String] = []
	var expected_sz := Vector2(228.0, 356.0)
	var check_cards: Array[CardDef] = all_cards.duplicate()
	check_cards.append(CardCatalog.get_card_def(&"surge_cell"))
	var test_holder := Control.new()
	screen.add_child(test_holder)
	for cdef: CardDef in check_cards:
		var ci := CardInstance.new(90000 + cw_ok, cdef, 0)
		var cw := CardWidget.new()
		cw.setup(ci, cdef.cost, false, false, false, false, false, false, 1.0, false)
		var actual_sz: Vector2 = cw.get_combined_minimum_size()
		if actual_sz != expected_sz:
			size_mismatches.append("%s (%s)" % [String(cdef.id), str(actual_sz)])
		cw.free()
		# Also check text fit WITH Play + Chan buttons (tightest vertical rules box!)
		var cw_hand := CardWidget.new()
		cw_hand.setup(ci, cdef.cost, true, true, false, false, false, false, 1.0, false)
		test_holder.add_child(cw_hand)
		cw_hand.size = expected_sz
		cw_ok += 1
	await _pump(2)
	for ch: Node in test_holder.get_children():
		var cw_h: CardWidget = ch as CardWidget
		if cw_h == null:
			continue
		var rtl: RichTextLabel = cw_h.find_child("RulesRTL", true, false) as RichTextLabel
		var body_p: Control = cw_h.find_child("RulesBodyPanel", true, false) as Control
		var avail_h: float = (body_p.size.y - 6.0) if body_p != null else (rtl.size.y if rtl != null else 0.0)
		if rtl != null and float(rtl.get_content_height()) > avail_h + 2.0:
			clip_mismatches.append("%s (content=%d > box=%.0f)" % [String(cw_h.card.def.id), rtl.get_content_height(), avail_h])
	test_holder.queue_free()
	_assert(cw_ok == check_cards.size(), "All %d cards build CardWidget cleanly" % check_cards.size())
	_assert(
		size_mismatches.is_empty(),
		"All %d CardWidgets have identical 200x290 size (mismatches: %s)" % [check_cards.size(), ", ".join(size_mismatches)]
	)
	_assert(
		clip_mismatches.is_empty(),
		"Zero clipped card rules text across all %d cards (clipped: %s)" % [check_cards.size(), ", ".join(clip_mismatches)]
	)

	print("============================================================")
	print("UI BUILD SMOKE TEST SUMMARY: %d passed, %d failed" % [passed, failed])
	print("============================================================")
	quit(0 if failed == 0 else 1)
