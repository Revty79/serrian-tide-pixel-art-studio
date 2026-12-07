extends Control

const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const SHAPES := ["Ellipse", "Polygon", "Freeform Shape", "Curve"]
const SELECTION_TOOLS := ["Box Selection", "Freehand Selection", "Color Selection"]
const TILE_SIDE := 512
const ZOOM_STEPS := [0.0625, 0.125, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 10.0, 12.0, 16.0, 20.0, 24.0, 32.0, 48.0, 64.0]

signal cursor_changed(pixel: Vector2i)
signal zoom_changed(zoom: float)
signal pixels_committed
signal color_sampled(color: Color)
signal notice(message: String)
signal selection_changed

var document: Artwork
var tool := "Pencil"
var color := Color("#f2b981")
var brush_size := 1
var repeat_axes := Vector2i.ZERO
var repeat_across_edges := false
var match_opposite_edges := false
var filled_rectangle := false
var grid := false
var zoom := 1.0
var pan := Vector2.ZERO
var selection: Selection
var selection_mode := 0
var selection_tolerance := 0.0
var mirror_x := false
var mirror_y := false
var grid_snap := 1
var shape_points := PackedVector2Array()
var _shape_kind := ""
var _shape_handle := -1
var _selection_texture: ImageTexture
var _guide_texture: ImageTexture
var _known_size := Vector2i.ZERO
var _selection_worker: Thread
var _selection_version := 0
var _selection_job := 0
var _fit := true
var _textures: Array[ImageTexture] = []
var _tiles := {}
var _checker: ImageTexture
var _dots: ImageTexture
var _gesture := ""
var _pan_button := MOUSE_BUTTON_NONE
var _start := Vector2i.ZERO
var _end := Vector2i.ZERO
var _hover := Vector2i(-1, -1)


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	var checker := Artwork.blank(Vector2i(16, 16))
	checker.fill(Color("#262b39"))
	checker.fill_rect(Rect2i(0, 0, 8, 8), Color("#303647"))
	checker.fill_rect(Rect2i(8, 8, 8, 8), Color("#303647"))
	_checker = ImageTexture.create_from_image(checker)
	var dots := Artwork.blank(Vector2i(16, 16))
	dots.set_pixel(0, 0, Color("#242a38"))
	_dots = ImageTexture.create_from_image(dots)
	mouse_exited.connect(_clear_cursor)
	resized.connect(_on_resize)
	set_process(false)


func set_document(value: Artwork) -> void:
	if value != document or (value and value.dimensions != _known_size):
		set_selection(null)
		cancel_shape()
	document = value
	_known_size = document.dimensions if document else Vector2i.ZERO
	_clear_cursor()
	refresh_layers()
	fit()


func refresh_layers() -> void:
	_textures.clear()
	_tiles.clear()
	_guide_texture = null
	if document and not document.reference.is_empty():
		_guide_texture = ImageTexture.create_from_image(document.reference.image)
	if document != null and not document.large():
		for layer in document.layers:
			_textures.append(ImageTexture.create_from_image(layer.image) if layer.image else null)
	queue_redraw()


func _update_drawing_texture() -> void:
	var dirty := document.consume_dirty_area()
	if not dirty.has_area():
		return
	if document.large():
		for point: Vector2i in _tiles.keys():
			if Rect2i(point, Vector2i.ONE * TILE_SIDE).intersects(dirty):
				_tiles.erase(point)
	else:
		var image: Image = document.layers[document.selected].image
		if _textures[document.selected] == null or Vector2i(_textures[document.selected].get_size()) != image.get_size():
			_textures[document.selected] = ImageTexture.create_from_image(image)
		else:
			_textures[document.selected].update(image)
	queue_redraw()


func _draw_large(origin: Vector2, art_rect: Rect2) -> void:
	var visible := art_rect.intersection(Rect2(Vector2.ZERO, size))
	if not visible.has_area():
		return
	var first := Vector2i(((visible.position - origin) / zoom).floor()) / TILE_SIDE
	var last := (Vector2i(((visible.end - origin) / zoom).ceil()) - Vector2i.ONE) / TILE_SIDE
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var offset := Vector2i(x, y) * TILE_SIDE
			var extent := Vector2i.ONE * TILE_SIDE
			extent = extent.min(document.dimensions - offset)
			if not _tiles.has(offset):
				var result := document.composite_region(Rect2i(offset, extent))
				_tiles[offset] = ImageTexture.create_from_image(result) if result.get_used_rect().has_area() else null
			if _tiles[offset]:
				draw_texture_rect(_tiles[offset], Rect2(origin + Vector2(offset) * zoom, Vector2(extent) * zoom), false)


