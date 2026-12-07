extends RefCounted

const MAX_SIDE := 1024
const MAX_LAYERS := 32
const MAX_PROJECT_BYTES := 196 * 1024 * 1024
const FORMAT := "pixel-art-studio"
const VERSION := 1

var dimensions: Vector2i
# Layers are stored bottom to top. Images are shared by history until a new edit.
var layers: Array[Dictionary] = []
var selected := 0
var path := ""
var protected_path := ""
var title := "Untitled"
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _pending: Dictionary = {}
var _pixel_changed := false
var _revision := 0
var _saved_revision := -1
var _next_revision := 1


func _init(size := Vector2i(32, 32)) -> void:
	dimensions = size
	layers.append(make_layer("Layer 1", blank(size)))


static func valid_size(size: Vector2i) -> bool:
	return size.x > 0 and size.y > 0 and size.x <= MAX_SIDE and size.y <= MAX_SIDE


static func blank(size: Vector2i) -> Image:
	return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


static func make_layer(layer_name: String, pixels: Image, visible := true) -> Dictionary:
	return {"name": layer_name, "image": pixels, "visible": visible}


func contains(point: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, dimensions).has_point(point)


func is_dirty() -> bool:
	return _revision != _saved_revision or _pixel_changed


func mark_saved(saved_path: String) -> void:
	path = saved_path
	title = path.get_file().get_basename()
	_saved_revision = _revision


func mark_clean() -> void:
	_saved_revision = _revision


func copy_for_variation():
	var copy = new(dimensions)
	copy.layers.clear()
	for layer in layers:
		copy.layers.append(make_layer(layer.name, layer.image.duplicate(), layer.visible))
	copy.selected = selected
	copy.title = title + " copy"
	copy.protected_path = path if not path.is_empty() else protected_path
	return copy


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func _snapshot() -> Dictionary:
	var entries: Array[Dictionary] = []
	for layer in layers:
		entries.append(layer.duplicate())
	return {"layers": entries, "selected": selected, "revision": _revision}


func _restore(state: Dictionary) -> void:
	layers = state.layers
	selected = state.selected
	_revision = state.revision


func _record(before: Dictionary) -> void:
	_undo.append(before)
	var image_bytes := dimensions.x * dimensions.y * 4
	var history_limit := clampi(int(67108864.0 / image_bytes), 8, 48)
	if _undo.size() > history_limit:
		_undo.pop_front()
	_redo.clear()
	_revision = _next_revision
	_next_revision += 1


func undo() -> bool:
	if not can_undo() or not _pending.is_empty():
		return false
	_redo.append(_snapshot())
	_restore(_undo.pop_back())
	return true


func redo() -> bool:
	if not can_redo() or not _pending.is_empty():
		return false
	_undo.append(_snapshot())
	_restore(_redo.pop_back())
	return true


func add_layer() -> bool:
	if layers.size() >= MAX_LAYERS:
		return false
	var before := _snapshot()
	var number := layers.size() + 1
	var layer_name := "Layer %d" % number
	while layers.any(func(layer: Dictionary) -> bool: return layer.name == layer_name):
		number += 1
		layer_name = "Layer %d" % number
	selected += 1
	layers.insert(selected, make_layer(layer_name, blank(dimensions)))
	_record(before)
	return true


func rename_layer(layer_name: String) -> void:
	layer_name = layer_name.strip_edges().left(80)
	if layer_name.is_empty() or layer_name == layers[selected].name:
		return
	var before := _snapshot()
	layers[selected].name = layer_name
	_record(before)


func toggle_visibility(index: int) -> void:
	var before := _snapshot()
	layers[index].visible = not layers[index].visible
	_record(before)


func remove_layer() -> bool:
	if layers.size() <= 1:
		return false
	var before := _snapshot()
	layers.remove_at(selected)
	selected = mini(selected, layers.size() - 1)
	_record(before)
	return true


