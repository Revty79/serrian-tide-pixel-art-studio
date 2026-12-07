extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Files = preload("res://src/animation_files.gd")
const Art = preload("res://src/animation_art.gd")
const Components = preload("res://src/component_art.gd")
const VIEW_LIMIT := 420


static func sample(drawing: Artwork, side := VIEW_LIMIT) -> Image:
	if not drawing:
		return null
	if drawing.large():
		return Components.thumbnail(drawing, side)
	if not Artwork.memory_available(Artwork.pixel_bytes(drawing.dimensions) * 2):
		return null
	return fit_image(drawing.composite(), side)


static func fit_image(image: Image, side: int) -> Image:
	var extent := image.get_size()
	var ratio := minf(1.0, float(side) / maxi(extent.x, extent.y))
	var target := (Vector2(extent) * ratio).round().clamp(Vector2.ONE, Vector2.ONE * side)
	if Vector2i(target) != extent:
		image.resize(int(target.x), int(target.y), Image.INTERPOLATE_NEAREST)
	return image


static func slice(drawing: Artwork, area: Rect2i, include_reference := false) -> Artwork:
	if not area.has_area() or not Rect2i(Vector2i.ZERO, drawing.dimensions).encloses(area):
		return null
	var result := Artwork.new(area.size)
	result.layers.clear()
	var needed := 0
	for layer in drawing.layers:
		var ink := Artwork.layer_ink_bounds(layer).intersection(area)
		needed += Artwork.pixel_bytes(ink.size)
	if needed > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(needed * 2):
		return null
	var used := {}
	for layer in drawing.layers:
		var ink := Artwork.layer_ink_bounds(layer).intersection(area)
		var image := Artwork.layer_region(layer, ink) if ink.has_area() else null
		var group: String = layer.group
		if not group.is_empty() and image:
			used[group] = true
		result.layers.append(Artwork.make_layer(layer.name, image, layer.visible, layer.opacity, layer.locked, ink.position - area.position if image else Vector2i.ZERO, group if image else ""))
	for id in used:
		var notes: Dictionary = drawing.placements.get(id, {}).duplicate(true)
		if notes.is_empty():
			continue
		_rebase_notes(notes, area)
		notes.position = Details.packed(Details.pair(notes.get("position")) - area.position)
		if not used.has(notes.get("attached_to", "")):
			notes.attached_to = ""
		result.placements[id] = notes
	result.asset = drawing.asset.duplicate(true)
	if not result.asset.is_empty():
		_rebase_notes(result.asset, area)
	if include_reference and not drawing.reference.is_empty():
		result.reference = drawing.reference.duplicate()
		result.reference.position -= area.position
	result.selected = drawing.selected
	return result


static func _rebase_notes(notes: Dictionary, area: Rect2i) -> void:
	notes.pivot = Details.packed((Details.pair(notes.get("pivot")) - area.position).clamp(Vector2i.ZERO, area.size - Vector2i.ONE))
	var kept: Array = []
	for point in notes.get("points", []):
		var at := Details.pair(point.get("pixel"))
		if area.has_point(at):
			point.pixel = Details.packed(at - area.position)
			kept.append(point)
	notes.points = kept


static func split_grid(extent: Vector2i, across: int, down: int) -> Array[Rect2i]:
	var result: Array[Rect2i] = []
	if across < 1 or down < 1 or across > extent.x or down > extent.y or across * down > 64:
		return result
	for y in down:
		for x in across:
			var at := Vector2i(x * extent.x / across, y * extent.y / down)
			var end := Vector2i((x + 1) * extent.x / across, (y + 1) * extent.y / down)
			result.append(Rect2i(at, end - at))
	return result


static func wrap_image(source: Image, shift: Vector2i) -> Image:
	var extent := source.get_size()
	var delta := Vector2i(posmod(shift.x, extent.x), posmod(shift.y, extent.y))
	var x_spans := [Vector2i(0, extent.x - delta.x), Vector2i(extent.x - delta.x, delta.x)]
	var y_spans := [Vector2i(0, extent.y - delta.y), Vector2i(extent.y - delta.y, delta.y)]
	var result := Artwork.blank(extent)
	for ys in y_spans:
		for xs in x_spans:
			if xs.y > 0 and ys.y > 0:
				var start := Vector2i(xs.x, ys.x)
				var at := Vector2i(posmod(start.x + delta.x, extent.x), posmod(start.y + delta.y, extent.y))
				result.blit_rect(source, Rect2i(start, Vector2i(xs.y, ys.y)), at)
	return result


static func edge_marks(drawing: Artwork, horizontal: bool) -> PackedInt32Array:
	var size := drawing.dimensions
	var strip := Vector2i(1, size.y) if horizontal else Vector2i(size.x, 1)
	var border := size - strip
	return compare_strips(drawing.composite_region(Rect2i(Vector2i.ZERO, strip)), drawing.composite_region(Rect2i(border, strip)))


