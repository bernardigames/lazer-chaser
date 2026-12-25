extends Node3D
## The visible laser: dot, halo, beam from the window side, trail and sparks.
## The director owns the motion and calls show_at() every tick.

const BEAM_SHADER: Shader = preload("res://shaders/laser_beam.gdshader")
const DOT_SHADER: Shader = preload("res://shaders/laser_dot.gdshader")
const CompatLook: GDScript = preload("res://scripts/compat_look.gd")
const SurfaceWalker: GDScript = preload("res://scripts/surface_walker.gd")

## Off-screen toward the upper right, beside the window.
const SOURCE: Vector3 = Vector3(4.9, 3.15, -4.7)
const DOT_SIZE: float = 0.70
const LIFT: float = 0.005
const HEART_SIZE: float = 0.26
const GLOW_ENERGY: float = 0.8
const TRAIL_DOTS: int = 36
const TRAIL_LENGTH: float = 0.85
const GLINT_LENGTH: float = 0.42

var reduced_motion: bool = false
## True while the beam reaches the dot without touching furniture.
var beam_clear: bool = true
var tip: Vector3 = Vector3.ZERO

var _dot: MeshInstance3D
var _dot_look: ShaderMaterial
var _beam: MeshInstance3D
var _glint: MeshInstance3D
var _glow: OmniLight3D
var _glow_energy: float = GLOW_ENERGY
var _trail: MultiMesh
var _sparks: Array[CPUParticles3D] = []
var _next_spark: int = 0
var _heart: CPUParticles3D
var _pulse: float = 0.0
var _pulses_left: int = 0
var _heart_time: float = -1.0
var _heart_center: Vector3 = Vector3.ZERO
var _heart_turn: Basis = Basis.IDENTITY


func _ready() -> void:
	# Everything here is placed in world space each physics tick.
	_dot = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(DOT_SIZE, DOT_SIZE)
	_dot.mesh = quad
	_dot_look = ShaderMaterial.new()
	_dot_look.shader = DOT_SHADER
	_dot_look.render_priority = 3
	_dot.material_override = _dot_look
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)
	_beam = _build_beam(0.022, 0.80)
	_glint = _build_beam(0.016, 0.95)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.18, 0.24)
	_glow.omni_range = 1.1
	_glow.omni_attenuation = 1.6
	_glow.shadow_enabled = false
	if CompatLook.active():
		_glow_energy = CompatLook.DOT_LIGHT_ENERGY
		_glow.light_color = CompatLook.DOT_LIGHT_COLOR
		for parameter: StringName in CompatLook.DOT_LOOK:
			_dot_look.set_shader_parameter(parameter, CompatLook.DOT_LOOK[parameter])
	_glow.light_energy = _glow_energy
	add_child(_glow)
	_build_trail()
	for index: int in 3:
		_sparks.append(_build_sparks())
	_heart = _build_heart()


func reset() -> void:
	_pulse = 0.0
	_pulses_left = 0
	_heart_time = -1.0
	_heart.emitting = false
	_dot.visible = true
	_beam.visible = true
	_glow.visible = true
	_glow.light_energy = _glow_energy
	_dot_look.set_shader_parameter(&"opacity", 1.0)


## Two quick rings that say "now!".
func double_pulse() -> void:
	_pulse = 1.0
	_pulses_left = 1


func escape_sparks(at: Vector3) -> void:
	var burst: CPUParticles3D = _sparks[_next_spark]
	_next_spark = (_next_spark + 1) % _sparks.size()
	burst.global_position = at + Vector3.UP * 0.05
	burst.restart()


## Draws the effects once at a hidden spot. See main.gd.
func warm_up(hidden_spot: Vector3) -> void:
	escape_sparks(hidden_spot)


## Settles the dot into a little heart of sparkles for the finish.
func start_heart(at: Vector3, yaw: float) -> void:
	_heart_time = 0.0
	_heart_center = at
	_heart_turn = Basis(Vector3.UP, yaw)
	_heart.basis = _heart_turn
	_beam.visible = false
	_glint.visible = false


func show_at(walker: SurfaceWalker, delta: float) -> void:
	tip = walker.position + walker.normal * LIFT
	_pulse = maxf(_pulse - delta * 5.5, 0.0)
	if _pulse <= 0.0 and _pulses_left > 0:
		_pulses_left -= 1
		_pulse = 1.0
	if _heart_time >= 0.0:
		_animate_heart(delta)
		return
	_dot_look.set_shader_parameter(&"pulse", _pulse)
	_dot.global_transform = Transform3D(_facing_basis(walker.normal), tip)
	_glow.global_position = tip + walker.normal * 0.16
	_place_beam(walker)
	_place_trail(walker)


func _place_beam(walker: SurfaceWalker) -> void:
	var target: Vector3 = tip
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		SOURCE, target + walker.normal * 0.03, 1
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	beam_clear = hit.is_empty()
	_stretch_beam(_beam, SOURCE, target if beam_clear else hit["position"])
	# Below cover the beam picks up again as a short grazing glint.
	_glint.visible = not beam_clear
	if not beam_clear:
		var back: Vector3 = (SOURCE - target)
		back.y = 0.0
		var from: Vector3 = target + back.normalized() * GLINT_LENGTH + Vector3.UP * 0.10
		_stretch_beam(_glint, from, target)


