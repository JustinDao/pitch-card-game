extends SceneTree

# Multi-Deck & Full-Card-Pool Meta Simulator
# Generates realistic Archetype decks (Starter, Aggro, Overclock, Control) + valid curve-balanced
# random decks from each Hero's full legal pool (~50 cards), runs AI-vs-AI matches, and reports
# per-Hero, per-Archetype, and per-Card winrate telemetry across all 108 cards.

var total_matches: int = 2000


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--matches="):
			total_matches = maxi(100, int(arg.substr(10)))
	call_deferred("_run_sim")


func _run_sim() -> void:
	CardCatalog.ensure_initialized()
	var heroes: Array[HeroDef] = CardCatalog.get_all_heroes()
	var all_cards: Array[CardDef] = CardCatalog.get_all_deck_cards()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204

	# Build 4 fixed archetype decks per Hero
	var archetypes: Array[String] = ["Starter", "Aggro", "Overclock", "Control", "RandomValid"]
	var fixed_decks: Dictionary = {} # hero_id -> { arch_name -> Array[StringName] }
	for h: HeroDef in heroes:
		fixed_decks[h.id] = {
			"Starter": DeckStore.clone_preset_card_ids(h.id),
			"Aggro": _build_archetype_deck(h, "Aggro", rng),
			"Overclock": _build_archetype_deck(h, "Overclock", rng),
			"Control": _build_archetype_deck(h, "Control", rng),
		}

	# Stats containers
	var hero_games: Dictionary = {}
	var hero_wins: Dictionary = {}
	var pair_games: Dictionary = {}
	var pair_wins: Dictionary = {}
	var arch_games: Dictionary = {} # "hero:arch" -> int
	var arch_wins: Dictionary = {}
	var card_stats: Dictionary = {} # card_id -> { games, wins, oh_games, oh_wins, plays, channels, guards }

	for h: HeroDef in heroes:
		hero_games[h.id] = 0
		hero_wins[h.id] = 0
		for a: String in archetypes:
			arch_games["%s:%s" % [String(h.id), a]] = 0
			arch_wins["%s:%s" % [String(h.id), a]] = 0
		for h2: HeroDef in heroes:
			if h.id != h2.id:
				var pk: String = "%s:%s" % [String(h.id), String(h2.id)]
				pair_games[pk] = 0
				pair_wins[pk] = 0

	for c: CardDef in all_cards:
		card_stats[c.id] = {
			"games": 0, "wins": 0,
			"oh_games": 0, "oh_wins": 0,
			"plays": 0, "channels": 0, "guards": 0,
		}

	var pairs: Array[Array] = []
	for i: int in range(heroes.size()):
		for j: int in range(i + 1, heroes.size()):
			pairs.append([heroes[i], heroes[j]])

	var p1_wins: int = 0
	var sum_turns: int = 0
	var engine := DuelEngine.new()

	for m: int in range(total_matches):
		var pair: Array = pairs[m % pairs.size()]
		var h0: HeroDef = pair[0] as HeroDef
		var h1: HeroDef = pair[1] as HeroDef
		var start_idx: int = m % 2

		# 50% structured archetypes, 50% random valid curve-balanced decks from full pool
		# Alternate by round-robin block (m / pairs.size()) so every Hero pair gets an exact 50/50 split!
		var use_random: bool = ((m / pairs.size()) % 2 == 1)
		var a0: String = "RandomValid" if use_random else archetypes[rng.randi_range(0, 3)]
		var a1: String = "RandomValid" if use_random else archetypes[rng.randi_range(0, 3)]
		var d0: Array[StringName] = (
			_build_random_valid_deck(h0, rng)
			if a0 == "RandomValid"
			else (fixed_decks[h0.id][a0] as Array[StringName])
		)
		var d1: Array[StringName] = (
			_build_random_valid_deck(h1, rng)
			if a1 == "RandomValid"
			else (fixed_decks[h1.id][a1] as Array[StringName])
		)

		engine.start_match(h0.id, h1.id, 90000 + m * 17, start_idx, d0, d1)

		# Track unique card IDs in each deck & opening hand
		var in_deck: Array[Dictionary] = [{}, {}]
		var in_oh: Array[Dictionary] = [{}, {}]
		for p_i: int in [0, 1]:
			var ps: PlayerState = engine.players[p_i]
			for c: CardInstance in ps.hand:
				if not c.def.is_ephemeral:
					in_deck[p_i][c.def.id] = true
					in_oh[p_i][c.def.id] = true
			for c: CardInstance in ps.deck:
				if not c.def.is_ephemeral:
					in_deck[p_i][c.def.id] = true

		var safety: int = 0
		while engine.winner == -1 and safety < 260:
			safety += 1
			var prio: int = engine.get_priority_player()
			var p_prio: PlayerState = engine.players[prio]
			var pre_hand: Array[CardInstance] = p_prio.hand.duplicate()
			var pre_ch: CardInstance = p_prio.chamber
			var pre_phase: DuelTypes.TurnPhase = engine.phase

			var acted: bool = DuelAI.step(engine, prio)
			if not acted:
				break

			# Lightweight usage tracking (Play / Channel / Guard)
			if pre_phase == DuelTypes.TurnPhase.MAIN:
				var last_k: String = String(engine.last_event.get("kind", ""))
				if last_k == "channel":
					var cc: CardInstance = engine.last_event.get("card", null) as CardInstance
					if cc != null and card_stats.has(cc.def.id):
						card_stats[cc.def.id]["channels"] = int(card_stats[cc.def.id]["channels"]) + 1
				elif last_k == "technique":
					var tc: CardInstance = engine.last_event.get("card", null) as CardInstance
					if tc != null and card_stats.has(tc.def.id):
						card_stats[tc.def.id]["plays"] = int(card_stats[tc.def.id]["plays"]) + 1
				elif engine.phase == DuelTypes.TurnPhase.COMBAT_GUARD:
					var ac: CardInstance = engine.combat_ctx.get("card", null) as CardInstance
					if ac != null and card_stats.has(ac.def.id):
						card_stats[ac.def.id]["plays"] = int(card_stats[ac.def.id]["plays"]) + 1
			elif pre_phase == DuelTypes.TurnPhase.COMBAT_GUARD and engine.phase != DuelTypes.TurnPhase.COMBAT_GUARD:
				for c_prev: CardInstance in pre_hand:
					if c_prev.zone == DuelTypes.Zone.SCRAP and card_stats.has(c_prev.def.id):
						card_stats[c_prev.def.id]["guards"] = int(card_stats[c_prev.def.id]["guards"]) + 1
				if pre_ch != null and pre_ch.zone == DuelTypes.Zone.SCRAP and card_stats.has(pre_ch.def.id):
					card_stats[pre_ch.def.id]["guards"] = int(card_stats[pre_ch.def.id]["guards"]) + 1

		var w: int = engine.winner
		if w == -1:
			w = 0 if engine.players[0].hp >= engine.players[1].hp else 1
		if w == start_idx:
			p1_wins += 1
		sum_turns += engine.turn_number

		hero_games[h0.id] = int(hero_games[h0.id]) + 1
		hero_games[h1.id] = int(hero_games[h1.id]) + 1
		if w == 0:
			hero_wins[h0.id] = int(hero_wins[h0.id]) + 1
		else:
			hero_wins[h1.id] = int(hero_wins[h1.id]) + 1

		var pk0: String = "%s:%s" % [String(h0.id), String(h1.id)]
		var pk1: String = "%s:%s" % [String(h1.id), String(h0.id)]
		pair_games[pk0] = int(pair_games[pk0]) + 1
		pair_games[pk1] = int(pair_games[pk1]) + 1
		if w == 0:
			pair_wins[pk0] = int(pair_wins[pk0]) + 1
		else:
			pair_wins[pk1] = int(pair_wins[pk1]) + 1

		var ak0: String = "%s:%s" % [String(h0.id), a0]
		var ak1: String = "%s:%s" % [String(h1.id), a1]
		arch_games[ak0] = int(arch_games[ak0]) + 1
		arch_games[ak1] = int(arch_games[ak1]) + 1
		if w == 0:
			arch_wins[ak0] = int(arch_wins[ak0]) + 1
		else:
			arch_wins[ak1] = int(arch_wins[ak1]) + 1

		for p_i: int in [0, 1]:
			var won: bool = (w == p_i)
			for cid_v: Variant in in_deck[p_i].keys():
				var cid: StringName = cid_v as StringName
				if card_stats.has(cid):
					card_stats[cid]["games"] = int(card_stats[cid]["games"]) + 1
					if won:
						card_stats[cid]["wins"] = int(card_stats[cid]["wins"]) + 1
			for cid_v: Variant in in_oh[p_i].keys():
				var cid: StringName = cid_v as StringName
				if card_stats.has(cid):
					card_stats[cid]["oh_games"] = int(card_stats[cid]["oh_games"]) + 1
					if won:
						card_stats[cid]["oh_wins"] = int(card_stats[cid]["oh_wins"]) + 1

	_print_report(heroes, archetypes, all_cards, hero_games, hero_wins, pair_games, pair_wins, arch_games, arch_wins, card_stats, p1_wins, sum_turns)
	quit(0)


