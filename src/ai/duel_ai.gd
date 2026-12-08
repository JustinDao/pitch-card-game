class_name DuelAI
extends RefCounted

# ---------------------------------------------------------------------------
# DUEL AI v3 — TRUE-PLAYER LINE PLANNER + BREAKPOINT & CRACKBACK EVALUATOR
# Simulates a skilled human player:
# 1. Main Phase: Enumerates valid Channel subsets (<= 32) and simulates complete
#    sequenced turn lines (Draw -> Strip/Buffs/Spell-Weave -> Attacks -> Signature
#    -> End-of-Turn Chamber & Hold-Card "IP" discipline) with 4P/7P breakpoint
#    math and Turn-1 Both-Refill setup awareness.
# 2. Guard Phase: Evaluates all guard subsets (<= 64) with full On-Hit threat
#    awareness AND crackback-hand synergy scoring (never keeps unplayable brick
#    hands when a clean Battery + Payoff crackback is available).
# 3. End Phase: Orders Channeled Overclock bombs optimally and Chambers Counter
#    traps or Chambered payoffs to set up explosive 5-card turns.
# ---------------------------------------------------------------------------

static func step(engine: DuelEngine, player_idx: int) -> bool:
	if engine.winner != -1:
		return false
	if engine.get_priority_player() != player_idx:
		return false

	match engine.phase:
		DuelTypes.TurnPhase.COMBAT_GUARD:
			return _decide_guard(engine, player_idx)
		DuelTypes.TurnPhase.FLICKER_PEEK:
			return _decide_flicker_peek(engine, player_idx)
		DuelTypes.TurnPhase.END_CHANNEL_STACK:
			return _decide_channel_order(engine, player_idx)
		DuelTypes.TurnPhase.END_CHAMBER:
			return _decide_chamber(engine, player_idx)
		DuelTypes.TurnPhase.MAIN:
			return _decide_main_action(engine, player_idx)
		_:
			return false


# ---------------------------------------------------------------------------
# GUARD STEP: Context-aware + Crackback-Synergy subset evaluation (<= 64)
# ---------------------------------------------------------------------------

static func _decide_guard(engine: DuelEngine, defender_idx: int) -> bool:
	var def_p: PlayerState = engine.players[defender_idx]
	var atk_idx: int = int(engine.combat_ctx["attacker_idx"])
	var atk_p: PlayerState = engine.players[atk_idx]
	var atk_power: int = int(engine.combat_ctx["attack_power"])
	var ignore_shield: bool = bool(engine.combat_ctx["ignore_shield"])
	var atk_card: CardInstance = engine.combat_ctx.get("card", null) as CardInstance
	var on_hit_threat: float = _evaluate_on_hit_threat(engine, defender_idx, atk_card)

	var n_hand: int = def_p.hand.size()
	var hand_subsets: int = 1 << n_hand
	var chamber_options: Array[bool] = [false]
	if def_p.chamber != null:
		chamber_options.append(true)

	var free_t1_block: bool = (engine.turn_number == 1 and engine.turn_1_both_refill)

	# Dynamic HP urgency: high HP can trade life for 4/5-card crackbacks; low HP guards tightly!
	var hp_ratio: float = clampf(float(def_p.hp) / float(def_p.max_hp), 0.0, 1.0)
	var hp_point_value: float = 0.65 + pow(1.0 - hp_ratio, 1.65) * 2.15
	# Cycle-2 lookahead: when Overclocked bombs are about to come off the top of our deck, protect HP!
	if def_p.deck.size() <= 6 and def_p.known_bottom_uids.size() >= 2 and def_p.hp <= 12:
		hp_point_value *= 1.15
	if atk_p.hp <= 6 and def_p.hp >= 10:
		hp_point_value *= 0.80

	# Archetype Guard Context: detect Revenge (Vane) and Salvage (Orin) incentives once per Guard decision
	var wants_revenge: bool = (
		not def_p.took_hp_damage_since_last_turn
		and def_p.hp >= 9
		and def_p.hero.signature_id == &"grudge_hook"
	)
	var wants_salvage: bool = (def_p.hero.primary_style == DuelTypes.Style.FORGE or def_p.hero.signature_id == &"anvil_breaker")
	var cur_scrap: int = def_p.scrap.size()

	var best_score: float = -999999.0
	var best_uids: Array[int] = []
	var best_use_chamber: bool = false

	for use_ch: bool in chamber_options:
		for mask: int in range(hand_subsets):
			var uids: Array[int] = []
			var kept_after_guard: Array[CardInstance] = []
			var guard_sum: int = 0
			var card_cost_penalty: float = 0.0
			var non_eph_guarded: int = 0

			for i: int in range(n_hand):
				var c: CardInstance = def_p.hand[i]
				if (mask & (1 << i)) != 0:
					uids.append(c.uid)
					guard_sum += c.get_effective_guard(false)
					card_cost_penalty += 0.15 if free_t1_block else _hand_card_keep_value(c, def_p)
					if not c.def.is_ephemeral:
						non_eph_guarded += 1
				else:
					kept_after_guard.append(c)

			var counter_bonus: float = 0.0
			var kept_chamber: CardInstance = null if use_ch else def_p.chamber
			if use_ch and def_p.chamber != null:
				var ch_c: CardInstance = def_p.chamber
				guard_sum += ch_c.get_effective_guard(true)
				card_cost_penalty += _chamber_card_keep_value(ch_c)
				if not ch_c.def.is_ephemeral:
					non_eph_guarded += 1
				if ch_c.def.chamber_counter_damage > 0:
					var eff_cc: int = ch_c.def.chamber_counter_damage
					if atk_p.shield > 0:
						eff_cc = maxi(0, eff_cc - atk_p.shield)
					if eff_cc >= atk_p.hp:
						counter_bonus += 5000.0
					else:
						counter_bonus += float(ch_c.def.chamber_counter_damage) * 1.6
				if ch_c.def.chamber_counter_draw > 0:
					counter_bonus += float(ch_c.def.chamber_counter_draw) * 3.1
				if ch_c.def.chamber_counter_next_atk_bonus > 0:
					counter_bonus += float(ch_c.def.chamber_counter_next_atk_bonus) * 1.35
				if ch_c.def.chamber_counter_flush_chamber and atk_p.chamber != null:
					counter_bonus += 2.3
				if ch_c.def.chamber_counter_tax_sig > 0:
					counter_bonus += float(ch_c.def.chamber_counter_tax_sig) * 1.35

			var unblocked: int = maxi(0, atk_power - guard_sum)
			var eff_shield: int = 0 if ignore_shield else def_p.shield
			var hp_loss: int = maxi(0, unblocked - eff_shield)
			var overblock: int = maxi(0, (guard_sum + eff_shield) - atk_power)

			var score: float = 0.0
			if hp_loss >= def_p.hp:
				score -= 3000.0 + float(hp_loss) * 25.0
			score -= float(hp_loss) * hp_point_value
			if hp_loss > 0:
				score -= on_hit_threat
			score -= card_cost_penalty
			score -= float(overblock) * 0.28
			score += counter_bonus

			# Archetype Guard #1 — Revenge (Vane): intentionally let 1-2 clean damage through at healthy HP to ignite Revenge!
			if not free_t1_block and not def_p.took_hp_damage_since_last_turn and hp_loss >= 1 and hp_loss <= 2 and hp_loss < def_p.hp and on_hit_threat < 2.2:
				var has_revenge_payoff: bool = wants_revenge
				if not has_revenge_payoff:
					for kc: CardInstance in kept_after_guard:
						if kc.def.bonus_power_if_damaged_last_turn > 0:
							has_revenge_payoff = true
							break
				if has_revenge_payoff and def_p.hp - hp_loss >= 7:
					score += 1.65

			# Archetype Guard #2 — Salvage (Orin): guarding feeds Scrap toward Salvage 4 / 6 / 7 thresholds!
			if wants_salvage and non_eph_guarded > 0 and cur_scrap < 7:
				var new_scrap: int = cur_scrap + non_eph_guarded
				score += float(non_eph_guarded) * 0.42
				for thresh: int in [4, 6, 7]:
					if cur_scrap < thresh and new_scrap >= thresh:
						score += 0.85

			# Crackback-hand synergy: reward keeping a coherent playable hand (Battery + Payoff or 0C plays),
			# and penalize keeping bricked 2-3 Cost cards with zero fuel!
			if not free_t1_block and not kept_after_guard.is_empty():
				score += _score_crackback_cohesion(kept_after_guard, kept_chamber, def_p)

			if score > best_score:
				best_score = score
				best_uids = uids
				best_use_chamber = use_ch

	return engine.submit_guard(defender_idx, best_uids, best_use_chamber)


