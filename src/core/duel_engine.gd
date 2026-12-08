class_name DuelEngine
extends RefCounted

signal state_changed
signal log_added(entry: String)
signal match_ended(winner_idx: int, reason: String)

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var initial_seed: int = 0
var players: Array[PlayerState] = []
var all_cards: Array[CardInstance] = []

var turn_number: int = 1
var active_player: int = 0
var phase: DuelTypes.TurnPhase = DuelTypes.TurnPhase.MAIN
var winner: int = -1
var win_reason: String = ""
var consecutive_empty_turns: int = 0
var turn_had_meaningful_action: bool = false
var use_going_second_coin: bool = true
var turn_1_both_refill: bool = false

# Active combat context during COMBAT_GUARD / FLICKER_PEEK
var combat_ctx: Dictionary = {}
var event_log: Array[String] = []
var last_event: Dictionary = {}
var _event_seq: int = 0


static func shuffle_cards(cards: Array[CardInstance], p_rng: RandomNumberGenerator) -> void:
	for i: int in range(cards.size() - 1, 0, -1):
		var j: int = p_rng.randi_range(0, i)
		var tmp: CardInstance = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


func start_match(
	hero_0_id: StringName,
	hero_1_id: StringName,
	seed_value: int = 1337,
	starting_player: int = 0,
	p0_deck_ids: Array[StringName] = [],
	p1_deck_ids: Array[StringName] = []
) -> void:
	CardCatalog.ensure_initialized()
	initial_seed = seed_value
	rng.seed = seed_value

	players.clear()
	all_cards.clear()
	event_log.clear()
	combat_ctx.clear()
	last_event.clear()
	_event_seq = 0
	winner = -1
	win_reason = ""
	turn_number = 1
	active_player = starting_player
	phase = DuelTypes.TurnPhase.MAIN
	consecutive_empty_turns = 0
	turn_had_meaningful_action = false

	var h0: HeroDef = CardCatalog.get_hero_def(hero_0_id)
	var h1: HeroDef = CardCatalog.get_hero_def(hero_1_id)
	var d0: Array[CardInstance] = (
		CardCatalog.build_deck_from_ids(p0_deck_ids, 0, 1)
		if not p0_deck_ids.is_empty()
		else CardCatalog.build_starter_deck(hero_0_id, 0, 1)
	)
	var d1: Array[CardInstance] = (
		CardCatalog.build_deck_from_ids(p1_deck_ids, 1, 1 + d0.size())
		if not p1_deck_ids.is_empty()
		else CardCatalog.build_starter_deck(hero_1_id, 1, 1 + d0.size())
	)

	shuffle_cards(d0, rng)
	shuffle_cards(d1, rng)

	var p0 := PlayerState.new(0, h0, d0)
	var p1 := PlayerState.new(1, h1, d1)
	players = [p0, p1]
	all_cards.append_array(d0)
	all_cards.append_array(d1)

	var second_idx: int = 1 - starting_player
	_draw_up_to_hand_size(starting_player)
	_draw_up_to_hand_size(second_idx)
	if use_going_second_coin:
		var coin_def: CardDef = CardCatalog.get_card_def(&"surge_cell")
		if coin_def != null:
			var coin_inst := CardInstance.new(1 + all_cards.size(), coin_def, second_idx)
			coin_inst.zone = DuelTypes.Zone.HAND
			players[second_idx].hand.append(coin_inst)
			all_cards.append(coin_inst)

	_log("Match started: %s vs %s (Seed %d)." % [h0.display_name, h1.display_name, seed_value])
	_log("Turn 1 — %s's turn.%s" % [
		players[starting_player].hero.display_name,
		(" %s receives Surge Cell." % players[second_idx].hero.display_name) if use_going_second_coin else ""
	])
	state_changed.emit()


func start_tutorial_match() -> void:
	CardCatalog.ensure_initialized()
	initial_seed = 4242
	rng.seed = initial_seed

	players.clear()
	all_cards.clear()
	event_log.clear()
	combat_ctx.clear()
	last_event.clear()
	_event_seq = 0
	winner = -1
	win_reason = ""
	turn_number = 1
	active_player = 0
	phase = DuelTypes.TurnPhase.MAIN
	consecutive_empty_turns = 0
	turn_had_meaningful_action = false

	var h0: HeroDef = CardCatalog.get_hero_def(&"sera")
	var h1: HeroDef = CardCatalog.get_hero_def(&"kade")
	var p0_scripted_ids: Array[StringName] = [
		# Turn 1 hand (4 cards): Channel Volt Uppercut -> Play Arc Capacitor -> Attack Core Slam -> Chamber Haymaker
		&"volt_uppercut", &"arc_capacitor", &"core_slam", &"haymaker",
		# Turn 2 draws (4 cards): Guard with Iron Stance -> Channel Reactor Vent -> Signature / Combo finish
		&"iron_stance", &"reactor_vent", &"knuckle_check", &"guard_breaker",
		# Remaining deck
		&"knuckle_check", &"scrap_toss", &"concussive_hook", &"haymaker",
		&"volt_uppercut", &"arc_capacitor", &"iron_stance", &"reactor_vent",
		&"guard_breaker", &"core_slam", &"overdrive_meteor", &"stitched_medkit",
	]
	var p1_scripted_ids: Array[StringName] = [
		# Kade Turn 1 hand (used to guard Core Slam on Turn 1) + Turn 2 draws (Smoke Screen + Quickdraw Lunge = single 5-Pwr attack!)
		&"smoke_screen", &"quickdraw_lunge", &"execution_wire", &"throat_seeker",
		&"smoke_screen", &"quickdraw_lunge", &"mirage_riposte", &"chem_injector",
		&"monowire_slash", &"nerve_strike", &"shadow_step", &"venomed_twin_cut",
		&"toxin_surge", &"neural_tap", &"monowire_slash", &"smoke_screen",
		&"nerve_strike", &"shadow_step", &"mirage_riposte", &"venomed_twin_cut",
	]

	var d0: Array[CardInstance] = CardCatalog.build_deck_from_ids(p0_scripted_ids, 0, 1)
	var d1: Array[CardInstance] = CardCatalog.build_deck_from_ids(p1_scripted_ids, 1, 1 + d0.size())

	var p0 := PlayerState.new(0, h0, d0)
	var p1 := PlayerState.new(1, h1, d1)
	p0.hp = 14
	p0.max_hp = 14
	p1.hp = 12
	p1.max_hp = 12
	players = [p0, p1]
	all_cards.append_array(d0)
	all_cards.append_array(d1)

	_draw_up_to_hand_size(0)
	_draw_up_to_hand_size(1)

	_log("Tutorial Match started: Sera vs Kade.")
	_log("Turn 1 — Sera's turn.")
	state_changed.emit()


func grant_tutorial_surge_cell(player_idx: int) -> CardInstance:
	if player_idx < 0 or player_idx >= players.size():
		return null
	var coin_def: CardDef = CardCatalog.get_card_def(&"surge_cell")
	if coin_def == null:
		return null
	var coin_inst := CardInstance.new(1 + all_cards.size(), coin_def, player_idx)
	coin_inst.zone = DuelTypes.Zone.HAND
	players[player_idx].hand.append(coin_inst)
	all_cards.append(coin_inst)
	_log("Tutorial: %s receives a practice Surge Cell." % players[player_idx].hero.display_name)
	state_changed.emit()
	return coin_inst


