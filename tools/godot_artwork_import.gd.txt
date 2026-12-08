extends RefCounted
## Loads Pixel Art Studio's PNG sheets and timing into Godot 4 SpriteFrames.


static func sprite_frames(companion: String, loop := true) -> Dictionary:
	var file := FileAccess.open(companion, FileAccess.READ)
	if not file or file.get_length() > 1024 * 1024:
		return {"error": "Sprite sheet information could not be read."}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or data.get("format") != "pixel-art-studio-sprite-sheet" or data.get("version") != 1 or not data.get("sheets") is Array or not data.get("frames") is Array or data.sheets.size() > 64 or data.frames.size() > 720:
		return {"error": "Choose a compatible Pixel Art Studio sprite sheet."}
	var textures: Array[Texture2D] = []
	var used := 0
	for page in data.sheets:
		if not page is Dictionary or not page.get("file") is String:
			return {"error": "A sheet has no file name."}
		var name: String = page.file
		if name != name.get_file() or name.contains("\\") or name.contains(":") or name.get_extension().to_lower() != "png":
			return {"error": "Each sheet PNG must be next to its description."}
		var png := FileAccess.open(companion.get_base_dir().path_join(name), FileAccess.READ)
		var width := int(page.get("width", 0))
		var height := int(page.get("height", 0))
		used += width * height * 4
		if not png or width < 1 or height < 1 or width > 4096 or height > 4096 or used > 256 * 1024 * 1024 or png.get_length() > 72 * 1024 * 1024:
			return {"error": "A required PNG is missing or the sheets are too large."}
		var bytes := png.get_buffer(png.get_length())
		if bytes.size() < 24 or bytes.slice(0, 8).hex_encode() != "89504e470d0a1a0a" or _uint32(bytes, 16) != width or _uint32(bytes, 20) != height:
			return {"error": "A sheet’s dimensions do not match its description."}
		var image := Image.new()
		if image.load_png_from_buffer(bytes) != OK or image.get_size() != Vector2i(width, height):
			return {"error": "A sheet PNG is damaged."}
		textures.append(ImageTexture.create_from_image(image))
	var sprite := SpriteFrames.new()
	var movements := {}
	var used_names := {}
	for info in data.frames:
		if not info is Dictionary or not info.get("movement_id") is String or not info.get("movement") is String or not info.get("direction") is String:
			return {"error": "A frame is missing its movement."}
		var identity: String = info.movement_id
		for field in ["sheet", "x", "y", "width", "height", "duration_ms"]:
			if not _whole(info.get(field)):
				return {"error": "A frame is missing dimensions or timing."}
		var sheet := int(info.sheet)
		var box := Rect2i(int(info.x), int(info.y), int(info.width), int(info.height))
		if sheet < 0 or sheet >= textures.size() or not box.has_area() or not Rect2i(Vector2i.ZERO, Vector2i(textures[sheet].get_size())).encloses(box) or info.duration_ms < 20 or info.duration_ms > 10000:
			return {"error": "A frame is outside its sheet or has invalid timing."}
		if not movements.has(identity):
			var readable := "%s · %s" % [info.movement, info.direction]
			var label := readable
			var index := 2
			while used_names.has(label):
				label = readable + " %d" % index
				index += 1
			used_names[label] = true
			movements[identity] = {"key": label, "movement": info.movement, "direction": info.direction}
			sprite.add_animation(label)
			sprite.set_animation_speed(label, 1000)
			sprite.set_animation_loop(label, loop)
		var crop := AtlasTexture.new()
		crop.atlas = textures[sheet]
		crop.region = Rect2(box)
		crop.filter_clip = true
		sprite.add_frame(movements[identity].key, crop, float(info.duration_ms))
	if movements.is_empty():
		return {"error": "This sheet has no available movement."}
	sprite.remove_animation(&"default")
	return {"frames": sprite, "movements": movements.values(), "origin": data.get("origin", [0, 0]), "ground": data.get("ground", 0)}


static func _whole(value: Variant) -> bool:
	return (value is float or value is int) and absf(float(value)) < 2000000000 and floorf(float(value)) == float(value)


static func _uint32(bytes: PackedByteArray, at: int) -> int:
	return (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3]