static func _score_crackback_cohesion(kept: Array[CardInstance], kept_chamber: CardInstance, def_p: PlayerState) -> float:
	var max_pitch: int = 0
	var total_pitch: int = 0
	var heavy_cards: int = 0
	var playable_zero: int = 0
	var has_attack: bool = (kept_chamber != null and kept_chamber.def.card_type == DuelTypes.CardType.ATTACK)
	var has_buff_only: bool = false

	for c: CardInstance in kept:
		if not c.def.is_ephemeral:
			total_pitch += c.def.charge
			max_pitch = maxi(max_pitch, c.def.charge)
		if c.get_base_cost() >= 2:
			heavy_cards += 1
		elif c.get_base_cost() == 0:
			playable_zero += 1
		if c.def.card_type == DuelTypes.CardType.ATTACK:
			has_attack = true
		for op_dict: Dictionary in c.def.ops:
			if String(op_dict.get("op", "")) == "buff_next_attack":
				has_buff_only = true

	var bonus: float = 0.0
	# Clean Battery + Heavy Payoff pair!
	if heavy_cards >= 1 and kept.size() >= 2 and max_pitch >= 2:
		bonus += 0.95
	# Bricked hand: holding heavy 2-3 Cost card(s) with no other card to pitch for them!
	if heavy_cards >= 1 and kept.size() == 1 and kept_chamber == null:
		bonus -= 1.25
	elif heavy_cards >= 2 and max_pitch < 2:
		bonus -= 0.95
	# Don't keep a buff technique stranded without an attack or Signature!
	if has_buff_only and not has_attack and def_p.get_signature_cost() > total_pitch:
		bonus -= 0.75
	# Bonus for keeping a Chambered payoff + fuel for a 5-card crackback
	if kept_chamber != null and (kept_chamber.def.chambered_bonus_power > 0 or kept_chamber.def.chambered_cost_reduction > 0) and max_pitch >= 2:
		bonus += 0.65
	if playable_zero >= 1:
		bonus += 0.25
	return bonus


static func _evaluate_on_hit_threat(engine: DuelEngine, defender_idx: int, atk_card: CardInstance) -> float:
	var def_p: PlayerState = engine.players[defender_idx]
	if atk_card == null:
		var atk_idx: int = int(engine.combat_ctx.get("attacker_idx", 1 - defender_idx))
		var sig_id: StringName = StringName(engine.combat_ctx.get("signature_id", &""))
		if sig_id == &"flicker_cut":
			return 0.45 # On-Hit: Next Attack +1 Power (worth soaking with Shield, NEVER burning a 2-3 Guard card for 1+1=2 dmg!)
		if sig_id == &"static_verdict" and engine.players[atk_idx].signature_bonus_power < 2:
			return 2.0 # Letting Static Verdict ramp permanently into 3-4P is dangerous!
		return 0.0

	var threat: float = 0.0
	for op_dict: Dictionary in atk_card.def.ops:
		if String(op_dict.get("when", "")) != "on_hit":
			continue
		var op_name: String = String(op_dict.get("op", ""))
		match op_name:
			"draw":
				threat += float(int(op_dict.get("amount", 1))) * 3.4
			"bonus_damage":
				var max_hp_cond: int = int(op_dict.get("max_enemy_hp", 0))
				if max_hp_cond <= 0 or def_p.hp <= max_hp_cond:
					threat += float(int(op_dict.get("amount", 0))) * 1.45
			"scrap_enemy_chamber":
				if def_p.chamber != null:
					threat += 4.6
			"flush_enemy_chamber":
				if def_p.chamber != null:
					threat += 3.1
			"queue_enemy_discard":
				threat += 3.9
			"tax_enemy_signature":
				threat += 1.65
			"mill_enemy_deck":
				var m_amt: float = float(int(op_dict.get("amount", 1)))
				threat += m_amt * (1.8 if def_p.deck.size() <= 10 else 1.15)
			"strip_enemy_shield":
				if def_p.shield > 0:
					threat += float(def_p.shield) * 1.1
			"shield":
				threat += float(int(op_dict.get("amount", 1))) * 1.15
			"buff_next_attack":
				threat += float(int(op_dict.get("amount", 1))) * 1.15
			"reforge_from_scrap":
				threat += 1.85
			"gain_charge":
				threat += float(int(op_dict.get("amount", 1))) * 1.0
	return threat


static func _hand_card_keep_value(c: CardInstance, def_p: PlayerState) -> float:
	if c.def.is_ephemeral:
		return 1.85
	var val: float = 2.65
	if c.overclock_stacks > 0:
		val += float(c.overclock_stacks) * 1.30
	if c.def.card_type == DuelTypes.CardType.ATTACK and c.get_base_power() >= 5:
		val += 0.55
	if c.def.has_chamber_counter() and def_p.chamber == null:
		val += 0.45
	# Slightly prefer blocking with 3G cards that have modest play value over 2G Blue batteries
	if c.def.guard >= 3 and c.def.charge == 1 and c.def.card_type == DuelTypes.CardType.TECHNIQUE and def_p.chamber != null:
		val -= 0.35
	return val


static func _chamber_card_keep_value(c: CardInstance) -> float:
	if c.def.has_chamber_counter():
		return 1.80 # Built to guard from Chamber!
	var val: float = 3.15
	if c.def.chambered_bonus_power > 0 or c.def.chambered_draw > 0 or c.def.chambered_cost_reduction > 0:
		val += 1.20
	if c.overclock_stacks > 0:
		val += float(c.overclock_stacks) * 0.95
	return val


# ---------------------------------------------------------------------------
# MAIN PHASE: Full-Turn Combinatorial Line Planner (with Hold/IP & Breakpoints)
# ---------------------------------------------------------------------------

