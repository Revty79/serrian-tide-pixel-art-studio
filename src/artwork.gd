extends RefCounted

const Selection = preload("res://src/art_selection.gd")
const MAX_SIDE := 4096
const MAX_LAYERS := 32
const SMALL_SIDE := 1024
const LAYER_BYTES_LIMIT := 256 * 1024 * 1024
const HISTORY_BYTES_LIMIT := 96 * 1024 * 1024
const MAX_PROJECT_BYTES := 196 * 1024 * 1024
const MAX_PROJECT_HEADER := 64 * 1024
const MAX_PNG_BYTES := 72 * 1024 * 1024
const FORMAT := "pixel-art-studio"
const VERSION := 1
const STREAM_HEADER := "PIXART2\n"
const REFERENCE_HEADER := "PIXART3\n"
const PATCH_SIDE := 64
const CLEAR := Color(0, 0, 0, 0)

var dimensions: Vector2i
# Large transparent layers use no pixel buffer until the first edit.
var layers: Array[Dictionary] = []
var selected := 0
var path := ""
var protected_path := ""
var protected_images: Array[String] = []
var title := "Untitled"
var edit_problem := ""
var reference := {}
var plan: Array[Dictionary] = []
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _pending: Dictionary = {}
var _pixel_changed := false
var _dirty_area := Rect2i()
var _paint_selection: Selection
var _revision := 0
var _saved_revision := -1
var _next_revision := 1


func _init(size := Vector2i(32, 32)) -> void:
	dimensions = size
	layers.append(make_layer("Layer 1", null if large() else blank(size)))


static func valid_size(size: Vector2i) -> bool:
	return size.x > 0 and size.y > 0 and size.x <= MAX_SIDE and size.y <= MAX_SIDE


static func blank(size: Vector2i) -> Image:
	return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


static func make_layer(layer_name: String, pixels: Image, visible := true, opacity := 1.0, locked := false) -> Dictionary:
	return {"name": layer_name, "image": pixels, "visible": visible, "opacity": opacity, "locked": locked}


static func pixel_bytes(size: Vector2i) -> int:
	return size.x * size.y * 4


static func memory_available(bytes: int) -> bool:
	var available := int(OS.get_memory_info().get("available", -1))
	return available <= 0 or available >= bytes + 32 * 1024 * 1024


func large() -> bool:
	return dimensions.x > SMALL_SIDE or dimensions.y > SMALL_SIDE


func allocated_bytes() -> int:
	var total := 0
	for layer in layers:
		if layer.image:
			total += pixel_bytes(layer.image.get_size())
	return total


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


func revision_number() -> int:
	return _revision


func copy_for_variation():
	if not memory_available(allocated_bytes()):
		return null
	var copy = new(dimensions)
	copy.layers.clear()
	for layer in layers:
		copy.layers.append(make_layer(layer.name, layer.image.duplicate() if layer.image else null, layer.visible, layer.opacity, layer.locked))
	copy.reference = reference.duplicate()
	copy.plan.assign(plan.duplicate(true))
	copy.selected = selected
	copy.title = title + " copy"
	copy.protected_path = path if not path.is_empty() else protected_path
	copy.protected_images = protected_images.duplicate()
	return copy


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func _snapshot() -> Dictionary:
	var entries: Array[Dictionary] = []
	for layer in layers:
		entries.append(layer.duplicate())
	return {"layers": entries, "size": dimensions, "selected": selected, "revision": _revision, "reference": reference, "plan": plan}


func _exchange(state: Dictionary) -> Dictionary:
	var reverse := {"revision": _revision, "selected": selected}
	if state.has("layers"):
		reverse = _snapshot()
		layers = state.layers
		dimensions = state.size
		reference = state.reference
		plan = state.plan
	else:
		var image: Image = layers[state.layer].image
		var patches := {}
		for origin: Vector2i in state.patches:
			var before: Image = state.patches[origin]
			var region := Rect2i(origin, before.get_size())
			patches[origin] = image.get_region(region)
			image.blit_rect(before, Rect2i(Vector2i.ZERO, region.size), origin)
		reverse.layer = state.layer
		reverse.patches = patches
	selected = state.selected
	_revision = state.revision
	return reverse


