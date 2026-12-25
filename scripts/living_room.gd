extends Node3D
## Builds the measured room: colliders from RoomLayout, art from GLBs or
## stand-ins, loose props and biscuits. Also owns the see-through furniture.

const RoomLayout: GDScript = preload("res://scripts/room_layout.gd")
const AssetLibrary: GDScript = preload("res://scripts/asset_library.gd")
const FallbackArt: GDScript = preload("res://scripts/fallback_art.gd")
const SeeThrough: GDScript = preload("res://scripts/see_through.gd")
const LooseProp: GDScript = preload("res://scripts/loose_prop.gd")
const TILE_SHADER: Shader = preload("res://shaders/tile_floor.gdshader")
const SHAFT_SHADER: Shader = preload("res://shaders/sun_shaft.gdshader")

const FADE_TRANSPARENCY: float = 0.74
const FADE_SPEED: float = 1.0 / 0.18
const TILE: float = 0.5
const WALL_MARGIN: float = 1.3
const WARM_UP_FRAMES: int = 3
const WARM_UP_AMOUNT: float = 0.02
const WARM_UP_CULL_MARGIN: float = 30.0


## Something that can hide Ozzie or the dot, and the meshes to see through.
class Occluder:
	var bounds: AABB
	var fade: SeeThrough = SeeThrough.new()
	var amount: float = 0.0


var furniture: Array[RoomLayout.Furniture] = []
var props: Array[LooseProp] = []
## Model stems shown with stand-in meshes because no GLB was found.
var fallback_stems: PackedStringArray = []

var _assets: AssetLibrary
var _art: Dictionary[StringName, Node3D] = {}
var _occluders: Array[Occluder] = []
var _biscuits: Array[Node3D] = []
var _biscuit_taken: Array[bool] = []
var _cutaway: Dictionary[StringName, Node3D] = {}
var _clock: float = 0.0
var _plaster: Material
var _wall_fade: Dictionary[StringName, float] = {}
var _wall_look: Dictionary[StringName, SeeThrough] = {}
## Frames of warm_up() left.
var _warm_up: int = 0
var _squash: Dictionary[StringName, float] = {}


func build(assets: AssetLibrary) -> void:
	_assets = assets
	furniture = RoomLayout.build_furniture()
	_build_shell_colliders()
	_build_floor()
	_build_walls()
	_build_window()
	var rug: Node3D = _model("rug")
	rug.position = RoomLayout.RUG_CENTER + Vector3.UP * 0.004
	add_child(rug)
	for item: RoomLayout.Furniture in furniture:
		_build_furniture(item)
	for spec: RoomLayout.LooseProp in RoomLayout.build_loose_props():
		var prop: LooseProp = LooseProp.new()
		var art: Node3D = _model(spec.model)
		prop.setup(spec, art)
		add_child(prop)
		props.append(prop)
	for center: Vector3 in RoomLayout.biscuit_positions():
		var biscuit: Node3D = _model("biscuit")
		biscuit.position = center
		biscuit.scale = Vector3.ONE * 1.25
		add_child(biscuit)
		_biscuits.append(biscuit)
		_biscuit_taken.append(false)


## Shows every fade, barely, and draws even what the title camera misses.
func warm_up() -> void:
	_warm_up = WARM_UP_FRAMES
	for mesh: GeometryInstance3D in _geometry(self):
		mesh.extra_cull_margin = WARM_UP_CULL_MARGIN
	for occluder: Occluder in _occluders:
		occluder.amount = WARM_UP_AMOUNT
		occluder.fade.set_transparency(WARM_UP_AMOUNT)
	for id: StringName in _wall_look:
		_wall_fade[id] = WARM_UP_AMOUNT
		_wall_look[id].set_transparency(WARM_UP_AMOUNT)


func reset() -> void:
	for prop: LooseProp in props:
		prop.reset()
	for index: int in _biscuits.size():
		_biscuit_taken[index] = false
		_biscuits[index].visible = true
	_squash.clear()
	for id: StringName in _art:
		_art[id].scale = Vector3.ONE