func get_priority_player() -> int:
	if phase == DuelTypes.TurnPhase.COMBAT_GUARD:
		return 1 - active_player
	return active_player


# ---------------------------------------------------------------------------
# MAIN PHASE ACTIONS
# ---------------------------------------------------------------------------

func can_channel_card(player_idx: int, card_uid: int) -> bool:
	if phase != DuelTypes.TurnPhase.MAIN or active_player != player_idx or winner != -1:
		return false
	return players[player_idx].find_in_hand(card_uid) != null


func channel_card(player_idx: int, card_uid: int) -> bool:
	if not can_channel_card(player_idx, card_uid):
		return false
	var p: PlayerState = players[player_idx]
	var card: CardInstance = p.find_in_hand(card_uid)
	_move_card(card, p.hand, p.channel_zone, DuelTypes.Zone.CHANNEL)

	for _i: int in range(card.def.charge):
		p.charge_pips.append(card.def.style)
	p.channeled_styles_this_turn.append(card.def.style)
	p.cards_channeled_this_turn += 1
	p.undoable_channels.append({
		"card_uid": card.uid,
		"charge": card.def.charge,
		"style": card.def.style,
	})
	_log("%s channeled %s (+%d %s Charge)." % [
		p.hero.display_name,
		card.get_title_with_overclock(),
		card.def.charge,
		DuelTypes.style_name(card.def.style),
	])
	_event_seq += 1
	last_event = {
		"seq": _event_seq,
		"turn": turn_number,
		"kind": "channel",
		"actor_idx": player_idx,
		"card": card,
		"charge": card.def.charge,
		"style": card.def.style,
	}
	state_changed.emit()
	return true


func can_undo_channel(player_idx: int) -> bool:
	if phase != DuelTypes.TurnPhase.MAIN or active_player != player_idx or winner != -1:
		return false
	return not players[player_idx].undoable_channels.is_empty()


func undo_last_channel(player_idx: int) -> bool:
	if not can_undo_channel(player_idx):
		return false
	var p: PlayerState = players[player_idx]
	var rec: Dictionary = p.undoable_channels.pop_back()
	var uid: int = int(rec["card_uid"])
	var charge_added: int = int(rec["charge"])
	var style: DuelTypes.Style = rec["style"] as DuelTypes.Style
	var card: CardInstance = p.find_in_channel(uid)
	if card == null:
		return false

	_move_card(card, p.channel_zone, p.hand, DuelTypes.Zone.HAND)
	for _i: int in range(charge_added):
		var idx_pip: int = p.charge_pips.rfind(style)
		if idx_pip >= 0:
			p.charge_pips.remove_at(idx_pip)
	var idx_style: int = p.channeled_styles_this_turn.rfind(style)
	if idx_style >= 0:
		p.channeled_styles_this_turn.remove_at(idx_style)
	p.cards_channeled_this_turn = maxi(0, p.cards_channeled_this_turn - 1)

	_log("%s undid channel of %s." % [p.hero.display_name, card.get_title_with_overclock()])
	state_changed.emit()
	return true


func get_card_effective_cost(player_idx: int, card: CardInstance) -> int:
	var p: PlayerState = players[player_idx]
	var sync_ready: bool = p.has_sync_available(card.def.sync_style, card.get_base_cost())
	var from_chamber: bool = (p.chamber == card)
	var eff: int = card.get_effective_cost(sync_ready, from_chamber)
	if card.def.card_type == DuelTypes.CardType.ATTACK and p.attacks_played_this_turn == 0 and p.first_attack_tax_this_turn > 0:
		eff += p.first_attack_tax_this_turn
	return eff


func can_play_card(player_idx: int, card_uid: int) -> bool:
	if phase != DuelTypes.TurnPhase.MAIN or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]
	if p.actions_remaining <= 0:
		return false
	var card: CardInstance = p.find_in_hand(card_uid)
	if card == null and p.chamber != null and p.chamber.uid == card_uid:
		card = p.chamber
	if card == null:
		return false
	var eff_cost: int = get_card_effective_cost(player_idx, card)
	return p.total_charge() >= eff_cost


func play_card(player_idx: int, card_uid: int) -> bool:
	if not can_play_card(player_idx, card_uid):
		return false
	var p: PlayerState = players[player_idx]
	var opp: PlayerState = players[1 - player_idx]
	var from_chamber: bool = false
	var card: CardInstance = p.find_in_hand(card_uid)
	if card == null and p.chamber != null and p.chamber.uid == card_uid:
		card = p.chamber
		from_chamber = true

	var base_cost: int = card.get_base_cost()
	var sync_active: bool = p.has_sync_available(card.def.sync_style, base_cost)
	var eff_cost: int = get_card_effective_cost(player_idx, card)

	var spent_matching_sync: bool = _spend_charge(p, eff_cost, card.def.sync_style)
	if eff_cost > 0 and card.def.sync_style != DuelTypes.Style.COMMON:
		sync_active = spent_matching_sync
	p.actions_remaining = maxi(0, p.actions_remaining - 1)
	if card.def.grants_action or (sync_active and card.def.sync_grants_action):
		p.actions_remaining += 1
	p.undoable_channels.clear()
	turn_had_meaningful_action = true

	if from_chamber:
		p.chamber = null
		card.zone = DuelTypes.Zone.LIMBO
		p.limbo.append(card)
	else:
		_move_card(card, p.hand, p.limbo, DuelTypes.Zone.LIMBO)

	if card.def.card_type == DuelTypes.CardType.TECHNIQUE:
		p.techniques_played_this_turn += 1
		p.cards_played_this_turn += 1
		_log("%s played %s%s (Cost %d)." % [
			p.hero.display_name,
			card.get_title_with_overclock(),
			" [from Chamber]" if from_chamber else "",
			eff_cost,
		])
		_resolve_ops(card, player_idx, "on_play")
		if card.overclock_stacks > 0 and card.def.overclock_draw_on_play > 0:
			var oc_drawn: int = _draw_cards(player_idx, card.def.overclock_draw_on_play)
			_log("%s Overclock bonus: drew %d card(s)." % [card.def.display_name, oc_drawn])
		if card.overclock_stacks > 0 and card.def.overclock_shield_on_play > 0:
			var oc_sh: int = card.def.overclock_shield_on_play
			p.shield += oc_sh
			_log("%s Overclock bonus: gained Shield %d (Total Shield: %d)." % [
				card.def.display_name, oc_sh, p.shield
			])
		if card.overclock_stacks > 0 and card.def.overclock_next_attack_bonus > 0:
			var oc_atk: int = card.def.overclock_next_attack_bonus
			p.next_attack_bonus_power += oc_atk
			_log("%s Overclock bonus: Next Attack +%d Power!" % [
				card.def.display_name, oc_atk
			])
		_move_to_scrap_or_exile(p, p.limbo, card)
		_event_seq += 1
		last_event = {
			"seq": _event_seq,
			"turn": turn_number,
			"kind": "technique",
			"actor_idx": player_idx,
			"card": card,
			"from_chamber": from_chamber,
		}
		_check_victory()
		state_changed.emit()
		return true

	# Attack card -> compute upfront power & enter COMBAT_GUARD
	var atk_power: int = card.get_base_power()
	if sync_active and card.def.sync_bonus_power > 0:
		atk_power += card.def.sync_bonus_power
	if card.def.bonus_power_if_technique_played > 0 and p.techniques_played_this_turn >= 1:
		atk_power += card.def.bonus_power_if_technique_played
	if card.def.bonus_power_if_damaged_last_turn > 0 and p.took_hp_damage_since_last_turn:
		atk_power += card.def.bonus_power_if_damaged_last_turn
	if card.def.salvage_bonus_power > 0 and p.scrap.size() >= card.def.salvage_threshold:
		atk_power += card.def.salvage_bonus_power
	if card.def.momentum_bonus_power > 0 and p.cards_played_this_turn >= card.def.momentum_threshold:
		atk_power += card.def.momentum_bonus_power
	if card.def.bonus_power_if_enemy_wall > 0 and (opp.shield > 0 or opp.scrap.size() >= 5):
		atk_power += card.def.bonus_power_if_enemy_wall
	if from_chamber and card.def.chambered_bonus_power > 0:
		if card.def.chambered_low_hp_threshold <= 0 or opp.hp <= card.def.chambered_low_hp_threshold:
			atk_power += card.def.chambered_bonus_power
	if p.next_attack_bonus_power > 0:
		atk_power += p.next_attack_bonus_power
		p.next_attack_bonus_power = 0

	if from_chamber and card.def.chambered_draw > 0:
		_draw_cards(player_idx, card.def.chambered_draw)
	if from_chamber and card.def.chambered_shield > 0:
		p.shield += card.def.chambered_shield
		_log("%s Chambered bonus: gained Shield %d (Total Shield: %d)." % [
			card.def.display_name, card.def.chambered_shield, p.shield
		])

	p.attacks_played_this_turn += 1
	p.cards_played_this_turn += 1
	var ignore_shield: bool = sync_active and card.def.sync_unpreventable

	combat_ctx = {
		"attacker_idx": player_idx,
		"defender_idx": 1 - player_idx,
		"is_signature": false,
		"card": card,
		"attack_name": card.get_title_with_overclock(),
		"attack_power": atk_power,
		"sync_active": sync_active,
		"from_chamber": from_chamber,
		"ignore_shield": ignore_shield,
		"on_hit_summary": card.def.rules_text,
	}
	phase = DuelTypes.TurnPhase.COMBAT_GUARD
	_log("%s attacks with %s for %d Power%s%s!" % [
		p.hero.display_name,
		card.get_title_with_overclock(),
		atk_power,
		" [SYNC]" if sync_active and card.def.sync_style != DuelTypes.Style.COMMON else "",
		" [CHAMBERED]" if from_chamber else "",
	])
	state_changed.emit()
	return true


