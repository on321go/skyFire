class_name Tunables extends Resource
## Every tunable gameplay number (tech spec sections 5 to 8). The instance is
## data/tunables.tres; the tuning panel edits it live. Defaults here are the spec's
## starting values. Units are in the comments; px are base-canvas pixels.

@export_group("Movement")
@export var run_speed: float = 90.0          # px/s
@export var ground_accel: float = 900.0      # px/s^2
@export var air_accel: float = 500.0         # px/s^2
@export var jump_velocity: float = 235.0     # px/s; with gravity 700 this still clears 2 tiles
@export var jump_cut: float = 0.5            # velocity multiplier on early release
@export var max_fall: float = 300.0          # px/s
@export var coyote_time: float = 0.10        # s
@export var jump_buffer: float = 0.12        # s
@export var auto_step_ticks: int = 4         # ticks to lift one tile
@export var anim_run_fps: float = 8.0        # run-cycle frames per second

@export_group("Jetpack and energy")
@export var jet_accel: float = 1400.0        # px/s^2 upward
@export var jet_max_rise: float = 140.0      # px/s
@export var jet_fly_speed: float = 130.0     # px/s sideways while the jetpack is on (running is run_speed)
@export var jet_delay: float = 0.18          # s the jump must be held in the air before the jetpack switches on: a tap is just a hop
@export var jet_drain: float = 12.0          # energy/s
@export var energy_max: float = 600.0
@export var recharge_pod: float = 150.0      # energy/s near the crashed ship
@export var recharge_sun: float = 25.0       # energy/s on the surface under open sky
@export var recharge_glow: float = 60.0      # energy/s standing next to glow crystals
@export var glow_radius_tiles: int = 3       # how close "next to" is
@export var glow_charge: float = 300.0       # energy a glow crystal gives before it goes dim (GlowCharge)
@export var glow_regrow_s: float = 240.0     # a dim crystal is full again this long after it ran out
@export var recharge_trickle: float = 2.0    # energy/s everywhere, always: you can never be stranded
@export var find_radius_tiles: int = 8        # beside a hull section: found on first sight, and the HUD shows its progress
@export var detector_range_tiles: int = 48   # the HUD detector picks up a hull section from this far; more bars as you close in
@export var uncover_fraction: float = 0.8    # share of the tiles around a section that must be open before it is dug out
@export var salvage_check_ticks: int = 10    # how often the hull sections are checked
@export var recharge_radius_px: float = 150.0   # recharge range around the middle of the crashed ship's base section
@export var sun_max_depth: int = 8           # tiles below the generated surface where sunlight still reaches
@export var sun_check_ticks: int = 10        # how often the open-sky test runs
@export var energy_low: float = 0.2          # HUD bar turns white at this fraction

@export_group("Laser")
@export var laser_range: float = 80.0        # px
@export var laser_drain: float = 4.0         # energy/s
@export var laser_power: float = 1.0         # break-speed multiplier over every tile's hardness
@export var laser_tier: int = 1
@export var fire_threshold: float = 0.3      # stick deflection
@export var damage_decay_s: float = 2.0      # s unhit before a cell's damage clears
@export var aim_assist_deg: float = 6.0
@export var haptics: bool = false
@export var haptic_ms: int = 10