## Returns the position of a biscuit picked up at `point`, or INF.
func take_biscuit(point: Vector3) -> Vector3:
	for index: int in _biscuits.size():
		if _biscuit_taken[index]:
			continue
		var offset: Vector3 = _biscuits[index].position - point
		if Vector2(offset.x, offset.z).length() <= 0.40 and absf(offset.y) < 0.6:
			_biscuit_taken[index] = true
			_biscuits[index].visible = false
			return _biscuits[index].global_position
	return Vector3.INF


func biscuits_left() -> int:
	return _biscuit_taken.count(false)


## Knocks loose props near Ozzie. Returns how many were hit.
func kick_props(from: Vector3, push: Vector3, reach: float, power: float) -> int:
	var hits: int = 0
	for prop: LooseProp in props:
		if not prop.can_kick():
			continue
		var offset: Vector3 = prop.global_position - from
		if absf(offset.y - 0.2) > 0.45:
			continue
		if Vector2(offset.x, offset.z).length() <= reach:
			prop.kick(from, push, power)
			hits += 1
	return hits


## Brief upholstery squash on landings.
func squash(id: StringName) -> void:
	if _art.has(id) and id in [&"blanket", &"ottoman", &"couch"]:
		_squash[id] = 1.0


func occluder_amount(id: StringName) -> float:
	var item: RoomLayout.Furniture = RoomLayout.find(furniture, id)
	var corner: Vector3 = item.position - Vector3(item.size.x, 0.0, item.size.z) * 0.5
	var space: AABB = AABB(corner, item.size)
	var most: float = 0.0
	for occluder: Occluder in _occluders:
		if occluder.bounds.intersects(space):
			most = maxf(most, occluder.amount)
	return most


## Fades any part standing between the camera and a subject.
func update_view(camera: Vector3, subjects: Array[Vector3], delta: float) -> void:
	if _warm_up > 0:
		_warm_up -= 1
		if _warm_up == 0:
			for mesh: GeometryInstance3D in _geometry(self):
				mesh.extra_cull_margin = 0.0
		return
	for occluder: Occluder in _occluders:
		var blocked: bool = false
		for subject: Vector3 in subjects:
			if occluder.bounds.has_point(subject):
				continue
			if occluder.bounds.intersects_segment(camera, subject) != null:
				blocked = true
				break
		var target: float = 1.0 if blocked else 0.0
		if is_equal_approx(occluder.amount, target):
			continue
		occluder.amount = move_toward(occluder.amount, target, delta * FADE_SPEED)
		occluder.fade.set_transparency(occluder.amount * FADE_TRANSPARENCY)
	# Side walls melt away before the camera gets near them.
	_fade_wall(&"east", camera.x > RoomLayout.HALF_X - WALL_MARGIN, delta)
	_fade_wall(&"west", camera.x < -RoomLayout.HALF_X + WALL_MARGIN, delta)


func _fade_wall(id: StringName, hide_it: bool, delta: float) -> void:
	var before: float = _wall_fade.get(id, 0.0)
	var amount: float = move_toward(before, 1.0 if hide_it else 0.0, delta * FADE_SPEED)
	if amount == before:
		return
	_wall_fade[id] = amount
	_cutaway[id].visible = amount < 0.99
	_wall_look[id].set_transparency(amount)


func _process(delta: float) -> void:
	_clock += delta
	for index: int in _biscuits.size():
		var biscuit: Node3D = _biscuits[index]
		biscuit.position.y = 0.23 + sin(_clock * 2.6 + index) * 0.035
		biscuit.rotation.y = _clock * 1.8
	for id: StringName in _squash.keys():
		var left: float = maxf(_squash[id] - delta * 3.2, 0.0)
		var wave: float = sin((1.0 - left) * PI * 3.0) * left
		_art[id].scale = Vector3(1.0 + wave * 0.03, 1.0 - wave * 0.16, 1.0 + wave * 0.03)
		if left <= 0.0:
			_art[id].scale = Vector3.ONE
			_squash.erase(id)
		else:
			_squash[id] = left