func can_activate_signature(player_idx: int) -> bool:
	if phase != DuelTypes.TurnPhase.MAIN or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]
	if p.actions_remaining <= 0 or p.signature_used_this_turn:
		return false
	return p.total_charge() >= p.get_signature_cost()


func activate_signature(player_idx: int) -> bool:
	if not can_activate_signature(player_idx):
		return false
	var p: PlayerState = players[player_idx]
	var sig_cost: int = p.get_signature_cost()
	_spend_charge(p, sig_cost, DuelTypes.Style.COMMON)
	p.actions_remaining = maxi(0, p.actions_remaining - 1)
	if p.hero.signature_grants_action:
		p.actions_remaining += 1
	p.signature_used_this_turn = true
	p.undoable_channels.clear()
	turn_had_meaningful_action = true

	var atk_power: int = p.hero.signature_power
	var opp_sig: PlayerState = players[1 - player_idx]
	match p.hero.signature_id:
		&"piston_jab":
			if p.attacks_played_this_turn >= 1:
				atk_power += 1
		&"arcane_volley":
			atk_power = mini(2, p.hero.signature_power + p.cards_channeled_this_turn)
		&"grudge_hook":
			if p.took_hp_damage_since_last_turn:
				atk_power += 1
		&"static_verdict":
			atk_power += p.signature_bonus_power
		&"anvil_breaker":
			if p.scrap.size() >= 7:
				atk_power += 1
		&"chrono_snap":
			if p.cards_played_this_turn >= 3:
				atk_power += 2
	if p.next_attack_bonus_power > 0:
		atk_power += p.next_attack_bonus_power
		p.next_attack_bonus_power = 0

	var sig_ignores_shield: bool = false
	p.attacks_played_this_turn += 1
	p.cards_played_this_turn += 1
	combat_ctx = {
		"attacker_idx": player_idx,
		"defender_idx": 1 - player_idx,
		"is_signature": true,
		"signature_id": p.hero.signature_id,
		"card": null,
		"attack_name": p.hero.signature_name,
		"attack_power": atk_power,
		"sync_active": false,
		"from_chamber": false,
		"ignore_shield": sig_ignores_shield,
		"on_hit_summary": p.hero.signature_text,
	}
	phase = DuelTypes.TurnPhase.COMBAT_GUARD
	_log("%s activates Signature: %s (%d Power%s)!" % [
		p.hero.display_name,
		p.hero.signature_name,
		atk_power,
		", Ignores Shield" if sig_ignores_shield else "",
	])
	state_changed.emit()
	return true


# ---------------------------------------------------------------------------
# COMBAT GUARD STEP (FLOW A) & FLICKER PEEK
# ---------------------------------------------------------------------------

func can_submit_guard(defender_idx: int, hand_uids: Array[int], use_chamber: bool) -> bool:
	if phase != DuelTypes.TurnPhase.COMBAT_GUARD or winner != -1:
		return false
	if int(combat_ctx.get("defender_idx", -1)) != defender_idx:
		return false
	var def_p: PlayerState = players[defender_idx]
	if use_chamber and def_p.chamber == null:
		return false
	var seen: Dictionary = {}
	for uid: int in hand_uids:
		if seen.has(uid):
			return false
		seen[uid] = true
		if def_p.find_in_hand(uid) == null:
			return false
	return true


