extends Node3D
## Shapes the sun into window patches on the floor, like the concept painting.
##
## The room shell casts no shadow. Instead, these shadow-only bars hang where
## the ceiling would be. Each bar is authored as a rectangle on the floor and
## slid back along the sunlight to its height.

const HEIGHT: float = 3.4
## Floor rectangles as center X, center Z, size X, size Z.
const BARS: Array[Vector4] = [
	# Broad shade between the window bays.
	Vector4(0.75, 0.0, 1.15, 16.0),
	Vector4(-6.3, 0.0, 1.6, 16.0),
	Vector4(6.6, 0.0, 1.4, 16.0),
	Vector4(0.0, -4.9, 16.0, 1.7),
	Vector4(0.0, 2.2, 16.0, 0.75),
	# Thin window bars.
	Vector4(-2.75, 0.0, 0.13, 16.0),
	Vector4(3.75, 0.0, 0.13, 16.0),
	Vector4(0.0, -1.95, 16.0, 0.13),
	Vector4(0.0, 0.35, 16.0, 0.13),
]


func _ready() -> void:
	var sun: DirectionalLight3D = get_node("../Sun")
	var direction: Vector3 = -sun.global_basis.z
	var slide: Vector3 = direction * (HEIGHT / -direction.y)
	for bar: Vector4 in BARS:
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(bar.z, 0.03, bar.w)
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		instance.position = Vector3(bar.x - slide.x, HEIGHT, bar.y - slide.z)
		add_child(instance)
