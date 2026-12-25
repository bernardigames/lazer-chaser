extends Node3D
## Ozzie's look: drives the GLB's AnimationPlayer (or the stand-in rig) from
## the controller, and adds squash, lean, rump swing, dust and rainbow prints.

const AssetLibrary: GDScript = preload("res://scripts/asset_library.gd")
const FallbackArt: GDScript = preload("res://scripts/fallback_art.gd")
const Ozzie: GDScript = preload("res://scripts/ozzie.gd")

const LOOPS: PackedStringArray = ["idle_pant", "run", "scamper_low", "air"]
const ONE_SHOTS: PackedStringArray = ["jump", "land", "skid", "pounce", "belly_flop"]
const BLEND: float = 0.10
## Ground covered by one loop of the run and scamper clips at speed scale 1.
const RUN_CYCLE_SPEED: float = 3.4
const LOW_CYCLE_SPEED: float = 3.0
const SHADOW_ALPHA: float = 0.50
const PRINT_COUNT: int = 48
const PRINT_LIFE: float = 1.6
const RAINBOW: Array[Color] = [
	Color("12b5cf"), Color("45c97f"), Color("ffc52e"), Color("ff8628"), Color("ff4a57"),
]

var using_model: bool = false
var animation: AnimationPlayer
var celebrating: bool = false
var reduced_motion: bool = false

var _ozzie: Ozzie
var _art: Node3D
var _one_shot: String = ""
var _one_shot_left: float = 0.0
var _stretch: float = 0.0
var _stretch_speed: float = 0.0
var _yaw: float = 0.0
var _rump: float = 0.0
var _lean: float = 0.0
var _pitch: float = 0.0
var _tuck: float = 0.0
var _clock: float = 0.0
var _gait: float = 0.0
var _low_blend: float = 0.0
var _hop: float = 0.0
var _dust: Array[CPUParticles3D] = []
var _next_dust: int = 0
var _prints: MultiMesh
var _print_births: PackedFloat32Array = []
var _print_transforms: Array[Transform3D] = []
var _next_print: int = 0
var _print_side: float = 1.0
var _ribbon: MeshInstance3D
var _ribbon_mesh: ImmediateMesh = ImmediateMesh.new()
var _ribbon_points: Array[Vector4] = []
var _world_effects: Node3D
var _shadow: MeshInstance3D

@onready var _pivot: Node3D = %Pivot


func setup(ozzie: Ozzie, assets: AssetLibrary, effects_parent: Node3D) -> void:
	_ozzie = ozzie
	_world_effects = effects_parent
	_art = assets.instantiate_model("ozzie")
	using_model = _art != null
	if _art == null:
		_art = FallbackArt.build_ozzie()
	_pivot.add_child(_art)
	if using_model:
		animation = _art.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_prepare_clips()
	for mesh: Node in _art.find_children("*", "GeometryInstance3D", true, false):
		# Layer 2 receives his own soft key light.
		(mesh as GeometryInstance3D).layers = 3
	_build_effects()
	_build_shadow()
	ozzie.jumped.connect(_on_jumped)
	ozzie.bounced.connect(_on_jumped)
	ozzie.landed.connect(_on_landed)
	ozzie.skidded.connect(_on_skidded)
	ozzie.pounced.connect(_on_pounced)
	ozzie.footstep.connect(_on_footstep)
	reset()


func reset() -> void:
	celebrating = false
	_one_shot = ""
	_one_shot_left = 0.0
	_stretch = 0.0
	_stretch_speed = 0.0
	_rump = 0.0
	_lean = 0.0
	_pitch = 0.0
	_tuck = 0.0
	_low_blend = 0.0
	_hop = 0.0
	_yaw = atan2(-_ozzie.facing.x, -_ozzie.facing.z)
	_ribbon_points.clear()
	_ribbon_mesh.clear_surfaces()
	for index: int in PRINT_COUNT:
		_print_births[index] = -10.0
		_prints.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_play("idle_pant", 1.0, 0.0)
	_pose()


## Clips the model is missing, for the handoff report and tests.
func missing_clips() -> PackedStringArray:
	var missing: PackedStringArray = []
	for clip: String in LOOPS + ONE_SHOTS:
		if animation == null or _clip_name(clip).is_empty():
			missing.append(clip)
	return missing


func current_clip() -> String:
	return animation.assigned_animation if animation != null else ""


## Proud belly flop for the finish.
func celebrate() -> void:
	celebrating = true
	_one_shot = "belly_flop"
	_one_shot_left = INF
	_play("belly_flop", 1.0)
	_stretch_speed = -5.0


