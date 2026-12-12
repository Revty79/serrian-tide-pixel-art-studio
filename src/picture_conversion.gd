extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Palette = preload("res://src/conversion_palette.gd")
const Task = preload("res://src/conversion_task.gd")
const COUNT_LIMIT := 4096
const SIZE_ERROR := "This conversion needs more memory. Try closing another app, lowering conversion detail, or choosing a smaller finished picture."
const METHODS := ["Smooth reduction", "Nearest pixel"]
const BACKGROUNDS := ["Keep original transparency", "Clear a chosen color", "Fill clear areas"]


static func defaults(size: Vector2i) -> Dictionary:
	return {"detail": size, "size": size, "fit": 0, "method": 0, "colors": 0, "accuracy": 0.75,
		"brightness": 0.0, "contrast": 1.0, "intensity": 1.0, "hue": 0.0, "edges": 0.0, "texture": 0.0,
		"dither": false, "cleanup": false, "outline": false, "outline_color": Color("#231b30"), "thickness": 1,
		"background": 0, "background_color": Color.WHITE, "tolerance": 0.0,
		"locked": [], "families": 0, "custom": [], "area": Rect2i()}


static func preset(index: int, size: Vector2i) -> Dictionary:
	var settings := defaults(size)
	match index:
		1:
			settings.merge({"colors": 256, "edges": 0.35}, true)
		2:
			settings.merge({"detail": _scaled(size, 0.82), "colors": 128, "edges": 0.6, "texture": 0.15}, true)
		3:
			var factor := minf(0.6, 160.0 / maxi(size.x, size.y))
			settings.merge({"detail": _scaled(size, factor), "colors": 24, "edges": 0.45, "texture": 0.24}, true)
	return settings


static func _scaled(size: Vector2i, factor: float) -> Vector2i:
	return Vector2i((Vector2(size) * factor).round()).max(Vector2i.ONE)


static func convert(original: Image, requested: Dictionary, task: Task = null, measure := true) -> Dictionary:
	if not original or original.is_empty() or not Artwork.valid_size(original.get_size()):
		return {"error": "Choose a picture from 1 to 4,096 pixels wide and tall."}
	var settings := defaults(original.get_size())
	settings.merge(requested, true)
	var detail: Vector2i = settings.detail
	var finish: Vector2i = settings.size
	if not Artwork.valid_size(detail) or not Artwork.valid_size(finish):
		return {"error": "Choose detail and finished dimensions from 1 to 4,096 pixels on each side."}
	if settings.colors < 0 or settings.colors > Palette.MAX_COLORS:
		return {"error": "Choose up to %d colors, or keep the original colors." % Palette.MAX_COLORS}
	if settings.colors > 0 and settings.locked.size() > settings.colors:
		return {"error": "The color limit cannot hold all protected colors. Increase the limit or remove a protected color."}
	if not Artwork.memory_available(_memory(original.get_size(), settings)):
		return {"error": SIZE_ERROR}
	if task and not task.update("Preparing the picture at the chosen detail…"):
		return {"cancelled": true}
	var image: Image = original
	if original.get_format() != Image.FORMAT_RGBA8:
		image = original.duplicate()
		image.convert(Image.FORMAT_RGBA8)
	var geometry := _geometry(image.get_size(), detail, settings.fit)
	var area := _map_area(settings.area, geometry)
	var converted := _fit(image, detail, geometry, settings.method, settings.edges, task)
	if not converted:
		return {"cancelled": true}
	var adjustment: bool = settings.brightness != 0.0 or settings.contrast != 1.0 or settings.intensity != 1.0 or settings.hue != 0.0
	if adjustment or settings.texture > 0.0 or settings.cleanup or settings.outline or settings.background != 0:
		converted = _adjust(converted, settings, area, adjustment, task)
		if not converted:
			return {"cancelled": true}
	var swatches: Array = []
	if settings.colors > 0 or not settings.custom.is_empty():
		var reduced := Palette.reduce(converted, settings.merged({"area": area}, true), task)
		if not reduced.has("image"):
			return reduced
		converted = reduced.image
		swatches = reduced.palette
	if task and not task.update("Preparing the finished picture…"):
		return {"cancelled": true}
	var final_geometry := _geometry(detail, finish, settings.fit)
	var final := _fit(converted, finish, final_geometry, 1, 0.0, task)
	if not final:
		return {"cancelled": true}
	var visible := _count_colors(final, task) if measure else 0
	if visible < 0 or (task and not task.update()):
		return {"cancelled": true}
	if final == original:
		final = original.duplicate()
	return {"picture": final, "original_size": image.get_size(), "detail_size": detail, "size": final.get_size(),
		"count": visible, "palette": swatches, "protected_area": _map_area(area, final_geometry)}