func _build_archetype_deck(h: HeroDef, arch: String, rng: RandomNumberGenerator) -> Array[StringName]:
	var legal: Array[CardDef] = CardCatalog.get_legal_cards_for_hero(h.id)
	var scored: Array[Dictionary] = []
	for c: CardDef in legal:
		var s: float = rng.randf_range(0.0, 0.35)
		var is_hero_style: bool = (c.style == h.primary_style or c.style == h.secondary_style)
		if is_hero_style:
			s += 1.2
		match arch:
			"Aggro":
				if c.card_type == DuelTypes.CardType.ATTACK:
					s += 2.2
				if c.cost <= 1:
					s += 2.0
				if c.grants_action:
					s += 1.8
				if c.rules_text.contains("On-Hit:"):
					s += 1.0
				if c.cost >= 3:
					s -= 2.5
			"Overclock":
				if c.has_overclock():
					s += 3.2
				if c.charge >= 3:
					s += 1.6
				if c.cost >= 2 and c.card_type == DuelTypes.CardType.ATTACK:
					s += 1.5
				if c.rules_text.contains("Draw"):
					s += 1.4
			"Control":
				if c.guard >= 3:
					s += 1.4
				if c.has_chamber_counter():
					s += 1.8
				if c.rules_text.contains("Shield") or c.rules_text.contains("Restore"):
					s += 1.4
				if c.rules_text.contains("Reclaim") or c.rules_text.contains("costs +1") or c.rules_text.contains("Scrap top") or c.rules_text.contains("discards"):
					s += 2.2
				if c.card_type == DuelTypes.CardType.ATTACK and c.power >= 3:
					s += 1.2
		scored.append({"def": c, "score": s})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	var min_attacks: int = 7 if arch == "Control" else 8
	return _assemble_valid_curve_deck(scored, min_attacks)


