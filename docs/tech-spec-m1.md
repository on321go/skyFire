# Sky-Fire — Technical Spec: Foundation and Milestone 1 (Dig Toy)

Nov 12, 2026 · @Joey Rubin

## 1. Scope and exit criteria

Milestone 1 delivers a seeded, wrap-around, diggable planet with one astronaut and a mining laser, running on an iPhone and an iPad, with nothing to collect. Its only job is to prove that digging is fun.

This spec also fixes the foundation every later milestone builds on: project settings, folder layout, the input struct, the world-edit event path and the save format.

**In scope.**

- Project skeleton, settings, headless test runner, `HANDOFF.md`
- Deterministic world generation for one planet: surface, three depth layers, caves, ore veins
- Chunked rendering with code-generated blueprint tiles
- Ring wrap
- Astronaut movement: run, jump, auto-step, a basic jetpack burst
- Mining laser with crack stages, break effects and suit energy
- Touch controls on phone and tablet, keyboard and gamepad on desktop
- One save slot working end to end (the slot picker comes in milestone 5)
- A live tuning panel

**Out of scope.** Components, pickups, inventory, creatures, wrecks, ships, biomes beyond one, audio beyond three placeholder sounds.

**Exit criteria.**

| Check | Pass condition |
| --- | --- |
| Fun gate | The 8 and 9 year old testers dig for 10 minutes unprompted |
| Frame rate | 60 fps sustained on the oldest test iPhone while digging and moving |
| Chunk streaming | No frame over 20 ms when crossing chunk borders at full run speed |
| Seam | Walking across the ring seam shows no pop, gap or camera jump |
| Determinism | Same seed gives byte-identical chunks on Mac and iOS |
| Persistence | Kill the app mid-dig, relaunch: tunnels and position restored |
| Headless | `tools/check.sh` passes |

## 2. Project setup

Godot 4.7 stable, typed GDScript, Compatibility renderer, landscape only.

**Project settings that differ from defaults.**

| Setting | Value | Reason |
| --- | --- | --- |
| `rendering/renderer/rendering_method` (and `.mobile`) | `gl_compatibility` | 2D only; widest device support |
| `display/window/stretch/mode` | `viewport` | Pixel-exact scaling |
| `display/window/stretch/aspect` | `expand` | Lets the view size vary per device (section 8) |
| `display/window/size/viewport_width` / `height` | 480 / 270 | Editor default; overridden at runtime |
| `display/window/handheld/orientation` | `sensor_landscape` | Both landscape directions |
| `rendering/textures/canvas_textures/default_texture_filter` | `Nearest` | Crisp pixels |
| `rendering/2d/snap/snap_2d_transforms_to_pixel` | `true` | No shimmer on moving sprites |
| `physics/common/physics_ticks_per_second` | 60 | All gameplay runs in `_physics_process` |
| `debug/gdscript/warnings/untyped_declaration` | `Error` | Strict typing |
| `debug/gdscript/warnings/inferred_declaration` | `Ignore` | `:=` is allowed |

**Layout.**

```text
res://
  core/            no scene or autoload dependencies; everything here is headless-testable
    defs/          TileDef, PlanetDef, Tunables (Resource scripts)
    world/         world_gen.gd, world_coords.gd, world_edits.gd, grid_ray.gd
    input/         player_input.gd
    save/          save_io.gd
  data/            .tres instances: tiles/, planets/, tunables.tres
  autoload/        game.gd, events.gd, art_provider.gd, save.gd
  art/             tile_atlas_builder.gd
  surface/         surface.tscn, chunk_manager.gd, chunk.gd, astronaut.tscn/.gd, laser.gd, fx/
  ui/              hud.tscn, touch_layer.tscn, tuning_panel.tscn
  tests/           run_tests.gd, test_*.gd
  tools/           check.sh
  HANDOFF.md
```

**Conventions.**

