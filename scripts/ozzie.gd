extends CharacterBody3D
## Ozzie's movement: run, jump, duck and pounce, with the forgiving assists
## from GDD_3D sections 1 and 2. Running into furniture is enough: he vaults
## over it or ducks under it by himself.
##
## This script never reads Input. main.gd (or a test, or the autoplay bot)
## sets `move_input` and `duck_held` and calls press_jump() / press_pounce(),
## so every caller drives the same controller.

signal jumped
signal landed(surface: StringName, impact_speed: float, furniture_id: StringName)
signal bounced
signal skidded(turn_sign: float)
signal low_changed(is_low: bool)
signal pounced(direction: Vector3)
signal footstep(surface: StringName)

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const VaultFinder: GDScript = preload("res://scripts/vault_finder.gd")

const RUN_SPEED: float = 4.5
const LOW_SPEED: float = 4.3
const ZOOMIES_SPEED_SCALE: float = 1.15
const ACCELERATION: float = 26.0
const DECELERATION: float = 23.0
const SKID_ACCELERATION: float = 19.0
const AIR_ACCELERATION: float = 16.0

const JUMP_SPEED: float = 8.0
const GRAVITY: float = 32.0
const JUMP_BUFFER: float = 0.15
const COYOTE_TIME: float = 0.12
const BOUNCE_HEIGHT: float = 0.65

const POUNCE_DISTANCE: float = 1.35
const POUNCE_TIME: float = 0.20
const POUNCE_COOLDOWN: float = 0.75
const POUNCE_AIM_ASSIST: float = deg_to_rad(25.0)

const STAND_HEIGHT: float = 0.58
const LOW_HEIGHT: float = 0.30
const BODY_RADIUS: float = 0.20
const NOSE_REACH: float = 0.42

const DUCK_LOOKAHEAD: float = 0.85
const DUCK_LOOKAHEAD_ANGLED: float = 0.45
const DUCK_ENTRY_ANGLE: float = deg_to_rad(40.0)
## How far past the edge a gap must be clear to count as a way in. Legs deeper
## inside are slipped past.
const DUCK_ENTRY_DEPTH: float = 0.30
const DUCK_HOLD: float = 0.22
const SLIDE_TIME: float = 0.32
const LANE_BIAS: float = 0.12

const SKID_ANGLE: float = deg_to_rad(65.0)
const SKID_WINDOW: float = 0.45
const SKID_MIN_SPEED: float = 2.8
const SKID_COOLDOWN: float = 0.35

## Automatic vaults need a real push: this much stick, held toward one obstacle.
const VAULT_MIN_STEER: float = 0.5
const VAULT_INTENT: float = 0.05
const VAULT_LOOKAHEAD: float = 0.95
## Heading limit off the face normal. Shallower contact is a graze.
const VAULT_ANGLE: float = deg_to_rad(52.0)
const VAULT_ANGLE_WANTED: float = deg_to_rad(68.0)
const VAULT_MIN_CHORD: float = 0.20
const VAULT_AIR_GAP: float = 0.08
const VAULT_COOLDOWN: float = 0.18
## Carry over the lip, even from a standing start against the face.
const VAULT_CARRY: float = 3.4
## A vault that lands this close to its takeoff failed, and is not repeated.
const VAULT_PROGRESS: float = 0.35
## Pushing without getting anywhere for this long is a snag.
const SNAG_TIME: float = 0.12
const SNAG_SPEED: float = 1.0
const SNAG_FACING: float = 0.2
## Caught on a leg or a corner, he slips past it on the nearer side.
const SLIP_REACH: float = 0.54
const SLIP_SPEED: float = 2.4
const SLIP_HOLD: float = 0.10

const LEDGE_REACH: float = 0.34
const STEP_LENGTH: float = 0.42

const ROOM_MASK: int = 1

