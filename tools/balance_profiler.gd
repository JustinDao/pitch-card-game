extends SceneTree
## Headless Balance & Problematic-Card Telemetry Profiler
## Usage:
##   godot --headless --path . --script res://tools/balance_profiler.gd -- [--pair-games=600] [--strict]

const DEFAULT_GAMES_PER_PAIR: int = 600 # 6 pairs * 600 = 3,600 matches (1,800 per Hero)
const HERO_WR_MIN: float = 48.0
const HERO_WR_MAX: float = 52.0
const PAIR_POLARIZATION_MAX: float = 62.0
const CARD_OH_IWD_OUTLIER_PP: float = 4.5


func _initialize() -> void:
	await process_frame
	CardCatalog.ensure_initialized()

	var pair_games: int = DEFAULT_GAMES_PER_PAIR
	var strict_gate: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--strict":
			strict_gate = true
		elif arg.begins_with("--pair-games="):
			pair_games = maxi(40, int(arg.trim_prefix("--pair-games=")))

	if pair_games % 2 == 1:
		pair_games += 1 # Ensure exact 50/50 seat alternation

	var exit_code: int = _run_profile(pair_games, strict_gate)
	quit(exit_code)


func _run_profile(pair_games: int, strict_gate: bool) -> int:
	var heroes: Array[HeroDef] = CardCatalog.get_all_heroes()
	var hero_ids: Array[StringName] = []
	for h: HeroDef in heroes:
		hero_ids.append(h.id)

	var hero_wins: Dictionary = {}
	var hero_games: Dictionary = {}
	var pair_wr: Dictionary = {}
	var card_stats: Dictionary = {} # key = "hero_id::card_id"

	for hid: StringName in hero_ids:
		hero_wins[hid] = 0
		hero_games[hid] = 0
		var hdef: HeroDef = CardCatalog.get_hero_def(hid)
		for cid: StringName in hdef.starter_card_ids:
			var key: String = "%s::%s" % [String(hid), String(cid)]
			card_stats[key] = {
				"hero_id": hid,
				"card_id": cid,
				"early_drawn_games": 0,
				"early_drawn_wins": 0,
				"early_unseen_games": 0,
				"early_unseen_wins": 0,
				"played_count": 0,
				"channeled_count": 0,
				"guarded_count": 0,
				"played_games": 0,
				"played_wins": 0,
			}

	var p1_wins_total: int = 0
	var total_matches: int = 0
	var total_half_turns: int = 0

	for i: int in range(hero_ids.size()):
		for j: int in range(i + 1, hero_ids.size()):
			var ha: StringName = hero_ids[i]
			var hb: StringName = hero_ids[j]
			var a_wins_pair: int = 0

			for g: int in range(pair_games):
				var a_first: bool = (g % 2 == 0)
				var h0: StringName = ha if a_first else hb
				var h1: StringName = hb if a_first else ha
				var eng := DuelEngine.new()
				eng.start_match(h0, h1, 300000 + total_matches * 41, 0)

				# Track Opening Hand (strictly pre-action = zero draw/velocity confounding) + play/channel/guard splits
				var early_drawn_p0: Dictionary = {}
				var early_drawn_p1: Dictionary = {}
				var played_p0: Dictionary = {}
				var played_p1: Dictionary = {}
				_record_hand_draws(eng.players[0], early_drawn_p0)
				_record_hand_draws(eng.players[1], early_drawn_p1)

				var steps: int = 0
				while eng.winner == -1 and steps < 600:
					# Snapshot pre-guard hands to detect guarded cards cleanly
					var pre_def_idx: int = -1
					var pre_def_uids: Dictionary = {}
					if eng.phase == DuelTypes.TurnPhase.COMBAT_GUARD:
						pre_def_idx = int(eng.combat_ctx["defender_idx"])
						for hc: CardInstance in eng.players[pre_def_idx].hand:
							pre_def_uids[hc.uid] = hc.def.id
						if eng.players[pre_def_idx].chamber != null:
							pre_def_uids[eng.players[pre_def_idx].chamber.uid] = eng.players[pre_def_idx].chamber.def.id

					var act_idx: int = eng.get_priority_player()
					var pre_channel_size: int = eng.players[act_idx].channel_zone.size()
					var pre_scrap_size: int = eng.players[act_idx].scrap.size()
					var pre_phase: DuelTypes.TurnPhase = eng.phase

					DuelAI.step(eng, act_idx)
					steps += 1

					# Detect Channel action
					if pre_phase == DuelTypes.TurnPhase.MAIN and eng.players[act_idx].channel_zone.size() > pre_channel_size:
						var ch_c: CardInstance = eng.players[act_idx].channel_zone.back()
						if not ch_c.def.is_ephemeral:
							_inc_stat(card_stats, eng.players[act_idx].hero.id, ch_c.def.id, "channeled_count")

					# Detect Attack Play (entered COMBAT_GUARD with a card)
					if pre_phase == DuelTypes.TurnPhase.MAIN and eng.phase == DuelTypes.TurnPhase.COMBAT_GUARD:
						var atk_c: CardInstance = eng.combat_ctx.get("card", null) as CardInstance
						if atk_c != null and not atk_c.def.is_ephemeral:
							_inc_stat(card_stats, eng.players[act_idx].hero.id, atk_c.def.id, "played_count")
							if act_idx == 0:
								played_p0[atk_c.def.id] = true
							else:
								played_p1[atk_c.def.id] = true

					# Detect Technique Play (scrap grew during MAIN without entering COMBAT_GUARD)
					if pre_phase == DuelTypes.TurnPhase.MAIN and eng.phase == DuelTypes.TurnPhase.MAIN and eng.players[act_idx].scrap.size() > pre_scrap_size:
						var tech_c: CardInstance = eng.players[act_idx].scrap.back()
						if not tech_c.def.is_ephemeral:
							_inc_stat(card_stats, eng.players[act_idx].hero.id, tech_c.def.id, "played_count")
							if act_idx == 0:
								played_p0[tech_c.def.id] = true
							else:
								played_p1[tech_c.def.id] = true

					# Detect Guarded Cards (moved from defender hand/chamber into scrap after COMBAT_GUARD)
					if pre_def_idx >= 0 and pre_phase == DuelTypes.TurnPhase.COMBAT_GUARD and eng.phase != DuelTypes.TurnPhase.COMBAT_GUARD:
						var def_p: PlayerState = eng.players[pre_def_idx]
						for uid_var: Variant in pre_def_uids.keys():
							var uid: int = int(uid_var)
							var still_held: bool = (def_p.find_in_hand(uid) != null) or (def_p.chamber != null and def_p.chamber.uid == uid)
							if not still_held:
								var g_cid: StringName = pre_def_uids[uid] as StringName
								if g_cid != &"surge_cell":
									_inc_stat(card_stats, def_p.hero.id, g_cid, "guarded_count")

				total_matches += 1
				total_half_turns += eng.turn_number
				if eng.winner == 0:
					p1_wins_total += 1

				var p0_won: bool = (eng.winner == 0)
				var winner_hero: StringName = h0 if p0_won else h1
				hero_wins[winner_hero] = int(hero_wins[winner_hero]) + 1
				hero_games[ha] = int(hero_games[ha]) + 1
				hero_games[hb] = int(hero_games[hb]) + 1
				if winner_hero == ha:
					a_wins_pair += 1

				_commit_match_card_outcomes(card_stats, h0, early_drawn_p0, played_p0, p0_won)
				_commit_match_card_outcomes(card_stats, h1, early_drawn_p1, played_p1, not p0_won)

			var wr_ab: float = 100.0 * float(a_wins_pair) / float(pair_games)
			pair_wr["%s::%s" % [String(ha), String(hb)]] = wr_ab
			pair_wr["%s::%s" % [String(hb), String(ha)]] = 100.0 - wr_ab

	# ---------------------------------------------------------------------------
	# PRINT REPORT & EVALUATE GATES
	# ---------------------------------------------------------------------------
	var gate_failures: Array[String] = []
	var p1_wr: float = 100.0 * float(p1_wins_total) / float(maxi(1, total_matches))
	var avg_rounds: float = (float(total_half_turns) / float(maxi(1, total_matches))) / 2.0

	print("========================================================================================")
	print("OVERCLOCK BALANCE & CARD TELEMETRY REPORT (%d MATCHES | %d PER PAIR)" % [total_matches, pair_games])
	print("========================================================================================")
	print("Turn Order: Going 1st %.1f%% | Going 2nd %.1f%% | Avg Length: %.2f rounds" % [
		p1_wr, 100.0 - p1_wr, avg_rounds
	])
	print("Target Hero Overall WR Band: [%.1f%% .. %.1f%%]" % [HERO_WR_MIN, HERO_WR_MAX])
	print("----------------------------------------------------------------------------------------")

	var header_cols: PackedStringArray = PackedStringArray(["Hero      ", "Overall WR", "Status"])
	for hid: StringName in hero_ids:
		header_cols.append("vs %-6s" % String(hid).capitalize())
	print(" | ".join(header_cols))
	print("----------------------------------------------------------------------------------------")

	var hero_wr_map: Dictionary = {}
	for hid: StringName in hero_ids:
		var wr: float = 100.0 * float(int(hero_wins[hid])) / float(maxi(1, int(hero_games[hid])))
		hero_wr_map[hid] = wr
		var in_band: bool = (wr >= HERO_WR_MIN and wr <= HERO_WR_MAX)
		var status_str: String = "  OK  " if in_band else (" HIGH " if wr > HERO_WR_MAX else " LOW  ")
		if not in_band:
			gate_failures.append("Hero '%s' overall WR %.2f%% outside [%.1f%%, %.1f%%]" % [
				String(hid), wr, HERO_WR_MIN, HERO_WR_MAX
			])

		var row_cols: PackedStringArray = PackedStringArray([
			"%-10s" % String(hid).capitalize(),
			"  %5.1f%%  " % wr,
			status_str,
		])
		for opp: StringName in hero_ids:
			if hid == opp:
				row_cols.append("    —    ")
			else:
				var pwr: float = float(pair_wr["%s::%s" % [String(hid), String(opp)]])
				var pol_flag: String = "!" if (pwr > PAIR_POLARIZATION_MAX or pwr < (100.0 - PAIR_POLARIZATION_MAX)) else " "
				row_cols.append(" %5.1f%%%s " % [pwr, pol_flag])
		print(" | ".join(row_cols))

	print("\n========================================================================================")
	print("PROBLEMATIC / OUTLIER CARD DETECTOR (OH IWD = Opening-Hand WR minus Unseen WR, centered)")
	print("Flags: [OP OUTLIER] OH IWD >= +%.1fpp | [WEAK/TRAP] <= -%.1fpp | [DEAD PLAY] Play%% < 5%%" % [
		CARD_OH_IWD_OUTLIER_PP, CARD_OH_IWD_OUTLIER_PP
	])
	print("========================================================================================")

	for hid: StringName in hero_ids:
		var base_wr: float = float(hero_wr_map[hid])
		var rows: Array[Dictionary] = []
		var raw_iwd_sum: float = 0.0
		for k: Variant in card_stats.keys():
			var rec: Dictionary = card_stats[k]
			if StringName(rec["hero_id"]) != hid:
				continue
			var ed_games: int = int(rec["early_drawn_games"])
			var eu_games: int = int(rec["early_unseen_games"])
			var ed_wr: float = (100.0 * float(int(rec["early_drawn_wins"])) / float(ed_games)) if ed_games > 0 else base_wr
			var eu_wr: float = (100.0 * float(int(rec["early_unseen_wins"])) / float(eu_games)) if eu_games > 0 else base_wr
			var raw_iwd: float = ed_wr - eu_wr
			raw_iwd_sum += raw_iwd

			var pl_games: int = int(rec["played_games"])
			var pl_wr: float = (100.0 * float(int(rec["played_wins"])) / float(pl_games)) if pl_games > 0 else base_wr
			var play_lift: float = pl_wr - base_wr

			var p_cnt: int = int(rec["played_count"])
			var c_cnt: int = int(rec["channeled_count"])
			var g_cnt: int = int(rec["guarded_count"])
			var tot_u: int = maxi(1, p_cnt + c_cnt + g_cnt)
			var play_pct: float = 100.0 * float(p_cnt) / float(tot_u)
			var chan_pct: float = 100.0 * float(c_cnt) / float(tot_u)
			var grd_pct: float = 100.0 * float(g_cnt) / float(tot_u)

			rows.append({
				"card_id": rec["card_id"],
				"ed_games": ed_games,
				"eu_games": eu_games,
				"tot_u": p_cnt + c_cnt + g_cnt,
				"early_wr": ed_wr,
				"raw_iwd": raw_iwd,
				"play_lift": play_lift,
				"play_pct": play_pct,
				"chan_pct": chan_pct,
				"grd_pct": grd_pct,
			})

		var mean_iwd: float = raw_iwd_sum / float(maxi(1, rows.size()))
		for r: Dictionary in rows:
			var adj_iwd: float = float(r["raw_iwd"]) - mean_iwd
			r["oh_iwd"] = adj_iwd
			var cdef_chk: CardDef = CardCatalog.get_card_def(r["card_id"] as StringName)
			var flags: PackedStringArray = PackedStringArray()
			if int(r["ed_games"]) >= 100 and int(r["eu_games"]) >= 100 and adj_iwd >= CARD_OH_IWD_OUTLIER_PP:
				flags.append("[OP OUTLIER]")
			elif int(r["ed_games"]) >= 100 and int(r["eu_games"]) >= 100 and adj_iwd <= -CARD_OH_IWD_OUTLIER_PP:
				flags.append("[WEAK/TRAP]")
			if int(r["tot_u"]) >= 60 and float(r["play_pct"]) < 5.0 and not cdef_chk.has_chamber_counter():
				flags.append("[DEAD PLAY]")
			r["flags"] = " ".join(flags)

		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["oh_iwd"]) > float(b["oh_iwd"])
		)

		print("\n--- %s (Baseline WR: %.1f%%) ---" % [String(hid).to_upper(), base_wr])
		print("%-24s |  OH WR  |  OH IWD   | Play Lift | Play%% / Chan%% / Grd%% | Flags" % "Card")
		for r: Dictionary in rows:
			var cdef: CardDef = CardCatalog.get_card_def(r["card_id"] as StringName)
			var suffix: String = (" [C]" if cdef.style == DuelTypes.Style.COMMON else "") + (" [Trap]" if cdef.has_chamber_counter() else "")
			var label: String = cdef.display_name + suffix
			print("%-24s |  %5.1f%% |  %+5.1fpp  |  %+5.1fpp  |  %4.0f%% / %4.0f%% / %4.0f%%  | %s" % [
				label,
				float(r["early_wr"]),
				float(r["oh_iwd"]),
				float(r["play_lift"]),
				float(r["play_pct"]),
				float(r["chan_pct"]),
				float(r["grd_pct"]),
				String(r["flags"]),
			])

	print("\n========================================================================================")
	if gate_failures.is_empty():
		print("BALANCE GATE PASSED: Every Hero is within [%.1f%%, %.1f%%]!" % [HERO_WR_MIN, HERO_WR_MAX])
		return 0
	else:
		print("BALANCE GATE WARNINGS (%d):" % gate_failures.size())
		for f: String in gate_failures:
			print("  - %s" % f)
		return 1 if strict_gate else 0