static func _memory(source: Vector2i, settings: Dictionary) -> int:
	var detail := Artwork.pixel_bytes(settings.detail)
	var finish := Artwork.pixel_bytes(settings.size)
	var input := Artwork.pixel_bytes(source)
	var changed: bool = (source != settings.detail or source != settings.size or settings.colors > 0 or not settings.custom.is_empty()
		or settings.texture > 0.0 or settings.cleanup or settings.outline or settings.background != 0 or settings.hue != 0.0
		or settings.brightness != 0.0 or settings.contrast != 1.0 or settings.intensity != 1.0)
	return input * 2 + 16 * 1024 * 1024 + (input + detail * 4 + finish * 2 if changed else 0)


static func _geometry(source: Vector2i, target: Vector2i, fit: int) -> Dictionary:
	var from := Rect2i(Vector2i.ZERO, source)
	var to := Rect2i(Vector2i.ZERO, target)
	var ratio := Vector2(target) / Vector2(source)
	if fit == 0:
		to.size = _scaled(source, minf(ratio.x, ratio.y)).min(target)
		to.position = (target - to.size) / 2
	elif fit == 1:
		from.size = Vector2i((Vector2(target) / maxf(ratio.x, ratio.y)).round()).clamp(Vector2i.ONE, source)
		from.position = (source - from.size) / 2
	return {"from": from, "to": to}


static func _map_area(marked: Rect2i, geometry: Dictionary) -> Rect2i:
	var source: Rect2i = geometry.from
	var clipped := marked.intersection(source)
	if not clipped.has_area():
		return Rect2i()
	var target: Rect2i = geometry.to
	var ratio := Vector2(target.size) / Vector2(source.size)
	var first := target.position + Vector2i((Vector2(clipped.position - source.position) * ratio).floor())
	var last := target.position + Vector2i((Vector2(clipped.end - source.position) * ratio).ceil())
	return Rect2i(first, last - first).intersection(target)


static func _fit(image: Image, size: Vector2i, geometry: Dictionary, method: int, edges: float, task: Task) -> Image:
	var source: Rect2i = geometry.from
	var destination: Rect2i = geometry.to
	if image.get_size() == size:
		return image
	if task and not task.update():
		return null
	var picture: Image = image.duplicate() if source.size == image.get_size() else image.get_region(source)
	if source.size != destination.size:
		if method == 1:
			picture.resize(destination.size.x, destination.size.y, Image.INTERPOLATE_NEAREST)
		else:
			var preserve_marks := edges > 0.0 and (source.size.x > destination.size.x or source.size.y > destination.size.y)
			var lines: Image = picture.duplicate() if preserve_marks else null
			var transparent := picture.detect_alpha() != Image.ALPHA_NONE
			if transparent:
				picture.premultiply_alpha()
			picture.resize(destination.size.x, destination.size.y, Image.INTERPOLATE_LANCZOS)
			if transparent or lines:
				picture = _refine_scale(picture, lines, transparent, edges, task)
				if not picture:
					return null
	if destination.size == size:
		return picture
	var canvas := Artwork.blank(size)
	canvas.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), destination.position)
	return canvas


