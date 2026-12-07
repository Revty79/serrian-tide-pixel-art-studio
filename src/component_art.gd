extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Selection = preload("res://src/art_selection.gd")
const Operations = preload("res://src/art_operations.gd")


static func all_layers(document: Artwork) -> Array[int]:
	var indices: Array[int] = []
	for index in document.layers.size():
		indices.append(index)
	return indices


static func extract(document: Artwork, indices: Array[int], selection: Selection, trim: bool) -> Dictionary:
	var full := Rect2i(Vector2i.ZERO, document.dimensions)
	var area := selection.bounds.intersection(full) if selection else full
	var copies: Array[Dictionary] = []
	var ink := Rect2i()
	var memory := 0
	for index in indices:
		if index < 0 or index >= document.layers.size():
			continue
		var layer := document.layers[index]
		var overlap := Artwork.layer_ink_bounds(layer).intersection(area)
		if not overlap.has_area():
			copies.append(Artwork.make_layer(layer.name, null, layer.visible, layer.opacity))
			continue
		memory += Artwork.pixel_bytes(overlap.size)
		if memory > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(memory * 2):
			return {"error": "This piece needs more memory. Select a smaller area or fewer layers."}
		var image := Artwork.layer_region(layer, overlap)
		if selection and selection.bits:
			var local: Selection = selection.shifted(-overlap.position, Rect2i(Vector2i.ZERO, overlap.size))
			image = local.extract(image)
			if not image:
				copies.append(Artwork.make_layer(layer.name, null, layer.visible, layer.opacity))
				continue
			overlap.position += local.bounds.position
			overlap.size = image.get_size()
		var used := image.get_used_rect()
		if not used.has_area():
			copies.append(Artwork.make_layer(layer.name, null, layer.visible, layer.opacity))
			continue
		var pixels := image if used.size == image.get_size() else image.get_region(used)
		var position := overlap.position + used.position
		var span := Rect2i(position, used.size)
		ink = ink.merge(span) if ink.has_area() else span
		copies.append(Artwork.make_layer(layer.name, pixels, layer.visible, layer.opacity))
		copies[-1].offset = position
	if not ink.has_area():
		return {"error": "The layers and area you chose contain no painted pixels."}
	var frame := ink if trim else area
	var work := Artwork.new(frame.size)
	work.layers.clear()
	for layer in copies:
		if layer.image:
			layer.offset -= frame.position
		work.layers.append(layer)
	work.title = document.title
	var points: Array = document.asset.get("points", []).duplicate(true)
	for point in points:
		point.pixel = Details.packed(Details.pair(point.pixel) - frame.position)
	return {"document": work, "points": Details.clean_points(points, Rect2i(Vector2i.ZERO, frame.size)), "frame": frame}


static func frame_for_layers(document: Artwork, indices: Array[int]) -> Rect2i:
	var frame := Rect2i()
	for index in indices:
		var area := Artwork.layer_ink_bounds(document.layers[index])
		if area.has_area():
			frame = frame.merge(area) if frame.has_area() else area
	return frame


static func thumbnail(document: Artwork, maximum := 112) -> Image:
	var scale := minf(1.0, float(maximum) / maxi(document.dimensions.x, document.dimensions.y))
	if scale == 1.0:
		return document.composite()
	var extent := Vector2i((Vector2(document.dimensions) * scale).round()).max(Vector2i.ONE)
	var sample := Artwork.blank(extent)
	for y in extent.y:
		for x in extent.x:
			var point := Vector2i((Vector2(x + 0.5, y + 0.5) * Vector2(document.dimensions) / Vector2(extent)).floor())
			sample.set_pixel(x, y, document.sample_color(point))
	return sample