func _record_hand_draws(p: PlayerState, seen_dict: Dictionary) -> void:
	for c: CardInstance in p.hand:
		if not c.def.is_ephemeral:
			seen_dict[c.def.id] = true
	if p.chamber != null and not p.chamber.def.is_ephemeral:
		seen_dict[p.chamber.def.id] = true


func _inc_stat(card_stats: Dictionary, hid: StringName, cid: StringName, field: String) -> void:
	var key: String = "%s::%s" % [String(hid), String(cid)]
	if card_stats.has(key):
		var rec: Dictionary = card_stats[key]
		rec[field] = int(rec[field]) + 1


func _commit_match_card_outcomes(
	card_stats: Dictionary,
	hid: StringName,
	early_drawn_map: Dictionary,
	played_map: Dictionary,
	won: bool
) -> void:
	var hdef: HeroDef = CardCatalog.get_hero_def(hid)
	if hdef != null:
		for cid: StringName in hdef.starter_card_ids:
			var key: String = "%s::%s" % [String(hid), String(cid)]
			if card_stats.has(key):
				var rec: Dictionary = card_stats[key]
				if early_drawn_map.has(cid):
					rec["early_drawn_games"] = int(rec["early_drawn_games"]) + 1
					if won:
						rec["early_drawn_wins"] = int(rec["early_drawn_wins"]) + 1
				else:
					rec["early_unseen_games"] = int(rec["early_unseen_games"]) + 1
					if won:
						rec["early_unseen_wins"] = int(rec["early_unseen_wins"]) + 1
	for cid_var: Variant in played_map.keys():
		var key: String = "%s::%s" % [String(hid), String(cid_var)]
		if card_stats.has(key):
			var rec: Dictionary = card_stats[key]
			rec["played_games"] = int(rec["played_games"]) + 1
			if won:
				rec["played_wins"] = int(rec["played_wins"]) + 1
