extends Node
## Decides where the laser goes next. The chase is the game, so the dot is a
## playmate: it stays a hop ahead, offers Over, Under and Around in turn,
## pauses to invite a pounce and always comes back if Ozzie wanders off.

signal tease_started(at: Vector3)
signal tease_ended(caught: bool)
signal almost(at: Vector3)
signal so_close(at: Vector3)
signal crossing_chosen(crossing: ChaseRoutes.Crossing)

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const RoomNav: GDScript = preload("res://scripts/room_nav.gd")
const ChaseRoutes: GDScript = preload("res://scripts/chase_routes.gd")
const SurfaceWalker: GDScript = preload("res://scripts/surface_walker.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")

enum State { IDLE, CHASE, TEASE, LINGER, COAX, FINISH }

const TARGET_LEAD: float = 2.1
const LEAD_GAIN: float = 2.0
const SPEED_EASE: float = 0.20
const MIN_SPEED: float = 0.6
const MAX_SPEED: float = 5.6
const RAMP_SPEED: float = 0.6
const DART_GAP: float = 0.7
const DART_SPEED: float = 8.0
const LOST_GAP: float = 3.5
const REGAIN_GAP: float = 2.7
const COMMIT_DISTANCE: float = 1.2
const LINGER_RADIUS: float = 0.30
const COAX_DELAY: float = 1.0
const COAX_LEAD: float = 1.35
const COAX_SPEED: float = 2.8

const TEASE_REACH: float = 0.45
const TEASE_LATE_GRACE: float = 0.15
const TEASE_CLOSE: float = 1.65
const TEASE_WIGGLE: Vector2 = Vector2(0.45, 0.35)
const TEASE_MAX_HOLD: float = 1.5
const TEASE_WAIT_CALM: Vector2 = Vector2(6.0, 8.0)
const TEASE_WAIT_HOT: Vector2 = Vector2(4.0, 6.0)
const TEASE_ESCAPE_ROOM: float = 1.0
const FINAL_TEASE_LEAD: float = 3.0
const SO_CLOSE_REACH: float = 0.60
const FLOURISH_CHANCE: float = 0.4
## How far below a measured top the tip may read and still be on it.
const TOP_SLACK: float = 0.05

var state: State = State.IDLE
var walker: SurfaceWalker = SurfaceWalker.new()
## Best estimate of how far Ozzie has to run to the tip.
var gap: float = 0.0
var speed: float = 0.0
## 0 to 1, how far the run has progressed and how full the Zoomies bar is.
var run_progress: float = 0.0
var meter_fraction: float = 0.0
var crossings: Array[ChaseRoutes.Crossing] = []
var nav: RoomNav
## Ids in the order they were completed, for tests and tuning.
var history: Array[StringName] = []
var random: RandomNumberGenerator = RandomNumberGenerator.new()

var _ozzie: Ozzie
var _furniture: Array[RoomLayout.Furniture] = []
var _legs: Array[SurfaceWalker.Leg] = []
var _recent_obstacles: Array[StringName] = []
var _use_count: Dictionary[StringName, int] = {}
var _last_family: RoomLayout.Family = RoomLayout.Family.OVER
var _tease_wait: float = 0.0
var _tease_hold: float = 0.0
var _tease_close_time: float = 0.0
var _tease_center: Vector3 = Vector3.ZERO
var _tease_scored: bool = false
var _tease_grace: float = 0.0
var _dart_time: float = 0.0
var _idle_time: float = 0.0
var _lost_time: float = 0.0
var _so_close_armed: bool = true
var _last_nose: Vector3 = Vector3.ZERO
var _circle_center: Vector3 = Vector3.ZERO
var _circle_angle: float = 0.0
var _clock: float = 0.0
var _final_tease: bool = false
var _final_done: bool = false


func setup(ozzie: Ozzie, furniture: Array[RoomLayout.Furniture]) -> void:
	_ozzie = ozzie
	_furniture = furniture
	nav = RoomNav.new(furniture)
	crossings = ChaseRoutes.build()