- `core/` never references `Input`, the scene tree or an autoload. It takes values in and returns values out.
- Every tunable number lives in `data/tunables.tres`. No magic numbers in gameplay scripts.
- All gameplay state changes happen in `_physics_process`. `_process` is for drawing and interpolation only.
- `HANDOFF.md` is updated at the end of every working session: what works, what is next, how to run checks, known issues.
- Commit after each numbered step in section 10.

**Headless check.** `tools/check.sh` does two things and exits non-zero on any failure:

```bash
#!/bin/sh
set -e
GODOT=${GODOT:-godot}
"$GODOT" --headless --path . --import            # catches parse and type errors
"$GODOT" --headless --path . -s res://tests/run_tests.gd
```

`run_tests.gd` extends `SceneTree`, runs every `test_*.gd` in `_init()`, prints failures and calls `quit(fail_count)`. Because tests run before any scene loads, they can only touch `core/`, which enforces the first convention.

## 3. Architecture

Four autoloads, three data classes, and two choke points (input and world edits) that every later system passes through.

**Autoloads.**

| Name | Owns | Milestone 1 surface |
| --- | --- | --- |
| `Game` | Current slot, seed, `PlanetDef`, `Tunables`, list of players | `Game.t` (tunables), `Game.planet`, `Game.seed` |
| `Events` | Signal bus, no state | `tile_changed(cell: Vector2i, old_id: int, new_id: int, by: int)`, `energy_changed(player: int, value: float)` |
| `ArtProvider` | Generated textures and the `TileSet` | `tileset()`, `texture(id: StringName)` |
| `Save` | Slot I/O and autosave timing | `load_slot(n)`, `request_save()` |

**Data classes** (all `extends Resource`, all `@export` fields typed).

```gdscript
class_name TileDef extends Resource
@export var id: int                    # matches WorldGen.Tile enum
@export var name: StringName
@export var solid: bool = true
@export var hardness_s: float = 0.25   # seconds to break at tier-1 laser
@export var min_laser_tier: int = 1
@export var fill: int = 0              # dither pattern index for the atlas builder
@export var sparkle: bool = false      # ore glint
```

```gdscript
class_name PlanetDef extends Resource
@export var id: StringName
@export var ring_chunks: int = 38      # 38 * 32 = 1216 tiles around
@export var depth_chunks: int = 10     # 320 tiles down
@export var sky_chunks: int = 2
@export var gravity: float = 900.0     # px/s^2
@export var surface_amp: float = 14.0  # tiles
@export var layer_depths: PackedInt32Array = [40, 140, 260]
@export var cave_threshold: float = 0.42
```

`Tunables` holds every number in sections 6 to 8 and is edited live by the tuning panel.

**Choke point 1: input.** Gameplay never reads `Input`. Each astronaut owns a `PlayerInput` that some source fills once per physics tick.

```gdscript
class_name PlayerInput extends RefCounted
var move: Vector2        # x used on foot; both axes for jetpack steer later
var aim: Vector2         # zero when not aiming; length is stick deflection
var jump_pressed: bool   # true for exactly one tick
var jump_held: bool
var interact_pressed: bool

func firing(threshold: float) -> bool:
    return aim.length() >= threshold
```

`LocalInputSource` (a `Node`) fills it from Input Map actions, which touch sticks, keyboard and gamepad all feed. In co-op, a `RemoteInputSource` fills the same struct from the network, and the astronaut code does not change.

**Choke point 2: world edits.** Nothing calls `set_cell` on a tile map directly. All changes go through one function.

```gdscript
# core/world/world_edits.gd
class_name WorldEdits extends RefCounted
var _edits: Dictionary[Vector2i, PackedInt32Array] = {}   # chunk coord -> [local_index, tile_id, ...]

func tile(cell: Vector2i) -> int            # edited value if present, else WorldGen value
func set_tile(cell: Vector2i, id: int) -> int   # records the diff, returns the old id
func chunk_edits(c: Vector2i) -> PackedInt32Array
```

