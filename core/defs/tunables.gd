class_name Tunables extends Resource
## Every tunable gameplay number (tech spec sections 5 to 8). The instance is
## data/tunables.tres; the tuning panel edits it live. Defaults here are the spec's
## starting values. Units are in the comments; px are base-canvas pixels.

@export_group("Movement")
@export var run_speed: float = 90.0          # px/s
@export var ground_accel: float = 900.0      # px/s^2
@export var air_accel: float = 500.0         # px/s^2
@export var jump_velocity: float = 260.0     # px/s
@export var jump_cut: float = 0.5            # velocity multiplier on early release
@export var max_fall: float = 420.0          # px/s
@export var coyote_time: float = 0.10        # s
@export var jump_buffer: float = 0.12        # s
@export var auto_step_ticks: int = 4         # ticks to lift one tile
@export var anim_run_fps: float = 8.0        # run-cycle frames per second

@export_group("Jetpack and energy")
@export var jet_accel: float = 1400.0        # px/s^2 upward
@export var jet_max_rise: float = 140.0      # px/s
@export var jet_drain: float = 15.0          # energy/s
@export var energy_max: float = 100.0
@export var recharge_pod: float = 25.0       # energy/s near the pod
@export var recharge_sun: float = 3.0        # energy/s on the surface under open sky

@export_group("Laser")
@export var laser_range: float = 80.0        # px
@export var laser_drain: float = 6.0         # energy/s
@export var laser_power: float = 1.0         # break-speed multiplier over every tile's hardness
@export var laser_tier: int = 1
@export var fire_threshold: float = 0.3      # stick deflection
@export var damage_decay_s: float = 2.0      # s unhit before a cell's damage clears
@export var aim_assist_deg: float = 6.0
@export var haptics: bool = false
@export var haptic_ms: int = 10

@export_group("Feedback")
@export var fx_debris: int = 6               # pixels thrown when a tile breaks
@export var fx_debris_ore: int = 14          # the bigger burst for sparkle tiles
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
@export var jump_button_mm: float = 11.0
@export var jump_button_hit_scale: float = 1.3   # touch area relative to the drawn ring
@export var jump_button_inset_mm: float = 6.0    # gap from the right screen edge
@export var jump_button_y: float = 0.30          # centre, as a fraction of view height
@export var stick_zone: float = 0.4              # each stick owns this fraction of the width
@export var move_deadzone: float = 0.2
@export var aim_deadzone: float = 0.1

@export_group("Debug")
@export var debug_fly_speed: float = 2000.0   # px/s, free-fly camera
@export var debug_fly_slow: float = 0.1       # multiplier while Shift is held
@export var debug_touch_on_desktop: bool = false   # show the touch layer and drive it with the mouse
@export var debug_free_energy: bool = false  # laser and jetpack cost nothing
@export var spawn_x: int = 8                 # tile column the first player starts on

@export_group("Palette")
@export var color_bg: Color = Color("0f1424")
@export var color_line: Color = Color("6fb7e8")
@export var color_dim: Color = Color("2c4a6b")
@export var color_astronaut: Color = Color("f2f6fa")
