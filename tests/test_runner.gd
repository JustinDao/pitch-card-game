extends SceneTree

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await run_all_tests()
	print("============================================================")
	print("HEADLESS TEST SUMMARY: %d passed, %d failed" % [passed, failed])
	print("============================================================")
	quit(1 if failed > 0 else 0)


func run_all_tests() -> void:
	await process_frame
	var suite: Array[String] = [
		"test_catalog_integrity",
		"test_art_assets_shaders_and_game_feel",
		"test_shuffle_uniformity_chi_square",
		"test_deterministic_seed_replay",
		"test_overclock_sync_chamber_undo_and_concede",
		"test_rival_channel_sections_and_new_heroes",
		"test_deck_store_and_custom_deck_match",
		"test_random_bot_10000_actions_zone_invariants",
		"test_ai_balance_simulation",
		"test_ui_layout_and_focus_multi_res",
	]
	for t: String in suite:
		var ok: Variant = await call(t)
		if ok != true:
			failed += 1
			push_error("FAIL %s: test did not return true" % t)


func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL [%s]%s" % [label, (": " + detail) if not detail.is_empty() else ""])


# ---------------------------------------------------------------------------
# 1. Catalog & Starter Deck Integrity
# ---------------------------------------------------------------------------
func test_catalog_integrity() -> bool:
	CardCatalog.ensure_initialized()
	var hero_ids: Array[StringName] = [&"sera", &"kade", &"lyra", &"vane"]
	for hid: StringName in hero_ids:
		var h: HeroDef = CardCatalog.get_hero_def(hid)
		check(h != null, "hero_registered_%s" % String(hid))
		var d: Array[CardInstance] = CardCatalog.build_starter_deck(hid, 0, 1)
		check(d.size() == DuelTypes.DECK_SIZE, "%s_deck_size_24" % String(hid), "got %d" % d.size())
		for inst: CardInstance in d:
			check(CardCatalog.is_card_legal_for_hero(h, inst.def), "%s_starter_card_legal_%s" % [String(hid), String(inst.def.id)])

	# Common cards are legal for every Hero; ephemeral Surge Cell is never deck-legal
	var medkit: CardDef = CardCatalog.get_card_def(&"stitched_medkit")
	var coin: CardDef = CardCatalog.get_card_def(&"surge_cell")
	var hex_only: CardDef = CardCatalog.get_card_def(&"core_slam")
	check(medkit.style == DuelTypes.Style.COMMON, "medkit_uses_common_style")
	for hid: StringName in hero_ids:
		var h: HeroDef = CardCatalog.get_hero_def(hid)
		check(CardCatalog.is_card_legal_for_hero(h, medkit), "common_card_legal_for_%s" % String(hid))
		check(not CardCatalog.is_card_legal_for_hero(h, coin), "surge_cell_not_deck_legal_for_%s" % String(hid))
	check(not CardCatalog.is_card_legal_for_hero(CardCatalog.get_hero_def(&"kade"), hex_only), "off_style_card_illegal_for_kade")

	var d0: Array[CardInstance] = CardCatalog.build_starter_deck(&"sera", 0, 1)
	d0[0].apply_overclock()
	check(d0[1].overclock_stacks == 0, "instances_do_not_share_mutable_state")
	return true


# ---------------------------------------------------------------------------
# 1b. Hero Portraits, Shader Compilation, Vector Emblems, & Trauma Decay
# ---------------------------------------------------------------------------
func test_art_assets_shaders_and_game_feel() -> bool:
	CardCatalog.ensure_initialized()

	# 1. Verify all 4 Hero portraits exist and load at 512x512
	for h: HeroDef in CardCatalog.get_all_heroes():
		var tex: Texture2D = load(h.portrait_path) as Texture2D
		check(
			tex != null and tex.get_width() == 512 and tex.get_height() == 512,
			"hero_portrait_512x512_%s" % String(h.id)
		)

	# 1b. Verify ALL 112 unique card illustrations (111 deck cards + surge_cell) + 5 Hero Signature illustrations (512x288) & DuelIcon BBCode/textures
	var all_check_cards: Array[CardDef] = CardCatalog.get_all_deck_cards()
	all_check_cards.append(CardCatalog.get_card_def(&"surge_cell"))
	check(all_check_cards.size() == 136, "catalog_has_136_unique_cards", "got %d" % all_check_cards.size())
	for cdef: CardDef in all_check_cards:
		var c_tex: Texture2D = CardWidget.get_card_art_texture(cdef.art_path)
		check(
			c_tex != null and c_tex.get_width() == 512 and c_tex.get_height() == 288,
			"card_art_512x288_%s" % String(cdef.id)
		)
	for h_sig: HeroDef in CardCatalog.get_all_heroes():
		var s_tex: Texture2D = CardWidget.get_card_art_texture(h_sig.signature_art_path)
		check(
			s_tex != null and s_tex.get_width() == 512 and s_tex.get_height() == 288,
			"signature_art_512x288_%s" % String(h_sig.signature_id)
		)
	for st_i: int in [
		int(DuelTypes.Style.COMMON),
		int(DuelTypes.Style.HEX),
		int(DuelTypes.Style.BRAWL),
		int(DuelTypes.Style.SHADOW),
		int(DuelTypes.Style.CHEM),
	]:
		var st_tex: ImageTexture = DuelIcon.get_style_texture(st_i as DuelTypes.Style, 16)
		check(st_tex != null and st_tex.get_width() == 16, "duel_icon_style_tex_%d" % st_i)
	var bb_sample: String = DuelIcon.format_syndicate_bbcode("Sync [Hex]: +1 Power. On-Hit: Gain +1 Chem Charge. Overclock: +2 Power.", 13)
	check(
		bb_sample.contains("style_hex.png")
		and bb_sample.contains("style_chem.png")
		and bb_sample.contains("[color=#fdba74]On-Hit:[/color]")
		and bb_sample.contains("[color=#fcd34d]Overclock:[/color]"),
		"inline_syndicate_bbcode_injects_icons_and_keyword_tints"
	)

	var gb_rems: Array[Dictionary] = DuelIcon.get_card_keyword_reminders(CardCatalog.get_card_def(&"guard_breaker"))
	var is_rems: Array[Dictionary] = DuelIcon.get_card_keyword_reminders(CardCatalog.get_card_def(&"iron_stance"))
	check(gb_rems.size() == 4 and is_rems.size() == 3, "keyword_reminders_match_card_keywords", "gb=%d is=%d" % [gb_rems.size(), is_rems.size()])

	# 2. Force-compile every .gdshader via get_shader_uniform_list() (godot-shaders Pattern 4)
	var shader_paths: Array[String] = [
		"res://assets/shaders/overclock_foil.gdshader",
		"res://assets/shaders/arena_backdrop.gdshader",
		"res://assets/shaders/portrait_frame.gdshader",
	]
	for sp: String in shader_paths:
		var sh: Shader = load(sp) as Shader
		check(sh != null, "shader_loads_%s" % sp.get_file())
		if sh != null:
			var uniforms: Array = sh.get_shader_uniform_list()
			check(uniforms.size() >= 2, "shader_compiles_with_uniforms_%s" % sp.get_file())

	# 3. Verify trauma-based screen shake decays cleanly back to exact zero offset (game-feel Step 7)
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var ui := packed.instantiate() as DuelScreen
	root.add_child(ui)
	await process_frame
	ui.fast_ai = false
	ui.add_trauma(0.5)
	check(ui.trauma > 0.0, "trauma_registered")
	ui._process(0.1)
	ui._process(1.0)
	check(
		ui.trauma == 0.0 and is_zero_approx(ui.outer_margin.offset_left) and is_zero_approx(ui.outer_margin.offset_top),
		"trauma_decays_to_exact_rest"
	)
	ui.free()
	await process_frame
	return true