`Game.set_tile(cell, id, by_player)` wraps it and emits `Events.tile_changed`. The chunk renderer, the save system and (later) pickups, the network layer and creature AI all listen to that one signal.

**Players are a list.** `Game.players: Array[Astronaut]`. Milestone 1 has one entry, but camera, HUD and chunk loading take a player as a parameter and never assume a singleton.

## 4. World

The world is a pure function of (seed, cell) plus a sparse table of edits. Nothing untouched is ever stored.

**Units and coordinates.**

| Quantity | Value |
| --- | --- |
| Tile | 16 px |
| Chunk | 32 x 32 tiles (512 px) |
| Ring | 38 chunks = 1,216 tiles = 19,456 px |
| Depth | 10 chunks = 320 tiles below nominal surface |
| Sky | 2 chunks above nominal surface |
| Cell `y` | 0 at nominal surface, positive downward |
| Cell `x` | Canonical range 0 to 1,215, wraps |

`core/world/world_coords.gd` holds the only code allowed to convert between pixels, cells, chunks and wrapped x. Everything else calls it.

```gdscript
static func wrap_x(x: int, ring_tiles: int) -> int:
    return posmod(x, ring_tiles)

static func cell_to_chunk(cell: Vector2i) -> Vector2i:
    return Vector2i(floori(cell.x / 32.0), floori(cell.y / 32.0))
```

**Tile ids.**

```gdscript
enum Tile { AIR, DIRT, ROCK, HARD_ROCK, ICE, ORE, CRYSTAL, BEDROCK }
```

**Generation.** `WorldGen.gen_chunk(planet, seed, chunk) -> PackedByteArray` returns 34 x 34 tile ids: the chunk plus a one-cell apron, so edge masks (section 5) need no neighbour lookups.

The ring must be seamless, so noise is never sampled at `(x, y)` directly. The x axis is wrapped onto a circle whose circumference equals the ring length, which keeps feature sizes undistorted:

```gdscript
const TAU_F := TAU
static func _ring_point(x: int, ring_tiles: int) -> Vector2:
    var r := ring_tiles / TAU_F
    var a := TAU_F * x / ring_tiles
    return Vector2(cos(a), sin(a)) * r

# surface height: 2D noise on the circle
#   h(x) = surface_amp * noise_surface.get_noise_2dv(_ring_point(x))
# caves and ore: 3D noise on (circle, depth)
#   n(x, y) = noise_cave.get_noise_3d(p.x, p.y, y)
```

Per cell, in order:

1. `y < h(x)`: AIR.
2. `y >= 320`: BEDROCK.
3. Base material by depth layer: DIRT to 40, ROCK to 140, HARD\_ROCK to 260, then HARD\_ROCK with CRYSTAL pockets. Layer boundaries are offset by a low-frequency noise so they are not flat lines.
4. Caves: below depth 12, AIR where cave noise exceeds `cave_threshold`. Threshold eases in over depths 12 to 40 so caves do not breach the surface often.
5. ICE lenses in topsoil and ORE veins in rock from two further noise fields with high thresholds.

Noise objects: one `FastNoiseLite` per field, each seeded `hash([seed, field_name])`. Frequencies start at 0.012 (surface), 0.045 (caves), 0.09 (ore) and are tunables.

**Threading.** `ChunkManager` submits `gen_chunk` to `WorkerThreadPool`. Each task builds its own noise objects, so nothing is shared across threads. Results come back through a mutex-guarded queue drained in `_physics_process`, at most one chunk applied per tick.

**Chunks.** A `Chunk` is one `TileMapLayer` using the shared `TileSet`. `ChunkManager` keeps the set of chunks covering the camera rect plus a one-chunk margin, recycles nodes from a pool, and applies edits from `WorldEdits` over the generated data before drawing.

