extends RefCounted

const Selection = preload("res://src/art_selection.gd")
const Details = preload("res://src/component_details.gd")
const Checklists = preload("res://src/creative_checklists.gd")
const Preparation = preload("res://src/character_preparation.gd")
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
const COMPONENT_HEADER := "PIXART4\n"
const MAX_PORTABLE_BYTES := 336 * 1024 * 1024
const MAX_PORTABLE_HEADER := 512 * 1024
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
var saved_asset := {}
var edit_problem := ""
var reference := {}
var plan: Array[Dictionary] = []
var asset := {}
var placements := {}
var checklists: Array[Dictionary] = []
var preparation := {}
var palette: Array[Color] = []
var sprite_preparation := {}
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


static func make_layer(layer_name: String, pixels: Image, visible := true, opacity := 1.0, locked := false, offset := Vector2i.ZERO, group := "") -> Dictionary:
	return {"name": layer_name, "image": pixels, "visible": visible, "opacity": opacity, "locked": locked, "offset": offset, "group": group}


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
	saved_asset = asset.duplicate(true)


func mark_clean() -> void:
	_saved_revision = _revision


func mark_recovered(recovered_title: String, original_path: String) -> void:
	title = recovered_title
	path = ""
	protected_path = original_path
	_saved_revision = -1


func revision_number() -> int:
	return _revision


func copy_for_variation(preserve_identity := false):
	if not memory_available(allocated_bytes()):
		return null
	var copy = new(dimensions)
	copy.layers.clear()
	for layer in layers:
		var entry := layer.duplicate()
		entry.image = layer.image.duplicate() if layer.image else null
		copy.layers.append(entry)
	copy.reference = reference.duplicate()
	copy.plan.assign(plan.duplicate(true))
	copy.asset = asset.duplicate(true)
	if not copy.asset.is_empty() and not preserve_identity:
		copy.asset.id = Details.new_id()
		copy.asset.revision = 1
		copy.asset.name = (str(asset.name) + " copy").left(80)
	copy.placements = placements.duplicate(true)
	copy.checklists.assign(checklists.duplicate(true))
	copy.preparation = preparation.duplicate(true)
	copy.palette.assign(palette)
	copy.sprite_preparation = sprite_preparation.duplicate(true)
	copy.selected = selected
	copy.title = title if preserve_identity else title + " copy"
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
	return {"layers": entries, "size": dimensions, "selected": selected, "revision": _revision, "reference": reference, "plan": plan, "asset": asset, "placements": placements, "checklists": checklists, "palette": palette, "preparation": preparation}


func _exchange(state: Dictionary) -> Dictionary:
	var reverse := {"revision": _revision, "selected": selected}
	if state.has("layers"):
		reverse = _snapshot()
		layers = state.layers
		dimensions = state.size
		reference = state.reference
		plan = state.plan
		asset = state.asset
		placements = state.placements
		checklists = state.checklists
		preparation = state.get("preparation", {})
		palette = state.palette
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
				copy_bytes += pixel_bytes(layer.image.get_size())
		if copy_bytes + bytes > HISTORY_BYTES_LIMIT or not memory_available(copy_bytes + bytes):
			return "There is not enough memory to keep this change in Undo. Open the accepted picture as a new drawing."
		result = blank(dimensions)
		result.blit_rect(picture, Rect2i(Vector2i.ZERO, selection.size), selection.position)
		for layer in layers:
			if layer.visible and layer.image:
				var copy: Image = layer.image.duplicate()
				var target := Rect2i(selection.position - Vector2i(layer.offset), selection.size).intersection(Rect2i(Vector2i.ZERO, copy.get_size()))
				if target.has_area():
					copy.fill_rect(target, CLEAR)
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


func set_checklists(value: Array) -> bool:
	var cleaned := Checklists.clean(value)
	if JSON.stringify(cleaned).to_utf8_buffer().size() > 20000:
		return false
	if cleaned != checklists:
		var before := _snapshot()
		checklists = cleaned
		_record(before)
	return true