func crouch() -> void:
	_stretch_speed = -4.5


func _prepare_clips() -> void:
	if animation == null:
		return
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	for clip: String in LOOPS:
		var found: StringName = _clip_name(clip)
		if not found.is_empty():
			animation.get_animation(found).loop_mode = Animation.LOOP_LINEAR
	for clip: String in ONE_SHOTS:
		var found: StringName = _clip_name(clip)
		if not found.is_empty():
			animation.get_animation(found).loop_mode = Animation.LOOP_NONE


## Accepts the exact GDD name, or one with a rig prefix such as "OzzieRig|run".
func _clip_name(clip: String) -> StringName:
	if animation == null:
		return &""
	if animation.has_animation(clip):
		return StringName(clip)
	for candidate: String in animation.get_animation_list():
		if candidate.ends_with("|" + clip) or candidate.ends_with("/" + clip):
			return StringName(candidate)
	return &""


func _play(clip: String, rate: float = 1.0, blend: float = BLEND) -> void:
	var found: StringName = _clip_name(clip)
	if found.is_empty():
		return
	if animation.assigned_animation != found or not animation.is_playing():
		if animation.assigned_animation == found and _one_shot == clip:
			return
		animation.play(found, blend)
	animation.speed_scale = rate


func _start_one_shot(clip: String, longest: float) -> void:
	if celebrating:
		return
	_one_shot = clip
	var found: StringName = _clip_name(clip)
	_one_shot_left = longest
	if not found.is_empty():
		var length: float = animation.get_animation(found).length
		_one_shot_left = minf(length, longest)
		animation.stop(true)
		animation.play(found, 0.05)
		# Fit the clip to the move so no clip outlasts its action.
		animation.speed_scale = maxf(length / longest, 1.0)


func _physics_process(delta: float) -> void:
	if _ozzie == null:
		return
	_clock += delta
	_choose_clip(delta)
	_spring(delta)
	_pose()
	_place_shadow()
	_update_prints()
	_update_ribbon(delta)


func _choose_clip(delta: float) -> void:
	if _one_shot_left > 0.0 and not celebrating:
		_one_shot_left -= delta
		# Moving on beats finishing a flourish.
		if _one_shot == "land" and _ozzie.is_low:
			_one_shot_left = 0.0
	if celebrating or _one_shot_left > 0.0:
		return
	_one_shot = ""
	var speed: float = _ozzie.horizontal_speed()
	if _ozzie.airborne:
		_play("air")
	elif _ozzie.is_low:
		_play("scamper_low", clampf(speed / LOW_CYCLE_SPEED, 0.15, 2.2))
	elif speed > 0.35:
		var rate: float = clampf(speed / RUN_CYCLE_SPEED, 0.5, 2.0)
		_play("run", rate * (1.2 if _ozzie.zoomies else 1.0))
	else:
		_play("idle_pant")


func _spring(delta: float) -> void:
	# Damped spring for squash and stretch. Positive is tall.
	_stretch_speed += (-_stretch * 420.0 - _stretch_speed * 22.0) * delta
	_stretch = clampf(_stretch + _stretch_speed * delta, -0.32, 0.30)

	var target_yaw: float = atan2(-_ozzie.facing.x, -_ozzie.facing.z)
	var before: float = _yaw
	_yaw = lerp_angle(_yaw, target_yaw, minf(delta * 20.0, 1.0))
	var turn_rate: float = angle_difference(before, _yaw) / maxf(delta, 0.001)
	_rump = move_toward(_rump, 0.0, delta * 3.4)
	var speed_part: float = clampf(_ozzie.horizontal_speed() / 4.5, 0.0, 1.0)
	_lean = lerpf(_lean, clampf(turn_rate * 0.045, -0.38, 0.38) * speed_part, minf(delta * 14.0, 1.0))
	var wanted_pitch: float = 0.0
	if _ozzie.airborne:
		wanted_pitch = clampf(_ozzie.velocity.y * 0.055, -0.42, 0.40)
	_pitch = lerpf(_pitch, wanted_pitch, minf(delta * 13.0, 1.0))
	_low_blend = move_toward(_low_blend, 1.0 if _ozzie.is_low else 0.0, delta / 0.10)
	_hop = move_toward(_hop, 0.0, delta / 0.22)
	_tuck = lerpf(_tuck, _wall_tuck(), minf(delta * 18.0, 1.0))