## Steering in world XZ, length 0 to 1.
var move_input: Vector3 = Vector3.ZERO
var duck_held: bool = false
## False while the title, finish and recap own the body.
var controls_enabled: bool = false
var zoomies: bool = false
## Where an aimless pounce goes, and what aim assist bends toward.
var pounce_target: Vector3 = Vector3.INF
var pounce_target_teasing: bool = false
## Tops the laser is on or leads across. These are vaulted, not ducked under.
var over_targets: Array[StringName] = []

var facing: Vector3 = RoomLayout.SPAWN_FACING
var is_low: bool = false
## Furniture currently stood on, or empty for the floor.
var support_id: StringName = &""
var surface: StringName = &"soft"
var airborne: bool = false
var skid_timer: float = 0.0
var skid_sign: float = 0.0
var slide_timer: float = 0.0
var pounce_timer: float = 0.0
var pounce_cooldown: float = 0.0
## How often the body had to be put back on clear floor. Should stay at zero.
var recoveries: int = 0

var _stand_shape: ConvexPolygonShape3D
var _low_shape: ConvexPolygonShape3D
var _stand_probe: CylinderShape3D
var _low_probe: CylinderShape3D
var _furniture: Array[RoomLayout.Furniture] = []
var _jump_buffer: float = 0.0
var _coyote: float = 0.0
var _duck_hold: float = 0.0
var _skid_cooldown: float = 0.0
var _heading_history: Array[Vector2] = []
var _pounce_direction: Vector3 = Vector3.FORWARD
var _carry_speed: float = 0.0
var _ledge_used: bool = false
var _bounce_armed: bool = true
var _leap_speed_cap: float = INF
var _fall_speed: float = 0.0
var _step_distance: float = 0.0
var _last_clear: Vector3 = RoomLayout.SPAWN
var _stuck_time: float = 0.0
var _clock: float = 0.0
var _vault_target: StringName = &""
var _vault_intent: float = 0.0
var _vault_cooldown: float = 0.0
var _vaulting: bool = false
var _vault_id: StringName = &""
var _vault_from: Vector3 = Vector3.ZERO
## Furniture the last automatic vault could not clear from `_vault_from`.
var _vault_refused: StringName = &""
var _snag_time: float = 0.0
var _slip: Vector3 = Vector3.ZERO
var _slip_left: float = 0.0

@onready var _collision: CollisionShape3D = %Body


func _ready() -> void:
	_furniture = RoomLayout.build_furniture()
	_stand_shape = _build_body_shape(STAND_HEIGHT)
	_low_shape = _build_body_shape(LOW_HEIGHT)
	_stand_probe = _build_probe(STAND_HEIGHT)
	_low_probe = _build_probe(LOW_HEIGHT)
	_collision.shape = _stand_shape
	collision_layer = 2
	collision_mask = ROOM_MASK
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.12
	safe_margin = 0.004
	reset()


func reset() -> void:
	position = RoomLayout.SPAWN
	velocity = Vector3.ZERO
	facing = RoomLayout.SPAWN_FACING
	move_input = Vector3.ZERO
	duck_held = false
	zoomies = false
	support_id = &"couch"
	surface = &"soft"
	airborne = false
	skid_timer = 0.0
	slide_timer = 0.0
	pounce_timer = 0.0
	pounce_cooldown = 0.0
	pounce_target = Vector3.INF
	pounce_target_teasing = false
	over_targets.clear()
	_vault_target = &""
	_vault_intent = 0.0
	_vault_cooldown = 0.0
	_vaulting = false
	_vault_refused = &""
	_snag_time = 0.0
	_slip_left = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_duck_hold = 0.0
	_skid_cooldown = 0.0
	_heading_history.clear()
	_carry_speed = 0.0
	_ledge_used = false
	_bounce_armed = true
	_leap_speed_cap = INF
	_step_distance = 0.0
	_last_clear = RoomLayout.SPAWN
	_stuck_time = 0.0
	_set_low(false)
	if is_inside_tree():
		reset_physics_interpolation()


func press_jump() -> void:
	_jump_buffer = JUMP_BUFFER


func press_pounce() -> void:
	if controls_enabled and pounce_timer <= 0.0 and pounce_cooldown <= 0.0:
		_start_pounce()


