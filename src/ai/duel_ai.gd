class_name DuelAI
extends RefCounted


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
# GUARD STEP: Exact subset utility evaluation (at most 2^5 = 32 subsets)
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

	var best_score: float = -999999.0
	var best_uids: Array[int] = []
	var best_use_chamber: bool = false

	# FaB/Overclock tempo curve: 1 card deals ~3.5-4.5 dmg on offense vs 3 Guard on defense.
	# At high HP (15-20), take clean hits to preserve hand size; block On-Hits and low-HP lethal threats!
	var hp_ratio: float = clampf(float(def_p.hp) / float(def_p.max_hp), 0.0, 1.0)
	var hp_point_value: float = 0.55 + pow(1.0 - hp_ratio, 1.6) * 1.95

	for use_ch: bool in chamber_options:
		for mask: int in range(hand_subsets):
			var uids: Array[int] = []
			var guard_sum: int = 0
			var card_cost_penalty: float = 0.0

			for i: int in range(n_hand):
				if (mask & (1 << i)) != 0:
					var c: CardInstance = def_p.hand[i]
					uids.append(c.uid)
					guard_sum += c.get_effective_guard(false)
					card_cost_penalty += 0.25 if (engine.turn_number == 1 and engine.turn_1_both_refill) else _hand_card_keep_value(c)

			var counter_bonus: float = 0.0
			if use_ch and def_p.chamber != null:
				var ch_c: CardInstance = def_p.chamber
				guard_sum += ch_c.get_effective_guard(true)
				card_cost_penalty += _chamber_card_keep_value(ch_c)
				if ch_c.def.chamber_counter_damage > 0:
					var eff_cc: int = ch_c.def.chamber_counter_damage
					if atk_p.shield > 0:
						eff_cc = maxi(0, eff_cc - atk_p.shield)
					if eff_cc >= atk_p.hp:
						counter_bonus += 5000.0 # Immediate lethal counter!
					else:
						counter_bonus += float(ch_c.def.chamber_counter_damage) * 1.6
				if ch_c.def.chamber_counter_draw > 0:
					counter_bonus += float(ch_c.def.chamber_counter_draw) * 2.8

			var unblocked: int = maxi(0, atk_power - guard_sum)
			var eff_shield: int = 0 if ignore_shield else def_p.shield
			var hp_loss: int = maxi(0, unblocked - eff_shield)
			var overblock: int = maxi(0, (guard_sum + eff_shield) - atk_power)

			var score: float = 0.0
			if hp_loss >= def_p.hp:
				score -= 2000.0 + float(hp_loss) * 20.0
			score -= float(hp_loss) * hp_point_value
			if hp_loss > 0:
				score -= on_hit_threat
			score -= card_cost_penalty
			score -= float(overblock) * 0.25
			score += counter_bonus

			if score > best_score:
				best_score = score
				best_uids = uids
				best_use_chamber = use_ch

	return engine.submit_guard(defender_idx, best_uids, best_use_chamber)


static func _evaluate_on_hit_threat(engine: DuelEngine, defender_idx: int, atk_card: CardInstance) -> float:
	var def_p: PlayerState = engine.players[defender_idx]
	if atk_card == null:
		if StringName(engine.combat_ctx.get("signature_id", &"")) == &"flicker_cut":
			return 2.0
		return 0.0

	var threat: float = 0.0
	for op_dict: Dictionary in atk_card.def.ops:
		if String(op_dict.get("when", "")) != "on_hit":
			continue
		var op_name: String = String(op_dict.get("op", ""))
		match op_name:
			"bonus_damage":
				threat += float(int(op_dict.get("amount", 0))) * 1.4
			"scrap_enemy_chamber":
				if def_p.chamber != null:
					threat += 4.5
			"flush_enemy_chamber":
				if def_p.chamber != null:
					threat += 3.2
			"queue_enemy_discard":
				threat += 3.8
			"tax_enemy_signature":
				threat += 1.8
			"shield":
				threat += float(int(op_dict.get("amount", 1))) * 1.1
	return threat


