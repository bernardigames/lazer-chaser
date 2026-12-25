extends RefCounted
## Finds floor paths for the laser between obstacles. Lanes keep about a body
## width clear on both sides, so any path is comfortable for Ozzie to follow.

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

const CELL: float = 0.2
const CLEARANCE: float = 0.42

var _grid: AStarGrid2D = AStarGrid2D.new()
var _obstacles: Array[Rect2] = []


func _init(furniture: Array[RoomLayout.Furniture]) -> void:
	for item: RoomLayout.Furniture in furniture:
		_obstacles.append(item.footprint())
	_grid.region = Rect2i(
		0, 0, roundi(RoomLayout.HALF_X * 2.0 / CELL), roundi(RoomLayout.HALF_Z * 2.0 / CELL)
	)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(CELL * 0.5 - RoomLayout.HALF_X, CELL * 0.5 - RoomLayout.HALF_Z)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y: int in _grid.region.size.y:
		for x: int in _grid.region.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not is_open(_grid.get_point_position(cell)):
				_grid.set_point_solid(cell)


## True when a floor point has clear space all around it.
func is_open(point: Vector2, clearance: float = CLEARANCE) -> bool:
	if (
		absf(point.x) > RoomLayout.HALF_X - clearance
		or absf(point.y) > RoomLayout.HALF_Z - clearance
	):
		return false
	for rect: Rect2 in _obstacles:
		var dx: float = maxf(absf(point.x - rect.get_center().x) - rect.size.x * 0.5, 0.0)
		var dy: float = maxf(absf(point.y - rect.get_center().y) - rect.size.y * 0.5, 0.0)
		if dx * dx + dy * dy < clearance * clearance:
			return false
	return true


func line_is_open(from: Vector2, to: Vector2, clearance: float = CLEARANCE - 0.02) -> bool:
	var steps: int = maxi(ceili(from.distance_to(to) / 0.08), 1)
	for step: int in steps + 1:
		if not is_open(from.lerp(to, float(step) / steps), clearance):
			return false
	return true


func nearest_open(point: Vector2) -> Vector2:
	if is_open(point):
		return point
	var best: Vector2 = Vector2.ZERO
	var best_distance: float = INF
	for y: int in _grid.region.size.y:
		for x: int in _grid.region.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if _grid.is_point_solid(cell):
				continue
			var center: Vector2 = _grid.get_point_position(cell)
			var distance: float = center.distance_squared_to(point)
			if distance < best_distance:
				best_distance = distance
				best = center
	return best


## Smooth path from `from` to `to`, both included. Empty when unreachable.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var start: Vector2 = nearest_open(from)
	var goal: Vector2 = nearest_open(to)
	var middle: PackedVector2Array = [start, goal]
	if not line_is_open(start, goal):
		middle = _grid.get_point_path(_cell_at(start), _cell_at(goal))
		if middle.is_empty():
			return []
		middle[0] = start
		middle[middle.size() - 1] = goal
		middle = _round_corners(_pull_tight(middle))
	var path: PackedVector2Array = []
	if from.distance_to(start) > 0.02:
		path.append(from)
	path.append_array(middle)
	if to.distance_to(goal) > 0.02:
		path.append(to)
	return path


static func path_length(path: PackedVector2Array) -> float:
	var total: float = 0.0
	for index: int in range(1, path.size()):
		total += path[index - 1].distance_to(path[index])
	return total


func _cell_at(point: Vector2) -> Vector2i:
	var cell: Vector2i = Vector2i(((point - _grid.offset) / CELL).round())
	cell = cell.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if not _grid.is_point_solid(cell):
		return cell
	# A valid point can round into a blocked cell beside an obstacle.
	var best: Vector2i = cell
	var best_distance: float = INF
	for y: int in range(-2, 3):
		for x: int in range(-2, 3):
			var near: Vector2i = cell + Vector2i(x, y)
			if not _grid.is_in_boundsv(near) or _grid.is_point_solid(near):
				continue
			var distance: float = _grid.get_point_position(near).distance_to(point)
			if distance < best_distance:
				best_distance = distance
				best = near
	return best


func _pull_tight(path: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = [path[0]]
	var anchor: int = 0
	while anchor < path.size() - 1:
		var next: int = path.size() - 1
		while next > anchor + 1 and not line_is_open(path[anchor], path[next]):
			next -= 1
		result.append(path[next])
		anchor = next
	return result


## Two rounds of corner cutting, keeping any corner that would clip.
func _round_corners(path: PackedVector2Array) -> PackedVector2Array:
	var current: PackedVector2Array = path
	for pass_index: int in 2:
		var next: PackedVector2Array = [current[0]]
		for index: int in range(1, current.size() - 1):
			var before: Vector2 = current[index].lerp(current[index - 1], 0.25)
			var after: Vector2 = current[index].lerp(current[index + 1], 0.25)
			if line_is_open(before, after, CLEARANCE - 0.10):
				next.append(before)
				next.append(after)
			else:
				next.append(current[index])
		next.append(current[current.size() - 1])
		current = next
	return current