static func _decide_main_action(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	if p.actions_remaining <= 0:
		return engine.begin_end_phase(player_idx)
	var opp: PlayerState = engine.players[1 - player_idx]

	var n_hand: int = p.hand.size()
	var max_mask: int = 1 << n_hand
	var t1_free_opp_block: bool = (engine.turn_number == 1 and engine.turn_1_both_refill)

	# Baseline: End turn immediately (hold/IP cards + reserve best card for empty Chamber)
	var best_score: float = _score_end_turn_reserve(p, opp, p.hand, p.chamber, p.total_charge(), p.shield)
	var best_first_action: Dictionary = {"kind": "end_turn"}

	var max_possible_spend: int = 0
	if not p.signature_used_this_turn:
		max_possible_spend += p.get_signature_cost()
	for hc: CardInstance in p.hand:
		max_possible_spend += hc.get_base_cost()
	if p.chamber != null:
		max_possible_spend += p.chamber.get_base_cost()

	for mask: int in range(max_mask):
		var pitch_cards: Array[CardInstance] = []
		var kept_hand: Array[CardInstance] = []
		var added_charge: int = 0
		var pitch_styles: Array[DuelTypes.Style] = []
		var pitch_oc_equity: float = 0.0
		var used_ephemeral_pitch: bool = false

		for i: int in range(n_hand):
			var c: CardInstance = p.hand[i]
			if (mask & (1 << i)) != 0:
				pitch_cards.append(c)
				added_charge += c.def.charge
				pitch_styles.append(c.def.style)
				if c.def.is_ephemeral:
					used_ephemeral_pitch = true
				elif c.def.has_overclock() and c.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS:
					pitch_oc_equity += 1.15
			else:
				kept_hand.append(c)

		if added_charge > 0 and max_possible_spend == 0:
			continue
		if added_charge > max_possible_spend + 2:
			continue

		var line: Dictionary = _simulate_turn_line(
			p, opp, kept_hand, pitch_cards, pitch_styles, added_charge,
			pitch_oc_equity, used_ephemeral_pitch, t1_free_opp_block
		)
		var sc: float = float(line["score"])
		if sc > best_score:
			best_score = sc
			best_first_action = line["first_action"]

	var kind: String = String(best_first_action.get("kind", "end_turn"))
	match kind:
		"channel":
			return engine.channel_card(player_idx, int(best_first_action["card_uid"]))
		"play":
			return engine.play_card(player_idx, int(best_first_action["card_uid"]))
		"signature":
			return engine.activate_signature(player_idx)
		_:
			return engine.begin_end_phase(player_idx)


static func _simulate_turn_line(
	p: PlayerState,
	opp: PlayerState,
	kept_hand: Array[CardInstance],
	pitch_cards: Array[CardInstance],
	_pitch_styles: Array[DuelTypes.Style],
	_added_charge: int,
	pitch_oc_equity: float,
	used_ephemeral_pitch: bool,
	t1_free_opp_block: bool
) -> Dictionary:
	var pool_pips: Array[DuelTypes.Style] = p.charge_pips.duplicate()
	var channeled_styles: Array[DuelTypes.Style] = p.channeled_styles_this_turn.duplicate()
	for pc: CardInstance in pitch_cards:
		for _k: int in range(pc.def.charge):
			pool_pips.append(pc.def.style)
		channeled_styles.append(pc.def.style)

	var ordered_pitches: Array[CardInstance] = pitch_cards.duplicate()
	ordered_pitches.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
		return a.def.charge > b.def.charge
	)

	var opp_free_block_rem: int = (opp.hand.size() * 2 + 2) if t1_free_opp_block else 0
	var base_penalties: float = (-1.65 if used_ephemeral_pitch else 0.0)
	var opp_max_guard: int = opp.hand.size() * 3 + (3 if opp.chamber != null else 0)

	var best_res: Dictionary = {
		"score": -999.0,
		"first_action": {"kind": "end_turn"},
	}
	var budget: Array[int] = [20]

	_dfs_turn_seq(
		p, opp,
		kept_hand, p.chamber,
		pool_pips, channeled_styles,
		p.actions_remaining,
		p.techniques_played_this_turn,
		p.attacks_played_this_turn,
		p.cards_played_this_turn,
		p.cards_channeled_this_turn + pitch_cards.size(),
		p.next_attack_bonus_power,
		opp.shield,
		opp.chamber != null,
		p.hp,
		p.shield,
		p.signature_used_this_turn,
		pitch_oc_equity + base_penalties,
		0,
		opp_free_block_rem,
		t1_free_opp_block,
		opp_max_guard,
		false,
		0,
		{},
		best_res,
		budget
	)

	if float(best_res["score"]) <= -998.0:
		return {"score": -999.0, "first_action": {"kind": "end_turn"}}

	if not ordered_pitches.is_empty():
		best_res["first_action"] = {"kind": "channel", "card_uid": ordered_pitches[0].uid}
	return best_res