static func _hand_card_keep_value(c: CardInstance) -> float:
	if c.def.is_ephemeral:
		return 1.45 + float(c.def.charge) * 0.20
	var val: float = 2.75
	if c.overclock_stacks > 0:
		val += float(c.overclock_stacks) * 1.1
	if c.def.card_type == DuelTypes.CardType.ATTACK and c.get_base_power() >= 6:
		val += 0.65
	return val


static func _chamber_card_keep_value(c: CardInstance) -> float:
	if c.def.has_chamber_counter():
		return 2.1 # Meant to guard from Chamber!
	var val: float = 3.2
	if c.def.chambered_bonus_power > 0 or c.def.chambered_draw > 0:
		val += 1.0
	return val


# ---------------------------------------------------------------------------
# MAIN PHASE: Score candidate plays + pitch plans
# ---------------------------------------------------------------------------

static func _decide_main_action(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	var opp: PlayerState = engine.players[1 - player_idx]

	var best_plan: Dictionary = {}
	var best_score: float = 0.35 # Threshold below which keeping cards for Chamber/Guard is better

	# Evaluate playing each card in Hand or Chamber
	var candidates: Array[CardInstance] = []
	candidates.append_array(p.hand)
	if p.chamber != null:
		candidates.append(p.chamber)

	for card: CardInstance in candidates:
		var from_chamber: bool = (p.chamber == card)
		var plan: Dictionary = _build_play_plan(engine, player_idx, card, from_chamber, opp)
		if bool(plan.get("valid", false)):
			var sc: float = float(plan["score"])
			if sc > best_score:
				best_score = sc
				best_plan = plan

	# Evaluate Signature ability
	if not p.signature_used_this_turn:
		var sig_plan: Dictionary = _build_signature_plan(engine, player_idx)
		if bool(sig_plan.get("valid", false)):
			var sig_sc: float = float(sig_plan["score"])
			if sig_sc > best_score:
				best_score = sig_sc
				best_plan = sig_plan

	if best_plan.is_empty():
		return engine.begin_end_phase(player_idx)

	# Execute first step of the winning plan (channel 1 needed card, or play directly)
	var pitch_uids: Array[int] = best_plan.get("pitch_uids", [])
	if not pitch_uids.is_empty():
		return engine.channel_card(player_idx, pitch_uids[0])

	if String(best_plan.get("kind", "")) == "signature":
		return engine.activate_signature(player_idx)

	return engine.play_card(player_idx, int(best_plan["card_uid"]))


static func _build_play_plan(
	engine: DuelEngine,
	player_idx: int,
	card: CardInstance,
	from_chamber: bool,
	opp: PlayerState
) -> Dictionary:
	var p: PlayerState = engine.players[player_idx]

	# Available hand cards to pitch (excluding `card` itself)
	var pitchable: Array[CardInstance] = []
	for hc: CardInstance in p.hand:
		if hc.uid != card.uid:
			pitchable.append(hc)

	var sync_style: DuelTypes.Style = card.def.sync_style
	var already_synced: bool = p.has_sync_available(sync_style, card.get_base_cost())
	var has_matching_pitch_in_hand: bool = false
	for pc: CardInstance in pitchable:
		if pc.def.style == sync_style or pc.def.style == DuelTypes.Style.WILD:
			has_matching_pitch_in_hand = true
			break

	var will_sync: bool = already_synced or (sync_style != DuelTypes.Style.COMMON and has_matching_pitch_in_hand)
	var needed_cost: int = card.get_effective_cost(will_sync, from_chamber)
	var deficit: int = maxi(0, needed_cost - p.total_charge())

	# Also if a 0-cost card has Sync bonus and isn't synced yet, only trigger Sync naturally if we pitch for something else; don't waste a pitch for 0 cost
	if needed_cost == 0 and not already_synced:
		will_sync = false

	var pitch_uids: Array[int] = _choose_pitch_cards(pitchable, deficit, sync_style if not already_synced else DuelTypes.Style.COMMON)
	if deficit > 0 and _sum_charge_for_uids(p, pitch_uids) < deficit:
		return {"valid": false}

	# Re-verify sync with actual chosen pitches
	if not already_synced and sync_style != DuelTypes.Style.COMMON:
		will_sync = false
		for uid: int in pitch_uids:
			var pc: CardInstance = p.find_in_hand(uid)
			if pc != null and (pc.def.style == sync_style or pc.def.style == DuelTypes.Style.WILD):
				will_sync = true
				break
		var recalc_cost: int = card.get_effective_cost(will_sync, from_chamber)
		var recalc_deficit: int = maxi(0, recalc_cost - p.total_charge())
		if _sum_charge_for_uids(p, pitch_uids) < recalc_deficit:
			var extra_uids: Array[int] = _choose_pitch_cards(pitchable, recalc_deficit, DuelTypes.Style.COMMON)
			if _sum_charge_for_uids(p, extra_uids) < recalc_deficit:
				return {"valid": false}
			pitch_uids = extra_uids

	# Score play impact vs cards spent
	var raw_value: float = 0.0
	if card.def.card_type == DuelTypes.CardType.ATTACK:
		var pwr: int = card.get_base_power() + p.next_attack_bonus_power
		if will_sync and card.def.sync_bonus_power > 0:
			pwr += card.def.sync_bonus_power
		if card.def.bonus_power_if_technique_played > 0 and p.techniques_played_this_turn >= 1:
			pwr += card.def.bonus_power_if_technique_played
		if card.def.bonus_power_if_damaged_last_turn > 0 and p.took_hp_damage_since_last_turn:
			pwr += card.def.bonus_power_if_damaged_last_turn
		if from_chamber and card.def.chambered_bonus_power > 0:
			if card.def.chambered_low_hp_threshold <= 0 or opp.hp <= card.def.chambered_low_hp_threshold:
				pwr += card.def.chambered_bonus_power
		raw_value += float(pwr) * 1.15
		if pwr >= opp.hp + opp.shield and opp.hand.is_empty() and opp.chamber == null:
			raw_value += 100.0
		if from_chamber and card.def.chambered_draw > 0:
			raw_value += float(card.def.chambered_draw) * 2.6
		if from_chamber and card.def.chambered_shield > 0:
			raw_value += float(card.def.chambered_shield) * 1.35
		for op_dict: Dictionary in card.def.ops:
			if String(op_dict.get("when", "")) == "on_hit":
				raw_value += 1.6
	else:
		# Sequence buffs & draws BEFORE attacks (and trigger Lyra's Spell-Weave!)
		if p.techniques_played_this_turn == 0:
			for hc: CardInstance in p.hand:
				if hc.def.bonus_power_if_technique_played > 0:
					raw_value += 1.8
					break
		if card.overclock_stacks > 0 and card.def.overclock_draw_on_play > 0:
			raw_value += float(card.def.overclock_draw_on_play) * 2.8
		if card.overclock_stacks > 0 and card.def.overclock_shield_on_play > 0:
			raw_value += float(card.def.overclock_shield_on_play) * 1.35
		for op_dict: Dictionary in card.def.ops:
			var op_name: String = String(op_dict.get("op", ""))
			match op_name:
				"draw":
					raw_value += float(int(op_dict.get("amount", 0))) * 3.1
				"buff_next_attack":
					var has_followup_atk: bool = _has_other_attack_available(p, card, pitch_uids)
					if has_followup_atk:
						var amt: int = int(op_dict.get("amount", 0)) + card.overclock_stacks * card.def.overclock_buff_per_stack
						raw_value += float(amt) * 1.45 + 1.2
					else:
						raw_value -= 2.0
				"gain_charge":
					var has_followup: bool = _has_costed_followup(p, card, pitch_uids)
					if has_followup or card.overclock_stacks > 0:
						raw_value += 3.4 + float(card.overclock_stacks) * 2.2
					else:
						raw_value -= 1.5
				"shield":
					# Iron Stance / Mirage Riposte / Smoke Screen / Shadow Feint save to Chamber if empty,
					# otherwise playing a leftover 0-cost Shield card before End-Phase refill cycles for free!
					var sh: int = int(op_dict.get("amount", 0))
					raw_value += float(sh) * 1.30
					if card.def.has_chamber_counter() and p.chamber == null and not from_chamber:
						raw_value -= 1.85 # Save Chamber Counter traps to set face-down at End of Turn!
				"heal":
					var h_amt: int = int(op_dict.get("amount", 0)) + card.overclock_stacks * card.def.overclock_buff_per_stack
					var missing: int = p.max_hp - p.hp
					raw_value += float(mini(missing, h_amt)) * 1.65 - (2.5 if missing == 0 else 0.0)
				"strip_enemy_shield":
					var can_followup_atk: bool = _has_other_attack_available(p, card, pitch_uids)
					if opp.shield > 0 and can_followup_atk:
						raw_value += float(opp.shield) * 1.65

	# Subtract cost of pitching cards (reduced if pitched cards gain Overclock!)
	var pitch_cost_penalty: float = 0.0
	for uid: int in pitch_uids:
		var pc: CardInstance = p.find_in_hand(uid)
		if pc != null:
			var pen: float = 2.0
			if pc.def.has_overclock() and pc.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS:
				pen -= 0.85 # Pitching Overclock cards invests in Cycle 2!
			pitch_cost_penalty += pen

	var self_card_cost: float = 1.6 if from_chamber else 2.1
	var net_score: float = raw_value - pitch_cost_penalty - self_card_cost
	return {
		"valid": true,
		"kind": "card",
		"card_uid": card.uid,
		"pitch_uids": pitch_uids,
		"score": net_score,
	}


static func _build_signature_plan(engine: DuelEngine, player_idx: int) -> Dictionary:
	var p: PlayerState = engine.players[player_idx]
	var sig_cost: int = p.get_signature_cost()
	var deficit: int = maxi(0, sig_cost - p.total_charge())
	var pitch_uids: Array[int] = _choose_pitch_cards(p.hand, deficit, DuelTypes.Style.COMMON)
	if deficit > 0 and _sum_charge_for_uids(p, pitch_uids) < deficit:
		return {"valid": false}

	var pwr: int = p.hero.signature_power + p.next_attack_bonus_power
	match p.hero.signature_id:
		&"piston_jab":
			if p.attacks_played_this_turn >= 1:
				pwr += 1
		&"arcane_volley":
			var ch_count: int = p.cards_channeled_this_turn + pitch_uids.size()
			pwr = mini(3, p.hero.signature_power + ch_count) + p.next_attack_bonus_power
		&"grudge_hook":
			if p.took_hp_damage_since_last_turn:
				pwr += 1
	var raw_val: float = float(pwr) * 1.25
	if p.hero.signature_id == &"flicker_cut":
		var opp_p: PlayerState = engine.players[1 - player_idx]
		raw_val += 1.6 + (0.65 if opp_p.shield > 0 else 0.0)
	elif p.hero.signature_id == &"grudge_hook" and p.took_hp_damage_since_last_turn:
		raw_val += 1.0
	elif p.hero.signature_id == &"arcane_volley" and p.cards_channeled_this_turn == 0 and p.hand.size() >= 2:
		raw_val -= 1.0 # Prefer firing Arcane Volley AFTER channeling cards for other plays!
	# Prefer playing real attacks before Piston Jab so Piston Jab gets +1 Power!
	if p.hero.signature_id == &"piston_jab" and p.attacks_played_this_turn == 0 and p.hand.size() >= 2:
		raw_val -= 0.9

	var pitch_pen: float = 0.0
	for uid: int in pitch_uids:
		var pc: CardInstance = p.find_in_hand(uid)
		if pc != null:
			pitch_pen += 1.35 if (pc.def.has_overclock() and pc.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS) else 1.95

	return {
		"valid": true,
		"kind": "signature",
		"pitch_uids": pitch_uids,
		"score": raw_val - pitch_pen,
	}


static func _choose_pitch_cards(
	candidates: Array[CardInstance],
	deficit: int,
	desired_sync: DuelTypes.Style
) -> Array[int]:
	if deficit <= 0:
		return []

	# Score each candidate for pitching desirability
	var scored: Array[Dictionary] = []
	for c: CardInstance in candidates:
		var pitch_desire: float = float(c.def.charge) * 2.2
		if c.def.is_ephemeral:
			pitch_desire += 4.5 # Spend ephemeral Surge Cell before real cards!
		if desired_sync != DuelTypes.Style.COMMON and (c.def.style == desired_sync or c.def.style == DuelTypes.Style.WILD):
			pitch_desire += 3.0
		if c.def.has_overclock() and c.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS:
			pitch_desire += 1.8
		if c.overclock_stacks > 0:
			pitch_desire -= float(c.overclock_stacks) * 2.5 # Don't re-pitch already Overclocked bombs!
		if c.def.card_type == DuelTypes.CardType.ATTACK and c.get_base_power() >= 6:
			pitch_desire -= 1.2
		scored.append({"card": c, "score": pitch_desire})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var chosen: Array[int] = []
	var gained: int = 0
	for entry: Dictionary in scored:
		if gained >= deficit:
			break
		var c: CardInstance = entry["card"] as CardInstance
		chosen.append(c.uid)
		gained += c.def.charge
	return chosen


static func _sum_charge_for_uids(p: PlayerState, uids: Array[int]) -> int:
	var s: int = 0
	for uid: int in uids:
		var c: CardInstance = p.find_in_hand(uid)
		if c != null:
			s += c.def.charge
	return s


static func _has_other_attack_available(p: PlayerState, buff_card: CardInstance, reserved_uids: Array[int]) -> bool:
	if not p.signature_used_this_turn:
		return true
	if p.chamber != null and p.chamber != buff_card and p.chamber.def.card_type == DuelTypes.CardType.ATTACK:
		return true
	for hc: CardInstance in p.hand:
		if hc.uid != buff_card.uid and not reserved_uids.has(hc.uid) and hc.def.card_type == DuelTypes.CardType.ATTACK:
			return true
	return false


static func _has_costed_followup(p: PlayerState, src_card: CardInstance, reserved_uids: Array[int]) -> bool:
	if not p.signature_used_this_turn:
		return true
	for hc: CardInstance in p.hand:
		if hc.uid != src_card.uid and not reserved_uids.has(hc.uid) and hc.get_base_cost() > 0:
			return true
	return p.chamber != null and p.chamber != src_card and p.chamber.get_base_cost() > 0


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
		or (top.def.card_type == DuelTypes.CardType.TECHNIQUE and top.def.charge == 2 and p.hp > 8)
	)
	return engine.resolve_flicker_peek(player_idx, should_channel)


