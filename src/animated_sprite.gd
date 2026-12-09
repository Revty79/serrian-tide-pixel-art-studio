extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Convert = preload("res://src/picture_conversion.gd")
const Decoder = preload("res://src/gif_decoder.gd")
const Finish = preload("res://src/sprite_finishing.gd")
const Task = preload("res://src/conversion_task.gd")
const SIZES := [Vector2i(16, 16), Vector2i(32, 32), Vector2i(48, 48), Vector2i(64, 64), Vector2i(64, 128), Vector2i(96, 128), Vector2i(128, 128), Vector2i(128, 256), Vector2i(256, 256)]


static func decode_file(path: String) -> Dictionary:
	var opened := Artwork.read_local(path, Decoder.MAX_FILE)
	return Decoder.decode(opened.bytes) if opened.has("bytes") else {"error": "This GIF could not be opened. Use a local GIF under 32 MiB."}


static func still_frame(image: Image) -> Dictionary:
	var copy := image.duplicate()
	copy.convert(Image.FORMAT_RGBA8)
	return {"frames": [{"image": copy, "ms": 100}], "size": copy.get_size(), "plays": 1}


static func movement_frames(movement: Dictionary, size: Vector2i, selected: Array[int] = []) -> Dictionary:
	var indices: Array[int] = selected.duplicate()
	if indices.is_empty():
		for index in movement.frames.size():
			indices.append(index)
	if size.x * size.y * indices.size() > Decoder.MAX_PIXELS:
		return {"error": "This movement is too large to simplify as a whole. Use a smaller or shorter copy."}
	var frames: Array[Dictionary] = []
	for index in indices:
		var render := Render.picture(movement, index, size)
		if not render:
			return {"error": "There is not enough memory to render every picture."}
		frames.append({"image": render, "ms": movement.frames[index].ms})
	return {"frames": frames, "size": size, "plays": movement.get("plays", 0 if movement.get("loop", true) else 1)}