**Ring wrap.** The player's x stays canonical. Two rules make the seam invisible:

1. A chunk with ring index `cx` is drawn at pixel x `(cx + k * ring_chunks) * 512`, where `k` is -1, 0 or 1, whichever puts it nearest the camera.
2. When the astronaut's x leaves `[0, ring_px)`, astronaut and camera are both shifted by one ring length in the same tick, and the camera's smoothing is reset for that frame.

Because chunks are positioned relative to the camera, nothing moves on screen.

**Edits.** Stored per chunk as a flat `PackedInt32Array` of `(local_index, tile_id)` pairs. When a tile changes, the owning chunk redraws that cell and its four neighbours (masks change), reaching into the adjacent chunk when the cell is on a border.

## 5. Generated art

One atlas texture is drawn in code at start-up: a row per tile type, a column per edge mask. The blueprint look comes from drawing a bright line only on edges that face air.

**Palette** (in `Tunables`, so style B is later a palette swap).

| Role | Hex |
| --- | --- |
| Background | `#0f1424` |
| Line | `#6fb7e8` |
| Dim fill dots | `#2c4a6b` |
| Astronaut | `#f2f6fa` |

**Edge mask.** Four bits: up 1, right 2, down 4, left 8. A bit is set when that neighbour is AIR. Sixteen variants per tile type, so the atlas is 256 px wide and 16 px per type tall.

**Per-tile drawing** (`art/tile_atlas_builder.gd`), onto an `Image` in `FORMAT_RGBA8`:

1. Fill transparent. The navy background shows through.
2. Dither dots in the dim colour, pattern chosen by `TileDef.fill`: sparse 4 px grid for dirt, dense 2 px checker for rock, diagonal hatch for hard rock, none for ice.
3. A 1 px line in the line colour along each edge whose mask bit is set.
4. For `sparkle` tiles, two or three line-colour pixels in a fixed pattern. They twinkle through a shader later; static is fine for now.

**Building the TileSet in code.**

```gdscript
func build_tileset(atlas: ImageTexture, defs: Array[TileDef]) -> TileSet:
    var ts := TileSet.new()
    ts.tile_size = Vector2i(16, 16)
    ts.add_physics_layer()
    var src := TileSetAtlasSource.new()
    src.texture = atlas
    src.texture_region_size = Vector2i(16, 16)
    ts.add_source(src, 0)                     # add before touching tile data
    var box := PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)])
    for d in defs:
        if d.id == WorldGen.Tile.AIR:
            continue
        for mask in 16:
            var at := Vector2i(mask, d.id - 1)
            src.create_tile(at)
            if d.solid:
                var td := src.get_tile_data(at, 0)
                td.add_collision_polygon(0)
                td.set_collision_polygon_points(0, 0, box)
    return ts
```

A chunk then draws a cell with `set_cell(local, 0, Vector2i(mask, id - 1))` and clears it with `erase_cell(local)`.

**Crack overlay.** Damage is shown by a small pool of `Sprite2D` nodes (16 is plenty) using a three-frame crack texture, placed over whichever cells currently hold damage. Cracks are not tiles, so they cost no tile map updates.

**Astronaut.** A 12 x 22 px figure drawn in code into a small sprite sheet: idle, two run frames, jump, fall. White outline, visor as a dark block with a two-pixel face. The face is the hook for the character card in milestone 4.

**Background.** Two `Parallax2D` layers of outline ridgelines generated from the same ring-wrapped noise (so they also tile), and single-pixel stars. Outline clouds can wait.

## 6. Astronaut controller

A `CharacterBody2D` with a 10 x 20 px capsule, driven only by its `PlayerInput`, with forgiving platforming built in from the first commit.

**Starting tunables.** These are first guesses to be tuned on the device with the testers.

