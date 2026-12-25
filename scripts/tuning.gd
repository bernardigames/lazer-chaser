extends Resource
## Every tunable gameplay number. The values live only in chase_tuning.tres;
## defaults here are left at zero so there is a single place to re-tune.
##
## Distances are logical pixels (see logical_size), speeds are px/s and
## accelerations px/s².

const Sweep: GDScript = preload("res://scripts/sweep.gd")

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

@export_group("Dot")
## Radius of the red disc, without its rim. Routes keep this far from solids.
@export var dot_radius: float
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


## Where Ozzie's center may be, ignoring furniture.
func center_bounds() -> Rect2:
	return floor_rect.grow(-collision_radius)


func obstacle_rects() -> Array[Rect2]:
	return [couch_rect, ottoman_rect]