static func compare_strips(first: Image, second: Image) -> PackedInt32Array:
	var changed := PackedInt32Array()
	if not first or not second:
		return changed
	var vertical := first.get_width() == 1 and second.get_width() == 1
	var length := maxi(first.get_height(), second.get_height()) if vertical else maxi(first.get_width(), second.get_width())
	for index in length:
		var a := index * (first.get_height() if vertical else first.get_width()) / length
		var b := index * (second.get_height() if vertical else second.get_width()) / length
		var left := first.get_pixel(0, a) if vertical else first.get_pixel(a, 0)
		var right := second.get_pixel(0, b) if vertical else second.get_pixel(b, 0)
		var delta := absf(left.a - right.a) + absf(left.r * left.a - right.r * right.a) + absf(left.g * left.a - right.g * right.a) + absf(left.b * left.a - right.b * right.a)
		if delta > 0.16:
			changed.append(index)
	return changed


static func valid_borders(extent: Vector2i, borders: Array) -> bool:
	return borders.size() == 4 and borders.all(Details.whole) and borders.all(func(n: Variant) -> bool: return n >= 0 and n <= Artwork.MAX_SIDE) and borders[0] + borders[2] < extent.x and borders[1] + borders[3] < extent.y


static func panel_picture(source: Image, target: Vector2i, borders: Array, repeat_edges: bool, repeat_center: bool) -> Image:
	if not source or not Artwork.valid_size(target) or not valid_borders(source.get_size(), borders) or not valid_borders(target, borders):
		return null
	if not Artwork.memory_available(Artwork.pixel_bytes(target) * 4):
		return null
	var x := [0, int(borders[0]), source.get_width() - int(borders[2]), source.get_width()]
	var y := [0, int(borders[1]), source.get_height() - int(borders[3]), source.get_height()]
	var tx := [0, x[1], target.x - int(borders[2]), target.x]
	var ty := [0, y[1], target.y - int(borders[3]), target.y]
	var result := Artwork.blank(target)
	for row in 3:
		for col in 3:
			var area := Rect2i(x[col], y[row], x[col + 1] - x[col], y[row + 1] - y[row])
			var to := Rect2i(tx[col], ty[row], tx[col + 1] - tx[col], ty[row + 1] - ty[row])
			if not area.has_area() or not to.has_area():
				continue
			var repeat_this := repeat_center if col == 1 and row == 1 else repeat_edges
			var repeat_x := repeat_this and col == 1
			var repeat_y := repeat_this and row == 1
			var part := source.get_region(area)
			var rendered := Vector2i(mini(area.size.x, to.size.x) if repeat_x else to.size.x, mini(area.size.y, to.size.y) if repeat_y else to.size.y)
			var scale := Vector2i(area.size.x if repeat_x else rendered.x, area.size.y if repeat_y else rendered.y)
			if scale != area.size:
				part.resize(scale.x, scale.y, Image.INTERPOLATE_NEAREST)
			_fill_panel_region(result, part, to, rendered)
	return result


static func _fill_panel_region(result: Image, part: Image, to: Rect2i, seed: Vector2i) -> void:
	# Double the completed span on each pass. This keeps one-pixel repeating
	# stripes on a large panel from issuing thousands of single-pixel copies.
	result.blit_rect(part, Rect2i(Vector2i.ZERO, seed), to.position)
	var filled := seed.x
	while filled < to.size.x:
		var chunk := Vector2i(mini(filled, to.size.x - filled), seed.y)
		var previous := result.get_region(Rect2i(to.position, chunk))
		result.blit_rect(previous, Rect2i(Vector2i.ZERO, chunk), to.position + Vector2i(filled, 0))
		filled += chunk.x
	filled = seed.y
	while filled < to.size.y:
		var chunk := Vector2i(to.size.x, mini(filled, to.size.y - filled))
		var previous := result.get_region(Rect2i(to.position, chunk))
		result.blit_rect(previous, Rect2i(Vector2i.ZERO, chunk), to.position + Vector2i(0, filled))
		filled += chunk.y


static func sheet_page(rows: Array, extent: Vector2i, plan: Dictionary, page: int) -> Dictionary:
	var count := mini(rows.size() - page * plan.per_page, plan.per_page)
	if count <= 0:
		return {"error": "Add a tile before exporting the sheet."}
	var columns: int = mini(plan.columns, count)
	var down := ceili(float(count) / plan.columns)
	var size := Vector2i(columns, down) * (extent + Vector2i.ONE * int(plan.gap)) + Vector2i.ONE * (int(plan.padding) * 2 - int(plan.gap))
	if not Artwork.valid_size(size) or not Artwork.memory_available(Artwork.pixel_bytes(size) * 3 + Artwork.pixel_bytes(extent) * 3):
		return {"error": "Use fewer columns or a smaller tile size to fit this sheet in memory."}
	var sheet := Artwork.blank(size)
	var placements: Array[Dictionary] = []
	for index in count:
		var item: Dictionary = rows[page * plan.per_page + index]
		var source: Art = item.art
		var drawing := source.restore(extent, false)
		if not drawing:
			return {"error": "One tile could not be rendered."}
		var at := Vector2i(index % plan.columns, index / plan.columns) * (extent + Vector2i.ONE * int(plan.gap)) + Vector2i.ONE * int(plan.padding)
		sheet.blit_rect(drawing.composite(), Rect2i(Vector2i.ZERO, extent), at)
		placements.append({"name": item.name, "tag": item.tag, "description": item.description, "edges": item.edges, "rect": packed_rect(Rect2i(at, extent)), "sheet": page})
	return {"image": sheet, "records": placements}


static func packed_rect(rect: Rect2i) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