func _on_resize() -> void:
	if _fit:
		fit()


func fit() -> void:
	pan = Vector2.ZERO
	_fit = true
	if document == null:
		queue_redraw()
		return
	var available := (Vector2(size.x * (0.64 if _guide_beside() else 1.0), size.y) - Vector2(80, 68)).max(Vector2.ONE)
	var ratio := minf(available.x / document.dimensions.x, available.y / document.dimensions.y)
	var factor := floorf(ratio) if ratio >= 1.0 else pow(0.5, ceilf(-log(ratio) / log(2.0)))
	zoom = clampf(factor, ZOOM_STEPS[0], ZOOM_STEPS[-1])
	zoom_changed.emit(zoom)
	queue_redraw()


func step_zoom(direction: int, anchor := Vector2(-1, -1)) -> void:
	if document == null or not _gesture.is_empty():
		return
	if anchor == Vector2(-1, -1):
		anchor = size / 2.0
	var next := zoom
	if direction > 0:
		for step in ZOOM_STEPS:
			if step > zoom:
				next = step
				break
	else:
		for index in range(ZOOM_STEPS.size() - 1, -1, -1):
			if ZOOM_STEPS[index] < zoom:
				next = ZOOM_STEPS[index]
				break
	if zoom == next:
		return
	var anchor_pixel := (anchor - _origin()) / zoom
	zoom = next
	pan = anchor - _view_center() - (anchor_pixel - Vector2(document.dimensions) / 2.0) * zoom
	_fit = false
	zoom_changed.emit(zoom)
	_update_cursor(anchor)
	queue_redraw()


func set_tool(value: String) -> void:
	finish_gesture()
	if value != tool:
		cancel_shape()
	tool = value
	mouse_default_cursor_shape = Control.CURSOR_DRAG if tool == "Pan Canvas" else Control.CURSOR_CROSS
	queue_redraw()


func _origin() -> Vector2:
	return (_view_center() - Vector2(document.dimensions) * zoom / 2.0 + pan).round()


func _view_center() -> Vector2:
	return Vector2(size.x * (0.67 if _guide_beside() else 0.5), size.y * 0.5)


func _guide_beside() -> bool:
	return document and not document.reference.is_empty() and document.reference.visible and document.reference.beside


func set_selection(value: Selection) -> void:
	_selection_version += 1
	selection = value if value and value.has_area() else null
	var outline := selection.outline_image() if selection else null
	_selection_texture = ImageTexture.create_from_image(outline) if outline else null
	selection_changed.emit()
	queue_redraw()


func _accept_selection(value: Selection) -> void:
	if selection and selection_mode != 0:
		value = selection.combine(value, selection_mode)
	elif selection_mode == 2:
		return
	set_selection(value)


func reverse_selection() -> void:
	if not selection:
		set_selection(Selection.rectangle(Rect2i(Vector2i.ZERO, document.dimensions)))
	elif document.large():
		_start_selection_work(selection.reverse.bind(document.dimensions), false)
	else:
		set_selection(selection.reverse(document.dimensions))


func _start_selection_work(work: Callable, combine: bool) -> void:
	if _selection_worker:
		notice.emit("Wait for the selected area to finish updating.")
		return
	_selection_worker = Thread.new()
	_selection_job = _selection_version
	if _selection_worker.start(_calculate_selection.bind(work, selection, selection_mode if combine else 0)) != OK:
		_selection_worker = null
		notice.emit("The selection could not start. Try closing another app.")
		return
	notice.emit("Finding the selected pixels…")
	set_process(true)


static func _calculate_selection(work: Callable, prior: Selection, action: int) -> Dictionary:
	var value: Selection = work.call()
	if prior and action != 0:
		value = prior.combine(value, action)
	elif action == 2:
		value = null
	return {"selection": value, "outline": value.outline_image() if value else null}