## Ozzie is longer than his collider, so pull him back when his nose would
## poke into a wall or a cushion.
func _wall_tuck() -> float:
	var from: Vector3 = _ozzie.global_position + Vector3.UP * (0.16 if _ozzie.is_low else 0.30)
	var reach: float = 0.46
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + _ozzie.facing * reach, 1
	)
	var hit: Dictionary = _ozzie.get_world_3d().direct_space_state.intersect_ray(query)
	return reach - from.distance_to(hit["position"]) if not hit.is_empty() else 0.0


func _pose() -> void:
	_pivot.rotation = Vector3(0.0, _yaw + _rump, 0.0)
	var wide: float = 1.0 - _stretch * 0.55
	# The flop ends on a held pose, so keep him panting.
	var breath: float = sin(_clock * 13.0) * 0.012 if celebrating else 0.0
	_pivot.scale = Vector3(wide, 1.0 + _stretch + breath, wide)
	_art.position = Vector3(0.0, sin(_hop * PI) * 0.10, _tuck)
	_art.rotation = Vector3(_pitch, 0.0, _lean)
	# The skid clip swings its tail one way. Mirror it for the other turn.
	_art.scale.x = -1.0 if _one_shot == "skid" and _ozzie.skid_sign > 0.0 else 1.0
	if not using_model:
		_pose_stand_in()


## Procedural gait for the stand-in rig.
func _pose_stand_in() -> void:
	var speed: float = _ozzie.horizontal_speed()
	_gait += speed * 0.075
	var body: Node3D = _art.get_node("Body")
	var stride: float = clampf(speed / 4.5, 0.0, 1.0)
	var bob: float = absf(sin(_gait * 2.0)) * 0.035 * stride
	var pant: float = sin(_clock * 9.0) * 0.006 * (1.0 - stride)
	body.position.y = lerpf(0.29 + bob + pant, 0.165, _low_blend)
	body.scale.y = lerpf(1.0, 0.72, _low_blend)
	if celebrating:
		body.position.y = 0.15
		stride = 0.0
	for side: String in ["L", "R"]:
		var phase: float = 0.35 if side == "L" else 0.0
		var fore: Node3D = body.get_node("Fore_" + side)
		var hind: Node3D = body.get_node("Hind_" + side)
		if celebrating:
			fore.rotation.x = 1.4
			hind.rotation.x = -1.4
		elif _ozzie.airborne:
			fore.rotation.x = lerpf(fore.rotation.x, 1.05, 0.3)
			hind.rotation.x = lerpf(hind.rotation.x, -1.0, 0.3)
		else:
			fore.rotation.x = sin(_gait * 2.0 + phase) * 0.9 * stride + _low_blend * 0.5
			hind.rotation.x = -sin(_gait * 2.0 + phase + 0.4) * 0.9 * stride - _low_blend * 0.5
	var tail: Node3D = body.get_node("Tail")
	tail.rotation = Vector3(
		-_low_blend * 1.1, 0.0, sin(_clock * (16.0 if celebrating or _ozzie.zoomies else 9.0)) * 0.4
	)
	var ears: float = clampf(-_ozzie.velocity.y * 0.10, -0.5, 0.9) + stride * 0.25
	if _ozzie.zoomies:
		ears += 0.6
	body.get_node("Head/Ear_L").rotation.z = -ears
	body.get_node("Head/Ear_R").rotation.z = ears


# --- Reactions --------------------------------------------------------------


func _on_jumped() -> void:
	_stretch_speed = 5.2
	_start_one_shot("jump", 0.22)
	_puff(0.8, _ozzie.surface)


func _on_landed(surface: StringName, impact: float, _id: StringName) -> void:
	_stretch_speed = -clampf(impact * 0.75, 2.0, 7.0)
	_start_one_shot("land", 0.20)
	_puff(clampf(impact / 8.0, 0.5, 1.2), surface)


func _on_skidded(turn_sign: float) -> void:
	# The rump keeps going while the paws have already turned.
	_rump = clampf(-turn_sign * 0.52, -0.52, 0.52)
	if not _ozzie.is_low:
		_start_one_shot("skid", 0.20)
	_puff(1.2, _ozzie.surface)


func _on_pounced(_direction: Vector3) -> void:
	_hop = 0.0 if _ozzie.is_low else 1.0
	_stretch_speed = 3.0
	if not _ozzie.is_low:
		_start_one_shot("pounce", 0.28)
	_puff(1.0, _ozzie.surface)


func _on_footstep(surface: StringName) -> void:
	if _ozzie.zoomies:
		_stamp_print()
	if _ozzie.horizontal_speed() > 3.4:
		_puff(0.35, surface)


# --- Dust, prints and the rainbow -------------------------------------------


