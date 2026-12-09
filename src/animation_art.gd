extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const MAX_BLOB := Artwork.MAX_PNG_BYTES

# Stored layers own compressed rectangles. Only an open frame or a render job
# expands them into editable Images. Captures shared by frames are immutable.
var layers: Array[Dictionary] = []
var guide := {}
var pieces := {}
var asset := {}
var bytes := 0


static func blank():
	var result = new()
	result.layers.append({"name": "Layer 1", "offset": Vector2i.ZERO, "size": Vector2i.ZERO, "png": PackedByteArray(), "visible": true, "opacity": 1.0, "locked": false, "group": ""})
	return result


static func capture(drawing: Artwork, indices: Array[int] = []) -> Dictionary:
	var result = new()
	var chosen := indices.duplicate()
	if chosen.is_empty():
		for index in drawing.layers.size():
			chosen.append(index)
	for index in chosen:
		if index < 0 or index >= drawing.layers.size():
			return {"error": "A layer you chose is no longer in the drawing."}
		var layer := drawing.layers[index]
		var area := Artwork.layer_ink_bounds(layer)
		var pixels := PackedByteArray()
		if area.has_area():
			if not Artwork.memory_available(Artwork.pixel_bytes(area.size) * 2):
				return {"error": "This frame needs more memory to store its layers."}
			pixels = Artwork.layer_region(layer, area).save_png_to_buffer()
			if pixels.is_empty() or pixels.size() > MAX_BLOB:
				return {"error": "One frame layer is too large to store. Try a smaller region."}
		var id: String = layer.group if not str(layer.group).is_empty() else layer.get("prep_id", "")
		if id.is_empty():
			id = Details.new_id()
		if not result.pieces.has(id):
			var info: Dictionary = drawing.placements.get(id, {})
			result.pieces[id] = info.duplicate(true) if not info.is_empty() else {
				"name": layer.name, "source": id, "revision": 1, "points": [],
				"pivot": Details.packed((area.get_center() if area.has_area() else drawing.dimensions / 2).clamp(Vector2i.ZERO, drawing.dimensions - Vector2i.ONE)),
				"attached_to": "",
			}
		result.layers.append({"name": layer.name, "offset": area.position if area.has_area() else Vector2i.ZERO, "size": area.size, "png": pixels, "visible": layer.visible, "opacity": layer.opacity, "locked": layer.locked, "group": id})
		result.bytes += pixels.size()
	if result.layers.is_empty():
		return {"error": "Choose at least one layer to animate."}
	for id in result.pieces:
		var info: Dictionary = result.pieces[id]
		if not result.pieces.has(info.get("attached_to", "")):
			info.attached_to = ""
	result.asset = drawing.asset.duplicate(true)
	if not drawing.reference.is_empty():
		var reference: Image = drawing.reference.image
		if not Artwork.memory_available(Artwork.pixel_bytes(reference.get_size()) * 2):
			return {"error": "There is not enough memory to store the drawing reference."}
		var png := reference.save_png_to_buffer()
		if png.is_empty() or png.size() > MAX_BLOB:
			return {"error": "The drawing reference is too large to store in a frame."}
		result.guide = {
			"png": png, "size": reference.get_size(), "position": drawing.reference.position,
			"opacity": drawing.reference.opacity, "beside": drawing.reference.beside,
			"visible": drawing.reference.visible, "title": drawing.reference.title,
		}
		result.bytes += png.size()
	return {"art": result}


func restore(extent: Vector2i, include_guide := true) -> Artwork:
	var drawing := Artwork.new(extent)
	drawing.layers.clear()
	drawing.asset = asset.duplicate(true)
	drawing.placements = pieces.duplicate(true)
	for layer in layers:
		var image: Image
		if not layer.png.is_empty():
			image = Artwork.decode_png(layer.png, layer.size)
			if not image:
				return null
		drawing.layers.append(Artwork.make_layer(layer.name, image, layer.visible, layer.opacity, layer.locked, layer.offset, layer.group))
	if include_guide and not guide.is_empty():
		var reference := Artwork.decode_png(guide.png, guide.size)
		if not reference:
			return null
		drawing.reference = guide.duplicate()
		drawing.reference.erase("png")
		drawing.reference.erase("size")
		drawing.reference.image = reference
	drawing.mark_clean()
	return drawing


func scaled(factor: float, anchor: Vector2i, extent: Vector2i):
	var drawing := restore(extent)
	if not drawing:
		return null
	var at := Vector2(anchor)
	var scale_point := func(point: Vector2i) -> Vector2i: return Vector2i((at + (Vector2(point) - at) * factor).round())
	var full := Rect2i(Vector2i.ZERO, extent)
	for layer in drawing.layers:
		if not layer.image:
			continue
		var image: Image = layer.image
		var size := Vector2i((Vector2(image.get_size()) * factor).round()).max(Vector2i.ONE)
		var offset: Vector2i = scale_point.call(layer.offset)
		if not full.encloses(Rect2i(offset, size)):
			return null
		image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
		layer.offset = offset
	for info in drawing.placements.values():
		info.pivot = Details.packed(scale_point.call(Details.pair(info.pivot)))
		for point in info.points:
			point.pixel = Details.packed(scale_point.call(Details.pair(point.pixel)))
	return capture(drawing).get("art")