| Tunable | Start value | Notes |
| --- | --- | --- |
| `run_speed` | 90 px/s | About 5.6 tiles per second |
| `ground_accel` / `air_accel` | 900 / 500 px/s^2 | Snappy on ground, some air control |
| `gravity` | From `PlanetDef` (900 px/s^2) | Per planet later |
| `jump_velocity` | 260 px/s | Clears 2 tiles |
| `jump_cut` | 0.5 | Velocity multiplier when jump is released early |
| `max_fall` | 420 px/s |  |
| `coyote_time` | 0.10 s | Jump still allowed just after leaving a ledge |
| `jump_buffer` | 0.12 s | Jump pressed just before landing still fires |
| `jet_accel` | 1,400 px/s^2 upward | Held jump while airborne |
| `jet_max_rise` | 140 px/s |  |
| `jet_drain` | 15 energy/s |  |
| `energy_max` | 100 |  |
| `recharge_pod` / `recharge_sun` | 25 / 3 energy/s | Near the pod; on the surface under open sky |

**Tick order** in `_physics_process`:

1. Read `input` (already filled by its source this tick).
2. Horizontal: accelerate toward `input.move.x * run_speed`.
3. Vertical: gravity; jump if buffered and (on floor or within coyote time); jump cut on release; jetpack if airborne, jump held and energy above zero.
4. Auto-step (below).
5. `move_and_slide()`.
6. Ring wrap check.
7. Energy recharge; emit `Events.energy_changed` when the value changes.
8. Pick animation frame and facing from velocity and aim.

**Auto-step.** When on the floor and pushing into a wall, check three cells via `Game.tile()`: the cell at foot level ahead must be solid, and the two above it must be air. If so, lift the body 16 px over 4 ticks while keeping horizontal speed. This uses tile data, not extra raycasts, and is what makes walking over dug-up ground feel smooth on a touch stick.

**One-tile gaps.** The capsule is narrower than a tile, so the astronaut drops into 1-wide shafts. That is intended: vertical shafts are the natural way down.

**Milestone 1 jetpack.** The burst jetpack is included now, ungated, so the testers can get out of holes they dig. It becomes a found component in milestone 3.

## 7. Mining laser

The beam is a grid walk over tile data, not a physics raycast. It is exact, costs almost nothing, and gives the same answer on every device, which co-op needs.

**Grid traversal** (`core/world/grid_ray.gd`). Returns the first solid cell along a ray and the hit point, or the end of range.

```gdscript
class_name GridRay

static func cast(origin_px: Vector2, dir: Vector2, max_px: float, is_solid: Callable) -> Dictionary:
    var pos := origin_px / 16.0
    var cell := Vector2i(floori(pos.x), floori(pos.y))
    var step := Vector2i(signi(int(signf(dir.x))), signi(int(signf(dir.y))))
    var inv := Vector2(INF if dir.x == 0.0 else 1.0 / absf(dir.x), INF if dir.y == 0.0 else 1.0 / absf(dir.y))
    var t_max := Vector2(
        ((cell.x + (1 if step.x > 0 else 0)) - pos.x) / dir.x if dir.x != 0.0 else INF,
        ((cell.y + (1 if step.y > 0 else 0)) - pos.y) / dir.y if dir.y != 0.0 else INF)
    var t := 0.0
    var max_t := max_px / 16.0
    while t <= max_t:
        if is_solid.call(cell):
            return {"hit": true, "cell": cell, "point": (pos + dir * t) * 16.0}
        if t_max.x < t_max.y:
            t = t_max.x; t_max.x += inv.x; cell.x += step.x
        else:
            t = t_max.y; t_max.y += inv.y; cell.y += step.y
    return {"hit": false, "point": origin_px + dir * max_px}
```

`dir` must be normalised. The callable wraps `Game.tile()` with ring wrap applied to `cell.x`. This function gets the most unit tests in the milestone: axis-aligned, diagonal, starting inside a solid cell, zero components, across the seam.

**Damage.**