# ---------------------------------------------------------------------------
# 2. Shuffle Uniformity (24,000 shuffles of 4 cards -> Chi-Square < 41.6)
# ---------------------------------------------------------------------------
func test_shuffle_uniformity_chi_square() -> bool:
	CardCatalog.ensure_initialized()
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654321
	var counts: Dictionary = {}
	var trials: int = 24000
	var base_def: CardDef = CardCatalog.get_card_def(&"knuckle_check")

	for _t: int in range(trials):
		var arr: Array[CardInstance] = [
			CardInstance.new(1, base_def, 0),
			CardInstance.new(2, base_def, 0),
			CardInstance.new(3, base_def, 0),
			CardInstance.new(4, base_def, 0),
		]
		DuelEngine.shuffle_cards(arr, rng)
		var key: String = "%d,%d,%d,%d" % [arr[0].uid, arr[1].uid, arr[2].uid, arr[3].uid]
		counts[key] = int(counts.get(key, 0)) + 1

	check(counts.size() == 24, "all_24_permutations_seen", "got %d" % counts.size())
	var expected: float = float(trials) / 24.0
	var chi_sq: float = 0.0
	for k: Variant in counts.keys():
		var obs: float = float(int(counts[k]))
		var diff: float = obs - expected
		chi_sq += (diff * diff) / expected

	print("[Shuffle Check] 24,000 4-card shuffles -> Chi-Square = %.2f (threshold < 41.6)" % chi_sq)
	check(chi_sq < 41.6, "fisher_yates_uniform_chi_square", "chi_sq=%.2f" % chi_sq)
	return true


# ---------------------------------------------------------------------------
# 3. Deterministic Seed Replay
# ---------------------------------------------------------------------------
func test_deterministic_seed_replay() -> bool:
	var hashes_a: PackedStringArray = _play_seeded_ai_match(424242)
	var hashes_b: PackedStringArray = _play_seeded_ai_match(424242)
	check(hashes_a.size() == hashes_b.size() and hashes_a.size() > 5, "replay_step_count_matches")
	var mismatch: bool = false
	for i: int in range(mini(hashes_a.size(), hashes_b.size())):
		if hashes_a[i] != hashes_b[i]:
			mismatch = true
			break
	check(not mismatch, "seed_replay_identical_hashes")
	return true


func _play_seeded_ai_match(seed_val: int) -> PackedStringArray:
	var eng := DuelEngine.new()
	eng.start_match(&"sera", &"kade", seed_val)
	var hashes := PackedStringArray()
	hashes.append(eng.compute_state_hash())
	var safety: int = 0
	while eng.winner == -1 and safety < 500:
		var p_idx: int = eng.get_priority_player()
		DuelAI.step(eng, p_idx)
		hashes.append(eng.compute_state_hash())
		safety += 1
	return hashes


