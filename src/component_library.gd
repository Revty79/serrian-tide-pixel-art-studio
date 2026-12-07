extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/component_art.gd")
const PIECE_EXT := "pixelpiece"
const ASSEMBLY_EXT := "pixelassembly"
const MAX_ITEMS := 512

var directory: String
var records: Array[Dictionary] = []
var _preferences := ConfigFile.new()


func _init(folder: String) -> void:
	directory = folder
	_preferences.load(directory.path_join("library.cfg"))
	refresh()


func _file(id: String) -> String:
	return directory.path_join(id + "." + PIECE_EXT)


func _thumbnail_file(id: String) -> String:
	return directory.path_join(id + ".png")


func refresh() -> void:
	records.clear()
	if not DirAccess.dir_exists_absolute(directory):
		return
	for name in DirAccess.get_files_at(directory):
		if name.get_extension() != PIECE_EXT or not Details.valid_id(name.get_basename()):
			continue
		var summary := Artwork.portable_summary(directory.path_join(name))
		if summary.is_empty() or summary.asset.id != name.get_basename():
			continue
		summary.favorite = _preferences.get_value("favorites", summary.asset.id, false) == true
		summary.recent = int(Details.number(_preferences.get_value("recent", summary.asset.id, 0), 0, 0, 5000000000))
		records.append(summary)
		if records.size() >= MAX_ITEMS:
			break


func record(id: String) -> Dictionary:
	for item in records:
		if item.asset.id == id:
			return item
	return {}


func query(words: String, category: String, collection: String, order: int) -> Array[Dictionary]:
	var matches: Array[Dictionary] = []
	var terms := words.strip_edges().to_lower().split(" ", false)
	for item in records:
		var asset: Dictionary = item.asset
		if (not category.is_empty() and asset.category != category) or (not collection.is_empty() and asset.collection != collection):
			continue
		if order == 1 and not item.favorite or order == 2 and item.recent == 0:
			continue
		var text := " ".join([asset.name, asset.category, asset.collection, asset.description, " ".join(asset.tags)]).to_lower()
		if not Array(terms).all(func(term: String) -> bool: return text.contains(term)):
			continue
		matches.append(item)
	if order == 2:
		matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.recent > b.recent if a.recent != b.recent else a.asset.name.naturalnocasecmp_to(b.asset.name) < 0)
	else:
		matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.asset.name.naturalnocasecmp_to(b.asset.name) < 0)
	return matches


func open(id: String) -> Dictionary:
	if not Details.valid_id(id) or not FileAccess.file_exists(_file(id)):
		return {"error": "This piece is missing from the library. You can still edit copies already placed in drawings."}
	var loaded := Artwork.load_project(_file(id))
	if loaded.has("document") and loaded.document.asset.get("id") != id:
		return {"error": "This file does not match its library entry."}
	return loaded


func thumbnail(id: String) -> Image:
	if not Details.valid_id(id):
		return null
	var bytes := Artwork.read_local(_thumbnail_file(id), 160 * 1024)
	if bytes.has("bytes"):
		var size := Artwork.png_dimensions(bytes.bytes)
		if size.x <= 112 and size.y <= 112:
			return Artwork.decode_png(bytes.bytes)
	return null


func save_piece(document: Artwork, values: Dictionary, expected_revision := 0) -> Dictionary:
	var target := Details.clean(values, document.dimensions)
	if target.is_empty() or target.name.is_empty():
		return {"error": "Give the piece a name before saving."}
	var id: String = target.id
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return {"error": "The studio could not open its local artwork library."}
	var previous := Artwork.portable_summary(_file(id))
	if expected_revision == 0:
		if FileAccess.file_exists(_file(id)):
			return {"error": "A library copy already uses this identity. Keep this file as a separate version."}
		if records.size() >= MAX_ITEMS:
			return {"error": "The library has reached 512 saved pieces. Export or remove a piece to make room."}
		target.revision = Details.revision(target.revision)
	elif previous.is_empty() or previous.asset.revision != expected_revision:
		return {"error": "The saved library piece changed. Reopen it, or save your work as a separate version."}
	else:
		target.revision = expected_revision + 1
	var old := document.asset
	document.asset = target
	var error := document.save_project(_file(id))
	if error != OK:
		document.asset = old
		return {"error": "Could not save this piece. Check free space and available memory, then try again."}
	var thumb := Art.thumbnail(document)
	Artwork.write_local(_thumbnail_file(id), thumb.save_png_to_buffer())
	refresh()
	return {"asset": target, "path": _file(id)}


func import_file(path: String, separate := false) -> Dictionary:
	var loaded := Artwork.load_project(path)
	if loaded.has("error"):
		return loaded
	var work: Artwork = loaded.document
	if work.asset.is_empty():
		return {"error": "This drawing has no saved reusable artwork details. Open it in Draw Artwork and choose Save for reuse."}
	var asset := work.asset.duplicate(true)
	if FileAccess.file_exists(_file(asset.id)):
		if not separate:
			return {"error": "This artwork is already in your library. Import a separate copy to keep both.", "duplicate": true}
		asset.id = Details.new_id()
		asset.revision = 1
		asset.name = (str(asset.name) + " imported copy").left(80)
	return save_piece(work, asset)


func export_file(id: String, destination: String) -> String:
	var loaded := open(id)
	if loaded.has("error"):
		return loaded.error
	var work: Artwork = loaded.document
	var portable_format := PIECE_EXT if work.asset.kind == "piece" else ASSEMBLY_EXT
	if destination.get_extension().to_lower() != portable_format:
		return "Use the suggested file ending so the studio can recognize the artwork."
	if ProjectSettings.globalize_path(destination).simplify_path().to_lower() == ProjectSettings.globalize_path(_file(id)).simplify_path().to_lower():
		return "Choose a different folder to save a portable copy."
	return "" if work.save_project(destination) == OK else "Could not export this artwork. Try a folder with more space."


func mark_used(id: String) -> void:
	if not record(id).is_empty():
		_preferences.set_value("recent", id, int(Time.get_unix_time_from_system()))
		_save_preferences()


func favorite(id: String, value: bool) -> bool:
	var item := record(id)
	if item.is_empty():
		return false
	_preferences.set_value("favorites", id, value)
	return _save_preferences()


func _save_preferences() -> bool:
	if Artwork.write_local(directory.path_join("library.cfg"), _preferences.encode_to_text().to_utf8_buffer()) != OK:
		return false
	refresh()
	return true


func remove(id: String) -> String:
	if not Details.valid_id(id) or not FileAccess.file_exists(_file(id)):
		return "This piece is already missing from the library."
	var removed := directory.path_join("Removed")
	if DirAccess.make_dir_recursive_absolute(removed) != OK:
		return "The studio could not prepare a safe place to move this piece."
	var destination := removed.path_join(id + "." + PIECE_EXT)
	if FileAccess.file_exists(destination):
		destination = removed.path_join(id + "-" + Details.new_id() + "." + PIECE_EXT)
	if DirAccess.rename_absolute(_file(id), destination) != OK:
		return "The piece could not be moved out of the library. Close other apps using it and try again."
	if FileAccess.file_exists(_thumbnail_file(id)):
		DirAccess.remove_absolute(_thumbnail_file(id))
	refresh()
	return ""