# --- Construction --------------------------------------------------------


func _model(stem: String) -> Node3D:
	var art: Node3D = _assets.instantiate_model(stem)
	if art == null:
		art = FallbackArt.build(stem)
		if not fallback_stems.has(stem):
			fallback_stems.append(stem)
	# Decor never moves with physics, so skip interpolation for it.
	art.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return art


func _add_collider(
	shape: Shape3D, at: Vector3, id: StringName, surface: StringName
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	body.set_meta(&"furniture_id", id)
	body.set_meta(&"surface", surface)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body


func _build_shell_colliders() -> void:
	var slab: BoxShape3D = BoxShape3D.new()
	slab.size = Vector3(RoomLayout.HALF_X * 2.0 + 2.0, 1.0, RoomLayout.HALF_Z * 2.0 + 2.0)
	_add_collider(slab, Vector3(0.0, -0.5, 0.0), &"", &"tile").name = "Floor"
	# Taller than the room so no pillow ever leaves it.
	for axis: int in [0, 2]:
		var half: float = RoomLayout.HALF_X if axis == 0 else RoomLayout.HALF_Z
		for side: float in [-1.0, 1.0]:
			var wall: BoxShape3D = BoxShape3D.new()
			var at: Vector3 = Vector3(0.0, 3.0, 0.0)
			at[axis] = (half + 0.5) * side
			wall.size = Vector3(1.0, 6.0, 12.0) if axis == 0 else Vector3(14.0, 6.0, 1.0)
			_add_collider(wall, at, &"", &"tile").name = "Wall"


func _build_furniture(item: RoomLayout.Furniture) -> void:
	for block: RoomLayout.Block in item.blocks:
		var body: StaticBody3D = _add_collider(
			_block_shape(block), item.position + block.center, item.id, block.surface
		)
		body.name = String(item.id).to_pascal_case()
	var art: Node3D = _model(item.model)
	art.position = item.position
	art.rotation_degrees.y = item.yaw_degrees
	add_child(art)
	_art[item.id] = art
	_register_occluders(item, art)


func _block_shape(block: RoomLayout.Block) -> Shape3D:
	match block.shape:
		RoomLayout.Shape.LEG:
			var leg: CylinderShape3D = CylinderShape3D.new()
			leg.radius = block.size.x * 0.5
			leg.height = block.size.y
			return leg
		RoomLayout.Shape.MOUND:
			return _tapered_shape(block.size, [Vector2(0.0, 1.0), Vector2(0.55, 0.78), Vector2(1.0, 0.45)])
		RoomLayout.Shape.BEVEL:
			return _tapered_shape(block.size, [Vector2(0.0, 1.0), Vector2(0.82, 1.0), Vector2(1.0, 0.90)])
	var box: BoxShape3D = BoxShape3D.new()
	box.size = block.size
	return box


## Convex rounded pile. Each ring is (height fraction, width fraction).
func _tapered_shape(size: Vector3, rings: Array[Vector2]) -> ConvexPolygonShape3D:
	var points: PackedVector3Array = []
	for ring: Vector2 in rings:
		for side: int in 20:
			var angle: float = TAU * side / 20.0
			# A squircle fills the corners better than an ellipse.
			var x: float = signf(cos(angle)) * pow(absf(cos(angle)), 0.55)
			var z: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.55)
			points.append(Vector3(
				x * size.x * 0.5 * ring.y, (ring.x - 0.5) * size.y, z * size.z * 0.5 * ring.y
			))
	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = points
	return shape


