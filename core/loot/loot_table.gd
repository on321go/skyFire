class_name LootTable extends Resource
## How often the ground holds a component and how rare it is, by layer (tech spec M3
## section 4). The instance is data/loot/loot_table.tres. First guesses, for the panel.

@export_group("One component per this many tiles")
@export var one_in_dirt: int = 220
@export var one_in_rock: int = 160
@export var one_in_hard: int = 110
@export var one_in_deep: int = 90
@export var deep_from: int = 250             # hard rock at or below this row counts as the deep layer
## Only read from the modules' table (tech spec M4D step 14): the ground within
## LootGen.SITE_REACH tiles of a buried site holds one module per this many tiles, whatever
## the layer. 0: no more there than anywhere.
@export var one_in_site: int = 0
## Only read from the modules' table: scrap (the junk of space; M6 section 5: "soft, with
## a high chance of a module") holds one module per this many tiles. 0: none.
@export var one_in_scrap: int = 0

@export_group("Rarity weights: common, uncommon, rare, epic, legendary")
@export var mix_dirt: PackedInt32Array = [75, 22, 3, 0, 0]
@export var mix_rock: PackedInt32Array = [45, 35, 17, 3, 0]
# No orange in either (Joey, 2026-11-19: orange is found on other worlds). They were
# [15, 35, 35, 14, 1] and [0, 25, 40, 30, 5]. PlanetDef.max_rarity caps a roll as well.
@export var mix_hard: PackedInt32Array = [15, 35, 35, 15, 0]
@export var mix_deep: PackedInt32Array = [0, 25, 40, 35, 0]