func submit_guard(defender_idx: int, hand_uids: Array[int], use_chamber: bool) -> bool:
	if not can_submit_guard(defender_idx, hand_uids, use_chamber):
		return false

	var atk_idx: int = int(combat_ctx["attacker_idx"])
	var atk_p: PlayerState = players[atk_idx]
	var def_p: PlayerState = players[defender_idx]
	var atk_card: CardInstance = combat_ctx.get("card", null) as CardInstance
	var atk_name_saved: String = String(combat_ctx.get("attack_name", "Attack"))
	var atk_power: int = int(combat_ctx["attack_power"])
	var ignore_shield: bool = bool(combat_ctx["ignore_shield"])
	var pre_def_shield: int = def_p.shield

	var total_guard: int = 0
	var guard_names: Array[String] = []
	var committed_guard_cards: Array[CardInstance] = []
	var chamber_counter_card: CardInstance = null
	var counter_damage_dealt: int = 0

	for uid: int in hand_uids:
		var gc: CardInstance = def_p.find_in_hand(uid)
		_move_card(gc, def_p.hand, def_p.limbo, DuelTypes.Zone.LIMBO)
		committed_guard_cards.append(gc)
		total_guard += gc.get_effective_guard(false)
		guard_names.append("%s (%d)" % [gc.def.display_name, gc.get_effective_guard(false)])

	if use_chamber and def_p.chamber != null:
		chamber_counter_card = def_p.chamber
		def_p.chamber = null
		chamber_counter_card.zone = DuelTypes.Zone.LIMBO
		def_p.limbo.append(chamber_counter_card)
		var cg: int = chamber_counter_card.get_effective_guard(true)
		total_guard += cg
		guard_names.append("%s [Chamber %d]" % [chamber_counter_card.def.display_name, cg])

	if guard_names.is_empty():
		_log("%s takes the hit unguarded." % def_p.hero.display_name)
	else:
		_log("%s guards for %d (%s)." % [def_p.hero.display_name, total_guard, ", ".join(guard_names)])

	# Resolve Chamber Counter before combat damage (can lethally KO attacker first!)
	if chamber_counter_card != null and chamber_counter_card.def.has_chamber_counter():
		if chamber_counter_card.def.chamber_counter_damage > 0:
			var cc_dmg: int = chamber_counter_card.def.chamber_counter_damage
			counter_damage_dealt = _deal_damage_to_hero(atk_idx, cc_dmg, false)
			_log("Chamber Counter! %s reflects %d damage to %s." % [
				chamber_counter_card.def.display_name, counter_damage_dealt, atk_p.hero.display_name
			])
		if chamber_counter_card.def.chamber_counter_draw > 0:
			_draw_cards(defender_idx, chamber_counter_card.def.chamber_counter_draw)
			_log("Chamber Counter! %s draws %d card." % [
				def_p.hero.display_name, chamber_counter_card.def.chamber_counter_draw
			])
		if chamber_counter_card.def.chamber_counter_flush_chamber and atk_p.chamber != null:
			var fc_cc: CardInstance = atk_p.chamber
			atk_p.chamber = null
			fc_cc.zone = DuelTypes.Zone.DECK
			atk_p.deck.append(fc_cc)
			atk_p.known_bottom_uids.append(fc_cc.uid)
			_record_public_bottom_batch(atk_p, [fc_cc], false, "T%d Counter Flush" % turn_number)
			_log("Counter! %s flushed %s's Chamber!" % [
				chamber_counter_card.def.display_name, atk_p.hero.display_name
			])
		if chamber_counter_card.def.chamber_counter_next_atk_bonus > 0:
			var cc_buff: int = chamber_counter_card.def.chamber_counter_next_atk_bonus
			def_p.pending_next_attack_bonus_power += cc_buff
			_log("Counter! %s grants %s Next Attack +%d Power!" % [
				chamber_counter_card.def.display_name, def_p.hero.display_name, cc_buff
			])
		if chamber_counter_card.def.chamber_counter_tax_sig > 0:
			var cc_tax: int = chamber_counter_card.def.chamber_counter_tax_sig
			atk_p.pending_signature_tax += cc_tax
			_log("Counter! %s taxes %s's Signature (+%d Cost next turn)!" % [
				chamber_counter_card.def.display_name, atk_p.hero.display_name, cc_tax
			])
		if _check_victory():
			_event_seq += 1
			last_event = {
				"seq": _event_seq,
				"turn": turn_number,
				"kind": "combat_resolved",
				"attacker_idx": atk_idx,
				"defender_idx": defender_idx,
				"atk_card": atk_card,
				"attack_name": atk_name_saved,
				"attack_power": atk_power,
				"guard_cards": committed_guard_cards,
				"chamber_card": chamber_counter_card,
				"total_guard": total_guard,
				"shield_absorbed": 0,
				"hp_damage": 0,
				"counter_damage": counter_damage_dealt,
			}
			_cleanup_combat_limbo(atk_p, def_p)
			state_changed.emit()
			return true

	# Combat damage calculation
	var unblocked: int = maxi(0, atk_power - total_guard)
	var hp_damage_dealt: int = 0
	if unblocked > 0:
		hp_damage_dealt = _deal_damage_to_hero(defender_idx, unblocked, ignore_shield)
		_log("%s takes %d HP damage (%s HP: %d)." % [
			def_p.hero.display_name, hp_damage_dealt, def_p.hero.display_name, def_p.hp
		])
	else:
		_log("Attack fully blocked!")

	var shield_absorbed: int = maxi(0, pre_def_shield - def_p.shield)
	_event_seq += 1
	last_event = {
		"seq": _event_seq,
		"turn": turn_number,
		"kind": "combat_resolved",
		"attacker_idx": atk_idx,
		"defender_idx": defender_idx,
		"atk_card": atk_card,
		"attack_name": atk_name_saved,
		"attack_power": atk_power,
		"guard_cards": committed_guard_cards,
		"chamber_card": chamber_counter_card,
		"total_guard": total_guard,
		"shield_absorbed": shield_absorbed,
		"hp_damage": hp_damage_dealt,
		"counter_damage": counter_damage_dealt,
	}

	var needs_flicker_peek: bool = false
	if hp_damage_dealt > 0 and not _check_victory():
		if atk_card != null:
			if atk_card.def.on_hit_grants_action:
				atk_p.actions_remaining += 1
				_log("%s On-Hit: Chain (+1 Action)!" % atk_card.def.display_name)
			_resolve_ops(atk_card, atk_idx, "on_hit")
		elif StringName(combat_ctx.get("signature_id", &"")) == &"flicker_cut":
			atk_p.next_attack_bonus_power += 1
			_log("Flicker Cut On-Hit! Next Attack this turn gets +1 Power.")
			if atk_p.hero.signature_flicker_peek and not atk_p.deck.is_empty():
				needs_flicker_peek = true
		elif StringName(combat_ctx.get("signature_id", &"")) == &"static_verdict":
			if atk_p.signature_bonus_power < 2:
				atk_p.signature_bonus_power += 1
				_log("Static Verdict On-Hit! Permanently +1 Power (+%d total)." % atk_p.signature_bonus_power)

	_cleanup_combat_limbo(atk_p, def_p)
	if _check_victory():
		state_changed.emit()
		return true

	if needs_flicker_peek:
		phase = DuelTypes.TurnPhase.FLICKER_PEEK
		var top_c: CardInstance = atk_p.deck[0]
		_log("Flicker Cut On-Hit! %s peeks top card: %s." % [
			atk_p.hero.display_name, top_c.get_title_with_overclock()
		])
	else:
		combat_ctx.clear()
		phase = DuelTypes.TurnPhase.MAIN

	state_changed.emit()
	return true


func resolve_flicker_peek(player_idx: int, channel_to_bottom: bool) -> bool:
	if phase != DuelTypes.TurnPhase.FLICKER_PEEK or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]
	if not p.deck.is_empty() and channel_to_bottom:
		var top_card: CardInstance = p.deck.pop_front()
		_remove_uid_from_tracking(p, top_card.uid)
		var oc_applied: bool = top_card.apply_overclock()
		top_card.has_been_channeled = true
		p.deck.append(top_card)
		p.known_bottom_uids.append(top_card.uid)
		_record_public_bottom_batch(p, [top_card], false, "T%d Peeked Card" % turn_number)
		_log("%s channeled peeked %s to bottom of Deck%s." % [
			p.hero.display_name,
			top_card.get_title_with_overclock(),
			" (Overclocked!)" if oc_applied else "",
		])
	else:
		_log("%s left peeked card on top of Deck." % p.hero.display_name)

	combat_ctx.clear()
	phase = DuelTypes.TurnPhase.MAIN
	state_changed.emit()
	return true