func reset() -> void:
	state = State.IDLE
	walker.reset(_ozzie.get_world_3d().direct_space_state, RoomLayout.OPENING_DOT)
	gap = 1.55
	speed = 0.0
	run_progress = 0.0
	meter_fraction = 0.0
	history.clear()
	_legs.clear()
	_recent_obstacles.clear()
	_use_count.clear()
	_last_family = RoomLayout.Family.OVER
	_tease_wait = random.randf_range(4.5, 6.0)
	_tease_grace = 0.0
	_tease_scored = false
	_dart_time = 0.0
	_idle_time = 0.0
	_lost_time = 0.0
	_so_close_armed = true
	_clock = 0.0
	_final_tease = false
	_final_done = false
	_last_nose = _ozzie.nose_position()


## The first departure is fixed: under the coffee table, across the open floor
## and around the tote. Everything after that is chosen on the fly.
func begin_chase() -> void:
	state = State.CHASE
	speed = 2.4
	_queue_crossing(ChaseRoutes.find(crossings, &"coffee_under"))
	_queue_crossing(ChaseRoutes.find(crossings, &"tote_loop"))


## Asks for one last tease on open floor before the clock runs out.
func request_final_tease() -> void:
	_final_tease = true


func finish(at: Vector3) -> void:
	state = State.FINISH
	_circle_center = at
	_legs.clear()
	speed = 0.0


func is_teasing() -> bool:
	return state == State.TEASE


func current_crossing() -> ChaseRoutes.Crossing:
	if walker.leg != null and walker.leg.kind == SurfaceWalker.Leg.Kind.CROSSING:
		if not walker.leg_finished():
			return walker.leg.crossing
	return null


## The set-piece Ozzie is being led to, for prompts and the autoplay bot.
func next_crossing() -> ChaseRoutes.Crossing:
	var current: ChaseRoutes.Crossing = current_crossing()
	if current != null:
		return current
	for leg: SurfaceWalker.Leg in _legs:
		if leg.kind == SurfaceWalker.Leg.Kind.CROSSING:
			return leg.crossing
	return null


## Furniture the chase goes over right now: the dot is on top, is about to
## climb it, or crossed it somewhere Ozzie has not reached yet.
func over_targets() -> Array[StringName]:
	var targets: Array[StringName] = []
	var crossing: ChaseRoutes.Crossing = current_crossing()
	if crossing != null and crossing.family == RoomLayout.Family.OVER:
		targets.append_array(crossing.obstacles)
	var trail: PackedVector3Array = walker.trail_ahead_of(_ozzie.global_position)
	for item: RoomLayout.Furniture in _furniture:
		if item.over_label.is_empty() or targets.has(item.id):
			continue
		for point: Vector3 in trail:
			if point.y >= item.over_height - TOP_SLACK and item.contains(point):
				targets.append(item.id)
				break
	return targets


## 0 calm to 1 frantic.
func energy() -> float:
	return maxf(run_progress, meter_fraction)


func tick(delta: float) -> void:
	_clock += delta
	_dart_time = maxf(_dart_time - delta, 0.0)
	_tease_wait -= delta
	_measure_gap()
	match state:
		State.CHASE:
			_tick_chase(delta)
		State.TEASE:
			_tick_tease(delta)
		State.LINGER:
			_tick_linger(delta)
		State.COAX:
			_tick_coax(delta)
	_check_pounce(delta)
	_check_near_pass()
	_last_nose = _ozzie.nose_position()


# --- Chase ----------------------------------------------------------------


func _measure_gap() -> void:
	var from: Vector3 = _ozzie.global_position
	var tip: Vector3 = walker.position
	var direct: float = Vector2(tip.x - from.x, tip.z - from.z).length()
	var along: float = walker.trail_distance(from)
	gap = direct if has_clear_line() else maxf(along, direct)


## True when nothing solid stands between Ozzie and the tip.
func has_clear_line() -> bool:
	var from: Vector3 = _ozzie.global_position + Vector3.UP * 0.15
	var to: Vector3 = walker.position + walker.normal * 0.06 + Vector3.UP * 0.06
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	return _ozzie.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _tick_chase(delta: float) -> void:
	_watch_for_drift(delta)
	if state != State.CHASE:
		return
	_advance(_chase_speed(delta) * delta)
	if _should_tease():
		_start_tease()


