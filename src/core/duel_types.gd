class_name DuelTypes
extends RefCounted

enum Zone {
	DECK,
	HAND,
	CHAMBER,
	CHANNEL,
	LIMBO,
	SCRAP,
	EXILED,
}

enum Style {
	COMMON,
	HEX,
	BRAWL,
	SHADOW,
	CHEM,
	NULL_STYLE,
	FORGE,
	PULSE,
	WILD,
}

enum CardType {
	ATTACK,
	TECHNIQUE,
}

enum TurnPhase {
	MAIN,
	COMBAT_GUARD,
	FLICKER_PEEK,
	END_CHANNEL_STACK,
	END_CHAMBER,
	GAME_OVER,
}

const STARTING_HP: int = 20
const DECK_SIZE: int = 24
const COPY_LIMIT: int = 2
const HAND_SIZE: int = 4
const CHAMBER_CAPACITY: int = 1
const MAX_OVERCLOCK_STACKS: int = 2
const MAX_EMPTY_PASS_TURNS: int = 4 # 2 consecutive empty turns per player (4 half-turns)


static func style_name(style: Style) -> String:
	match style:
		Style.HEX:
			return "Hex"
		Style.BRAWL:
			return "Brawl"
		Style.SHADOW:
			return "Shadow"
		Style.CHEM:
			return "Chem"
		Style.NULL_STYLE:
			return "Null"
		Style.FORGE:
			return "Forge"
		Style.PULSE:
			return "Pulse"
		Style.WILD:
			return "Wild"
		_:
			return "Common"


static func style_color(style: Style) -> Color:
	match style:
		Style.HEX:
			return Color("#3a86ff") # Hextech cobalt blue
		Style.BRAWL:
			return Color("#e07a2f") # Foundry brass/amber
		Style.SHADOW:
			return Color("#9d4edd") # Nightwire violet
		Style.CHEM:
			return Color("#2ec4b6") # Zaunite chem-teal
		Style.NULL_STYLE:
			return Color("#ef4444") # Signal-Crimson Null dampener
		Style.FORGE:
			return Color("#eab308") # Molten Brass / Anvil Gold
		Style.PULSE:
			return Color("#ec4899") # Neon Chrono-Magenta
		Style.WILD:
			return Color("#ffbe0b") # Golden Surge Core
		_:
			return Color("#8d99ae")


static func zone_name(zone: Zone) -> String:
	match zone:
		Zone.DECK:
			return "Deck"
		Zone.HAND:
			return "Hand"
		Zone.CHAMBER:
			return "Chamber"
		Zone.CHANNEL:
			return "Channel"
		Zone.LIMBO:
			return "Limbo"
		Zone.SCRAP:
			return "Scrap"
		Zone.EXILED:
			return "Vanished"
		_:
			return "Unknown"