func set_palette_color(color: Color, remove := false) -> bool:
	if (not remove and (palette.size() >= 24 or color in palette)) or (remove and color not in palette):
		return false
	var before := _snapshot()
	palette = palette.duplicate()
	if remove:
		palette.erase(color)
	else:
		palette.append(color)
	_record(before)
	return true


func set_asset(details: Dictionary) -> void:
	var clean := Details.clean(details, dimensions)
	if clean == asset:
		return
	var before := _snapshot()
	asset = clean
	_record(before)


static func layer_bounds(layer: Dictionary) -> Rect2i:
	return Rect2i(layer.offset, layer.image.get_size()) if layer.image else Rect2i()


static func layer_ink_bounds(layer: Dictionary) -> Rect2i:
	if not layer.image:
		return Rect2i()
	var used: Rect2i = layer.image.get_used_rect()
	return Rect2i(used.position + Vector2i(layer.offset), used.size)


static func layer_sample(layer: Dictionary, point: Vector2i) -> Color:
	if not layer.image or not layer_bounds(layer).has_point(point):
		return CLEAR
	return layer.image.get_pixelv(point - Vector2i(layer.offset))


static func layer_region(layer: Dictionary, area: Rect2i) -> Image:
	var overlap := layer_bounds(layer).intersection(area)
	if overlap == area:
		return layer.image.get_region(Rect2i(area.position - Vector2i(layer.offset), area.size))
	var image := blank(area.size)
	if overlap.has_area():
		image.blit_rect(layer.image, Rect2i(overlap.position - Vector2i(layer.offset), overlap.size), overlap.position - area.position)
	return image


func layer_full_image(index: int) -> Image:
	var layer := layers[index]
	if not layer.image:
		return null
	if layer_bounds(layer) == Rect2i(Vector2i.ZERO, dimensions):
		return layer.image
	return layer_region(layer, Rect2i(Vector2i.ZERO, dimensions))


func group_layers(group: String) -> Array[int]:
	var indices: Array[int] = []
	if group.is_empty():
		return indices
	for index in layers.size():
		if layers[index].group == group:
			indices.append(index)
	return indices


func place_layers(entries: Array[Dictionary], detail: Dictionary, group: String, replace_group := "") -> String:
	if not _pending.is_empty() or entries.is_empty():
		return "There are no visible pixels to place here."
	var old_layers := group_layers(replace_group)
	if not replace_group.is_empty() and old_layers.is_empty():
		return "This piece is no longer in the drawing."
	var removed := 0
	for index in old_layers:
		if layers[index].locked:
			return "Unlock the layers in this piece before changing it."
		removed += pixel_bytes(layer_bounds(layers[index]).size)
	var added := 0
	for layer in entries:
		if not layer.image:
			continue
		if not Rect2i(Vector2i.ZERO, dimensions).encloses(layer_bounds(layer)):
			return "Move this piece into the drawing first."
		added += pixel_bytes(layer_bounds(layer).size)
	if added == 0:
		return "There are no painted pixels to place here."
	if layers.size() - old_layers.size() + entries.size() > MAX_LAYERS or allocated_bytes() - removed + added > LAYER_BYTES_LIMIT:
		return "This drawing has reached its layer or drawing-memory limit. Use a smaller piece or free up a layer."
	if maxi(added, removed) > HISTORY_BYTES_LIMIT or not memory_available(added):
		return "This change needs more memory to keep Undo available. Try a smaller piece."
	var before := _snapshot()
	var at := selected + 1 if old_layers.is_empty() else old_layers[0]
	if old_layers.is_empty() and layers.size() == 1 and not layer_ink_bounds(layers[0]).has_area():
		layers.clear()
		at = 0
	else:
		for index in range(old_layers.size() - 1, -1, -1):
			layers.remove_at(old_layers[index])
	var current := placements.duplicate()
	current.erase(replace_group)
	current[group] = detail.duplicate(true)
	placements = current
	for layer in entries:
		var copy := layer.duplicate()
		copy.group = group
		layers.insert(at, copy)
		at += 1
	selected = at - 1
	_record(before)
	return ""


