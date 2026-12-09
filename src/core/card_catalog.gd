class_name CardCatalog
extends RefCounted

static var _cards: Dictionary = {}
static var _heroes: Dictionary = {}
static var _initialized: bool = false


static func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_register_sera_cards()
	_register_kade_cards()
	_register_lyra_cards()
	_register_vane_cards()
	_register_null_cards()
	_register_forge_cards()
	_register_pulse_cards()
	_register_expansion_cards()
	_register_common_cards()
	_register_tokens()
	_register_heroes()


static func get_all_deck_cards() -> Array[CardDef]:
	ensure_initialized()
	var result: Array[CardDef] = []
	for k: Variant in _cards.keys():
		var c: CardDef = _cards[k] as CardDef
		if c != null and not c.is_ephemeral and not c.is_tutorial_only:
			result.append(c)
	return result


static func is_card_legal_for_hero(hero: HeroDef, card_def: CardDef) -> bool:
	if hero == null or card_def == null or card_def.is_ephemeral or card_def.is_tutorial_only:
		return false
	return (
		card_def.style == hero.primary_style
		or card_def.style == hero.secondary_style
		or card_def.style == DuelTypes.Style.COMMON
	)


static func get_card_def(card_id: StringName) -> CardDef:
	ensure_initialized()
	return _cards.get(card_id, null) as CardDef


static func get_hero_def(hero_id: StringName) -> HeroDef:
	ensure_initialized()
	return _heroes.get(hero_id, null) as HeroDef


static func get_all_heroes() -> Array[HeroDef]:
	ensure_initialized()
	var list: Array[HeroDef] = []
	for key: Variant in _heroes.keys():
		var h: HeroDef = _heroes[key] as HeroDef
		if h != null:
			var sig_art: String = "res://assets/art/signatures/%s.png" % String(h.signature_id)
			if ResourceLoader.exists(sig_art) or FileAccess.file_exists(sig_art):
				h.signature_art_path = sig_art
			list.append(h)
	return list


static func build_starter_deck(hero_id: StringName, owner_idx: int, start_uid: int) -> Array[CardInstance]:
	ensure_initialized()
	var hero: HeroDef = get_hero_def(hero_id)
	if hero == null:
		return []
	var card_ids: Array[StringName] = []
	for cid: StringName in hero.starter_card_ids:
		for _copy: int in range(DuelTypes.COPY_LIMIT):
			card_ids.append(cid)
	return build_deck_from_ids(card_ids, owner_idx, start_uid)


static func build_deck_from_ids(card_ids: Array[StringName], owner_idx: int, start_uid: int) -> Array[CardInstance]:
	ensure_initialized()
	var deck: Array[CardInstance] = []
	var next_uid: int = start_uid
	for cid: StringName in card_ids:
		var cdef: CardDef = get_card_def(cid)
		if cdef == null:
			push_error("Missing card_id in deck: %s" % String(cid))
			continue
		deck.append(CardInstance.new(next_uid, cdef, owner_idx))
		next_uid += 1
	return deck


static func get_legal_cards_for_hero(hero_id: StringName) -> Array[CardDef]:
	ensure_initialized()
	var hero: HeroDef = get_hero_def(hero_id)
	var list: Array[CardDef] = []
	if hero == null:
		return list
	for c: CardDef in get_all_deck_cards():
		if is_card_legal_for_hero(hero, c):
			list.append(c)
	list.sort_custom(func(a: CardDef, b: CardDef) -> bool:
		if a.style != b.style:
			return int(a.style) < int(b.style)
		return a.display_name < b.display_name
	)
	return list


static func _make_card(
	id: StringName,
	display_name: String,
	style: DuelTypes.Style,
	card_type: DuelTypes.CardType,
	cost: int,
	power: int,
	guard: int,
	charge: int,
	rules_text: String
) -> CardDef:
	var c := CardDef.new()
	c.id = id
	c.display_name = display_name
	c.style = style
	c.card_type = card_type
	c.cost = cost
	c.power = power
	c.guard = guard
	c.charge = charge
	c.rules_text = rules_text
	# Techniques and 0-Cost Attacks grant +1 Action by default (combo starters)
	if card_type == DuelTypes.CardType.TECHNIQUE or cost == 0:
		c.grants_action = true
	var candidate_art: String = "res://assets/art/cards/%s.png" % String(id)
	if ResourceLoader.exists(candidate_art) or FileAccess.file_exists(candidate_art):
		c.art_path = candidate_art
	_cards[id] = c
	return c