func _chase_speed(delta: float) -> float:
	var direction: Vector3 = walker.heading
	var forward: float = maxf(_ozzie.velocity.x * direction.x + _ozzie.velocity.z * direction.z, 0.0)
	# Around bends his speed still counts, even if it points elsewhere.
	forward = maxf(forward, _ozzie.horizontal_speed() * 0.8)
	var cap: float = MAX_SPEED + RAMP_SPEED * run_progress + RAMP_SPEED * meter_fraction
	var target: float = clampf(
		forward + LEAD_GAIN * (TARGET_LEAD - gap), MIN_SPEED, cap
	)
	# Tops and tunnels are finished briskly before coming back for him.
	if _idle_time > COAX_DELAY:
		target = maxf(target, COAX_SPEED)
	if gap < DART_GAP and _ozzie.horizontal_speed() > 0.8:
		_dart_time = maxf(_dart_time, 0.12)
	if _dart_time > 0.0:
		speed = move_toward(speed, DART_SPEED, 60.0 * delta)
	else:
		speed += (target - speed) * minf(delta / SPEED_EASE * 1.6, 1.0)
	return speed


func _advance(distance: float) -> void:
	for guard: int in 6:
		if walker.leg_finished():
			_begin_next_leg()
		distance = walker.advance(distance)
		if walker.leg_finished() and walker.leg != null:
			_complete_leg(walker.leg)
		if distance <= 0.0001:
			return


func _begin_next_leg() -> void:
	if _legs.is_empty():
		_queue_crossing(_choose_crossing())
	if not _legs.is_empty():
		walker.start_leg(_legs.pop_front())


func _complete_leg(leg: SurfaceWalker.Leg) -> void:
	if leg.kind != SurfaceWalker.Leg.Kind.CROSSING:
		return
	history.append(leg.crossing.id)
	_last_family = leg.crossing.family
	_recent_obstacles.append(leg.crossing.obstacles[0])
	while _recent_obstacles.size() > 2:
		_recent_obstacles.remove_at(0)


## Exit point the next link will start from.
func _planned_end() -> Vector2:
	if not _legs.is_empty():
		var last: Vector3 = _legs[-1].points[-1]
		return Vector2(last.x, last.z)
	if not walker.leg_finished():
		var end: Vector3 = walker.leg.points[-1]
		return Vector2(end.x, end.z)
	return Vector2(walker.position.x, walker.position.z)


func _queue_crossing(crossing: ChaseRoutes.Crossing) -> void:
	if crossing == null:
		return
	for obstacle: StringName in crossing.obstacles:
		_use_count[obstacle] = _use_count.get(obstacle, 0) + 1
	_queue_link(nav.find_path(_planned_end(), crossing.entrance()))
	_legs.append(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.CROSSING, crossing.mode, _lift(crossing.points), crossing
	))
	crossing_chosen.emit(crossing)


func _queue_link(path: PackedVector2Array) -> void:
	if path.size() < 2:
		return
	if random.randf() < FLOURISH_CHANCE and history.size() > 0:
		var split: int = _wall_split(path)
		if split > 0:
			_queue_flourish(path, split)
			return
	_legs.append(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.FLOOR, _lift(path)
	))


## Index of a path point in the visible north lane, or -1.
func _wall_split(path: PackedVector2Array) -> int:
	for index: int in range(1, path.size() - 1):
		if path[index].y < -4.0 and absf(path[index].x - RoomLayout.WINDOW_CENTER.x) < 5.0:
			return index
	return -1