func remove_group(group: String) -> String:
	var indices := group_layers(group)
	if indices.is_empty():
		return "Choose a placed piece first."
	var removal_bytes := 0
	for index in indices:
		if layers[index].locked:
			return "Unlock the layers in this piece before removing it."
		removal_bytes += pixel_bytes(layer_bounds(layers[index]).size)
	if removal_bytes > HISTORY_BYTES_LIMIT:
		return "This piece is too large to remove while keeping Undo."
	var before := _snapshot()
	for index in range(indices.size() - 1, -1, -1):
		layers.remove_at(indices[index])
	if layers.is_empty():
		layers.append(make_layer("Layer 1", null))
	selected = mini(indices[0], layers.size() - 1)
	var remaining := placements.duplicate()
	remaining.erase(group)
	placements = remaining
	_record(before)
	return ""


func move_group(group: String, up: bool) -> bool:
	var indices := group_layers(group)
	if indices.is_empty() or (up and indices[-1] == layers.size() - 1) or (not up and indices[0] == 0):
		return false
	var before := _snapshot()
	var before_index := indices[-1] + 2 if up else indices[0] - 1
	var adjacent: String = layers[indices[-1] + 1 if up else indices[0] - 1].group
	var neighbor := group_layers(adjacent)
	if not neighbor.is_empty():
		before_index = neighbor[-1] + 1 if up else neighbor[0]
	var moved: Array[Dictionary] = []
	for index in indices:
		moved.append(layers[index])
	for index in range(indices.size() - 1, -1, -1):
		layers.remove_at(indices[index])
		if indices[index] < before_index:
			before_index -= 1
	for index in moved.size():
		layers.insert(before_index + index, moved[index])
	selected = before_index + moved.size() - 1
	_record(before)
	return true


func show_group(group: String, visible: bool) -> void:
	var indices := group_layers(group)
	if indices.is_empty():
		return
	var before := _snapshot()
	for index in indices:
		layers[index].visible = visible
	_record(before)


func layer_piece(selection: Selection = null) -> Dictionary:
	var layer := layers[selected]
	if not layer.image:
		return {}
	var area := selection.bounds if selection else layer_ink_bounds(layer)
	if not area.has_area():
		return {}
	var picture := layer_region(layer, area)
	if selection and selection.bits:
		var local: Selection = selection.shifted(-area.position, Rect2i(Vector2i.ZERO, area.size))
		picture = local.extract(picture)
	return {"picture": picture, "position": area.position}


func add_piece(picture: Image, position: Vector2i, layer_name: String, opacity := 1.0, keep_compact := false) -> String:
	var drawn := Rect2i(position, picture.get_size()).intersection(Rect2i(Vector2i.ZERO, dimensions))
	var bytes := pixel_bytes(drawn.size if keep_compact else dimensions)
	if not _pending.is_empty() or layers.size() >= MAX_LAYERS or allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
		return "There is not enough room for another painted layer. Open the piece as a separate drawing or free up a layer."
	if not drawn.has_area():
		return "Move the picture into the drawing first."
	var before := _snapshot()
	var offset := drawn.position if keep_compact else Vector2i.ZERO
	var result := blank(drawn.size if keep_compact else dimensions)
	result.blit_rect(picture, Rect2i(drawn.position - position, drawn.size), drawn.position - offset)
	selected += 1
	layers.insert(selected, make_layer(layer_name.strip_edges().left(80) if not layer_name.strip_edges().is_empty() else "Artwork piece", result, true, opacity, false, offset))
	_record(before)
	return ""


