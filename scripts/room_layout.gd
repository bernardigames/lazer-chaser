extends RefCounted
## Measured living room from GDD_3D section 2.
##
## Every gameplay system reads this one table: colliders, art placement, trick
## footprints, camera fades and laser routing. Meters, Y up, north is -Z.
## Furniture is axis aligned, so `size` is given in world axes (X, Y, Z).

enum Family { NONE, OVER, UNDER, AROUND }
enum Shape { BOX, LEG, MOUND, BEVEL }

const HALF_X: float = 6.0
const HALF_Z: float = 5.0
const WALL_HEIGHT: float = 3.2

const SPAWN: Vector3 = Vector3(-2.0, 0.46, -3.0)
## Spawn faces the camera and the opening dot.
const SPAWN_FACING: Vector3 = Vector3(0.0, 0.0, 1.0)
const OPENING_DOT: Vector3 = Vector3(-2.0, 0.0, -1.45)

const WINDOW_CENTER: Vector3 = Vector3(2.5, 0.85, -5.0)
const WINDOW_SIZE: Vector3 = Vector3(3.0, 1.95, 0.16)
const RUG_CENTER: Vector3 = Vector3(-2.0, 0.0, 0.10)
const RUG_SIZE: Vector2 = Vector2(3.6, 2.8)


## One collision volume. `center` is relative to the furniture base center.
class Block:
	var center: Vector3
	var size: Vector3
	var shape: Shape
	## Walkable surface material, used for paw sounds: "tile", "wood" or "soft".
	var surface: StringName

	func _init(
		block_center: Vector3, block_size: Vector3, block_shape: Shape, block_surface: StringName
	) -> void:
		center = block_center
		size = block_size
		shape = block_shape
		surface = block_surface


class Furniture:
	var id: StringName
	var model: String
	var position: Vector3
	var yaw_degrees: float = 0.0
	var size: Vector3
	var blocks: Array[Block] = []
	## Trick label when jumped. Empty means not an OVER obstacle.
	var over_label: String = ""
	## Lowest top surface that counts as "on it".
	var over_height: float = 0.0
	## Trick label when crossed below. Empty means not an UNDER obstacle.
	var under_label: String = ""
	var underside: float = 0.0
	## Tagged for AROUND drifts.
	var around: bool = false

	func _init(
		furniture_id: StringName,
		model_stem: String,
		base_position: Vector3,
		full_size: Vector3,
		yaw: float = 0.0
	) -> void:
		id = furniture_id
		model = model_stem
		position = base_position
		size = full_size
		yaw_degrees = yaw

	func add_block(
		center: Vector3, block_size: Vector3, shape: Shape, surface: StringName
	) -> void:
		blocks.append(Block.new(center, block_size, shape, surface))

	func footprint() -> Rect2:
		return Rect2(
			position.x - size.x * 0.5, position.z - size.z * 0.5, size.x, size.z
		)

	## Distance from a floor point to the footprint edge. Zero inside.
	func edge_distance(point: Vector3) -> float:
		var dx: float = maxf(absf(point.x - position.x) - size.x * 0.5, 0.0)
		var dz: float = maxf(absf(point.z - position.z) - size.z * 0.5, 0.0)
		return Vector2(dx, dz).length()

	func contains(point: Vector3, grow: float = 0.0) -> bool:
		return (
			absf(point.x - position.x) <= size.x * 0.5 + grow
			and absf(point.z - position.z) <= size.z * 0.5 + grow
		)


## A small loose body. `position` is the center of the body.
class LooseProp:
	var id: StringName
	var model: String
	var position: Vector3
	var yaw_degrees: float
	var size: Vector3
	var mass: float
	## Cue family: "pillow", "shoe" or "bone".
	var kind: StringName

	func _init(
		prop_id: StringName,
		model_stem: String,
		center: Vector3,
		full_size: Vector3,
		yaw: float,
		prop_kind: StringName,
		prop_mass: float
	) -> void:
		id = prop_id
		model = model_stem
		position = center
		size = full_size
		yaw_degrees = yaw
		kind = prop_kind
		mass = prop_mass