static func _register_sera_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"knuckle_check", "Knuckle Check", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 3, 2, 1, "Sync [Hex]: +1 Power."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_bonus_power = 1

	c = _make_card(
		&"haymaker", "Haymaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Chambered: +1 Power."
	)
	c.chambered_bonus_power = 1

	c = _make_card(
		&"guard_breaker", "Guard Breaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Sync [Hex]: Ignores Shield.\nOn-Hit: Flush enemy Chamber."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_unpreventable = true
	c.ops = [{"when": "on_hit", "op": "flush_enemy_chamber"}]

	c = _make_card(
		&"arc_capacitor", "Arc Capacitor", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Next Attack +1 Power.\nOverclock: +1 more (max +3)."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 1, "add_overclock_buff": true}]

	c = _make_card(
		&"volt_uppercut", "Volt Uppercut", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		1, 3, 3, 3, "Overclock: +1 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"core_slam", "Core Slam", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		3, 7, 3, 1, "Sync [Hex]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_cost_reduction = 1

	c = _make_card(
		&"iron_stance", "Iron Stance", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: Next Attack +1 Power."
	)
	c.chamber_counter_next_atk_bonus = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"scrap_toss", "Scrap Toss", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 2, 2, 3, "Sync [Brawl]: +1 Power."
	)
	c.sync_style = DuelTypes.Style.BRAWL
	c.sync_bonus_power = 1

	c = _make_card(
		&"reactor_vent", "Reactor Vent", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 3, "Gain Shield 1.\nOverclock: +1 Shield."
	)
	c.overclock_shield_on_play = 1
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
	]

	c = _make_card(
		&"concussive_hook", "Concussive Hook", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 3, 2, 1, "On-Hit: Enemy Signature costs +1 next turn."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"kinetic_brace", "Kinetic Brace", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 1."
	)
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"overdrive_meteor", "Overdrive Meteor", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 4, 2, 2, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2


static func _register_kade_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"monowire_slash", "Monowire Slash", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Sync [Shadow]: +1 Power."
	)
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_bonus_power = 1

	c = _make_card(
		&"nerve_strike", "Nerve Strike", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, "On-Hit: Enemy discards 1 random card next turn."
	)
	c.ops = [{"when": "on_hit", "op": "queue_enemy_discard", "amount": 1}]

	c = _make_card(
		&"mirage_riposte", "Mirage Riposte", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 1, "Gain Shield 2.\nCounter: +1 Guard & Next Atk +1."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_next_atk_bonus = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"chem_injector", "Chem-Injector", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Next Attack +1 Power.\nOverclock: +1 more."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 1, "add_overclock_buff": true}]

	c = _make_card(
		&"venomed_twin_cut", "Venomed Twin-Cut", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "On-Hit: 1 bonus Chem dmg.\nOverclock: +1 Power."
	)
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 1}]

	c = _make_card(
		&"shadow_step", "Shadow Step", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 2, 2, 3, "Chambered: Gain Shield 2."
	)
	c.chambered_shield = 2

	c = _make_card(
		&"throat_seeker", "Throat Seeker", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "On-Hit: Deal 2 bonus dmg if enemy <= 12 HP."
	)
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 2, "max_enemy_hp": 12}]

	c = _make_card(
		&"smoke_screen", "Smoke Screen", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 3, "Gain Shield 1.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"toxin_surge", "Toxin Surge", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Sync [Chem]: +1 Power.\nOverclock: +2 Power."
	)
	c.sync_style = DuelTypes.Style.CHEM
	c.sync_bonus_power = 1
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"quickdraw_lunge", "Quickdraw Lunge", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, ""
	)
	c.grants_action = true

	c = _make_card(
		&"neural_tap", "Neural Tap", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		3, 0, 2, 2, "Draw 2 cards."
	)
	c.ops = [{"when": "on_play", "op": "draw", "amount": 2}]

	c = _make_card(
		&"execution_wire", "Execution Wire", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Chambered: +1 Power."
	)
	c.chambered_bonus_power = 1


static func _register_lyra_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"spark_bolt", "Spark Bolt", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		0, 3, 2, 1, "Spell-Weave: +2 Power if you played a Technique this turn."
	)
	c.bonus_power_if_technique_played = 2

	c = _make_card(
		&"volatile_flask", "Volatile Flask", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 2, 2, 3, "Overclock: +1 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"catalyst_surge", "Catalyst Surge", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Restore 1 HP.\nOverclock: Draw 1 card."
	)
	c.overclock_draw_on_play = 1
	c.ops = [{"when": "on_play", "op": "heal", "amount": 1}]

	c = _make_card(
		&"aether_siphon", "Aether Siphon", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "On-Hit: Draw 1 card."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "draw", "amount": 1}]

	c = _make_card(
		&"prism_barrier", "Prism Barrier", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 2, "Gain Shield 2 and draw 1 card."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "draw", "amount": 1},
	]

	c = _make_card(
		&"acid_arc", "Acid Arc", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, "On-Hit: Deal 1 bonus Chem dmg."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_hit", "op": "bonus_damage", "amount": 1},
	]

	c = _make_card(
		&"coil_overcharge", "Coil Overcharge", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 1.\nOverclock: Next Attack +2 Power."
	)
	c.overclock_next_attack_bonus = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"shimmer_burst", "Shimmer Burst", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Restore 1 HP & Next Attack +1 Power.\nOverclock: +1 Power."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [
		{"when": "on_play", "op": "heal", "amount": 1},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1, "add_overclock_buff": true},
	]

	c = _make_card(
		&"static_recoil", "Static Recoil", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: Enemy Signature costs +1."
	)
	c.chamber_counter_tax_sig = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"plasma_barrage", "Plasma Barrage", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Spell-Weave: +2 Power.\nOverclock: +1 Power."
	)
	c.bonus_power_if_technique_played = 2
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"neuro_solvent", "Neuro-Solvent", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "On-Hit: Enemy Signature costs +1.\nOverclock: +1 Power."
	)
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"singularity_cannon", "Singularity Cannon", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		3, 7, 2, 1, "Sync [Chem]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.CHEM
	c.sync_cost_reduction = 1


static func _register_vane_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"sucker_punch", "Sucker Punch", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Chambered: +1 Power."
	)
	c.chambered_bonus_power = 1

	c = _make_card(
		&"bloodied_knuckles", "Bloodied Knuckles", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 2, 2, 1, "Revenge: +2 Power."
	)
	c.bonus_power_if_damaged_last_turn = 2

	c = _make_card(
		&"pit_clinch", "Pit Clinch", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 2, 2, 1, "On-Hit: Gain Shield 1."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 1}]

	c = _make_card(
		&"blackout_slam", "Blackout Slam", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 5, 3, 1, "On-Hit: Scrap face-down card in enemy Chamber."
	)
	c.ops = [{"when": "on_hit", "op": "scrap_enemy_chamber"}]

	c = _make_card(
		&"counter_grapple", "Counter-Grapple", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 1, "Gain Shield 1.\nCounter: +1 Guard & Enemy Sig +1 Cost."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_tax_sig = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"adrenaline_spike", "Adrenaline Spike", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Next Attack +2 Power.\nOverclock: +1 more (max +3)."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 2, "add_overclock_buff": true}]

	c = _make_card(
		&"shadow_feint", "Shadow Feint", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 1.\nCounter: Next Attack +1 Power."
	)
	c.chamber_counter_next_atk_bonus = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"jawbreaker", "Jawbreaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 3, 2, 3, "Overclock: +2 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"ambush_garrote", "Ambush Garrote", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 5, 2, 3, "Chambered: -1 Cost.\nOverclock: +2 Power."
	)
	c.chambered_cost_reduction = 1
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"ring_control", "Ring Control", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Flush enemy Chamber & gain Shield 1."
	)
	c.ops = [
		{"when": "on_play", "op": "flush_enemy_chamber"},
		{"when": "on_play", "op": "shield", "amount": 1},
	]

	c = _make_card(
		&"vendetta_lariat", "Vendetta Lariat", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 4, 2, 2, "Revenge: +2 Power.\nOverclock: +1 Power."
	)
	c.bonus_power_if_damaged_last_turn = 2
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"kingmaker_blow", "Kingmaker Blow", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		3, 7, 2, 1, "Sync [Shadow]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_cost_reduction = 1


