class_name ComponentDef extends Resource
## One kind of suit component: one per slot, in data/loot/<type>.tres. What a found part does
## is its slot's bonus times its rarity's power (Rarity.POWER); an empty slot is the bare suit.
## The numbers are read by SuitStats (step 2), nowhere else.
##   laser    bonus: cut speed.            bonus_b: beam range. Tier comes from the rarity, not from here.
##   jetpack  bonus: fly speed and climb.
##   boots    bonus: jump height.          bonus_b: run speed.
##   battery  bonus: energy capacity.
##   shield   bonus: the share of a hit's energy cost it soaks up.
##   scanner  bonus: scan range and the hull-section detector's range.   bonus_b: how long a scan stays on.
##   pack     bonus: component slots (a count, rounded).   bonus_b: per stack (a count).

@export var type: StringName               # one of Item.TYPES; matches the file name
@export var title: String                  # shown on the card: "LASER"
@export var bonus: float                   # at power 1.0: a fraction (0.3 = +30%), or a count for the pack
@export var bonus_b: float = 0.0           # the slot's second number, if it has one
@export var effect: String                 # the card's line, with %d for the amount: "CUTS %d%% FASTER"
@export var perk: StringName               # purple and orange only (Rarity.has_perk)
@export var perk_text: String              # the card's line for the perk


## The card's line for a part of this kind and rarity: its bonus times the rarity's power,
## as a percentage, or as a count for the pack.
func effect_text(rarity: int) -> String:
	var amount := bonus * Rarity.power(rarity)
	return effect % roundi(amount if type == &"pack" else amount * 100.0)


## Every definition, by type.
static func load_all() -> Dictionary[StringName, ComponentDef]:
	var defs: Dictionary[StringName, ComponentDef] = {}
	for type in Item.TYPES:
		defs[type] = load("res://data/loot/%s.tres" % type) as ComponentDef
	return defs