# ---------------------------------------------------------------------------
# 4. Mechanics: Pitch + Undo, Overclock, Sync, Chamber Counter Lethal, Flush, Concede
# ---------------------------------------------------------------------------
func test_overclock_sync_chamber_undo_and_concede() -> bool:
	var eng := DuelEngine.new()
	eng.start_match(&"sera", &"kade", 101)
	var p0: PlayerState = eng.players[0]
	var p1: PlayerState = eng.players[1]

	# Force known hand for deterministic unit checks
	var volt := CardInstance.new(901, CardCatalog.get_card_def(&"volt_uppercut"), 0)
	var slam := CardInstance.new(902, CardCatalog.get_card_def(&"core_slam"), 0)
	var vent := CardInstance.new(903, CardCatalog.get_card_def(&"reactor_vent"), 0)
	var breaker := CardInstance.new(904, CardCatalog.get_card_def(&"guard_breaker"), 0)
	p0.hand = [volt, slam, vent, breaker]
	for c: CardInstance in p0.hand:
		c.zone = DuelTypes.Zone.HAND

	# Going 1st starts with 0 Charge and 4 cards; Channel Volt Uppercut (+3 Hex -> 3 total) -> Undo -> back to 0
	check(p0.total_charge() == 0, "going_first_starts_with_0_charge")
	check(eng.channel_card(0, volt.uid), "channel_volt_uppercut")
	check(p0.total_charge() == 3, "volt_adds_3_hex_charge")
	check(eng.get_card_effective_cost(0, slam) == 2, "core_slam_sync_cost_reduced_to_2")
	check(eng.undo_last_channel(0), "undo_channel_succeeds_before_play")
	check(p0.total_charge() == 0 and p0.find_in_hand(volt.uid) != null, "undo_restores_hand_and_charge")

	# Channel Volt Uppercut again and play Core Slam (3 cost -> 2 cost via Sync [Hex]!)
	eng.channel_card(0, volt.uid)
	check(eng.play_card(0, slam.uid), "play_core_slam_with_2_hex_charge")
	check(not eng.can_undo_channel(0), "undo_disabled_after_playing_card")
	check(eng.phase == DuelTypes.TurnPhase.COMBAT_GUARD, "entered_combat_guard")

	# Test interactive Counter (no direct HP damage): Iron Stance grants defender Next Attack +1 Power!
	var stance := CardInstance.new(905, CardCatalog.get_card_def(&"iron_stance"), 1)
	stance.zone = DuelTypes.Zone.CHAMBER
	p1.chamber = stance
	p0.hp = 2
	check(eng.submit_guard(1, [], true), "kade_flips_chamber_counter")
	check(p0.hp == 2 and p1.pending_next_attack_bonus_power == 1, "chamber_counter_grants_riposte_buff_without_direct_damage")

	# Test Overclock on End Phase stack + Chamber Flush does NOT Overclock
	var eng2 := DuelEngine.new()
	eng2.start_match(&"sera", &"kade", 202)
	var s0: PlayerState = eng2.players[0]
	var oc_card: CardInstance = null
	for c: CardInstance in eng2.all_cards:
		if c.owner_idx == 0 and c.def.id == &"overdrive_meteor":
			oc_card = c
			break
	# Move oc_card into hand if in deck
	if oc_card.zone == DuelTypes.Zone.DECK:
		s0.deck.erase(oc_card)
		var swap_c: CardInstance = s0.hand.pop_back()
		swap_c.zone = DuelTypes.Zone.DECK
		s0.deck.append(swap_c)
		oc_card.zone = DuelTypes.Zone.HAND
		s0.hand.append(oc_card)

	check(eng2.channel_card(0, oc_card.uid), "channel_overdrive_meteor")
	check(eng2.begin_end_phase(0), "begin_end_phase")
	check(oc_card.overclock_stacks == 1 and oc_card.get_base_power() == 6, "overdrive_meteor_overclocked_to_6_pwr")
	check(s0.known_bottom_uids.has(oc_card.uid), "cycle_tracker_records_channeled_card")

	# Verify Kade's Flicker Cut is absorbed by enemy Shield (no longer Ignores Shield)
	var eng_pierce := DuelEngine.new()
	eng_pierce.start_match(&"kade", &"lyra", 302, 0)
	eng_pierce.players[0].charge_pips = [DuelTypes.Style.SHADOW, DuelTypes.Style.SHADOW]
	eng_pierce.players[1].shield = 2
	check(eng_pierce.activate_signature(0), "kade_activates_flicker_cut")
	check(eng_pierce.submit_guard(1, [], false), "lyra_absorbs_flicker_cut_with_shield_2")
	check(
		eng_pierce.players[1].hp == 20
		and eng_pierce.players[1].shield == 1
		and eng_pierce.phase == DuelTypes.TurnPhase.MAIN,
		"flicker_cut_absorbed_by_shield_no_peek"
	)

	var eng3 := DuelEngine.new()
	eng3.start_match(&"sera", &"kade", 303)
	eng3.concede(0)
	check(eng3.winner == 1 and eng3.phase == DuelTypes.TurnPhase.GAME_OVER, "concede_anytime_works")

	# Surge Cell ("The Coin") vanishes when pitched OR when guarding (never enters Deck or Scrap)
	var eng_coin_p := DuelEngine.new()
	eng_coin_p.start_match(&"sera", &"kade", 404, 1) # Player 1 goes first -> Player 0 gets 4 cards + Surge Cell!
	check(eng_coin_p.players[1].hand.size() == 4, "going_first_opens_with_4_cards")
	check(eng_coin_p.players[0].hand.size() == 5, "going_second_opens_with_4_cards_plus_surge_cell")
	var p0_coin: CardInstance = eng_coin_p.players[0].hand[4]
	check(p0_coin.def.is_ephemeral and p0_coin.def.id == &"surge_cell", "fifth_card_is_ephemeral_surge_cell")
	check(not eng_coin_p.can_chamber_card(0, p0_coin.uid), "cannot_chamber_surge_cell_query")

	# Verify Surge Cell cannot be Chambered during END_CHAMBER, and Chambered cards cannot be Channeled
	var eng_ch_rules := DuelEngine.new()
	eng_ch_rules.start_match(&"sera", &"kade", 405, 1) # Player 0 has Surge Cell at hand[4]
	eng_ch_rules.begin_end_phase(1) # P1 ends turn 1
	if eng_ch_rules.phase == DuelTypes.TurnPhase.END_CHAMBER:
		var real_c: CardInstance = eng_ch_rules.players[1].hand[0]
		check(eng_ch_rules.submit_chamber_step(1, false, real_c.uid), "p1_chambers_real_card")
	# Now it is Player 0's Turn 2 (holding Surge Cell) -> end Main Phase and attempt to Chamber Surge Cell!
	var p0_surge: CardInstance = null
	for hc: CardInstance in eng_ch_rules.players[0].hand:
		if hc.def.is_ephemeral:
			p0_surge = hc
			break
	eng_ch_rules.begin_end_phase(0)
	check(
		p0_surge != null and not eng_ch_rules.submit_chamber_step(0, false, p0_surge.uid),
		"submit_chamber_step_rejects_surge_cell"
	)
	var p0_real: CardInstance = eng_ch_rules.players[0].hand[0]
	check(eng_ch_rules.submit_chamber_step(0, false, p0_real.uid), "p0_chambers_non_ephemeral_card")
	# Advance back to Player 1's turn where real_c is sitting in Chamber -> verify Channeling from Chamber is forbidden!
	var ch_card_p1: CardInstance = eng_ch_rules.players[1].chamber
	check(
		ch_card_p1 != null
		and not eng_ch_rules.can_channel_card(1, ch_card_p1.uid)
		and not eng_ch_rules.channel_card(1, ch_card_p1.uid),
		"cannot_channel_from_chamber"
	)

	# Have Player 1 attack so Player 0 guards with Surge Cell -> vanishes to EXILED!
	var atk_test := CardInstance.new(990, CardCatalog.get_card_def(&"quickdraw_lunge"), 1)
	atk_test.zone = DuelTypes.Zone.HAND
	eng_coin_p.players[1].hand.append(atk_test)
	eng_coin_p.all_cards.append(atk_test)
	eng_coin_p.players[1].charge_pips.append(DuelTypes.Style.SHADOW)
	check(eng_coin_p.play_card(1, atk_test.uid), "p1_plays_lunge_into_coin_guard")
	check(eng_coin_p.submit_guard(0, [p0_coin.uid], false), "p0_guards_with_surge_cell")
	check(
		p0_coin.zone == DuelTypes.Zone.EXILED
		and not eng_coin_p.players[0].scrap.has(p0_coin)
		and not eng_coin_p.players[0].deck.has(p0_coin),
		"surge_cell_vanishes_on_guard"
	)

	# Also verify channeling Surge Cell on your turn vanishes it at End Phase instead of bottom-stacking
	var eng_coin_channel := DuelEngine.new()
	eng_coin_channel.start_match(&"sera", &"kade", 505, 1)
	eng_coin_channel.begin_end_phase(1)
	if eng_coin_channel.phase == DuelTypes.TurnPhase.END_CHAMBER:
		eng_coin_channel.submit_chamber_step(1, false, -1)
	var p0_coin2: CardInstance = null
	for hc: CardInstance in eng_coin_channel.players[0].hand:
		if hc.def.id == &"surge_cell":
			p0_coin2 = hc
			break
	check(p0_coin2 != null and eng_coin_channel.channel_card(0, p0_coin2.uid), "channel_surge_cell_on_turn_2")
	check(eng_coin_channel.players[0].total_charge() == 1, "surge_cell_grants_1_neutral_charge")
	check(not eng_coin_channel.players[0].has_sync_available(DuelTypes.Style.HEX, 1), "surge_cell_does_not_trigger_sync")
	eng_coin_channel.begin_end_phase(0)
	check(
		p0_coin2.zone == DuelTypes.Zone.EXILED
		and not eng_coin_channel.players[0].deck.has(p0_coin2)
		and not eng_coin_channel.players[0].scrap.has(p0_coin2),
		"surge_cell_vanishes_on_channel"
	)
	return true