func pack(blobs: Array[PackedByteArray]) -> Dictionary:
	var records: Array[Dictionary] = []
	for layer in layers:
		var record := layer.duplicate()
		record.size = Details.packed(layer.size)
		record.offset = Details.packed(layer.offset)
		record.erase("png")
		record.blob = -1
		if not layer.png.is_empty():
			record.blob = blobs.size()
			blobs.append(layer.png)
		records.append(record)
	var reference := {}
	if not guide.is_empty():
		reference = guide.duplicate()
		reference.erase("png")
		reference.size = Details.packed(guide.size)
		reference.position = Details.packed(guide.position)
		reference.blob = blobs.size()
		blobs.append(guide.png)
	return {"layers": records, "pieces": pieces, "asset": asset, "guide": reference}


static func unpack(data: Variant, blobs: Array[PackedByteArray], extent: Vector2i):
	if not data is Dictionary or not data.get("layers") is Array or data.layers.is_empty() or data.layers.size() > Artwork.MAX_LAYERS:
		return null
	var result = new()
	var raw_pieces: Variant = data.get("pieces")
	if not raw_pieces is Dictionary:
		return null
	result.pieces = Details.clean_groups(raw_pieces, extent)
	if result.pieces.size() != raw_pieces.size():
		return null
	var raw_asset: Variant = data.get("asset")
	if raw_asset is Dictionary and not raw_asset.is_empty():
		result.asset = Details.clean(raw_asset, extent)
	var decoded := 0
	for layer in data.layers:
		if not layer is Dictionary or not Details.valid_pair(layer.get("size")) or not Details.valid_pair(layer.get("offset")) or not Details.whole(layer.get("blob")):
			return null
		var name := Details.label(layer.get("name"))
		var id := Details.label(layer.get("group"), 32)
		var size_value := Details.pair(layer.size)
		var offset := Details.pair(layer.offset)
		var index := int(layer.blob)
		if name.is_empty() or (not id.is_empty() and not result.pieces.has(id)) or index < -1 or index >= blobs.size():
			return null
		var png := PackedByteArray()
		if index >= 0:
			if not Artwork.valid_size(size_value) or offset.x < 0 or offset.y < 0 or offset.x > extent.x - size_value.x or offset.y > extent.y - size_value.y:
				return null
			png = blobs[index]
			if Artwork.png_dimensions(png) != size_value:
				return null
			decoded += Artwork.pixel_bytes(size_value)
		elif size_value != Vector2i.ZERO:
			return null
		result.layers.append({
			"name": name, "size": size_value, "offset": offset, "png": png, "group": id,
			"visible": layer.get("visible") == true, "opacity": Details.number(layer.get("opacity"), 1, 0, 1), "locked": layer.get("locked") == true,
		})
		result.bytes += png.size()
	if decoded > Artwork.LAYER_BYTES_LIMIT:
		return null
	var reference: Variant = data.get("guide")
	if reference is Dictionary and not reference.is_empty():
		if not Details.whole(reference.get("blob")) or not Details.valid_pair(reference.get("size")) or not Details.valid_pair(reference.get("position")):
			return null
		var index := int(reference.blob)
		var size_value := Details.pair(reference.size)
		if index < 0 or index >= blobs.size() or not Artwork.valid_size(size_value) or Artwork.png_dimensions(blobs[index]) != size_value:
			return null
		result.guide = {
			"png": blobs[index], "size": size_value, "position": Details.pair(reference.position).clamp(Vector2i(-4096, -4096), Vector2i(4096, 4096)),
			"title": Details.label(reference.get("title"), 120), "opacity": Details.number(reference.get("opacity"), 0.65, 0, 1),
			"beside": reference.get("beside") == true, "visible": reference.get("visible") == true,
		}
		result.bytes += blobs[index].size()
	return result


func rotated_mirror(extent: Vector2i):
	var result = new()
	result.asset = asset.duplicate(true)
	result.guide = guide.duplicate()
	result.pieces = pieces.duplicate(true)
	for layer in layers:
		var next := layer.duplicate()
		if not layer.png.is_empty():
			var image := Artwork.decode_png(layer.png, layer.size)
			if not image:
				return null
			image.flip_x()
			next.png = image.save_png_to_buffer()
			next.offset = Vector2i(extent.x - layer.offset.x - layer.size.x, layer.offset.y)
			if next.png.is_empty():
				return null
		result.bytes += next.png.size()
		result.layers.append(next)
	for notes in [result.asset] + result.pieces.values():
		if notes.has("pivot"):
			var pivot := Details.pair(notes.pivot)
			notes.pivot = Details.packed(Vector2i(extent.x - pivot.x - 1, pivot.y))
		for point in notes.get("points", []):
			var pixel := Details.pair(point.pixel)
			point.pixel = Details.packed(Vector2i(extent.x - pixel.x - 1, pixel.y))
			point.direction = wrapf(180.0 - float(point.direction), -180, 180)
	if not result.guide.is_empty():
		result.bytes += result.guide.png.size()
	return result