func move_layer(offset: int) -> bool:
	var destination := selected + offset
	if destination < 0 or destination >= layers.size():
		return false
	var before := _snapshot()
	var layer: Dictionary = layers.pop_at(selected)
	layers.insert(destination, layer)
	selected = destination
	_record(before)
	return true


func begin_pixels() -> bool:
	if not layers[selected].visible or not _pending.is_empty():
		return false
	_pending = _snapshot()
	layers[selected].image = layers[selected].image.duplicate()
	_pixel_changed = false
	return true


func finish_pixels() -> bool:
	if _pending.is_empty():
		return false
	var changed := _pixel_changed
	var before := _pending
	_pending = {}
	_pixel_changed = false
	if changed:
		_record(before)
	else:
		_restore(before)
	return changed


func paint_line(from: Vector2i, to: Vector2i, color: Color, brush_size := 1) -> void:
	if _pending.is_empty():
		return
	var point := from
	var direction := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var delta := (to - from).abs()
	var error := delta.x - delta.y
	while true:
		var corner := point - Vector2i.ONE * floori((brush_size - 1) * 0.5)
		var region := Rect2i(corner, Vector2i.ONE * brush_size).intersection(Rect2i(Vector2i.ZERO, dimensions))
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				_put_pixel(Vector2i(x, y), color)
		if point == to:
			break
		var doubled := 2 * error
		if doubled > -delta.y:
			error -= delta.y
			point.x += direction.x
		if doubled < delta.x:
			error += delta.x
			point.y += direction.y


func paint_rectangle(from: Vector2i, to: Vector2i, color: Color, filled: bool) -> void:
	var top_left := from.min(to)
	var bottom_right := from.max(to)
	if filled:
		for y in range(top_left.y, bottom_right.y + 1):
			paint_line(Vector2i(top_left.x, y), Vector2i(bottom_right.x, y), color)
		return
	paint_line(top_left, Vector2i(bottom_right.x, top_left.y), color)
	paint_line(top_left, Vector2i(top_left.x, bottom_right.y), color)
	paint_line(bottom_right, Vector2i(bottom_right.x, top_left.y), color)
	paint_line(bottom_right, Vector2i(top_left.x, bottom_right.y), color)


func fill(point: Vector2i, color: Color) -> void:
	if _pending.is_empty() or not contains(point):
		return
	var image: Image = layers[selected].image
	color = Color.hex(color.to_rgba32())
	var target := image.get_pixelv(point)
	if target.to_rgba32() == color.to_rgba32():
		return
	# Span fill avoids both recursive calls and one queue entry per pixel.
	var pending := [point]
	while not pending.is_empty():
		var seed: Vector2i = pending.pop_back()
		if image.get_pixelv(seed) != target:
			continue
		var left := seed.x
		var right := seed.x
		while left > 0 and image.get_pixel(left - 1, seed.y) == target:
			left -= 1
		while right < dimensions.x - 1 and image.get_pixel(right + 1, seed.y) == target:
			right += 1
		image.fill_rect(Rect2i(left, seed.y, right - left + 1, 1), color)
		for next_y in [seed.y - 1, seed.y + 1]:
			if next_y < 0 or next_y >= dimensions.y:
				continue
			var in_run := false
			for x in range(left, right + 1):
				var matches := image.get_pixel(x, next_y) == target
				if matches and not in_run:
					pending.append(Vector2i(x, next_y))
				in_run = matches
	_pixel_changed = true


func _put_pixel(point: Vector2i, color: Color) -> void:
	var image: Image = layers[selected].image
	if image.get_pixelv(point).to_rgba32() != color.to_rgba32():
		image.set_pixelv(point, color)
		_pixel_changed = true


func composite() -> Image:
	var result := blank(dimensions)
	var bounds := Rect2i(Vector2i.ZERO, dimensions)
	for layer in layers:
		if layer.visible:
			result.blend_rect(layer.image, bounds, Vector2i.ZERO)
	return result