@export_group("Loot")
@export var scanner_radius_tiles: float = 5.0   # a bare suit's scan lights a common part from this far, through rock; rarer ones from further
@export var scan_passive_tiles: float = 3.0  # parts this close always show, scanner on or off
@export var scan_active_s: float = 20.0      # how long the scanner stays on after it is pressed
@export var scan_pulse_s: float = 2.5        # a pulse goes out this often while it is on
@export var scan_lit_s: float = 6.0          # a part a pulse has passed stays lit this long
@export var scan_speed_tiles: float = 18.0   # how fast a pulse's ring travels, tiles a second
@export var pack_slots: int = 12             # components a bare suit carries
@export var pack_stack: int = 100            # of each resource (the bible's 20 filled in minutes; Joey, 2026-11-18)
@export var fuse_common: int = 10             # this many grey parts of a kind fuse into a green one (3, 5, 8 until Joey, 2026-11-19)
@export var fuse_uncommon: int = 20           # green into blue
@export var fuse_rare: int = 30               # blue into purple; nothing fuses into orange
@export var perk_ore_energy: float = 20.0     # battery perk: suit energy for each ore or crystal tile mined
@export var perk_vacuum: float = 3.0          # pack perk: pickups are pulled in from this many times as far
@export var pickup_radius_tiles: float = 1.5 # a pickup this close slides to the player and is collected

@export_group("Drones and ship")
@export var fuel_per_ice: float = 2.0         # fuel one ice from the ship's store makes (the Anvil's tank of 24 is 12 ice, the Heavy's 44 is 22)
@export var fuel_fill_s: float = 4.0          # seconds the drones' hose takes to fill a whole tank, whatever its size
@export var drone_count: int = 4              # how many drones live in the crashed ship
@export var drone_range_tiles: int = 250      # they fetch nothing further than this from their dock (milestone 5: the biome's edges)
@export var lift_ore: int = 10                # ore from the ship's store for each part lifted; 0: free (it was 4 gel until Joey, 2026-11-19: no hunting creatures to pay for a lift)
@export var lift_clearance: int = 1           # tiles kept open over a rising part: it waits this far under any roof
@export var lift_look_rows: int = 4           # rows over a part that the drones light when they are in its way
@export var lift_speed_tiles: float = 2.5     # how fast a part rises in its shaft, tiles a second
@export var drone_carry_height: int = 12      # tiles a part is carried over the highest ground on its way to the base
@export var repair_nose_ore: int = 20          # what repairing each delivered section costs, from the ship's store (placeholders: Joey, 2026-11-19)
@export var repair_cargo_ore: int = 20
@export var repair_cargo_ice: int = 10
@export var repair_engines_ore: int = 30
@export var repair_engines_ice: int = 10    # all of these and lift_ore were halved by Joey after the playtest of 2026-11-20 ("a little monotonous")
@export var repair_pod_ore: int = 30            # the pod (M4D step 15) is repaired where it lies, as the drones lift it: paid with the lift
@export var repair_pod_ice: int = 10
# Joey's whole ships (docs/tech-spec-ships.md section 4) are repaired where they lie, as the
# pod is, and paid for with the lift (lift_ore on top of these): by size.
@export var repair_interceptor_ore: int = 30
@export var repair_interceptor_ice: int = 10
@export var repair_hauler_ore: int = 70
@export var repair_hauler_ice: int = 20
@export var repair_prong_ore: int = 70
@export var repair_prong_ice: int = 20
@export var repair_rocket_ore: int = 110
@export var repair_rocket_ice: int = 30
@export var repair_needle_ore: int = 130
@export var repair_needle_ice: int = 30
@export var repair_heavy_ore: int = 150
@export var repair_heavy_ice: int = 40
@export var repair_engines_crystal: int = 0     # the spec had 20, but crystal only lies below row 250, in ground that needs the purple laser: nobody rebuilding the first ship can have any
@export var drone_carry_speed_tiles: float = 8.0   # how fast it is carried, tiles a second (the astronaut flies at about 8)