static func _register_common_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"street_jab", "Street Jab", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		0, 1, 2, 1, "On-Hit: Your next Attack this turn gets +1 Power."
	)
	c.ops = [{"when": "on_hit", "op": "buff_next_attack", "amount": 1}]

	c = _make_card(
		&"emp_scrambler", "EMP Scrambler", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Strip enemy Shield & gain Shield 1.\nOverclock: Draw 1 card."
	)
	c.overclock_draw_on_play = 1
	c.ops = [
		{"when": "on_play", "op": "strip_enemy_shield"},
		{"when": "on_play", "op": "shield", "amount": 1},
	]

	c = _make_card(
		&"stitched_medkit", "Stitched Med-Kit", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Restore 2 HP.\nOverclock: +1 HP per stack."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "heal", "amount": 2, "add_overclock_buff": true}]

	c = _make_card(
		&"scrap_buckler", "Scrap Buckler", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: +2 Guard."
	)
	c.chamber_counter_extra_guard = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"smuggler_cache", "Smuggler's Cache", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		2, 0, 2, 2, "Draw 2 cards."
	)
	c.ops = [{"when": "on_play", "op": "draw", "amount": 2}]

	c = _make_card(
		&"cheap_shot", "Cheap Shot", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		1, 3, 2, 2, "On-Hit: Enemy Signature costs +1 next turn."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"mercenary_cleaver", "Mercenary Cleaver", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		2, 5, 3, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

	c = _make_card(
		&"unstable_core", "Unstable Core", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		2, 3, 2, 3, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2


static func _register_null_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"faraday_wall", "Faraday Wall", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 1.\nCounter: +2 Guard."
	)
	c.chamber_counter_extra_guard = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"signal_jam", "Signal Jam", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nEnemy's first Attack next turn costs +1 Charge."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "tax_enemy_attack", "amount": 1},
	]

	c = _make_card(
		&"static_intercept", "Static Intercept", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		0, 2, 2, 2, "Counter: Draw 1 card."
	)
	c.chamber_counter_draw = 1

	c = _make_card(
		&"system_purge", "System Purge", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 3, "Vanish up to 3 cards from enemy Scrap. Gain Shield 2 & Next Attack +2 Power."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "exile_enemy_scrap", "amount": 3, "base_shield": 2, "bonus_shield": 0},
		{"when": "on_play", "op": "buff_next_attack", "amount": 2},
	]

	c = _make_card(
		&"dampener_pulse", "Dampener Pulse", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		0, 2, 2, 1, "Sync [Null]: Enemy Signature costs +1 next turn."
	)
	c.grants_action = true
	c.sync_style = DuelTypes.Style.NULL_STYLE
	c.ops = [{"when": "on_play", "op": "tax_enemy_signature", "amount": 1, "require_sync": true}]

	c = _make_card(
		&"dead_zone_sweep", "Dead-Zone Sweep", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		1, 3, 3, 1, "On-Hit: Scrap top card of enemy Deck."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "mill_enemy_deck", "amount": 1}]

	c = _make_card(
		&"null_field_brace", "Null-Field Brace", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 2, "Gain Shield 3.\nOverclock: Reclaim 1 card from Scrap."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 3},
		{"when": "on_play", "op": "reclaim_scrap", "amount": 1, "require_overclock": true},
	]

	c = _make_card(
		&"feedback_loop", "Feedback Loop", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		1, 2, 2, 3, "On-Hit: Draw 1 card.\nOverclock: +1 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_hit", "op": "draw", "amount": 1}]

	c = _make_card(
		&"emp_lockdown", "EMP Lockdown", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		2, 5, 3, 1, "Sync [Null]: Enemy's first Attack next turn costs +1.\nOn-Hit: Flush enemy Chamber."
	)
	c.sync_style = DuelTypes.Style.NULL_STYLE
	c.ops = [
		{"when": "on_play", "op": "tax_enemy_attack", "amount": 1, "require_sync": true},
		{"when": "on_hit", "op": "flush_enemy_chamber"},
	]

	c = _make_card(
		&"blackout_pylon", "Blackout Pylon", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		2, 4, 2, 2, "+2 Power if enemy has Shield or 5+ Scrap.\nOverclock: +1 Power."
	)
	c.overclock_power_per_stack = 1
	c.bonus_power_if_enemy_wall = 2

	c = _make_card(
		&"kill_switch", "Kill-Switch", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		2, 4, 2, 1, "On-Hit: Enemy discards 1 random card next turn."
	)
	c.ops = [{"when": "on_hit", "op": "queue_enemy_discard", "amount": 1}]

	c = _make_card(
		&"zero_state_collapse", "Zero-State Collapse", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		3, 5, 2, 1, "Sync [Null]: Costs 1 less Charge.\nOn-Hit: Scrap top card of enemy Deck."
	)
	c.sync_style = DuelTypes.Style.NULL_STYLE
	c.sync_cost_reduction = 1
	c.ops = [{"when": "on_hit", "op": "mill_enemy_deck", "amount": 1}]