static func _dfs_turn_seq(
	p: PlayerState,
	opp: PlayerState,
	remaining: Array[CardInstance],
	chamber_card: CardInstance,
	pool_pips: Array[DuelTypes.Style],
	channeled_styles: Array[DuelTypes.Style],
	sim_actions: int,
	tech_count: int,
	atk_count: int,
	cards_played: int,
	chan_count: int,
	next_atk_buff: int,
	opp_shield_sim: int,
	opp_chamber_up: bool,
	self_hp_sim: int,
	self_shield_sim: int,
	sig_used_sim: bool,
	total_val: float,
	total_attack_dmg: int,
	opp_free_block_rem: int,
	t1_free_opp_block: bool,
	opp_max_guard: int,
	first_atk_was_probe: bool,
	depth: int,
	first_action: Dictionary,
	best_res: Dictionary,
	budget: Array[int]
) -> void:
	var charge_left: int = pool_pips.size()

	# Evaluate stopping right here (only if at least 1 play/signature was taken in this line)
	if depth > 0:
		var end_sc: float = total_val
		if next_atk_buff > 0:
			end_sc -= float(next_atk_buff) * 0.9
		if not t1_free_opp_block and total_attack_dmg >= opp.hp + opp_max_guard:
			end_sc += 120.0
		elif not t1_free_opp_block and total_attack_dmg >= opp.hp + opp.hand.size() * 2:
			end_sc += 4.5
		end_sc += _score_end_turn_reserve(p, opp, remaining, chamber_card, charge_left, self_shield_sim)
		if p.chamber != null and chamber_card == null:
			end_sc -= 1.2
		if end_sc > float(best_res["score"]):
			best_res["score"] = end_sc
			best_res["first_action"] = first_action

	if sim_actions <= 0 or depth >= 6 or budget[0] <= 0:
		return

	# Gather legal candidates (deduplicating identical hand cards at this depth)
	var seen_hand_keys: Dictionary = {}
	var candidates: Array[Dictionary] = []

	for c: CardInstance in remaining:
		var is_sync_avail: bool = _sim_has_sync(pool_pips, channeled_styles, c.def.sync_style, c.get_base_cost())
		var eff_cost: int = c.get_effective_cost(is_sync_avail, false)
		if c.def.card_type == DuelTypes.CardType.ATTACK and atk_count == 0 and p.first_attack_tax_this_turn > 0:
			eff_cost += p.first_attack_tax_this_turn
		if eff_cost > charge_left:
			continue
		if c.def.is_ephemeral:
			if not _sim_has_costed_play(remaining, chamber_card, c.uid, sig_used_sim, p.get_signature_cost(), charge_left):
				continue
		# Skip wasting a +3 Blue battery from hand for a tiny 1-dmg ping unless it's a Chain starter
		if c.def.card_type == DuelTypes.CardType.ATTACK and c.def.charge >= 3 and c.get_base_power() + next_atk_buff <= 1 and not c.def.grants_action:
			continue
		var dk: String = "%s_%d" % [String(c.def.id), c.overclock_stacks]
		if seen_hand_keys.has(dk):
			continue
		seen_hand_keys[dk] = true
		var keeps_act: bool = c.def.grants_action or (is_sync_avail and c.def.sync_grants_action)
		candidates.append({
			"kind": "play",
			"card": c,
			"from_chamber": false,
			"sync": is_sync_avail,
			"cost": eff_cost,
			"chain": keeps_act,
		})

	if chamber_card != null:
		var is_sync_ch: bool = _sim_has_sync(pool_pips, channeled_styles, chamber_card.def.sync_style, chamber_card.get_base_cost())
		var eff_cost_ch: int = chamber_card.get_effective_cost(is_sync_ch, true)
		if chamber_card.def.card_type == DuelTypes.CardType.ATTACK and atk_count == 0 and p.first_attack_tax_this_turn > 0:
			eff_cost_ch += p.first_attack_tax_this_turn
		if eff_cost_ch <= charge_left:
			var keeps_act_ch: bool = chamber_card.def.grants_action or (is_sync_ch and chamber_card.def.sync_grants_action)
			candidates.append({
				"kind": "play",
				"card": chamber_card,
				"from_chamber": true,
				"sync": is_sync_ch,
				"cost": eff_cost_ch,
				"chain": keeps_act_ch,
			})

	if not sig_used_sim:
		var sig_cost: int = p.get_signature_cost()
		if sig_cost <= charge_left:
			candidates.append({
				"kind": "signature",
				"cost": sig_cost,
				"chain": p.hero.signature_grants_action,
			})

	# Explore Chain starters first so DFS finds strong multi-card lines quickly within budget!
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ac: int = 1 if bool(a["chain"]) else 0
		var bc: int = 1 if bool(b["chain"]) else 0
		if ac != bc:
			return ac > bc
		return int(a["cost"]) < int(b["cost"])
	)

	for cand: Dictionary in candidates:
		if budget[0] <= 0:
			break
		budget[0] -= 1

		var ak: String = String(cand["kind"])
		var spent: int = int(cand["cost"])
		var n_pips: Array[DuelTypes.Style] = pool_pips.duplicate()
		var n_actions: int = maxi(0, sim_actions - 1)
		var n_tech: int = tech_count
		var n_atk: int = atk_count
		var n_played: int = cards_played + 1
		var n_buff: int = next_atk_buff
		var n_opp_sh: int = opp_shield_sim
		var n_opp_ch: bool = opp_chamber_up
		var n_self_hp: int = self_hp_sim
		var n_self_sh: int = self_shield_sim
		var n_sig_used: bool = sig_used_sim
		var n_chamber: CardInstance = chamber_card
		var n_rem: Array[CardInstance] = remaining
		var n_val: float = total_val
		var n_dmg: int = total_attack_dmg
		var n_free_blk: int = opp_free_block_rem
		var n_probe: bool = first_atk_was_probe
		var n_first: Dictionary = first_action

		if ak == "play":
			var c: CardInstance = cand["card"] as CardInstance
			var from_ch: bool = bool(cand["from_chamber"])
			var is_sync: bool = bool(cand["sync"])
			if depth == 0:
				n_first = {"kind": "play", "card_uid": c.uid}
			_sim_spend_charge(n_pips, spent, c.def.sync_style)
			if bool(cand["chain"]):
				n_actions += 1
			if from_ch:
				n_chamber = null
			else:
				n_rem = remaining.duplicate()
				n_rem.erase(c)

			if c.def.card_type == DuelTypes.CardType.TECHNIQUE:
				n_tech += 1
				if c.overclock_stacks > 0 and c.def.overclock_draw_on_play > 0:
					n_val += float(c.def.overclock_draw_on_play) * 3.1
				if c.overclock_stacks > 0 and c.def.overclock_next_attack_bonus > 0:
					n_buff += c.def.overclock_next_attack_bonus
				var oc_sh_applied_by_op: bool = false
				for op_dict: Dictionary in c.def.ops:
					var min_s_sim: int = int(op_dict.get("min_scrap", 0))
					if min_s_sim > 0 and p.scrap.size() < min_s_sim:
						continue
					var min_m_sim: int = int(op_dict.get("min_momentum", 0))
					if min_m_sim > 0 and cards_played < min_m_sim:
						continue
					var opn: String = String(op_dict.get("op", ""))
					match opn:
						"exile_enemy_scrap":
							var ex_n: int = mini(int(op_dict.get("amount", 3)), opp.scrap.size())
							var sh_ex: int = int(op_dict.get("base_shield", 0)) + (int(op_dict.get("bonus_shield", 0)) if ex_n >= 2 else 0)
							n_self_sh += sh_ex
							n_val += float(sh_ex) * 1.15 + float(ex_n) * (0.95 if opp.hero.primary_style == DuelTypes.Style.FORGE else 0.25)
						"reforge_from_scrap":
							if not p.scrap.is_empty():
								n_val += 2.85 if p.deck.size() <= 12 else 2.15
						"reclaim_scrap":
							if not bool(op_dict.get("require_overclock", false)) or c.overclock_stacks > 0:
								if not p.scrap.is_empty():
									n_val += 2.6 if p.deck.size() <= 10 else 1.6
						"tax_enemy_attack":
							n_val += _score_attack_tax(opp)
						"tax_enemy_signature":
							n_val += 1.4
						"gain_charge":
							var gc_a: int = int(op_dict.get("amount", 1))
							var gc_st: DuelTypes.Style = op_dict.get("style", DuelTypes.Style.COMMON) as DuelTypes.Style
							for _gc: int in range(gc_a):
								n_pips.append(gc_st)
							n_val += float(gc_a) * 0.45
						"draw":
							n_val += float(int(op_dict.get("amount", 0))) * 3.1
						"buff_next_attack":
							var b_amt: int = int(op_dict.get("amount", 0))
							if bool(op_dict.get("add_overclock_buff", false)):
								b_amt += c.overclock_stacks * c.def.overclock_buff_per_stack
							n_buff += b_amt
						"shield":
							var sh_a: int = int(op_dict.get("amount", 0))
							if bool(op_dict.get("add_overclock_shield", false)) and c.overclock_stacks > 0:
								sh_a += c.overclock_stacks * maxi(1, c.def.overclock_shield_on_play)
								oc_sh_applied_by_op = true
							n_self_sh += sh_a
							n_val += float(sh_a) * (1.55 if n_self_hp <= 6 else 1.15)
						"heal":
							var h_a: int = int(op_dict.get("amount", 0))
							if bool(op_dict.get("add_overclock_buff", false)):
								h_a += c.overclock_stacks * c.def.overclock_buff_per_stack
							var eff_h: int = mini(p.max_hp - n_self_hp, h_a)
							n_self_hp += eff_h
							n_val += float(eff_h) * 1.35
						"strip_enemy_shield":
							if n_opp_sh > 0:
								n_val += float(n_opp_sh) * 1.35
								n_opp_sh = 0
						"flush_enemy_chamber":
							if n_opp_ch:
								n_val += 1.9
								n_opp_ch = false
						"gain_self_charge":
							for _g: int in range(c.def.charge):
								n_pips.append(c.def.style)
				if not oc_sh_applied_by_op and c.overclock_stacks > 0 and c.def.overclock_shield_on_play > 0:
					n_self_sh += c.def.overclock_shield_on_play
					n_val += float(c.def.overclock_shield_on_play) * 1.15
			else:
				var had_buff: bool = (n_buff > 0)
				var pwr: int = c.get_base_power() + n_buff
				n_buff = 0
				if is_sync and c.def.sync_bonus_power > 0:
					pwr += c.def.sync_bonus_power
				if c.def.bonus_power_if_technique_played > 0 and n_tech >= 1:
					pwr += c.def.bonus_power_if_technique_played
				if c.def.bonus_power_if_damaged_last_turn > 0 and p.took_hp_damage_since_last_turn:
					pwr += c.def.bonus_power_if_damaged_last_turn
				if c.def.salvage_bonus_power > 0 and p.scrap.size() >= c.def.salvage_threshold:
					pwr += c.def.salvage_bonus_power
				if c.def.momentum_bonus_power > 0 and cards_played >= c.def.momentum_threshold:
					pwr += c.def.momentum_bonus_power
				if c.def.bonus_power_if_enemy_wall > 0 and (n_opp_sh > 0 or opp.scrap.size() >= 5):
					pwr += c.def.bonus_power_if_enemy_wall
				if from_ch and c.def.chambered_bonus_power > 0:
					if c.def.chambered_low_hp_threshold <= 0 or opp.hp <= c.def.chambered_low_hp_threshold:
						pwr += c.def.chambered_bonus_power
				if from_ch and c.def.chambered_shield > 0:
					n_self_sh += c.def.chambered_shield
					n_val += float(c.def.chambered_shield) * 1.15
				if from_ch and c.def.chambered_draw > 0:
					n_val += float(c.def.chambered_draw) * 3.1
				for aop: Dictionary in c.def.ops:
					if String(aop.get("when", "")) != "on_play":
						continue
					if bool(aop.get("require_sync", false)) and not is_sync:
						continue
					match String(aop.get("op", "")):
						"shield":
							var sh_a2: int = int(aop.get("amount", 0))
							if bool(aop.get("add_overclock_shield", false)) and c.overclock_stacks > 0:
								sh_a2 += c.overclock_stacks
							n_self_sh += sh_a2
							n_val += float(sh_a2) * 1.15
						"tax_enemy_attack":
							n_val += _score_attack_tax(opp)
						"tax_enemy_signature":
							n_val += 1.4

				var ig_sh: bool = is_sync and c.def.sync_unpreventable
				var dmg_after_sh: int = pwr if ig_sh else maxi(0, pwr - n_opp_sh)
				if not ig_sh:
					n_opp_sh = maxi(0, n_opp_sh - pwr)

				# Trap baiting: leading with a small unbuffed probe before a heavy follow-up against a face-down Chamber!
				if n_opp_ch:
					if n_atk == 0 and not had_buff and dmg_after_sh <= 3:
						n_probe = true
					elif n_atk >= 1 and n_probe and (dmg_after_sh >= 5 or had_buff):
						n_val += 0.65
						n_probe = false

				n_atk += 1
				n_dmg += dmg_after_sh

				var eff_pressure_dmg: int = dmg_after_sh
				if n_free_blk > 0:
					var absorbed: int = mini(n_free_blk, dmg_after_sh)
					n_free_blk -= absorbed
					eff_pressure_dmg = dmg_after_sh - absorbed
					n_val += float(absorbed) * 0.25

				n_val += float(eff_pressure_dmg) * 1.18
				if eff_pressure_dmg > 0:
					var oh_v: float = _sim_on_hit_value(c, opp, n_opp_ch)
					n_val += oh_v
					if eff_pressure_dmg == 4 or eff_pressure_dmg == 7:
						n_val += 0.55 + (0.45 if oh_v > 0.0 else 0.0)
		else:
			if depth == 0:
				n_first = {"kind": "signature"}
			_sim_spend_charge(n_pips, spent, DuelTypes.Style.COMMON)
			if p.hero.signature_grants_action:
				n_actions += 1
			n_sig_used = true
			var sig_had_buff: bool = (n_buff > 0)
			var spwr: int = p.hero.signature_power + n_buff
			n_buff = 0
			match p.hero.signature_id:
				&"piston_jab":
					if n_atk >= 1:
						spwr += 1
				&"arcane_volley":
					spwr = mini(2, p.hero.signature_power + chan_count) + (spwr - p.hero.signature_power)
				&"grudge_hook":
					if p.took_hp_damage_since_last_turn:
						spwr += 1
				&"static_verdict":
					spwr += p.signature_bonus_power
					if p.signature_bonus_power < 2:
						n_val += 1.4
				&"anvil_breaker":
					if p.scrap.size() >= 7:
						spwr += 1
				&"chrono_snap":
					if cards_played >= 3:
						spwr += 2
			var sdmg: int = maxi(0, spwr - n_opp_sh)
			n_opp_sh = maxi(0, n_opp_sh - spwr)
			if n_opp_ch:
				if n_atk == 0 and not sig_had_buff and sdmg <= 3:
					n_probe = true
				elif n_atk >= 1 and n_probe and (sdmg >= 4 or sig_had_buff):
					n_val += 0.65
					n_probe = false
			n_atk += 1
			n_dmg += sdmg
			var eff_sdmg: int = sdmg
			if n_free_blk > 0:
				var sab: int = mini(n_free_blk, sdmg)
				n_free_blk -= sab
				eff_sdmg = sdmg - sab
				n_val += float(sab) * 0.25
			n_val += float(eff_sdmg) * 1.22
			if eff_sdmg == 4:
				n_val += 0.50
			if p.hero.signature_id == &"flicker_cut" and eff_sdmg > 0:
				n_buff += 1
				if p.hero.signature_flicker_peek:
					n_val += 2.2

		_dfs_turn_seq(
			p, opp,
			n_rem, n_chamber,
			n_pips, channeled_styles,
			n_actions,
			n_tech, n_atk, n_played, chan_count,
			n_buff, n_opp_sh, n_opp_ch,
			n_self_hp, n_self_sh,
			n_sig_used,
			n_val, n_dmg,
			n_free_blk, t1_free_opp_block, opp_max_guard,
			n_probe,
			depth + 1,
			n_first,
			best_res,
			budget
		)