static func _refine_scale(resized: Image, source: Image, transparent: bool, strength: float, task: Task) -> Image:
	if task and not task.update("Preserving fine marks and transparent edges…"):
		return null
	var size := resized.get_size()
	var incoming := source.get_data() if source else PackedByteArray()
	var origin := source.get_size() if source else size
	var data := resized.get_data()
	for y in size.y:
		if task and (y & 15) == 0 and not task.update():
			return null
		var first_y := mini(y * origin.y / size.y, origin.y - 1)
		var end_y := clampi(ceili(float(y + 1) * origin.y / size.y) - 1, first_y, origin.y - 1)
		var center_y := (first_y + end_y) / 2
		for x in size.x:
			var offset := (y * size.x + x) * 4
			var alpha := int(data[offset + 3])
			if not alpha:
				continue
			if transparent and alpha < 255:
				for channel in 3:
					data[offset + channel] = mini(255, (data[offset + channel] * 255 + alpha / 2) / alpha)
			if not source:
				continue
			var first_x := mini(x * origin.x / size.x, origin.x - 1)
			var end_x := clampi(ceili(float(x + 1) * origin.x / size.x) - 1, first_x, origin.x - 1)
			var center_x := (first_x + end_x) / 2
			var center := (center_y * origin.x + center_x) * 4
			var strongest := center
			var anchor_distance := _difference(data, offset, incoming, center)
			var contrast := anchor_distance
			for at: int in [(first_y * origin.x + first_x) * 4, (first_y * origin.x + end_x) * 4,
				(end_y * origin.x + first_x) * 4, (end_y * origin.x + end_x) * 4]:
				if absi(incoming[at + 3] - alpha) > 64:
					continue
				var change := _difference(data, offset, incoming, at)
				if change > contrast:
					contrast = change
					strongest = at
			if absi(incoming[strongest + 3] - alpha) < 65 and contrast > 42:
				var amount := strength * 0.58 * minf(1.0, float(contrast - 42) / 240)
				for channel in 3:
					data[offset + channel] = roundi(lerpf(data[offset + channel], incoming[strongest + channel], amount))
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)


static func _difference(left: PackedByteArray, a: int, right: PackedByteArray, b: int) -> int:
	return absi(left[a] - right[b]) + absi(left[a + 1] - right[b + 1]) + absi(left[a + 2] - right[b + 2])


