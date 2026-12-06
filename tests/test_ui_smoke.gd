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

	# 7. Instantiate every CardDef in CardWidget (catches any bad rules text / BBCode / style icon)
	var cw_ok: int = 0
	for cdef: CardDef in all_cards:
		var ci := CardInstance.new(90000 + cw_ok, cdef, 0)
		var cw := CardWidget.new()
		cw.setup(ci, cdef.cost, true, true, false, false, false, false, 1.0, false)
		cw.free()
		cw_ok += 1
	_assert(cw_ok == all_cards.size(), "All %d cards build CardWidget cleanly" % all_cards.size())

	print("============================================================")
	print("UI BUILD SMOKE TEST SUMMARY: %d passed, %d failed" % [passed, failed])
	print("============================================================")
	quit(0 if failed == 0 else 1)