func _process(_delta: float) -> void:
	if not _selection_worker or _selection_worker.is_alive():
		return
	var result: Dictionary = _selection_worker.wait_to_finish()
	_selection_worker = null
	set_process(false)
	if _selection_job != _selection_version:
		return
	selection = result.selection if result.selection and result.selection.has_area() else null
	_selection_texture = ImageTexture.create_from_image(result.outline) if result.outline else null
	_selection_version += 1
	selection_changed.emit()
	notice.emit("Selected area updated.")
	queue_redraw()


func _exit_tree() -> void:
	if _selection_worker:
		_selection_worker.wait_to_finish()


func _draw_reference(origin: Vector2, art_rect: Rect2) -> void:
	if not _guide_texture or not document.reference.visible:
		return
	var guide := document.reference
	var extent := Vector2(_guide_texture.get_size())
	var ink := Color(1, 1, 1, guide.opacity)
	if guide.beside:
		var room := Vector2(size.x * 0.28, size.y - 72).max(Vector2.ONE)
		var factor := minf(room.x / extent.x, room.y / extent.y)
		var position := Vector2(13, (size.y - extent.y * factor) * 0.5)
		draw_texture_rect(_guide_texture, Rect2(position, extent * factor), false, ink)
		draw_string(ThemeDB.fallback_font, position + Vector2(0, -8), "Drawing reference", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#d7c8de"))
		return
	var destination := Rect2(origin + Vector2(guide.position) * zoom, extent * zoom)
	var visible := destination.intersection(art_rect)
	if visible.has_area():
		draw_texture_rect_region(_guide_texture, visible, Rect2((visible.position - destination.position) / zoom, visible.size / zoom), ink)


func _pixel(position: Vector2) -> Vector2i:
	return Vector2i(((position - _origin()) / zoom).floor())


func _clear_cursor() -> void:
	_hover = Vector2i(-1, -1)
	cursor_changed.emit(_hover)
	queue_redraw()


func _update_cursor(position: Vector2) -> void:
	var point := _pixel(position)
	_hover = point if document.contains(point) else Vector2i(-1, -1)
	cursor_changed.emit(_hover)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#10131c"))
	if _dots:
		draw_texture_rect(_dots, Rect2(Vector2.ZERO, size), true)
	if document == null:
		return
	var origin := _origin()
	var area := Rect2(origin, Vector2(document.dimensions) * zoom)
	draw_rect(area.grow(5), Color("#0c0e15"))
	draw_rect(area.grow(1), Color("#585568"), false)
	if _checker:
		draw_texture_rect(_checker, area, true)
	_draw_reference(origin, area)
	if document.large():
		_draw_large(origin, area)
	else:
		for index in range(_textures.size()):
			if _textures[index] and document.layers[index].visible:
				var layer := document.layers[index]
				var region := Rect2(origin + Vector2(layer.offset) * zoom, _textures[index].get_size() * zoom)
				draw_texture_rect(_textures[index], region, false, Color(1, 1, 1, layer.opacity))
	if grid and zoom >= 4.0:
		_draw_grid(area)
	if _gesture == "Rectangle" or _gesture == "Straight Line":
		_draw_shape_preview(origin)
	if selection:
		var selected_rect := Rect2(origin + Vector2(selection.bounds.position) * zoom, Vector2(selection.bounds.size) * zoom)
		if _selection_texture:
			draw_texture_rect(_selection_texture, selected_rect, false, Color("#77e9ef"))
		else:
			draw_rect(selected_rect, Color(0.35, 0.85, 1, 0.14))
			draw_rect(selected_rect, Color("#78e7f6"), false)
	if _gesture == "Box Selection":
		var box := Selection.drag_box(_start, _end)
		draw_rect(Rect2(origin + Vector2(box.position) * zoom, Vector2(box.size) * zoom), Color("#92e3e8"), false)
	if _gesture == "Freehand Selection" and shape_points.size() > 1:
		draw_polyline(_screen_points(shape_points, origin), Color("#92e3e8"), 2.0)
	if not _shape_kind.is_empty():
		_draw_new_shape(origin)
	if document.contains(_hover) and zoom >= 4.0 and tool != "Pan Canvas":
		var pencil := tool == "Pencil" or tool == "Eraser"
		var extent := brush_size if pencil else 1
		var corner := _hover - Vector2i.ONE * floori((extent - 1) * 0.5)
		var footprint := Rect2i(corner, Vector2i.ONE * extent).intersection(Rect2i(Vector2i.ZERO, document.dimensions))
		var cursor_rect := Rect2(origin + Vector2(footprint.position) * zoom, Vector2(footprint.size) * zoom)
		draw_rect(cursor_rect, Color(0.06, 0.07, 0.1, 0.9), false, 3)
		draw_rect(cursor_rect, Color(1, 1, 1, 0.85), false)


func _draw_grid(area: Rect2) -> void:
	var visible := area.intersection(Rect2(Vector2.ZERO, size))
	if not visible.has_area():
		return
	var first := ((visible.position - area.position) / zoom).ceil()
	var last := ((visible.end - area.position) / zoom).floor()
	var ink := Color(0.08, 0.10, 0.15, 0.4)
	for column in range(int(first.x), int(last.x) + 1):
		var x := area.position.x + column * zoom
		draw_line(Vector2(x, visible.position.y), Vector2(x, visible.end.y), ink)
	for row in range(int(first.y), int(last.y) + 1):
		var y := area.position.y + row * zoom
		draw_line(Vector2(visible.position.x, y), Vector2(visible.end.x, y), ink)


func _draw_shape_preview(origin: Vector2) -> void:
	var preview := color
	preview.a = 0.68
	if _gesture == "Rectangle":
		var top_left := _start.min(_end)
		var extent := _start.max(_end) - top_left + Vector2i.ONE
		var rect := Rect2(origin + Vector2(top_left) * zoom, Vector2(extent) * zoom)
		if filled_rectangle or extent.x == 1 or extent.y == 1:
			draw_rect(rect, preview)
		else:
			draw_rect(rect.grow(-zoom * 0.5), preview, false, zoom)
		return
	var start_center := origin + (Vector2(_start) + Vector2(0.5, 0.5)) * zoom
	var end_center := origin + (Vector2(_end) + Vector2(0.5, 0.5)) * zoom
	if _start == _end:
		draw_rect(Rect2(start_center - Vector2.ONE * zoom * 0.5, Vector2.ONE * zoom), preview)
	else:
		draw_line(start_center, end_center, preview, zoom)


func _gui_input(event: InputEvent) -> void:
	if document == null:
		return
	if event is InputEventMouseButton:
		_handle_button(event)
	elif event is InputEventMouseMotion:
		_update_cursor(event.position)
		if _gesture == "pan":
			pan += event.relative
			_fit = false
			_update_cursor(event.position)
		elif _shape_handle >= 0:
			shape_points[_shape_handle] = Vector2(_snap(_hover if document.contains(_hover) else _pixel(event.position)))
		elif not _gesture.is_empty():
			_extend(_pixel(event.position))
		queue_redraw()


func _handle_button(event: InputEventMouseButton) -> void:
	if not event.pressed:
		_shape_handle = -1
		if (_gesture == "pan" and event.button_index == _pan_button) or (_gesture != "pan" and event.button_index == MOUSE_BUTTON_LEFT):
			if _gesture != "pan" and not _gesture.is_empty():
				_extend(_pixel(event.position))
			finish_gesture()
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
		accept_event()
		return
	if not _gesture.is_empty():
		return
	grab_focus()
	var wants_pan := event.button_index == MOUSE_BUTTON_LEFT and (tool == "Pan Canvas" or Input.is_physical_key_pressed(KEY_SPACE))
	if wants_pan or event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
		_gesture = "pan"
		_pan_button = event.button_index
		accept_event()
		return
	var point := _pixel(event.position)
	if event.button_index != MOUSE_BUTTON_LEFT or not document.contains(point):
		return
	accept_event()
	if _selection_worker:
		notice.emit("Wait for the selected area to finish updating.")
		return
	if tool == "Color Picker":
		_pick_color(point)
		return
	if tool == "Color Selection":
		if document.large() and not Artwork.memory_available(Artwork.pixel_bytes(document.dimensions) * 2):
			notice.emit("There is not enough room to pick connected colors on this layer. Try a box or freehand selection.")
			return
		var image := document.layer_full_image(document.selected)
		if image and document.large():
			_start_selection_work(Selection.connected.bind(image.duplicate(), point, selection_tolerance), true)
			return
		var next: Selection = Selection.connected(image, point, selection_tolerance) if image else Selection.rectangle(Rect2i(Vector2i.ZERO, document.dimensions))
		_accept_selection(next)
		return
	if tool in SELECTION_TOOLS or tool in SHAPES:
		_begin_shape_or_selection(point, event.double_click)
		return
	point = _snap(point)
	if not document.begin_pixels(selection):
		notice.emit(document.edit_problem)
		return
	if tool == "Bucket Fill":
		document.fill(point, color)
		_update_drawing_texture()
		if document.finish_pixels():
			pixels_committed.emit()
		elif not document.edit_problem.is_empty():
			notice.emit(document.edit_problem)
		return
	_gesture = tool
	_start = point
	_end = point
	if tool == "Pencil" or tool == "Eraser":
		_extend(point)


func _pick_color(point: Vector2i) -> void:
	var sample := document.sample_color(point)
	if sample.a > 0:
		color_sampled.emit(sample)
	else:
		notice.emit("That pixel is transparent. Choose a painted pixel to sample a color.")


func _extend(point: Vector2i) -> void:
	if repeat_across_edges and _gesture in ["Pencil", "Eraser"] and repeat_axes != Vector2i.ZERO:
		var margin := repeat_axes * mini(32, brush_size + 8)
		point = point.clamp(-margin, document.dimensions - Vector2i.ONE + margin)
	else:
		point = point.clamp(Vector2i.ZERO, document.dimensions - Vector2i.ONE)
	if _gesture not in SELECTION_TOOLS and not (repeat_across_edges and _gesture in ["Pencil", "Eraser"]):
		point = _snap(point)
	if _gesture in ["Freehand Selection", "Freeform Shape"] and shape_points.size() < 2048 and Vector2(point) != shape_points[-1]:
		shape_points.append(Vector2(point))
	if _gesture == "Ellipse":
		shape_points[1] = Vector2(point)
	if _gesture == "Pencil" or _gesture == "Eraser":
		var ink := Color(0, 0, 0, 0) if _gesture == "Eraser" else color
		_paint_mirrored_line(_end, point, ink)
		_update_drawing_texture()
	_end = point
	queue_redraw()


func finish_gesture() -> void:
	if _gesture.is_empty():
		return
	var gesture := _gesture
	_gesture = ""
	if gesture == "pan":
		return
	if gesture == "Box Selection" or gesture == "Freehand Selection":
		if document.large() and (gesture == "Freehand Selection" or selection_mode != 0):
			var work := Selection.rectangle.bind(Selection.drag_box(_start, _end)) if gesture == "Box Selection" else Selection.polygon.bind(shape_points.duplicate(), Rect2i(Vector2i.ZERO, document.dimensions))
			shape_points.clear()
			_start_selection_work(work, true)
			return
		var next: Selection = Selection.rectangle(Selection.drag_box(_start, _end)) if gesture == "Box Selection" else Selection.polygon(shape_points, Rect2i(Vector2i.ZERO, document.dimensions))
		shape_points.clear()
		_accept_selection(next)
		return
	if gesture in SHAPES:
		queue_redraw()
		return
	if gesture == "Straight Line":
		_paint_mirrored_line(_start, _end, color)
	elif gesture == "Rectangle":
		for axes in _mirrors():
			document.paint_rectangle(_mirrored(_start, axes), _mirrored(_end, axes), color, filled_rectangle, brush_size)
	_update_drawing_texture()
	if document.finish_pixels():
		pixels_committed.emit()
	queue_redraw()


func _snap(point: Vector2i) -> Vector2i:
	if grid_snap > 1:
		point = Vector2i((Vector2(point) / grid_snap).round()) * grid_snap
	return point.clamp(Vector2i.ZERO, document.dimensions - Vector2i.ONE)


func _mirrors() -> Array[Vector2i]:
	var result: Array[Vector2i] = [Vector2i.ZERO]
	if mirror_x:
		result.append(Vector2i(1, 0))
	if mirror_y:
		result.append(Vector2i(0, 1))
	if mirror_x and mirror_y:
		result.append(Vector2i.ONE)
	return result


func _mirrored(point: Vector2i, axes: Vector2i) -> Vector2i:
	return Vector2i(document.dimensions.x - 1 - point.x if axes.x else point.x, document.dimensions.y - 1 - point.y if axes.y else point.y)


func _paint_mirrored_line(from: Vector2i, to: Vector2i, ink: Color) -> void:
	for axes in _mirrors():
		document.paint_line(_mirrored(from, axes), _mirrored(to, axes), ink, brush_size, repeat_axes if repeat_across_edges or match_opposite_edges else Vector2i.ZERO, match_opposite_edges, repeat_across_edges)


func _begin_shape_or_selection(point: Vector2i, double_click: bool) -> void:
	if tool in SELECTION_TOOLS:
		_gesture = tool
		_start = point
		_end = point
		shape_points = PackedVector2Array([Vector2(point)])
		return
	point = _snap(point)
	if _shape_kind == tool and not double_click and zoom >= 2:
		for index in shape_points.size():
			if shape_points[index].distance_to(Vector2(point)) * zoom <= 6.0:
				_shape_handle = index
				return
	var continued := _shape_kind == tool
	_shape_kind = tool
	if tool in ["Ellipse", "Freeform Shape"]:
		shape_points = PackedVector2Array([Vector2(point)])
		if tool == "Ellipse":
			shape_points.append(Vector2(point))
		_gesture = tool
	elif double_click and continued:
		apply_shape()
	elif shape_points.size() < 128:
		shape_points.append(Vector2(point))
	notice.emit("Drag a point to adjust the preview. Choose Apply shape when it looks right.")
	queue_redraw()


func _shape_path() -> PackedVector2Array:
	var path := PackedVector2Array()
	if _shape_kind == "Ellipse" and shape_points.size() == 2:
		var box := Selection.drag_box(Vector2i(shape_points[0]), Vector2i(shape_points[1]))
		var radius := Vector2(box.size) * 0.5
		var center := Vector2(box.position) + radius - Vector2(0.5, 0.5)
		var steps := clampi(ceili(radius.length() * 2), 24, 512)
		for index in steps:
			var angle := TAU * index / steps
			path.append(center + Vector2(cos(angle), sin(angle)) * radius)
	elif _shape_kind == "Curve" and shape_points.size() > 1:
		var curve := Curve2D.new()
		curve.bake_interval = 2.0
		for index in shape_points.size():
			var tangent := (shape_points[mini(index + 1, shape_points.size() - 1)] - shape_points[maxi(index - 1, 0)]) / 6.0
			curve.add_point(shape_points[index], -tangent, tangent)
		path = curve.get_baked_points()
	else:
		path = shape_points.duplicate()
	return path


func _screen_points(points: PackedVector2Array, origin: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(origin + (point + Vector2(0.5, 0.5)) * zoom)
	return result


func _path_for_axes(path: PackedVector2Array, axes: Vector2i) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in path:
		result.append(Vector2(document.dimensions.x - 1 - point.x if axes.x else point.x, document.dimensions.y - 1 - point.y if axes.y else point.y))
	return result


func _draw_new_shape(origin: Vector2) -> void:
	var path := _shape_path()
	var closed := _shape_kind != "Curve"
	var ink := Color(color, 0.66)
	for axes in _mirrors():
		var points := _screen_points(_path_for_axes(path, axes), origin)
		if closed and filled_rectangle and points.size() >= 3:
			if Geometry2D.triangulate_polygon(points).size() > 0:
				draw_colored_polygon(points, ink)
		elif points.size() > 1:
			if closed and points.size() > 2:
				points.append(points[0])
			draw_polyline(points, ink, maxf(1.0, zoom * brush_size))
	if _shape_kind != "Freeform Shape":
		for point in _screen_points(shape_points, origin):
			draw_circle(point, 4.0, Color("#97e9eb"))


func apply_shape() -> void:
	var path := _shape_path()
	var closed := _shape_kind != "Curve"
	if path.size() < (3 if closed else 2):
		notice.emit("Add more points before applying this shape.")
		return
	if not document.begin_pixels(selection):
		notice.emit(document.edit_problem)
		return
	for axes in _mirrors():
		var points := _path_for_axes(path, axes)
		if closed and filled_rectangle:
			for index in points.size():
				points[index] += Vector2(0.5, 0.5)
			var coverage: Selection = Selection.polygon(points, Rect2i(Vector2i.ZERO, document.dimensions))
			document.paint_coverage(coverage, color)
		else:
			if closed:
				points.append(points[0])
			for index in range(1, points.size()):
				document.paint_line(Vector2i(points[index - 1].round()), Vector2i(points[index].round()), color, brush_size)
	_update_drawing_texture()
	if document.finish_pixels():
		pixels_committed.emit()
	cancel_shape()


func cancel_shape() -> void:
	_shape_kind = ""
	_shape_handle = -1
	shape_points.clear()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		finish_gesture()