@export_group("Creatures")
@export var zapper_count: int = 50            # how many live in the caves all round the planet, besides the two guarding showpieces; 0 for none at all
@export var zapper_speed: float = 55.0        # px/s when it comes for you: slower than running
@export var zapper_sight_tiles: float = 10.0  # it comes for a player this close, if nothing is in the way
@export var zapper_leash_tiles: float = 12.0  # and gives up this far from its post
@export var zapper_hit_energy: float = 60.0   # suit energy a touch costs, before a shield
@export var zapper_knock: float = 190.0       # px/s the astronaut is thrown back
@export var zapper_stun_beam_s: float = 0.5   # this long under the laser stuns it
@export var zapper_stun_s: float = 10.0       # and it stays stunned this long
@export var zapper_beam_push: float = 120.0   # px/s the beam pushes it back: more than its own speed, so it is driven off
@export var zapper_pop_beam_s: float = 2.5    # this long under the laser in all and it pops
@export var zapper_gel: int = 2               # gel a popped one leaves
@export var zapper_respawn_s: float = 120.0   # a popped one is back at its post after this long

@export var zapper_pack_share: float = 0.5     # this share of the Zappers' posts hold a pack in ambush on the cave roof
@export var zapper_pack_size: int = 3         # how many are in a pack
@export var zapper_ambush_tiles: float = 5.0  # a player this close, in sight, wakes the pack
@export var zapper_pack_hit_energy: float = 35.0   # a pack member's touch costs less than a lone Zapper's: there are several of them
@export var strider_share: float = 0.25       # of the cave creatures, this share are Striders (slime dragged along by its legs)
@export var strider_speed: float = 70.0       # px/s while it drags itself; it stops to reach between pulls
@export var strider_sight_tiles: float = 9.0
@export var strider_hit_energy: float = 40.0
@export var strider_gel: int = 3
@export var slime_slow: float = 0.45          # share of his speed the astronaut keeps in slime
@export var slime_trail_s: float = 8.0        # how long a Strider's trail stays sticky
@export var roller_share: float = 0.25        # and this share are Rollers (armoured, rolls at you)
@export var roller_speed: float = 150.0       # px/s rolled up: faster than running, but only in a straight line
@export var roller_sight_tiles: float = 12.0
@export var roller_hit_energy: float = 50.0
@export var roller_gel: int = 3
@export var roller_dazed_s: float = 2.5       # how long it lies unrolled after hitting something: the time to beam it

@export var lure_share: float = 0.1           # this share are Lures (a false purple glint in a cave wall)
@export var lure_shine_tiles: float = 9.0     # its glint shows from this far with no scan: a real purple part does not
@export var lure_snap_tiles: float = 1.6      # it snaps at a player this close
@export var lure_hit_energy: float = 70.0
@export var lure_gel: int = 4
@export var magpie_share: float = 0.1         # and this share are Magpies (they take resources and run to their nest)
@export var magpie_speed: float = 120.0       # px/s: faster than running
@export var magpie_sight_tiles: float = 10.0
@export var magpie_steal: int = 15            # resources it takes from the pack in one raid, at most
@export var magpie_rest_s: float = 20.0       # how long it stays home after a raid
@export var magpie_gel: int = 1

@export var clinger_share: float = 0.08       # and this share are Clingers (they drop from the roof onto the pack and sip energy)
@export var clinger_drain: float = 14.0       # suit energy a second while it clings, before a shield
@export var clinger_shake_s: float = 0.6      # this long with the jetpack on shakes it off
@export var clinger_gel: int = 2
@export var burrower_count: int = 10          # Burrowers live in the dirt just under the surface, all round the planet; 0 for none
@export var burrower_speed: float = 60.0      # px/s as a ripple under the ground: slower than running
@export var burrower_sight_tiles: float = 8.0
@export var burrower_hit_energy: float = 45.0
@export var burrower_toss: float = 260.0      # px/s it throws the astronaut into the air
@export var burrower_gel: int = 3

@export_group("Feedback")
@export var fx_debris: int = 6               # pixels thrown when a tile breaks
@export var fx_debris_ore: int = 14          # the bigger burst for sparkle tiles
@export var fx_twinkle_per_s: float = 14.0   # how many random on-screen cells are tested for a twinkle each second
@export var fx_twinkle_s: float = 0.35       # how long one twinkle lasts
@export var fx_nudge_px: float = 1.0         # camera kick on a break, for one tick
@export var sfx_volume_db: float = -8.0