func duplicate_layer() -> String:
	var source := layers[selected]
	var bytes := pixel_bytes(source.image.get_size()) if source.image else 0
	if layers.size() >= MAX_LAYERS or allocated_bytes() + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
		return "There is not enough room to duplicate this layer."
	var before := _snapshot()
	selected += 1
	layers.insert(selected, make_layer((source.name + " copy").left(80), source.image.duplicate() if source.image else null, source.visible, source.opacity, false, source.offset))
	_record(before)
	return ""


func merge_down() -> String:
	if selected <= 0:
		return "Choose a layer with another layer underneath it."
	var upper := layers[selected]
	var lower := layers[selected - 1]
	if upper.locked or lower.locked or not upper.visible or not lower.visible:
		return "Both layers must be visible and unlocked before joining them."
	var before_bytes := pixel_bytes(layer_bounds(upper).size) + pixel_bytes(layer_bounds(lower).size)
	var extent := layer_bounds(upper).merge(layer_bounds(lower)) if upper.image and lower.image else (layer_bounds(upper) if upper.image else layer_bounds(lower))
	var after_bytes := pixel_bytes(extent.size)
	if before_bytes > HISTORY_BYTES_LIMIT or after_bytes > HISTORY_BYTES_LIMIT or allocated_bytes() - before_bytes + after_bytes > LAYER_BYTES_LIMIT or not memory_available(after_bytes * 2):
		return "There is not enough room to join these layers and keep Undo available."
	var before := _snapshot()
	var result: Image
	if extent.has_area():
		result = blank(extent.size)
		_blend_layer(result, lower, extent)
		_blend_layer(result, upper, extent)
	layers.remove_at(selected)
	selected -= 1
	layers[selected] = make_layer(lower.name, result, true, 1.0, false, extent.position, lower.group if lower.group == upper.group else "")
	_record(before)
	return ""


func clear_piece(selection: Selection = null) -> String:
	return put_piece(null, Vector2i.ZERO, selection, null, true)


# Clear and place in one undo step. A limit mask clips both writes to exact pixels.
func put_piece(picture: Image, position: Vector2i, remove: Selection, limit: Selection, clear_layer := false, opacity := 1.0) -> String:
	var target := Rect2i(Vector2i.ZERO, dimensions)
	var cleared := remove.bounds if remove else (layer_ink_bounds(layers[selected]) if clear_layer else Rect2i())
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
	var layer := layers[selected]
	var full := Rect2i(Vector2i.ZERO, dimensions)
	if layer.image == null or layer_bounds(layer) != full:
		var bytes := pixel_bytes(dimensions)
		if allocated_bytes() - pixel_bytes(layer_bounds(layer).size) + bytes > LAYER_BYTES_LIMIT or not memory_available(bytes):
			edit_problem = "There is not enough drawing memory for another painted layer at this size. Try a smaller drawing or free up a layer."
			return false
		_pending = _snapshot()
		_pending.was_blank = layer.image == null
		layer.image = layer_region(layer, full)
		layer.offset = Vector2i.ZERO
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


