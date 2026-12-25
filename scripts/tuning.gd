extends Resource
## Every tunable gameplay number. The values live only in chase_tuning.tres;
## defaults here are left at zero so there is a single place to re-tune.
##
## Distances are logical pixels (see logical_size), speeds are px/s and
## accelerations px/s².

const Sweep: GDScript = preload("res://scripts/sweep.gd")

@export_group("Run")
## Length of a run, in 1/60 s ticks.
@export var run_ticks: int
## How long Retry stays disabled after a result opens, in 1/60 s ticks.
@export var retry_delay_ticks: int

@export_group("Arena")
## Size of the frame that is fitted and centered inside the window.
@export var logical_size: Vector2
@export var floor_rect: Rect2
## Wall drawn outside the floor. Its inner edge is the floor boundary.
@export var wall_thickness: float
@export var couch_rect: Rect2
@export var ottoman_rect: Rect2
@export var tile_size: float
@export var grout_width: float

@export_group("Ozzie")
@export var start_position: Vector2
@export var start_facing: Vector2
@export var collision_radius: float
@export var run_speed: float
## Rate toward the target velocity while there is directional input.
@export var run_acceleration: float
## Rate toward a standstill without directional input.
@export var coast_deceleration: float
## Below this speed Ozzie keeps his current facing.
@export var facing_min_speed: float

@export_group("Brake")
## Top speed while Brake is held.
@export var brake_speed: float
## Rate toward the target velocity while Brake is held, with or without input.
@export var brake_acceleration: float

@export_group("Pounce")
## Points that win the run.
@export var points_to_win: int
## A pounce hits at up to this distance between Ozzie's and the dot's centers.
@export var pounce_range: float
## How long the lunge locks facing, steering and Brake, in 1/60 s ticks.
@export var lunge_ticks: int
@export var lunge_hit_speed: float
@export var lunge_miss_speed: float
## Ticks from a miss until the next pounce can start. Includes the lunge.
@export var recovery_ticks: int
## How long the ripple around a caught dot lasts.
@export var ripple_ticks: int
## How long "Almost!" and "Miss!" stay up.
@export var feedback_ticks: int

@export_group("Dot")
## Radius of the red disc, without its rim.
@export var dot_radius: float
## Light rim outside the red disc.
@export var dot_rim_width: float
## Dark edge outside the rim.
@export var dot_edge_width: float
## The waypoint chevron hides when its center is this close to the dot's.
@export var chevron_hide_distance: float
## Played in order. scripts/route_validator.gd checks them.
@export var sweeps: Array[Sweep]

@export_group("Input")
## Radial dead zone. The remaining stick travel is remapped to 0–1.
@export_range(0.0, 0.99) var stick_dead_zone: float
## Pointer steering stops within this distance of Ozzie's center.
@export var pointer_dead_zone: float
## Pointer steering reaches full strength at this distance.
@export var pointer_full_distance: float
## Glyphs switch to the gamepad when an active stick changes this much in a tick.
@export var stick_switch_change: float
## Glyphs switch to the mouse when a held pointer moves this far in a tick.
@export var pointer_switch_distance: float

@export_group("Audio")
## The claw-tap loop plays while Ozzie moves at least this fast.
@export var claw_loop_min_speed: float
## Pressing Brake scuffs only above this speed.
@export var brake_scuff_min_speed: float


## Where Ozzie's center may be, ignoring furniture.
func center_bounds() -> Rect2:
	return floor_rect.grow(-collision_radius)


## Radius of the whole dot. Routes keep its center this far from walls and
## furniture.
func dot_outer_radius() -> float:
	return dot_radius + dot_rim_width + dot_edge_width


func obstacle_rects() -> Array[Rect2]:
	return [couch_rect, ottoman_rect]