- `Laser` keeps `damage: Dictionary[Vector2i, float]`, from 0 to 1 per cell.
- Each tick while firing and energy is above zero: cast, then `damage[cell] += delta / def.hardness_s` if `def.min_laser_tier <= tier`.
- At 1.0: `Game.set_tile(cell, AIR, player_id)`, erase the entry, fire the break effect.
- Cells not hit for 2 seconds lose their damage. One pass over the dictionary per second is enough.
- Too-hard tiles take no damage; the beam ends in a spark and a dull tone so the player learns the gate.

**Starting values.**

| Tunable | Start value |
| --- | --- |
| `laser_range` | 80 px (5 tiles) |
| `laser_drain` | 6 energy/s |
| `fire_threshold` | 0.3 stick deflection |
| Hardness: dirt / ice / rock / ore / hard rock | 0.25 / 0.4 / 0.6 / 0.8 / 1.5 s |
| Hard rock and crystal `min_laser_tier` | 2 (unbreakable in milestone 1, on purpose) |

**Feedback.** This is where the fun gate is won, so it is in scope, not polish.

- Beam: a `Line2D` from the muzzle to the hit point, 1 px, with a 2 px flicker at the tip.
- Sparks at the hit point while cutting (`CPUParticles2D`, 8 to 12 live).
- Crack frames at one third and two thirds damage.
- On break: 6 debris pixels in the tile's colour with gravity, a 1-tick 1 px camera nudge, a short click pitched by tile type.
- Ore breaks with a larger burst and a brighter chime. There is nothing to collect yet, but the reward moment should already exist.
- Haptics: `Input.vibrate_handheld(10)` on break, off by default in the tuning panel until tested.

**Aim assist.** If the cast misses within range but a solid cell lies within 6 degrees of the aim direction, snap to it. Thumb sticks are imprecise and eight-year-olds more so.

## 8. Camera, device scaling and touch

The integer pixel scale is chosen from the screen's physical size, so a tile is about the same number of millimetres on every device and a tablet simply sees more world.

**Scaling.** Run once at start-up and on window resize:

```gdscript
func apply_scale() -> void:
    var win := DisplayServer.window_get_size()
    var px_per_mm := DisplayServer.screen_get_dpi() / 25.4
    var k := maxi(1, roundi(Game.t.tile_mm * px_per_mm / 16.0))
    k = mini(k, win.y / 180)                 # never show fewer than 180 px of height
    get_tree().root.content_scale_size = win / k
```

| Device | Approx. scale `k` | View in tiles |
| --- | --- | --- |
| Recent iPhone (about 460 dpi) | 5 | 32 x 15 |
| 11-inch iPad (264 dpi) | 3 | 50 x 35 |
| Mac editor window, 1920 x 1080 | 4 (override) | 30 x 17 |

`tile_mm` starts at 4.4. On desktop the reported DPI is not meaningful, so `k` is set from window height instead. Verify what `screen_get_dpi()` reports on the actual test devices in step 9; if it is unreliable, fall back to a per-device-class table.

**Camera.** A `Camera2D` that is a sibling of the astronaut, not a child, so the wrap shift can move both explicitly.

- Follows with position smoothing (speed 8).
- Look-ahead: offset up to 24 px in the aim direction while firing, eased.
- Vertical dead zone of 1 tile so auto-step and small jumps do not bob the view.
- No limits; the ring has no edges. Below bedrock is never visible because bedrock sits more than half a screen above the world bottom.

**Input Map actions.**

| Action | Keyboard | Gamepad | Touch |
| --- | --- | --- | --- |
| `move_left` / `move_right` | A / D | Left stick | Left joystick |
| `aim_left` / `aim_right` / `aim_up` / `aim_down` | Mouse direction from player (debug) | Right stick | Right joystick |
| `jump` | Space | A | Jump button |
| `interact` | E | X | Context button |
| `debug_panel` | F3 | Select | Three-finger tap |