## Tops, seats and backs fade. Legs and shadows stay solid and readable.
func _register_occluders(item: RoomLayout.Furniture, art: Node3D) -> void:
	var tall: Dictionary[String, Occluder] = {}
	for mesh: GeometryInstance3D in _geometry(art):
		var part: String = mesh.name.to_lower()
		var group: String = "body"
		if part.begins_with("leg") or part.begins_with("feet") or part.begins_with("foot"):
			continue
		if part.begins_with("back"):
			group = "back"
		elif part.begins_with("arm"):
			group = "arm_l" if _bounds_in_room(mesh).get_center().x < item.position.x else "arm_r"
		if not tall.has(group):
			tall[group] = Occluder.new()
			tall[group].bounds = _bounds_in_room(mesh)
			_occluders.append(tall[group])
		var occluder: Occluder = tall[group]
		occluder.bounds = occluder.bounds.merge(_bounds_in_room(mesh))
		occluder.fade.add(mesh)
	for occluder: Occluder in tall.values():
		occluder.bounds = occluder.bounds.grow(-0.02)


func _geometry(root: Node) -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		found.append(node as GeometryInstance3D)
	return found


func _bounds_in_room(mesh: GeometryInstance3D) -> AABB:
	return mesh.global_transform * mesh.get_aabb()


func _build_floor() -> void:
	var tile_art: Node3D = _model("floor_tile")
	var tile_mesh: Mesh = null
	var baked: Texture2D = null
	for geometry: GeometryInstance3D in _geometry(tile_art):
		var instance: MeshInstance3D = geometry as MeshInstance3D
		if instance != null:
			tile_mesh = instance.mesh
			var source: BaseMaterial3D = instance.mesh.surface_get_material(0) as BaseMaterial3D
			if source != null:
				baked = source.albedo_texture
	tile_art.free()
	if tile_mesh == null:
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2(TILE, TILE)
		tile_mesh = quad

	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = TILE_SHADER
	if baked != null:
		look.set_shader_parameter(&"baked_tile", baked)
		look.set_shader_parameter(&"baked_amount", 0.8)

	var columns: int = roundi(RoomLayout.HALF_X * 2.0 / TILE)
	var rows: int = roundi(RoomLayout.HALF_Z * 2.0 / TILE)
	var tiles: MultiMesh = MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.mesh = tile_mesh
	tiles.instance_count = columns * rows
	for index: int in tiles.instance_count:
		var column: int = index % columns
		var row: int = index / columns
		var turn: float = float((column * 7 + row * 13 + column * row) % 4) * PI * 0.5
		tiles.set_instance_transform(index, Transform3D(
			Basis(Vector3.UP, turn),
			Vector3(
				-RoomLayout.HALF_X + (column + 0.5) * TILE, 0.0,
				-RoomLayout.HALF_Z + (row + 0.5) * TILE
			)
		))
	var floor_mesh: MultiMeshInstance3D = MultiMeshInstance3D.new()
	floor_mesh.name = "Tiles"
	floor_mesh.multimesh = tiles
	floor_mesh.material_override = look
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)

	# A walnut plinth finishes the cut-away edge toward the camera.
	var plinth: MeshInstance3D = MeshInstance3D.new()
	var slab: BoxMesh = BoxMesh.new()
	slab.size = Vector3(RoomLayout.HALF_X * 2.0 + 0.24, 0.30, RoomLayout.HALF_Z * 2.0 + 0.24)
	plinth.mesh = slab
	plinth.position.y = -0.172
	plinth.material_override = FallbackArt.material(Color("5b3d2c"))
	add_child(plinth)