func _stretch_beam(beam: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var along: Vector3 = to - from
	var length: float = maxf(along.length(), 0.01)
	var y: Vector3 = along / length
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	beam.global_transform = Transform3D(Basis(x, y * length, x.cross(y)), (from + to) * 0.5)


func _place_trail(walker: SurfaceWalker) -> void:
	var length: float = TRAIL_LENGTH * (0.4 if reduced_motion else 1.0)
	var points: PackedVector3Array = walker.recent_points(length)
	for index: int in TRAIL_DOTS:
		var at: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), tip)
		var part: float = float(index + 1) / (TRAIL_DOTS + 1)
		var place: float = part * (points.size() - 1)
		var slot: int = floori(place)
		if points.size() > 2 and slot + 1 < points.size():
			var spot: Vector3 = points[slot].lerp(points[slot + 1], place - slot)
			at = Transform3D(
				_facing_basis(walker.normal).scaled(Vector3.ONE * lerpf(0.10, 0.025, part)),
				spot + walker.normal * (LIFT + 0.002)
			)
		_trail.set_instance_transform(index, at)
		_trail.set_instance_color(index, Color(1.0, 0.18, 0.26, (1.0 - part) * 0.55))


func _animate_heart(delta: float) -> void:
	_heart_time += delta
	var reveal: float = clampf(_heart_time / 0.8, 0.0, 1.0)
	var at: Vector3 = _heart_center + _heart_turn * _heart_point(reveal * TAU) * HEART_SIZE
	_dot.global_transform = Transform3D(_facing_basis(Vector3.UP), at + Vector3.UP * 0.012)
	_glow.global_position = _heart_center + Vector3.UP * 0.12
	_glow.light_energy = _glow_energy * 0.22
	# Once the heart is drawn, the dot melts into it.
	_dot_look.set_shader_parameter(&"opacity", 1.0 - smoothstep(0.8, 1.2, _heart_time))
	_heart.global_position = _heart_center + Vector3.UP * 0.03
	if not _heart.emitting and _heart_time < 2.4:
		_heart.emitting = true
	for index: int in TRAIL_DOTS:
		var part: float = float(index) / TRAIL_DOTS
		var shown: float = 1.0 if part <= reveal else 0.0
		var beat: float = 1.0 + 0.18 * sin(_heart_time * 7.0)
		_trail.set_instance_transform(index, Transform3D(
			_facing_basis(Vector3.UP).scaled(Vector3.ONE * 0.095 * shown * beat),
			_heart_center + _heart_turn * _heart_point(part * TAU) * HEART_SIZE * beat + Vector3.UP * 0.014
		))
		_trail.set_instance_color(index, Color(1.0, 0.16, 0.24, 1.0))
	if _heart_time > 2.4:
		_heart.emitting = false


## Heart outline in the floor plane, upright when seen from the south.
static func _heart_point(angle: float) -> Vector3:
	var x: float = pow(sin(angle), 3.0)
	var y: float = (
		13.0 * cos(angle) - 5.0 * cos(2.0 * angle) - 2.0 * cos(3.0 * angle) - cos(4.0 * angle)
	) / 16.0
	return Vector3(x, 0.0, -y)


## Basis whose +Z (the quad's face) points along `normal`.
static func _facing_basis(normal: Vector3) -> Basis:
	var side: Vector3 = Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.FORWARD
	var up: Vector3 = normal.cross(side).normalized()
	return Basis(up.cross(normal).normalized(), up, normal)


func _build_beam(radius: float, strength: float) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.8
	mesh.height = 1.0
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = BEAM_SHADER
	look.set_shader_parameter(&"strength", strength)
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = look
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	return beam


func _build_trail() -> void:
	var disc: QuadMesh = QuadMesh.new()
	disc.size = Vector2.ONE
	_trail = MultiMesh.new()
	_trail.transform_format = MultiMesh.TRANSFORM_3D
	_trail.use_colors = true
	_trail.mesh = disc
	_trail.instance_count = TRAIL_DOTS
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	var ramp: Gradient = Gradient.new()
	ramp.offsets = [0.0, 0.45, 1.0]
	ramp.colors = [Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
	texture.gradient = ramp
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.albedo_texture = texture
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.render_priority = 2
	var trail: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trail.multimesh = _trail
	trail.material_override = look
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-7, -1, -6), Vector3(14, 4, 12))
	trail.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(trail)


func _spark_material() -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(2.2, 2.0, 1.8)
	return look


func _build_sparks() -> CPUParticles3D:
	var sparks: CPUParticles3D = CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.amount = 46
	sparks.lifetime = 0.65
	sparks.direction = Vector3.UP
	sparks.spread = 72.0
	sparks.initial_velocity_min = 1.4
	sparks.initial_velocity_max = 4.2
	sparks.gravity = Vector3(0.0, -7.5, 0.0)
	sparks.scale_amount_min = 0.4
	sparks.scale_amount_max = 1.2
	var shrink: Curve = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	sparks.scale_amount_curve = shrink
	var tints: Gradient = Gradient.new()
	tints.offsets = [0.0, 0.5, 1.0]
	tints.colors = [Color("fff0b8"), Color("ffc046"), Color("ff3b4e")]
	sparks.color_initial_ramp = tints
	var bit: SphereMesh = SphereMesh.new()
	bit.radius = 0.021
	bit.height = 0.042
	bit.radial_segments = 6
	bit.rings = 3
	bit.material = _spark_material()
	sparks.mesh = bit
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(sparks)
	return sparks


func _build_heart() -> CPUParticles3D:
	var heart: CPUParticles3D = _build_sparks()
	heart.one_shot = false
	heart.explosiveness = 0.0
	heart.amount = 30
	heart.lifetime = 0.9
	heart.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	var points: PackedVector3Array = []
	for index: int in 40:
		points.append(_heart_point(TAU * index / 40.0) * HEART_SIZE)
	heart.emission_points = points
	heart.spread = 20.0
	heart.initial_velocity_min = 0.3
	heart.initial_velocity_max = 0.8
	heart.gravity = Vector3(0.0, 0.3, 0.0)
	return heart
