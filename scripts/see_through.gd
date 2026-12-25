extends RefCounted
## Fades a group of meshes together.
##
## Forward+ has a per-mesh transparency for this. The Compatibility renderer
## ignores it, so there the meshes borrow see-through copies of their materials
## while faded and get the originals back afterwards. Blended meshes also drop
## their shadow there, so a hidden twin casts it instead.

const CompatLook: GDScript = preload("res://scripts/compat_look.gd")


## One material slot. Surface -1 is the mesh's material_override.
class Slot:
	var mesh: GeometryInstance3D
	var surface: int
	var original: Material
	var clear: BaseMaterial3D


var by_material: bool = CompatLook.active()

var _meshes: Array[GeometryInstance3D] = []
var _slots: Array[Slot] = []
var _copies: Dictionary[BaseMaterial3D, BaseMaterial3D] = {}
var _shadows: Array[MeshInstance3D] = []
var _faded: bool = false


func add(mesh: GeometryInstance3D) -> void:
	_meshes.append(mesh)
	if not by_material:
		return
	if mesh is MeshInstance3D and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		_add_shadow(mesh as MeshInstance3D)
	if mesh.material_override != null:
		_add_slot(mesh, -1, mesh.material_override, mesh.material_override)
		return
	var instance: MeshInstance3D = mesh as MeshInstance3D
	if instance == null or instance.mesh == null:
		return
	for surface: int in instance.mesh.get_surface_count():
		_add_slot(
			mesh, surface, instance.get_surface_override_material(surface),
			instance.get_active_material(surface)
		)


## 0 is solid, 1 is invisible.
func set_transparency(amount: float) -> void:
	if not by_material:
		for mesh: GeometryInstance3D in _meshes:
			mesh.transparency = amount
		return
	for source: BaseMaterial3D in _copies:
		_copies[source].albedo_color.a = source.albedo_color.a * (1.0 - amount)
	var faded: bool = amount > 0.0
	if faded == _faded:
		return
	_faded = faded
	for shadow: MeshInstance3D in _shadows:
		shadow.visible = faded
	for slot: Slot in _slots:
		var look: Material = slot.clear if faded else slot.original
		if slot.surface < 0:
			slot.mesh.material_override = look
		else:
			(slot.mesh as MeshInstance3D).set_surface_override_material(slot.surface, look)


func _add_shadow(mesh: MeshInstance3D) -> void:
	var shadow: MeshInstance3D = MeshInstance3D.new()
	shadow.name = "Shadow"
	shadow.mesh = mesh.mesh
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.visible = false
	mesh.add_child(shadow)
	_shadows.append(shadow)


func _add_slot(
	mesh: GeometryInstance3D, surface: int, original: Material, shown: Material
) -> void:
	var source: BaseMaterial3D = shown as BaseMaterial3D
	if source == null:
		return
	if not _copies.has(source):
		var copy: BaseMaterial3D = source.duplicate()
		copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Writing depth hides the far side of the same mesh.
		copy.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		_copies[source] = copy
	var slot: Slot = Slot.new()
	slot.mesh = mesh
	slot.surface = surface
	slot.original = original
	slot.clear = _copies[source]
	_slots.append(slot)
