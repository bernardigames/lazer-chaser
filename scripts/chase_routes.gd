extends RefCounted
## The set-pieces the laser leads Ozzie through: approach, crossing and exit
## points on the measured room. The director links them with floor paths.

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")

## FLOOR stays on the tiles, even below a table. SURFACE hugs whatever is on
## top and climbs its faces. WALL follows the 3D points exactly.
enum Mode { FLOOR, SURFACE, WALL }


class Crossing:
	var id: StringName
	var family: RoomLayout.Family
	## Obstacles this uses, so the director can offer fresh ones.
	var obstacles: Array[StringName]
	var points: PackedVector2Array
	var mode: Mode
	## Extra appeal when choosing. Zero is neutral.
	var charm: float

	func _init(
		crossing_id: StringName,
		crossing_family: RoomLayout.Family,
		used: Array[StringName],
		path: PackedVector2Array,
		path_mode: Mode,
		appeal: float = 0.0
	) -> void:
		id = crossing_id
		family = crossing_family
		obstacles = used
		points = path
		mode = path_mode
		charm = appeal

	func entrance() -> Vector2:
		return points[0]

	func exit() -> Vector2:
		return points[points.size() - 1]

	func entry_direction() -> Vector2:
		return (points[1] - points[0]).normalized()

	func reversed() -> Crossing:
		var back: PackedVector2Array = points.duplicate()
		back.reverse()
		return Crossing.new(StringName(String(id) + "_back"), family, obstacles, back, mode, charm)


static func build() -> Array[Crossing]:
	var over: RoomLayout.Family = RoomLayout.Family.OVER
	var under: RoomLayout.Family = RoomLayout.Family.UNDER
	var around: RoomLayout.Family = RoomLayout.Family.AROUND
	var one_way: Array[Crossing] = [
		Crossing.new(&"coffee_under", under, [&"coffee_table"],
			[Vector2(-2.0, -1.30), Vector2(-2.0, -0.85), Vector2(-2.0, 0.75), Vector2(-2.0, 1.20)],
			Mode.FLOOR, 0.3),
		Crossing.new(&"coffee_under_long", under, [&"coffee_table"],
			[Vector2(-0.45, -0.10), Vector2(-3.55, -0.10)], Mode.FLOOR),
		Crossing.new(&"coffee_over", over, [&"coffee_table"],
			[Vector2(-2.0, -1.30), Vector2(-2.0, 1.20)], Mode.SURFACE),
		Crossing.new(&"coffee_over_long", over, [&"coffee_table"],
			[Vector2(-0.45, -0.10), Vector2(-3.55, -0.10)], Mode.SURFACE),
		Crossing.new(&"dining_dash", under, [&"dining_table", &"chair_north", &"chair_south"],
			[Vector2(3.60, -2.80), Vector2(3.60, 2.80)], Mode.FLOOR, 0.5),
		Crossing.new(&"dining_under_side", under, [&"dining_table"],
			[Vector2(1.95, 0.0), Vector2(5.25, 0.0)], Mode.FLOOR),
		Crossing.new(&"dining_over", over, [&"dining_table"],
			[Vector2(1.95, 0.0), Vector2(5.25, 0.0)], Mode.SURFACE, -0.4),
		Crossing.new(&"couch_vault", over, [&"couch"],
			[Vector2(-2.0, -1.90), Vector2(-2.0, -4.30)], Mode.SURFACE, 0.4),
		Crossing.new(&"couch_hop", over, [&"couch"],
			[Vector2(-3.05, -1.90), Vector2(-2.70, -2.85), Vector2(-1.25, -2.85),
			Vector2(-0.80, -1.90)], Mode.SURFACE, 0.4),
		Crossing.new(&"ottoman_side", over, [&"ottoman"],
			[Vector2(1.45, 2.85), Vector2(-1.05, 2.85)], Mode.SURFACE, 0.2),
		Crossing.new(&"ottoman_through", over, [&"ottoman"],
			[Vector2(0.20, 1.80), Vector2(0.20, 3.95)], Mode.SURFACE),
		Crossing.new(&"blanket_side", over, [&"blanket"],
			[Vector2(-2.70, 2.60), Vector2(-5.30, 2.60)], Mode.SURFACE, 0.3),
		Crossing.new(&"blanket_through", over, [&"blanket"],
			[Vector2(-4.0, 1.45), Vector2(-4.0, 3.75)], Mode.SURFACE, 0.2),
		Crossing.new(&"tote_loop", around, [&"tote"],
			_smooth([Vector2(0.45, -1.72), Vector2(1.25, -1.92), Vector2(1.48, -2.65),
			Vector2(1.25, -3.38), Vector2(0.45, -3.58)]), Mode.FLOOR, 0.5),
		Crossing.new(&"side_table_loop", around, [&"side_table"],
			_smooth([Vector2(-4.55, -2.05), Vector2(-5.38, -2.30), Vector2(-5.48, -3.10),
			Vector2(-5.38, -3.95), Vector2(-4.55, -4.18)]), Mode.FLOOR, 0.2),
		Crossing.new(&"ottoman_loop_east", around, [&"ottoman"],
			_smooth([Vector2(0.10, 1.90), Vector2(1.10, 2.02), Vector2(1.38, 2.85),
			Vector2(1.10, 3.72), Vector2(0.10, 3.86)]), Mode.FLOOR),
		Crossing.new(&"ottoman_loop_west", around, [&"ottoman"],
			_smooth([Vector2(0.30, 1.90), Vector2(-0.70, 2.02), Vector2(-0.98, 2.85),
			Vector2(-0.70, 3.72), Vector2(0.30, 3.86)]), Mode.FLOOR),
		Crossing.new(&"chair_south_loop", around, [&"chair_south"],
			_smooth([Vector2(5.0, 0.90), Vector2(4.72, 1.75), Vector2(4.35, 2.48),
			Vector2(3.60, 2.72), Vector2(2.75, 2.35), Vector2(2.50, 1.45)]), Mode.FLOOR, 0.2),
		Crossing.new(&"chair_north_loop", around, [&"chair_north"],
			_smooth([Vector2(5.0, -0.90), Vector2(4.72, -1.75), Vector2(4.35, -2.48),
			Vector2(3.60, -2.72), Vector2(2.75, -2.35), Vector2(2.50, -1.45)]), Mode.FLOOR, 0.2),
	]
	var all: Array[Crossing] = []
	for crossing: Crossing in one_way:
		all.append(crossing)
		all.append(crossing.reversed())
	return all


static func find(all: Array[Crossing], id: StringName) -> Crossing:
	for crossing: Crossing in all:
		if crossing.id == id:
			return crossing
	return null


## Catmull-Rom through the authored points.
static func _smooth(points: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = []
	for index: int in points.size() - 1:
		var before: Vector2 = points[maxi(index - 1, 0)]
		var after: Vector2 = points[mini(index + 2, points.size() - 1)]
		for step: int in 5:
			result.append(points[index].cubic_interpolate(
				points[index + 1], before, after, step / 5.0
			))
	result.append(points[points.size() - 1])
	return result