# ---------------------------------------------------------------------------
# 4b. Rival Channel Sections (Hidden Intra-Turn Order) + Lyra & Vane Kits
# ---------------------------------------------------------------------------
func test_rival_channel_sections_and_new_heroes() -> bool:
	var eng := DuelEngine.new()
	eng.start_match(&"lyra", &"vane", 707, 0)
	var p0: PlayerState = eng.players[0]
	var p1: PlayerState = eng.players[1]

	# Put 2 distinct cards into Lyra's hand and channel both: Volatile Flask ("V...") then Acid Arc ("A...")
	var flask := CardInstance.new(951, CardCatalog.get_card_def(&"volatile_flask"), 0)
	var acid := CardInstance.new(952, CardCatalog.get_card_def(&"acid_arc"), 0)
	var bolt := CardInstance.new(953, CardCatalog.get_card_def(&"spark_bolt"), 0)
	var surge := CardInstance.new(954, CardCatalog.get_card_def(&"catalyst_surge"), 0)
	p0.hand = [flask, acid, bolt, surge]
	for c: CardInstance in p0.hand:
		c.zone = DuelTypes.Zone.HAND

	# Play Catalyst Surge (Technique) -> triggers Spell-Weave (+2 Power on Spark Bolt: 3 -> 5 Power!)
	check(eng.play_card(0, surge.uid), "lyra_plays_catalyst_surge")
	check(p0.techniques_played_this_turn == 1, "lyra_technique_count_incremented")
	check(eng.play_card(0, bolt.uid), "lyra_plays_spark_bolt_with_spell_weave")
	check(int(eng.combat_ctx["attack_power"]) == 5, "spark_bolt_spell_weave_hits_5_power")
	check(eng.submit_guard(1, [], false), "vane_takes_spark_bolt_hit_to_enable_revenge")
	check(p1.took_hp_damage_since_last_turn, "vane_revenge_flag_armed_after_hp_loss")

	# Channel Volatile Flask then Acid Arc (2 cards in 1 turn), then fire Arcane Volley (Option A cap = 2 Power)
	check(eng.channel_card(0, flask.uid) and eng.channel_card(0, acid.uid), "lyra_channels_two_cards")
	check(eng.activate_signature(0), "lyra_activates_arcane_volley")
	check(int(eng.combat_ctx["attack_power"]) == 2, "arcane_volley_caps_at_2_power_from_channels")
	eng.submit_guard(1, [], false)

	# End turn and stack Volatile Flask BEFORE Acid Arc secretly
	check(eng.begin_end_phase(0), "lyra_begins_end_phase_with_2_channeled_cards")
	if eng.phase == DuelTypes.TurnPhase.END_CHANNEL_STACK:
		check(eng.submit_channel_order(0, [flask.uid, acid.uid]), "lyra_submits_secret_channel_order")
	if eng.phase == DuelTypes.TurnPhase.END_CHAMBER:
		eng.submit_chamber_step(0, false, -1)

	# Verify public_channel_batches hides exact order (sorted alphabetically: Acid Arc, Volatile Flask)
	check(p0.public_channel_batches.size() == 1, "one_public_channel_section_recorded")
	var batch: Dictionary = p0.public_channel_batches[0]
	var pub_cards: Array[CardInstance] = batch["cards"]
	check(
		bool(batch["is_face_up"])
		and pub_cards.size() == 2
		and pub_cards[0].def.display_name == "Acid Arc"
		and pub_cards[1].def.display_name == "Volatile Flask",
		"public_section_sorts_cards_alphabetically_to_hide_exact_stack_order"
	)

	# On Vane's turn, Revenge boosts Bloodied Knuckles from 3 -> 4 Power and Grudge Hook from 3 -> 4 Power!
	var knux := CardInstance.new(961, CardCatalog.get_card_def(&"bloodied_knuckles"), 1)
	knux.zone = DuelTypes.Zone.HAND
	p1.hand.append(knux)
	check(eng.play_card(1, knux.uid), "vane_plays_bloodied_knuckles_with_revenge")
	check(int(eng.combat_ctx["attack_power"]) == 4, "bloodied_knuckles_revenge_boosts_to_4_power")
	eng.submit_guard(0, [], false)

	# Verify partial draw from a 2-card section keeps both card faces listed (only decrements slot_uids)
	p0.deck = [flask, acid]
	flask.zone = DuelTypes.Zone.DECK
	acid.zone = DuelTypes.Zone.DECK
	p0.hand.clear()
	var drawn_one: CardInstance = p0.deck.pop_front()
	drawn_one.zone = DuelTypes.Zone.HAND
	p0.hand.append(drawn_one)
	eng._remove_uid_from_tracking(p0, drawn_one.uid)
	check(
		p0.public_channel_batches.size() == 1
		and (p0.public_channel_batches[0]["slot_uids"] as Array).size() == 1
		and (p0.public_channel_batches[0]["cards"] as Array).size() == 2,
		"drawing_1_of_2_section_cards_hides_which_specific_card_was_drawn"
	)
	var drawn_two: CardInstance = p0.deck.pop_front()
	eng._remove_uid_from_tracking(p0, drawn_two.uid)
	check(p0.public_channel_batches.is_empty(), "section_clears_once_all_cards_drawn")
	return true