## Runs up the north wall, hooks along it and drops back into the lane.
func _queue_flourish(path: PackedVector2Array, split: int) -> void:
	var at: Vector2 = path[split]
	var along: float = signf(path[split + 1].x - path[split - 1].x)
	var wall_z: float = -RoomLayout.HALF_Z + 0.012
	var before: PackedVector2Array = path.slice(0, split + 1)
	var after: PackedVector2Array = path.slice(split + 1)
	var landing: Vector2 = Vector2(clampf(at.x + along * 0.55, -5.4, 5.4), at.y)
	after.insert(0, landing)
	_legs.append(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.FLOOR, _lift(before)
	))
	_legs.append(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.FLOURISH, ChaseRoutes.Mode.WALL, [
			Vector3(at.x, 0.0, wall_z),
			Vector3(at.x + along * 0.10, 0.30, wall_z),
			Vector3(at.x + along * 0.28, 0.35, wall_z),
			Vector3(at.x + along * 0.45, 0.28, wall_z),
			Vector3(landing.x, 0.0, wall_z),
			Vector3(landing.x, 0.0, landing.y),
		]
	))
	_legs.append(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.FLOOR, _lift(after)
	))


static func _lift(path: PackedVector2Array) -> PackedVector3Array:
	var lifted: PackedVector3Array = []
	for point: Vector2 in path:
		lifted.append(Vector3(point.x, 0.0, point.y))
	return lifted


## Prefers the next family in OVER, UNDER, AROUND order, fresh props and
## entrances about a second away along Ozzie's heading. Picks one of the best
## two so replays differ.
func _choose_crossing() -> ChaseRoutes.Crossing:
	var from: Vector2 = _planned_end()
	var best: ChaseRoutes.Crossing = null
	var second: ChaseRoutes.Crossing = null
	var best_score: float = -INF
	var second_score: float = -INF
	for crossing: ChaseRoutes.Crossing in crossings:
		if _recent_obstacles.has(crossing.obstacles[0]):
			continue
		var score: float = _score_crossing(crossing, from)
		if score > best_score:
			second = best
			second_score = best_score
			best = crossing
			best_score = score
		elif score > second_score:
			second = crossing
			second_score = score
	if second != null and best_score - second_score < 1.6 and random.randf() < 0.42:
		return second
	return best


func _score_crossing(crossing: ChaseRoutes.Crossing, from: Vector2) -> float:
	var path: PackedVector2Array = nav.find_path(from, crossing.entrance())
	if path.is_empty():
		return -INF
	var approach: float = RoomNav.path_length(path)
	# About one second of visible approach at a run, less when frantic.
	var ideal: float = lerpf(3.0, 2.2, run_progress)
	var score: float = crossing.charm - absf(approach - ideal) * 0.85
	if approach < 0.9:
		score -= 2.0
	var next_family: int = _last_family % 3 + 1
	if crossing.family == next_family:
		score += 2.6
	elif crossing.family == _last_family:
		score -= 1.2
	for obstacle: StringName in crossing.obstacles:
		score -= 0.75 * _use_count.get(obstacle, 0) / crossing.obstacles.size()

	var arrive: Vector2 = Vector2.ZERO
	if path.size() >= 2:
		arrive = (path[-1] - path[-2]).normalized()
	# A hairpin into a tunnel or a jump is no fun.
	score += arrive.dot(crossing.entry_direction()) * 1.1
	var run: Vector2 = Vector2(_ozzie.velocity.x, _ozzie.velocity.z)
	if run.length() > 1.0:
		var ozzie_at: Vector2 = Vector2(_ozzie.global_position.x, _ozzie.global_position.z)
		score += run.normalized().dot((crossing.entrance() - ozzie_at).normalized()) * 1.3
	return score


# --- Keeping Ozzie company --------------------------------------------------


func _watch_for_drift(delta: float) -> void:
	var moving: bool = _ozzie.horizontal_speed() > 0.5 or _ozzie.airborne
	_idle_time = 0.0 if moving else _idle_time + delta
	# Turning away counts too: running, but losing ground to the dot.
	var to_tip: Vector3 = walker.position - _ozzie.global_position
	to_tip.y = 0.0
	var toward: float = _ozzie.velocity.dot(to_tip.normalized())
	_lost_time = _lost_time + delta if gap > LOST_GAP and toward < 1.0 else 0.0
	if _committed():
		return
	if _idle_time > COAX_DELAY:
		_start_coax()
	elif gap > LOST_GAP and (_lost_time > 0.35 or gap > LOST_GAP + 1.2):
		_start_linger()