static func prepare(source: Dictionary, finish: Vector2i, options: Dictionary, task: Task = null) -> Dictionary:
	var frames: Array = source.frames
	if frames.is_empty() or not Artwork.valid_size(finish) or finish.x * finish.y * frames.size() > Decoder.MAX_PIXELS:
		return {"error": "Choose a smaller finished size or fewer pictures."}
	var settings := Convert.defaults(finish)
	settings.colors = options.get("colors", 0)
	settings.locked = options.get("locked", [])
	settings.method = 1
	var visible: Array[Rect2i] = []
	var combined := Rect2i()
	var full := Rect2i(Vector2i.ZERO, source.size)
	# Keep at most a small sample of the cleaned sources for color estimation.
	var samples: Array[Image] = []
	var cleaned: Array[Image] = []
	var source_pixels: int = source.size.x * source.size.y * frames.size()
	var keep_cleaned := source_pixels <= 2097152 and Artwork.memory_available(source_pixels * 8)
	var stride := maxi(1, ceili(frames.size() / 8.0))
	var cleared := 0
	var sampled := 0
	var cleanup_active: bool = options.get("background_method", 0) != 0 or int(options.get("fringe", 0)) > 0 or int(options.get("remove_specks", 0)) > 0
	for index in frames.size():
		if task and not task.update("Checking background and bounds for picture %d of %d…" % [index + 1, frames.size()]):
			return {"cancelled": true}
		var image := Finish.clean(frames[index].image, options, task)
		if not image:
			return {"cancelled": true} if task and not task.update() else {"error": "There is not enough memory for background cleanup."}
		if keep_cleaned:
			cleaned.append(image)
		if cleanup_active and index % stride == 0:
			var original: Image = frames[index].image
			var grid := Vector2i(ceili(image.get_width() / 32.0), ceili(image.get_height() / 32.0))
			for y in range(0, image.get_height(), grid.y):
				for x in range(0, image.get_width(), grid.x):
					if original.get_pixel(x, y).a > 0:
						sampled += 1
						if image.get_pixel(x, y).a == 0:
							cleared += 1
		var used := Finish.bounds(image, options.get("ignore_noise", false))
		visible.append(used)
		if used.has_area():
			combined = combined.merge(used) if combined.has_area() else used
		if settings.colors > 0 and index % stride == 0:
			var small := image.get_region(used if used.has_area() else Rect2i(0, 0, 1, 1))
			small.resize(64, 64, Image.INTERPOLATE_NEAREST)
			samples.append(small)
	var crop: Rect2i = options.get("manual_crop", Rect2i()).intersection(full)
	if not crop.has_area():
		crop = combined if options.get("crop", false) and combined.has_area() else full
	var geometry := Finish.layout(crop, visible, finish, options)
	var shared: Array = []
	if settings.colors > 0:
		var reference: Image = options.get("reference")
		if reference and options.get("reference_palette", false):
			samples = [reference.duplicate()]
			samples[0].resize(64, 64, Image.INTERPOLATE_NEAREST)
		var palette_sample := Artwork.blank(Vector2i(64 * samples.size(), 64))
		for index in samples.size():
			palette_sample.blit_rect(samples[index], Rect2i(0, 0, 64, 64), Vector2i(index * 64, 0))
		var colors := Convert.convert(palette_sample, settings.merged({"size": palette_sample.get_size(), "detail": palette_sample.get_size()}, true), task, false)
		if colors.has("error"):
			return colors
		if colors.has("cancelled"):
			return colors
		shared = colors.get("palette", [])
		settings.custom = shared
	var edited: Array[Dictionary] = []
	var bytes := 0
	var clipping := 0
	var finished_bounds: Array[Rect2i] = []
	for index in frames.size():
		var frame: Dictionary = frames[index]
		if task and not task.update("Finishing picture %d of %d…" % [index + 1, frames.size()]):
			return {"cancelled": true}
		var image := cleaned[index] if keep_cleaned else Finish.clean(frame.image, options, task)
		if not image:
			return {"cancelled": true} if task and not task.update() else {"error": "The picture could not be cleaned."}
		var area := visible[index]
		var correction := Vector2i.ZERO
		if area.has_area() and options.get("steady_x", false):
			correction.x = roundi((geometry.source_center - area.position.x - area.size.x * 0.5) * geometry.scale)
		if area.has_area():
			var top: Vector2i = Vector2i((Vector2(area.position - crop.position) * geometry.scale).round()) + geometry.position + correction
			var bottom: Vector2i = Vector2i((Vector2(area.end - crop.position) * geometry.scale).round()) + geometry.position + correction
			if not Rect2i(Vector2i.ZERO, finish).encloses(Rect2i(top, bottom - top)) or not crop.encloses(area):
				clipping += 1
		var placed := Finish.place(image, crop, finish, geometry, correction)
		if not placed:
			return {"error": "These settings need too much memory. Try a smaller size or scale."}
		if settings.colors > 0:
			var converted := Convert.convert(placed, settings, task, false)
			if not converted.has("picture"):
				return converted
			placed = converted.picture
		finished_bounds.append(placed.get_used_rect())
		var drawing := Artwork.new(finish)
		drawing.layers[0] = Artwork.make_layer("Animation artwork", placed)
		var captured := Art.capture(drawing)
		if captured.has("error"):
			return captured
		bytes += captured.art.bytes
		if bytes > Project.MAX_MEMORY:
			return {"error": "The editable pictures need too much memory. Choose a smaller finished size."}
		edited.append({"art": captured.art, "ms": maxi(Project.MIN_MS, int(frame.ms))})
	return {"frames": edited, "size": finish, "plays": source.plays, "crop": crop, "palette": shared, "geometry": geometry, "bounds": finished_bounds, "clipping": clipping,
		"cleanup_sample": float(cleared) / maxi(1, sampled) if cleanup_active else -1.0}


static func project(result: Dictionary, title: String, direction: String) -> Project:
	var frames: Array = result.frames
	var motion := Project.new(result.size, frames[0].art)
	motion.name = title.left(100)
	direction = direction.strip_edges().left(55) if not direction.strip_edges().is_empty() else "Front"
	motion.set_directions([direction])
	motion.describe_sequence("Movement", direction, "")
	motion.set_play_count(result.plays)
	var geometry: Dictionary = result.get("geometry", {})
	if geometry.get("ground", -1) >= 0 or geometry.get("origin_x", -1) >= 0 or geometry.get("origin_y", -1) >= 0:
		var ground := clampi(int(geometry.get("ground", motion.dimensions.y - 1)), 0, motion.dimensions.y - 1)
		var center := clampi(int(geometry.get("center", motion.dimensions.x / 2)), 0, motion.dimensions.x - 1)
		var x := int(geometry.get("origin_x", -1))
		var y := int(geometry.get("origin_y", -1))
		var origin := Vector2i(center if x < 0 else x, ground if y < 0 else y).clamp(Vector2i.ZERO, motion.dimensions - Vector2i.ONE)
		motion.set_guides(true, ground, origin, "")
	motion.set_duration([0], frames[0].ms)
	var rest: Array[Dictionary] = []
	rest.assign(frames.slice(1))
	if not rest.is_empty() and not motion.insert_frames(rest, 1):
		return null
	motion.select_frame(0)
	return motion
