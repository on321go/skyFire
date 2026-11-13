# Sky-Fire — HANDOFF

Living status doc. Read this first in any new session, then `docs/tech-spec-m1.md` section 10.

## Status

Milestone 1 (Dig Toy), build steps from tech spec section 10.

| Step | State |
| --- | --- |
| 1. Skeleton | Done (2026-11-12) |
| 2. Definitions and coordinates | **Next** |
| 3 to 12 | Not started |

## What works

- Project opens in Godot 4.7 with the section 2 settings; four autoloads registered as empty stubs.
- `tools/check.sh` passes: headless import, compile of every script, test runner (1 smoke test).

## What is next

Step 2: `TileDef`, `PlanetDef`, `Tunables` scripts and `.tres` files; `core/world/world_coords.gd`;
`tests/test_coords.gd`. Delete `tests/test_smoke.gd` once `test_coords.gd` exists.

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

## Known issues / notes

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
