class_name CardInstance
extends RefCounted

var uid: int = 0
var def: CardDef
var owner_idx: int = 0
var zone: DuelTypes.Zone = DuelTypes.Zone.DECK
var overclock_stacks: int = 0
var has_been_channeled: bool = false


func _init(p_uid: int, p_def: CardDef, p_owner_idx: int) -> void:
	uid = p_uid
	def = p_def
	owner_idx = p_owner_idx
	zone = DuelTypes.Zone.DECK


func get_base_cost() -> int:
	if overclock_stacks > 0 and def.overclock_zero_cost:
		return 0
	return def.cost


func get_effective_cost(has_matching_sync_charge: bool, from_chamber: bool = false) -> int:
	var c: int = get_base_cost()
	if def.sync_cost_reduction > 0 and has_matching_sync_charge:
		c = maxi(0, c - def.sync_cost_reduction)
	if from_chamber and def.chambered_cost_reduction > 0:
		c = maxi(0, c - def.chambered_cost_reduction)
	return c


func get_base_power() -> int:
	if def.card_type != DuelTypes.CardType.ATTACK:
		return 0
	return def.power + (overclock_stacks * def.overclock_power_per_stack)


func get_effective_guard(from_chamber: bool) -> int:
	var g: int = def.guard
	if from_chamber and def.chamber_counter_extra_guard > 0:
		g += def.chamber_counter_extra_guard
	return g


func apply_overclock() -> bool:
	if not def.has_overclock():
		return false
	if overclock_stacks >= DuelTypes.MAX_OVERCLOCK_STACKS:
		return false
	overclock_stacks += 1
	return true


func get_title_with_overclock() -> String:
	if overclock_stacks <= 0:
		return def.display_name
	return "%s [+%d OC]" % [def.display_name, overclock_stacks]
