extends RefCounted

const Fit = preload("res://src/equipment_fit.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Components = preload("res://src/component_art.gd")
const Fashion = preload("res://src/character_profile.gd")
const Construction = preload("res://src/character_construction.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Collection = preload("res://src/specialty_project.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const Pictures = preload("res://src/assisted_art.gd")
const Sheet = preload("res://src/animation_files.gd")
const Anatomy = preload("res://src/anatomy_project.gd")
const FlatRig = preload("res://src/anatomy_flat_rig.gd")
const PoseShelf = preload("res://src/anatomy_pose_shelf.gd")
const TYPE := {
	"pixelfit": "Equipment or outfit", "pixelstudio": "Drawing", "pixelbuild": "Original character", "pixelcharacter": "Fashion character",
	"pixelpiece": "Reusable artwork", "pixelassembly": "Assembly", "pixelmotion": "Animation",
	"pixelcollection": "Artwork collection", "pixelanatomy": "3D character", "pixelrig": "Movable drawing", "pixelpose": "Body pose",
	"png": "Picture", "jpg": "Picture", "jpeg": "Picture", "webp": "Picture",
}
const FILTER := "*.pixelfit, *.pixelstudio, *.pixelbuild, *.pixelcharacter, *.pixelpiece, *.pixelassembly, *.pixelmotion, *.pixelcollection, *.pixelanatomy, *.pixelrig, *.pixelpose, *.png, *.jpg, *.jpeg, *.webp ; Artwork"


static func key(path: String) -> String:
	var normalized := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
	return normalized.to_lower() if OS.get_name() == "Windows" else normalized


static func extension(path: String) -> String:
	return path.get_extension().to_lower()


static func is_reusable(row: Dictionary) -> bool:
	return not str(row.get("identity", "")).is_empty() and extension(row.get("path", "")) in ["pixelpiece", "pixelassembly"]


static func _header(path: String, signatures: Array, limit: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 4:
		return {}
	var prefix := file.get_buffer(8).get_string_from_ascii()
	var bytes := PackedByteArray()
	if prefix in signatures:
		var count := file.get_32()
		if count < 2 or count > limit or count > file.get_length() - file.get_position():
			return {}
		bytes = file.get_buffer(count)
	elif prefix.begins_with("{") and file.get_length() <= limit:
		file.seek(0)
		bytes = file.get_buffer(file.get_length())
	else:
		return {}
	var parsed: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	return parsed if parsed is Dictionary else {}


static func _picture_size(path: String) -> Vector2i:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > Artwork.MAX_PNG_BYTES:
		return Vector2i.ZERO
	var bytes := file.get_buffer(mini(file.get_length(), 33 if extension(path) == "png" else 256 * 1024))
	if extension(path) == "webp":
		return Pictures.webp_size(bytes)
	return Artwork.png_dimensions(bytes) if extension(path) == "png" else Pictures.jpeg_size(bytes)


static func describe(path: String) -> Dictionary:
	var ext := extension(path)
	if not TYPE.has(ext):
		return {}
	var info := {"type": TYPE[ext], "name": path.get_file().get_basename(), "size": [], "layers": 0, "frames": 0, "directions": [],
		"movements": [], "source": "", "use": "", "category": "", "tags": [], "description": "", "points": [],
		"physical": {}, "relationship_count": 0, "origin": [], "revision": 0, "companions": []}
	var data := {}
	var extent := Vector2i.ZERO
	match ext:
		"pixelfit":
			var loaded := Fit.read(path)
			if not loaded.has("items"):
				return {}
			extent = loaded.image.get_size()
			info.directions = loaded.items[0].views.keys()
			info.category = loaded.items[0].category
			info.layers = loaded.items.size()
		"pixelanatomy":
			var loaded := Anatomy.read(path, "character")
			if not loaded.has("project"):
				return {}
			var state: Dictionary = loaded.project.state
			info.name = state.name
			extent = Vector2i(state.render.width, state.render.height)
		"pixelpose":
			var loaded := PoseShelf.read(path)
			if loaded.has("error"):
				return {}
			info.name = loaded.name
			info.category = loaded.category
		"pixelrig":
			var loaded := FlatRig.read(path)
			if not loaded.has("rig"):
				return {}
			info.name = loaded.rig.title()
			extent = loaded.rig.source.dimensions
			info.layers = loaded.rig.pieces.layers.size()
		"pixelmotion":
			data = _header(path, [Motion.SIGNATURE], Motion.MAX_HEADER)
			if data.get("version") != 1 or not data.get("sequences") is Array:
				return {}
			extent = Details.pair(data.get("size"))
			info.name = Details.label(data.get("name"), 100)
			info.directions = data.get("directions", [])
			info.origin = data.guides.get("origin", []) if data.get("guides") is Dictionary else []
			for movement in data.sequences:
				if movement is Dictionary and movement.get("frames") is Array:
					if movement.get("placeholder", false) == true and movement.frames.size() == 1:
						var frame: Variant = movement.frames[0]
						if frame is Dictionary and Details.whole(frame.get("art")) and data.get("art") is Array and int(frame.art) >= 0 and int(frame.art) < data.art.size():
							var stored: Variant = data.art[int(frame.art)]
							if stored is Dictionary and stored.get("layers") is Array and stored.layers.size() == 1 and stored.layers[0] is Dictionary and stored.layers[0].get("blob") == -1 and stored.get("pieces") == {}:
								continue
					var enabled := Motion.active_indices(movement.frames).size()
					info.movements.append({"name": Details.label(movement.get("name")), "direction": Details.label(movement.get("direction")), "count": movement.frames.size(), "enabled_count": enabled, "id": movement.get("id", ""), "links": movement.links.size() if movement.get("links") is Dictionary else 0})
					info.frames += movement.frames.size()
		"pixelcollection":
			data = _header(path, [Collection.SIGNATURE], Collection.MAX_HEADER)
			if data.get("version") != 1 or not data.get("records") is Array:
				return {}
			info.name = Details.label(data.get("name"), 100)
			info.entries = data.records.size()
			info.tiles = data.records.filter(func(row: Variant) -> bool: return row is Dictionary and row.get("kind") == "tile").size()
			info.sections = data.records.filter(func(row: Variant) -> bool: return row is Dictionary and row.get("kind") == "section").size()
			extent = Details.pair(data.get("tile_size")) if info.tiles > 0 else Vector2i.ZERO
		"pixelcharacter":
			var loaded := Fashion.load_character(path)
			if not loaded.has("character"):
				return {}
			info.name = loaded.character.title()
			var artwork: Artwork = loaded.character.to_artwork()
			extent = artwork.dimensions
			info.layers = artwork.layers.size()
		"png", "jpg", "jpeg", "webp":
			extent = _picture_size(path)
			var base := path.get_basename()
			for suffix in [".frames.json", ".tiles.json", ".regions.json"]:
				if FileAccess.file_exists(base + suffix):
					info.companions.append(base + suffix)
			if FileAccess.file_exists(base + ".frames.json"):
				info.type = "Sprite sheet"
			elif FileAccess.file_exists(base + ".tiles.json"):
				info.type = "Tile sheet"
			elif FileAccess.file_exists(base + ".regions.json"):
				info.type = "Interface artwork"
		_:
			data = _header(path, [Artwork.STREAM_HEADER, Artwork.REFERENCE_HEADER, Artwork.COMPONENT_HEADER], Artwork.MAX_PORTABLE_HEADER)
			if data.is_empty() and ext == "pixelstudio":
				data = _header(path, [], Artwork.MAX_PROJECT_BYTES)
			if data.get("format") != Artwork.FORMAT or not Details.whole(data.get("width")) or not Details.whole(data.get("height")):
				return {}
			extent = Vector2i(int(data.width), int(data.height))
			info.layers = data.get("layers", []).size() if data.get("layers") is Array else 0
			var asset: Variant = data.get("asset")
			if asset is Dictionary and not asset.is_empty() and Artwork.valid_size(extent):
				var meta := Details.clean(asset, extent)
				info.merge({"name": meta.name, "category": meta.category, "description": meta.description, "tags": meta.tags,
					"source": meta.origin, "directions": [meta.view] if not meta.view.is_empty() else [], "points": meta.points,
					"physical": meta.physical, "origin": meta.pivot, "revision": meta.revision, "identity": meta.id,
					"relationship_count": data.get("placements", {}).size(), "type": "Assembly" if meta.kind == "assembly" else TYPE[ext]}, true)
			if ext == "pixelbuild" and data.get("construction") is Dictionary:
				info.name = Details.label(data.construction.get("name"), 100)
	if not Artwork.valid_size(extent) and ext not in ["pixelcollection", "pixelpose"]:
		return {}
	info.size = Details.packed(extent) if extent != Vector2i.ZERO else []
	info.name = path.get_file().get_basename() if info.name.is_empty() else info.name
	info.modified = FileAccess.get_modified_time(path)
	# Filesystems do not expose a portable birth time. Registration is recorded by the catalog.
	return info


static func open_artwork(path: String) -> Dictionary:
	match extension(path):
		"pixelfit":
			return Fit.read(path)
		"pixelanatomy":
			return Anatomy.read(path, "character")
		"pixelpose":
			return PoseShelf.read(path)
		"pixelrig":
			var loaded := FlatRig.read(path)
			if not loaded.has("rig"):
				return loaded
			return {"rig": loaded.rig, "document": loaded.rig.source}
		"pixelmotion":
			var loaded := Motion.load_file(path)
			return {"motion": loaded.project} if loaded.has("project") else loaded
		"pixelcollection":
			var loaded := Collection.read(path)
			return {"collection": loaded.project} if loaded.has("project") else loaded
		"pixelcharacter":
			var loaded := Fashion.load_character(path)
			return {"document": loaded.character.to_artwork()} if loaded.has("character") else loaded
		"png", "jpg", "jpeg", "webp":
			return Pictures.open_picture(path)
		_:
			return Artwork.load_project(path)


static func image(source: Dictionary, limit := 0, frame := 0) -> Image:
	if source.has("image"):
		return Pixels.fit_image(source.image, limit) if limit > 0 else source.image
	if source.has("document"):
		var drawing: Artwork = source.document
		if limit > 0:
			return Components.thumbnail(drawing, limit)
		return drawing.composite() if Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 2) else null
	if source.has("motion"):
		var motion: Motion = source.motion
		var movement := motion.sequence()
		return Render.picture(movement, clampi(frame, 0, movement.frames.size() - 1), motion.dimensions, limit)
	if source.has("collection"):
		var collection: Collection = source.collection
		if not collection.records.is_empty():
			var row: Dictionary = collection.records[0]
			var drawing: Artwork = row.art.restore(row.size, false)
			if drawing:
				return image({"document": drawing}, limit)
	return null


static func thumbnail(path: String, limit := 96) -> Image:
	return image(open_artwork(path), limit)


static func slug(value: String) -> String:
	var regex := RegEx.new()
	regex.compile("[^a-zA-Z0-9]+")
	var result := regex.sub(value.to_lower(), "-", true).trim_prefix("-").trim_suffix("-").left(70).trim_suffix("-")
	if result.is_empty():
		return "artwork"
	if result in ["con", "aux", "nul", "prn", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]:
		return "art-" + result
	return result


static func streaming_hash(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return ""
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	while file.get_position() < file.get_length():
		var chunk := file.get_buffer(1024 * 1024)
		if chunk.is_empty():
			return ""
		hash.update(chunk)
	return hash.finish().hex_encode()


static func copy_file(source: String, target: String) -> Error:
	var file := FileAccess.open(source, FileAccess.READ)
	if not file:
		return ERR_CANT_OPEN
	return Artwork.write_atomic(target, func(out: FileAccess) -> Error:
		while file.get_position() < file.get_length():
			var chunk := file.get_buffer(1024 * 1024)
			if chunk.is_empty():
				return ERR_FILE_CANT_READ
			out.store_buffer(chunk)
			if out.get_error() != OK:
				return out.get_error()
		return OK
	)