# ---------------------------------------------------------------------------
# END PHASE (CHANNEL STACK -> CHAMBER -> REFILL & PASS TURN)
# ---------------------------------------------------------------------------

func begin_end_phase(player_idx: int) -> bool:
	if phase != DuelTypes.TurnPhase.MAIN or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]
	p.charge_pips.clear()
	p.channeled_styles_this_turn.clear()
	p.undoable_channels.clear()

	# Vanish any channeled ephemeral tokens immediately so they never clutter Channel Stack reordering
	var kept_channel: Array[CardInstance] = []
	for c: CardInstance in p.channel_zone:
		if c.def.is_ephemeral:
			c.zone = DuelTypes.Zone.EXILED
			p.exiled.append(c)
			_log("%s vanished after use." % c.def.display_name)
		else:
			kept_channel.append(c)
	p.channel_zone = kept_channel

	if _needs_manual_channel_order(p):
		phase = DuelTypes.TurnPhase.END_CHANNEL_STACK
		state_changed.emit()
		return true

	_stack_channel_in_current_order(p)
	_enter_chamber_or_finish_turn(p)
	state_changed.emit()
	return true


func submit_channel_order(player_idx: int, ordered_uids: Array[int]) -> bool:
	if phase != DuelTypes.TurnPhase.END_CHANNEL_STACK or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]
	if not ordered_uids.is_empty():
		if ordered_uids.size() != p.channel_zone.size():
			return false
		var reordered: Array[CardInstance] = []
		var seen: Dictionary = {}
		for uid: int in ordered_uids:
			if seen.has(uid):
				return false
			seen[uid] = true
			var c: CardInstance = p.find_in_channel(uid)
			if c == null:
				return false
			reordered.append(c)
		p.channel_zone = reordered

	_stack_channel_in_current_order(p)
	_enter_chamber_or_finish_turn(p)
	state_changed.emit()
	return true


func can_chamber_card(player_idx: int, card_uid: int) -> bool:
	if player_idx < 0 or player_idx >= players.size():
		return false
	var c: CardInstance = players[player_idx].find_in_hand(card_uid)
	return c != null and not c.def.is_ephemeral


func reorder_hand_card(player_idx: int, card_uid: int, target_index: int) -> bool:
	if player_idx < 0 or player_idx >= players.size():
		return false
	var p: PlayerState = players[player_idx]
	var cur_idx: int = -1
	for i: int in range(p.hand.size()):
		if p.hand[i].uid == card_uid:
			cur_idx = i
			break
	if cur_idx < 0:
		return false
	var clamped_target: int = clampi(target_index, 0, p.hand.size() - 1)
	if cur_idx == clamped_target:
		return true
	var moving: CardInstance = p.hand[cur_idx]
	p.hand.remove_at(cur_idx)
	p.hand.insert(clamped_target, moving)
	return true


func submit_chamber_step(player_idx: int, flush_existing: bool, new_chamber_uid: int) -> bool:
	if phase != DuelTypes.TurnPhase.END_CHAMBER or active_player != player_idx or winner != -1:
		return false
	var p: PlayerState = players[player_idx]

	# Pre-validate target card before mutating existing Chamber (ephemeral tokens like Surge Cell cannot be Chambered)
	if new_chamber_uid >= 0:
		if p.chamber != null and not flush_existing:
			return false
		if not can_chamber_card(player_idx, new_chamber_uid):
			return false

	if flush_existing and p.chamber != null:
		var flushed: CardInstance = p.chamber
		p.chamber = null
		if flushed.def.is_ephemeral:
			flushed.zone = DuelTypes.Zone.EXILED
			p.exiled.append(flushed)
			_log("%s vanished from Chamber." % flushed.def.display_name)
		else:
			flushed.zone = DuelTypes.Zone.DECK
			p.deck.append(flushed)
			p.known_bottom_uids.append(flushed.uid)
			_record_public_bottom_batch(p, [flushed], false, "T%d Chamber Flush" % turn_number)
			_log("%s flushed Chamber card (%s) to bottom of Deck." % [
				p.hero.display_name, flushed.get_title_with_overclock()
			])

	if new_chamber_uid >= 0:
		if p.chamber != null:
			return false
		var chosen: CardInstance = p.find_in_hand(new_chamber_uid)
		if chosen == null:
			return false
		p.hand.erase(chosen)
		chosen.zone = DuelTypes.Zone.CHAMBER
		p.chamber = chosen
		_log("%s set a card face-down in Chamber." % p.hero.display_name)

	_finish_turn_and_advance()
	state_changed.emit()
	return true


func concede(player_idx: int) -> void:
	if winner != -1:
		return
	winner = 1 - player_idx
	win_reason = "%s conceded." % players[player_idx].hero.display_name
	phase = DuelTypes.TurnPhase.GAME_OVER
	_log(win_reason)
	match_ended.emit(winner, win_reason)
	state_changed.emit()


# ---------------------------------------------------------------------------
# INTERNAL HELPERS & EFFECT INTERPRETER
# ---------------------------------------------------------------------------

func _needs_manual_channel_order(p: PlayerState) -> bool:
	var non_ephemeral: Array[CardInstance] = []
	for c: CardInstance in p.channel_zone:
		if not c.def.is_ephemeral:
			non_ephemeral.append(c)
	if non_ephemeral.size() <= 1:
		return false
	var first: CardInstance = non_ephemeral[0]
	for i: int in range(1, non_ephemeral.size()):
		var other: CardInstance = non_ephemeral[i]
		if other.def.id != first.def.id or other.overclock_stacks != first.overclock_stacks:
			return true
	return false


func _stack_channel_in_current_order(p: PlayerState) -> void:
	var stacked_this_turn: Array[CardInstance] = []
	while not p.channel_zone.is_empty():
		var c: CardInstance = p.channel_zone.pop_front()
		if c.def.is_ephemeral:
			c.zone = DuelTypes.Zone.EXILED
			p.exiled.append(c)
			_log("%s vanished after use." % c.def.display_name)
			continue
		var oc: bool = c.apply_overclock()
		c.has_been_channeled = true
		c.zone = DuelTypes.Zone.DECK
		p.deck.append(c)
		p.known_bottom_uids.append(c.uid)
		stacked_this_turn.append(c)
		if oc:
			_log("%s Overclocked on channel -> %s!" % [c.def.display_name, c.get_title_with_overclock()])
	if not stacked_this_turn.is_empty():
		_record_public_bottom_batch(p, stacked_this_turn, true, "T%d Channel" % turn_number)


func _record_public_bottom_batch(
	p: PlayerState,
	cards_added: Array[CardInstance],
	is_face_up: bool,
	reason_label: String
) -> void:
	var slot_uids: Array[int] = []
	for c: CardInstance in cards_added:
		slot_uids.append(c.uid)
	var public_cards: Array[CardInstance] = []
	if is_face_up:
		public_cards = cards_added.duplicate()
		# Sort alphabetically so exact player-chosen intra-batch order stays secret!
		public_cards.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
			if a.def.display_name == b.def.display_name:
				return a.overclock_stacks > b.overclock_stacks
			return a.def.display_name < b.def.display_name
		)
	p.public_channel_batches.append({
		"turn": turn_number,
		"label": reason_label,
		"is_face_up": is_face_up,
		"total_count": cards_added.size(),
		"slot_uids": slot_uids,
		"cards": public_cards,
	})