func history_bytes() -> int:
	var total := 0
	var seen := {}
	for layer in layers:
		if layer.image:
			seen[layer.image.get_instance_id()] = true
	if not reference.is_empty():
		seen[reference.image.get_instance_id()] = true
	for stack in [_undo, _redo]:
		for state in stack:
			if state.has("layers"):
				for layer in state.layers:
					var image: Image = layer.image
					if image and not seen.has(image.get_instance_id()):
						seen[image.get_instance_id()] = true
						total += pixel_bytes(image.get_size())
				var guide: Image = state.reference.get("image")
				if guide and not seen.has(guide.get_instance_id()):
					seen[guide.get_instance_id()] = true
					total += pixel_bytes(guide.get_size())
			else:
				for patch: Image in state.patches.values():
					total += pixel_bytes(patch.get_size())
	return total


func _trim_history() -> void:
	while _undo.size() + _redo.size() > 48 or history_bytes() > HISTORY_BYTES_LIMIT:
		if not _undo.is_empty():
			_undo.pop_front()
		else:
			_redo.pop_front()


func _record(before: Dictionary) -> void:
	_undo.append(before)
	_redo.clear()
	_revision = _next_revision
	_next_revision += 1
	_trim_history()


func undo() -> bool:
	if not can_undo() or not _pending.is_empty():
		return false
	_redo.append(_exchange(_undo.pop_back()))
	_trim_history()
	return true


func redo() -> bool:
	if not can_redo() or not _pending.is_empty():
		return false
	_undo.append(_exchange(_redo.pop_back()))
	_trim_history()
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
	layers.insert(selected, make_layer(layer_name, null if large() else blank(dimensions)))
	_record(before)
	return true


func add_picture_layer(picture: Image, layer_name: String, selection := Rect2i()) -> String:
	if not _pending.is_empty() or layers.size() >= MAX_LAYERS:
		return "This drawing has no room for another layer. Finish the current edit or open the picture as a new drawing."
	var bytes := pixel_bytes(dimensions)
	if allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
		return "There is not enough room for a picture layer at this size. Open it as a new drawing instead."
	var before := _snapshot()
	var result := picture
	if selection.has_area():
		if not Rect2i(Vector2i.ZERO, dimensions).encloses(selection) or picture.get_size() != selection.size:
			return "This selection no longer fits the drawing. Make a new selection or open a new drawing."
		var copy_bytes := 0
		for layer in layers:
			if layer.visible and layer.image:
				if layer.locked:
					return "A visible layer is locked. Unlock it or open the result as a new drawing."
				copy_bytes += bytes
		if copy_bytes + bytes > HISTORY_BYTES_LIMIT or not memory_available(copy_bytes + bytes):
			return "There is not enough memory to keep this change in Undo. Open the accepted picture as a new drawing."
		result = blank(dimensions)
		result.blit_rect(picture, Rect2i(Vector2i.ZERO, selection.size), selection.position)
		for layer in layers:
			if layer.visible and layer.image:
				var copy: Image = layer.image.duplicate()
				copy.fill_rect(selection, CLEAR)
				layer.image = copy
	elif picture.get_size() != dimensions:
		return "Choose a picture size that fits this drawing."
	layers.append(make_layer(layer_name, result))
	selected = layers.size() - 1
	_record(before)
	return ""


func rename_layer(layer_name: String) -> void:
	layer_name = layer_name.strip_edges().left(80)
	if layer_name.is_empty() or layer_name == layers[selected].name:
		return
	var before := _snapshot()
	layers[selected].name = layer_name
	_record(before)


func set_layer_properties(opacity: float, locked: bool) -> void:
	var layer := layers[selected]
	if is_equal_approx(layer.opacity, opacity) and layer.locked == locked:
		return
	var before := _snapshot()
	layer.opacity = clampf(opacity, 0, 1)
	layer.locked = locked
	_record(before)


func set_reference(value: Dictionary) -> void:
	var before := _snapshot()
	reference = value.duplicate()
	_record(before)


func set_plan(value: Array[Dictionary]) -> void:
	if plan == value:
		return
	var before := _snapshot()
	plan = value.duplicate(true)
	_record(before)