static func _register_expansion_cards() -> void:
	var c: CardDef

	# HEX (+2)
	c = _make_card(
		&"prism_lash", "Prism Lash", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		1, 4, 3, 1, "Sync [Hex]: Gain Shield 1."
	)
	c.grants_action = true
	c.sync_style = DuelTypes.Style.HEX
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1, "require_sync": true}]

	c = _make_card(
		&"aether_vault", "Aether Vault", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		1, 0, 2, 3, "Draw 1 card.\nOverclock: Gain Shield 1."
	)
	c.overclock_shield_on_play = 1
	c.ops = [{"when": "on_play", "op": "draw", "amount": 1}]

	# BRAWL (+2)
	c = _make_card(
		&"brass_guard", "Brass Guard", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 1.\nRevenge: Gain Shield 2 instead."
	)
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1, "revenge_bonus": true, "revenge_amount": 1}]

	c = _make_card(
		&"riot_breaker", "Riot Breaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "Sync [Brawl]: +1 Power & Ignores Shield."
	)
	c.sync_style = DuelTypes.Style.BRAWL
	c.sync_bonus_power = 1
	c.sync_unpreventable = true

	# SHADOW (+2)
	c = _make_card(
		&"umbral_feint", "Umbral Feint", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

	c = _make_card(
		&"nightfall_veil", "Nightfall Veil", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2 & Next Attack +1 Power.\nCounter: +2 Guard."
	)
	c.chamber_counter_extra_guard = 2
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1},
	]

	# CHEM (+2)
	c = _make_card(
		&"corrosive_vial", "Corrosive Vial", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		0, 3, 2, 3, "On-Hit: Strip enemy Shield & 1 bonus Chem dmg."
	)
	c.ops = [
		{"when": "on_hit", "op": "strip_enemy_shield"},
		{"when": "on_hit", "op": "bonus_damage", "amount": 1},
	]

	c = _make_card(
		&"mutagen_surge", "Mutagen Surge", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Next Attack +2 Power.\nOverclock: Restore 2 HP."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [
		{"when": "on_play", "op": "buff_next_attack", "amount": 2},
		{"when": "on_play", "op": "heal", "amount": 2, "require_overclock": true},
	]

	# COMMON (+2)
	c = _make_card(
		&"scrap_shield", "Scrap Shield", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 3, "Gain Shield 1."
	)
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"mercenary_flurry", "Mercenary Flurry", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		1, 3, 2, 2, "Chambered: +1 Power."
	)
	c.grants_action = true
	c.chambered_bonus_power = 1

	# -----------------------------------------------------------------------
	# WAVE 2 EXPANSION (+29 cards across HEX, BRAWL, SHADOW, CHEM, NULL, COMMON)
	# -----------------------------------------------------------------------

	# HEX (+5 -> 20 total)
	c = _make_card(
		&"aether_lance", "Aether Lance", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		1, 5, 2, 1, "Sync [Hex]: Ignores Shield."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_unpreventable = true

	c = _make_card(
		&"phase_conduit", "Phase Conduit", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Next Attack +1 Power.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 1}]

	c = _make_card(
		&"prism_nova", "Prism Nova", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 6, 2, 2, "Spell-Weave: +1 Power & Gain Shield 1."
	)
	c.bonus_power_if_technique_played = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"chrono_anchor", "Chrono Anchor", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 1, "Gain Shield 2 & Reclaim 1 card from Scrap."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "reclaim_scrap", "amount": 1},
	]

	c = _make_card(
		&"arc_surge", "Arc Surge", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		0, 2, 2, 2, "Overclock: +1 Power.\nOn-Hit: Gain Shield 1."
	)
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 1}]

	# BRAWL (+5 -> 20 total)
	c = _make_card(
		&"battering_ram", "Battering Ram", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		3, 7, 2, 1, "On-Hit: Strip enemy Shield & Flush enemy Chamber."
	)
	c.ops = [
		{"when": "on_hit", "op": "strip_enemy_shield"},
		{"when": "on_hit", "op": "flush_enemy_chamber"},
	]

	c = _make_card(
		&"ironjaw_guard", "Ironjaw Guard", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 1.\nCounter: Next Attack +1 Power."
	)
	c.chamber_counter_next_atk_bonus = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"cinder_uppercut", "Cinder Uppercut", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 2, 2, 2, "Revenge: +2 Power."
	)
	c.grants_action = true
	c.bonus_power_if_damaged_last_turn = 2

	c = _make_card(
		&"chain_breaker", "Chain Breaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "On-Hit: Enemy's first Attack next turn costs +1 Charge."
	)
	c.ops = [{"when": "on_hit", "op": "tax_enemy_attack", "amount": 1}]

	c = _make_card(
		&"grudge_crusher", "Grudge Crusher", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

	# SHADOW (+5 -> 19 total)
	c = _make_card(
		&"phantom_step", "Phantom Step", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 2, 2, 2, "Counter: Draw 1 card."
	)
	c.chamber_counter_draw = 1

	c = _make_card(
		&"wire_snare", "Wire Snare", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 1. Enemy's 1st Attack +1 Cost.\nCounter: Enemy Sig +1 Cost."
	)
	c.chamber_counter_tax_sig = 1
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
		{"when": "on_play", "op": "tax_enemy_attack", "amount": 1},
	]

	c = _make_card(
		&"ghost_shiv", "Ghost Shiv", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "On-Hit: Scrap top card of enemy Deck."
	)
	c.ops = [{"when": "on_hit", "op": "mill_enemy_deck", "amount": 1}]

	c = _make_card(
		&"dusk_ambush", "Dusk Ambush", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		1, 3, 3, 1, "Chambered: +2 Power.\nSync [Shadow]: Ignores Shield."
	)
	c.grants_action = true
	c.chambered_bonus_power = 2
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_unpreventable = true

	c = _make_card(
		&"razor_feint", "Razor Feint", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 4, 2, 2, "On-Hit: Draw 1 card."
	)
	c.ops = [{"when": "on_hit", "op": "draw", "amount": 1}]

	# CHEM (+6 -> 18 total)
	c = _make_card(
		&"venom_flask", "Venom Flask", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		0, 2, 2, 1, "On-Hit: 1 bonus Chem dmg."
	)
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 1}]

	c = _make_card(
		&"bio_stim", "Bio-Stim", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Restore 1 HP & Next Attack +1 Power."
	)
	c.ops = [
		{"when": "on_play", "op": "heal", "amount": 1},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1},
	]

	c = _make_card(
		&"acidic_mist", "Acidic Mist", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Strip enemy Shield & Gain Shield 2."
	)
	c.ops = [
		{"when": "on_play", "op": "strip_enemy_shield"},
		{"when": "on_play", "op": "shield", "amount": 2},
	]

	c = _make_card(
		&"plague_edge", "Plague Edge", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "On-Hit: 1 bonus Chem dmg.\nOverclock: +1 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 1}]

	c = _make_card(
		&"alchemical_brew", "Alchemical Brew", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 2, "Restore 3 HP & Draw 1 card."
	)
	c.ops = [
		{"when": "on_play", "op": "heal", "amount": 3},
		{"when": "on_play", "op": "draw", "amount": 1},
	]

	c = _make_card(
		&"blight_cleaver", "Blight Cleaver", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "Sync [Chem]: +1 Power.\nOn-Hit: Restore 2 HP."
	)
	c.sync_style = DuelTypes.Style.CHEM
	c.sync_bonus_power = 1
	c.ops = [{"when": "on_hit", "op": "heal", "amount": 2}]

	# NULL (+4 -> 16 total)
	c = _make_card(
		&"null_barrier", "Null Barrier", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 3, "Gain Shield 2.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"static_drain", "Static Drain", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		1, 3, 3, 1, "On-Hit: Restore 1 HP & Reclaim 1 card from Scrap."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_hit", "op": "heal", "amount": 1},
		{"when": "on_hit", "op": "reclaim_scrap", "amount": 1},
	]

	c = _make_card(
		&"jammed_trigger", "Jammed Trigger", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		0, 2, 2, 2, "On-Hit: Enemy Signature costs +1 next turn."
	)
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"entropy_pulse", "Entropy Pulse", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Draw 1 card & Scrap top card of enemy Deck."
	)
	c.ops = [
		{"when": "on_play", "op": "draw", "amount": 1},
		{"when": "on_play", "op": "mill_enemy_deck", "amount": 1},
	]

	# COMMON (+4 -> 15 total)
	c = _make_card(
		&"field_med_pack", "Field Med-Pack", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		1, 0, 2, 3, "Restore 2 HP."
	)
	c.ops = [{"when": "on_play", "op": "heal", "amount": 2}]

	c = _make_card(
		&"quick_draw", "Quick Draw", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		1, 0, 2, 2, "Draw 1 card & Next Attack +1 Power."
	)
	c.ops = [
		{"when": "on_play", "op": "draw", "amount": 1},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1},
	]

	c = _make_card(
		&"iron_buckler", "Iron Buckler", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Gain Shield 1 & Draw 1 card.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
		{"when": "on_play", "op": "draw", "amount": 1},
	]

	c = _make_card(
		&"vanguard_strike", "Vanguard Strike", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		1, 5, 2, 1, "On-Hit: Gain Shield 1."
	)
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 1}]

	c = _make_card(
		&"scrap_saboteur", "Scrap Saboteur", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		1, 3, 3, 1, "On-Hit: Flush enemy Chamber."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "flush_enemy_chamber"}]

	c = _make_card(
		&"bazaar_broker", "Bazaar Broker", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 1 & Reclaim 1 card from Scrap."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
		{"when": "on_play", "op": "reclaim_scrap", "amount": 1},
	]

	c = _make_card(
		&"heavy_maul", "Heavy Maul", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		3, 7, 3, 1, "Chambered: -1 Cost."
	)
	c.chambered_cost_reduction = 1

	c = _make_card(
		&"dust_runners_dash", "Dust-Runner's Dash", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		0, 2, 3, 3, ""
	)


