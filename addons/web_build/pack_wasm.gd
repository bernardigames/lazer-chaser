@tool
extends EditorExportPlugin
## Gzips index.wasm in place after a Web export.
##
## The engine is a 32 MB file. Static hosts such as Cloudflare Pages refuse
## files over 25 MiB, and simple servers send it uncompressed. shell.html
## unpacks it in the browser, and accepts a plain file just as well.

const HOST_LIMIT: int = 25 * 1024 * 1024
const GZIP_MAGIC: PackedByteArray = [0x1f, 0x8b]

var _wasm_path: String = ""


func _get_name() -> String:
	return "PackWasm"


func _export_begin(
	features: PackedStringArray, _is_debug: bool, path: String, _flags: int
) -> void:
	_wasm_path = path.get_basename() + ".wasm" if features.has("web") else ""


## Runs once the platform has written all of its files.
func _export_end() -> void:
	# A .pck or .zip export has no engine next to it.
	if _wasm_path.is_empty() or not FileAccess.file_exists(_wasm_path):
		return
	var engine: PackedByteArray = FileAccess.get_file_as_bytes(_wasm_path)
	if engine.slice(0, 2) != GZIP_MAGIC:
		var packed: PackedByteArray = engine.compress(FileAccess.COMPRESSION_GZIP)
		var file: FileAccess = FileAccess.open(_wasm_path, FileAccess.WRITE)
		if packed.is_empty() or file == null:
			push_error("Could not pack %s" % _wasm_path)
			return
		file.store_buffer(packed)
		file.close()
	_report_sizes(_wasm_path.get_base_dir())


func _report_sizes(folder: String) -> void:
	for file_name: String in DirAccess.get_files_at(folder):
		var size: int = FileAccess.get_size(folder.path_join(file_name))
		if size > HOST_LIMIT:
			push_error("%s is over 25 MiB: %s" % [file_name, String.humanize_size(size)])
		elif file_name.get_extension() in ["wasm", "pck"]:
			print("Web build: %s is %s" % [file_name, String.humanize_size(size)])
