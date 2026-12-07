class_name HeroDef
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export var subtitle: String = ""
@export var primary_style: DuelTypes.Style = DuelTypes.Style.HEX
@export var secondary_style: DuelTypes.Style = DuelTypes.Style.BRAWL
@export var accent_color: Color = Color("#3a86ff")
@export var portrait_path: String = ""

@export var signature_name: String = ""
@export var signature_cost: int = 1
@export var signature_power: int = 1
@export var signature_text: String = ""
@export var signature_id: StringName = &""
@export var signature_art_path: String = ""
@export var signature_grants_action: bool = false
@export var signature_flicker_peek: bool = false

@export var archetype: String = ""
@export var difficulty: String = ""
@export var lore: String = ""
@export var playstyle: String = ""

# 12 card IDs (2 copies of each = 24-card starter deck)
@export var starter_card_ids: Array[StringName] = []