# ---------------------------------------------------------------------------
# 5. 10,000 Random Legal Actions Fuzz Test -> Strict Zone Invariant After Every Step
# ---------------------------------------------------------------------------
func test_random_bot_10000_actions_zone_invariants() -> bool:
	var fuzz_rng := RandomNumberGenerator.new()
	fuzz_rng.seed = 20261202
	var total_actions: int = 0
	var matches_run: int = 0
	var invariant_errors: int = 0

	var hero_ring: Array[StringName] = [&"sera", &"kade", &"lyra", &"vane"]
	while total_actions < 10000:
		var eng := DuelEngine.new()
		var h_a: StringName = hero_ring[matches_run % hero_ring.size()]
		var h_b: StringName = hero_ring[(matches_run + 1 + (matches_run / 4)) % hero_ring.size()]
		if h_a == h_b:
			h_b = hero_ring[(matches_run + 1) % hero_ring.size()]
		eng.start_match(h_a, h_b, fuzz_rng.randi())
		matches_run += 1

		var step_guard: int = 0
		while eng.winner == -1 and step_guard < 400 and total_actions < 10000:
			_take_random_legal_action(eng, fuzz_rng)
			total_actions += 1
			step_guard += 1
			var err: String = eng.check_zone_invariants()
			if not err.is_empty():
				invariant_errors += 1
				push_error("Zone invariant broken at action %d: %s" % [total_actions, err])
				break

	print("[Fuzz Check] %d random legal actions across %d matches -> %d zone invariant errors" % [
		total_actions, matches_run, invariant_errors
	])
	check(invariant_errors == 0 and total_actions >= 10000, "10000_random_actions_preserve_zone_invariants")
	return true


func _take_random_legal_action(eng: DuelEngine, r: RandomNumberGenerator) -> void:
	var p_idx: int = eng.get_priority_player()
	var p: PlayerState = eng.players[p_idx]

	match eng.phase:
		DuelTypes.TurnPhase.COMBAT_GUARD:
			var uids: Array[int] = []
			for c: CardInstance in p.hand:
				if r.randf() < 0.4:
					uids.append(c.uid)
			var use_ch: bool = (p.chamber != null and r.randf() < 0.4)
			eng.submit_guard(p_idx, uids, use_ch)

		DuelTypes.TurnPhase.FLICKER_PEEK:
			eng.resolve_flicker_peek(p_idx, r.randf() < 0.5)

		DuelTypes.TurnPhase.END_CHANNEL_STACK:
			eng.submit_channel_order(p_idx, [])

		DuelTypes.TurnPhase.END_CHAMBER:
			var flush_ch: bool = (p.chamber != null and r.randf() < 0.3)
			var new_uid: int = -1
			var chamberable: Array[CardInstance] = []
			for hc: CardInstance in p.hand:
				if eng.can_chamber_card(p_idx, hc.uid):
					chamberable.append(hc)
			if (p.chamber == null or flush_ch) and not chamberable.is_empty() and r.randf() < 0.7:
				new_uid = chamberable[r.randi_range(0, chamberable.size() - 1)].uid
			eng.submit_chamber_step(p_idx, flush_ch, new_uid)

		DuelTypes.TurnPhase.MAIN:
			var options: Array[Callable] = []
			for c: CardInstance in p.hand:
				if eng.can_play_card(p_idx, c.uid):
					var uid_play: int = c.uid
					options.append(func() -> void: eng.play_card(p_idx, uid_play))
				elif p.total_charge() < 4:
					var uid_channel: int = c.uid
					options.append(func() -> void: eng.channel_card(p_idx, uid_channel))
			if p.chamber != null and eng.can_play_card(p_idx, p.chamber.uid):
				var ch_uid: int = p.chamber.uid
				options.append(func() -> void: eng.play_card(p_idx, ch_uid))
			if eng.can_activate_signature(p_idx):
				options.append(func() -> void: eng.activate_signature(p_idx))
			options.append(func() -> void: eng.begin_end_phase(p_idx))

			var pick: int = r.randi_range(0, options.size() - 1)
			options[pick].call()


