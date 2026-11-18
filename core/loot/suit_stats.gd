class_name SuitStats extends RefCounted
## The astronaut's finished numbers: the bare suit (Tunables) with what is worn added on
## (tech spec M3 section 3). This is the only place a rarity is multiplied. A component adds
## its slot's bonus (ComponentDef) times its rarity's power; an empty slot adds nothing, so
## a bare suit is exactly today's Tunables.

## Laser tier by the worn laser's rarity; the bare suit's is Tunables.laser_tier. Every
## colour has ground it stops at (Gate); only legendary cuts everything short of bedrock.
const LASER_TIER: PackedInt32Array = [1, 2, 3, 4, 5]
const HIT_SCALE_MIN := 0.2      # no shield soaks up more than four fifths of a hit

var laser_power: float
var laser_tier: int
var laser_range: float
var jet_fly_speed: float
var jet_max_rise: float
var jump_velocity: float
var run_speed: float
var energy_max: float
var hit_scale: float              # what is left of a hit's energy cost: 1 with no shield
var scanner_radius_tiles: float
var scan_active_s: float
var detector_range_tiles: float
var pack_slots: int
var pack_stack: int
var _perks: Dictionary[StringName, bool] = {}


## The lowest rarity of laser that reaches a tier, or -1 if none does (bedrock, hull).
static func rarity_for_tier(tier: int) -> int:
	for r in Rarity.COUNT:
		if LASER_TIER[r] >= tier:
			return r
	return -1


func has_perk(perk: StringName) -> bool:
	return _perks.has(perk)


## `defs` is ComponentDef by type (ComponentDef.load_all()).
static func from(t: Tunables, suit: Suit, defs: Dictionary[StringName, ComponentDef]) -> SuitStats:
	var s := SuitStats.new()
	s.laser_power = t.laser_power * (1.0 + _bonus(suit, defs, &"laser"))
	s.laser_range = t.laser_range * (1.0 + _bonus(suit, defs, &"laser", true))
	s.laser_tier = t.laser_tier
	var laser := suit.item(&"laser")
	if laser != null:
		s.laser_tier = maxi(s.laser_tier, LASER_TIER[laser.rarity])
	var jet := 1.0 + _bonus(suit, defs, &"jetpack")
	s.jet_fly_speed = t.jet_fly_speed * jet
	s.jet_max_rise = t.jet_max_rise * jet
	# Jump height goes as the square of the take-off speed.
	s.jump_velocity = t.jump_velocity * sqrt(1.0 + _bonus(suit, defs, &"boots"))
	s.run_speed = t.run_speed * (1.0 + _bonus(suit, defs, &"boots", true))
	s.energy_max = t.energy_max * (1.0 + _bonus(suit, defs, &"battery"))
	s.hit_scale = maxf(1.0 - _bonus(suit, defs, &"shield"), HIT_SCALE_MIN)
	var scan := 1.0 + _bonus(suit, defs, &"scanner")
	s.scanner_radius_tiles = t.scanner_radius_tiles * scan
	s.scan_active_s = t.scan_active_s * (1.0 + _bonus(suit, defs, &"scanner", true))
	s.detector_range_tiles = t.detector_range_tiles * scan
	s.pack_slots = t.pack_slots + roundi(_bonus(suit, defs, &"pack"))
	s.pack_stack = t.pack_stack + roundi(_bonus(suit, defs, &"pack", true))
	for type in Item.TYPES:
		var worn := suit.item(type)
		if worn != null and Rarity.has_perk(worn.rarity) and defs.has(type):
			s._perks[defs[type].perk] = true
	return s


## The worn component's bonus (or its second number) times its rarity's power; 0 for an
## empty slot.
static func _bonus(suit: Suit, defs: Dictionary[StringName, ComponentDef], type: StringName, second: bool = false) -> float:
	var worn := suit.item(type)
	if worn == null or not defs.has(type):
		return 0.0
	var def := defs[type]
	return (def.bonus_b if second else def.bonus) * Rarity.power(worn.rarity)