static func _eval_sim_card_play(
	c: CardInstance,
	from_ch: bool,
	is_sync: bool,
	eff_cost: int,
	p: PlayerState,
	opp: PlayerState,
	remaining: Array[CardInstance],
	chamber_card: CardInstance,
	tech_count: int,
	next_atk_buff: int,
	opp_shield_sim: int,
	opp_chamber_up: bool,
	self_hp_sim: int,
	_self_shield_sim: int,
	sig_used_sim: bool,
	reserve_uid: int,
	opp_free_block_rem: int
) -> float:
	var priority: float = 0.0
	if c.def.card_type == DuelTypes.CardType.TECHNIQUE:
		var has_atk: bool = _sim_has_attack(remaining, chamber_card, c.uid, sig_used_sim)
		if tech_count == 0 and _sim_has_spellweave(remaining, chamber_card):
			priority += 3.5
		if c.overclock_stacks > 0 and c.def.overclock_draw_on_play > 0:
			priority += 5.5
		if c.overclock_stacks > 0 and c.def.overclock_next_attack_bonus > 0:
			priority += 4.2 if has_atk else -1.5
		if c.overclock_stacks > 0 and c.def.overclock_shield_on_play > 0:
			priority += float(c.def.overclock_shield_on_play) * 1.15
		for op_dict: Dictionary in c.def.ops:
			var min_s_op: int = int(op_dict.get("min_scrap", 0))
			if min_s_op > 0 and p.scrap.size() < min_s_op:
				continue
			var min_m_op: int = int(op_dict.get("min_momentum", 0))
			if min_m_op > 0 and (p.cards_played_this_turn + tech_count) < min_m_op:
				continue
			var opn: String = String(op_dict.get("op", ""))
			match opn:
				"draw":
					priority += 6.0
				"strip_enemy_shield":
					if opp_shield_sim > 0 and has_atk:
						priority += 5.0 + float(opp_shield_sim) * 1.5
				"buff_next_attack":
					if has_atk:
						var amt: int = int(op_dict.get("amount", 0)) + (c.overclock_stacks * c.def.overclock_buff_per_stack if bool(op_dict.get("add_overclock_buff", false)) else 0)
						priority += 4.0 + float(amt) * 1.3
					else:
						priority -= 4.0
				"shield":
					priority += float(int(op_dict.get("amount", 0))) * 1.15
				"heal":
					var h_a: int = int(op_dict.get("amount", 0)) + (c.overclock_stacks * c.def.overclock_buff_per_stack if bool(op_dict.get("add_overclock_buff", false)) else 0)
					var missing: int = p.max_hp - self_hp_sim
					if missing <= 0 and not (c.overclock_stacks > 0 and c.def.overclock_draw_on_play > 0):
						priority -= 2.5
					else:
						priority += float(mini(missing, h_a)) * 1.35
				"flush_enemy_chamber":
					priority += 2.2 if opp_chamber_up else 0.0
				"tax_enemy_attack":
					priority += 2.35
				"reclaim_scrap":
					if not bool(op_dict.get("require_overclock", false)) or c.overclock_stacks > 0:
						if not p.scrap.is_empty():
							priority += 2.8 if p.deck.size() <= 10 else 1.5
				"exile_enemy_scrap":
					var ex_p: int = mini(int(op_dict.get("amount", 3)), opp.scrap.size())
					var sh_p: int = int(op_dict.get("base_shield", 0)) + (int(op_dict.get("bonus_shield", 0)) if ex_p >= 2 else 0)
					priority += float(sh_p) * 1.15 + float(ex_p) * (1.1 if opp.hero.primary_style == DuelTypes.Style.FORGE else 0.25)
				"reforge_from_scrap":
					var min_s_rf: int = int(op_dict.get("min_scrap", 0))
					if p.scrap.size() >= maxi(1, min_s_rf):
						priority += 3.0 if p.deck.size() <= 12 else 2.2
				"gain_charge":
					priority += float(int(op_dict.get("amount", 1))) * 1.45
				"gain_self_charge":
					priority += 2.2
		if not from_ch and c.uid == reserve_uid:
			priority -= 3.2
	else:
		var pwr: int = c.get_base_power() + next_atk_buff
		if is_sync and c.def.sync_bonus_power > 0:
			pwr += c.def.sync_bonus_power
		if c.def.bonus_power_if_technique_played > 0 and tech_count >= 1:
			pwr += c.def.bonus_power_if_technique_played
		if c.def.bonus_power_if_damaged_last_turn > 0 and p.took_hp_damage_since_last_turn:
			pwr += c.def.bonus_power_if_damaged_last_turn
		if c.def.salvage_bonus_power > 0 and p.scrap.size() >= c.def.salvage_threshold:
			pwr += c.def.salvage_bonus_power
		if c.def.momentum_bonus_power > 0 and (p.cards_played_this_turn + tech_count) >= c.def.momentum_threshold:
			pwr += c.def.momentum_bonus_power
		if c.def.bonus_power_if_enemy_wall > 0 and (opp_shield_sim > 0 or opp.scrap.size() >= 5):
			pwr += c.def.bonus_power_if_enemy_wall
		if from_ch and c.def.chambered_bonus_power > 0:
			if c.def.chambered_low_hp_threshold <= 0 or opp.hp <= c.def.chambered_low_hp_threshold:
				pwr += c.def.chambered_bonus_power
		var ig_sh: bool = is_sync and c.def.sync_unpreventable
		var eff_dmg: int = pwr if ig_sh else maxi(0, pwr - opp_shield_sim)

		# Don't waste a +3 Blue battery from hand for a tiny 1-damage ping when holding it is better!
		if not from_ch and c.def.charge >= 3 and eff_dmg <= 1 and not (c.def.chambered_shield > 0 and from_ch):
			return -1.5

		if opp_free_block_rem > 0 and eff_dmg <= opp_free_block_rem:
			priority += float(eff_dmg) * 0.25
		else:
			priority += float(eff_dmg) * 1.18
			if eff_dmg > 0:
				var oh_v: float = _sim_on_hit_value(c, opp, opp_chamber_up)
				priority += oh_v
				if eff_dmg == 4 or eff_dmg == 7:
					priority += 0.55 + (0.45 if oh_v > 0.0 else 0.0)
		if from_ch and c.def.chambered_shield > 0:
			priority += float(c.def.chambered_shield) * 1.15
		if from_ch and c.def.chambered_draw > 0:
			priority += float(c.def.chambered_draw) * 3.1
		for aop: Dictionary in c.def.ops:
			if String(aop.get("when", "")) != "on_play":
				continue
			if bool(aop.get("require_sync", false)) and not is_sync:
				continue
			match String(aop.get("op", "")):
				"shield":
					var sh_a: int = int(aop.get("amount", 0))
					if bool(aop.get("add_overclock_shield", false)) and c.overclock_stacks > 0:
						sh_a += c.overclock_stacks
					priority += float(sh_a) * 1.15
				"tax_enemy_attack":
					priority += 2.2
				"tax_enemy_signature":
					priority += 1.4
		priority += float(eff_cost) * 0.25
		# Regular-player trap baiting: when opponent has a face-down Chamber and we have multiple attacks,
		# slightly prefer leading with a smaller poke before our buffed/heavy finisher!
		if opp_chamber_up and next_atk_buff == 0 and eff_dmg <= 4 and _sim_has_other_heavy_attack(remaining, chamber_card, c.uid):
			priority += 0.45
		if not from_ch and c.uid == reserve_uid:
			priority -= 2.8
		if tech_count == 0 and c.def.bonus_power_if_technique_played > 0:
			priority -= 1.5

	return priority