# ---------------------------------------------------------------------------
# 6. AI vs AI 4-Hero Round-Robin Simulation (240 Matches Alternating P1/P2)
# ---------------------------------------------------------------------------
func test_ai_balance_simulation() -> bool:
	var hero_ids: Array[StringName] = [&"sera", &"kade", &"lyra", &"vane"]
	var games_per_pair: int = 40 # 6 pairs * 40 = 240 fast CI matches (full 4,800-match audit lives in tools/balance_profiler.gd)
	var hero_wins: Dictionary = {&"sera": 0, &"kade": 0, &"lyra": 0, &"vane": 0}
	var hero_games: Dictionary = {&"sera": 0, &"kade": 0, &"lyra": 0, &"vane": 0}
	var p1_wins: int = 0
	var total_games: int = 0
	var total_turns: int = 0
	var cycle2_reached_games: int = 0
	var hung_games: int = 0

	for i: int in range(hero_ids.size()):
		for j: int in range(i + 1, hero_ids.size()):
			var ha: StringName = hero_ids[i]
			var hb: StringName = hero_ids[j]
			for g: int in range(games_per_pair):
				var eng := DuelEngine.new()
				var a_first: bool = (g % 2 == 0)
				var h0: StringName = ha if a_first else hb
				var h1: StringName = hb if a_first else ha
				eng.start_match(h0, h1, 50000 + total_games * 17, 0)
				total_games += 1

				var reached_cycle2: bool = false
				var steps: int = 0
				while eng.winner == -1 and steps < 600:
					var prio: int = eng.get_priority_player()
					DuelAI.step(eng, prio)
					steps += 1
					for p: PlayerState in eng.players:
						if p.unknown_top_deck_count() == 0 and not p.deck.is_empty():
							reached_cycle2 = true

				if eng.winner == -1:
					hung_games += 1
					continue

				total_turns += eng.turn_number
				if reached_cycle2:
					cycle2_reached_games += 1
				if eng.winner == 0:
					p1_wins += 1
				var w_hero: StringName = h0 if eng.winner == 0 else h1
				hero_wins[w_hero] = int(hero_wins[w_hero]) + 1
				hero_games[ha] = int(hero_games[ha]) + 1
				hero_games[hb] = int(hero_games[hb]) + 1

	var avg_turns: float = float(total_turns) / float(maxi(1, total_games - hung_games))
	var p1_wr: float = 100.0 * float(p1_wins) / float(maxi(1, total_games))
	var c2_pct: float = 100.0 * float(cycle2_reached_games) / float(maxi(1, total_games))

	var wr_parts: PackedStringArray = PackedStringArray()
	for hid: StringName in hero_ids:
		var wr: float = 100.0 * float(int(hero_wins[hid])) / float(maxi(1, int(hero_games[hid])))
		wr_parts.append("%s %.1f%%" % [String(hid).capitalize(), wr])
		check(wr >= 30.0 and wr <= 70.0, "smoke_hero_wr_sane_%s" % String(hid), "wr=%.1f%%" % wr)

	print("[Balance Sim] %d 4-Hero AI matches -> %s | P1 WR: %.1f%% | Avg Half-Turns: %.1f (~%.1f rounds) | Cycle 2 Reached: %.1f%%" % [
		total_games, " / ".join(wr_parts), p1_wr, avg_turns, avg_turns / 2.0, c2_pct
	])

	check(hung_games == 0, "zero_hung_ai_matches", "hung=%d" % hung_games)
	check(avg_turns >= 6.0 and avg_turns <= 32.0, "match_turn_pacing_within_5_to_10_min_target", "avg_half_turns=%.1f" % avg_turns)
	return true


