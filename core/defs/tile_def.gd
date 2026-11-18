class_name TileDef extends Resource
## One tile type. Instances live in data/tiles/*.tres.

@export var id: int                    # matches WorldGen.Tile enum
@export var name: StringName
@export var solid: bool = true
@export var hardness_s: float = 0.25   # seconds to break at tier-1 laser
@export var min_laser_tier: int = 1
@export var fill: int = 0              # dither pattern index for the atlas builder
@export var sparkle: bool = false      # ore glint
@export var break_pitch: float = 1.0   # playback pitch of the break click
@export var energy: float = 0.0        # suit energy gained by the player who breaks it
@export var drops: StringName = &""    # the resource it leaves as a pickup when broken (one of Pack.RESOURCES), or nothing
@export var drop_count: int = 1