static func _register_forge_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"slag_plating", "Slag Plating", DuelTypes.Style.FORGE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 2. Salvage 5: Gain Shield 1 more."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "shield", "amount": 1, "min_scrap": 5},
	]

	c = _make_card(
		&"bellows_vent", "Bellows Vent", DuelTypes.Style.FORGE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Next Attack +1 Power. Salvage 4: Reforge 1 card from Scrap."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "buff_next_attack", "amount": 1},
		{"when": "on_play", "op": "reforge_from_scrap", "min_scrap": 4},
	]

	c = _make_card(
		&"ember_rivet", "Ember Rivet", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		0, 2, 2, 3, "Salvage 5: +1 Power."
	)
	c.grants_action = true
	c.salvage_threshold = 5
	c.salvage_bonus_power = 1

	c = _make_card(
		&"furnace_mend", "Furnace Mend", DuelTypes.Style.FORGE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 2. Reforge 1 card from Scrap. Overclock: +1 Shield."
	)
	c.grants_action = true
	c.overclock_shield_on_play = 1
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2, "add_overclock_shield": true},
		{"when": "on_play", "op": "reforge_from_scrap"},
	]

	c = _make_card(
		&"scrap_shrapnel", "Scrap Shrapnel", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "Salvage 6: +1 Power."
	)
	c.salvage_threshold = 6
	c.salvage_bonus_power = 1

	c = _make_card(
		&"quench_brace", "Quench Brace", DuelTypes.Style.FORGE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Gain Shield 2. Counter: +1 Guard and next Attack +1 Power."
	)
	c.grants_action = true
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_next_atk_bonus = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"temper_strike", "Temper Strike", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "On-Hit: Reforge 1 card from Scrap."
	)
	c.ops = [{"when": "on_hit", "op": "reforge_from_scrap"}]

	c = _make_card(
		&"cinder_cleave", "Cinder Cleave", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		1, 3, 2, 1, "Salvage 5: +1 Power."
	)
	c.grants_action = true
	c.salvage_threshold = 5
	c.salvage_bonus_power = 1

	c = _make_card(
		&"crucible_slam", "Crucible Slam", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Salvage 6: +1 Power. Overclock: +1 Power."
	)
	c.salvage_threshold = 6
	c.salvage_bonus_power = 1
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"molten_aegis", "Molten Aegis", DuelTypes.Style.FORGE, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 1, "Gain Shield 3. Salvage 6: Next Attack +2 Power."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 3},
		{"when": "on_play", "op": "buff_next_attack", "amount": 2, "min_scrap": 6},
	]

	c = _make_card(
		&"slag_hammer", "Slag Hammer", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "On-Hit: Gain Shield 1. Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 1}]

	c = _make_card(
		&"foundry_colossus", "Foundry Colossus", DuelTypes.Style.FORGE, DuelTypes.CardType.ATTACK,
		3, 7, 3, 1, "Sync [Brawl]: +1 Power. Salvage 8: +2 Power."
	)
	c.sync_style = DuelTypes.Style.BRAWL
	c.sync_bonus_power = 1
	c.salvage_threshold = 8
	c.salvage_bonus_power = 2


static func _register_pulse_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"tempo_spark", "Tempo Spark", DuelTypes.Style.PULSE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain 1 Pulse Charge. Momentum 1: Next Attack +1 Power."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "gain_charge", "amount": 1, "style": DuelTypes.Style.PULSE},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1, "min_momentum": 1},
	]

	c = _make_card(
		&"chrono_step", "Chrono Step", DuelTypes.Style.PULSE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 1. Momentum 2: Draw 1."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
		{"when": "on_play", "op": "draw", "amount": 1, "min_momentum": 2},
	]

	c = _make_card(
		&"tick_jab", "Tick Jab", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		0, 2, 2, 3, "Momentum 1: +1 Power."
	)
	c.grants_action = true
	c.momentum_threshold = 1
	c.momentum_bonus_power = 1

	c = _make_card(
		&"split_second", "Split Second", DuelTypes.Style.PULSE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Next Attack +1 Power. Momentum 1: +1 more."
	)
	c.grants_action = true
	c.ops = [
		{"when": "on_play", "op": "buff_next_attack", "amount": 1},
		{"when": "on_play", "op": "buff_next_attack", "amount": 1, "min_momentum": 1},
	]

	c = _make_card(
		&"phase_dart", "Phase Dart", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "On-Hit: Gain 1 Pulse Charge."
	)
	c.grants_action = true
	c.ops = [{"when": "on_hit", "op": "gain_charge", "amount": 1, "style": DuelTypes.Style.PULSE}]

	c = _make_card(
		&"rewind_ward", "Rewind Ward", DuelTypes.Style.PULSE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 1. Counter: Draw 1."
	)
	c.grants_action = true
	c.chamber_counter_draw = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"cadence_slash", "Cadence Slash", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		1, 3, 2, 2, "Momentum 1: +1 Power."
	)
	c.grants_action = true
	c.momentum_threshold = 1
	c.momentum_bonus_power = 1

	c = _make_card(
		&"rush_flurry", "Rush Flurry", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, "Momentum 2: +1 Power."
	)
	c.grants_action = true
	c.momentum_threshold = 2
	c.momentum_bonus_power = 1

	c = _make_card(
		&"overclock_surge", "Overclock Surge", DuelTypes.Style.PULSE, DuelTypes.CardType.TECHNIQUE,
		1, 0, 2, 1, "Draw 1. Next Attack +2 Power. Overclock: +1 more."
	)
	c.grants_action = true
	c.overclock_buff_per_stack = 1
	c.ops = [
		{"when": "on_play", "op": "draw", "amount": 1},
		{"when": "on_play", "op": "buff_next_attack", "amount": 2, "add_overclock_buff": true},
	]

	c = _make_card(
		&"pendulum_strike", "Pendulum Strike", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		1, 4, 3, 1, "Momentum 1: +1 Power. Overclock: +1 Power."
	)
	c.momentum_threshold = 1
	c.momentum_bonus_power = 1
	c.overclock_power_per_stack = 1

	c = _make_card(
		&"paradox_lunge", "Paradox Lunge", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		2, 5, 2, 1, "Sync [Shadow]: Chain. Momentum 2: +2 Power."
	)
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_grants_action = true
	c.momentum_threshold = 2
	c.momentum_bonus_power = 2

	c = _make_card(
		&"time_fracture", "Time Fracture", DuelTypes.Style.PULSE, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Momentum 2: +2 Power. On-Hit: Draw 1."
	)
	c.momentum_threshold = 2
	c.momentum_bonus_power = 2
	c.ops = [{"when": "on_hit", "op": "draw", "amount": 1}]