static func _decide_channel_order(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	var copy_arr: Array[CardInstance] = p.channel_zone.duplicate()
	copy_arr.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
		var a_val: int = a.get_base_power() + (3 if a.def.has_overclock() else 0)
		var b_val: int = b.get_base_power() + (3 if b.def.has_overclock() else 0)
		return a_val > b_val
	)
	var ordered: Array[int] = []
	for c: CardInstance in copy_arr:
		ordered.append(c.uid)
	return engine.submit_channel_order(player_idx, ordered)


static func _decide_chamber(engine: DuelEngine, player_idx: int) -> bool:
	var p: PlayerState = engine.players[player_idx]
	if p.hand.is_empty():
		return engine.submit_chamber_step(player_idx, false, -1)

	# Pick best card in hand to Chamber
	var best_card: CardInstance = null
	var best_val: float = -10.0
	for c: CardInstance in p.hand:
		if c.def.is_ephemeral:
			continue
		var v: float = 1.0
		if c.def.has_chamber_counter():
			v += 3.5
		if c.def.chambered_bonus_power > 0 or c.def.chambered_draw > 0 or c.def.chambered_cost_reduction > 0:
			v += 3.2
		if c.def.card_type == DuelTypes.CardType.ATTACK:
			v += float(c.get_base_power()) * 0.35
		if c.def.charge == 2 and not c.def.has_chamber_counter() and c.overclock_stacks == 0:
			v -= 0.8
		if v > best_val:
			best_val = v
			best_card = c

	if p.chamber == null:
		return engine.submit_chamber_step(player_idx, false, best_card.uid if best_card != null else -1)

	# Already occupied: only flush if hand has a strong Chamber-synergy card and current Chamber doesn't
	var cur_synergy: bool = p.chamber.def.has_chamber_counter() or p.chamber.def.chambered_bonus_power > 0 or p.chamber.def.chambered_draw > 0
	if not cur_synergy and best_card != null and best_val >= 3.8:
		return engine.submit_chamber_step(player_idx, true, best_card.uid)

	return engine.submit_chamber_step(player_idx, false, -1)
