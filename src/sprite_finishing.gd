extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Task = preload("res://src/conversion_task.gd")
const BASIS := ["Fit inside the drawing", "Match reference height", "Match reference width", "Keep original scale", "Custom character height"]


static func clean(image: Image, options: Dictionary, task: Task = null) -> Image:
	var method := int(options.get("background_method", 1 if options.get("clear", false) else 0))
	var fringe := int(options.get("fringe", 0))
	var specks := int(options.get("remove_specks", 0))
	if method == 0 and fringe == 0 and specks == 0:
		return image
	var size := image.get_size()
	var count := size.x * size.y
	if not Artwork.memory_available(count * 16):
		return null
	var pixels := image.get_data()
	var mask := PackedByteArray()
	mask.resize(count)
	var color: Color = options.get("background", Color.WHITE)
	var tolerance := clampf(float(options.get("tolerance", 0.08)), 0, 1)
	var protection: Rect2i = options.get("protection", Rect2i())
	var protected_color: Color = options.get("protected_color", Color.TRANSPARENT)
	var background := Vector3i(color.r8, color.g8, color.b8)
	var important := Vector3i(protected_color.r8, protected_color.g8, protected_color.b8)
	var threshold := roundi(tolerance * 255.0)
	# Feathered backgrounds can have several rings. Follow the full band from the
	# outside when removing connected color, while protecting enclosed details.
	var connected_cutoff := mini(255, threshold + fringe * 12) if method == 1 else threshold
	if method != 0:
		for y in size.y:
			if task and y % 32 == 0 and not task.update():
				return null
			for x in size.x:
				var id := y * size.x + x
				var offset := id * 4
				if pixels[offset + 3] == 0:
					mask[id] = 1
				elif (not protection.has_area() or not protection.has_point(Vector2i(x, y))) and _distance(pixels, offset, background) <= connected_cutoff:
					if protected_color.a == 0.0 or _distance(pixels, offset, important) > 3:
						mask[id] = 1
		if method == 1:
			var queue := PackedInt32Array()
			for x in size.x:
				_seed(mask, queue, x)
				_seed(mask, queue, (size.y - 1) * size.x + x)
			for y in range(1, size.y - 1):
				_seed(mask, queue, y * size.x)
				_seed(mask, queue, (y + 1) * size.x - 1)
			var head := 0
			while head < queue.size():
				var id := queue[head]
				head += 1
				if task and head % 16384 == 0 and not task.update():
					return null
				if id % size.x > 0:
					_seed(mask, queue, id - 1)
				if id % size.x < size.x - 1:
					_seed(mask, queue, id + 1)
				if id >= size.x:
					_seed(mask, queue, id - size.x)
				if id < count - size.x:
					_seed(mask, queue, id + size.x)
		var removal := 2 if method == 1 else 1
		for id in count:
			if mask[id] == removal:
				pixels[id * 4 + 3] = 0
	if fringe > 0 and method != 1:
		var cutoff := mini(128, threshold + fringe * 12)
		for _pass in clampi(fringe, 1, 4):
			var erase := PackedInt32Array()
			for id in count:
				var offset := id * 4
				if pixels[offset + 3] == 0 or _distance(pixels, offset, background) > cutoff or not _beside_clear(pixels, size, id):
					continue
				if protection.has_point(Vector2i(id % size.x, id / size.x)) or (protected_color.a > 0 and _distance(pixels, offset, important) <= 3):
					continue
				erase.append(offset)
			for offset in erase:
				pixels[offset + 3] = 0
			if task and not task.update():
				return null
	if specks > 0:
		for id in count:
			if pixels[id * 4 + 3] == 0 or protection.has_point(Vector2i(id % size.x, id / size.x)) or (protected_color.a > 0 and _distance(pixels, id * 4, important) <= 3):
				continue
			var x := id % size.x
			var y := id / size.x
			var adjacent := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if (dx != 0 or dy != 0) and x + dx >= 0 and x + dx < size.x and y + dy >= 0 and y + dy < size.y and pixels[(id + dy * size.x + dx) * 4 + 3] > 0:
						adjacent = true
			if not adjacent:
				pixels[id * 4 + 3] = 0
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)


static func _distance(pixels: PackedByteArray, at: int, color: Vector3i) -> int:
	return maxi(absi(int(pixels[at]) - color.x), maxi(absi(int(pixels[at + 1]) - color.y), absi(int(pixels[at + 2]) - color.z)))


static func _seed(mask: PackedByteArray, queue: PackedInt32Array, id: int) -> void:
	if mask[id] == 1:
		mask[id] = 2
		queue.append(id)


static func _beside_clear(pixels: PackedByteArray, size: Vector2i, id: int) -> bool:
	return (id % size.x > 0 and pixels[(id - 1) * 4 + 3] == 0) or (id % size.x < size.x - 1 and pixels[(id + 1) * 4 + 3] == 0) or (id >= size.x and pixels[(id - size.x) * 4 + 3] == 0) or (id < size.x * (size.y - 1) and pixels[(id + size.x) * 4 + 3] == 0)