func layer_piece(selection: Selection = null) -> Dictionary:
	var image: Image = layers[selected].image
	if image == null:
		return {}
	var area := selection.bounds if selection else image.get_used_rect()
	if not area.has_area():
		return {}
	return {"picture": selection.extract(image) if selection else image.get_region(area), "position": area.position}


func add_piece(picture: Image, position: Vector2i, layer_name: String, opacity := 1.0) -> String:
	var bytes := pixel_bytes(dimensions)
	if not _pending.is_empty() or layers.size() >= MAX_LAYERS or allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
		return "There is not enough room for another painted layer. Open the piece as a separate drawing or free up a layer."
	var drawn := Rect2i(position, picture.get_size()).intersection(Rect2i(Vector2i.ZERO, dimensions))
	if not drawn.has_area():
		return "Move the picture into the drawing first."
	var before := _snapshot()
	var result := blank(dimensions)
	result.blit_rect(picture, Rect2i(drawn.position - position, drawn.size), drawn.position)
	selected += 1
	layers.insert(selected, make_layer(layer_name.strip_edges().left(80) if not layer_name.strip_edges().is_empty() else "Artwork piece", result, true, opacity))
	_record(before)
	return ""


func duplicate_layer() -> String:
	var source := layers[selected]
	var bytes := pixel_bytes(dimensions) if source.image else 0
	if layers.size() >= MAX_LAYERS or allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
		return "There is not enough room to duplicate this layer."
	var before := _snapshot()
	selected += 1
	layers.insert(selected, make_layer((source.name + " copy").left(80), source.image.duplicate() if source.image else null, source.visible, source.opacity))
	_record(before)
	return ""


func merge_down() -> String:
	if selected <= 0:
		return "Choose a layer with another layer underneath it."
	var upper := layers[selected]
	var lower := layers[selected - 1]
	if upper.locked or lower.locked or not upper.visible or not lower.visible:
		return "Both layers must be visible and unlocked before joining them."
	var bytes := pixel_bytes(dimensions)
	if bytes * (int(upper.image != null) + int(lower.image != null)) > HISTORY_BYTES_LIMIT or not memory_available(bytes * 2):
		return "There is not enough room to join these layers and keep Undo available."
	var before := _snapshot()
	var result := blank(dimensions)
	var full := Rect2i(Vector2i.ZERO, dimensions)
	_blend_layer(result, lower, full)
	_blend_layer(result, upper, full)
	layers.remove_at(selected)
	selected -= 1
	layers[selected] = make_layer(lower.name, result)
	_record(before)
	return ""


func clear_piece(selection: Selection = null) -> String:
	return put_piece(null, Vector2i.ZERO, selection, null, true)


# Clear and place in one undo step. A limit mask clips both writes to exact pixels.
func put_piece(picture: Image, position: Vector2i, remove: Selection, limit: Selection, clear_layer := false, opacity := 1.0) -> String:
	var target := Rect2i(Vector2i.ZERO, dimensions)
	var existing: Image = layers[selected].image
	var cleared := remove.bounds if remove else (existing.get_used_rect() if clear_layer and existing else Rect2i())
	var drawn := Rect2i(position, picture.get_size()).intersection(target) if picture else Rect2i()
	if limit:
		drawn = drawn.intersection(limit.bounds)
	if picture and not drawn.has_area():
		return "Move the picture into the area you want to change."
	var work := cleared.merge(drawn) if cleared.has_area() and drawn.has_area() else (cleared if cleared.has_area() else drawn)
	if not work.has_area():
		return ""
	if not memory_available(pixel_bytes(work.size) * 3):
		return "There is not enough memory for this change and Undo. Use a smaller area."
	if not begin_pixels():
		return edit_problem
	var image: Image = layers[selected].image
	if cleared.has_area():
		_before_paint(cleared)
		if remove and remove.bits:
			var empty := blank(cleared.size)
			image.blit_rect_mask(empty, remove.alpha_mask(), Rect2i(Vector2i.ZERO, cleared.size), cleared.position)
		else:
			image.fill_rect(cleared, CLEAR)
	if drawn.has_area():
		_before_paint(drawn)
		var source := picture if opacity == 1.0 else faded(picture, opacity)
		if limit and limit.bits:
			var section := source.get_region(Rect2i(drawn.position - position, drawn.size))
			var alpha := limit.alpha_mask().get_region(Rect2i(drawn.position - limit.bounds.position, drawn.size))
			image.blit_rect_mask(section, alpha, Rect2i(Vector2i.ZERO, drawn.size), drawn.position)
		elif clear_layer or limit:
			image.blit_rect(source, Rect2i(drawn.position - position, drawn.size), drawn.position)
		else:
			image.blend_rect(source, Rect2i(drawn.position - position, drawn.size), drawn.position)
	finish_pixels()
	return ""


