extends RefCounted
## Stylized stand-in meshes, used only while a GLB is missing.
##
## Same names, sizes, origins and facing as the export contract in GDD_3D
## section 4 (local forward is -Z), so swapping in real art changes nothing
## else. Child names match the parts that the camera fade looks for.

const TEAL: Color = Color("529190")
const TEAL_DARK: Color = Color("3d7473")
const WALNUT: Color = Color("6a4834")
const WALNUT_LIGHT: Color = Color("8a6044")
const MOSS: Color = Color("3f5f56")
const CREAM: Color = Color("f3e6d0")
const PEACH: Color = Color("eab78f")
const TOTE_RED: Color = Color("dd3b2c")
const COBALT: Color = Color("2a5ca8")
const BURGUNDY: Color = Color("8d3b3f")
const FUR: Color = Color("fbf3e6")
const FUR_SHADE: Color = Color("ecd3b4")
const NOSE: Color = Color("c98476")
const INK: Color = Color("2b1a14")
const BUTTER: Color = Color("f2cd74")
const HONEY: Color = Color("d99a4e")


static func build(stem: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = stem
	match stem:
		"couch_teal":
			_couch(root)
		"side_table":
			_box(root, "Cabinet", Vector3(0, 0.35, 0), Vector3(0.60, 0.56, 0.60), WALNUT, 0.03)
			_box(root, "Top", Vector3(0, 0.67, 0), Vector3(0.66, 0.06, 0.66), WALNUT_LIGHT, 0.025)
			_box(root, "Drawer", Vector3(0, 0.40, -0.30), Vector3(0.48, 0.2, 0.04), WALNUT_LIGHT, 0.015)
			_ball(root, "Knob", Vector3(0, 0.40, -0.335), Vector3(0.05, 0.05, 0.05), BUTTER)
			_legs(root, Vector2(0.60, 0.60), 0.08, 0.08, WALNUT)
		"coffee_table":
			_table(root, Vector3(2.0, 0.54, 1.1), 0.12, 0.10, WALNUT_LIGHT, WALNUT)
		"dining_table":
			_table(root, Vector3(2.1, 0.78, 1.3), 0.14, 0.10, WALNUT_LIGHT, MOSS)
		"dining_chair":
			_table(root, Vector3(0.8, 0.46, 0.7), 0.10, 0.07, TEAL, MOSS)
			_box(root, "Back", Vector3(0, 0.80, 0.315), Vector3(0.8, 0.40, 0.07), MOSS, 0.03)
			_box(root, "Back_posts", Vector3(0, 0.55, 0.315), Vector3(0.5, 0.2, 0.05), MOSS, 0.02)
		"tote_red":
			_box(root, "Canvas", Vector3(0, 0.24, 0), Vector3(0.58, 0.48, 0.42), TOTE_RED, 0.05)
			for side: float in [-1.0, 1.0]:
				var strap: MeshInstance3D = _ring(0.13, 0.018, COBALT)
				strap.name = "Handle"
				strap.position = Vector3(0, 0.47, 0.20 * side)
				strap.rotation_degrees.x = 90.0
				root.add_child(strap)
		"blanket_pile":
			_ball(root, "Fold_1", Vector3(0, 0.05, 0), Vector3(1.5, 0.22, 1.2), PEACH)
			_ball(root, "Fold_2", Vector3(-0.08, 0.13, 0.03), Vector3(1.1, 0.28, 0.85), CREAM)
			_ball(root, "Fold_3", Vector3(0.25, 0.14, -0.12), Vector3(0.6, 0.24, 0.5), CREAM)
		"ottoman":
			_box(root, "Base", Vector3(0, 0.20, 0), Vector3(1.04, 0.28, 0.84), TEAL_DARK, 0.06)
			_box(root, "Seat", Vector3(0, 0.36, 0), Vector3(1.10, 0.16, 0.90), PEACH, 0.07)
			_legs(root, Vector2(0.95, 0.75), 0.08, 0.08, WALNUT)
		"throw_pillow":
			_box(root, "Pillow", Vector3.ZERO, Vector3(0.42, 0.40, 0.22), CREAM, 0.10)
		"croc_white":
			_box(root, "Sole", Vector3(0, -0.045, 0), Vector3(0.14, 0.04, 0.32), CREAM, 0.02)
			_ball(root, "Upper", Vector3(0, -0.005, -0.06), Vector3(0.14, 0.13, 0.20), Color.WHITE)
			var heel: MeshInstance3D = _ring(0.06, 0.010, Color.WHITE)
			heel.name = "Heel_strap"
			heel.position = Vector3(0, 0.02, 0.09)
			root.add_child(heel)
		"bone_toy":
			_box(root, "Grip", Vector3.ZERO, Vector3(0.24, 0.06, 0.06), BUTTER, 0.028)
			for x: float in [-0.12, 0.12]:
				for z: float in [-0.032, 0.032]:
					_ball(root, "Knuckle", Vector3(x, 0, z), Vector3(0.075, 0.09, 0.075), BUTTER)
		"biscuit":
			_box(root, "Baked", Vector3.ZERO, Vector3(0.15, 0.06, 0.05), HONEY, 0.022)
			for x: float in [-0.075, 0.075]:
				for y: float in [-0.028, 0.028]:
					_ball(root, "Knuckle", Vector3(x, y, 0), Vector3(0.065, 0.065, 0.05), HONEY)
		"rug":
			_box(root, "Border", Vector3(0, -0.005, 0), Vector3(3.6, 0.01, 2.8), BURGUNDY, 0.0)
			_box(root, "Weave", Vector3(0, -0.0045, 0), Vector3(3.1, 0.0105, 2.3), CREAM, 0.0)
			_box(root, "Inlay", Vector3(0, -0.004, 0), Vector3(2.7, 0.011, 1.9), PEACH, 0.0)
		"window":
			_window(root)
		"wall":
			_box(root, "Panel", Vector3(0, 1.6, 0.01), Vector3(1.0, 3.2, 0.08), CREAM, 0.0)
			_box(root, "Skirting", Vector3(0, 0.065, -0.04), Vector3(1.0, 0.13, 0.02), Color.WHITE, 0.0)
	return root


static func material(color: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var result: StandardMaterial3D = StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = roughness
	result.rim_enabled = true
	result.rim = 0.25
	result.rim_tint = 0.6
	return result


## Ozzie as a rig of named pivots, animated in code by ozzie_visual.gd.
static func build_ozzie() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "ozzie"
	var body: Node3D = _pivot(root, "Body", Vector3(0, 0.29, 0.02))
	_ball(body, "Torso", Vector3(0, 0, 0.03), Vector3(0.31, 0.27, 0.56), FUR)
	_curls(body, Vector3(0.29, 0.25, 0.54), 46, 0.095, 7)
	var head: Node3D = _pivot(body, "Head", Vector3(0, 0.11, -0.27))
	_ball(head, "Skull", Vector3(0, 0.02, 0), Vector3(0.28, 0.27, 0.26), FUR)
	_curls(head, Vector3(0.26, 0.26, 0.22), 22, 0.085, 3)
	_ball(head, "Muzzle", Vector3(0, -0.045, -0.125), Vector3(0.15, 0.11, 0.13), FUR)
	_ball(head, "Nose", Vector3(0, -0.015, -0.19), Vector3(0.052, 0.042, 0.035), NOSE)
	_ball(head, "Mouth", Vector3(0, -0.085, -0.155), Vector3(0.075, 0.03, 0.05), INK)
	_ball(head, "Tongue", Vector3(0, -0.098, -0.16), Vector3(0.045, 0.02, 0.06), Color("ee8f8f"))
	for side: float in [-1.0, 1.0]:
		_ball(head, "Eye", Vector3(0.066 * side, 0.03, -0.128), Vector3(0.052, 0.058, 0.04), INK)
		_ball(head, "Glint", Vector3(0.060 * side, 0.044, -0.150), Vector3.ONE * 0.014, Color.WHITE)
		var ear: Node3D = _pivot(head, "Ear_L" if side < 0.0 else "Ear_R", Vector3(0.125 * side, 0.08, 0.0))
		_ball(ear, "Flop", Vector3(0.02 * side, -0.07, 0), Vector3(0.075, 0.19, 0.12), FUR_SHADE)
	var tail: Node3D = _pivot(body, "Tail", Vector3(0, 0.09, 0.27))
	_ball(tail, "Plume_1", Vector3(0, 0.07, 0.03), Vector3(0.10, 0.18, 0.10), FUR)
	_ball(tail, "Plume_2", Vector3(0, 0.15, -0.02), Vector3(0.13, 0.13, 0.16), FUR)
	_ball(tail, "Plume_3", Vector3(0, 0.12, -0.10), Vector3(0.09, 0.09, 0.12), FUR_SHADE)
	for front: bool in [true, false]:
		for side: float in [-1.0, 1.0]:
			var leg: Node3D = _pivot(
				body,
				("Fore_" if front else "Hind_") + ("L" if side < 0.0 else "R"),
				Vector3(0.095 * side, -0.07, -0.17 if front else 0.21)
			)
			_ball(leg, "Shin", Vector3(0, -0.09, 0), Vector3(0.115, 0.23, 0.125), FUR)
			_ball(leg, "Paw", Vector3(0, -0.18, -0.02), Vector3(0.115, 0.08, 0.14), FUR_SHADE)
	return root


static func _couch(root: Node3D) -> void:
	_box(root, "Base", Vector3(0, 0.19, 0), Vector3(2.96, 0.20, 1.16), TEAL_DARK, 0.04)
	for index: int in 3:
		_box(
			root, "Seat_%d" % (index + 1), Vector3(-0.867 + 0.867 * index, 0.36, -0.10),
			Vector3(0.86, 0.20, 1.0), TEAL, 0.07
		)
		_box(
			root, "Back_%d" % (index + 1), Vector3(-0.867 + 0.867 * index, 0.60, 0.46),
			Vector3(0.86, 0.48, 0.26), TEAL, 0.09
		)
	for side: float in [-1.0, 1.0]:
		_box(root, "Arms", Vector3(1.39 * side, 0.36, 0), Vector3(0.22, 0.58, 1.2), TEAL, 0.09)
	_legs(root, Vector2(2.8, 1.0), 0.12, 0.12, WALNUT)


static func _window(root: Node3D) -> void:
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.95, 0.82)
	var card: MeshInstance3D = _box(
		root, "Beyond", Vector3(0, 0.98, 0.07), Vector3(2.9, 1.88, 0.01), Color.WHITE, 0.0
	)
	card.material_override = glow
	_box(root, "Sill", Vector3(0, 0.03, 0), Vector3(3.0, 0.06, 0.16), Color.WHITE, 0.01)
	for x: float in [-1.42, 0.0, 1.42]:
		_box(root, "Frame", Vector3(x, 0.98, 0.02), Vector3(0.07, 1.9, 0.07), Color.WHITE, 0.01)
	for y: float in [1.0, 1.90]:
		_box(root, "Frame", Vector3(0, y, 0.02), Vector3(2.9, 0.06, 0.07), Color.WHITE, 0.01)
	for side: float in [-1.0, 1.0]:
		_box(root, "Drapes", Vector3(1.22 * side, 1.0, -0.05), Vector3(0.5, 1.85, 0.05), CREAM, 0.02)


static func _table(
	root: Node3D, size: Vector3, thickness: float, leg: float, top: Color, legs: Color
) -> void:
	_box(
		root, "Top", Vector3(0, size.y - thickness * 0.5, 0),
		Vector3(size.x, thickness, size.z), top, minf(0.035, thickness * 0.4)
	)
	_legs(root, Vector2(size.x, size.z), leg, size.y - thickness, legs)


static func _legs(root: Node3D, span: Vector2, width: float, height: float, color: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(
				root, "Leg",
				Vector3((span.x - width) * 0.5 * sx, height * 0.5, (span.y - width) * 0.5 * sz),
				Vector3(width, height, width), color, 0.015
			)


static func _pivot(parent: Node3D, pivot_name: String, at: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = pivot_name
	node.position = at
	parent.add_child(node)
	return node


static func _box(
	parent: Node3D, part: String, at: Vector3, size: Vector3, color: Color, radius: float
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = rounded_box(size, radius)
	return _place(parent, instance, part, at, color)


static func _ball(
	parent: Node3D, part: String, at: Vector3, size: Vector3, color: Color
) -> MeshInstance3D:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 20
	sphere.rings = 10
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = sphere
	instance.scale = size
	return _place(parent, instance, part, at, color)


static func _place(
	parent: Node3D, instance: MeshInstance3D, part: String, at: Vector3, color: Color
) -> MeshInstance3D:
	instance.name = part
	instance.position = at
	instance.material_override = material(color)
	parent.add_child(instance, true)
	return instance


static func _ring(radius: float, thickness: float, color: Color) -> MeshInstance3D:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = radius - thickness
	torus.outer_radius = radius + thickness
	torus.rings = 24
	torus.ring_segments = 8
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = torus
	instance.material_override = material(color)
	return instance


## Overlapping curl clusters spread evenly over an ellipsoid.
static func _curls(parent: Node3D, size: Vector3, count: int, curl: float, seed_value: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 6
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = sphere
	multimesh.instance_count = count
	for index: int in count:
		var y: float = 1.0 - 2.0 * (index + 0.5) / count
		var angle: float = index * 2.39996
		var ring: float = sqrt(1.0 - y * y)
		var point: Vector3 = Vector3(cos(angle) * ring, y, sin(angle) * ring) * size * 0.5
		var basis: Basis = Basis.from_euler(
			Vector3(random.randf() * TAU, random.randf() * TAU, 0.0)
		).scaled(Vector3.ONE * curl * random.randf_range(0.85, 1.2))
		multimesh.set_instance_transform(index, Transform3D(basis, point))
		multimesh.set_instance_color(index, FUR.lerp(FUR_SHADE, random.randf() * 0.35))
	var fur: StandardMaterial3D = material(Color.WHITE, 0.95)
	fur.vertex_color_use_as_albedo = true
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = "Curls"
	instance.multimesh = multimesh
	instance.material_override = fur
	parent.add_child(instance)


## A box with rounded edges and smooth normals.
static func rounded_box(size: Vector3, radius: float) -> Mesh:
	var half: Vector3 = size * 0.5
	var bevel: float = minf(radius, minf(half.x, minf(half.y, half.z)))
	if bevel <= 0.001:
		var plain: BoxMesh = BoxMesh.new()
		plain.size = size
		return plain
	var inner: Vector3 = half - Vector3.ONE * bevel
	# Grid lines hug the edges so the flat faces stay cheap.
	var steps: Array[float] = [-1.0, -0.62, -0.28, 0.0, 0.0, 0.28, 0.62, 1.0]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: int = 0
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			var normal_axis: Vector3 = Vector3.ZERO
			normal_axis[axis] = side
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			for row: int in 8:
				for column: int in 8:
					var corner: Vector3 = Vector3.ZERO
					corner[u] = -inner[u] if column < 4 else inner[u]
					corner[v] = -inner[v] if row < 4 else inner[v]
					corner[axis] = inner[axis] * side
					var direction: Vector3 = normal_axis
					direction[u] = steps[column] if column < 3 or column > 4 else 0.0
					direction[v] = steps[row] if row < 3 or row > 4 else 0.0
					direction = direction.normalized()
					tool.set_normal(direction)
					tool.set_uv(Vector2(column, row) / 7.0)
					tool.add_vertex(corner + direction * bevel)
			for row: int in 7:
				for column: int in 7:
					var a: int = base + row * 8 + column
					var quad: Array[int] = [a, a + 1, a + 9, a, a + 9, a + 8]
					if side > 0.0:
						quad = [a, a + 9, a + 1, a, a + 8, a + 9]
					for vertex: int in quad:
						tool.add_index(vertex)
			base += 64
	return tool.commit()
