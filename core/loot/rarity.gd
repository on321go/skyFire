class_name Rarity
## The five rarities (design bible section 5, tech spec M3 section 3). Colour is what a
## young player reads; pips say the same thing without colour. Power multiplies a
## component's bonus. Purple and orange also carry their slot's perk.

enum { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

const COUNT := 5
const NAMES: PackedStringArray = ["COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY"]
const POWER: PackedFloat32Array = [1.0, 1.25, 1.6, 2.0, 2.5]


static func power(rarity: int) -> float:
	return POWER[clampi(rarity, 0, COUNT - 1)]


static func pips(rarity: int) -> int:
	return clampi(rarity, 0, COUNT - 1) + 1


static func has_perk(rarity: int) -> bool:
	return rarity >= EPIC


static func color(t: Tunables, rarity: int) -> Color:
	match clampi(rarity, 0, COUNT - 1):
		COMMON:
			return t.color_common
		UNCOMMON:
			return t.color_uncommon
		RARE:
			return t.color_rare
		EPIC:
			return t.color_epic
	return t.color_legendary