static func faded(image: Image, opacity: float) -> Image:
	var data := image.get_data()
	for index in range(3, data.size(), 4):
		data[index] = roundi(data[index] * opacity)
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)


func toggle_visibility(index: int) -> void:
	var before := _snapshot()
	layers[index].visible = not layers[index].visible
	_record(before)


func remove_layer() -> bool:
	if layers.size() <= 1 or layers[selected].locked:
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


func begin_pixels(selection: Selection = null) -> bool:
	edit_problem = ""
	if layers[selected].locked:
		edit_problem = "This layer is locked. Unlock it before changing its pixels."
		return false
	if not layers[selected].visible or not _pending.is_empty():
		edit_problem = "This layer is hidden. Use its eye button to show it before drawing."
		return false
	if layers[selected].image == null:
		var bytes := pixel_bytes(dimensions)
		if allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
			edit_problem = "There is not enough drawing memory for another painted layer at this size. Try a smaller drawing or free up a layer."
			return false
		_pending = _snapshot()
		layers[selected].image = blank(dimensions)
	else:
		_pending = {"layer": selected, "selected": selected, "revision": _revision, "patches": {}}
	_dirty_area = Rect2i()
	_pixel_changed = false
	_paint_selection = selection if selection and selection.has_area() else null
	return true


func finish_pixels() -> bool:
	if _pending.is_empty():
		return false
	var changed := _pixel_changed
	var before := _pending
	_pending = {}
	_pixel_changed = false
	_paint_selection = null
	if changed:
		_record(before)
	elif before.has("layers"):
		layers = before.layers
	return changed


func consume_dirty_area() -> Rect2i:
	var result := _dirty_area
	_dirty_area = Rect2i()
	return result


func _before_paint(region: Rect2i) -> void:
	_dirty_area = _dirty_area.merge(region) if _dirty_area.has_area() else region
	_pixel_changed = true
	if not _pending.has("patches"):
		return
	var image: Image = layers[selected].image
	var first := region.position / PATCH_SIDE
	var last := (region.end - Vector2i.ONE) / PATCH_SIDE
	for row in range(first.y, last.y + 1):
		for column in range(first.x, last.x + 1):
			var origin := Vector2i(column, row) * PATCH_SIDE
			if not _pending.patches.has(origin):
				var area := Rect2i(origin, (dimensions - origin).min(Vector2i.ONE * PATCH_SIDE))
				_pending.patches[origin] = image.get_region(area)


func paint_line(from: Vector2i, to: Vector2i, color: Color, brush_size := 1) -> void:
	if _pending.is_empty():
		return
	var point := from
	var direction := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var delta := (to - from).abs()
	var error := delta.x - delta.y
	var image: Image = layers[selected].image
	var ink := color.to_rgba32()
	while true:
		var corner := point - Vector2i.ONE * floori((brush_size - 1) * 0.5)
		var region := Rect2i(corner, Vector2i.ONE * brush_size).intersection(Rect2i(Vector2i.ZERO, dimensions))
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var pixel := Vector2i(x, y)
				if (not _paint_selection or _paint_selection.includes(pixel)) and image.get_pixelv(pixel).to_rgba32() != ink:
					_before_paint(Rect2i(pixel, Vector2i.ONE))
					image.set_pixelv(pixel, color)
		if point == to:
			break
		var doubled := 2 * error
		if doubled > -delta.y:
			error -= delta.y
			point.x += direction.x
		if doubled < delta.x:
			error += delta.x
			point.y += direction.y