func _remove_uid_from_tracking(p: PlayerState, uid: int) -> void:
	if p.known_bottom_uids.has(uid):
		p.known_bottom_uids.erase(uid)
	var remaining_batches: Array[Dictionary] = []
	for b: Dictionary in p.public_channel_batches:
		var slots: Array[int] = b["slot_uids"]
		if slots.has(uid):
			slots.erase(uid)
		if not slots.is_empty():
			remaining_batches.append(b)
	p.public_channel_batches = remaining_batches


func _enter_chamber_or_finish_turn(p: PlayerState) -> void:
	var has_chamberable_in_hand: bool = false
	for c: CardInstance in p.hand:
		if not c.def.is_ephemeral:
			has_chamberable_in_hand = true
			break
	if p.chamber == null and not has_chamberable_in_hand:
		_finish_turn_and_advance()
	else:
		phase = DuelTypes.TurnPhase.END_CHAMBER


func _finish_turn_and_advance() -> void:
	var p: PlayerState = players[active_player]
	var opp: PlayerState = players[1 - active_player]

	_draw_up_to_hand_size(active_player)
	if turn_number == 1 and turn_1_both_refill:
		_draw_up_to_hand_size(1 - active_player)

	if turn_had_meaningful_action:
		consecutive_empty_turns = 0
	else:
		consecutive_empty_turns += 1
		if consecutive_empty_turns >= DuelTypes.MAX_EMPTY_PASS_TURNS:
			if p.hp >= opp.hp:
				winner = active_player
			else:
				winner = 1 - active_player
			win_reason = "Stalemate tiebreaker (%d HP vs %d HP)." % [players[0].hp, players[1].hp]
			phase = DuelTypes.TurnPhase.GAME_OVER
			_log("Match ended — %s" % win_reason)
			match_ended.emit(winner, win_reason)
			return

	# Clear outgoing player's Revenge flag at the end of their own turn
	p.took_hp_damage_since_last_turn = false
	p.cards_channeled_this_turn = 0

	active_player = 1 - active_player
	turn_number += 1
	turn_had_meaningful_action = false
	last_event.clear()
	phase = DuelTypes.TurnPhase.MAIN

	# Start Phase of new active player
	var next_p: PlayerState = players[active_player]
	next_p.actions_remaining = 1
	next_p.shield = 0
	next_p.signature_used_this_turn = false
	next_p.attacks_played_this_turn = 0
	next_p.techniques_played_this_turn = 0
	next_p.cards_played_this_turn = 0
	next_p.cards_channeled_this_turn = 0
	next_p.next_attack_bonus_power = next_p.pending_next_attack_bonus_power
	next_p.pending_next_attack_bonus_power = 0
	next_p.signature_tax_this_turn = next_p.pending_signature_tax
	next_p.pending_signature_tax = 0
	next_p.first_attack_tax_this_turn = next_p.pending_first_attack_tax
	next_p.pending_first_attack_tax = 0

	if next_p.pending_random_discards > 0:
		var count: int = next_p.pending_random_discards
		next_p.pending_random_discards = 0
		for _i: int in range(count):
			if next_p.hand.is_empty():
				break
			var r_idx: int = rng.randi_range(0, next_p.hand.size() - 1)
			var disc: CardInstance = next_p.hand[r_idx]
			_move_to_scrap_or_exile(next_p, next_p.hand, disc)
			_log("%s discarded %s from Nerve Strike!" % [next_p.hero.display_name, disc.def.display_name])

	_log("Turn %d — %s's turn (HP %d vs %d)." % [
		turn_number, next_p.hero.display_name, next_p.hp, players[1 - active_player].hp
	])


func _spend_charge(p: PlayerState, amount: int, preferred_sync_style: DuelTypes.Style) -> bool:
	var spent_sync: bool = false
	var remaining: int = amount
	if remaining <= 0:
		return false

	if preferred_sync_style != DuelTypes.Style.COMMON:
		var match_idx: int = p.charge_pips.find(preferred_sync_style)
		if match_idx < 0:
			match_idx = p.charge_pips.find(DuelTypes.Style.WILD)
		if match_idx >= 0:
			p.charge_pips.remove_at(match_idx)
			spent_sync = true
			remaining -= 1

	while remaining > 0 and not p.charge_pips.is_empty():
		# Prefer spending non-WILD duplicate styles first so WILD and diverse Sync styles stay available
		var best_idx: int = 0
		for i: int in range(p.charge_pips.size()):
			var st: DuelTypes.Style = p.charge_pips[i]
			if st != DuelTypes.Style.WILD and p.count_style_charge(st) > 1:
				best_idx = i
				break
		if p.charge_pips[best_idx] == DuelTypes.Style.WILD:
			for i: int in range(p.charge_pips.size()):
				if p.charge_pips[i] != DuelTypes.Style.WILD:
					best_idx = i
					break
		p.charge_pips.remove_at(best_idx)
		remaining -= 1

	return spent_sync


