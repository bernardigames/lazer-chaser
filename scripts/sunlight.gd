extends Node3D
## Root of the room's lighting. The scene holds the Forward+ look.

const CompatLook: GDScript = preload("res://scripts/compat_look.gd")


func _ready() -> void:
	if CompatLook.active():
		CompatLook.light_room(self)
	if OS.has_feature("web"):
		get_window().size_changed.connect(_fit_resolution)
		_fit_resolution()


func _fit_resolution() -> void:
	get_window().scaling_3d_scale = CompatLook.web_scale_3d(get_window().size.y)