func _build_random_valid_deck(h: HeroDef, rng: RandomNumberGenerator) -> Array[StringName]:
	var legal: Array[CardDef] = CardCatalog.get_legal_cards_for_hero(h.id)
	var scored: Array[Dictionary] = []
	for c: CardDef in legal:
		var bias: float = 0.35 if (c.style == h.primary_style or c.style == h.secondary_style) else 0.0
		scored.append({"def": c, "score": rng.randf() + bias})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	return _assemble_valid_curve_deck(scored, 7)


func _assemble_valid_curve_deck(scored: Array[Dictionary], min_attacks: int = 7) -> Array[StringName]:
	# Pick 12 unique cards (2x each = 24 cards) respecting a healthy resource curve:
	# 3 cards with +3 Charge, 3 cards with +2 Charge, 6 cards with +1 Charge, and >= min_attacks Attack slots!
	var chosen: Array[CardDef] = []
	var ch3: int = 0
	var ch2: int = 0
	var ch1: int = 0
	var atk_slots: int = 0

	# First pass: ensure >= min_attacks Attacks and balanced Charge buckets
	for item: Dictionary in scored:
		if chosen.size() >= 12:
			break
		var c: CardDef = item["def"] as CardDef
		if c.charge == 3 and ch3 >= 3:
			continue
		if c.charge == 2 and ch2 >= 3:
			continue
		if c.charge == 1 and ch1 >= 6:
			continue
		var slots_left: int = 12 - chosen.size()
		if atk_slots + slots_left <= min_attacks and c.card_type != DuelTypes.CardType.ATTACK:
			continue
		chosen.append(c)
		if c.charge == 3:
			ch3 += 1
		elif c.charge == 2:
			ch2 += 1
		else:
			ch1 += 1
		if c.card_type == DuelTypes.CardType.ATTACK:
			atk_slots += 1

	# Fill any remaining slots if a bucket was thin
	for item: Dictionary in scored:
		if chosen.size() >= 12:
			break
		var c: CardDef = item["def"] as CardDef
		if not chosen.has(c):
			chosen.append(c)

	var out: Array[StringName] = []
	for c: CardDef in chosen:
		out.append(c.id)
		out.append(c.id)
	return out