static func _eval_sim_signature(
	p: PlayerState,
	_opp: PlayerState,
	remaining: Array[CardInstance],
	chamber_card: CardInstance,
	atk_count: int,
	chan_count: int,
	next_atk_buff: int,
	opp_shield_sim: int,
	charge_left: int,
	opp_free_block_rem: int
) -> float:
	var spwr: int = p.hero.signature_power + next_atk_buff
	match p.hero.signature_id:
		&"piston_jab":
			if atk_count >= 1:
				spwr += 1
		&"arcane_volley":
			spwr = mini(2, p.hero.signature_power + chan_count) + next_atk_buff
		&"grudge_hook":
			if p.took_hp_damage_since_last_turn:
				spwr += 1
		&"static_verdict":
			spwr += p.signature_bonus_power
		&"anvil_breaker":
			if p.scrap.size() >= 7:
				spwr += 1
		&"chrono_snap":
			if (p.cards_played_this_turn + atk_count) >= 3:
				spwr += 2
	var sdmg: int = maxi(0, spwr - opp_shield_sim)
	var val: float = float(sdmg) * (0.25 if (opp_free_block_rem > 0 and sdmg <= opp_free_block_rem) else 1.22)
	if p.hero.signature_id == &"static_verdict":
		if p.signature_bonus_power < 2:
			val += 1.4
	if sdmg == 4 and opp_free_block_rem == 0:
		val += 0.50
	if p.hero.signature_id == &"flicker_cut":
		if sdmg > 0 and opp_free_block_rem == 0:
			if _sim_has_playable_attack(remaining, chamber_card, charge_left):
				val += 1.1
			if p.hero.signature_flicker_peek:
				val += 2.2
		elif p.hero.signature_flicker_peek:
			val -= 1.8
	if p.hero.signature_id == &"piston_jab" and atk_count == 0 and _sim_has_playable_attack(remaining, chamber_card, charge_left):
		val -= 2.0
	return val


