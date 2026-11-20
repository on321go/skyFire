class_name HullDef extends Resource
## One hull: what modules it can hold and what it weighs bare (tech spec M4 section 6).
## A hull is a list of slots, not a picture: instances live in data/ships/*.tres.

@export var id: StringName
@export var title: String
@export var mass: float = 24.0             # the bare hull's weight; every module adds its own
@export var turn_accel: float = 4.0        # rad/s^2 with no gyro fitted
@export var max_spin: float = 1.8          # rad/s with no gyro fitted
@export var engine_slots: int = 3          # only engines fit these (the hull's bells)
@export var open_slots: int = 6            # tanks and gyros fit these


func slot_count() -> int:
	return engine_slots + open_slots


## Engine slots come first.
func is_engine_slot(index: int) -> bool:
	return index >= 0 and index < engine_slots
