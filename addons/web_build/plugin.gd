@tool
extends EditorPlugin

const PackWasm: GDScript = preload("res://addons/web_build/pack_wasm.gd")

var _pack: PackWasm


func _enter_tree() -> void:
	_pack = PackWasm.new()
	add_export_plugin(_pack)


func _exit_tree() -> void:
	remove_export_plugin(_pack)
	_pack = null