func _build_walls() -> void:
	for id: StringName in [&"north", &"east", &"west"]:
		var side: Node3D = Node3D.new()
		side.name = "Wall_%s" % id
		add_child(side)
		_cutaway[id] = side
	var opening: Rect2 = Rect2(
		RoomLayout.WINDOW_CENTER.x - RoomLayout.WINDOW_SIZE.x * 0.5, RoomLayout.WINDOW_CENTER.y,
		RoomLayout.WINDOW_SIZE.x, RoomLayout.WINDOW_SIZE.y
	)
	for index: int in 12:
		var x: float = -5.5 + index
		var at: Vector3 = Vector3(x, 0.0, -RoomLayout.HALF_Z - 0.05)
		if x > opening.position.x and x < opening.end.x:
			_add_window_panel(at, opening)
		else:
			_add_wall_panel(_cutaway[&"north"], at, 180.0)
	# Plaster fillets close the hairline seams where the panels meet.
	for side: float in [-1.0, 1.0]:
		var fillet: MeshInstance3D = MeshInstance3D.new()
		var post: BoxMesh = BoxMesh.new()
		post.size = Vector3(0.10, RoomLayout.WALL_HEIGHT, 0.10)
		fillet.mesh = post
		fillet.material_override = _plaster
		fillet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fillet.position = Vector3(
			(RoomLayout.HALF_X + 0.02) * side, RoomLayout.WALL_HEIGHT * 0.5, -RoomLayout.HALF_Z - 0.02
		)
		_cutaway[&"north"].add_child(fillet)
	for index: int in 10:
		var z: float = -4.5 + index
		_add_wall_panel(_cutaway[&"west"], Vector3(-RoomLayout.HALF_X - 0.05, 0.0, z), -90.0)
		_add_wall_panel(_cutaway[&"east"], Vector3(RoomLayout.HALF_X + 0.05, 0.0, z), 90.0)
	for id: StringName in [&"east", &"west"]:
		_wall_look[id] = SeeThrough.new()
		for mesh: GeometryInstance3D in _geometry(_cutaway[id]):
			_wall_look[id].add(mesh)


func _add_wall_panel(parent: Node3D, at: Vector3, yaw: float) -> Node3D:
	var panel: Node3D = _model("wall")
	panel.position = at
	panel.rotation_degrees.y = yaw
	parent.add_child(panel)
	for geometry: GeometryInstance3D in _geometry(panel):
		# The sun is shaped by the light cookies instead of by the shell.
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if geometry.name.begins_with("Panel") and _plaster == null:
			_plaster = (geometry as MeshInstance3D).get_active_material(0)
	return panel


## Around the window only the strips above and below are solid wall.
func _add_window_panel(at: Vector3, opening: Rect2) -> void:
	var panel: Node3D = _add_wall_panel(_cutaway[&"north"], at, 180.0)
	for geometry: GeometryInstance3D in _geometry(panel):
		if geometry.name.begins_with("Panel"):
			geometry.visible = false
	for span: Vector2 in [Vector2(0.0, opening.position.y), Vector2(opening.end.y, RoomLayout.WALL_HEIGHT)]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(1.0, span.y - span.x, 0.08)
		strip.mesh = box
		strip.material_override = _plaster
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.position = at + Vector3(0.0, (span.x + span.y) * 0.5, -0.01)
		_cutaway[&"north"].add_child(strip)


func _build_window() -> void:
	var window: Node3D = _model("window")
	window.position = RoomLayout.WINDOW_CENTER
	window.rotation_degrees.y = 180.0
	add_child(window)
	for geometry: GeometryInstance3D in _geometry(window):
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if geometry.name.begins_with("Beyond"):
			var instance: MeshInstance3D = geometry as MeshInstance3D
			var source: BaseMaterial3D = instance.get_active_material(0) as BaseMaterial3D
			if source != null:
				var bright: BaseMaterial3D = source.duplicate()
				bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bright.albedo_color = source.albedo_color * 1.25
				instance.material_override = bright
	_build_sun_shafts()


func _build_sun_shafts() -> void:
	for index: int in 3:
		var shaft: MeshInstance3D = MeshInstance3D.new()
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x: float = 1.35 + index * 0.95
		var top: Vector3 = Vector3(x, 2.65, -4.9)
		var bottom: Vector3 = Vector3(x, 0.95, -4.9)
		var reach: Vector3 = Vector3(-3.1, -1.75, 2.9)
		var corners: Array[Vector3] = [top, bottom, bottom + reach, top + reach * 1.25]
		var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.set_uv(uvs[corner])
			tool.add_vertex(corners[corner])
		shaft.mesh = tool.commit()
		var look: ShaderMaterial = ShaderMaterial.new()
		look.shader = SHAFT_SHADER
		shaft.material_override = look
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shaft)