static func bounds(image: Image, ignore_specks: bool) -> Rect2i:
	var used := image.get_used_rect()
	if not ignore_specks or not used.has_area():
		return used
	var pixels := image.get_data()
	var size := image.get_size()
	var low := size
	var high := Vector2i(-1, -1)
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			var id := x + y * size.x
			if pixels[id * 4 + 3] < 48:
				continue
			if (x > 0 and pixels[(id - 1) * 4 + 3] >= 48) or (x + 1 < size.x and pixels[(id + 1) * 4 + 3] >= 48) or (y > 0 and pixels[(id - size.x) * 4 + 3] >= 48) or (y + 1 < size.y and pixels[(id + size.x) * 4 + 3] >= 48):
				low = low.min(Vector2i(x, y))
				high = high.max(Vector2i(x, y))
	return Rect2i(low, high - low + Vector2i.ONE) if high.x >= 0 else used


static func layout(crop: Rect2i, visible: Array[Rect2i], finish: Vector2i, options: Dictionary) -> Dictionary:
	var widths: Array[int] = []
	var heights: Array[int] = []
	var centers: Array[float] = []
	var feet: Array[int] = []
	for area in visible:
		if area.has_area():
			widths.append(area.size.x)
			heights.append(area.size.y)
			centers.append(float(area.position.x) + area.size.x * 0.5)
			feet.append(area.end.y)
	widths.sort()
	heights.sort()
	centers.sort()
	feet.sort()
	var median := Vector2i(widths[widths.size() / 2], heights[heights.size() / 2]) if not widths.is_empty() else crop.size
	var padding := clampi(int(options.get("padding", 0)), 0, (mini(finish.x, finish.y) - 1) / 2)
	var holding := finish - Vector2i.ONE * padding * 2
	var fit := minf(float(holding.x) / crop.size.x, float(holding.y) / crop.size.y)
	var reference: Image = options.get("reference")
	var reference_bounds := reference.get_used_rect() if reference else Rect2i()
	var scale := fit
	match int(options.get("scale_mode", 0)):
		1:
			if reference_bounds.has_area():
				scale = float(reference_bounds.size.y) / median.y
		2:
			if reference_bounds.has_area():
				scale = float(reference_bounds.size.x) / median.x
		3: scale = 1.0
		4: scale = float(maxi(1, int(options.get("character_height", finish.y)))) / median.y
	var limited := scale > fit
	var required := Vector2i((Vector2(crop.size) * scale).ceil()) + Vector2i.ONE * padding * 2
	if not options.get("allow_clipping", false):
		scale = minf(scale, fit)
	var scaled := Vector2i((Vector2(crop.size) * scale).round()).max(Vector2i.ONE)
	var position := (finish - scaled) / 2
	var ground := int(options.get("ground", -1))
	var center := int(options.get("center", -1))
	var suggest_ground := ground < 0
	var suggest_center := center < 0
	if options.get("align", false) and not feet.is_empty():
		if ground < 0:
			ground = clampi(reference_bounds.end.y - 1 if reference_bounds.has_area() else finish.y - padding - 1, 0, finish.y - 1)
		if center < 0:
			center = reference_bounds.get_center().x if reference_bounds.has_area() else finish.x / 2
		position = Vector2i(center - roundi((centers[centers.size() / 2] - crop.position.x) * scale), ground + 1 - roundi((feet[feet.size() / 2] - crop.position.y) * scale))
		if not options.get("allow_clipping", false):
			var aligned := position.clamp(Vector2i.ONE * padding, finish - scaled - Vector2i.ONE * padding)
			if suggest_center:
				center += aligned.x - position.x
				position.x = aligned.x
			if suggest_ground:
				ground += aligned.y - position.y
				position.y = aligned.y
	return {"scale": scale, "scaled": scaled, "position": position, "reference_bounds": reference_bounds, "visible": median, "limited": limited,
		"ground": ground, "center": center, "required": required, "origin_x": options.get("origin_x", -1), "origin_y": options.get("origin_y", -1),
		"source_center": centers[centers.size() / 2] if not centers.is_empty() else float(crop.get_center().x)}


static func place(image: Image, crop: Rect2i, finish: Vector2i, geometry: Dictionary, correction := Vector2i.ZERO) -> Image:
	var scaled: Vector2i = geometry.scaled
	if not Artwork.valid_size(scaled) or not Artwork.memory_available(Artwork.pixel_bytes(scaled) + Artwork.pixel_bytes(finish)):
		return null
	var cut := image.get_region(crop)
	if cut.get_size() != scaled:
		cut.resize(scaled.x, scaled.y, Image.INTERPOLATE_NEAREST)
	var result := Artwork.blank(finish)
	result.blit_rect(cut, Rect2i(Vector2i.ZERO, scaled), geometry.position + correction)
	return result