## Inside a crossing, or close enough that it would be rude to change plans.
func _committed() -> bool:
	if walker.leg_finished():
		return false
	if walker.leg.kind == SurfaceWalker.Leg.Kind.LINK:
		return walker.remaining() < COMMIT_DISTANCE and gap < LOST_GAP
	# He stopped to sniff something. A loop on open floor can wait.
	if _idle_time > COAX_DELAY and walker.leg.kind == SurfaceWalker.Leg.Kind.CROSSING:
		return walker.leg.crossing.family != RoomLayout.Family.AROUND
	return true


func _start_linger() -> void:
	state = State.LINGER
	_abandon_plan()
	_circle_center = walker.position
	_circle_angle = 0.0
	_lost_time = 0.0


func _abandon_plan() -> void:
	_legs.clear()
	walker.leg = null


## Circles in place, then drifts back into view if he does not come.
func _tick_linger(delta: float) -> void:
	_lost_time += delta
	if gap < REGAIN_GAP:
		_resume_chase()
		return
	if _ozzie.horizontal_speed() < 0.5 and not _ozzie.airborne:
		_idle_time += delta
	else:
		_idle_time = 0.0
	if _idle_time > COAX_DELAY:
		_start_coax()
		return
	if _lost_time > 0.9:
		if walker.leg_finished():
			_head_for(_spot_near_ozzie(1.9))
			_lost_time = 0.4
		speed = move_toward(speed, 3.4, 12.0 * delta)
		walker.advance(speed * delta)
		_circle_center = walker.position
		return
	_circle(delta)


func _circle(delta: float) -> void:
	if not nav.is_open(Vector2(_circle_center.x, _circle_center.z), 0.25):
		return
	_circle_angle += delta * 5.5
	var target: Vector3 = _circle_center + Vector3(
		sin(_circle_angle) * LINGER_RADIUS, 0.0, (cos(_circle_angle) - 1.0) * LINGER_RADIUS * 0.6
	)
	walker.start_leg(SurfaceWalker.Leg.new(
		SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.FLOOR, [Vector3(target.x, 0.0, target.z)]
	))
	walker.advance(2.2 * delta)
	walker.leg = null


func _start_coax() -> void:
	state = State.COAX
	_abandon_plan()
	_head_for(_spot_near_ozzie(COAX_LEAD))
	_tease_hold = 0.0


## Waits just out of reach, giving a wiggle now and then.
func _tick_coax(delta: float) -> void:
	if not walker.leg_finished():
		speed = move_toward(speed, COAX_SPEED, 10.0 * delta)
		walker.advance(speed * delta)
		if walker.leg_finished():
			_circle_center = walker.position
			_start_tease()
		return
	if _ozzie.horizontal_speed() > 1.0:
		_resume_chase()
		return
	_circle(delta)
	if _tease_wait <= 0.0:
		_start_tease()


## Clear floor near Ozzie, preferring where he is looking.
func _spot_near_ozzie(distance: float) -> Vector2:
	var center: Vector2 = Vector2(_ozzie.global_position.x, _ozzie.global_position.z)
	var ahead: float = atan2(_ozzie.facing.x, _ozzie.facing.z)
	for reach: float in [distance, distance + 0.6, distance + 1.2]:
		for offset: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
			var direction: Vector2 = Vector2(sin(ahead + offset), cos(ahead + offset))
			var spot: Vector2 = center + direction * reach
			if nav.is_open(spot):
				return spot
	return nav.nearest_open(center)


func _head_for(spot: Vector2) -> void:
	var path: PackedVector2Array = nav.find_path(
		Vector2(walker.position.x, walker.position.z), spot
	)
	if path.size() >= 2:
		walker.start_leg(SurfaceWalker.Leg.new(
			SurfaceWalker.Leg.Kind.LINK, ChaseRoutes.Mode.FLOOR, _lift(path)
		))


func _resume_chase() -> void:
	state = State.CHASE
	_idle_time = 0.0
	_lost_time = 0.0
	if walker.leg_finished() or walker.leg.kind == SurfaceWalker.Leg.Kind.LINK and _legs.is_empty():
		walker.leg = null
	walker.forget_trail()