func paint_rectangle(from: Vector2i, to: Vector2i, color: Color, filled: bool, brush_width := 1) -> void:
	if _pending.is_empty():
		return
	var top_left := from.min(to)
	var bottom_right := from.max(to)
	if filled:
		var area := Rect2i(top_left, bottom_right - top_left + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, dimensions))
		if _paint_selection:
			area = area.intersection(_paint_selection.bounds)
		if area.has_area():
			_before_paint(area)
			if _paint_selection and _paint_selection.bits:
				var ink := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
				ink.fill(color)
				var mask := _paint_selection.alpha_mask().get_region(Rect2i(area.position - _paint_selection.bounds.position, area.size))
				layers[selected].image.blit_rect_mask(ink, mask, Rect2i(Vector2i.ZERO, area.size), area.position)
			else:
				layers[selected].image.fill_rect(area, color)
		return
	paint_line(top_left, Vector2i(bottom_right.x, top_left.y), color, brush_width)
	paint_line(top_left, Vector2i(top_left.x, bottom_right.y), color, brush_width)
	paint_line(bottom_right, Vector2i(bottom_right.x, top_left.y), color, brush_width)
	paint_line(bottom_right, Vector2i(top_left.x, bottom_right.y), color, brush_width)


func paint_coverage(coverage: Selection, color: Color) -> void:
	if _pending.is_empty() or not coverage.has_area():
		return
	if _paint_selection:
		coverage = coverage.combine(coverage.combine(_paint_selection, 2), 2)
	var area := coverage.bounds
	if not area.has_area() or not memory_available(pixel_bytes(area.size) * 3):
		return
	_before_paint(area)
	if not coverage.bits:
		layers[selected].image.fill_rect(area, color)
		return
	var fill_image := blank(area.size)
	fill_image.fill(color)
	layers[selected].image.blit_rect_mask(fill_image, coverage.alpha_mask(), Rect2i(Vector2i.ZERO, area.size), area.position)


func fill(point: Vector2i, color: Color) -> void:
	if _pending.is_empty() or not contains(point) or (_paint_selection and not _paint_selection.includes(point)):
		return
	var image: Image = layers[selected].image
	color = Color.hex(color.to_rgba32())
	var target := image.get_pixelv(point)
	if target.to_rgba32() == color.to_rgba32():
		return
	if _pending.has("layers") and not _pixel_changed and not _paint_selection:
		_before_paint(Rect2i(Vector2i.ZERO, dimensions))
		image.fill(color)
		return
	if not memory_available(pixel_bytes(dimensions)):
		edit_problem = "There is not enough memory to fill and keep Undo available. Free some memory or use a brush for a smaller area."
		return
	# Span fill avoids recursion and stores one candidate per connected run.
	var pending := [point]
	while not pending.is_empty():
		var seed: Vector2i = pending.pop_back()
		if image.get_pixelv(seed) != target:
			continue
		var left := seed.x
		var right := seed.x
		while left > 0 and image.get_pixel(left - 1, seed.y) == target and (not _paint_selection or _paint_selection.includes(Vector2i(left - 1, seed.y))):
			left -= 1
		while right < dimensions.x - 1 and image.get_pixel(right + 1, seed.y) == target and (not _paint_selection or _paint_selection.includes(Vector2i(right + 1, seed.y))):
			right += 1
		var span := Rect2i(left, seed.y, right - left + 1, 1)
		_before_paint(span)
		image.fill_rect(span, color)
		for next_y in [seed.y - 1, seed.y + 1]:
			if next_y < 0 or next_y >= dimensions.y:
				continue
			var in_run := false
			for x in range(left, right + 1):
				var matches := image.get_pixel(x, next_y) == target and (not _paint_selection or _paint_selection.includes(Vector2i(x, next_y)))
				if matches and not in_run:
					pending.append(Vector2i(x, next_y))
				in_run = matches


func sample_color(point: Vector2i) -> Color:
	var color := CLEAR
	for layer in layers:
		if layer.visible and layer.image:
			var sample: Color = layer.image.get_pixelv(point)
			sample.a *= layer.opacity
			color = color.blend(sample)
	return color


func composite() -> Image:
	return composite_region(Rect2i(Vector2i.ZERO, dimensions))


