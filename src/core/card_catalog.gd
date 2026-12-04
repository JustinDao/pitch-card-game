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
	var deck: Array[CardInstance] = []
	if hero == null:
		return deck
	var next_uid: int = start_uid
	for cid: StringName in hero.starter_card_ids:
		var cdef: CardDef = get_card_def(cid)
		if cdef == null:
			push_error("Missing card_id in starter deck: %s" % String(cid))
			continue
		for _copy: int in range(DuelTypes.COPY_LIMIT):
			deck.append(CardInstance.new(next_uid, cdef, owner_idx))
			next_uid += 1
	return deck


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
	var candidate_art: String = "res://assets/art/cards/%s.png" % String(id)
	if ResourceLoader.exists(candidate_art) or FileAccess.file_exists(candidate_art):
		c.art_path = candidate_art
	_cards[id] = c
	return c


static func _register_sera_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"knuckle_check", "Knuckle Check", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Sync [Hex]: +1 Power. On-Hit: Gain Shield 1."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_bonus_power = 1
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 1}]

	c = _make_card(
		&"haymaker", "Haymaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

	c = _make_card(
		&"guard_breaker", "Guard Breaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 7, 3, 1, "Sync [Hex]: Ignores Shield.\nOn-Hit: Flush enemy Chamber."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_unpreventable = true
	c.ops = [{"when": "on_hit", "op": "flush_enemy_chamber"}]

	c = _make_card(
		&"arc_capacitor", "Arc Capacitor", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Next Attack +2 Power.\nOverclock: +1 more (max +4)."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 2, "add_overclock_buff": true}]

	c = _make_card(
		&"volt_uppercut", "Volt Uppercut", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"core_slam", "Core Slam", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		3, 8, 3, 1, "Sync [Hex]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.HEX
	c.sync_cost_reduction = 1

	c = _make_card(
		&"iron_stance", "Iron Stance", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 3.\nCounter: Deal 2 dmg."
	)
	c.chamber_counter_damage = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 3}]

	c = _make_card(
		&"scrap_toss", "Scrap Toss", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "Sync [Brawl]: +2 Power."
	)
	c.sync_style = DuelTypes.Style.BRAWL
	c.sync_bonus_power = 2

	c = _make_card(
		&"reactor_vent", "Reactor Vent", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain +1 Hex Charge & Shield 1.\nOverclock: +2 Shield."
	)
	c.overclock_shield_on_play = 2
	c.ops = [
		{"when": "on_play", "op": "gain_charge", "style": DuelTypes.Style.HEX, "amount": 1},
		{"when": "on_play", "op": "shield", "amount": 1},
	]

	c = _make_card(
		&"concussive_hook", "Concussive Hook", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 5, 3, 1, "On-Hit: Enemy Signature costs +1 next turn."
	)
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"kinetic_brace", "Kinetic Brace", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Gain Shield 2."
	)
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"overdrive_meteor", "Overdrive Meteor", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Overclock: +3 Power."
	)
	c.overclock_power_per_stack = 3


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
		1, 3, 3, 1, "On-Hit: Enemy discards 1 random card next turn."
	)
	c.ops = [{"when": "on_hit", "op": "queue_enemy_discard", "amount": 1}]

	c = _make_card(
		&"mirage_riposte", "Mirage Riposte", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 3.\nCounter: +1 Guard, 2 dmg."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_damage = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 3}]

	c = _make_card(
		&"chem_injector", "Chem-Injector", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain +1 Chem Charge.\nOverclock: Next Attack +2 Power."
	)
	c.overclock_next_attack_bonus = 2
	c.ops = [{"when": "on_play", "op": "gain_charge", "style": DuelTypes.Style.CHEM, "amount": 1, "apply_overclock_attack_bonus": true}]

	c = _make_card(
		&"venomed_twin_cut", "Venomed Twin-Cut", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 3, 2, 2, "On-Hit: 1 bonus Chem dmg.\nOverclock: +2 Power."
	)
	c.overclock_power_per_stack = 2
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 1}]

	c = _make_card(
		&"shadow_step", "Shadow Step", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 2, 2, "Chambered: Gain Shield 2."
	)
	c.chambered_shield = 2

	c = _make_card(
		&"throat_seeker", "Throat Seeker", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "On-Hit: Deal 2 bonus dmg if enemy <= 12 HP."
	)
	c.ops = [{"when": "on_hit", "op": "bonus_damage", "amount": 2, "max_enemy_hp": 12}]

	c = _make_card(
		&"smoke_screen", "Smoke Screen", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 2, "Gain Shield 2.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"toxin_surge", "Toxin Surge", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Sync [Chem]: +2 Power. Overclock: +2 Power."
	)
	c.sync_style = DuelTypes.Style.CHEM
	c.sync_bonus_power = 2
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"quickdraw_lunge", "Quickdraw Lunge", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		1, 5, 3, 1, "Clean precision strike."
	)

	c = _make_card(
		&"neural_tap", "Neural Tap", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		2, 0, 2, 2, "Draw 2 cards."
	)
	c.ops = [{"when": "on_play", "op": "draw", "amount": 2}]

	c = _make_card(
		&"execution_wire", "Execution Wire", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 7, 3, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2


static func _register_lyra_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"spark_bolt", "Spark Bolt", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Spell-Weave: +2 Power if you played a Technique this turn."
	)
	c.bonus_power_if_technique_played = 2

	c = _make_card(
		&"volatile_flask", "Volatile Flask", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"catalyst_surge", "Catalyst Surge", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain +1 Chem Charge.\nOverclock: Draw 1 card."
	)
	c.overclock_draw_on_play = 1
	c.ops = [{"when": "on_play", "op": "gain_charge", "style": DuelTypes.Style.CHEM, "amount": 1}]

	c = _make_card(
		&"aether_siphon", "Aether Siphon", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 4, 3, 1, "On-Hit: Draw 1 card."
	)
	c.ops = [{"when": "on_hit", "op": "draw", "amount": 1}]

	c = _make_card(
		&"prism_barrier", "Prism Barrier", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		1, 0, 3, 1, "Gain Shield 2 and draw 1 card."
	)
	c.ops = [
		{"when": "on_play", "op": "shield", "amount": 2},
		{"when": "on_play", "op": "draw", "amount": 1},
	]

	c = _make_card(
		&"acid_arc", "Acid Arc", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		1, 4, 3, 1, "On-Hit: Deal 1 bonus Chem dmg."
	)
	c.ops = [
		{"when": "on_hit", "op": "bonus_damage", "amount": 1},
	]

	c = _make_card(
		&"coil_overcharge", "Coil Overcharge", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain +1 Hex Charge.\nOverclock: Gain Shield 2."
	)
	c.overclock_shield_on_play = 2
	c.ops = [{"when": "on_play", "op": "gain_charge", "style": DuelTypes.Style.HEX, "amount": 1}]

	c = _make_card(
		&"shimmer_burst", "Shimmer Burst", DuelTypes.Style.CHEM, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Restore 2 HP & Next Attack +2 Power.\nOverclock: +1 Power."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [
		{"when": "on_play", "op": "heal", "amount": 2},
		{"when": "on_play", "op": "buff_next_attack", "amount": 2, "add_overclock_buff": true},
	]

	c = _make_card(
		&"static_recoil", "Static Recoil", DuelTypes.Style.HEX, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: Deal 2 dmg."
	)
	c.chamber_counter_damage = 2
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"plasma_barrage", "Plasma Barrage", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		2, 6, 2, 2, "Spell-Weave: +2 Power.\nOverclock: +2 Power."
	)
	c.bonus_power_if_technique_played = 2
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"neuro_solvent", "Neuro-Solvent", DuelTypes.Style.CHEM, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "On-Hit: Enemy Signature costs +1.\nOverclock: +2 Power."
	)
	c.overclock_power_per_stack = 2
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"singularity_cannon", "Singularity Cannon", DuelTypes.Style.HEX, DuelTypes.CardType.ATTACK,
		3, 8, 3, 1, "Sync [Chem]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.CHEM
	c.sync_cost_reduction = 1