**Touch layer.** A `CanvasLayer` holding two of the engine's built-in `VirtualJoystick` controls and one button. Per the [4.7 class reference](https://docs.godotengine.org/en/4.7/classes/class_virtualjoystick.html), the control maps its four directions to named input actions and offers fixed, dynamic and following modes.

- Left stick: left 40% of the screen, `JOYSTICK_DYNAMIC`, `VISIBILITY_WHEN_TOUCHED`, bound to the move actions.
- Right stick: right 40% of the screen below the jump button, `JOYSTICK_FOLLOWING`, bound to the aim actions. Deflection past `fire_threshold` fires.
- Jump: a `TouchScreenButton` above the right stick zone, 11 mm across.
- `joystick_size` is set in code from millimetres (18 mm) using the same pixels-per-mm figure.
- The layer hides itself when a gamepad is connected.

Because the joysticks emit ordinary input actions, `LocalInputSource` has one code path for touch, gamepad and keyboard.

**HUD.** One energy bar top-left and the seed in small text in debug builds. Nothing else in milestone 1.

**Tuning panel.** Toggled by `debug_panel`. Lists every `Tunables` float as a labelled slider, applies changes live, and has Save (writes `user://tunables_override.tres`) and Reset. This is the main tool for sitting with the testers and adjusting jump height or laser speed while they play.

## 9. Saves and tests

The save is a small versioned metadata file plus one binary file of tile edits, written atomically, in a folder per slot.

**Files.**

```text
user://slots/slot_0/
  meta.json     { "version": 1, "seed": 123456, "planet": "home", "played_s": 812,
                  "players": [ { "x": 9120.0, "y": -48.0, "energy": 74.0 } ] }
  edits.bin     var_to_bytes(Dictionary[Vector2i, PackedInt32Array])
```

- `players` is an array from the start, for co-op.
- `version` is checked on load; `core/save/save_io.gd` has a `migrate(data, from_version)` stub so later format changes never strand a tester's world.
- Write path: serialise to `*.tmp`, then `DirAccess.rename_absolute` over the real file. A kill mid-write leaves the previous save intact.

**When it saves.** Every 30 seconds if anything changed, and immediately on `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_FOCUS_OUT` and `NOTIFICATION_WM_CLOSE_REQUEST`. On iOS the pause notification is the one that matters.

**Size expectation.** Two ints per edited tile. An hour of heavy digging is around 5,000 tiles, about 40 KB.

**Tests** (all in `core/`, run by `tools/check.sh`).

| File | Asserts |
| --- | --- |
| `test_coords.gd` | `wrap_x` for negatives and multiples; cell, chunk and pixel conversions round-trip |
| `test_world_gen.gd` | Same seed and chunk gives identical bytes twice; different seeds differ; a hard-coded hash for seed 1, chunk (0, 0) catches accidental generator changes |
| `test_seam.gd` | Surface height at x = 1215 and x = 0 differs by at most 2 tiles; apron columns of chunk 37 equal the first column of chunk 0 |
| `test_edits.gd` | Set, read back, overwrite, restore to generated value; serialise and deserialise equal |
| `test_grid_ray.gd` | The cases listed in section 7 |
| `test_save_io.gd` | Round-trip of meta and edits; a version 0 fixture migrates |

The hard-coded hash in `test_world_gen.gd` is updated deliberately whenever generation is changed on purpose. If it differs between the Mac and an iOS debug build, floating-point noise is not portable and section 10's first risk applies.

**Manual device checklist** (kept in `HANDOFF.md`): the exit criteria table from section 1, run on each test device before calling the milestone done.

## 10. Build steps and risks

Twelve steps, each small enough to finish and commit in a sitting, each ending in something you can see or a test that passes. Device testing starts at step 9; do not leave it later.

1. **Skeleton.** Project, settings from section 2, folder layout, empty autoloads, `tools/check.sh`, `run_tests.gd` with one trivial test, `HANDOFF.md`, git.

   Check: `tools/check.sh` exits 0.