func paint_line(from: Vector2i, to: Vector2i, color: Color, brush_size := 1, repeat_axes := Vector2i.ZERO, opposite := false, wrap := true) -> void:
	if _pending.is_empty():
		return
	var point := from
	var direction := Vector2i(1 if from.x < to.x else -1, 1 if from.y < to.y else -1)
	var delta := (to - from).abs()
	var error := delta.x - delta.y
	var image: Image = layers[selected].image
	var ink := color.to_rgba32()
	var crosses := wrap and repeat_axes != Vector2i.ZERO
	while true:
		var corner := point - Vector2i.ONE * floori((brush_size - 1) * 0.5)
		var region := Rect2i(corner, Vector2i.ONE * brush_size)
		if not crosses:
			region = region.intersection(Rect2i(Vector2i.ZERO, dimensions))
		for y in range(region.position.y, region.end.y):
			for x in range(region.position.x, region.end.x):
				var pixel := Vector2i(x, y)
				if crosses and repeat_axes.x:
					pixel.x = posmod(pixel.x, dimensions.x)
				if crosses and repeat_axes.y:
					pixel.y = posmod(pixel.y, dimensions.y)
				if crosses and not contains(pixel):
					continue
				_paint_pixel(image, pixel, color, ink)
				if opposite:
					var across := repeat_axes.x and pixel.x in [0, dimensions.x - 1]
					var down := repeat_axes.y and pixel.y in [0, dimensions.y - 1]
					if across:
						_paint_pixel(image, Vector2i(dimensions.x - 1 - pixel.x, pixel.y), color, ink)
					if down:
						_paint_pixel(image, Vector2i(pixel.x, dimensions.y - 1 - pixel.y), color, ink)
					if across and down:
						_paint_pixel(image, dimensions - Vector2i.ONE - pixel, color, ink)
		if point == to:
			break
		var doubled := 2 * error
		if doubled > -delta.y:
			error -= delta.y
			point.x += direction.x
		if doubled < delta.x:
			error += delta.x
			point.y += direction.y


func _paint_pixel(image: Image, pixel: Vector2i, color: Color, ink: int) -> void:
	if (not _paint_selection or _paint_selection.includes(pixel)) and image.get_pixelv(pixel).to_rgba32() != ink:
		_before_paint(Rect2i(pixel, Vector2i.ONE))
		image.set_pixelv(pixel, color)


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
	if _pending.get("was_blank", false) and not _pixel_changed and not _paint_selection:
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
			var sample := layer_sample(layer, point)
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
	var overlap := layer_bounds(layer).intersection(region)
	if not overlap.has_area():
		return
	var read := Rect2i(overlap.position - Vector2i(layer.offset), overlap.size)
	if layer.opacity < 1.0:
		source = faded(source.get_region(read), layer.opacity)
		read = Rect2i(Vector2i.ZERO, source.get_size())
	result.blend_rect(source, read, overlap.position - region.position)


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
		var source: Image = layer_full_image(next_layers.size())
		var result: Image
		if source:
			if stretch:
				result = source.duplicate()
				result.resize(next_size.x, next_size.y, Image.INTERPOLATE_NEAREST)
			else:
				result = blank(next_size)
				var offset := placement(dimensions, next_size, alignment)
				result.blit_rect(source, Rect2i(Vector2i.ZERO, dimensions), offset)
		next_layers.append(make_layer(layer.name, result, layer.visible, layer.opacity, layer.locked, Vector2i.ZERO, layer.group))
	layers = next_layers
	_resize_marks(next_size, stretch, alignment)
	dimensions = next_size
	_record(before)
	return ""


func _resize_marks(next_size: Vector2i, stretch: bool, alignment: Vector2i) -> void:
	var shift := placement(dimensions, next_size, alignment)
	var scale := Vector2(next_size) / Vector2(dimensions)
	var map := func(items: Array) -> Array:
		var adjusted := items.duplicate(true)
		for item in adjusted:
			var pixel := Details.pair(item.pixel)
			item.pixel = Details.packed(Vector2i((Vector2(pixel) * scale).round()) if stretch else pixel + shift)
		return adjusted
	if not asset.is_empty():
		asset = asset.duplicate(true)
		asset.points = Details.clean_points(map.call(asset.points), Rect2i(Vector2i.ZERO, next_size))
		var pivot := Details.pair(asset.pivot)
		asset.pivot = Details.packed((Vector2i((Vector2(pivot) * scale).round()) if stretch else pivot + shift).clamp(Vector2i.ZERO, next_size - Vector2i.ONE))
	if not placements.is_empty():
		placements = placements.duplicate(true)
		for group in placements.values():
			group.points = Details.clean_points(map.call(group.points), Rect2i(Vector2i.ZERO, next_size))
			var pivot := Details.pair(group.pivot)
			group.pivot = Details.packed((Vector2i((Vector2(pivot) * scale).round()) if stretch else pivot + shift).clamp(Vector2i.ZERO, next_size - Vector2i.ONE))
			var position := Details.pair(group.get("position"))
			group.position = Details.packed(Vector2i((Vector2(position) * scale).round()) if stretch else position + shift)
			if stretch:
				group.size = Details.packed(Vector2i((Vector2(Details.pair(group.get("size"), Vector2i.ONE)) * scale).round()).clamp(Vector2i.ONE, Vector2i.ONE * MAX_SIDE))