static func _register_vane_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"sucker_punch", "Sucker Punch", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Chambered: +2 Power."
	)
	c.chambered_bonus_power = 2

	c = _make_card(
		&"bloodied_knuckles", "Bloodied Knuckles", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "Revenge: +1 Power if hurt last turn."
	)
	c.bonus_power_if_damaged_last_turn = 1

	c = _make_card(
		&"pit_clinch", "Pit Clinch", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 4, 3, 1, "On-Hit: Gain Shield 2."
	)
	c.ops = [{"when": "on_hit", "op": "shield", "amount": 2}]

	c = _make_card(
		&"blackout_slam", "Blackout Slam", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 7, 3, 1, "On-Hit: Scrap face-down card in enemy Chamber."
	)
	c.ops = [{"when": "on_hit", "op": "scrap_enemy_chamber"}]

	c = _make_card(
		&"counter_grapple", "Counter-Grapple", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: Flush enemy Chamber & 1 dmg."
	)
	c.chamber_counter_flush_chamber = true
	c.chamber_counter_damage = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"adrenaline_spike", "Adrenaline Spike", DuelTypes.Style.BRAWL, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Next Attack +2 Power.\nOverclock: +1 more (max +4)."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "buff_next_attack", "amount": 2, "add_overclock_buff": true}]

	c = _make_card(
		&"shadow_feint", "Shadow Feint", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Gain Shield 2.\nCounter: +1 Guard, 1 dmg."
	)
	c.chamber_counter_extra_guard = 1
	c.chamber_counter_damage = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"jawbreaker", "Jawbreaker", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		1, 4, 2, 2, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"ambush_garrote", "Ambush Garrote", DuelTypes.Style.SHADOW, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Chambered: -1 Cost.\nOverclock: +2 Power."
	)
	c.chambered_cost_reduction = 1
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"ring_control", "Ring Control", DuelTypes.Style.SHADOW, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Flush enemy Chamber & gain Shield 2."
	)
	c.ops = [
		{"when": "on_play", "op": "flush_enemy_chamber"},
		{"when": "on_play", "op": "shield", "amount": 2},
	]

	c = _make_card(
		&"vendetta_lariat", "Vendetta Lariat", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Revenge: +2 Power.\nOverclock: +2 Power."
	)
	c.bonus_power_if_damaged_last_turn = 2
	c.overclock_power_per_stack = 2

	c = _make_card(
		&"kingmaker_blow", "Kingmaker Blow", DuelTypes.Style.BRAWL, DuelTypes.CardType.ATTACK,
		3, 8, 3, 1, "Sync [Shadow]: Costs 1 less Charge."
	)
	c.sync_style = DuelTypes.Style.SHADOW
	c.sync_cost_reduction = 1


