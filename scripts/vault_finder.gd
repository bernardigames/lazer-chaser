extends RefCounted
## Finds the piece of furniture Ozzie is about to run into and how high he has
## to rise to clear it.
##
## Pure geometry on the measured room, so walls and untagged solids such as the
## tote can never be picked: only furniture with an `over_label` counts.

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

## Lower steps are walked up, not jumped.
const MIN_RISE: float = 0.08
## The full jump arc peaks at 1.0 m.
const MAX_RISE: float = 0.90
## Blocks this close behind the first face are cleared in the same leap.
const FACE_DEPTH: float = 0.15
## Overlap allowed when he is already pressed against a face.
const TOUCH: float = 0.04


class Obstacle:
	var item: RoomLayout.Furniture
	## Meters the body can travel along the heading before contact.
	var distance: float = INF
	## Height of the face above his paws.
	var rise: float = 0.0
	## How squarely he meets the face: 1 is head-on, 0 is alongside.
	var squareness: float = 0.0
	## Length of his center line over the footprint. Zero only clips a corner.
	var chord: float = 0.0


## Where a line meets a rectangle. `enter` > `leave` means it misses.
class Crossing:
	var enter: float = -INF
	var leave: float = INF
	## Heading component into the face that is met first.
	var squareness: float = 0.0


## Nearest vaultable face within `reach` along `heading`, or null.
static func find_ahead(
	furniture: Array[RoomLayout.Furniture], paws: Vector3, heading: Vector3, radius: float,
	reach: float
) -> Obstacle:
	var nearest: Obstacle = null
	for item: RoomLayout.Furniture in furniture:
		if item.over_label.is_empty() or item.edge_distance(paws) > reach + radius:
			continue
		var found: Obstacle = _face_of(item, paws, heading, radius)
		if found != null and found.distance <= reach:
			if nearest == null or found.distance < nearest.distance:
				nearest = found
	return nearest


static func _face_of(
	item: RoomLayout.Furniture, paws: Vector3, heading: Vector3, radius: float
) -> Obstacle:
	var found: Obstacle = null
	var top: float = 0.0
	for block: RoomLayout.Block in item.blocks:
		# Legs sit below a top. A mound is a ramp he can run up.
		if block.shape == RoomLayout.Shape.LEG or block.shape == RoomLayout.Shape.MOUND:
			continue
		var block_top: float = item.position.y + block.center.y + block.size.y * 0.5
		if block_top - paws.y < MIN_RISE:
			continue
		var met: Crossing = _cross(item.position + block.center, block.size, paws, heading, radius)
		if met.enter > met.leave or met.enter < -TOUCH:
			continue
		if found == null or met.enter < found.distance - FACE_DEPTH:
			top = block_top
		elif met.enter <= found.distance + FACE_DEPTH:
			top = maxf(top, block_top)
		if found == null:
			found = Obstacle.new()
			found.item = item
		if met.enter < found.distance:
			found.distance = met.enter
			found.squareness = met.squareness
	if found == null or top - paws.y > MAX_RISE:
		return null
	found.rise = top - paws.y
	var line: Crossing = _cross(item.position, item.size, paws, heading, 0.0)
	found.chord = maxf(line.leave - maxf(line.enter, 0.0), 0.0)
	return found


## Slab test in the floor plane against a box grown by `grow`.
static func _cross(
	center: Vector3, size: Vector3, from: Vector3, heading: Vector3, grow: float
) -> Crossing:
	var result: Crossing = Crossing.new()
	for axis: int in [Vector3.AXIS_X, Vector3.AXIS_Z]:
		var half: float = size[axis] * 0.5 + grow
		var offset: float = center[axis] - from[axis]
		var along: float = heading[axis]
		if absf(along) < 0.0001:
			if absf(offset) >= half:
				result.enter = INF
				result.leave = -INF
			continue
		var enter: float = offset / along - half / absf(along)
		if enter > result.enter:
			result.enter = enter
			result.squareness = absf(along)
		result.leave = minf(result.leave, offset / along + half / absf(along))
	return result