func composite_region(region: Rect2i) -> Image:
	var result := blank(region.size)
	for layer in layers:
		_blend_layer(result, layer, region)
	return result


static func _blend_layer(result: Image, layer: Dictionary, region: Rect2i) -> void:
	var source: Image = layer.image
	if not layer.visible or not source or layer.opacity <= 0.0:
		return
	if layer.opacity < 1.0:
		source = faded(source.get_region(region), layer.opacity)
		region = Rect2i(Vector2i.ZERO, source.get_size())
	result.blend_rect(source, region, Vector2i.ZERO)


func resize_problem(next_size: Vector2i) -> String:
	if not valid_size(next_size):
		return "Use a width and height from 1 to 4,096 pixels."
	if layers.any(func(layer: Dictionary) -> bool: return layer.locked and layer.image != null):
		return "Unlock painted layers before changing the drawing dimensions."
	var old_bytes := allocated_bytes()
	var filled := layers.filter(func(layer: Dictionary) -> bool: return layer.image != null).size()
	var new_bytes := filled * pixel_bytes(next_size)
	if new_bytes > LAYER_BYTES_LIMIT or old_bytes > HISTORY_BYTES_LIMIT or not memory_available(new_bytes + (pixel_bytes(dimensions) if old_bytes > 0 else 0)):
		return "There is not enough drawing or undo memory to resize these layers safely. Try a smaller size with fewer painted layers."
	return ""


func change_size(next_size: Vector2i, stretch: bool, alignment: Vector2i) -> String:
	if next_size == dimensions:
		return ""
	var issue := resize_problem(next_size)
	if not issue.is_empty():
		return issue
	var before := _snapshot()
	var next_layers: Array[Dictionary] = []
	for layer in layers:
		var source: Image = layer.image
		var result: Image
		if source:
			if stretch:
				result = source.duplicate()
				result.resize(next_size.x, next_size.y, Image.INTERPOLATE_NEAREST)
			else:
				result = blank(next_size)
				var offset := placement(dimensions, next_size, alignment)
				result.blit_rect(source, Rect2i(Vector2i.ZERO, dimensions), offset)
		next_layers.append(make_layer(layer.name, result, layer.visible, layer.opacity, layer.locked))
	layers = next_layers
	dimensions = next_size
	_record(before)
	return ""


static func placement(from: Vector2i, to: Vector2i, alignment: Vector2i) -> Vector2i:
	return Vector2i((Vector2(to - from) * Vector2(alignment) * 0.5).floor())


func _project_header(entries: Array, version: int) -> Dictionary:
	var header := {"format": FORMAT, "version": version, "width": dimensions.x, "height": dimensions.y, "selected": selected, "layers": entries}
	if not plan.is_empty():
		header.plan = plan
	if not reference.is_empty():
		header.guide = {"title": reference.title, "x": reference.position.x, "y": reference.position.y, "opacity": reference.opacity, "beside": reference.beside, "visible": reference.visible}
	return header


static func _layer_metadata(layer: Dictionary) -> Dictionary:
	return {"name": layer.name, "visible": layer.visible, "opacity": layer.opacity, "locked": layer.locked}


func serialize() -> PackedByteArray:
	var entries: Array[Dictionary] = []
	for layer in layers:
		var image: Image = layer.image if layer.image else blank(dimensions)
		var entry := _layer_metadata(layer)
		entry.png = Marshalls.raw_to_base64(image.save_png_to_buffer())
		entries.append(entry)
	return JSON.stringify(_project_header(entries, VERSION)).to_utf8_buffer()