static func _register_common_cards() -> void:
	var c: CardDef

	c = _make_card(
		&"street_jab", "Street Jab", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		0, 3, 3, 1, "On-Hit: Your next Attack this turn gets +1 Power."
	)
	c.ops = [{"when": "on_hit", "op": "buff_next_attack", "amount": 1}]

	c = _make_card(
		&"emp_scrambler", "EMP Scrambler", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Strip enemy Shield & gain Shield 2.\nOverclock: Draw 1 card."
	)
	c.overclock_draw_on_play = 1
	c.ops = [
		{"when": "on_play", "op": "strip_enemy_shield"},
		{"when": "on_play", "op": "shield", "amount": 2},
	]

	c = _make_card(
		&"stitched_medkit", "Stitched Med-Kit", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 2, 2, "Restore 3 HP.\nOverclock: +1 HP per stack."
	)
	c.overclock_buff_per_stack = 1
	c.ops = [{"when": "on_play", "op": "heal", "amount": 3, "add_overclock_buff": true}]

	c = _make_card(
		&"scrap_buckler", "Scrap Buckler", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Gain Shield 2.\nCounter: +1 Guard."
	)
	c.chamber_counter_extra_guard = 1
	c.ops = [{"when": "on_play", "op": "shield", "amount": 2}]

	c = _make_card(
		&"smuggler_cache", "Smuggler's Cache", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		2, 0, 2, 2, "Draw 2 cards."
	)
	c.ops = [{"when": "on_play", "op": "draw", "amount": 2}]

	c = _make_card(
		&"cheap_shot", "Cheap Shot", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		1, 4, 3, 1, "On-Hit: Enemy Signature costs +1 next turn."
	)
	c.ops = [{"when": "on_hit", "op": "tax_enemy_signature", "amount": 1}]

	c = _make_card(
		&"mercenary_cleaver", "Mercenary Cleaver", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		2, 6, 3, 1, "Chambered: +1 Power."
	)
	c.chambered_bonus_power = 1

	c = _make_card(
		&"unstable_core", "Unstable Core", DuelTypes.Style.COMMON, DuelTypes.CardType.ATTACK,
		2, 5, 2, 2, "Overclock: +2 Power."
	)
	c.overclock_power_per_stack = 2


static func _register_tokens() -> void:
	var coin := _make_card(
		&"surge_cell", "Surge Cell", DuelTypes.Style.COMMON, DuelTypes.CardType.TECHNIQUE,
		0, 0, 3, 1, "Ephemeral: +1 Common Charge, then vanishes. Cannot Chamber."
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
	sera.signature_text = "Cost 2 (1/turn): 3 Power Attack (4 Power if you played another Attack this turn)."
	sera.starter_card_ids = [
		&"knuckle_check",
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
	kade.signature_text = "Cost 1 (1/turn): 1 Power Attack (Ignores Shield). On-Hit: Peek top of Deck; may Channel to bottom (triggers Overclock)."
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
		&"execution_wire",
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
	lyra.signature_text = "Cost 1 (1/turn): 1 Power Attack (+1 Power per card Channeled this turn, up to 3 Power)."
	lyra.starter_card_ids = [
		&"spark_bolt",
		&"volatile_flask",
		&"catalyst_surge",
		&"aether_siphon",
		&"prism_barrier",
		&"acid_arc",
		&"coil_overcharge",
		&"shimmer_burst",
		&"emp_scrambler",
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
		&"vendetta_lariat",
		&"kingmaker_blow",
	]
	_heroes[vane.id] = vane
	for hkey: Variant in _heroes.keys():
		var hd: HeroDef = _heroes[hkey] as HeroDef
		if hd != null:
			var sig_art_path: String = "res://assets/art/signatures/%s.png" % String(hd.signature_id)
			if ResourceLoader.exists(sig_art_path) or FileAccess.file_exists(sig_art_path):
				hd.signature_art_path = sig_art_path