# ---------------------------------------------------------------------------
# 6b. DeckStore Persistence, Validation & Custom Deck Match Launch
# ---------------------------------------------------------------------------
func test_deck_store_and_custom_deck_match() -> bool:
	CardCatalog.ensure_initialized()
	var test_path: String = "user://test_custom_decks_tmp.json"
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))

	var presets: Array[Dictionary] = DeckStore.get_preset_decks()
	check(presets.size() == 7, "deck_store_has_7_hero_presets", "got %d" % presets.size())

	var sera_ids: Array[StringName] = DeckStore.clone_preset_card_ids(&"sera")
	var valid_res: Dictionary = DeckStore.validate_deck(&"sera", sera_ids)
	check(bool(valid_res["valid"]), "sera_preset_validates_cleanly")

	# Reject wrong count
	var short_ids: Array[StringName] = sera_ids.slice(0, 10)
	check(not bool(DeckStore.validate_deck(&"sera", short_ids)["valid"]), "deck_store_rejects_short_deck")

	# Reject illegal style card (Shadow card in Sera's Hex/Brawl deck)
	var illegal_ids: Array[StringName] = sera_ids.duplicate()
	illegal_ids[0] = &"monowire_slash"
	check(not bool(DeckStore.validate_deck(&"sera", illegal_ids)["valid"]), "deck_store_rejects_off_style_card")

	# Build a legal custom Sera deck (swap 1 starter card for a legal card not already in Sera's starter)
	var custom_ids: Array[StringName] = sera_ids.duplicate()
	var swap_in_id: StringName = &""
	for cdef: CardDef in CardCatalog.get_legal_cards_for_hero(&"sera"):
		if not sera_ids.has(cdef.id):
			swap_in_id = cdef.id
			break
	check(swap_in_id != &"", "found_extra_legal_card_for_sera")
	custom_ids[0] = swap_in_id
	check(bool(DeckStore.validate_deck(&"sera", custom_ids)["valid"]), "custom_sera_deck_valid")

	DeckStore.reload_from_disk(test_path)
	var saved_deck: Dictionary = DeckStore.save_custom_deck("", "Sera Bruiser Test", &"sera", custom_ids, test_path)
	var saved_id: String = String(saved_deck.get("id", ""))
	check(not saved_id.is_empty(), "deck_store_assigns_custom_id")

	# Reload from disk and verify round-trip
	DeckStore.reload_from_disk(test_path)
	var reloaded: Dictionary = DeckStore.get_deck_by_id(saved_id, test_path)
	check(not reloaded.is_empty() and String(reloaded.get("name", "")) == "Sera Bruiser Test", "deck_store_reloads_saved_deck")

	# Launch a DuelEngine match with the custom deck and verify swapped card is in player 0's pool
	var eng := DuelEngine.new()
	eng.start_match(&"sera", &"vane", 7777, 0, custom_ids)
	var found_swapped: bool = false
	for c: CardInstance in eng.players[0].hand:
		if c.def.id == swap_in_id:
			found_swapped = true
	for c: CardInstance in eng.players[0].deck:
		if c.def.id == swap_in_id:
			found_swapped = true
	check(found_swapped, "duel_engine_loads_custom_deck_cards")
	check(eng.check_zone_invariants().is_empty(), "custom_deck_match_zone_invariants_clean")

	# Clean up test file and restore default DeckStore state
	check(DeckStore.delete_custom_deck(saved_id, test_path), "deck_store_deletes_custom_deck")
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	if FileAccess.file_exists(test_path + ".bak"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path + ".bak"))
	DeckStore.reload_from_disk()
	return true


