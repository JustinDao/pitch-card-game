class_name PlayerState
extends RefCounted

var idx: int = 0
var hero: HeroDef
var hp: int = DuelTypes.STARTING_HP
var max_hp: int = DuelTypes.STARTING_HP
var shield: int = 0

# Zones (Deck index 0 = TOP of deck, back = BOTTOM of deck)
var deck: Array[CardInstance] = []
var hand: Array[CardInstance] = []
var chamber: CardInstance = null
var channel_zone: Array[CardInstance] = []
var limbo: Array[CardInstance] = []
var scrap: Array[CardInstance] = []
var exiled: Array[CardInstance] = []

# Turn state
var actions_remaining: int = 1
var charge_pips: Array[DuelTypes.Style] = []
var channeled_styles_this_turn: Array[DuelTypes.Style] = []
var undoable_channels: Array[Dictionary] = []
var signature_used_this_turn: bool = false
var signature_bonus_power: int = 0 # Permanent match-long Signature power ramp (e.g. Vex Static Verdict)
var signature_tax_this_turn: int = 0
var pending_signature_tax: int = 0
var first_attack_tax_this_turn: int = 0
var pending_first_attack_tax: int = 0
var pending_random_discards: int = 0
var attacks_played_this_turn: int = 0
var techniques_played_this_turn: int = 0
var cards_played_this_turn: int = 0
var cards_channeled_this_turn: int = 0
var took_hp_damage_since_last_turn: bool = false
var next_attack_bonus_power: int = 0
var pending_next_attack_bonus_power: int = 0

# Cycle tracking: UIDs currently known to sit at the bottom of `deck` in order (owner private view)
var known_bottom_uids: Array[int] = []
# Public section tracking for opponent view: ordered batches with intra-batch card order hidden!
var public_channel_batches: Array[Dictionary] = []


func _init(p_idx: int, p_hero: HeroDef, p_deck: Array[CardInstance]) -> void:
	idx = p_idx
	hero = p_hero
	hp = DuelTypes.STARTING_HP
	max_hp = DuelTypes.STARTING_HP
	deck = p_deck
	for c: CardInstance in deck:
		c.zone = DuelTypes.Zone.DECK


func total_charge() -> int:
	return charge_pips.size()


func count_style_charge(style: DuelTypes.Style) -> int:
	var n: int = 0
	for s: DuelTypes.Style in charge_pips:
		if s == style or s == DuelTypes.Style.WILD:
			n += 1
	return n


func has_sync_available(style: DuelTypes.Style, base_cost: int) -> bool:
	if style == DuelTypes.Style.COMMON:
		return false
	if base_cost > 0:
		return count_style_charge(style) > 0
	return channeled_styles_this_turn.has(style) or channeled_styles_this_turn.has(DuelTypes.Style.WILD) or count_style_charge(style) > 0


func get_signature_cost() -> int:
	return hero.signature_cost + signature_tax_this_turn


func find_in_hand(card_uid: int) -> CardInstance:
	for c: CardInstance in hand:
		if c.uid == card_uid:
			return c
	return null


func find_in_channel(card_uid: int) -> CardInstance:
	for c: CardInstance in channel_zone:
		if c.uid == card_uid:
			return c
	return null


func unknown_top_deck_count() -> int:
	return maxi(0, deck.size() - known_bottom_uids.size())


func get_known_bottom_cards() -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	var start_idx: int = maxi(0, deck.size() - known_bottom_uids.size())
	for i: int in range(start_idx, deck.size()):
		result.append(deck[i])
	return result


func public_stacked_bottom_count() -> int:
	var n: int = 0
	for b: Dictionary in public_channel_batches:
		var slots: Array = b.get("slot_uids", [])
		n += slots.size()
	return n


func public_unknown_top_deck_count() -> int:
	return maxi(0, deck.size() - public_stacked_bottom_count())