static func _sim_on_hit_value(c: CardInstance, opp: PlayerState, opp_chamber_up: bool) -> float:
	var v: float = 0.0
	for op_dict: Dictionary in c.def.ops:
		if String(op_dict.get("when", "")) != "on_hit":
			continue
		match String(op_dict.get("op", "")):
			"draw":
				v += float(int(op_dict.get("amount", 1))) * 2.4
			"bonus_damage":
				var max_hp_c: int = int(op_dict.get("max_enemy_hp", 0))
				if max_hp_c <= 0 or opp.hp <= max_hp_c:
					v += float(int(op_dict.get("amount", 0))) * 1.1
			"scrap_enemy_chamber":
				if opp_chamber_up:
					v += 2.4
			"flush_enemy_chamber":
				if opp_chamber_up:
					v += 1.6
			"queue_enemy_discard":
				v += 2.3
			"reforge_from_scrap":
				v += 2.0
			"gain_charge":
				v += float(int(op_dict.get("amount", 1))) * 1.1
			"tax_enemy_signature":
				v += 1.0
			"mill_enemy_deck":
				var ma: float = float(int(op_dict.get("amount", 1)))
				v += ma * (1.75 if opp.deck.size() <= 10 else 1.15)
			"strip_enemy_shield":
				if opp.shield > 0:
					v += float(opp.shield) * 1.1
			"shield":
				v += float(int(op_dict.get("amount", 1))) * 0.95
			"buff_next_attack":
				v += float(int(op_dict.get("amount", 1))) * 0.85
	return v


static func _score_attack_tax(opp: PlayerState) -> float:
	# Matchup-aware tax valuation: +1 Cost on enemy's first Attack bricks 0-cost Chain turns (Nyx/Kade),
	# but is much softer against heavy +3-battery bruisers (Orin/Sera/Vane) who float Charge anyway.
	var fast_chain_hero: bool = (
		opp.hero.primary_style == DuelTypes.Style.PULSE
		or opp.hero.primary_style == DuelTypes.Style.SHADOW
	)
	if fast_chain_hero:
		return 2.65
	if opp.hero.primary_style == DuelTypes.Style.FORGE or opp.hero.primary_style == DuelTypes.Style.BRAWL:
		return 1.45 if opp.hand.size() <= 2 else 1.05
	return 1.95


static func _score_end_turn_reserve(
	p: PlayerState,
	opp: PlayerState,
	remaining: Array[CardInstance],
	chamber_after: CardInstance,
	charge_left: int,
	self_shield_end: int = 0
) -> float:
	var score: float = 0.0
	# Penalize wasted floating Charge at end of turn (prefer +2 pitch for 2C over +3 pitch wasting 1!)
	score -= float(charge_left) * 0.85

	# 1. Credit setting up a 5-card turn by Chambering 1 strong card into an empty Chamber
	var chambered_uid: int = -1
	var kept_after_chamber: Array[CardInstance] = []
	var virtual_chamber: CardInstance = chamber_after
	if chamber_after == null and not remaining.is_empty():
		var best_rv: float = 0.0
		var best_rc: CardInstance = null
		for rc: CardInstance in remaining:
			var rv: float = _chamber_reserve_value(rc)
			if rv > best_rv:
				best_rv = rv
				chambered_uid = rc.uid
				best_rc = rc
		score += best_rv
		virtual_chamber = best_rc

	# 2. Intentional Hold ("IP") discipline + Cycle-2 Overclock Lookahead + Low-HP Crackback Survival:
	# Credit holding genuinely above-average cards AND coherent Battery + Payoff pairs for next turn!
	var low_hp: bool = (p.hp <= 9)
	var danger_hp: bool = (p.hp <= 6 and opp.hand.size() >= 3)
	var upcoming_oc_bomb: bool = false
	var look_n: int = mini(4, p.deck.size())
	for di: int in range(look_n):
		var dc: CardInstance = p.deck[di]
		if dc.overclock_stacks > 0 and dc.get_base_cost() >= 2 and p.known_bottom_uids.has(dc.uid):
			upcoming_oc_bomb = true
			break
	var held_guard_total: int = self_shield_end + (virtual_chamber.get_effective_guard(true) if virtual_chamber != null else 0)
	for rc: CardInstance in remaining:
		if rc.uid == chambered_uid:
			continue
		kept_after_chamber.append(rc)
		held_guard_total += rc.get_effective_guard(false)
		if rc.def.is_ephemeral:
			score += 1.95
		else:
			var hold_edge: float = 0.0
			if rc.overclock_stacks > 0:
				hold_edge += 0.85 * float(rc.overclock_stacks)
			if rc.def.charge >= 3:
				hold_edge += 0.65 + (0.55 if upcoming_oc_bomb else 0.0)
			elif upcoming_oc_bomb and rc.def.charge >= 2:
				hold_edge += 0.35
			if danger_hp and rc.def.guard >= 3:
				hold_edge += 1.15
			elif low_hp and rc.def.guard >= 3:
				hold_edge += 0.55
			score += hold_edge

	# Low-HP Crackback Survival: don't tap out with zero defense against a full enemy hand at <= 6 HP!
	if danger_hp:
		if virtual_chamber != null and virtual_chamber.def.has_chamber_counter():
			score += 0.85
		if held_guard_total <= 1:
			score -= 1.35

	if not kept_after_chamber.is_empty():
		score += _score_crackback_cohesion(kept_after_chamber, virtual_chamber, p) * 0.65
	return score