static func _register_tokens() -> void:
	var coin := _make_card(
		&"surge_cell", "Surge Cell", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 4, 1, "Ephemeral: Vanishes after use. Cannot Chamber."
	)
	coin.is_ephemeral = true
	coin.ops = [{"when": "on_play", "op": "gain_self_charge"}]

	# ---- TUTORIAL MINI-SET (7 simple tutorial-only cards, hidden from Deckbuilder/Codex) ----
	var t_spark := _make_card(
		&"tut_power_spark", "Power Spark", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Next Attack +1 Power."
	)
	t_spark.grants_action = true
	t_spark.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 1}]
	t_spark.is_tutorial_only = true
	t_spark.art_path = "res://assets/art/cards/arc_capacitor.png"

	var t_bolt := _make_card(
		&"tut_surge_bolt", "Surge Bolt", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 4, 2, 3, "Overclock: +2 Power."
	)
	t_bolt.overclock_power_per_stack = 2
	t_bolt.is_tutorial_only = true
	t_bolt.art_path = "res://assets/art/cards/volt_uppercut.png"

	var t_slam := _make_card(
		&"tut_hex_slam", "Hex Slam", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		3, 7, 3, 1, "Sync [Hex]: Costs 1 less Charge."
	)
	t_slam.sync_style = DuelTypes.Style.HEX
	t_slam.sync_cost_reduction = 1
	t_slam.is_tutorial_only = true
	t_slam.art_path = "res://assets/art/cards/core_slam.png"

	var t_ambush := _make_card(
		&"tut_ambush_blow", "Ambush Blow", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Chambered: +2 Power."
	)
	t_ambush.chambered_bonus_power = 2
	t_ambush.is_tutorial_only = true
	t_ambush.art_path = "res://assets/art/cards/haymaker.png"

	var t_guard := _make_card(
		&"tut_iron_shielding", "Iron Shielding", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 3, 3, 2, ""
	)
	t_guard.is_tutorial_only = true
	t_guard.art_path = "res://assets/art/cards/iron_stance.png"

	var t_strike := _make_card(
		&"tut_foundry_strike", "Foundry Strike", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, ""
	)
	t_strike.is_tutorial_only = true
	t_strike.art_path = "res://assets/art/cards/knuckle_check.png"

	var t_jab := _make_card(
		&"tut_quick_jab", "Quick Jab", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 2, 2, 1, ""
	)
	t_jab.grants_action = true
	t_jab.is_tutorial_only = true
	t_jab.art_path = "res://assets/art/cards/street_jab.png"


