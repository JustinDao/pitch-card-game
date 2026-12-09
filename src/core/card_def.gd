class_name CardDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var style: DuelTypes.Style = DuelTypes.Style.COMMON
@export var card_type: DuelTypes.CardType = DuelTypes.CardType.ATTACK
@export var cost: int = 0
@export var power: int = 0
@export var guard: int = 2
@export var charge: int = 1
@export_multiline var rules_text: String = ""
@export var art_path: String = ""
@export var is_ephemeral: bool = false
@export var is_tutorial_only: bool = false
@export var grants_action: bool = false
@export var sync_grants_action: bool = false
@export var on_hit_grants_action: bool = false

# Declarative mechanic properties for the single effect interpreter
@export var sync_style: DuelTypes.Style = DuelTypes.Style.COMMON
@export var sync_cost_reduction: int = 0
@export var sync_bonus_power: int = 0
@export var sync_unpreventable: bool = false

@export var overclock_power_per_stack: int = 0
@export var overclock_buff_per_stack: int = 0
@export var overclock_zero_cost: bool = false
@export var overclock_next_attack_bonus: int = 0
@export var overclock_draw_on_play: int = 0
@export var overclock_shield_on_play: int = 0

@export var bonus_power_if_technique_played: int = 0
@export var bonus_power_if_damaged_last_turn: int = 0
@export var salvage_threshold: int = 0
@export var salvage_bonus_power: int = 0
@export var momentum_threshold: int = 0
@export var momentum_bonus_power: int = 0
@export var bonus_power_if_enemy_wall: int = 0

@export var chambered_bonus_power: int = 0
@export var chambered_cost_reduction: int = 0
@export var chambered_low_hp_threshold: int = 0
@export var chambered_draw: int = 0
@export var chambered_shield: int = 0

@export var chamber_counter_damage: int = 0
@export var chamber_counter_draw: int = 0
@export var chamber_counter_extra_guard: int = 0
@export var chamber_counter_flush_chamber: bool = false
@export var chamber_counter_next_atk_bonus: int = 0
@export var chamber_counter_tax_sig: int = 0

# Ordered list of Dictionary operations: {"op": "shield", "amount": 2, "when": "on_play"|"on_hit"}
@export var ops: Array[Dictionary] = []


func has_overclock() -> bool:
	return (
		overclock_power_per_stack > 0
		or overclock_buff_per_stack > 0
		or overclock_zero_cost
		or overclock_next_attack_bonus > 0
		or overclock_draw_on_play > 0
		or overclock_shield_on_play > 0
	)


func has_chamber_counter() -> bool:
	return (
		chamber_counter_damage > 0
		or chamber_counter_draw > 0
		or chamber_counter_extra_guard > 0
		or chamber_counter_flush_chamber
		or chamber_counter_next_atk_bonus > 0
		or chamber_counter_tax_sig > 0
	)
