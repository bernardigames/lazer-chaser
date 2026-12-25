extends RigidBody3D
## A knockable pillow, shoe or bone. Sleeps until Ozzie barges into it.

signal bumped(prop: RigidBody3D, strength: float)

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

const MAX_LIFT: float = 3.4
const MAX_SPIN: float = 13.0
const SOUND_GAP: float = 0.25
const KICK_GAP: float = 0.30

var kind: StringName = &"pillow"
var _home: Transform3D
var _kick_wait: float = 0.0
var _sound_wait: float = 0.0


func setup(spec: RoomLayout.LooseProp, art: Node3D) -> void:
	name = String(spec.id).to_pascal_case()
	kind = spec.kind
	mass = spec.mass
	collision_layer = 4
	collision_mask = 1 | 4
	continuous_cd = true
	can_sleep = true
	contact_monitor = true
	max_contacts_reported = 2
	angular_damp = 1.4 if kind == &"pillow" else 0.7
	linear_damp = 0.25
	var feel: PhysicsMaterial = PhysicsMaterial.new()
	feel.bounce = {&"pillow": 0.18, &"shoe": 0.30, &"bone": 0.45}[kind]
	feel.friction = 0.7
	physics_material_override = feel

	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = spec.size * Vector3(0.94, 1.0, 0.94)
	var body: CollisionShape3D = CollisionShape3D.new()
	body.shape = shape
	add_child(body)
	add_child(art)
	_home = Transform3D(Basis(Vector3.UP, deg_to_rad(spec.yaw_degrees)), spec.position)
	transform = _home
	sleeping = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_kick_wait = maxf(_kick_wait - delta, 0.0)
	_sound_wait = maxf(_sound_wait - delta, 0.0)
	if global_position.y < -1.0:
		reset()


func can_kick() -> bool:
	return _kick_wait <= 0.0


## Tumbles away from `from`, carried along `push` (Ozzie's velocity).
func kick(from: Vector3, push: Vector3, power: float) -> void:
	_kick_wait = KICK_GAP
	var away: Vector3 = global_position - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.RIGHT
	var flat: Vector3 = Vector3(push.x, 0.0, push.z)
	var out: Vector3 = away * (1.1 + flat.length() * 0.35) + flat * 0.42
	var lift: float = minf(1.5 + flat.length() * 0.32, MAX_LIFT)
	sleeping = false
	linear_velocity = (out + Vector3.UP * lift) * power
	var spin: Vector3 = Vector3.UP.cross(out) * 2.2
	if kind == &"bone":
		spin += Vector3.UP * 11.0
	elif kind == &"shoe":
		spin += Vector3.UP * 4.0
	angular_velocity = spin.limit_length(MAX_SPIN)
	_announce(clampf(flat.length() / 4.5, 0.4, 1.0))


func reset() -> void:
	_kick_wait = 0.0
	_sound_wait = 0.0
	transform = _home
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var state: RID = get_rid()
	PhysicsServer3D.body_set_state(state, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_state(state, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(state, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	sleeping = true
	reset_physics_interpolation()


## How far the prop is from its starting place.
func displacement() -> float:
	return global_position.distance_to(_home.origin)


func _on_body_entered(_other: Node) -> void:
	var speed: float = linear_velocity.length()
	if speed > 1.2:
		_announce(clampf(speed / 6.0, 0.2, 0.8))


func _announce(strength: float) -> void:
	if _sound_wait > 0.0:
		return
	_sound_wait = SOUND_GAP
	bumped.emit(self, strength)