static func _register_heroes() -> void:
	var sera := HeroDef.new()
	sera.id = &"sera"
	sera.display_name = "Sera"
	sera.subtitle = "Foundry Enforcer"
	sera.primary_style = DuelTypes.Style.HEX
	sera.secondary_style = DuelTypes.Style.BRAWL
	sera.accent_color = Color("#38bdf8")
	sera.portrait_path = "res://assets/art/heroes/sera.png"
	sera.signature_id = &"piston_jab"
	sera.signature_name = "Piston Jab"
	sera.signature_cost = 2
	sera.signature_power = 3
	sera.signature_grants_action = false
	sera.signature_text = "Cost 2: 3 Power Attack (4 Power if you played another Attack this turn)."
	sera.archetype = "Midrange Bruiser"
	sera.difficulty = "Beginner-Friendly"
	sera.lore = "Former chief bailiff of the Ironworks Foundry, Sera forged her twin hydraulic gauntlets out of confiscated hex-cores after the Syndicate bought out the city council. She patrols the lower bridges alone, settling debts with bone-rattling precision and an unbreakable guard."
	sera.playstyle = "Chain a cheap opener into Piston Jab for a reliable 4-Power follow-up, then stack Overclock and Chamber payoffs to overwhelm rivals in Cycle 2. Excels at steady pressure, sturdy Shields, and punishing sloppy blocks."
	sera.starter_card_ids = [
		&"grudge_crusher",
		&"haymaker",
		&"guard_breaker",
		&"arc_capacitor",
		&"volt_uppercut",
		&"core_slam",
		&"iron_stance",
		&"scrap_toss",
		&"reactor_vent",
		&"concussive_hook",
		&"stitched_medkit",
		&"overdrive_meteor",
	]
	_heroes[sera.id] = sera

	var kade := HeroDef.new()
	kade.id = &"kade"
	kade.display_name = "Kade"
	kade.subtitle = "Nightwire Blade"
	kade.primary_style = DuelTypes.Style.SHADOW
	kade.secondary_style = DuelTypes.Style.CHEM
	kade.accent_color = Color("#9d4edd")
	kade.portrait_path = "res://assets/art/heroes/kade.png"
	kade.signature_id = &"flicker_cut"
	kade.signature_name = "Flicker Cut"
	kade.signature_cost = 2
	kade.signature_power = 1
	kade.signature_grants_action = true
	kade.signature_flicker_peek = false
	kade.signature_text = "⚡ Chain · Cost 2: 1 Power Attack. On-Hit: Next Attack +1 Power."
	kade.archetype = "Tempo Assassin"
	kade.difficulty = "Fast & Technical"
	kade.lore = "Raised in the rain-soaked cable alleys beneath the Spire, Kade learned to string razor-thin monowire across alleyways before he could read a ledger. Working as a ghost-blade for hire, he slips past heavy armor with toxic cuts and vanishes before the counter-swing lands."
	kade.playstyle = "Open with Flicker Cut (⚡ Chain) to force a block or buff your next strike, then string together 0-cost Chain attacks, Chem buffs, and Shadow Counters. Rewards tight Action sequencing and punishing opponents who tap out."
	kade.starter_card_ids = [
		&"monowire_slash",
		&"nerve_strike",
		&"mirage_riposte",
		&"chem_injector",
		&"venomed_twin_cut",
		&"shadow_step",
		&"throat_seeker",
		&"smoke_screen",
		&"toxin_surge",
		&"street_jab",
		&"neural_tap",
		&"quickdraw_lunge",
	]
	_heroes[kade.id] = kade

	var lyra := HeroDef.new()
	lyra.id = &"lyra"
	lyra.display_name = "Lyra"
	lyra.subtitle = "Spark Alchemist"
	lyra.primary_style = DuelTypes.Style.HEX
	lyra.secondary_style = DuelTypes.Style.CHEM
	lyra.accent_color = Color("#2ec4b6")
	lyra.portrait_path = "res://assets/art/heroes/lyra.png"
	lyra.signature_id = &"arcane_volley"
	lyra.signature_name = "Arcane Volley"
	lyra.signature_cost = 1
	lyra.signature_power = 1
	lyra.signature_grants_action = false
	lyra.signature_text = "Cost 1: 1 Power Attack (+1 Power if you Channeled this turn, max 2 Power)."
	lyra.archetype = "Combo Alchemist"
	lyra.difficulty = "Setup & Scaling"
	lyra.lore = "Expelled from the High Conservatory for weaponizing volatile aether-distillates, Lyra turned an abandoned condenser tower into her private lab. Every vial she cracks feeds her Spell-Weave coils, turning quiet setup turns into blinding arcane barrages."
	lyra.playstyle = "Weave Techniques and high-Charge Channels to activate Spell-Weave and supercharge your Hex/Chem payoffs. Chip consistently with Arcane Volley while stacking Overclocked bombs like Singularity Cannon for lethal Cycle 2 bursts."
	lyra.starter_card_ids = [
		&"spark_bolt",
		&"volatile_flask",
		&"catalyst_surge",
		&"aether_siphon",
		&"prism_barrier",
		&"venom_flask",
		&"coil_overcharge",
		&"shimmer_burst",
		&"static_recoil",
		&"plasma_barrage",
		&"neuro_solvent",
		&"singularity_cannon",
	]
	_heroes[lyra.id] = lyra

	var vane := HeroDef.new()
	vane.id = &"vane"
	vane.display_name = "Vane"
	vane.subtitle = "Pit Sovereign"
	vane.primary_style = DuelTypes.Style.BRAWL
	vane.secondary_style = DuelTypes.Style.SHADOW
	vane.accent_color = Color("#f97316")
	vane.portrait_path = "res://assets/art/heroes/vane.png"
	vane.signature_id = &"grudge_hook"
	vane.signature_name = "Grudge Hook"
	vane.signature_cost = 2
	vane.signature_power = 3
	vane.signature_grants_action = false
	vane.signature_text = "Cost 2: 3 Power Attack (Revenge: 4 Power)."
	vane.archetype = "Revenge Brawler"
	vane.difficulty = "High-Risk Aggro"
	vane.lore = "Undefeated champion of the Ashpit underground rings, Vane refuses to wear hex-plating—believing a scar is the best fuel for a knockout. When rivals draw first blood, he grins, bites down, and swings back twice as hard."
	vane.playstyle = "Treat your HP as a weapon: intentionally let small hits through to ignite Revenge, unlocking 4-Power Grudge Hooks and devastating Brawl haymakers. Pairs brutal raw Power with sneaky Shadow disruption."
	vane.starter_card_ids = [
		&"sucker_punch",
		&"bloodied_knuckles",
		&"pit_clinch",
		&"blackout_slam",
		&"counter_grapple",
		&"adrenaline_spike",
		&"shadow_feint",
		&"jawbreaker",
		&"ambush_garrote",
		&"smuggler_cache",
		&"cinder_uppercut",
		&"kingmaker_blow",
	]
	_heroes[vane.id] = vane

	var vex := HeroDef.new()
	vex.id = &"vex"
	vex.display_name = "Vex"
	vex.subtitle = "The Nullifier"
	vex.primary_style = DuelTypes.Style.NULL_STYLE
	vex.secondary_style = DuelTypes.Style.HEX
	vex.accent_color = Color("#ef4444")
	vex.portrait_path = "res://assets/art/heroes/vex.png"
	vex.signature_id = &"static_verdict"
	vex.signature_name = "Static Verdict"
	vex.signature_cost = 2
	vex.signature_power = 2
	vex.signature_grants_action = false
	vex.signature_text = "Cost 2: 2 Power Attack. On-Hit: Permanently +1 Power this match (max +2)."
	vex.archetype = "Lockdown Control"
	vex.difficulty = "Disruption & Scaling"
	vex.lore = "Once the Syndicate's lead signal-warden, Vex survived a catastrophic dead-zone collapse that burned static into his nervous system. Now he hunts rogue channelers with Faraday pylons and EMP fields, silencing combos before they can spark."
	vex.playstyle = "Land early Static Verdict hits to permanently ramp your Signature up to 4 Power, while taxing rival cards, flushing Chambers, and draining Shields with Null disruption. Dominates long games and punishes greedy combo decks."
	vex.starter_card_ids = [
		&"faraday_wall",
		&"signal_jam",
		&"static_intercept",
		&"system_purge",
		&"dead_zone_sweep",
		&"null_field_brace",
		&"feedback_loop",
		&"blackout_pylon",
		&"emp_lockdown",
		&"kill_switch",
		&"zero_state_collapse",
		&"prism_lash",
	]
	_heroes[vex.id] = vex

	var orin := HeroDef.new()
	orin.id = &"orin"
	orin.display_name = "Orin"
	orin.subtitle = "The Scrapsmith"
	orin.primary_style = DuelTypes.Style.FORGE
	orin.secondary_style = DuelTypes.Style.BRAWL
	orin.accent_color = Color("#eab308")
	orin.portrait_path = "res://assets/art/heroes/orin.png"
	orin.signature_id = &"anvil_breaker"
	orin.signature_name = "Anvil Breaker"
	orin.signature_cost = 2
	orin.signature_power = 3
	orin.signature_grants_action = false
	orin.signature_text = "Cost 2: 3 Power Attack (Salvage 7: 4 Power)."
	orin.archetype = "Scrapyard Engine"
	orin.difficulty = "Attrition & Value"
	orin.lore = "Master smith of the Undercity Furnace, Orin salvages shattered hex-plating and spent shells straight off the duel floor. Nothing stays broken in his workshop—every card he burns to block comes back hotter, heavier, and Overclocked."
	orin.playstyle = "Block aggressively early to fill your Scrap pile and unlock Salvage thresholds, then Reforge your best threats back into your Deck with +1 Overclock. Once Salvage 6 comes online, Anvil Breaker and Brawl haymakers crush rivals in Cycle 2."
	orin.starter_card_ids = [
		&"slag_plating",
		&"bellows_vent",
		&"ember_rivet",
		&"furnace_mend",
		&"temper_strike",
		&"cinder_cleave",
		&"crucible_slam",
		&"slag_hammer",
		&"foundry_colossus",
		&"iron_stance",
		&"grudge_crusher",
		&"haymaker",
	]
	_heroes[orin.id] = orin

	var nyx := HeroDef.new()
	nyx.id = &"nyx"
	nyx.display_name = "Nyx"
	nyx.subtitle = "Clockwork Broker"
	nyx.primary_style = DuelTypes.Style.PULSE
	nyx.secondary_style = DuelTypes.Style.SHADOW
	nyx.accent_color = Color("#ec4899")
	nyx.portrait_path = "res://assets/art/heroes/nyx.png"
	nyx.signature_id = &"chrono_snap"
	nyx.signature_name = "Chrono Snap"
	nyx.signature_cost = 2
	nyx.signature_power = 2
	nyx.signature_grants_action = false
	nyx.signature_text = "Cost 2: 2 Power Attack (Momentum 3: 4 Power)."
	nyx.archetype = "Storm Combo"
	nyx.difficulty = "Combo & Sequencing"
	nyx.lore = "A velvet-tongued chronomancer who deals in stolen seconds across the Spire's black markets, Nyx bends turn cadence to her will. She spends quiet turns stacking her deck's bottom layer, then cashes in a flurry of chained strikes before rivals can react."
	nyx.playstyle = "Link 0-cost Chain openers and Pulse cantrips to ignite Momentum bonuses, then finish with Chrono Snap and high-impact Momentum payoffs. Rewards careful deck-stacking and explosive multi-card turns."
	nyx.starter_card_ids = [
		&"tempo_spark",
		&"chrono_step",
		&"tick_jab",
		&"split_second",
		&"phase_dart",
		&"cadence_slash",
		&"rush_flurry",
		&"pendulum_strike",
		&"time_fracture",
		&"monowire_slash",
		&"quickdraw_lunge",
		&"wire_snare",
	]
	_heroes[nyx.id] = nyx

	for hkey: Variant in _heroes.keys():
		var hd: HeroDef = _heroes[hkey] as HeroDef
		if hd != null:
			var sig_art_path: String = "res://assets/art/signatures/%s.png" % String(hd.signature_id)
			if ResourceLoader.exists(sig_art_path) or FileAccess.file_exists(sig_art_path):
				hd.signature_art_path = sig_art_path