@export_group("Camera and scaling")
@export var tile_mm: float = 4.4             # physical size of one tile
@export var min_view_height_px: int = 180
@export var desktop_view_height: int = 270   # desktop: k = window height / this (DPI is meaningless there)
@export var cam_smoothing: float = 8.0
@export var cam_lookahead_px: float = 24.0
@export var cam_dead_zone_tiles: float = 1.0

@export_group("Touch")
@export var joystick_mm: float = 18.0
@export var stick_jump_threshold: float = 0.55   # upward deflection of the move stick that counts as jump
@export var stick_jump_release: float = 0.8      # fraction of the threshold at which it lets go
@export var stick_zone: float = 0.4              # each stick owns this fraction of the width
@export var move_deadzone: float = 0.2
@export var move_full_at: float = 0.4            # of the touch stick's travel sideways: from here out he runs at full speed (Joey, 2026-11-24: "smaller movements triggering the max move")
@export var aim_deadzone: float = 0.1

@export_group("Debug")
@export var debug_fly_speed: float = 2000.0   # px/s, free-fly camera
@export var debug_fly_slow: float = 0.1       # multiplier while Shift is held
@export var debug_touch_on_desktop: bool = false   # show the touch layer and drive it with the mouse
@export var debug_free_energy: bool = false  # laser and jetpack cost nothing
@export var spawn_offset: int = 9            # the first player starts this many tiles right of the middle of the base section

@export_group("Palette")
@export var color_bg: Color = Color("0f1424")
@export var color_line: Color = Color("6fb7e8")
@export var color_dim: Color = Color("2c4a6b")
@export var color_astronaut: Color = Color("f2f6fa")
## The crashed ship's own three buried pieces, wherever they are marked: the map, the scan's glow, the HUD's count and bars, the mark over one that shows (Joey, 2026-11-29: "yellow or another color so the user knows they are special and should be grabbed first"). Not a rarity's colour.
@export var color_anvil: Color = Color("ffd84a")
# The five rarity colours: the only hues outside the blueprint palette (tech spec M3 section 3).
@export var color_common: Color = Color("a7afb8")
@export var color_uncommon: Color = Color("6ee06a")
@export var color_rare: Color = Color("4d8dff")
@export var color_epic: Color = Color("c070ff")
@export var color_legendary: Color = Color("ff9d3a")
@export var astronaut_look: int = 1          # AstronautSpriteBuilder.Look the player starts in: 0 blue, 1 white outline, 2 white solid


## What repairing a whole ship where it lies costs, by its kind (the pod, or one of Joey's
## six): { resource: count }, zeros left out; empty for anything else. Paid with the lift.
func whole_repair_cost(kind: StringName) -> Dictionary[StringName, int]:
	var cost: Dictionary[StringName, int] = {}
	for resource: StringName in [&"ore", &"ice"]:
		var value: Variant = get("repair_%s_%s" % [kind, resource])
		if value != null and int(value) > 0:
			cost[resource] = int(value)
	return cost


## What repairing a delivered section costs: { resource: count }, zeros left out.
func repair_cost(id: StringName) -> Dictionary[StringName, int]:
	var all: Dictionary[StringName, int] = {}
	match id:
		&"nose":
			all = {&"ore": repair_nose_ore}
		&"cargo":
			all = {&"ore": repair_cargo_ore, &"ice": repair_cargo_ice}
		&"engines":
			all = {&"ore": repair_engines_ore, &"ice": repair_engines_ice, &"crystal": repair_engines_crystal}
	var cost: Dictionary[StringName, int] = {}
	for kind: StringName in all:
		if all[kind] > 0:
			cost[kind] = all[kind]
	return cost


## What fusing costs, by the rarity of the parts going in (PartStore.fuse_cost).
func fuse_costs() -> PackedInt32Array:
	return [fuse_common, fuse_uncommon, fuse_rare]