func save_project(file_path: String, construction := {}) -> Error:
	var guide_bytes := 0 if reference.is_empty() else pixel_bytes(reference.image.get_size())
	if not memory_available(maxi(pixel_bytes(dimensions), guide_bytes) * 2):
		return ERR_OUT_OF_MEMORY
	if not large() and construction.is_empty() and reference.is_empty():
		return write_local(file_path, serialize())
	return write_atomic(file_path, func(file: FileAccess) -> Error:
		var entries: Array[Dictionary] = []
		for layer in layers:
			entries.append(_layer_metadata(layer))
		var has_guide := not reference.is_empty()
		var metadata := _project_header(entries, 3 if has_guide else 2)
		if not construction.is_empty():
			metadata.construction = construction
		var header := JSON.stringify(metadata, "", true, true).to_utf8_buffer()
		if header.size() > MAX_PROJECT_HEADER:
			return ERR_INVALID_DATA
		file.store_buffer((REFERENCE_HEADER if has_guide else STREAM_HEADER).to_ascii_buffer())
		file.store_32(header.size())
		file.store_buffer(header)
		for layer in layers:
			var image: Image = layer.image
			var png := image.save_png_to_buffer() if image else PackedByteArray()
			if image and (png.is_empty() or png.size() > MAX_PNG_BYTES):
				return ERR_CANT_CREATE
			file.store_32(png.size())
			if not png.is_empty():
				file.store_buffer(png)
			if file.get_error() != OK:
				return file.get_error()
		if has_guide:
			var guide: Image = reference.image
			var png := guide.save_png_to_buffer()
			if png.is_empty() or png.size() > MAX_PNG_BYTES:
				return ERR_CANT_CREATE
			file.store_32(png.size())
			file.store_buffer(png)
		return file.get_error()
	)


static func load_project(file_path: String) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {"error": "The drawing file could not be opened."}
	var signature := file.get_buffer(STREAM_HEADER.length()).get_string_from_ascii()
	var has_guide := signature == REFERENCE_HEADER
	var streamed := has_guide or signature == STREAM_HEADER
	var length := file.get_length()
	if streamed:
		length = file.get_32()
		if length < 2 or length > MAX_PROJECT_HEADER or file.get_position() + length > file.get_length():
			return {"error": "The drawing file is incomplete or damaged."}
	else:
		file.seek(0)
		if length <= 0 or length > MAX_PROJECT_BYTES:
			return {"error": "The drawing file is empty or too large to open safely."}
	var parser := JSON.new()
	if parser.parse(file.get_buffer(length).get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "This file is not a readable Pixel Art Studio project."}
	var data: Dictionary = parser.data
	if data.get("format") != FORMAT or data.get("version") != (3 if has_guide else (2 if streamed else VERSION)):
		return {"error": "This project format or version is not supported."}
	var width: Variant = data.get("width")
	var height: Variant = data.get("height")
	if not _whole_number(width) or not _whole_number(height):
		return {"error": "The project has invalid canvas dimensions."}
	var size := Vector2i(int(width), int(height))
	if not valid_size(size) or (not streamed and (size.x > SMALL_SIDE or size.y > SMALL_SIDE)) or not data.get("layers") is Array:
		return {"error": "The project has invalid dimensions or layers."}
	var entries: Array = data.layers
	if entries.is_empty() or entries.size() > MAX_LAYERS:
		return {"error": "This project must have between 1 and %d layers." % MAX_LAYERS}
	var doc = new(size)
	doc.layers.clear()
	var resident := 0
	for entry in entries:
		if not entry is Dictionary or not entry.get("name") is String or not entry.get("visible") is bool:
			return {"error": "A project layer is missing its name or visibility."}
		var layer_name: String = entry.name
		if layer_name.strip_edges().is_empty() or layer_name.length() > 80:
			return {"error": "A project layer has an invalid name."}
		var opacity := _saved_opacity(entry.get("opacity", 1.0))
		var locked: bool = entry.get("locked") == true
		var encoded: PackedByteArray
		if streamed:
			if file.get_position() + 4 > file.get_length():
				return {"error": "The drawing file ended before all layers were read."}
			var png_size := file.get_32()
			if png_size > MAX_PNG_BYTES or file.get_position() + png_size > file.get_length():
				return {"error": "A project layer has incomplete or oversized image data."}
			if png_size == 0:
				doc.layers.append(make_layer(layer_name, null, entry.visible, opacity, locked))
				continue
			encoded = file.get_buffer(png_size)
		else:
			if not entry.get("png") is String or entry.png.length() > 8 * 1024 * 1024:
				return {"error": "A project layer has an invalid image size."}
			encoded = Marshalls.base64_to_raw(entry.png)
		resident += pixel_bytes(size)
		if resident > LAYER_BYTES_LIMIT or not memory_available(pixel_bytes(size) * 2):
			return {"error": "There is not enough drawing memory to open all the painted layers in this file."}
		var pixels := decode_png(encoded, size)
		if pixels == null:
			return {"error": "A project layer has an unreadable image or the wrong dimensions."}
		doc.layers.append(make_layer(layer_name, pixels, entry.visible, opacity, locked))
	if data.get("plan") is Array:
		for step in data.plan.slice(0, 20):
			if step is Dictionary and step.get("name") is String and step.get("description") is String:
				doc.plan.append({"name": step.name.left(80), "description": step.description.left(320), "done": step.get("done") == true})
	if has_guide:
		var guide: Variant = data.get("guide")
		if not guide is Dictionary or not guide.get("title") is String or not _whole_number(guide.get("x")) or not _whole_number(guide.get("y")) or file.get_position() + 4 > file.get_length():
			return {"error": "The reference picture in this drawing is incomplete."}
		var png_size := file.get_32()
		if png_size > MAX_PNG_BYTES or file.get_position() + png_size != file.get_length():
			return {"error": "The reference picture is incomplete or too large."}
		var pixels := decode_png(file.get_buffer(png_size))
		if not pixels:
			return {"error": "The reference picture could not be read."}
		doc.reference = {"image": pixels, "title": guide.title.left(120), "position": Vector2i(clampi(int(guide.x), -MAX_SIDE, MAX_SIDE), clampi(int(guide.y), -MAX_SIDE, MAX_SIDE)), "opacity": _saved_opacity(guide.get("opacity", 1.0)), "beside": guide.get("beside") == true, "visible": guide.get("visible") == true}
	if streamed and file.get_position() != file.get_length():
		return {"error": "The drawing file contains unexpected data after its last layer."}
	var saved_selection: Variant = data.get("selected")
	if _whole_number(saved_selection):
		doc.selected = clampi(int(saved_selection), 0, entries.size() - 1)
	doc.mark_saved(file_path)
	return {"document": doc, "construction": data.get("construction", {})}


