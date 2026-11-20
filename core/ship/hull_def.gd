class_name HullDef extends Resource
## One hull: how it flies with nothing fitted, and what modules it can hold (tech spec M4
## section 6). A hull is a list of slots, not a picture: instances live in data/ships/*.tres.
## **A bare hull flies** (Joey, 2026-11-20): weakly, so that the first flight is rough and
## every module found is felt at once. Modules only ever add.

@export var id: StringName
@export var title: String
@export var mass: float = 10.0             # its weight without fuel; modules add none
@export var thrust: float = 1500.0         # its own engines, with no engine module fitted
@export var fuel: float = 24.0             # the fuel it carries; tanks make it last longer, they do not add to it
@export var turn_accel: float = 6.0        # rad/s^2 with no gyro fitted
@export var max_spin: float = 2.5          # rad/s with no gyro fitted
@export var engine_slots: int = 3          # only engines fit these (the hull's bells)
@export var open_slots: int = 6            # tanks and gyros fit these


func slot_count() -> int:
	return engine_slots + open_slots


## Engine slots come first.
func is_engine_slot(index: int) -> bool:
	return index >= 0 and index < engine_slots