func _resolve_ops(card: CardInstance, owner_idx: int, timing: String) -> void:
	var owner_p: PlayerState = players[owner_idx]
	var enemy_idx: int = 1 - owner_idx
	var enemy_p: PlayerState = players[enemy_idx]

	for op_dict: Dictionary in card.def.ops:
		if String(op_dict.get("when", "")) != timing:
			continue
		var min_scrap: int = int(op_dict.get("min_scrap", 0))
		if min_scrap > 0 and owner_p.scrap.size() < min_scrap:
			continue
		var min_mom: int = int(op_dict.get("min_momentum", 0))
		if min_mom > 0:
			# During on_play of a Technique, cards_played_this_turn was incremented after _resolve_ops;
			# during on_hit of an Attack, cards_played_this_turn already includes this Attack (+1).
			var eff_mom: int = owner_p.cards_played_this_turn - (1 if timing == "on_hit" else 0)
			if eff_mom < min_mom:
				continue
		var op_name: String = String(op_dict.get("op", ""))
		match op_name:
			"exile_enemy_scrap":
				var ex_max: int = int(op_dict.get("amount", 3))
				var ex_cnt: int = 0
				while ex_cnt < ex_max and not enemy_p.scrap.is_empty():
					var ec: CardInstance = enemy_p.scrap.pop_back()
					ec.zone = DuelTypes.Zone.EXILED
					enemy_p.exiled.append(ec)
					ex_cnt += 1
				var sh_tot: int = int(op_dict.get("base_shield", 0))
				if ex_cnt >= 2:
					sh_tot += int(op_dict.get("bonus_shield", 0))
				if sh_tot > 0:
					owner_p.shield += sh_tot
				_log("%s purged %d card(s) from %s's Scrap (Shield +%d)." % [
					card.def.display_name, ex_cnt, enemy_p.hero.display_name, sh_tot
				])
			"reforge_from_scrap":
				var best_idx: int = -1
				var best_score: int = -999
				for s_i: int in range(owner_p.scrap.size()):
					var sc: CardInstance = owner_p.scrap[s_i]
					if sc.def.is_ephemeral:
						continue
					var sc_val: int = sc.def.cost * 10 + sc.def.power * 3
					if sc.def.has_overclock() and sc.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS:
						sc_val += 25
					if sc_val >= best_score:
						best_score = sc_val
						best_idx = s_i
				if best_idx >= 0:
					var rc: CardInstance = owner_p.scrap[best_idx]
					owner_p.scrap.remove_at(best_idx)
					if rc.overclock_stacks < DuelTypes.MAX_OVERCLOCK_STACKS:
						rc.overclock_stacks += 1
					rc.zone = DuelTypes.Zone.DECK
					owner_p.deck.append(rc)
					owner_p.known_bottom_uids.append(rc.uid)
					_log("Reforged %s from Scrap to bottom of Deck (Overclock +%d)!" % [
						rc.def.display_name, rc.overclock_stacks
					])
			"shield":
				if bool(op_dict.get("require_sync", false)):
					var need_s: DuelTypes.Style = card.def.sync_style
					if not owner_p.channeled_styles_this_turn.has(need_s) and owner_p.count_style_charge(need_s) == 0:
						continue
				var amt: int = int(op_dict.get("amount", 0))
				if bool(op_dict.get("revenge_bonus", false)) and owner_p.took_hp_damage_since_last_turn:
					amt += int(op_dict.get("revenge_amount", 1))
				if bool(op_dict.get("add_overclock_shield", false)) and card.overclock_stacks > 0:
					amt += card.overclock_stacks * int(op_dict.get("overclock_shield_per_stack", 1))
				owner_p.shield += amt
				_log("%s gains Shield %d (Total Shield: %d)." % [
					owner_p.hero.display_name, amt, owner_p.shield
				])
			"draw":
				var amt: int = int(op_dict.get("amount", 0))
				var drawn: int = _draw_cards(owner_idx, amt)
				_log("%s draws %d card(s)." % [owner_p.hero.display_name, drawn])
			"buff_next_attack":
				var amt: int = int(op_dict.get("amount", 0))
				if bool(op_dict.get("add_overclock_buff", false)):
					amt += card.overclock_stacks * card.def.overclock_buff_per_stack
				owner_p.next_attack_bonus_power += amt
				_log("%s charges +%d Power for next Attack." % [owner_p.hero.display_name, amt])
			"gain_self_charge":
				for _i: int in range(card.def.charge):
					owner_p.charge_pips.append(card.def.style)
				owner_p.channeled_styles_this_turn.append(card.def.style)
				_log("%s channels %s (+%d %s Charge, then vanishes)." % [
					owner_p.hero.display_name, card.def.display_name, card.def.charge, DuelTypes.style_name(card.def.style)
				])
			"gain_charge":
				var amt: int = int(op_dict.get("amount", 1))
				var st: DuelTypes.Style = op_dict.get("style", DuelTypes.Style.COMMON) as DuelTypes.Style
				for _i: int in range(amt):
					owner_p.charge_pips.append(st)
				owner_p.channeled_styles_this_turn.append(st)
				if bool(op_dict.get("apply_overclock_attack_bonus", false)) and card.overclock_stacks > 0:
					var bonus: int = card.def.overclock_next_attack_bonus * card.overclock_stacks
					owner_p.next_attack_bonus_power += bonus
					_log("%s Overclock bonus: +%d Power to next Attack!" % [card.def.display_name, bonus])
			"heal":
				if bool(op_dict.get("require_overclock", false)) and card.overclock_stacks <= 0:
					continue
				var amt: int = int(op_dict.get("amount", 0))
				if bool(op_dict.get("add_overclock_buff", false)):
					amt += card.overclock_stacks * card.def.overclock_buff_per_stack
				var before_hp: int = owner_p.hp
				owner_p.hp = mini(owner_p.max_hp, owner_p.hp + amt)
				_log("%s restores %d HP (%d/%d)." % [owner_p.hero.display_name, owner_p.hp - before_hp, owner_p.hp, owner_p.max_hp])
			"strip_enemy_shield":
				if enemy_p.shield > 0:
					var stripped: int = enemy_p.shield
					enemy_p.shield = 0
					_log("%s stripped %d Shield from %s!" % [card.def.display_name, stripped, enemy_p.hero.display_name])
			"bonus_damage":
				var max_hp_cond: int = int(op_dict.get("max_enemy_hp", 0))
				if max_hp_cond > 0 and enemy_p.hp > max_hp_cond:
					continue
				var amt: int = int(op_dict.get("amount", 0))
				var dealt: int = _deal_damage_to_hero(enemy_idx, amt, false)
				_log("On-Hit! %s deals %d bonus damage." % [card.def.display_name, dealt])
			"flush_enemy_chamber":
				if enemy_p.chamber != null:
					var fc: CardInstance = enemy_p.chamber
					enemy_p.chamber = null
					if fc.def.is_ephemeral:
						fc.zone = DuelTypes.Zone.EXILED
						enemy_p.exiled.append(fc)
					else:
						fc.zone = DuelTypes.Zone.DECK
						enemy_p.deck.append(fc)
						enemy_p.known_bottom_uids.append(fc.uid)
						_record_public_bottom_batch(enemy_p, [fc], false, "T%d Flushed Chamber" % turn_number)
					_log("On-Hit! %s flushed %s's Chamber!" % [
						card.def.display_name, enemy_p.hero.display_name
					])
			"scrap_enemy_chamber":
				if enemy_p.chamber != null:
					var sc: CardInstance = enemy_p.chamber
					enemy_p.chamber = null
					if sc.def.is_ephemeral:
						sc.zone = DuelTypes.Zone.EXILED
						enemy_p.exiled.append(sc)
					else:
						sc.zone = DuelTypes.Zone.SCRAP
						enemy_p.scrap.append(sc)
					_log("On-Hit! %s scrapped %s from %s's Chamber!" % [
						card.def.display_name, sc.def.display_name, enemy_p.hero.display_name
					])
			"tax_enemy_signature":
				if bool(op_dict.get("require_sync", false)):
					var need_st: DuelTypes.Style = card.def.sync_style
					if not owner_p.channeled_styles_this_turn.has(need_st) and owner_p.count_style_charge(need_st) == 0:
						continue
				var amt: int = int(op_dict.get("amount", 1))
				enemy_p.pending_signature_tax += amt
				_log("%s: %s's Signature costs +%d next turn." % [card.def.display_name, enemy_p.hero.display_name, amt])
			"tax_enemy_attack":
				if bool(op_dict.get("require_sync", false)):
					var need_st2: DuelTypes.Style = card.def.sync_style
					if not owner_p.channeled_styles_this_turn.has(need_st2) and owner_p.count_style_charge(need_st2) == 0:
						continue
				var amt_t: int = int(op_dict.get("amount", 1))
				enemy_p.pending_first_attack_tax += amt_t
				_log("%s: %s's first Attack next turn costs +%d Charge." % [card.def.display_name, enemy_p.hero.display_name, amt_t])
			"reclaim_scrap":
				if bool(op_dict.get("require_overclock", false)) and card.overclock_stacks <= 0:
					continue
				var amt_r: int = int(op_dict.get("amount", 1))
				var reclaimed: int = 0
				for _ri: int in range(amt_r):
					if owner_p.scrap.is_empty():
						break
					var rc: CardInstance = owner_p.scrap.pop_back()
					rc.zone = DuelTypes.Zone.DECK
					owner_p.deck.append(rc)
					owner_p.known_bottom_uids.append(rc.uid)
					_record_public_bottom_batch(owner_p, [rc], false, "T%d Reclaimed" % turn_number)
					reclaimed += 1
				if reclaimed > 0:
					_log("%s reclaimed %d card(s) from Scrap to bottom of Deck." % [owner_p.hero.display_name, reclaimed])
			"mill_enemy_deck":
				var amt_m: int = int(op_dict.get("amount", 1))
				var milled: int = 0
				for _mi: int in range(amt_m):
					if enemy_p.deck.is_empty():
						break
					var mc: CardInstance = enemy_p.deck.pop_front()
					_remove_uid_from_tracking(enemy_p, mc.uid)
					mc.zone = DuelTypes.Zone.SCRAP
					enemy_p.scrap.append(mc)
					milled += 1
				if milled > 0:
					_log("On-Hit! %s scrapped top %d card(s) of %s's Deck." % [card.def.display_name, milled, enemy_p.hero.display_name])
			"queue_enemy_discard":
				var amt: int = int(op_dict.get("amount", 1))
				enemy_p.pending_random_discards += amt
				_log("On-Hit! %s will discard %d card(s) next turn." % [enemy_p.hero.display_name, amt])