static func _adjust(image: Image, s: Dictionary, area: Rect2i, tone: bool, task: Task) -> Image:
	if task and not task.update("Adjusting edges, shading, and clear areas…"):
		return null
	var size := image.get_size()
	var incoming := image.get_data()
	var painted := incoming.duplicate()
	var outline: int = s.outline_color.to_rgba32()
	var backdrop: int = s.background_color.to_rgba32()
	var clear_r := backdrop >> 24
	var clear_g := (backdrop >> 16) & 255
	var clear_b := (backdrop >> 8) & 255
	var threshold := roundi(float(s.tolerance) * 765.0)
	var around := bool(s.cleanup) or float(s.texture) > 0.0
	var radius: int = clampi(s.thickness, 1, 8)
	var edge_limit := lerpf(220.0, 44.0, s.edges)
	var locked := {}
	for rgb: int in s.locked:
		locked[rgb] = true
	for y in size.y:
		if task and (y & 15) == 0 and not task.update():
			return null
		var in_rows := y >= area.position.y and y < area.end.y
		var row := y * size.x * 4
		for x in size.x:
			if in_rows and x >= area.position.x and x < area.end.x:
				continue
			var offset := row + x * 4
			var alpha := int(incoming[offset + 3])
			var r := int(incoming[offset])
			var g := int(incoming[offset + 1])
			var b := int(incoming[offset + 2])
			if locked.has((r << 16) | (g << 8) | b) and alpha > 0:
				continue
			if s.outline and alpha == 0 and _has_ink(incoming, size, x, y, radius):
				r = outline >> 24
				g = (outline >> 16) & 255
				b = (outline >> 8) & 255
				alpha = outline & 255
			elif around and alpha > 0 and x > 0 and y > 0 and x + 1 < size.x and y + 1 < size.y:
				var sample := _neighbors(incoming, offset, size.x * 4, s.texture, edge_limit, s.cleanup)
				if sample.x >= 0.0:
					r = roundi(sample.x)
					g = roundi(sample.y)
					b = roundi(sample.z)
			if s.background == 1 and absi(r - clear_r) + absi(g - clear_g) + absi(b - clear_b) <= threshold:
				alpha = 0
			elif s.background == 2 and alpha < 255:
				r = (r * alpha + clear_r * (255 - alpha) + 127) / 255
				g = (g * alpha + clear_g * (255 - alpha) + 127) / 255
				b = (b * alpha + clear_b * (255 - alpha) + 127) / 255
				alpha = 255
			if tone and alpha > 0:
				var color := Color8(r, g, b)
				if s.hue != 0.0 or s.intensity != 1.0:
					color = Color.from_hsv(fposmod(color.h + s.hue, 1.0), clampf(color.s * s.intensity, 0.0, 1.0), color.v)
				r = roundi(clampf((color.r - 0.5) * s.contrast + 0.5 + s.brightness, 0.0, 1.0) * 255.0)
				g = roundi(clampf((color.g - 0.5) * s.contrast + 0.5 + s.brightness, 0.0, 1.0) * 255.0)
				b = roundi(clampf((color.b - 0.5) * s.contrast + 0.5 + s.brightness, 0.0, 1.0) * 255.0)
			painted[offset] = r
			painted[offset + 1] = g
			painted[offset + 2] = b
			painted[offset + 3] = alpha
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, painted)


static func _neighbors(data: PackedByteArray, center: int, stride: int, strength: float, edge: float, cleanup: bool) -> Vector3:
	var color := Vector3(data[center], data[center + 1], data[center + 2])
	var alpha := int(data[center + 3])
	var close := color
	var count := 1
	var similar_neighbors := 0
	var left := center - 4
	for at: int in [left, center + 4, center - stride, center + stride]:
		if data[at + 3] != alpha:
			continue
		if _difference(data, left, data, at) < 38:
			similar_neighbors += 1
		if _difference(data, center, data, at) <= edge:
			close += Vector3(data[at], data[at + 1], data[at + 2])
			count += 1
	if cleanup and similar_neighbors == 4 and _difference(data, center, data, left) > 65:
		return Vector3(data[left], data[left + 1], data[left + 2])
	return color.lerp(close / count, strength)


static func _has_ink(data: PackedByteArray, size: Vector2i, x: int, y: int, radius: int) -> bool:
	for step in range(1, radius + 1):
		if ((x >= step and data[(y * size.x + x - step) * 4 + 3] > 80)
			or (x + step < size.x and data[(y * size.x + x + step) * 4 + 3] > 80)
			or (y >= step and data[((y - step) * size.x + x) * 4 + 3] > 80)
			or (y + step < size.y and data[((y + step) * size.x + x) * 4 + 3] > 80)):
			return true
	return false


static func _count_colors(image: Image, task: Task) -> int:
	var data := image.get_data()
	var found := {}
	var size := image.get_size()
	for y in size.y:
		if task and (y & 15) == 0 and not task.update():
			return -1
		for offset in range(y * size.x * 4, (y + 1) * size.x * 4, 4):
			if data[offset + 3] == 0:
				continue
			found[(data[offset] << 16) | (data[offset + 1] << 8) | data[offset + 2]] = true
			if found.size() > COUNT_LIMIT:
				return COUNT_LIMIT + 1
	return found.size()
