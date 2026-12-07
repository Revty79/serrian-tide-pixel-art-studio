extends RefCounted

const Project = preload("res://src/animation_project.gd")
const Art = preload("res://src/animation_art.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")


static func pose_at(movement: Dictionary, index: int, id: String, info: Dictionary, extent: Vector2i) -> Dictionary:
	var frames: Array = movement.frames
	var fallback := Project.default_pose(info, extent)
	var first := index
	while first >= 0 and not frames[first].poses.has(id):
		first -= 1
	var last := index + 1
	while last < frames.size() and not frames[last].poses.has(id):
		last += 1
	var pose: Dictionary = frames[first].poses[id] if first >= 0 else fallback
	if first == index or last >= frames.size():
		return pose.duplicate()
	first = maxi(first, 0)
	var elapsed := 0
	var duration := 0
	for i in range(first, last):
		duration += frames[i].ms
		if i < index:
			elapsed += frames[i].ms
	var ratio := float(elapsed) / maxf(1.0, duration)
	match int(pose.ease):
		1: ratio *= ratio
		2: ratio = 1.0 - (1.0 - ratio) * (1.0 - ratio)
		3: ratio = ratio * ratio * (3 - 2 * ratio)
		4: ratio = 0.0
	var target: Dictionary = frames[last].poses[id]
	var result := pose.duplicate()
	for key in ["x", "y", "angle", "width", "height", "opacity"]:
		result[key] = lerpf(pose[key], target[key], ratio)
	var pivot := Vector2(Details.pair(pose.pivot)).lerp(Vector2(Details.pair(target.pivot)), ratio)
	result.pivot = Details.packed(Vector2i(pivot.round()))
	return result


static func _local(pose: Dictionary) -> Transform2D:
	var pivot := Vector2(Details.pair(pose.pivot)) + Vector2(0.5, 0.5)
	var factor := Vector2(pose.width * (-1.0 if pose.flip_x else 1.0), pose.height * (-1.0 if pose.flip_y else 1.0))
	var move := Transform2D(deg_to_rad(pose.angle), factor, 0.0, Vector2.ZERO)
	move.origin = pivot + Vector2(pose.x, pose.y) - move.basis_xform(pivot)
	return move


static func states(movement: Dictionary, index: int, extent: Vector2i, draft := {}) -> Dictionary:
	var sheet: Art = movement.frames[index].art
	var result := {}
	for id in sheet.pieces:
		var pose: Dictionary = draft[id] if draft.has(id) else pose_at(movement, index, id, sheet.pieces[id], extent)
		result[id] = {"pose": pose, "local": _local(pose)}
	for id in result:
		_follow(id, result, movement.links)
	return result


static func _follow(id: String, all: Dictionary, links: Dictionary) -> Transform2D:
	var state: Dictionary = all[id]
	if state.has("world"):
		return state.world
	var parent: String = links.get(id, "")
	state.world = state.local
	if all.has(parent):
		state.world = _follow(parent, all, links) * state.local
	return state.world


static func _layer_order(drawing: Artwork, states_value: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in drawing.layers.size():
		var layer := drawing.layers[index]
		var info: Dictionary = states_value.get(layer.group, {})
		var order := 0 if info.is_empty() else int(info.pose.order)
		result.append({"layer": layer, "state": info, "order": index + order, "index": index})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.order < b.order if a.order != b.order else a.index < b.index)
	return result


static func bounds(area: Rect2i, transform: Transform2D) -> Rect2i:
	var first := Vector2(area.position)
	var end := Vector2(area.end)
	var projected := Rect2(transform * first, Vector2.ZERO)
	for point in [Vector2(end.x, first.y), end, Vector2(first.x, end.y)]:
		projected = projected.expand(transform * point)
	var origin := Vector2i(projected.position.floor())
	return Rect2i(origin, Vector2i(projected.end.ceil()) - origin)


static func picture(movement: Dictionary, index: int, extent: Vector2i, max_preview := 0, draft := {}) -> Image:
	if max_preview > 0 and maxi(extent.x, extent.y) > max_preview:
		return _sample(movement, index, extent, max_preview, draft)
	if not Artwork.memory_available(Artwork.pixel_bytes(extent) * 2):
		return null
	var drawing := editable(movement, index, extent, draft, false)
	return drawing.composite() if drawing else null