## The opening couch leap. Speed is capped until touchdown so it lands on the
## sunlit tiles in front of the seat.
func leap(direction: Vector3, speed_cap: float) -> void:
	facing = direction.normalized()
	_leap_speed_cap = speed_cap
	velocity = facing * speed_cap
	_launch(JUMP_SPEED)
	jumped.emit()


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func nose_position() -> Vector3:
	return global_position + facing * NOSE_REACH + Vector3.UP * (0.18 if is_low else 0.34)


func max_speed() -> float:
	var speed: float = LOW_SPEED if is_low and slide_timer <= 0.0 else RUN_SPEED
	if zoomies:
		speed *= ZOOMIES_SPEED_SCALE
	return minf(speed, _leap_speed_cap)


## True when the full standing body fits where Ozzie is now.
func can_stand() -> bool:
	return not _probe_overlaps(_stand_probe, global_position, STAND_HEIGHT)


func _physics_process(delta: float) -> void:
	_clock += delta
	_tick_timers(delta)
	var steer: Vector3 = move_input.limit_length(1.0) if controls_enabled else Vector3.ZERO
	steer.y = 0.0

	_update_skid(steer, delta)
	_update_low(steer)
	_try_jump()
	_try_auto_vault(steer, delta)

	if pounce_timer > 0.0:
		pounce_timer -= delta
		var burst: float = POUNCE_DISTANCE / POUNCE_TIME
		velocity.x = _pounce_direction.x * burst
		velocity.z = _pounce_direction.z * burst
		if airborne:
			velocity.y = maxf(velocity.y, -1.5)
	else:
		_accelerate(steer, delta)

	if airborne:
		velocity.y -= GRAVITY * delta
		_assist_ledge(steer)
	else:
		velocity.y = minf(velocity.y, 0.0)
	_apply_lane_assist(steer, delta)
	_slip_past_corner(steer, delta)

	_fall_speed = -velocity.y
	var wanted: Vector3 = velocity
	var before: Vector3 = global_position
	move_and_slide()
	_keep_carry_speed(wanted)
	_update_ground()
	_update_snag(steer, before, delta)
	_update_steps(before)
	_recover_if_stuck(delta)

	if steer.length_squared() > 0.01 and pounce_timer <= 0.0:
		facing = _turn_toward(facing, steer.normalized(), deg_to_rad(900.0) * delta)


func _tick_timers(delta: float) -> void:
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	_duck_hold = maxf(_duck_hold - delta, 0.0)
	_skid_cooldown = maxf(_skid_cooldown - delta, 0.0)
	skid_timer = maxf(skid_timer - delta, 0.0)
	slide_timer = maxf(slide_timer - delta, 0.0)
	pounce_cooldown = maxf(pounce_cooldown - delta, 0.0)
	_vault_cooldown = maxf(_vault_cooldown - delta, 0.0)