static func settings(frame: Vector2i, stored := {}) -> Dictionary:
	var defaults := {"crop": Rect2i(Vector2i.ZERO, frame), "size": frame, "angle": 0.0, "shear": 0, "flip_x": false, "flip_y": false}
	if stored.is_empty():
		return defaults
	var previous_frame := Details.pair(stored.frame, frame)
	var trim: Array = stored.crop
	var ratio := Vector2(frame) / Vector2(previous_frame)
	var first := Vector2i((Vector2(trim[0], trim[1]) * ratio).round())
	var extent := Vector2i((Vector2(trim[2], trim[3]) * ratio).round()).max(Vector2i.ONE)
	defaults.crop = Rect2i(first, extent).intersection(Rect2i(Vector2i.ZERO, frame))
	defaults.size = Details.pair(stored.size, frame)
	for name in ["angle", "shear", "flip_x", "flip_y"]:
		defaults[name] = stored[name]
	return defaults


static func geometry(frame: Vector2i, transform: Dictionary) -> Dictionary:
	var crop: Rect2i = transform.crop.intersection(Rect2i(Vector2i.ZERO, frame))
	var size: Vector2i = transform.size
	var lean: int = transform.shear
	var skewed := Vector2i(size.x + absi(lean), size.y)
	var angle := deg_to_rad(float(transform.angle))
	if not crop.has_area() or not Artwork.valid_size(size) or not Artwork.valid_size(skewed):
		return {}
	var bounds := Vector2i(ceili(absf(cos(angle)) * skewed.x + absf(sin(angle)) * skewed.y - 0.00001), ceili(absf(sin(angle)) * skewed.x + absf(cos(angle)) * skewed.y - 0.00001))
	if not Artwork.valid_size(bounds):
		return {}
	return {"crop": crop, "size": size, "skewed": skewed, "output": bounds, "angle": angle, "shear": lean, "flip_x": transform.flip_x, "flip_y": transform.flip_y}


static func project_location(pixel: Vector2, geo: Dictionary) -> Vector2:
	var crop: Rect2i = geo.crop
	var dimensions := Vector2(geo.size)
	var at := (pixel - Vector2(crop.position) + Vector2(0.5, 0.5)) * dimensions / Vector2(crop.size) - Vector2(0.5, 0.5)
	if geo.flip_x:
		at.x = dimensions.x - 1.0 - at.x
	if geo.flip_y:
		at.y = dimensions.y - 1.0 - at.y
	at.x += _shift(roundi(at.y), geo.size.y, geo.shear)
	return (at + Vector2(0.5, 0.5) - Vector2(geo.skewed) * 0.5).rotated(geo.angle) + Vector2(geo.output) * 0.5 - Vector2(0.5, 0.5)


static func _shift(row: int, height: int, shear: int) -> int:
	return roundi(float(shear) * (1.0 - float(row) / maxi(height - 1, 1))) - mini(shear, 0)


static func _source_at(point: Vector2i, geo: Dictionary) -> Vector2i:
	var crop: Rect2i = geo.crop
	var dimensions: Vector2i = geo.size
	var centered := Vector2(point) + Vector2(0.5, 0.5) - Vector2(geo.output) * 0.5
	var at := Vector2i((centered.rotated(-geo.angle) + Vector2(geo.skewed) * 0.5).floor())
	at.x -= _shift(at.y, dimensions.y, geo.shear)
	if not Rect2i(Vector2i.ZERO, dimensions).has_point(at):
		return Vector2i(-1, -1)
	if geo.flip_x:
		at.x = dimensions.x - 1 - at.x
	if geo.flip_y:
		at.y = dimensions.y - 1 - at.y
	return crop.position + Vector2i((Vector2(at) + Vector2(0.5, 0.5)) * Vector2(crop.size) / Vector2(dimensions))


