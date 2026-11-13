# Sky-Fire — HANDOFF

Living status doc. Read this first in any new session, then `docs/tech-spec-m1.md` section 10.

## Status

Milestone 1 (Dig Toy), build steps from tech spec section 10.

| Step | State |
| --- | --- |
| 1. Skeleton | Done (2026-11-12) |
| 2. Definitions and coordinates | Done (2026-11-12) |
| 3. World generation | **Next** |
| 4 to 12 | Not started |

## What works

- Project opens in Godot 4.7 with the section 2 settings; four autoloads registered as empty stubs.
- `tools/check.sh` passes: headless import, compile of every script, test runner
  (`test_coords.gd`, `test_defs.gd`).
- `TileDef`, `PlanetDef`, `Tunables` in `core/defs/`; instances in `data/tiles/*.tres` (8 tiles),
  `data/planets/home.tres`, `data/tunables.tres`.
- `WorldCoords` (`core/world/world_coords.gd`): all pixel / cell / chunk / wrap conversions.

## What is next

Step 3: `core/world/world_gen.gd` (ring-wrapped noise, five-step cell rule, 34 x 34 apron),
`test_world_gen.gd`, `test_seam.gd`, and a debug script that dumps a 1216 x 384 PNG of the planet.
Settle open question 1 below first.

## How to run the checks

```sh
tools/check.sh                      # uses /Applications/Godot.app/Contents/MacOS/Godot if present
GODOT=/path/to/godot tools/check.sh # any other 4.7 binary
```

Three stages, non-zero exit on any failure: `--import`, `tools/compile_all.gd` (loads every
`.gd`, catches parse and strict-typing errors), `tests/run_tests.gd`.

Writing a test: `tests/test_<name>.gd`, `extends "res://tests/suite.gd"`, methods named
`test_*() -> void`, assert with `check()`, `eq()`, `near()`. Tests run in `SceneTree._init()`,
before autoloads exist, so they can only touch `core/`.

## Deviations from the spec

1. **`check.sh` has a third stage, `tools/compile_all.gd`.** Spec section 2 says `--import`
   "catches parse and type errors". Verified on 4.7-stable: it does not. A script with a parse
   error or an untyped declaration imports with exit code 0 and no output. `compile_all.gd`
   loads every script and exits with the failure count. It runs in `_initialize()`, not
   `_init()`, because autoload names (`Game`, ...) are not resolvable by the compiler until
   the tree is initialised under `-s`.
2. **`check.sh` binary lookup.** `$GODOT`, else the macOS app path, else `godot` on `PATH`
   (spec: `${GODOT:-godot}`). It also `cd`s to the project root so it runs from anywhere.
3. **`tests/suite.gd`** (not in the spec layout): shared assertion base for test files.
4. **`docs/.gdignore`** so Godot does not import the reference JPEGs as textures
   (rule: no imported art assets).
5. **Docs renamed.** The two docs were at the project root under their export names; moved to
   `docs/design-bible.md` and `docs/tech-spec-m1.md`. Reference images added under
   `docs/reference/`.

6. **`tests/test_defs.gd`** (not in the spec's test table): asserts every `.tres` loads with the
   right script and tile ids are 0 to 7.
7. **`PlanetDef` has three helpers** (`ring_tiles()`, `ring_px()`, `depth_tiles()`) beyond the
   spec's fields.
8. **`Tunables` fields the spec implies but does not name:** `auto_step_ticks`, `laser_tier`,
   `damage_decay_s`, `aim_assist_deg`, `haptics`, `haptic_ms`, `min_view_height_px`,
   `desktop_scale`, `cam_*`, `joystick_mm`, `jump_button_mm`. All carry the spec's numbers.

## Open questions

1. **Noise frequencies vs `gen_chunk` signature.** Spec section 4 says the frequencies are
   tunables but `gen_chunk(planet, seed, chunk)` takes no `Tunables`. Proposal for step 3: move
   `freq_surface / freq_cave / freq_ore` from `Tunables` to `PlanetDef` (they are per-planet
   generation dials, and changing them invalidates saved edits).
2. **Tile values the spec does not give** (chosen in step 2, change in the `.tres`):
   crystal `hardness_s` 1.5, `fill` 3, `sparkle` on; bedrock `min_laser_tier` 99, `fill` 2
   (same dither as rock; step 4 should probably give it its own pattern); ore `fill` 2.
3. **Break speed in the tuning panel.** Spec section 10 lists break speed as the first fun
   lever "in the tuning panel", but hardness lives in `TileDef`, and the panel only lists
   `Tunables` floats. Decide by step 8; smallest fix is one `laser_power` multiplier in `Tunables`.

## Known issues / notes

- `data/tunables.tres` and most of `home.tres` look empty: Godot does not serialise values equal
  to the script default. The starting numbers are the defaults in `core/defs/tunables.gd`; the
  `.tres` holds only what has been changed.

- No main scene yet, so F5 has nothing to run until step 4.
- Checks from the assistant's side run on the official 4.7-stable **Linux arm64** build, not
  the Mac binary. Run `tools/check.sh` on the Mac once per step as the real gate.
- `.uid` files next to scripts are committed on purpose (Godot 4.4+ convention).
- Input Map actions are not defined yet; they arrive with step 6 (spec section 8).

## Manual device checklist (run on each test device before calling M1 done)

| Check | Pass condition | iPhone | iPad |
| --- | --- | --- | --- |
| Fun gate | The 8 and 9 year old testers dig for 10 minutes unprompted | | |
| Frame rate | 60 fps sustained on the oldest test iPhone while digging and moving | | |
| Chunk streaming | No frame over 20 ms crossing chunk borders at full run speed | | |
| Seam | Walking across the ring seam shows no pop, gap or camera jump | | |
| Determinism | Same seed gives byte-identical chunks on Mac and iOS | | |
| Persistence | Kill the app mid-dig, relaunch: tunnels and position restored | | |
| Headless | `tools/check.sh` passes | | |