func _deal_damage_to_hero(target_idx: int, raw_damage: int, ignore_shield: bool) -> int:
	if raw_damage <= 0:
		return 0
	var p: PlayerState = players[target_idx]
	var rem: int = raw_damage
	if not ignore_shield and p.shield > 0:
		var absorbed: int = mini(p.shield, rem)
		p.shield -= absorbed
		rem -= absorbed
	p.hp -= rem
	if rem > 0:
		turn_had_meaningful_action = true
		if target_idx != active_player:
			p.took_hp_damage_since_last_turn = true
	return rem


func _draw_up_to_hand_size(player_idx: int) -> int:
	var p: PlayerState = players[player_idx]
	var needed: int = DuelTypes.HAND_SIZE - p.hand.size()
	if needed <= 0:
		return 0
	return _draw_cards(player_idx, needed)


func _draw_cards(player_idx: int, count: int) -> int:
	var p: PlayerState = players[player_idx]
	var drawn: int = 0
	for _i: int in range(count):
		if p.deck.is_empty():
			break
		var c: CardInstance = p.deck.pop_front()
		_remove_uid_from_tracking(p, c.uid)
		c.zone = DuelTypes.Zone.HAND
		p.hand.append(c)
		drawn += 1
	return drawn


func _cleanup_combat_limbo(atk_p: PlayerState, def_p: PlayerState) -> void:
	while not atk_p.limbo.is_empty():
		var c: CardInstance = atk_p.limbo.pop_front()
		if c.def.is_ephemeral:
			c.zone = DuelTypes.Zone.EXILED
			atk_p.exiled.append(c)
		else:
			c.zone = DuelTypes.Zone.SCRAP
			atk_p.scrap.append(c)
	while not def_p.limbo.is_empty():
		var c: CardInstance = def_p.limbo.pop_front()
		if c.def.is_ephemeral:
			c.zone = DuelTypes.Zone.EXILED
			def_p.exiled.append(c)
		else:
			c.zone = DuelTypes.Zone.SCRAP
			def_p.scrap.append(c)


func _move_to_scrap_or_exile(p: PlayerState, from_arr: Array[CardInstance], card: CardInstance) -> void:
	if card.def.is_ephemeral:
		_move_card(card, from_arr, p.exiled, DuelTypes.Zone.EXILED)
	else:
		_move_card(card, from_arr, p.scrap, DuelTypes.Zone.SCRAP)


func _move_card(
	card: CardInstance,
	from_arr: Array[CardInstance],
	to_arr: Array[CardInstance],
	new_zone: DuelTypes.Zone
) -> void:
	var idx: int = from_arr.find(card)
	if idx >= 0:
		from_arr.remove_at(idx)
	card.zone = new_zone
	to_arr.append(card)


func _check_victory() -> bool:
	if winner != -1:
		return true
	if players[0].hp <= 0:
		winner = 1
		win_reason = "%s defeated %s!" % [players[1].hero.display_name, players[0].hero.display_name]
		phase = DuelTypes.TurnPhase.GAME_OVER
		_log(win_reason)
		match_ended.emit(winner, win_reason)
		return true
	if players[1].hp <= 0:
		winner = 0
		win_reason = "%s defeated %s!" % [players[0].hero.display_name, players[1].hero.display_name]
		phase = DuelTypes.TurnPhase.GAME_OVER
		_log(win_reason)
		match_ended.emit(winner, win_reason)
		return true
	return false


func _log(msg: String) -> void:
	event_log.append(msg)
	log_added.emit(msg)


# ---------------------------------------------------------------------------
# INVARIANT & DETERMINISM HELPERS FOR HEADLESS TESTS
# ---------------------------------------------------------------------------

func check_zone_invariants() -> String:
	var seen_uids: Dictionary = {}
	for p: PlayerState in players:
		var zones_to_check: Array[Dictionary] = [
			{"arr": p.deck, "z": DuelTypes.Zone.DECK},
			{"arr": p.hand, "z": DuelTypes.Zone.HAND},
			{"arr": p.channel_zone, "z": DuelTypes.Zone.CHANNEL},
			{"arr": p.limbo, "z": DuelTypes.Zone.LIMBO},
			{"arr": p.scrap, "z": DuelTypes.Zone.SCRAP},
			{"arr": p.exiled, "z": DuelTypes.Zone.EXILED},
		]
		for entry: Dictionary in zones_to_check:
			var arr: Array[CardInstance] = entry["arr"]
			var expected_zone: DuelTypes.Zone = entry["z"] as DuelTypes.Zone
			for c: CardInstance in arr:
				if seen_uids.has(c.uid):
					return "Duplicate card uid %d across zones" % c.uid
				if c.zone != expected_zone:
					return "Card uid %d zone mismatch (%d vs %d)" % [c.uid, c.zone, expected_zone]
				seen_uids[c.uid] = true
		if p.chamber != null:
			if seen_uids.has(p.chamber.uid):
				return "Duplicate chamber card uid %d" % p.chamber.uid
			if p.chamber.zone != DuelTypes.Zone.CHAMBER:
				return "Chamber card uid %d wrong zone enum" % p.chamber.uid
			seen_uids[p.chamber.uid] = true

	if seen_uids.size() != all_cards.size():
		return "Total card count mismatch: expected %d, found %d" % [all_cards.size(), seen_uids.size()]
	return ""


func compute_state_hash() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("T:%d|AP:%d|PH:%d|W:%d|RNG:%d" % [turn_number, active_player, phase, winner, rng.state])
	for p: PlayerState in players:
		var deck_ids: PackedStringArray = PackedStringArray()
		for c: CardInstance in p.deck:
			deck_ids.append("%d:%d" % [c.uid, c.overclock_stacks])
		var hand_ids: PackedStringArray = PackedStringArray()
		for c: CardInstance in p.hand:
			hand_ids.append("%d:%d" % [c.uid, c.overclock_stacks])
		var scrap_ids: PackedStringArray = PackedStringArray()
		for c: CardInstance in p.scrap:
			scrap_ids.append("%d:%d" % [c.uid, c.overclock_stacks])
		var ch_id: int = p.chamber.uid if p.chamber != null else -1
		parts.append("P%d[HP:%d,SH:%d,CH:%d,DK:%s,HD:%s,SC:%s]" % [
			p.idx, p.hp, p.shield, ch_id,
			",".join(deck_ids), ",".join(hand_ids), ",".join(scrap_ids)
		])
	return "|".join(parts).sha256_text()