# ---------------------------------------------------------------------------
# 7. Headless UI Layout & Focus Check Across Multiple Aspect Sizes
# ---------------------------------------------------------------------------
func test_ui_layout_and_focus_multi_res() -> bool:
	var sizes: Array[Vector2i] = [
		Vector2i(1920, 1080),
		Vector2i(2560, 1080),
		Vector2i(1920, 1200),
	]
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	check(packed != null, "main_scene_loads")

	for sz: Vector2i in sizes:
		var vp := SubViewport.new()
		vp.size = sz
		root.add_child(vp)

		var ui := packed.instantiate() as DuelScreen
		ui.fast_ai = true
		vp.add_child(ui)
		await process_frame
		await process_frame

		check(ui.splash_menu != null and ui.splash_menu.visible, "splash_menu_visible_on_start_%dx%d" % [sz.x, sz.y])
		check(vp.gui_get_focus_owner() != null, "splash_menu_has_focus_%dx%d" % [sz.x, sz.y])

		var screen_rect := Rect2(Vector2.ZERO, Vector2(sz)).grow(2.0)
		check(_count_offscreen_controls(ui, screen_rect, sz) == 0, "splash_menu_within_bounds_%dx%d" % [sz.x, sz.y])

		# Verify Deckbuilder Hub & Editor fit cleanly
		ui.show_deckbuilder()
		await process_frame
		await process_frame
		check(ui.deckbuilder_screen.visible and vp.gui_get_focus_owner() != null, "deckbuilder_hub_has_focus_%dx%d" % [sz.x, sz.y])
		check(_count_offscreen_controls(ui, screen_rect, sz) == 0, "deckbuilder_hub_within_bounds_%dx%d" % [sz.x, sz.y])

		ui.deckbuilder_screen.open_editor_new(&"sera", true)
		await process_frame
		await process_frame
		check(ui.deckbuilder_screen.editor_view.visible, "deckbuilder_editor_opens_%dx%d" % [sz.x, sz.y])
		check(_count_offscreen_controls(ui, screen_rect, sz) == 0, "deckbuilder_editor_within_bounds_%dx%d" % [sz.x, sz.y])

		# Verify Battle Setup fits cleanly
		ui.show_battle_setup()
		await process_frame
		await process_frame
		check(ui.battle_setup_screen.visible and vp.gui_get_focus_owner() != null, "battle_setup_has_focus_%dx%d" % [sz.x, sz.y])
		check(_count_offscreen_controls(ui, screen_rect, sz) == 0, "battle_setup_within_bounds_%dx%d" % [sz.x, sz.y])

		# Start a match as Sera going 1st vs Vane, verify Combat Log hidden by default, channel 1 card, and check bounds
		ui.start_selected_match(&"sera", true, &"vane")
		check(not ui.log_modal.visible, "combat_log_hidden_by_default_%dx%d" % [sz.x, sz.y])
		if not ui.engine.players[0].hand.is_empty():
			ui.engine.channel_card(0, ui.engine.players[0].hand[0].uid)
		await process_frame
		await process_frame

		check(vp.gui_get_focus_owner() != null, "duel_board_has_focus_%dx%d" % [sz.x, sz.y])
		check(_count_offscreen_controls(ui, screen_rect, sz) == 0, "all_controls_within_bounds_%dx%d" % [sz.x, sz.y])

		# Verify Hand cards have top headroom inside HandScroll and support animated FLIP reordering
		var hand_scroll := ui.find_child("HandScroll", true, false) as ScrollContainer
		if hand_scroll != null and ui.hand_box.get_child_count() > 0:
			var first_cw := ui.hand_box.get_child(0) as Control
			var headroom_top: float = first_cw.get_global_rect().position.y - hand_scroll.get_global_rect().position.y
			check(headroom_top >= 12.0, "hand_card_hover_top_headroom_%dx%d" % [sz.x, sz.y], "headroom=%.1f" % headroom_top)
		if ui.engine.players[0].hand.size() >= 2:
			var move_uid: int = ui.engine.players[0].hand[0].uid
			var shift_uid: int = ui.engine.players[0].hand[1].uid
			check(ui.reorder_hand_visual(move_uid, 1), "hand_reorder_visual_%dx%d" % [sz.x, sz.y])
			var shifted_slot := ui.hand_box.get_child(0) as Control
			var shifted_cw := shifted_slot.get_child(0) as CardWidget
			check(
				ui.engine.players[0].hand[1].uid == move_uid
				and shifted_cw.card.uid == shift_uid
				and absf(shifted_cw.position.x) > 50.0
				and ui.engine.check_zone_invariants().is_empty(),
				"hand_reorder_updates_order_and_animates_neighbor_%dx%d" % [sz.x, sz.y]
			)

		# Verify Hearthstone-style keyword reminder stack pops beside card and stays inside bounds
		if ui.hand_box.get_child_count() > 0:
			var tip_slot := ui.hand_box.get_child(0) as Control
			if tip_slot != null and tip_slot.get_child_count() > 0:
				var tip_cw := tip_slot.get_child(0) as CardWidget
				if tip_cw != null and not DuelIcon.get_card_keyword_reminders(tip_cw.card.def).is_empty():
					ui.show_keyword_reminders_for_widget(tip_cw)
					await process_frame
					check(
						ui.keyword_tooltip_vbox.visible
						and _count_offscreen_controls(ui, screen_rect, sz) == 0,
						"keyword_tooltip_within_bounds_%dx%d" % [sz.x, sz.y]
					)
					ui._hide_keyword_reminders()

		# Verify Combat Resolved Attack-vs-Guard Clash Spotlight renders cleanly within bounds
		if not ui.engine.players[0].hand.is_empty():
			var test_atk := CardInstance.new(8888, CardCatalog.get_card_def(&"knuckle_check"), 0)
			test_atk.zone = DuelTypes.Zone.HAND
			ui.engine.players[0].hand.append(test_atk)
			ui.engine.play_card(0, test_atk.uid)
			var ai_g_uids: Array[int] = []
			if not ui.engine.players[1].hand.is_empty():
				ai_g_uids.append(ui.engine.players[1].hand[0].uid)
			ui.engine.submit_guard(1, ai_g_uids, false)
			await process_frame
			check(
				String(ui.engine.last_event.get("kind", "")) == "combat_resolved"
				and _count_offscreen_controls(ui, screen_rect, sz) == 0,
				"combat_clash_spotlight_within_bounds_%dx%d" % [sz.x, sz.y]
			)

		# Verify toggling Combat Log modal, Hover Card Preview height, & Codex modal stays inside bounds
		ui.log_toggle_btn.pressed.emit()
		ui._show_hover_preview_by_id(&"shadow_feint", 0)
		await process_frame
		check(
			ui.hover_preview_panel.visible
			and ui.hover_preview_panel.size.y >= 240.0
			and ui.hover_preview_panel.size.y <= 390.0,
			"hover_preview_compact_height_%dx%d" % [sz.x, sz.y],
			"size=%s" % str(ui.hover_preview_panel.size)
		)
		ui._hide_hover_preview()
		check(ui.log_modal.visible and _count_offscreen_controls(ui, screen_rect, sz) == 0, "combat_log_modal_within_bounds_%dx%d" % [sz.x, sz.y])
		ui.log_toggle_btn.pressed.emit()
		await process_frame
		check(not ui.log_modal.visible, "combat_log_closes_on_toggle_%dx%d" % [sz.x, sz.y])

		ui.codex_btn.pressed.emit()
		await process_frame
		check(ui.codex_modal.visible and _count_offscreen_controls(ui, screen_rect, sz) == 0, "codex_modal_within_bounds_%dx%d" % [sz.x, sz.y])
		if ui.codex_grid.get_child_count() > 1:
			var ref_h: float = -1.0
			var height_mismatch: int = 0
			for ci: int in range(ui.codex_grid.get_child_count()):
				var ch_ctrl := ui.codex_grid.get_child(ci) as Control
				if ch_ctrl == null or not (ch_ctrl is CardWidget) or not ch_ctrl.visible:
					continue
				if ref_h < 0.0:
					ref_h = ch_ctrl.size.y
				elif not is_equal_approx(ch_ctrl.size.y, ref_h):
					height_mismatch += 1
			check(ref_h > 0.0 and height_mismatch == 0, "all_56_codex_cards_uniform_height_%dx%d" % [sz.x, sz.y], "mismatches=%d" % height_mismatch)
		ui.codex_modal.visible = false

		vp.free()
		await process_frame

	return true


func _count_offscreen_controls(ui: DuelScreen, screen_rect: Rect2, sz: Vector2i) -> int:
	var offscreen_count: int = 0
	for n: Node in ui.find_children("*", "Control", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if _is_inside_scroll_container(c, ui):
			continue
		var r: Rect2 = c.get_global_rect()
		if r.size.x > 0.0 and r.size.y > 0.0 and not screen_rect.encloses(r):
			offscreen_count += 1
			push_error("Off-screen control at %s: %s -> %s" % [sz, ui.get_path_to(c), r])
	return offscreen_count


func _is_inside_scroll_container(c: Control, stop_at: Node) -> bool:
	var p: Node = c.get_parent()
	while p != null and p != stop_at:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false