static func build_furniture() -> Array[Furniture]:
	var all: Array[Furniture] = []

	var couch: Furniture = Furniture.new(
		&"couch", "couch_teal", Vector3(-2.0, 0.0, -3.1), Vector3(3.0, 0.84, 1.2), 180.0
	)
	couch.over_label = "Couch Leap!"
	couch.over_height = 0.46
	couch.add_block(Vector3(0.0, 0.23, 0.1), Vector3(2.6, 0.46, 1.0), Shape.BOX, &"soft")
	couch.add_block(Vector3(-1.4, 0.325, 0.0), Vector3(0.2, 0.65, 1.2), Shape.BOX, &"soft")
	couch.add_block(Vector3(1.4, 0.325, 0.0), Vector3(0.2, 0.65, 1.2), Shape.BOX, &"soft")
	couch.add_block(Vector3(0.0, 0.42, -0.5), Vector3(3.0, 0.84, 0.2), Shape.BOX, &"soft")
	all.append(couch)

	var side_table: Furniture = Furniture.new(
		&"side_table", "side_table", Vector3(-4.62, 0.0, -3.10), Vector3(0.66, 0.70, 0.66), 180.0
	)
	side_table.over_label = "Table Hop!"
	side_table.over_height = 0.70
	side_table.around = true
	side_table.add_block(Vector3(0.0, 0.35, 0.0), side_table.size, Shape.BOX, &"wood")
	all.append(side_table)

	var coffee: Furniture = Furniture.new(
		&"coffee_table", "coffee_table", Vector3(-2.0, 0.0, -0.10), Vector3(2.0, 0.54, 1.1)
	)
	coffee.over_label = "Table Hop!"
	coffee.over_height = 0.54
	coffee.under_label = "Under the Table!"
	coffee.underside = 0.42
	_add_table_blocks(coffee, 0.10, &"wood")
	all.append(coffee)

	var tote: Furniture = Furniture.new(
		&"tote", "tote_red", Vector3(0.55, 0.0, -2.65), Vector3(0.60, 0.48, 0.44), 180.0
	)
	tote.around = true
	tote.add_block(Vector3(0.0, 0.24, 0.0), tote.size, Shape.BEVEL, &"soft")
	all.append(tote)

	var dining: Furniture = Furniture.new(
		&"dining_table", "dining_table", Vector3(3.60, 0.0, 0.0), Vector3(2.10, 0.78, 1.30)
	)
	dining.over_label = "Table Hop!"
	dining.over_height = 0.78
	dining.under_label = "Under the Table!"
	dining.underside = 0.64
	dining.around = true
	_add_table_blocks(dining, 0.10, &"wood")
	all.append(dining)

	# Backrests sit on the side away from the table.
	for side: float in [-1.0, 1.0]:
		var chair: Furniture = Furniture.new(
			&"chair_north" if side < 0.0 else &"chair_south",
			"dining_chair",
			Vector3(3.60, 0.0, 1.65 * side),
			Vector3(0.80, 0.46, 0.70),
			180.0 if side < 0.0 else 0.0
		)
		chair.over_label = "Chair Hop!"
		chair.over_height = 0.46
		chair.under_label = "Chair Dash!"
		chair.underside = 0.36
		chair.around = true
		_add_table_blocks(chair, 0.07, &"soft")
		chair.add_block(
			Vector3(0.0, 0.73, 0.315 * side), Vector3(0.80, 0.54, 0.07), Shape.BOX, &"wood"
		)
		all.append(chair)

	var blanket: Furniture = Furniture.new(
		&"blanket", "blanket_pile", Vector3(-4.0, 0.0, 2.60), Vector3(1.5, 0.28, 1.2)
	)
	blanket.over_label = "Blanket Bounce!"
	blanket.over_height = 0.14
	blanket.add_block(Vector3(0.0, 0.14, 0.0), blanket.size, Shape.MOUND, &"soft")
	all.append(blanket)

	var ottoman: Furniture = Furniture.new(
		&"ottoman", "ottoman", Vector3(0.20, 0.0, 2.85), Vector3(1.10, 0.44, 0.90)
	)
	ottoman.over_label = "Stool Vault!"
	ottoman.over_height = 0.44
	ottoman.around = true
	ottoman.add_block(Vector3(0.0, 0.22, 0.0), ottoman.size, Shape.BEVEL, &"soft")
	all.append(ottoman)
	return all


static func _add_table_blocks(item: Furniture, leg_width: float, surface: StringName) -> void:
	var thickness: float = item.over_height - item.underside
	item.add_block(
		Vector3(0.0, item.underside + thickness * 0.5, 0.0),
		Vector3(item.size.x, thickness, item.size.z),
		Shape.BOX,
		surface
	)
	var x: float = (item.size.x - leg_width) * 0.5
	var z: float = (item.size.z - leg_width) * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			item.add_block(
				Vector3(x * sx, item.underside * 0.5, z * sz),
				Vector3(leg_width, item.underside, leg_width),
				Shape.LEG,
				surface
			)


static func build_loose_props() -> Array[LooseProp]:
	var pillow: Vector3 = Vector3(0.42, 0.40, 0.24)
	var shoe: Vector3 = Vector3(0.15, 0.13, 0.32)
	# The middle pillow shows its plain linen reverse, as in the concept.
	return [
		LooseProp.new(
			&"pillow_left", "throw_pillow", Vector3(-3.0, 0.66, -3.22), pillow, 180.0, &"pillow", 0.5
		),
		LooseProp.new(
			&"pillow_plain", "throw_pillow", Vector3(-1.36, 0.66, -3.24), pillow, 0.0,
			&"pillow", 0.5
		),
		LooseProp.new(
			&"pillow_right", "throw_pillow", Vector3(-0.93, 0.66, -3.12), pillow, 180.0,
			&"pillow", 0.5
		),
		LooseProp.new(
			&"croc_left", "croc_white", Vector3(2.03, 0.065, -3.50), shoe, 192.0, &"shoe", 0.35
		),
		LooseProp.new(
			&"croc_right", "croc_white", Vector3(2.33, 0.065, -3.44), shoe, 168.0, &"shoe", 0.35
		),
		LooseProp.new(
			&"bone", "bone_toy", Vector3(-1.90, 0.05, 2.05), Vector3(0.32, 0.10, 0.13), 20.0,
			&"bone", 0.25
		),
	]


## Biscuit centers. Hover base is Y 0.15.
static func biscuit_positions() -> Array[Vector3]:
	return [Vector3(-4.85, 0.21, 0.0), Vector3(4.90, 0.21, 2.80)]


static func find(all: Array[Furniture], id: StringName) -> Furniture:
	for item: Furniture in all:
		if item.id == id:
			return item
	return null


static func on_rug(point: Vector3) -> bool:
	return (
		absf(point.x - RUG_CENTER.x) <= RUG_SIZE.x * 0.5
		and absf(point.z - RUG_CENTER.z) <= RUG_SIZE.y * 0.5
	)