func serialize() -> PackedByteArray:
	var entries: Array[Dictionary] = []
	for layer in layers:
		entries.append({
			"name": layer.name,
			"visible": layer.visible,
			"png": Marshalls.raw_to_base64(layer.image.save_png_to_buffer()),
		})
	return JSON.stringify({
		"format": FORMAT, "version": VERSION,
		"width": dimensions.x, "height": dimensions.y,
		"selected": selected, "layers": entries,
	}).to_utf8_buffer()


static func load_project(file_path: String) -> Dictionary:
	var contents := read_local(file_path, MAX_PROJECT_BYTES)
	if contents.has("error"):
		return contents
	var parser := JSON.new()
	if parser.parse(contents.bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "This file is not a readable Pixel Art Studio project."}
	var data: Dictionary = parser.data
	if data.get("format") != FORMAT or data.get("version") != VERSION:
		return {"error": "This project format or version is not supported."}
	var width: Variant = data.get("width")
	var height: Variant = data.get("height")
	if not _whole_number(width) or not _whole_number(height):
		return {"error": "The project has invalid canvas dimensions."}
	var size := Vector2i(int(width), int(height))
	if not valid_size(size) or not data.get("layers") is Array:
		return {"error": "The project has invalid dimensions or layers."}
	var entries: Array = data.layers
	if entries.is_empty() or entries.size() > MAX_LAYERS:
		return {"error": "This project must have between 1 and %d layers." % MAX_LAYERS}
	var doc = new(size)
	doc.layers.clear()
	for entry in entries:
		if not entry is Dictionary or not entry.get("name") is String or not entry.get("visible") is bool or not entry.get("png") is String:
			return {"error": "A project layer is missing its name, visibility, or image."}
		var layer_name: String = entry.name
		if layer_name.strip_edges().is_empty() or layer_name.length() > 80 or entry.png.length() > 8 * 1024 * 1024:
			return {"error": "A project layer has an invalid name or image size."}
		var pixels := decode_png(Marshalls.base64_to_raw(entry.png), size)
		if pixels == null:
			return {"error": "A project layer has an unreadable image or the wrong dimensions."}
		doc.layers.append(make_layer(layer_name, pixels, entry.visible))
	var saved_selection: Variant = data.get("selected")
	if _whole_number(saved_selection):
		doc.selected = clampi(int(saved_selection), 0, entries.size() - 1)
	doc.mark_saved(file_path)
	return {"document": doc}


static func read_local(file_path: String, limit: int) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {"error": "Could not open %s." % file_path.get_file()}
	var length := file.get_length()
	if length <= 0 or length > limit:
		return {"error": "The file is empty or exceeds the size supported by this prototype."}
	var contents := file.get_buffer(length)
	if contents.size() != length:
		return {"error": "The file could not be read completely."}
	return {"bytes": contents}


static func decode_png(bytes: PackedByteArray, expected := Vector2i.ZERO) -> Image:
	const PNG_MAGIC := "89504e470d0a1a0a0000000d49484452"
	if bytes.size() < 33 or bytes.slice(0, 16).hex_encode() != PNG_MAGIC:
		return null
	var width := (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19]
	var height := (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23]
	if width < 1 or height < 1 or width > MAX_SIDE or height > MAX_SIDE:
		return null
	var size := Vector2i(width, height)
	if expected != Vector2i.ZERO and expected != size:
		return null
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK or image.get_size() != size:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


static func write_local(file_path: String, contents: PackedByteArray) -> Error:
	# Keep the previous file intact if the new file cannot be written completely.
	var temporary := file_path + ".%s.tmp" % Crypto.new().generate_random_bytes(12).hex_encode()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(contents)
	file.flush()
	var status := file.get_error()
	file.close()
	if status == OK:
		status = DirAccess.rename_absolute(temporary, file_path)
	if status != OK:
		DirAccess.remove_absolute(temporary)
	return status


static func _whole_number(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) < 2147483647.0 and float(value) == floorf(float(value))