static func _transform_layer(layer: Dictionary, geo: Dictionary, canvas: Rect2i) -> Dictionary:
	var area := Artwork.layer_ink_bounds(layer).intersection(geo.crop)
	if not area.has_area():
		return {}
	if geo.size == geo.crop.size and is_zero_approx(geo.angle) and geo.shear == 0 and not geo.flip_x and not geo.flip_y:
		var overlap := canvas.intersection(Rect2i(area.position - geo.crop.position, area.size))
		if not overlap.has_area():
			return {}
		return {"image": Artwork.layer_region(layer, Rect2i(overlap.position + geo.crop.position, overlap.size)), "offset": overlap.position}
	var first := Vector2(area.position)
	var last := Vector2(area.end)
	var corners := [first, Vector2(first.x, last.y), last, Vector2(last.x, first.y)]
	var projected := Rect2(project_location(first, geo), Vector2.ZERO)
	for point: Vector2 in corners:
		projected = projected.expand(project_location(point, geo))
	var padding := (Vector2(geo.size) / Vector2(geo.crop.size)).ceil().max(Vector2.ONE)
	var room := maxi(int(padding.x), int(padding.y)) + 2
	var target := Rect2i(Vector2i(projected.position.floor()), Vector2i(projected.end.ceil() - projected.position.floor())).grow(room).intersection(canvas)
	if not target.has_area():
		return {}
	var image := Artwork.blank(target.size)
	for y in range(target.position.y, target.end.y):
		for x in range(target.position.x, target.end.x):
			var point := _source_at(Vector2i(x, y), geo)
			if area.has_point(point):
				image.set_pixel(x - target.position.x, y - target.position.y, Artwork.layer_sample(layer, point))
	var used := image.get_used_rect()
	return {"image": image.get_region(used), "offset": target.position + used.position} if used.has_area() else {}


static func transformed(source: Artwork, transform: Dictionary, place: Vector2i, destination: Vector2i, opacity: float) -> Dictionary:
	var geo := geometry(source.dimensions, transform)
	if geo.is_empty():
		return {"error": "Keep the rotated and reshaped piece within 4,096 pixels on each side."}
	var canvas := Rect2i(-place, destination).intersection(Rect2i(Vector2i.ZERO, geo.output))
	if not canvas.has_area():
		return {"error": "Move the piece into the drawing first."}
	var upper_bound := Artwork.pixel_bytes(canvas.size)
	if not Artwork.memory_available(upper_bound * 3):
		return {"error": "The piece needs more memory to fit here. Try reducing its size."}
	var entries: Array[Dictionary] = []
	var bytes := 0
	for layer in source.layers:
		var next := _transform_layer(layer, geo, canvas)
		if next.is_empty():
			entries.append(Artwork.make_layer(layer.name, null, layer.visible, layer.opacity * opacity))
			continue
		bytes += Artwork.pixel_bytes(next.image.get_size())
		if bytes > Artwork.HISTORY_BYTES_LIMIT or not Artwork.memory_available(bytes * 2):
			return {"error": "This piece is too large to place and keep Undo. Use a smaller size or fewer layers."}
		entries.append(Artwork.make_layer(layer.name, next.image, layer.visible, layer.opacity * opacity, false, place + Vector2i(next.offset)))
	if bytes == 0:
		return {"error": "No painted pixels fit in this part of the drawing."}
	var points: Array[Dictionary] = []
	for mark in source.asset.get("points", []):
		var pixel := Details.pair(mark.pixel)
		if not geo.crop.has_point(pixel):
			continue
		var at := place + Vector2i(project_location(Vector2(pixel), geo).round())
		if not Rect2i(Vector2i.ZERO, destination).has_point(at):
			continue
		var point: Dictionary = mark.duplicate()
		point.pixel = Details.packed(at)
		var end := Vector2(pixel) + Vector2.from_angle(deg_to_rad(float(point.direction))) * 8.0
		point.direction = rad_to_deg((project_location(end, geo) - project_location(Vector2(pixel), geo)).angle())
		points.append(point)
	var crop: Rect2i = geo.crop
	var pivot := Details.pair(source.asset.get("pivot"), source.dimensions / 2)
	return {"layers": entries, "detail": {
		"name": source.asset.get("name", source.title), "source": source.asset.get("id", Details.new_id()), "revision": source.asset.get("revision", 1),
		"position": Details.packed(place), "frame": Details.packed(source.dimensions), "size": Details.packed(geo.size),
		"crop": [crop.position.x, crop.position.y, crop.size.x, crop.size.y],
		"angle": transform.angle, "shear": geo.shear, "flip_x": geo.flip_x, "flip_y": geo.flip_y, "opacity": opacity,
		"points": points, "pivot": Details.packed((place + Vector2i(project_location(Vector2(pivot), geo).round())).clamp(Vector2i.ZERO, destination - Vector2i.ONE)),
		"attached_to": transform.get("attached_to", "")
	}}
