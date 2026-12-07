extends Control

const Artwork = preload("res://src/artwork.gd")
const TILE_SIDE := 512
const ZOOM_STEPS := [0.0625, 0.125, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 10.0, 12.0, 16.0, 20.0, 24.0, 32.0, 48.0, 64.0]

signal cursor_changed(pixel: Vector2i)
signal zoom_changed(zoom: float)
signal pixels_committed
signal color_sampled(color: Color)
signal notice(message: String)

var document: Artwork
var tool := "Pencil"
var color := Color("#f2b981")
var brush_size := 1
var filled_rectangle := false
var grid := false
var zoom := 1.0
var pan := Vector2.ZERO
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


func set_document(value: Artwork) -> void:
	document = value
	_clear_cursor()
	refresh_layers()
	fit()


func refresh_layers() -> void:
	_textures.clear()
	_tiles.clear()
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
		if _textures[document.selected] == null:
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
	var available := (size - Vector2(80, 68)).max(Vector2.ONE)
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
	pan = anchor - size / 2.0 - (anchor_pixel - Vector2(document.dimensions) / 2.0) * zoom
	_fit = false
	zoom_changed.emit(zoom)
	_update_cursor(anchor)
	queue_redraw()


func set_tool(value: String) -> void:
	finish_gesture()
	tool = value
	mouse_default_cursor_shape = Control.CURSOR_DRAG if tool == "Pan Canvas" else Control.CURSOR_CROSS
	queue_redraw()


func _origin() -> Vector2:
	return ((size - Vector2(document.dimensions) * zoom) / 2.0 + pan).round()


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
	if document.large():
		_draw_large(origin, area)
	else:
		for index in range(_textures.size()):
			if _textures[index] and document.layers[index].visible:
				draw_texture_rect(_textures[index], area, false)
	if grid and zoom >= 4.0:
		_draw_grid(area)
	if _gesture == "Rectangle" or _gesture == "Straight Line":
		_draw_shape_preview(origin)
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
		elif not _gesture.is_empty():
			_extend(_pixel(event.position))
		queue_redraw()


func _handle_button(event: InputEventMouseButton) -> void:
	if not event.pressed:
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
	if tool == "Color Picker":
		_pick_color(point)
		return
	if not document.begin_pixels():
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
	point = point.clamp(Vector2i.ZERO, document.dimensions - Vector2i.ONE)
	if _gesture == "Pencil" or _gesture == "Eraser":
		var ink := Color(0, 0, 0, 0) if _gesture == "Eraser" else color
		document.paint_line(_end, point, ink, brush_size)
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
	if gesture == "Straight Line":
		document.paint_line(_start, _end, color)
	elif gesture == "Rectangle":
		document.paint_rectangle(_start, _end, color, filled_rectangle)
	_update_drawing_texture()
	if document.finish_pixels():
		pixels_committed.emit()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		finish_gesture()