static func read_local(file_path: String, limit: int) -> Dictionary:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return {"error": "Could not open %s." % file_path.get_file()}
	var length := file.get_length()
	if length <= 0 or length > limit:
		return {"error": "The file is empty or exceeds the size supported by the studio."}
	var contents := file.get_buffer(length)
	if contents.size() != length:
		return {"error": "The file could not be read completely."}
	return {"bytes": contents}


static func png_dimensions(bytes: PackedByteArray) -> Vector2i:
	const PNG_MAGIC := "89504e470d0a1a0a0000000d49484452"
	if bytes.size() < 33 or bytes.slice(0, 16).hex_encode() != PNG_MAGIC:
		return Vector2i.ZERO
	var width := (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19]
	var height := (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23]
	if width < 1 or height < 1 or width > MAX_SIDE or height > MAX_SIDE:
		return Vector2i.ZERO
	return Vector2i(width, height)


static func decode_png(bytes: PackedByteArray, expected := Vector2i.ZERO) -> Image:
	var size := png_dimensions(bytes)
	if size == Vector2i.ZERO or (expected != Vector2i.ZERO and expected != size) or not memory_available(pixel_bytes(size) * 2):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK or image.get_size() != size:
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


static func write_local(file_path: String, contents: PackedByteArray) -> Error:
	return write_atomic(file_path, func(file: FileAccess) -> Error:
		file.store_buffer(contents)
		return file.get_error()
	)


static func write_atomic(file_path: String, writer: Callable) -> Error:
	# Replace the previous file only when the new file has been written completely.
	var temporary := file_path + ".%s.tmp" % Crypto.new().generate_random_bytes(12).hex_encode()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var status: Error = writer.call(file)
	if status == OK:
		file.flush()
		status = file.get_error()
	file.close()
	if status == OK:
		status = DirAccess.rename_absolute(temporary, file_path)
	if status != OK:
		DirAccess.remove_absolute(temporary)
	return status


static func _whole_number(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) < 2147483647.0 and float(value) == floorf(float(value))


static func _saved_opacity(value: Variant) -> float:
	return clampf(float(value), 0.0, 1.0) if (value is int or value is float) and is_finite(float(value)) else 1.0