func _print_report(
	heroes: Array[HeroDef],
	archetypes: Array[String],
	all_cards: Array[CardDef],
	hero_games: Dictionary,
	hero_wins: Dictionary,
	pair_games: Dictionary,
	pair_wins: Dictionary,
	arch_games: Dictionary,
	arch_wins: Dictionary,
	card_stats: Dictionary,
	p1_wins: int,
	sum_turns: int
) -> void:
	print("========================================================================================")
	print("OVERCLOCK MULTI-DECK & 108-CARD POOL META REPORT (%d MATCHES | %d UNIQUE CARDS)" % [total_matches, all_cards.size()])
	print("========================================================================================")
	var p1_wr: float = 100.0 * float(p1_wins) / float(maxi(1, total_matches))
	print("Turn Order: Going 1st %.1f%% | Going 2nd %.1f%% | Avg Length: %.2f rounds" % [
		p1_wr, 100.0 - p1_wr, float(sum_turns) / float(maxi(1, total_matches) * 2)
	])
	print("----------------------------------------------------------------------------------------")
	var hdr: String = "%-8s | %-7s |" % ["Hero", "All WR"]
	for a: String in archetypes:
		hdr += " %-11s |" % a
	print(hdr)
	print("----------------------------------------------------------------------------------------")
	for h: HeroDef in heroes:
		var hg: int = int(hero_games[h.id])
		var hw: int = int(hero_wins[h.id])
		var row: String = "%-8s | %5.1f%%  |" % [h.display_name, 100.0 * float(hw) / float(maxi(1, hg))]
		for a: String in archetypes:
			var ak: String = "%s:%s" % [String(h.id), a]
			var ag: int = int(arch_games[ak])
			var aw: int = int(arch_wins[ak])
			row += " %5.1f%% (%3d)|" % [100.0 * float(aw) / float(maxi(1, ag)), ag]
		print(row)

	print("\n--- 5x5 OPEN-META MATCHUP MATRIX ---")
	var mhdr: String = "%-8s |" % "Hero"
	for h2: HeroDef in heroes:
		mhdr += " vs %-6s |" % h2.display_name
	print(mhdr)
	for h: HeroDef in heroes:
		var mrow: String = "%-8s |" % h.display_name
		for h2: HeroDef in heroes:
			if h.id == h2.id:
				mrow += "     —     |"
			else:
				var pk: String = "%s:%s" % [String(h.id), String(h2.id)]
				var pg: int = int(pair_games[pk])
				var pw: int = int(pair_wins[pk])
				mrow += "   %5.1f%%  |" % (100.0 * float(pw) / float(maxi(1, pg)))
		print(mrow)

	# Rank all cards with >= 40 deck appearances
	var ranked: Array[Dictionary] = []
	for c: CardDef in all_cards:
		var st: Dictionary = card_stats[c.id] as Dictionary
		var g: int = int(st["games"])
		if g < 20:
			continue
		var w: int = int(st["wins"])
		var oh_g: int = int(st["oh_games"])
		var oh_w: int = int(st["oh_wins"])
		var deck_wr: float = 100.0 * float(w) / float(maxi(1, g))
		var oh_wr: float = 100.0 * float(oh_w) / float(maxi(1, oh_g))
		var pl: int = int(st["plays"])
		var ch: int = int(st["channels"])
		var gr: int = int(st["guards"])
		var tot_u: int = maxi(1, pl + ch + gr)
		ranked.append({
			"def": c,
			"games": g,
			"deck_wr": deck_wr,
			"oh_wr": oh_wr,
			"oh_lift": oh_wr - deck_wr,
			"play_pct": 100.0 * float(pl) / float(tot_u),
			"chan_pct": 100.0 * float(ch) / float(tot_u),
			"grd_pct": 100.0 * float(gr) / float(tot_u),
		})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["deck_wr"]) > float(b["deck_wr"]))

	print("\n========================================================================================")
	print("TOP 15 PERFORMING CARDS ACROSS ALL %d DECKBUILDS (%d cards tested)" % [total_matches * 2, ranked.size()])
	print("========================================================================================")
	print("%-22s | %-6s | %5s | %6s | %6s | %15s" % ["Card", "Style", "Games", "DeckWR", "OH WR", "Play/Chan/Grd"])
	for i: int in range(mini(15, ranked.size())):
		var r: Dictionary = ranked[i]
		var cd: CardDef = r["def"] as CardDef
		print("%-22s | %-6s | %5d | %5.1f%% | %5.1f%% | %3d%% / %3d%% / %3d%%" % [
			cd.display_name, DuelTypes.style_name(cd.style), int(r["games"]),
			float(r["deck_wr"]), float(r["oh_wr"]),
			int(round(float(r["play_pct"]))), int(round(float(r["chan_pct"]))), int(round(float(r["grd_pct"])))
		])

	print("\n========================================================================================")
	print("BOTTOM 15 UNDERPERFORMING / DEAD-PLAY CARDS")
	print("========================================================================================")
	print("%-22s | %-6s | %5s | %6s | %6s | %15s" % ["Card", "Style", "Games", "DeckWR", "OH WR", "Play/Chan/Grd"])
	for i: int in range(maxi(0, ranked.size() - 15), ranked.size()):
		var r: Dictionary = ranked[i]
		var cd: CardDef = r["def"] as CardDef
		print("%-22s | %-6s | %5d | %5.1f%% | %5.1f%% | %3d%% / %3d%% / %3d%%" % [
			cd.display_name, DuelTypes.style_name(cd.style), int(r["games"]),
			float(r["deck_wr"]), float(r["oh_wr"]),
			int(round(float(r["play_pct"]))), int(round(float(r["chan_pct"]))), int(round(float(r["grd_pct"])))
		])

	print("\n========================================================================================")
	print("STYLE AVERAGE WINRATE ACROSS ALL TESTED DECKS")
	print("========================================================================================")
	for st_enum: DuelTypes.Style in [
		DuelTypes.Style.HEX, DuelTypes.Style.BRAWL, DuelTypes.Style.SHADOW,
		DuelTypes.Style.CHEM, DuelTypes.Style.NULL_STYLE, DuelTypes.Style.COMMON
	]:
		var sum_wr: float = 0.0
		var cnt: int = 0
		var dead_cnt: int = 0
		for r: Dictionary in ranked:
			var cd: CardDef = r["def"] as CardDef
			if cd.style == st_enum:
				sum_wr += float(r["deck_wr"])
				cnt += 1
				if float(r["play_pct"]) < 5.0 and not cd.has_chamber_counter():
					dead_cnt += 1
		print("%-7s: %2d cards tested | Avg DeckWR: %5.1f%% | Dead-Play (<5%%): %d" % [
			DuelTypes.style_name(st_enum), cnt, sum_wr / float(maxi(1, cnt)), dead_cnt
		])