func _build_effects() -> void:
	for index: int in 10:
		var dust: CPUParticles3D = CPUParticles3D.new()
		dust.emitting = false
		dust.one_shot = true
		dust.explosiveness = 0.9
		dust.amount = 14
		dust.lifetime = 0.55
		dust.direction = Vector3.UP
		dust.spread = 78.0
		dust.initial_velocity_min = 0.35
		dust.initial_velocity_max = 1.25
		dust.gravity = Vector3(0.0, -0.9, 0.0)
		dust.damping_min = 1.5
		dust.damping_max = 3.0
		dust.scale_amount_min = 0.5
		dust.scale_amount_max = 1.3
		var fade: Curve = Curve.new()
		fade.add_point(Vector2(0.0, 0.55))
		fade.add_point(Vector2(0.3, 1.0))
		fade.add_point(Vector2(1.0, 0.0))
		dust.scale_amount_curve = fade
		var puff: QuadMesh = QuadMesh.new()
		puff.size = Vector2.ONE * 0.13
		var look: StandardMaterial3D = StandardMaterial3D.new()
		look.albedo_color = Color(1.0, 0.94, 0.84, 0.50)
		look.albedo_texture = _soft_disc()
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		look.vertex_color_use_as_albedo = true
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = look
		dust.mesh = puff
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dust.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_world_effects.add_child(dust)
		_dust.append(dust)

	_prints = MultiMesh.new()
	_prints.transform_format = MultiMesh.TRANSFORM_3D
	_prints.use_colors = true
	_prints.mesh = _build_paw_mesh()
	_prints.instance_count = PRINT_COUNT
	_print_births.resize(PRINT_COUNT)
	_print_transforms.resize(PRINT_COUNT)
	var prints: MultiMeshInstance3D = MultiMeshInstance3D.new()
	prints.name = "RainbowPrints"
	prints.multimesh = _prints
	prints.material_override = _glow_material()
	prints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	prints.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Prints move with set_instance_transform, so the bounds are the room.
	prints.custom_aabb = AABB(Vector3(-7, -1, -6), Vector3(14, 3, 12))
	_world_effects.add_child(prints)

	_ribbon = MeshInstance3D.new()
	_ribbon.name = "RainbowRibbon"
	_ribbon.mesh = _ribbon_mesh
	_ribbon.material_override = _glow_material()
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_world_effects.add_child(_ribbon)


## Draws each effect once at a hidden spot. See main.gd.
func warm_up(hidden_spot: Vector3) -> void:
	_dust[0].global_position = hidden_spot
	_dust[0].restart()
	for index: int in 3:
		var at: Vector3 = hidden_spot + Vector3.RIGHT * index * 0.1
		_ribbon_points.append(Vector4(at.x, at.y, at.z, 0.2))


static func _soft_disc() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var ramp: Gradient = Gradient.new()
	ramp.offsets = [0.0, 0.35, 1.0]
	ramp.colors = [Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)]
	texture.gradient = ramp
	return texture


## A soft blob below his paws, so jumps read clearly even in the shade.
func _build_shadow() -> void:
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(0.62, 0.92)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.20, 0.10, 0.05, SHADOW_ALPHA)
	look.albedo_texture = _soft_disc()
	_shadow = MeshInstance3D.new()
	_shadow.name = "BlobShadow"
	_shadow.mesh = quad
	_shadow.material_override = look
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_effects.add_child(_shadow)


func _place_shadow() -> void:
	var from: Vector3 = _ozzie.global_position + Vector3.UP * 0.10
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 2.5, 1
	)
	var hit: Dictionary = _ozzie.get_world_3d().direct_space_state.intersect_ray(query)
	_shadow.visible = not hit.is_empty()
	if hit.is_empty():
		return
	var height: float = maxf(_ozzie.global_position.y - hit["position"].y, 0.0)
	var spread: float = 1.0 - minf(height, 1.2) * 0.30
	_shadow.global_transform = Transform3D(
		Basis(Vector3.UP, _yaw).scaled(Vector3(spread, 1.0, spread)),
		hit["position"] + Vector3.UP * 0.008
	)
	# Material alpha, because Compatibility ignores per-mesh transparency.
	var look: StandardMaterial3D = _shadow.material_override
	look.albedo_color.a = SHADOW_ALPHA * (1.0 - clampf(height * 0.35, 0.0, 0.5))


func _glow_material() -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	return look


