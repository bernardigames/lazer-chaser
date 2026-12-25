extends RefCounted
## Moves the laser tip along a leg while it hugs real surfaces.
##
## Heights come from rays against the room colliders. When the surface steps up
## or down, the tip climbs or drops along the face instead of jumping, so its
## travel speed stays honest. It also keeps the breadcrumb trail that measures
## how far behind Ozzie is.

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const ChaseRoutes: GDScript = preload("res://scripts/chase_routes.gd")

const STEP: float = 0.025
const FACE_STEP: float = 0.045
const CRUMB_GAP: float = 0.10
const CRUMB_LIMIT: int = 80


class Leg:
	enum Kind { LINK, CROSSING, FLOURISH }
	var kind: Kind
	var mode: ChaseRoutes.Mode
	var points: PackedVector3Array
	var crossing: ChaseRoutes.Crossing

	func _init(
		leg_kind: Kind, leg_mode: ChaseRoutes.Mode, path: PackedVector3Array,
		source: ChaseRoutes.Crossing = null
	) -> void:
		kind = leg_kind
		mode = leg_mode
		points = path
		crossing = source


var position: Vector3 = RoomLayout.OPENING_DOT
var normal: Vector3 = Vector3.UP
## Unit direction of the last move.
var heading: Vector3 = Vector3.BACK
var travelled: float = 0.0
var leg: Leg
var next_point: int = 0

var _space: PhysicsDirectSpaceState3D
var _surface_normal: Vector3 = Vector3.UP
## Trail points, with the distance travelled in w.
var _crumbs: Array[Vector4] = []


func reset(space: PhysicsDirectSpaceState3D, start: Vector3) -> void:
	_space = space
	position = start
	normal = Vector3.UP
	travelled = 0.0
	leg = null
	next_point = 0
	_crumbs.clear()
	_drop_crumb()


func start_leg(new_leg: Leg) -> void:
	leg = new_leg
	next_point = 0


func leg_finished() -> bool:
	return leg == null or next_point >= leg.points.size()


## Flat distance left on the current leg.
func remaining() -> float:
	if leg_finished():
		return 0.0
	var total: float = _flat(position).distance_to(_flat(leg.points[next_point]))
	for index: int in range(next_point + 1, leg.points.size()):
		total += _flat(leg.points[index - 1]).distance_to(_flat(leg.points[index]))
	return total


## Travels up to `distance` meters. Returns what is left after the leg ends.
func advance(distance: float) -> float:
	while distance > 0.0001 and not leg_finished():
		var used: float = _step(minf(distance, STEP))
		distance -= used
		travelled += used
		if travelled - _crumbs[-1].w >= CRUMB_GAP:
			_drop_crumb()
	return maxf(distance, 0.0)


func _step(length: float) -> float:
	var target: Vector3 = leg.points[next_point]
	if leg.mode == ChaseRoutes.Mode.WALL:
		var offset: Vector3 = target - position
		if offset.length() <= length:
			position = target
			next_point += 1
			return maxf(offset.length(), 0.001)
		heading = offset.normalized()
		position += heading * length
		normal = _wall_normal() if position.y > 0.02 else Vector3.UP
		return length

	var flat: Vector3 = Vector3(target.x - position.x, 0.0, target.z - position.z)
	if flat.length() < 0.004:
		# Finish any climb down before moving on.
		var settle: float = _height_at(position)
		if absf(settle - position.y) > 0.004:
			position.y = move_toward(position.y, settle, length)
			return length
		next_point += 1
		return 0.001
	var direction: Vector3 = flat.normalized()
	heading = direction
	var ahead: Vector3 = position + direction * minf(length, flat.length())
	var height: float = _height_at(ahead)
	if height > position.y + FACE_STEP:
		position.y = minf(position.y + length, height)
		normal = -direction
		return length
	if height < position.y - FACE_STEP:
		# Step past the lip first so the tip slides down the outside.
		position.x = ahead.x
		position.z = ahead.z
		position.y = maxf(position.y - length, height)
		normal = direction
		return length
	position = Vector3(ahead.x, height, ahead.z)
	normal = _surface_normal
	return minf(length, flat.length())


func _height_at(point: Vector3) -> float:
	_surface_normal = Vector3.UP
	# On the floor route, ignore tops overhead. If the tip is still up on
	# something, treat it as a surface until it has climbed down.
	if leg.mode == ChaseRoutes.Mode.FLOOR and position.y < 0.03:
		return 0.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(point.x, 2.0, point.z), Vector3(point.x, -0.2, point.z), 1
	)
	var hit: Dictionary = _space.intersect_ray(query)
	if hit.is_empty():
		return 0.0
	_surface_normal = hit["normal"]
	return hit["position"].y


func _wall_normal() -> Vector3:
	if absf(position.x) > RoomLayout.HALF_X - 0.1:
		return Vector3(-signf(position.x), 0.0, 0.0)
	return Vector3(0.0, 0.0, -signf(position.z))


func _drop_crumb() -> void:
	_crumbs.append(Vector4(position.x, position.y, position.z, travelled))
	if _crumbs.size() > CRUMB_LIMIT:
		_crumbs.remove_at(0)


## Distance from `point` to the tip along the route already drawn.
func trail_distance(point: Vector3) -> float:
	var crumb: Vector4 = _crumbs[_crumb_beside(point)]
	return travelled - crumb.w + Vector2(crumb.x - point.x, crumb.z - point.z).length()


## Index of the trail point nearest to `point`.
func _crumb_beside(point: Vector3) -> int:
	var nearest: float = INF
	for crumb: Vector4 in _crumbs:
		nearest = minf(nearest, Vector2(crumb.x - point.x, crumb.z - point.z).length())
	# When the route crosses itself, the newer pass counts.
	for index: int in range(_crumbs.size() - 1, -1, -1):
		var crumb: Vector4 = _crumbs[index]
		if Vector2(crumb.x - point.x, crumb.z - point.z).length() <= nearest + 0.08:
			return index
	return 0


## Points `distance` meters or less behind the tip, newest first.
func recent_points(distance: float) -> PackedVector3Array:
	var points: PackedVector3Array = [position]
	for index: int in range(_crumbs.size() - 1, -1, -1):
		var crumb: Vector4 = _crumbs[index]
		if travelled - crumb.w > distance:
			break
		points.append(Vector3(crumb.x, crumb.y, crumb.z))
	return points


## The part of the drawn route that someone at `point` has yet to run, tip
## included, oldest first.
func trail_ahead_of(point: Vector3) -> PackedVector3Array:
	var points: PackedVector3Array = []
	for index: int in range(_crumb_beside(point), _crumbs.size()):
		points.append(Vector3(_crumbs[index].x, _crumbs[index].y, _crumbs[index].z))
	points.append(position)
	return points


func forget_trail() -> void:
	_crumbs.clear()
	_drop_crumb()


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
