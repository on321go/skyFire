#!/bin/sh
# Headless check: import, compile every script, run tests, boot the game, play smoke test,
# launch toy smoke test, whole-ship smoke test.
# Exits non-zero on any failure.
# Usage: tools/check.sh            (uses $GODOT, else a Godot*.app on macOS, else `godot` on PATH)
set -e
cd "$(dirname "$0")/.."
if [ -z "$GODOT" ]; then
    # Any Godot*.app in the usual macOS places (newest name last wins), else `godot` on PATH.
    for app in /Applications/Godot*.app "$HOME"/Applications/Godot*.app "$HOME"/Downloads/Godot*.app; do
        [ -x "$app/Contents/MacOS/Godot" ] && GODOT="$app/Contents/MacOS/Godot"
    done
    GODOT=${GODOT:-godot}
fi
if ! command -v "$GODOT" >/dev/null 2>&1; then
    echo "check.sh: Godot not found. Run as: GODOT=/path/to/Godot.app/Contents/MacOS/Godot tools/check.sh" >&2
    exit 127
fi
echo "check.sh: using $GODOT"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s res://tools/compile_all.gd   # parse and type errors
"$GODOT" --headless --path . -s res://tests/run_tests.gd
# Boot the main scene for 30 frames; script errors do not change Godot's exit code, so grep.
LOG=$(mktemp)
"$GODOT" --headless --path . --quit-after 30 >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then cat "$LOG"; exit 1; fi
# Play smoke: scripted dig, fly and chunk reload, then every drawn cell checked against world state; the drones
# bring the wreck's sections home, repair, assembly, a site's part, the loot wreck's hold. On home, the planet of zones.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke.gd >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke:" "$LOG"
# The same on home_m4, the planet of milestones 1 to 4: no zones, no landing grounds; that code is all still in.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke.gd -- --planet=home_m4 >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke:" "$LOG" | tail -1
# Launch toy smoke: ignition hold, lift-off, tip over, fall back.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# A ship built to another plan, flown as built.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --tower >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# Fuel is kept: half a tank stays half on the pad, burns in the air, and comes back with the ship.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --fuel >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# A fuel cloud is scooped once, for its share of the tank.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --cloud >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# A destination: the dotted line, the HUD's line, a tap on the round planet.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --dest >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# The autopilot flies to the next zone and lands; a push of a stick takes the ship back; a tank too low is refused.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --auto >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# The pod alone, flown as built: a flame under each of its bells.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --pod >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_flight:" "$LOG"
# Each of Joey's ships that is one part, flown alone as built: a flame at each nozzle, and it climbs.
for id in interceptor hauler prong; do
    "$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --ship=$id >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
    if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
    grep "^smoke_flight:" "$LOG"
done
# His three big ships, each built from its four pieces: the same numbers, the same picture's size, the same flames.
for id in rocket needle heavy; do
    "$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_flight.gd -- --pieces=$id >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
    if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
    grep "^smoke_flight:" "$LOG"
done
# The space-flight toy (milestone 6 step 1): top speed where the stick points, the stop, a loose rock knocked away and one broken open, a canister, the docking assist, the barrier.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_space.gd >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_space:" "$LOG"
# One of Joey's whole ships put on the blueprint, built and standing as its picture says; then the biggest; and the Interceptor buried at home is crated where it lies and brought up.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_whole.gd >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_whole:" "$LOG"
# The save slots and the slot picker, with saves on, in a folder of its own (never the player's slots).
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_slots.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_slots:" "$LOG"
# Several ships: two stood on home's berths on the planet of landing grounds, saved, loaded, one taken away. Saves in a folder of its own.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_ships.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_ships:" "$LOG"
# The drones' reach is their zone, and the base moves: to the next zone's ground, a ship built there, saved, loaded, home again.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_base.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_base:" "$LOG"
# The join: lift-off in the digging world, an autopilot hop to the next zone, the ship on that ground's berth with the fuel it landed with, the base after it; a full zone; a tow.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_join.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_join:" "$LOG"
# The wreck's own ship away from its pad: a tick costs no more, and a loaded game has one Anvil, not two.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_away.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_away:" "$LOG"
# What the iPad and the iPhone showed (2026-11-25): one tap is one press in the fabricator; the SHIPS page's questions are cheap; a pad lights for an astronaut who reaches it.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_touch.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_touch:" "$LOG"
# The worlds of a game (milestone 6 step 2): to another world and back with nothing carried over but what the astronaut holds; saved there, left, opened again.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_worlds.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_worlds:" "$LOG"
# A ship left in the open beside a ground the base never came to: FUEL says why not, MOVE TO BERTH, the base follows; a tow sets it on a berth; a soft landing on the ground from the open.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_open.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_open:" "$LOG"
# The space scene (milestone 6 step 4): in by the SPACE button, THE BELT flown flat out among real rocks, what is drawn against the world, a rock rammed, the barrier, WIDE, and back to digging.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_field.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_field:" "$LOG"
# The suit where nothing falls (milestone 6 step 9): out of the test ship by the stand-in for EXIT; the stick each way and let go; a rock's face; things thrown out come to rest and come to him; loose things shoved and taken; no energy: the drones carry him back to the hatch; in, out, and BACK TO DIGGING with what he carries.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_suit.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_suit:" "$LOG"
# DOCK, EXIT and BOARD (milestone 6 step 10): the assist docks the test ship on a small rock of ice by the cord; a push of the stick takes her back; EXIT on the cord's side, the hatch charging the suit; the beam cuts ice out and it is his; no BOARD far from the hull, BOARD beside it; flown again.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_dock.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_dock:" "$LOG"
# Derelicts and ship pieces (milestone 6 step 12): a derelict's hold shut to a grey laser and open to a blue one, its six modules thrown out; a ship piece dug free waits for the ship, is crated into her hold when she is within reach, a second at once; BACK TO DIGGING: both in the fabricator; a hold saved and loaded.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_wrecks.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_wrecks:" "$LOG"
# The join between the planet and space (milestone 6 step 6): a built ship up from home's pad into space on that side of the disc, with its fuel; saved as it floats, left and opened again in space; down through the disc over the side flown in on; a tow from space.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_up.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_up:" "$LOG"
# SAVE AND EXIT: a game left, another slot's game opened in the same run with nothing of the first in it, and the first again.
"$GODOT" --headless --path . --fixed-fps 60 -s res://tools/smoke_exit.gd -- --save >"$LOG" 2>&1 || { cat "$LOG"; exit 1; }
if grep -E "SCRIPT ERROR|ERROR:" "$LOG"; then head -40 "$LOG"; exit 1; fi
grep "^smoke_exit:" "$LOG"
echo "check.sh: OK"
