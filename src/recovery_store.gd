extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const EXTENSIONS := {"drawing": "pixelstudio", "frame": "pixelstudio", "original": "pixelbuild",
	"fashion": "pixelcharacter", "animation": "pixelmotion", "collection": "pixelcollection",
	"anatomy": "pixelanatomy", "flat_rig": "pixelrig", "captured_motion": "pixelmotion"}
const MAX_TOTAL := 768 * 1024 * 1024
const MAX_ENTRY := Artwork.MAX_PORTABLE_BYTES
const MAX_REPORT := 12 * 1024
const MAX_COPIES := 12

var root: String


func _init(directory: String = "") -> void:
	root = directory


func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if root.is_empty() or not DirAccess.dir_exists_absolute(root):
		return result
	for name in DirAccess.get_files_at(root):
		if name.get_extension() != "json" or not Details.valid_id(name.get_basename()):
			continue
		var path := root.path_join(name)
		var file := Artwork.read_local(path, MAX_REPORT)
		var raw: Variant = JSON.parse_string(file.bytes.get_string_from_utf8()) if file.has("bytes") else null
		if not raw is Dictionary or raw.get("version") != 1 or raw.get("id") != name.get_basename() or not EXTENSIONS.has(raw.get("kind")):
			continue
		if not Details.valid_id(raw.get("payload")) or not Details.whole(raw.get("bytes")) or raw.bytes < 1 or raw.bytes > MAX_ENTRY:
			continue
		if not raw.get("title") is String or raw.title.length() > 160 or not raw.get("source") is String or raw.source.length() > 8192 or not Details.whole(raw.get("date")):
			continue
		var payload := data_path(raw)
		var copy := FileAccess.open(payload, FileAccess.READ)
		raw.readable = copy != null and copy.get_length() == int(raw.bytes)
		result.append(raw)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.date) > int(b.date))
	return result


func data_path(entry: Dictionary) -> String:
	if not EXTENSIONS.has(entry.get("kind")) or not Details.valid_id(entry.get("payload")):
		return ""
	return root.path_join(str(entry.payload) + "." + str(EXTENSIONS[entry.kind]))


func write(id: String, kind: String, title: String, source: String, save: Callable) -> Dictionary:
	if not Details.valid_id(id) or not EXTENSIONS.has(kind) or root.is_empty():
		return {"error": "The studio could not prepare an automatic copy."}
	var snapshot := entries()
	if snapshot.size() >= MAX_COPIES and not snapshot.any(func(row: Dictionary) -> bool: return row.id == id):
		return {"error": "Recovery storage is full. Review earlier copies before keeping another one."}
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return {"error": "The recovery folder could not be opened. Save your work manually."}
	var next := {"version": 1, "id": id, "payload": Details.new_id(), "kind": kind, "title": title.left(160),
		"source": source.left(8192), "date": int(Time.get_unix_time_from_system()), "bytes": 0}
	var path := data_path(next)
	var result: Error = save.call(path)
	if result != OK:
		return {"error": "The studio could not keep an automatic copy. Try saving your work manually."}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {"error": "The automatic copy could not be verified."}
	next.bytes = file.get_length()
	file.close()
	var used := int(next.bytes)
	var previous := {}
	for entry in snapshot:
		if entry.id == id:
			previous = entry
		else:
			used += int(entry.bytes)
	if used > MAX_TOTAL or next.bytes < 1 or next.bytes > MAX_ENTRY:
		DirAccess.remove_absolute(path)
		return {"error": "There is not enough recovery storage for this copy. Earlier copies stay available."}
	var report := JSON.stringify(next).to_utf8_buffer()
	if report.size() > MAX_REPORT or Artwork.write_local(root.path_join(id + ".json"), report) != OK:
		DirAccess.remove_absolute(path)
		return {"error": "The recovery list could not be updated. Earlier copies stay available."}
	if not previous.is_empty():
		DirAccess.remove_absolute(data_path(previous))
	next.readable = true
	return {"entry": next}


func discard(entry: Dictionary) -> bool:
	var id: String = entry.get("id", "")
	var data := data_path(entry)
	if not Details.valid_id(id) or data.is_empty():
		return false
	var path := root.path_join(id + ".json")
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		return false
	if FileAccess.file_exists(data):
		DirAccess.remove_absolute(data)
	return true


func remove_orphans() -> void:
	if root.is_empty() or not DirAccess.dir_exists_absolute(root):
		return
	var keep := {}
	for row in entries():
		keep[data_path(row)] = true
	for name in DirAccess.get_files_at(root):
		var path := root.path_join(name)
		var age := int(Time.get_unix_time_from_system()) - FileAccess.get_modified_time(path)
		if age > 86400 and name.get_extension() in EXTENSIONS.values() and Details.valid_id(name.get_basename()) and not keep.has(path):
			DirAccess.remove_absolute(path)