static func placement(from: Vector2i, to: Vector2i, alignment: Vector2i) -> Vector2i:
	return Vector2i((Vector2(to - from) * Vector2(alignment) * 0.5).floor())


func _project_header(entries: Array, version: int) -> Dictionary:
	var header := {"format": FORMAT, "version": version, "width": dimensions.x, "height": dimensions.y, "selected": selected, "layers": entries}
	if not checklists.is_empty():
		header.checklists = checklists
	if not preparation.is_empty():
		header.preparation = Preparation.clean(preparation, dimensions)
	if not palette.is_empty():
		header.palette = palette.map(func(color: Color) -> String: return color.to_html())
	if not sprite_preparation.is_empty():
		header.sprite_preparation = sprite_preparation
	if not plan.is_empty():
		header.plan = plan
	if not reference.is_empty():
		header.guide = {"title": reference.title, "x": reference.position.x, "y": reference.position.y, "opacity": reference.opacity, "beside": reference.beside, "visible": reference.visible}
	if version == 4:
		header.asset = asset
		var active_groups := {}
		for layer in layers:
			if not str(layer.group).is_empty() and placements.has(layer.group):
				active_groups[layer.group] = placements[layer.group]
		header.placements = active_groups
	return header


static func _layer_metadata(layer: Dictionary, portable := false) -> Dictionary:
	var metadata := {"name": layer.name, "visible": layer.visible, "opacity": layer.opacity, "locked": layer.locked}
	if Details.valid_id(layer.get("prep_id")):
		metadata.prep_id = layer.prep_id
	if portable:
		metadata.offset = Details.packed(layer.offset)
		metadata.size = Details.packed(layer.image.get_size() if layer.image else Vector2i.ZERO)
		metadata.group = layer.group
	return metadata


func serialize() -> PackedByteArray:
	var entries: Array[Dictionary] = []
	for index in layers.size():
		var layer := layers[index]
		var image := layer_full_image(index)
		if not image:
			image = blank(dimensions)
		var entry := _layer_metadata(layer)
		entry.png = Marshalls.raw_to_base64(image.save_png_to_buffer())
		entries.append(entry)
	return JSON.stringify(_project_header(entries, VERSION)).to_utf8_buffer()