## One pad and four toes, flat on the floor and pointing along -Z.
func _build_paw_mesh() -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pads: Array[Vector4] = [
		Vector4(0.0, 0.022, 0.040, 0.032), Vector4(-0.043, -0.018, 0.015, 0.019),
		Vector4(-0.016, -0.043, 0.015, 0.020), Vector4(0.016, -0.043, 0.015, 0.020),
		Vector4(0.043, -0.018, 0.015, 0.019),
	]
	for pad: Vector4 in pads:
		for side: int in 14:
			var a: float = TAU * side / 14.0
			var b: float = TAU * (side + 1) / 14.0
			tool.set_color(Color.WHITE)
			tool.add_vertex(Vector3(pad.x, 0.0, pad.y))
			tool.set_color(Color.WHITE)
			tool.add_vertex(Vector3(pad.x + cos(a) * pad.z, 0.0, pad.y + sin(a) * pad.w))
			tool.set_color(Color.WHITE)
			tool.add_vertex(Vector3(pad.x + cos(b) * pad.z, 0.0, pad.y + sin(b) * pad.w))
	return tool.commit()


func _puff(power: float, surface: StringName) -> void:
	var dust: CPUParticles3D = _dust[_next_dust]
	_next_dust = (_next_dust + 1) % _dust.size()
	dust.global_position = _ozzie.global_position - _ozzie.facing * 0.16 + Vector3.UP * 0.04
	dust.amount = clampi(roundi(13.0 * power), 3, 18)
	dust.initial_velocity_max = 0.6 + power * 0.9
	var tint: Color = Color.WHITE
	if _ozzie.zoomies:
		tint = RAINBOW[_next_dust % RAINBOW.size()].lightened(0.25)
	elif surface == &"soft":
		tint = Color(1.0, 0.98, 0.95, 0.6)
	dust.color = tint
	dust.restart()


func _stamp_print() -> void:
	_print_side = -_print_side
	var side: Vector3 = _ozzie.facing.cross(Vector3.UP) * 0.09 * _print_side
	var basis: Basis = Basis(Vector3.UP, atan2(-_ozzie.facing.x, -_ozzie.facing.z))
	_print_transforms[_next_print] = Transform3D(
		basis.scaled(Vector3.ONE * 1.7), _ozzie.global_position + side + Vector3.UP * 0.012
	)
	_print_births[_next_print] = _clock
	_next_print = (_next_print + 1) % PRINT_COUNT


func _update_prints() -> void:
	for index: int in PRINT_COUNT:
		var age: float = _clock - _print_births[index]
		if age > PRINT_LIFE + 0.2:
			continue
		var left: float = clampf(1.0 - age / PRINT_LIFE, 0.0, 1.0)
		var color: Color = RAINBOW[index % RAINBOW.size()]
		color.a = minf(left * 1.6, 0.95)
		_prints.set_instance_color(index, color)
		var at: Transform3D = _print_transforms[index]
		if left <= 0.0:
			at = Transform3D(Basis.from_scale(Vector3.ZERO), at.origin)
		_prints.set_instance_transform(index, at)


## Five soft color bands streaming behind him during Zoomies.
func _update_ribbon(delta: float) -> void:
	for index: int in _ribbon_points.size():
		_ribbon_points[index].w -= delta
	while not _ribbon_points.is_empty() and _ribbon_points[0].w <= 0.0:
		_ribbon_points.remove_at(0)
	if _ozzie.zoomies and _ozzie.horizontal_speed() > 1.5:
		var at: Vector3 = _ozzie.global_position - _ozzie.facing * 0.30
		at.y += 0.17 if _ozzie.is_low else 0.27
		var life: float = 0.20 if reduced_motion else 0.42
		if _ribbon_points.is_empty() or _distance(_ribbon_points[-1], at) > 0.05:
			_ribbon_points.append(Vector4(at.x, at.y, at.z, life))
	_ribbon_mesh.clear_surfaces()
	if _ribbon_points.size() < 3:
		return
	for band: int in RAINBOW.size():
		_ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for index: int in _ribbon_points.size():
			var point: Vector4 = _ribbon_points[index]
			var taper: float = float(index) / (_ribbon_points.size() - 1)
			var height: float = 0.052 * lerpf(0.35, 1.0, taper)
			var wave: float = sin(_clock * 14.0 - index * 0.7) * 0.02
			var base: float = point.y + (2.0 - band) * height + wave
			var color: Color = RAINBOW[band]
			color.a = taper * 0.85
			_ribbon_mesh.surface_set_color(color)
			_ribbon_mesh.surface_add_vertex(Vector3(point.x, base + height * 0.5, point.z))
			_ribbon_mesh.surface_set_color(color)
			_ribbon_mesh.surface_add_vertex(Vector3(point.x, base - height * 0.5, point.z))
		_ribbon_mesh.surface_end()


static func _distance(from: Vector4, to: Vector3) -> float:
	return Vector3(from.x, from.y, from.z).distance_to(to)
