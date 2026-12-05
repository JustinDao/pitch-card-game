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
	_register_expansion_cards()
	_register_common_cards()
	_register_tokens()
	_register_heroes()


static func get_all_deck_cards() -> Array[CardDef]:
	ensure_initialized()
	var result: Array[CardDef] = []
	for k: Variant in _cards.keys():
		var c: CardDef = _cards[k] as CardDef
		if c != null and not c.is_ephemeral:
			result.append(c)
	return result


static func is_card_legal_for_hero(hero: HeroDef, card_def: CardDef) -> bool:
	if hero == null or card_def == null or card_def.is_ephemeral:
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
		2, 5, 3, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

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
		1, 2, 2, 3, "Overclock: +2 Power."
	)
	c.grants_action = true
	c.overclock_power_per_stack = 2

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
		0, 3, 3, 1, "Sync [Shadow]: +2 Power."
	)
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_bonus_power = 2

	c = _make_card(
		&"nerve_strike", "Nerve Strike", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 1, "On-Hit: Enemy discards 1 random card next turn."
	)
	c.grants_action = true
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
		0, 0, 2, 3, "Gain Shield 1.\nCounter: +1 Guard."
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
		1, 4, 2, 1, "Fast precision strike."
	)
	c.grants_action = true

	c = _make_card(
		&"neural_tap", "Neural Tap", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		2, 0, 2, 2, "Draw 2 cards."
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
		0, 2, 2, 1, "Revenge: +2 Power if hurt last turn."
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
		0, 0, 2, 1, "Gain Shield 1.\nCounter: +1 Guard & Flush Chamber."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_flush_chamber = true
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
		1, 2, 2, 3, "Overclock: +2 Power."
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
		0, 2, 2, 1, "On-Hit: Your next Attack this turn gets +1 Power."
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
		0, 0, 3, 1, "Gain Shield 1.\nEnemy's first Attack next turn costs +1 Charge."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 1},
		{"when": "on_play", "op": "tax_enemy_attack", "amount": 1},
	]

	c = _make_card(
		&"static_intercept", "Static Intercept", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 1.\nCounter: +1 Guard & Draw 1 card."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_draw = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 1}]

	c = _make_card(
		&"system_purge", "System Purge", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Gain Shield 2 & Reclaim 1 card from Scrap to bottom of Deck."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "reclaim_scrap", "amount": 1},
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
		2, 4, 3, 2, "Gain Shield 2.\nOverclock: +1 Power & +1 Shield."
	)
	c.overclock_power_per_stack = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2, "add_overclock_shield": true, "overclock_shield_per_stack": 1}]

	c = _make_card(
		&"kill_switch", "Kill-Switch", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		2, 4, 3, 1, "On-Hit: Enemy discards 1 random card next turn."
	)
	c.ops = [{"when": "on_hit", "op": "queue_enemy_discard", "amount": 1}]

	c = _make_card(
		&"zero_state_collapse", "Zero-State Collapse", DuelTypes.Style.NULL_STYLE, DuelTypes.CardType.ATTACK,
		3, 5, 3, 1, "Sync [Null]: Costs 1 less Charge.\nOn-Hit: Scrap top 2 cards of enemy Deck."
	)
	c.sync_style = DuelTypes.Style.NULL_STYLE
	c.sync_cost_reduction = 1
	c.ops = [{"when": "on_hit", "op": "mill_enemy_deck", "amount": 2}]


static func _register_expansion_cards() -> void:
	var c: CardDef

	# HEX (+2)
	c = _make_card(
		&"prism_lash", "Prism Lash", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		1, 3, 3, 1, "Sync [Hex]: Gain Shield 1."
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
		1, 2, 2, 2, "Revenge: +2 Power if hurt last turn."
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
		&"phantom_step", "Phantom Step", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 3, "Next Attack +1 Power.\nCounter: Draw 1 card."
	)
	c.chamber_counter_draw = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 1}]

	c = _make_card(
		&"wire_snare", "Wire Snare", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2. Enemy's first Attack next turn costs +1.\nCounter: Flush enemy Chamber."
	)
	c.chamber_counter_flush_chamber = true
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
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
		0, 3, 2, 1, "On-Hit: 1 bonus Chem dmg."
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
		0, 2, 3, 3, "Swift scrapyard opening strike."
	)


static func _register_tokens() -> void:
	var coin := _make_card(
		&"surge_cell", "Surge Cell", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 4, 1, "Ephemeral: +1 Common Charge, then vanishes. Cannot Chamber."
	)
	coin.is_ephemeral = true
	coin.ops = [{"when": "on_play", "op": "gain_self_charge"}]


static func _register_heroes() -> void:
	var sera := HeroDef.new()
	sera.id = &"sera"
	sera.display_name = "Sera"
	sera.subtitle = "Foundry Enforcer"
	sera.primary_style = DuelTypes.Style.HEX
	sera.secondary_style = DuelTypes.Style.BRAWL
	sera.accent_color = Color("#e07a2f")
	sera.portrait_path = "res://assets/art/heroes/sera.png"
	sera.signature_id = &"piston_jab"
	sera.signature_name = "Piston Jab"
	sera.signature_cost = 2
	sera.signature_power = 3
	sera.signature_grants_action = false
	sera.signature_text = "Cost 2 (1/turn): 3 Power Attack (4 Power if you played another Attack this turn)."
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
	kade.signature_cost = 1
	kade.signature_power = 1
	kade.signature_grants_action = true
	kade.signature_flicker_peek = false
	kade.signature_text = "⚡ +1 Action · Cost 1 (1/turn): 1 Power Attack. On-Hit: Next Attack +1 Power."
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
	lyra.signature_text = "Cost 1 (1/turn): 1 Power Attack (+1 Power if you Channeled this turn, max 2 Power)."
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
	vane.accent_color = Color("#e11d48")
	vane.portrait_path = "res://assets/art/heroes/vane.png"
	vane.signature_id = &"grudge_hook"
	vane.signature_name = "Grudge Hook"
	vane.signature_cost = 2
	vane.signature_power = 3
	vane.signature_grants_action = false
	vane.signature_text = "Cost 2 (1/turn): 3 Power Attack (Revenge: 4 Power if you took HP damage last turn)."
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
	vex.signature_text = "Cost 2 (1/turn): 2 Power Attack. On-Hit: Permanently +1 Power this match (max +2)."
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

	for hkey: Variant in _heroes.keys():
		var hd: HeroDef = _heroes[hkey] as HeroDef
		if hd != null:
			var sig_art_path: String = "res://assets/art/signatures/%s.png" % String(hd.signature_id)
			if ResourceLoader.exists(sig_art_path) or FileAccess.file_exists(sig_art_path):
				hd.signature_art_path = sig_art_path