func save_project(file_path: String, construction := {}) -> Error:
	var guide_bytes := 0 if reference.is_empty() else pixel_bytes(reference.image.get_size())
	var portable := not asset.is_empty() or not placements.is_empty()
	var largest := 0
	for layer in layers:
		if layer.image:
			largest = maxi(largest, pixel_bytes(layer.image.get_size()))
			portable = portable or layer_bounds(layer) != Rect2i(Vector2i.ZERO, dimensions)
	if not memory_available(maxi(largest, guide_bytes) * 2):
		return ERR_OUT_OF_MEMORY
	if not portable and not large() and construction.is_empty() and reference.is_empty():
		return write_local(file_path, serialize())
	return write_atomic(file_path, func(file: FileAccess) -> Error:
		var entries: Array[Dictionary] = []
		for layer in layers:
			entries.append(_layer_metadata(layer, portable))
		var has_guide := not reference.is_empty()
		var metadata := _project_header(entries, 4 if portable else (3 if has_guide else 2))
		if not construction.is_empty():
			metadata.construction = construction
		var header := JSON.stringify(metadata, "", true, true).to_utf8_buffer()
		if header.size() > (MAX_PORTABLE_HEADER if portable else MAX_PROJECT_HEADER):
			return ERR_INVALID_DATA
		file.store_buffer((COMPONENT_HEADER if portable else (REFERENCE_HEADER if has_guide else STREAM_HEADER)).to_ascii_buffer())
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
	var portable := signature == COMPONENT_HEADER
	var has_guide := signature == REFERENCE_HEADER
	var streamed := portable or has_guide or signature == STREAM_HEADER
	var length := file.get_length()
	if streamed:
		if portable and length > MAX_PORTABLE_BYTES:
			return {"error": "This reusable artwork file exceeds the size supported by the studio."}
		length = file.get_32()
		if length < 2 or length > (MAX_PORTABLE_HEADER if portable else MAX_PROJECT_HEADER) or file.get_position() + length > file.get_length():
			return {"error": "The drawing file is incomplete or damaged."}
	else:
		file.seek(0)
		if length <= 0 or length > MAX_PROJECT_BYTES:
			return {"error": "The drawing file is empty or too large to open safely."}
	var parser := JSON.new()
	if parser.parse(file.get_buffer(length).get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "This file is not a readable Pixel Art Studio project."}
	var data: Dictionary = parser.data
	if data.get("format") != FORMAT or data.get("version") != (4 if portable else (3 if has_guide else (2 if streamed else VERSION))):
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
	if data.get("sprite_preparation") is Dictionary and data.sprite_preparation.size() <= MAX_LAYERS:
		for id in data.sprite_preparation:
			var note: Variant = data.sprite_preparation[id]
			if Details.valid_id(id) and note is Dictionary:
				var pivot: Variant = note.get("pivot")
				var parent: String = str(note.get("parent", ""))
				doc.sprite_preparation[id] = {"pivot": Details.packed(Details.pair(pivot).clamp(Vector2i.ZERO, size - Vector2i.ONE)) if Details.valid_pair(pivot) else [], "parent": parent if Details.valid_id(parent) else ""}
	doc.checklists = Checklists.clean(data.get("checklists", []))
	doc.preparation = Preparation.clean(data.get("preparation", {}), doc.dimensions)
	if data.get("palette") is Array:
		for color in data.palette.slice(0, 24):
			if color is String and Color.html_is_valid(color):
				doc.palette.append(Color.html(color))
	if portable:
		if not data.get("asset") is Dictionary or not data.get("placements") is Dictionary:
			return {"error": "The reusable artwork details could not be read."}
		doc.asset = Details.clean(data.asset, size)
		doc.placements = Details.clean_groups(data.placements, size)
		if (not data.asset.is_empty() and doc.asset.is_empty()) or doc.placements.size() != data.placements.size():
			return {"error": "The reusable artwork details are damaged or use an unsupported format."}
		has_guide = data.has("guide")
	var resident := 0
	for entry in entries:
		if not entry is Dictionary or not entry.get("name") is String or not entry.get("visible") is bool:
			return {"error": "A project layer is missing its name or visibility."}
		var layer_name: String = entry.name
		if layer_name.strip_edges().is_empty() or layer_name.length() > 80:
			return {"error": "A project layer has an invalid name."}
		var opacity := _saved_opacity(entry.get("opacity", 1.0))
		var locked: bool = entry.get("locked") == true
		var offset := Vector2i.ZERO
		var expected := size
		var group := ""
		if portable:
			if not Details.valid_pair(entry.get("size")) or not Details.valid_pair(entry.get("offset")) or not entry.get("group") is String:
				return {"error": "A reusable artwork layer is missing its position or size."}
			offset = Details.pair(entry.offset)
			expected = Details.pair(entry.size)
			group = entry.group
			if (not group.is_empty() and not doc.placements.has(group)) or (expected != Vector2i.ZERO and (not valid_size(expected) or offset.x < 0 or offset.y < 0 or offset.x > size.x - expected.x or offset.y > size.y - expected.y)):
				return {"error": "A reusable artwork layer is outside the drawing or has a missing piece."}
		var encoded: PackedByteArray
		if streamed:
			if file.get_position() + 4 > file.get_length():
				return {"error": "The drawing file ended before all layers were read."}
			var png_size := file.get_32()
			if png_size > MAX_PNG_BYTES or file.get_position() + png_size > file.get_length():
				return {"error": "A project layer has incomplete or oversized image data."}
			if png_size == 0:
				if portable and expected != Vector2i.ZERO:
					return {"error": "A reusable artwork layer is missing its pixels."}
				doc.layers.append(make_layer(layer_name, null, entry.visible, opacity, locked, Vector2i.ZERO, group))
				if Details.valid_id(entry.get("prep_id")):
					doc.layers[-1].prep_id = entry.prep_id
				continue
			encoded = file.get_buffer(png_size)
		else:
			if not entry.get("png") is String or entry.png.length() > 8 * 1024 * 1024:
				return {"error": "A project layer has an invalid image size."}
			encoded = Marshalls.base64_to_raw(entry.png)
		if expected == Vector2i.ZERO:
			return {"error": "A reusable artwork layer has unexpected image data."}
		resident += pixel_bytes(expected)
		if resident > LAYER_BYTES_LIMIT or not memory_available(pixel_bytes(expected) * 2):
			return {"error": "There is not enough drawing memory to open all the painted layers in this file."}
		var pixels := decode_png(encoded, expected)
		if pixels == null:
			return {"error": "A project layer has an unreadable image or the wrong dimensions."}
		doc.layers.append(make_layer(layer_name, pixels, entry.visible, opacity, locked, offset, group))
		if Details.valid_id(entry.get("prep_id")):
			doc.layers[-1].prep_id = entry.prep_id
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


static func portable_summary(path_value: String) -> Dictionary:
	var file := FileAccess.open(path_value, FileAccess.READ)
	if not file or file.get_length() > MAX_PORTABLE_BYTES or file.get_buffer(COMPONENT_HEADER.length()).get_string_from_ascii() != COMPONENT_HEADER:
		return {}
	var length := file.get_32()
	if length < 2 or length > MAX_PORTABLE_HEADER or file.get_position() + length > file.get_length():
		return {}
	var data: Variant = JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	if not data is Dictionary or data.get("format") != FORMAT or data.get("version") != 4:
		return {}
	if not Details.whole(data.get("width")) or not Details.whole(data.get("height")) or not data.get("asset") is Dictionary:
		return {}
	var extent := Vector2i(int(data.width), int(data.height))
	if not valid_size(extent):
		return {}
	var metadata := Details.clean(data.asset, extent)
	return {"asset": metadata, "size": extent} if not metadata.is_empty() else {}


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
		# Windows can refuse replacement while a thumbnail is reading the
		# destination. Retry only the finished file, never the writer or a
		# provider request. Stop if someone has changed the destination.
		if status == FAILED and OS.get_name() == "Windows" and FileAccess.file_exists(file_path) and FileAccess.file_exists(temporary):
			var previous := FileAccess.get_sha256(file_path)
			for delay in [64, 128]:
				if previous.is_empty():
					break
				OS.delay_msec(delay)
				if not FileAccess.file_exists(temporary) or not FileAccess.file_exists(file_path) or FileAccess.get_sha256(file_path) != previous:
					break
				status = DirAccess.rename_absolute(temporary, file_path)
				if status != FAILED:
					break
	if status != OK:
		DirAccess.remove_absolute(temporary)
	return status


static func _whole_number(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) < 2147483647.0 and float(value) == floorf(float(value))


static func _saved_opacity(value: Variant) -> float:
	return clampf(float(value), 0.0, 1.0) if (value is int or value is float) and is_finite(float(value)) else 1.0