2. **Definitions and coordinates.** `TileDef`, `PlanetDef`, `Tunables` scripts and `.tres` files; `world_coords.gd`.

   Check: `test_coords.gd` passes.
3. **World generation.** `world_gen.gd` with ring-wrapped noise and the five-step cell rule.

   Check: `test_world_gen.gd` and `test_seam.gd` pass. A debug script dumps a 1216 x 384 PNG of the whole planet; look at it and tune thresholds until it looks like somewhere worth digging.
4. **Atlas and TileSet.** `tile_atlas_builder.gd`, `ArtProvider`.

   Check: a test scene shows all 16 masks of every tile type in a grid.
5. **Chunks.** `Chunk`, `ChunkManager` with pooling and threaded generation, a free-fly debug camera.

   Check: fly across the world at 2,000 px/s with the frame-time graph open; no spikes over 20 ms.
6. **Astronaut.** Controller, `PlayerInput`, `LocalInputSource` on keyboard and gamepad, follow camera, generated sprite.

   Check: run, jump, coyote time, buffer and auto-step all feel right on a gamepad.
7. **Ring wrap.** Chunk placement rule and the wrap shift.

   Check: run a full lap; record the screen across the seam and step through frames.
8. **Edits and laser.** `WorldEdits`, `Game.set_tile`, `GridRay`, damage, crack overlay, beam, sparks, break effect, three sounds, suit energy and jetpack.

   Check: `test_edits.gd` and `test_grid_ray.gd` pass; dig a shaft to bedrock and fly back out.
9. **Touch and scaling.** `apply_scale`, touch layer, iOS export to the iPhone and the iPad.

   Check: log the DPI and chosen `k` on each device; tile size measures 4 to 5 mm with a ruler; both sticks reachable by a child's thumbs.
10. **HUD and recharge.** Energy bar, crash-pod prop at spawn that recharges, sun recharge.

    Check: run out of energy underground and walk home.
11. **Save.** `save_io.gd`, `Save` autoload, autosave triggers.

    Check: `test_save_io.gd` passes; force-quit on device mid-dig and relaunch.
12. **Tuning panel and playtest.** Build the panel, then sit with the testers.

    Check: the exit criteria table in section 1.

**Risks, in order of likelihood.**

| Risk | How it shows up | Mitigation |
| --- | --- | --- |
| Tile collision rebuild cost while mining | Frame spikes when breaking tiles in step 8 | Lower the layer's physics quadrant size; if still bad, give the astronaut tile-data collision (swept box against `Game.tile()`) and drop tile map physics entirely |
| Noise not bit-identical across platforms | The fixed hash test differs on iOS | Not a problem for single player. For co-op the host sends generated chunks or the generator moves to integer hashing. Record the result now; decide at milestone 5 |
| DPI reporting on iOS | Wrong `k` in step 9 | Per-device-class table keyed on screen size |
| Low-res viewport makes touch controls coarse | Joystick art looks chunky or imprecise | Move the touch layer to a separate full-resolution `SubViewport` or window-level `CanvasLayer` |
| `set_cell` volume when a chunk loads | Spikes in step 5 | Spread one chunk over several ticks by rows; already one chunk per tick |
| Digging is not fun yet | Testers stop early | The levers, in order: break speed, feedback strength, cave density, ore frequency. All are sliders in the tuning panel |

**After this milestone.** Milestone 2 (launch toy) is independent and reuses only `Tunables`, `PlayerInput`, `ArtProvider` and the scaling code. Its spec is the next document.

**Sources.** [Godot 4.7 VirtualJoystick class reference](https://docs.godotengine.org/en/4.7/classes/class_virtualjoystick.html) (read from the search extract; property and enum names taken from it). Other engine API names are from working knowledge of Godot 4 and should be confirmed by the first headless import in step 1.