# --- Teasing ----------------------------------------------------------------


func _should_tease() -> bool:
	if _final_tease and not _final_done:
		return _on_open_floor() and gap < 3.0
	if _tease_wait > 0.0 or gap < 1.0 or gap > 2.6 or _ozzie.airborne:
		return false
	if _ozzie.horizontal_speed() < 1.5 or not _on_open_floor() or not has_clear_line():
		return false
	return walker.remaining() >= TEASE_ESCAPE_ROOM


func _on_open_floor() -> bool:
	if walker.position.y > 0.02 or walker.leg_finished():
		return false
	if walker.leg.kind != SurfaceWalker.Leg.Kind.LINK:
		return false
	return nav.is_open(Vector2(walker.position.x, walker.position.z), 0.35)


func _start_tease() -> void:
	state = State.TEASE
	_tease_center = walker.position
	_tease_hold = 0.0
	_tease_close_time = 0.0
	_tease_scored = false
	_dart_time = 0.0
	tease_started.emit(walker.position)


func _tick_tease(delta: float) -> void:
	_tease_hold += delta
	speed = 0.0
	# A quick nervous wiggle around the spot.
	var wiggle: Vector3 = Vector3(sin(_clock * 34.0), 0.0, cos(_clock * 27.0)) * 0.035
	walker.position = _tease_center + wiggle
	var flat: float = Vector2(
		_ozzie.global_position.x - _tease_center.x, _ozzie.global_position.z - _tease_center.z
	).length()
	if flat < TEASE_CLOSE:
		_tease_close_time += delta
	var patience: float = lerpf(TEASE_WIGGLE.x, TEASE_WIGGLE.y, energy())
	var longest: float = TEASE_MAX_HOLD
	if _final_tease:
		patience = 1.2
		longest = 2.2
	elif _ozzie.horizontal_speed() < 0.6:
		# He is still making up his mind.
		patience = 2.4
		longest = 2.6
	if _tease_close_time >= patience or _tease_hold >= longest:
		_end_tease(false)


func _end_tease(caught: bool) -> void:
	walker.position = _tease_center
	_final_done = _final_done or _final_tease
	var calm: bool = energy() < 0.5
	var wait: Vector2 = TEASE_WAIT_CALM if calm else TEASE_WAIT_HOT
	_tease_wait = random.randf_range(wait.x, wait.y)
	_tease_grace = 0.0 if caught else TEASE_LATE_GRACE
	_dart_time = 0.30 if caught else 0.22
	speed = DART_SPEED if caught else DART_SPEED * 0.7
	state = State.CHASE
	_idle_time = 0.0
	if walker.leg_finished():
		walker.leg = null
	tease_ended.emit(caught)


func _check_pounce(delta: float) -> void:
	_tease_grace = maxf(_tease_grace - delta, 0.0)
	var open: bool = state == State.TEASE or _tease_grace > 0.0
	if not open or _tease_scored or _ozzie.pounce_timer <= 0.0:
		return
	var target: Vector3 = _tease_center
	var nose: Vector3 = _ozzie.nose_position()
	var from: Vector2 = Vector2(_last_nose.x, _last_nose.z)
	var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
		Vector2(target.x, target.z), from, Vector2(nose.x, nose.z)
	)
	if closest.distance_to(Vector2(target.x, target.z)) > TEASE_REACH:
		return
	_tease_scored = true
	almost.emit(target)
	if state == State.TEASE:
		_end_tease(true)
	else:
		_dart_time = 0.30
		_tease_grace = 0.0


func _check_near_pass() -> void:
	var tip: Vector3 = walker.position
	var from: Vector3 = _ozzie.nose_position()
	var distance: float = Vector2(tip.x - from.x, tip.z - from.z).length()
	if distance > 1.6:
		_so_close_armed = true
	elif distance < SO_CLOSE_REACH and _so_close_armed and not _tease_scored:
		if absf(from.y - tip.y) < 0.7 and _ozzie.horizontal_speed() > 2.0:
			_so_close_armed = false
			so_close.emit(tip)