func _accelerate(steer: Vector3, delta: float) -> void:
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var target: Vector3 = steer * max_speed()
	var rate: float = ACCELERATION if steer.length_squared() > 0.0001 else DECELERATION
	if airborne:
		rate = AIR_ACCELERATION
		if _leap_speed_cap < INF and steer.length_squared() < 0.01:
			target = flat
	elif skid_timer > 0.0:
		rate = SKID_ACCELERATION
	flat = flat.move_toward(target, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z


# --- Jump ---------------------------------------------------------------


func _try_jump() -> void:
	if _jump_buffer <= 0.0 or not controls_enabled or (airborne and _coyote <= 0.0):
		return
	# Suppress jumps into undersides: the full body needs room above.
	if _has_headroom():
		_take_off()


func _take_off() -> void:
	_jump_buffer = 0.0
	pounce_timer = 0.0
	slide_timer = 0.0
	_duck_hold = 0.0
	_vaulting = false
	_set_low(false)
	_launch(JUMP_SPEED)
	jumped.emit()


func _launch(speed: float) -> void:
	velocity.y = speed
	airborne = true
	_coyote = 0.0
	_ledge_used = false
	_carry_speed = horizontal_speed()
	floor_snap_length = 0.0


func _has_headroom() -> bool:
	if not can_stand():
		return false
	var query: PhysicsShapeQueryParameters3D = _probe_query(
		_stand_probe, global_position, STAND_HEIGHT
	)
	query.motion = Vector3.UP * 0.4
	return get_world_3d().direct_space_state.cast_motion(query)[0] >= 0.99


## Lifts late or slightly short jumps over a marked lip.
func _assist_ledge(steer: Vector3) -> void:
	if _ledge_used or steer.length_squared() < 0.04:
		return
	var ahead: Vector3 = global_position + steer.normalized() * (BODY_RADIUS + 0.16)
	for item: RoomLayout.Furniture in _furniture:
		if item.over_label.is_empty() or not item.contains(ahead) or item.contains(global_position):
			continue
		var origin: Vector3 = Vector3(ahead.x, global_position.y + LEDGE_REACH, ahead.z)
		var hit: Dictionary = _ray(origin, origin + Vector3.DOWN * LEDGE_REACH)
		if hit.is_empty() or hit["normal"].y < 0.7:
			continue
		var rise: float = hit["position"].y - global_position.y
		if rise <= 0.01:
			continue
		var needed: float = sqrt(2.0 * GRAVITY * (rise + 0.07))
		if velocity.y < needed:
			velocity.y = needed
			_ledge_used = true
		return


## Rising along a face stops the horizontal motion. Give it back once clear,
## so a late vault still carries over the lip.
func _keep_carry_speed(wanted: Vector3) -> void:
	if not airborne or controls_enabled == false:
		return
	var flat_wanted: Vector3 = Vector3(wanted.x, 0.0, wanted.z)
	if is_on_wall() and move_input.length_squared() > 0.04 and velocity.y > -2.0:
		velocity.x = move_input.x * minf(_carry_speed, max_speed())
		velocity.z = move_input.z * minf(_carry_speed, max_speed())
	else:
		_carry_speed = maxf(_carry_speed, flat_wanted.length())


# --- Automatic vault ----------------------------------------------------


## Leaps by himself when he is steered into something he has to go over. The
## takeoff is timed so the paws reach the lip as he does.
func _try_auto_vault(steer: Vector3, delta: float) -> void:
	if steer.length() < VAULT_MIN_STEER:
		_vault_refused = &""
		_vault_target = &""
		return
	if airborne or duck_held or pounce_timer > 0.0 or not controls_enabled:
		_vault_target = &""
		return
	if _vault_refused != &"" and _flat_distance(_vault_from) > VAULT_PROGRESS:
		_vault_refused = &""
	var heading: Vector3 = steer.normalized()
	var ahead: VaultFinder.Obstacle = VaultFinder.find_ahead(
		_furniture, global_position, heading, BODY_RADIUS, VAULT_LOOKAHEAD
	)
	if ahead == null or ahead.item.id == _vault_refused:
		_vault_target = &""
		return
	if ahead.item.id != _vault_target:
		_vault_target = ahead.item.id
		_vault_intent = 0.0
	_vault_intent += delta
	if _vault_intent < VAULT_INTENT or _vault_cooldown > 0.0:
		return
	if not _should_vault(ahead, heading) or not _has_headroom():
		return
	_vault_from = global_position
	_vault_id = ahead.item.id
	_vault_cooldown = VAULT_COOLDOWN
	_vault_target = &""
	_take_off()
	_vaulting = true
	_carry_speed = maxf(_carry_speed, VAULT_CARRY)


func _should_vault(ahead: VaultFinder.Obstacle, heading: Vector3) -> bool:
	# Stuck against it, whatever the angle or the way through below.
	if _snag_time >= SNAG_TIME and ahead.distance < 0.10:
		return true
	# 8 t - 16 t^2 = rise, solved for the way up.
	var climb: float = ahead.rise + VAULT_AIR_GAP
	var rise_time: float = (
		(JUMP_SPEED - sqrt(maxf(JUMP_SPEED * JUMP_SPEED - 2.0 * GRAVITY * climb, 0.0))) / GRAVITY
	)
	var closing: float = maxf(velocity.dot(heading), 0.0)
	if ahead.distance > closing * rise_time + 0.03 or not _is_squarely_ahead(ahead):
		return false
	return (
		ahead.item.under_label.is_empty()
		or over_targets.has(ahead.item.id)
		or not _low_body_fits(ahead, heading)
	)


## False when he only brushes past or would clip a corner.
func _is_squarely_ahead(ahead: VaultFinder.Obstacle) -> bool:
	var limit: float = VAULT_ANGLE_WANTED if over_targets.has(ahead.item.id) else VAULT_ANGLE
	return ahead.squareness >= cos(limit) and ahead.chord >= VAULT_MIN_CHORD


## True when the opening below `ahead` takes the ducked body, allowing for the
## sideways help of the lane assist.
func _low_body_fits(ahead: VaultFinder.Obstacle, heading: Vector3) -> bool:
	var through: Vector3 = heading * (maxf(ahead.distance, 0.0) + DUCK_ENTRY_DEPTH)
	for offset: float in [0.0, 0.11, -0.11, 0.22, -0.22]:
		if _cast(_low_probe, LOW_HEIGHT, through, heading.cross(Vector3.UP) * offset) >= 0.99:
			return true
	return false


## True when the top ahead is the way to go, so he should not fold for it.
func _is_vaulting_next(heading: Vector3) -> bool:
	if duck_held or over_targets.is_empty() or move_input.length() < VAULT_MIN_STEER:
		return false
	var ahead: VaultFinder.Obstacle = VaultFinder.find_ahead(
		_furniture, global_position, heading, BODY_RADIUS, DUCK_LOOKAHEAD + 0.1
	)
	return (
		ahead != null and over_targets.has(ahead.item.id) and _is_squarely_ahead(ahead)
		and ahead.item.id != _vault_refused
	)


func _update_snag(steer: Vector3, before: Vector3, delta: float) -> void:
	var pushing: bool = steer.length() >= VAULT_MIN_STEER and not airborne and pounce_timer <= 0.0
	# Touching something while turning away from it is no snag.
	var blocked: bool = is_on_wall() and get_wall_normal().dot(steer) < -SNAG_FACING
	if pushing and blocked and _flat_distance(before) < SNAG_SPEED * delta:
		_snag_time += delta
	else:
		_snag_time = 0.0


## Head-on against a leg or a box corner there is nothing to slide along, so
## step toward the nearest side that lets him carry on.
func _slip_past_corner(steer: Vector3, delta: float) -> void:
	_slip_left = maxf(_slip_left - delta, 0.0)
	if airborne or pounce_timer > 0.0 or steer.length() < VAULT_MIN_STEER:
		_slip_left = 0.0
		return
	if _snag_time > 0.0 and _slip_left <= 0.0:
		_slip = _find_slip(steer.normalized())
		_slip_left = SLIP_HOLD if _slip != Vector3.ZERO else 0.0
	if _slip_left > 0.0:
		# Top up to the slip speed. Adding it every tick would fling him.
		var missing: float = SLIP_SPEED - velocity.dot(_slip)
		if missing > 0.0:
			velocity += _slip * missing


func _find_slip(heading: Vector3) -> Vector3:
	# Already turned away from whatever caught him.
	if _cast(_low_probe, LOW_HEIGHT, heading * 0.06) >= 0.99:
		return Vector3.ZERO
	var side: Vector3 = heading.cross(Vector3.UP)
	var step: float = 0.06
	while step <= SLIP_REACH:
		for direction: Vector3 in [side, -side]:
			var aside: Vector3 = direction * step
			if _cast(_low_probe, LOW_HEIGHT, aside) < 0.99:
				continue
			if _cast(_low_probe, LOW_HEIGHT, heading * 0.4, aside) >= 0.99:
				return direction
		step += 0.06
	return Vector3.ZERO


func _flat_distance(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


# --- Duck ---------------------------------------------------------------


func _update_low(steer: Vector3) -> void:
	if airborne:
		if is_low and can_stand():
			_set_low(false)
		return
	var wants_low: bool = controls_enabled and duck_held
	if _needs_low(steer):
		wants_low = true
		_duck_hold = DUCK_HOLD
	if wants_low and not is_low:
		if horizontal_speed() > 3.0:
			slide_timer = SLIDE_TIME
		_set_low(true)
	elif is_low and not wants_low and _duck_hold <= 0.0 and can_stand():
		_set_low(false)


## Auto-duck: low when a cover is overhead, or when the standing body would
## bump something ahead that the low body slips under.
func _needs_low(steer: Vector3) -> bool:
	if _cover_overhead():
		return true
	var heading: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if steer.length_squared() > 0.04:
		heading = steer
	elif heading.length() < 0.6:
		return false
	heading = heading.normalized()
	# All furniture is axis aligned, so its tunnels are too.
	var off_axis: float = minf(
		acos(clampf(absf(heading.x), 0.0, 1.0)), acos(clampf(absf(heading.z), 0.0, 1.0))
	)
	if _is_vaulting_next(heading):
		return false
	var reach: float = DUCK_LOOKAHEAD if off_axis <= DUCK_ENTRY_ANGLE else DUCK_LOOKAHEAD_ANGLED
	return _low_entrance_ahead(heading, reach)


func _low_entrance_ahead(heading: Vector3, reach: float) -> bool:
	var stand_travel: float = _cast(_stand_probe, STAND_HEIGHT, heading * reach) * reach
	if stand_travel >= reach - 0.01:
		return false
	var through: Vector3 = heading * (stand_travel + DUCK_ENTRY_DEPTH)
	for offset: float in _lane_offsets():
		var side: Vector3 = heading.cross(Vector3.UP) * offset
		if _cast(_low_probe, LOW_HEIGHT, through, side) < 0.99:
			continue
		# If he could also walk past upright, it is a corner and not a tunnel.
		return _cast(_stand_probe, STAND_HEIGHT, through, side) < 0.99
	return false


func _lane_offsets() -> Array[float]:
	return [0.0, LANE_BIAS * 0.5, -LANE_BIAS * 0.5, LANE_BIAS, -LANE_BIAS]


func _cover_overhead() -> bool:
	for item: RoomLayout.Furniture in _furniture:
		if not item.under_label.is_empty() and item.contains(global_position, BODY_RADIUS):
			if global_position.y < item.underside - LOW_HEIGHT + 0.02:
				return true
	return false


## Nudges a low Ozzie toward the middle of a narrow opening so table and chair
## legs do not catch him.
func _apply_lane_assist(steer: Vector3, _delta: float) -> void:
	if not is_low or airborne or pounce_timer > 0.0 or steer.length_squared() < 0.04:
		return
	var heading: Vector3 = steer.normalized()
	for item: RoomLayout.Furniture in _furniture:
		if item.under_label.is_empty():
			continue
		var local: Vector3 = global_position - item.position
		var along_z: bool = absf(heading.z) >= absf(heading.x)
		var half_along: float = (item.size.z if along_z else item.size.x) * 0.5
		var half_across: float = (item.size.x if along_z else item.size.z) * 0.5
		var along: float = local.z if along_z else local.x
		var across: float = local.x if along_z else local.z
		var forward: float = heading.z if along_z else heading.x
		var in_reach: bool = (
			absf(along) < half_along + DUCK_LOOKAHEAD
			and (absf(along) < half_along or along * forward < 0.0)
		)
		if not in_reach or acos(minf(absf(forward), 1.0)) > DUCK_ENTRY_ANGLE:
			continue
		# Free half-width between the legs, less the body and a little air.
		var free: float = half_across - 0.10 - BODY_RADIUS - 0.03
		var excess: float = absf(across) - free
		if excess <= 0.0 or excess > LANE_BIAS + 0.10:
			continue
		var push: float = -signf(across) * minf(excess / 0.10, 1.6)
		if along_z:
			velocity.x = push
		else:
			velocity.z = push
		return


func _set_low(low: bool) -> void:
	if _collision != null:
		_collision.shape = _low_shape if low else _stand_shape
	if low != is_low:
		is_low = low
		low_changed.emit(low)


# --- Pounce -------------------------------------------------------------


func _start_pounce() -> void:
	var direction: Vector3 = Vector3(move_input.x, 0.0, move_input.z)
	var to_target: Vector3 = Vector3.ZERO
	if pounce_target.is_finite():
		to_target = pounce_target - global_position
		to_target.y = 0.0
	if direction.length_squared() < 0.04:
		direction = to_target if to_target.length_squared() > 0.01 else facing
	elif pounce_target_teasing and to_target.length_squared() > 0.01:
		direction = _turn_toward(direction.normalized(), to_target.normalized(), POUNCE_AIM_ASSIST)
	_pounce_direction = direction.normalized()
	facing = _pounce_direction
	pounce_timer = POUNCE_TIME
	pounce_cooldown = POUNCE_COOLDOWN
	pounced.emit(_pounce_direction)


# --- Skids --------------------------------------------------------------


func _update_skid(steer: Vector3, delta: float) -> void:
	if steer.length_squared() < 0.04 or airborne:
		_heading_history.clear()
		return
	var angle: float = atan2(steer.x, steer.z)
	_heading_history.append(Vector2(angle, _clock))
	while _heading_history[0].y < _clock - SKID_WINDOW:
		_heading_history.remove_at(0)
	if _skid_cooldown > 0.0 or horizontal_speed() < SKID_MIN_SPEED or delta <= 0.0:
		return
	var turn: float = 0.0
	for past: Vector2 in _heading_history:
		var difference: float = angle_difference(past.x, angle)
		if absf(difference) > absf(turn):
			turn = difference
	if absf(turn) < SKID_ANGLE:
		return
	skid_sign = signf(turn)
	skid_timer = 0.15
	_skid_cooldown = SKID_COOLDOWN
	_heading_history.clear()
	skidded.emit(skid_sign)


# --- Ground -------------------------------------------------------------


func _update_ground() -> void:
	var on_ground: bool = is_on_floor() and velocity.y <= 0.1
	if on_ground:
		_read_support()
	if on_ground and airborne:
		airborne = false
		floor_snap_length = 0.12
		_leap_speed_cap = INF
		_carry_speed = 0.0
		if _vaulting and _flat_distance(_vault_from) < VAULT_PROGRESS:
			_vault_refused = _vault_id
		_vaulting = false
		_vault_cooldown = VAULT_COOLDOWN
		landed.emit(surface, _fall_speed, support_id)
	elif not on_ground and not airborne:
		airborne = true
		_coyote = COYOTE_TIME
		_ledge_used = false
	_update_bounce()
	if on_ground and support_id == &"" and not is_low:
		_last_clear = global_position


## Blanket landings give one free rebound, rearmed after leaving the pile.
func _update_bounce() -> void:
	var blanket: RoomLayout.Furniture = RoomLayout.find(_furniture, &"blanket")
	if not blanket.contains(global_position, 0.15):
		_bounce_armed = true
		return
	if airborne or not _bounce_armed or support_id != &"blanket" or not controls_enabled:
		return
	# A soft walk-up only bounces from the springy center.
	if _fall_speed < 2.0 and not blanket.contains(global_position, -0.32):
		return
	_bounce_armed = false
	# A buffered jump replaces the rebound with the full arc.
	if _jump_buffer > 0.0:
		_jump_buffer = 0.0
		_launch(JUMP_SPEED)
	else:
		_launch(sqrt(2.0 * GRAVITY * BOUNCE_HEIGHT))
	bounced.emit()


func _read_support() -> void:
	var from: Vector3 = global_position + Vector3.UP * 0.12
	var hit: Dictionary = _ray(from, from + Vector3.DOWN * 0.3)
	if hit.is_empty():
		for index: int in get_slide_collision_count():
			var contact: KinematicCollision3D = get_slide_collision(index)
			if contact.get_normal().y > 0.6:
				_apply_support(contact.get_collider())
				return
		return
	_apply_support(hit["collider"])


func _apply_support(collider: Object) -> void:
	support_id = collider.get_meta(&"furniture_id", &"")
	surface = collider.get_meta(&"surface", &"tile")
	if support_id == &"" and RoomLayout.on_rug(global_position):
		surface = &"rug"


func _update_steps(before: Vector3) -> void:
	if airborne or pounce_timer > 0.0:
		return
	_step_distance += Vector2(
		global_position.x - before.x, global_position.z - before.z
	).length()
	var stride: float = STEP_LENGTH * (0.7 if is_low else 1.0)
	if _step_distance >= stride:
		_step_distance = fmod(_step_distance, stride)
		footstep.emit(surface)


func _recover_if_stuck(delta: float) -> void:
	var outside: bool = (
		global_position.y < -0.05
		or absf(global_position.x) > RoomLayout.HALF_X
		or absf(global_position.z) > RoomLayout.HALF_Z
	)
	if _probe_overlaps(_low_probe, global_position, LOW_HEIGHT, 0.8):
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if not outside and _stuck_time < 0.3:
		return
	recoveries += 1
	_stuck_time = 0.0
	global_position = _last_clear + Vector3.UP * 0.02
	velocity = Vector3.ZERO
	_set_low(false)
	_set_low(not can_stand())
	reset_physics_interpolation()


# --- Queries ------------------------------------------------------------


## A chamfered 12-sided column. Paws stay on y = 0 when the height changes.
static func _build_body_shape(height: float) -> ConvexPolygonShape3D:
	var points: PackedVector3Array = []
	var rings: Array[Vector2] = [
		Vector2(0.0, BODY_RADIUS - 0.05),
		Vector2(0.05, BODY_RADIUS),
		Vector2(height - 0.05, BODY_RADIUS),
		Vector2(height, BODY_RADIUS - 0.06),
	]
	for ring: Vector2 in rings:
		for side: int in 12:
			var angle: float = TAU * (side + 0.5) / 12.0
			points.append(Vector3(cos(angle) * ring.y, ring.x, sin(angle) * ring.y))
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	return shape


static func _build_probe(height: float) -> CylinderShape3D:
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = BODY_RADIUS - 0.015
	shape.height = height - 0.07
	shape.margin = 0.0
	return shape


func _probe_query(
	shape: CylinderShape3D, at: Vector3, height: float
) -> PhysicsShapeQueryParameters3D:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# The probe hovers 5 cm above the paws so floors and slopes do not count.
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (0.055 + (height - 0.07) * 0.5))
	query.collision_mask = ROOM_MASK
	query.exclude = [get_rid()]
	return query


func _probe_overlaps(
	shape: CylinderShape3D, at: Vector3, height: float, scale_factor: float = 1.0
) -> bool:
	var query: PhysicsShapeQueryParameters3D = _probe_query(shape, at, height)
	if scale_factor != 1.0:
		var smaller: CylinderShape3D = CylinderShape3D.new()
		smaller.radius = shape.radius * scale_factor
		smaller.height = shape.height * scale_factor
		smaller.margin = 0.0
		query.shape = smaller
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Fraction of `motion` the probe covers before touching the room.
func _cast(
	shape: CylinderShape3D, height: float, motion: Vector3, offset: Vector3 = Vector3.ZERO
) -> float:
	var query: PhysicsShapeQueryParameters3D = _probe_query(
		shape, global_position + offset, height
	)
	query.motion = motion
	return get_world_3d().direct_space_state.cast_motion(query)[0]


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, ROOM_MASK)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


static func _turn_toward(from: Vector3, to: Vector3, max_angle: float) -> Vector3:
	var start: float = atan2(from.x, from.z)
	var step: float = clampf(
		angle_difference(start, atan2(to.x, to.z)), -max_angle, max_angle
	)
	return Vector3(sin(start + step), 0.0, cos(start + step))