static func _chamber_reserve_value(c: CardInstance) -> float:
	if c.def.is_ephemeral:
		return 0.0
	var v: float = 1.15 # Base value of a 5-card turn (4 hand + 1 Chamber!)
	if c.def.has_chamber_counter():
		v += 2.75
	if c.def.chambered_bonus_power > 0 or c.def.chambered_draw > 0 or c.def.chambered_cost_reduction > 0 or c.def.chambered_shield > 0:
		v += 2.45
	if c.overclock_stacks > 0:
		v += 0.95
	return v


static func _sim_has_sync(pool_pips: Array[DuelTypes.Style], channeled_styles: Array[DuelTypes.Style], req: DuelTypes.Style, base_cost: int) -> bool:
	if req == DuelTypes.Style.COMMON:
		return true
	if base_cost <= 0:
		return channeled_styles.has(req) or channeled_styles.has(DuelTypes.Style.WILD)
	return pool_pips.has(req) or pool_pips.has(DuelTypes.Style.WILD)


static func _sim_spend_charge(pool_pips: Array[DuelTypes.Style], amount: int, preferred: DuelTypes.Style) -> void:
	if amount <= 0:
		return
	var rem: int = amount
	if preferred != DuelTypes.Style.COMMON:
		var idx: int = pool_pips.find(preferred)
		if idx < 0:
			idx = pool_pips.find(DuelTypes.Style.WILD)
		if idx >= 0:
			pool_pips.remove_at(idx)
			rem -= 1
	while rem > 0 and not pool_pips.is_empty():
		pool_pips.remove_at(0)
		rem -= 1


static func _sim_has_attack(remaining: Array[CardInstance], chamber_card: CardInstance, exclude_uid: int, sig_used_sim: bool) -> bool:
	if not sig_used_sim:
		return true
	if chamber_card != null and chamber_card.uid != exclude_uid and chamber_card.def.card_type == DuelTypes.CardType.ATTACK:
		return true
	for hc: CardInstance in remaining:
		if hc.uid != exclude_uid and hc.def.card_type == DuelTypes.CardType.ATTACK:
			return true
	return false


static func _sim_has_other_heavy_attack(remaining: Array[CardInstance], chamber_card: CardInstance, exclude_uid: int) -> bool:
	if chamber_card != null and chamber_card.uid != exclude_uid and chamber_card.def.card_type == DuelTypes.CardType.ATTACK and chamber_card.get_base_power() >= 5:
		return true
	for hc: CardInstance in remaining:
		if hc.uid != exclude_uid and hc.def.card_type == DuelTypes.CardType.ATTACK and hc.get_base_power() >= 5:
			return true
	return false


static func _sim_has_playable_attack(remaining: Array[CardInstance], chamber_card: CardInstance, charge_left: int) -> bool:
	if chamber_card != null and chamber_card.def.card_type == DuelTypes.CardType.ATTACK and chamber_card.get_base_cost() <= charge_left:
		return true
	for hc: CardInstance in remaining:
		if hc.def.card_type == DuelTypes.CardType.ATTACK and hc.get_base_cost() <= charge_left:
			return true
	return false


static func _sim_has_spellweave(remaining: Array[CardInstance], chamber_card: CardInstance) -> bool:
	if chamber_card != null and chamber_card.def.bonus_power_if_technique_played > 0:
		return true
	for hc: CardInstance in remaining:
		if hc.def.bonus_power_if_technique_played > 0:
			return true
	return false


static func _sim_has_costed_play(remaining: Array[CardInstance], chamber_card: CardInstance, exclude_uid: int, sig_used_sim: bool, sig_cost: int, charge_left: int) -> bool:
	if not sig_used_sim and sig_cost > charge_left:
		return true
	if chamber_card != null and chamber_card.uid != exclude_uid and chamber_card.get_base_cost() > charge_left:
		return true
	for hc: CardInstance in remaining:
		if hc.uid != exclude_uid and hc.get_base_cost() > charge_left:
			return true
	return false


# ---------------------------------------------------------------------------
# FLICKER PEEK, PITCH ORDER, & CHAMBER DECISIONS
# ---------------------------------------------------------------------------

static func _decide_flicker_peek(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	if p.deck.is_empty():
		return engine.resolve_flicker_peek(player_idx, false)
	var top: CardInstance = p.deck[0]
	var should_channel: bool = (
		(top.def.has_overclock() and top.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS)
		or (top.def.card_type == DuelTypes.CardType.TECHNIQUE and top.def.charge >= 2 and p.hp > 8)
	)
	return engine.resolve_flicker_peek(player_idx, should_channel)


static func _decide_channel_order(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	# Pair a +2/+3 battery right next to an Overclock/costed payoff so Cycle-2 hands are playable!
	var batteries: Array[CardInstance] = []
	var payoffs: Array[CardInstance] = []
	for c: CardInstance in p.channel_zone:
		if c.def.charge >= 2 and c.get_base_cost() <= 1 and not c.def.has_overclock():
			batteries.append(c)
		else:
			payoffs.append(c)
	payoffs.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
		var a_val: int = a.get_base_power() + (3 if a.def.has_overclock() else 0)
		var b_val: int = b.get_base_power() + (3 if b.def.has_overclock() else 0)
		return a_val > b_val
	)
	batteries.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
		return a.def.charge > b.def.charge
	)
	var ordered: Array[int] = []
	var bi: int = 0
	var pi: int = 0
	while pi < payoffs.size() or bi < batteries.size():
		if pi < payoffs.size():
			ordered.append(payoffs[pi].uid)
			pi += 1
		if bi < batteries.size():
			ordered.append(batteries[bi].uid)
			bi += 1
	return engine.submit_channel_order(player_idx, ordered)


static func _decide_chamber(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	if p.hand.is_empty():
		return engine.submit_chamber_step(player_idx, false, -1)

	var best_card: CardInstance = null
	var best_val: float = -10.0
	for c: CardInstance in p.hand:
		if c.def.is_ephemeral:
			continue
		var v: float = _chamber_reserve_value(c)
		if c.def.card_type == DuelTypes.CardType.ATTACK:
			v += float(c.get_base_power()) * 0.25
		if c.def.charge >= 2 and not c.def.has_chamber_counter() and c.overclock_stacks == 0:
			v -= 0.7 * float(c.def.charge - 1)
		if v > best_val:
			best_val = v
			best_card = c

	if p.chamber == null:
		return engine.submit_chamber_step(player_idx, false, best_card.uid if best_card != null else -1)

	var cur_synergy: bool = p.chamber.def.has_chamber_counter() or p.chamber.def.chambered_bonus_power > 0 or p.chamber.def.chambered_draw > 0 or p.chamber.def.chambered_shield > 0
	if not cur_synergy and best_card != null and best_val >= 3.2:
		return engine.submit_chamber_step(player_idx, true, best_card.uid)

	return engine.submit_chamber_step(player_idx, false, -1)
