extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Convert = preload("res://src/picture_conversion.gd")
const Decoder = preload("res://src/gif_decoder.gd")
const SIZES := [Vector2i(16, 16), Vector2i(32, 32), Vector2i(48, 48), Vector2i(64, 64), Vector2i(64, 128), Vector2i(96, 128), Vector2i(128, 128), Vector2i(128, 256), Vector2i(256, 256)]


static func decode_file(path: String) -> Dictionary:
	var opened := Artwork.read_local(path, Decoder.MAX_FILE)
	return Decoder.decode(opened.bytes) if opened.has("bytes") else {"error": "This GIF could not be opened. Use a local GIF under 32 MiB."}


static func movement_frames(movement: Dictionary, size: Vector2i) -> Dictionary:
	if size.x * size.y * movement.frames.size() > Decoder.MAX_PIXELS:
		return {"error": "This movement is too large to simplify as a whole. Use a smaller or shorter copy."}
	var frames: Array[Dictionary] = []
	for index in movement.frames.size():
		var render := Render.picture(movement, index, size)
		if not render:
			return {"error": "There is not enough memory to render every picture."}
		frames.append({"image": render, "ms": movement.frames[index].ms})
	return {"frames": frames, "size": size, "plays": movement.get("plays", 0 if movement.get("loop", true) else 1)}


static func prepare(source: Dictionary, finish: Vector2i, options: Dictionary) -> Dictionary:
	var frames: Array = source.frames
	if frames.is_empty() or not Artwork.valid_size(finish) or finish.x * finish.y * frames.size() > Decoder.MAX_PIXELS:
		return {"error": "Choose a smaller finished size or fewer pictures."}
	var clear_first: bool = options.get("clear", false) and options.get("crop", false)
	if clear_first:
		var cleaned: Array[Dictionary] = []
		for frame in frames:
			var settings := {"background": 1, "background_color": options.get("background", Color.WHITE), "tolerance": options.get("tolerance", 0.0)}
			var cleared := Convert.convert(frame.image, settings, null, false)
			if not cleared.has("picture"):
				return {"error": cleared.get("error", "The shared background could not be removed.")}
			cleaned.append({"image": cleared.picture, "ms": frame.ms})
		frames = cleaned
	var crop := Rect2i(Vector2i.ZERO, source.size)
	if options.get("crop", false):
		crop = Rect2i()
		for frame in frames:
			var used: Rect2i = frame.image.get_used_rect()
			if used.has_area():
				crop = crop.merge(used) if crop.has_area() else used
		if not crop.has_area():
			crop = Rect2i(Vector2i.ZERO, source.size)
	var settings := Convert.defaults(finish)
	settings.colors = options.get("colors", 0)
	settings.background = int(options.get("clear", false) and not clear_first)
	settings.background_color = options.get("background", Color.WHITE)
	settings.tolerance = options.get("tolerance", 0.0)
	settings.locked = options.get("locked", [])
	settings.method = 1
	var shared: Array = []
	if settings.colors > 0:
		var across := mini(8, frames.size())
		var palette_sample := Artwork.blank(Vector2i(64 * across, 64))
		for index in across:
			var image: Image = frames[index * frames.size() / across].image.get_region(crop)
			image.resize(64, 64, Image.INTERPOLATE_NEAREST)
			palette_sample.blit_rect(image, Rect2i(0, 0, 64, 64), Vector2i(index * 64, 0))
		var colors := Convert.convert(palette_sample, settings.merged({"size": palette_sample.get_size(), "detail": palette_sample.get_size()}, true), null, false)
		if colors.has("error"):
			return colors
		shared = colors.get("palette", [])
		settings.custom = shared
	var edited: Array[Dictionary] = []
	var bytes := 0
	for frame in frames:
		var image: Image = frame.image
		var prepared := Convert.convert(image.get_region(crop) if crop.size != image.get_size() else image, settings, null, false)
		if not prepared.has("picture"):
			return {"error": prepared.get("error", "One picture could not be simplified.")}
		var drawing := Artwork.new(finish)
		drawing.layers[0] = Artwork.make_layer("Animation artwork", prepared.picture)
		var captured := Art.capture(drawing)
		if captured.has("error"):
			return captured
		bytes += captured.art.bytes
		if bytes > Project.MAX_MEMORY:
			return {"error": "The editable pictures need too much memory. Choose a smaller finished size."}
		edited.append({"art": captured.art, "ms": maxi(Project.MIN_MS, int(frame.ms))})
	return {"frames": edited, "size": finish, "plays": source.plays, "crop": crop, "palette": shared}


static func project(result: Dictionary, title: String, direction: String) -> Project:
	var frames: Array = result.frames
	var motion := Project.new(result.size, frames[0].art)
	motion.name = title.left(100)
	direction = direction.strip_edges().left(55) if not direction.strip_edges().is_empty() else "Front"
	motion.set_directions([direction])
	motion.describe_sequence("Movement", direction, "")
	motion.set_play_count(result.plays)
	motion.set_duration([0], frames[0].ms)
	var rest: Array[Dictionary] = []
	rest.assign(frames.slice(1))
	if not rest.is_empty() and not motion.insert_frames(rest, 1):
		return null
	motion.select_frame(0)
	return motion
