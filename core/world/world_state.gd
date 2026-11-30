class_name WorldState extends RefCounted
## One world of a game that is not the one in play (tech spec M6, section 3): everything
## that belongs to that world alone, as it was left, kept by Game until the world is
## gone back to (Game.use_world). The world in play has these as Game's own variables.

var planet: PlanetDef
var seed: int = 1                 # the world's own seed (Game.world_seed_of)
var edits: WorldEdits             # what has been dug and put there; null: nothing asked for yet
var glow: GlowCharge              # which glow crystals are run down
var nests: Dictionary[String, Dictionary] = {}      # what its Magpies have taken
## Where each player stood there, [x, y] a player, in the players' order; one that never
## was there has no entry and begins where that world begins.
var at: Array = []
## The pickups lying there (Pickups.to_data).
var ground: Array = []
