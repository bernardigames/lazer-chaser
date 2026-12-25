extends CharacterBody2D
## Ozzie's movement: run, coast, brake, lunge, and slide along walls and
## furniture.

const Tuning: GDScript = preload("res://scripts/tuning.gd")
const SteeringInput: GDScript = preload("res://scripts/steering_input.gd")
const OzzieVisual: GDScript = preload("res://scripts/ozzie_visual.gd")
const BRAKE_ACTION: StringName = &"action_secondary"
## Enough for a corner between two solids, plus contacts met on the way.
const MAX_SLIDES: int = 4

@export var tuning: Tuning

## Unit vector Ozzie's nose points along.
var facing: Vector2 = Vector2.RIGHT:
	set(value):
		facing = value
		# Null until ready, when the start facing is applied.
		if _visual != null:
			_visual.rotation = facing.angle()
## Stands still and ignores input while true.
var is_halted: bool = false:
	set(value):
		is_halted = value
		if is_halted:
			velocity = Vector2.ZERO
			_lunge_ticks_left = 0
			_steering.discard_pointer()

var _lunge_ticks_left: int = 0
var _lunge_speed: float = 0.0

@onready var _collision: CollisionShape2D = $CollisionShape2D
@onready var _steering: SteeringInput = $SteeringInput
@onready var _visual: OzzieVisual = $Visual


func _ready() -> void:
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = tuning.collision_radius
	_collision.shape = circle
	reset()


func _physics_process(delta: float) -> void:
	if is_halted:
		return
	if is_lunging():
		_lunge_ticks_left -= 1
		velocity = facing * _lunge_speed
		_move_and_adjust_velocity(delta)
	else:
		_run(delta)


## Returns to the start of a run. A held pointer needs a fresh press.
func reset() -> void:
	is_halted = false
	_lunge_ticks_left = 0
	velocity = Vector2.ZERO
	position = tuning.start_position
	facing = tuning.start_facing.normalized()
	_steering.discard_pointer()


## Starts moving along the current facing on the next tick. Steering, Brake and
## facing are locked for `ticks`.
func start_lunge(speed: float, ticks: int) -> void:
	_lunge_speed = speed
	_lunge_ticks_left = ticks


func is_lunging() -> bool:
	return _lunge_ticks_left > 0


func set_pose(pose: OzzieVisual.Pose) -> void:
	_visual.pose = pose


## Upright box around the current pose, facing included, in logical pixels.
func get_pose_bounds() -> Rect2:
	return _visual.global_transform * _visual.get_silhouette_bounds()


func _run(delta: float) -> void:
	var steering: Vector2 = _steering.get_steering(position)
	var top_speed: float = tuning.run_speed
	var rate: float = tuning.run_acceleration
	if Input.is_action_pressed(BRAKE_ACTION):
		top_speed = tuning.brake_speed
		rate = tuning.brake_acceleration
	elif steering.is_zero_approx():
		rate = tuning.coast_deceleration
	velocity = velocity.move_toward(steering * top_speed, rate * delta)

	_move_and_adjust_velocity(delta)
	if velocity.length() >= tuning.facing_min_speed:
		facing = velocity.normalized()


## Used instead of move_and_slide(), which keeps full speed along a surface
## and leaves the velocity unadjusted in floating mode.
func _move_and_adjust_velocity(delta: float) -> void:
	var motion: Vector2 = velocity * delta
	for slide: int in MAX_SLIDES:
		var hit: KinematicCollision2D = move_and_collide(motion)
		if hit == null:
			return
		motion = _without_inward_part(hit.get_remainder(), hit.get_normal())
		velocity = _without_inward_part(velocity, hit.get_normal())


func _without_inward_part(vector: Vector2, normal: Vector2) -> Vector2:
	return vector.slide(normal) if vector.dot(normal) < 0.0 else vector