static func editable(movement: Dictionary, index: int, extent: Vector2i, draft := {}, include_guide := true) -> Artwork:
	var art: Art = movement.frames[index].art
	var drawing := art.restore(extent, include_guide)
	if not drawing:
		return null
	var movement_states := states(movement, index, extent, draft)
	var arranged := _layer_order(drawing, movement_states)
	var next: Array[Dictionary] = []
	var resident := 0
	for row in arranged:
		var layer: Dictionary = row.layer
		var motion: Dictionary = row.state
		var world: Transform2D = motion.get("world", Transform2D.IDENTITY)
		var opacity := float(layer.opacity)
		var visible: bool = layer.visible
		if not motion.is_empty():
			opacity *= motion.pose.opacity
			visible = visible and motion.pose.visible
		var item := layer.duplicate()
		if layer.image and world != Transform2D.IDENTITY:
			var area := bounds(Artwork.layer_bounds(layer), world).intersection(Rect2i(Vector2i.ZERO, extent))
			var extra := Artwork.pixel_bytes(area.size)
			if resident + extra > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(extra * 2):
				return null
			item.image = _raster(layer, world, area) if area.has_area() else null
			item.offset = area.position if item.image else Vector2i.ZERO
		item.opacity = opacity
		item.visible = visible
		resident += Artwork.pixel_bytes(Artwork.layer_bounds(item).size)
		if resident > Artwork.LAYER_BYTES_LIMIT:
			return null
		next.append(item)
	drawing.layers = next
	for id in movement_states:
		var world: Transform2D = movement_states[id].world
		var notes: Dictionary = drawing.placements[id]
		var points: Array[Dictionary] = []
		for mark in notes.get("points", []):
			var from := Vector2(Details.pair(mark.pixel)) + Vector2(0.5, 0.5)
			var at := Vector2i((world * from).floor())
			if not drawing.contains(at):
				continue
			var point: Dictionary = mark.duplicate()
			point.pixel = Details.packed(at)
			point.direction = rad_to_deg(world.basis_xform(Vector2.from_angle(deg_to_rad(mark.direction))).angle())
			points.append(point)
		var pivot := Vector2(Details.pair(movement_states[id].pose.pivot)) + Vector2(0.5, 0.5)
		notes.pivot = Details.packed(Vector2i((world * pivot).floor()).clamp(Vector2i.ZERO, extent - Vector2i.ONE))
		notes.points = points
	return drawing


static func _raster(layer: Dictionary, world: Transform2D, area: Rect2i) -> Image:
	var source: Image = layer.image
	var result := Artwork.blank(area.size)
	var offset: Vector2i = layer.offset
	if world.x == Vector2.RIGHT and world.y == Vector2.DOWN and world.origin.is_equal_approx(world.origin.round()):
		result.blit_rect(source, Rect2i(area.position - offset - Vector2i(world.origin), area.size), Vector2i.ZERO)
		return result
	var inverse := world.affine_inverse()
	var target := Rect2i(offset, source.get_size())
	for y in range(area.position.y, area.end.y):
		var from := inverse * (Vector2(area.position.x, y) + Vector2(0.5, 0.5))
		for x in range(area.position.x, area.end.x):
			var sample := Vector2i(from.floor())
			if target.has_point(sample):
				result.set_pixel(x - area.position.x, y - area.position.y, source.get_pixelv(sample - offset))
			from += inverse.x
	return result


static func _sample(movement: Dictionary, index: int, extent: Vector2i, side: int, draft: Dictionary) -> Image:
	var art: Art = movement.frames[index].art
	var drawing := art.restore(extent, false)
	if not drawing:
		return null
	var view := Vector2i((Vector2(extent) * (float(side) / maxi(extent.x, extent.y))).round()).max(Vector2i.ONE)
	var result := Artwork.blank(view)
	var movement_states := states(movement, index, extent, draft)
	var pane := Rect2i(Vector2i.ZERO, view)
	var fit := Vector2(view) / Vector2(extent)
	for row in _layer_order(drawing, movement_states):
		var layer: Dictionary = row.layer
		var motion: Dictionary = row.state
		if not layer.visible or not layer.image or layer.opacity <= 0.0 or (not motion.is_empty() and not motion.pose.visible):
			continue
		var world: Transform2D = motion.get("world", Transform2D.IDENTITY)
		var opacity: float = layer.opacity * (1.0 if motion.is_empty() else motion.pose.opacity)
		var area := Artwork.layer_bounds(layer)
		var coverage := bounds(area, world)
		var first := Vector2i((Vector2(coverage.position) * fit).floor())
		var end := Vector2i((Vector2(coverage.end) * fit).ceil())
		var affected := Rect2i(first, end - first).intersection(pane)
		var inverse := world.affine_inverse()
		var source: Image = layer.image
		for y in range(affected.position.y, affected.end.y):
			for x in range(affected.position.x, affected.end.x):
				var at := Vector2i((inverse * ((Vector2(x, y) + Vector2(0.5, 0.5)) / fit)).floor())
				if area.has_point(at):
					var color := source.get_pixelv(at - area.position)
					color.a *= opacity
					result.set_pixel(x, y, result.get_pixel(x, y).blend(color))
	return result
