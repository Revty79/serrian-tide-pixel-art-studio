extends Control

signal selection_changed(area: Rect2i)
signal pixel_picked(color: Color)
signal point_picked(point: Vector2i)
signal camera_moved(scale: float, center: Vector2)
signal contour_changed(points: PackedVector2Array)

var allow_selection := false
var pick_color := false
var inspectable := false
var freehand := false
var backdrop := Color.TRANSPARENT
var scenery: ImageTexture
var comparison: ImageTexture
var ground := -1
var anchor := Vector2i(-1, -1)
var crop_guide := Rect2i()
var marks := {}
var lines: Array[Vector2i] = []
var _contour := PackedVector2Array()
var selection := Rect2i()
var _dimensions := Vector2i.ZERO
var _source: Image
var _picture: ImageTexture
var _checker: ImageTexture
var _dragging := false
var _panning := false
var _first := Vector2i.ZERO
var _scale := 0.0
var _center := Vector2(0.5, 0.5)
var _tile: ImageTexture
var _tile_region := Rect2i()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	var pattern := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	pattern.fill(Color("#262b39"))
	pattern.fill_rect(Rect2i(0, 0, 8, 8), Color("#303647"))
	pattern.fill_rect(Rect2i(8, 8, 8, 8), Color("#303647"))
	_checker = ImageTexture.create_from_image(pattern)
	resized.connect(queue_redraw)


func show_picture(image: Image) -> void:
	if image == _source and _picture:
		return
	_source = image
	_dimensions = image.get_size() if image else Vector2i.ZERO
	_picture = null
	_tile = null
	_tile_region = Rect2i()
	if image:
		var limit := Vector2i(900, 900)
		if _dimensions.x > limit.x or _dimensions.y > limit.y:
			var ratio := minf(float(limit.x) / _dimensions.x, float(limit.y) / _dimensions.y)
			var small: Image = image.duplicate()
			var scaled := Vector2i((Vector2(_dimensions) * ratio).round()).max(Vector2i.ONE)
			small.resize(scaled.x, scaled.y, Image.INTERPOLATE_NEAREST)
			_picture = ImageTexture.create_from_image(small)
		else:
			_picture = ImageTexture.create_from_image(image)
	queue_redraw()


func camera(scale: float, center: Vector2) -> void:
	_scale = scale
	_center = center.clamp(Vector2.ZERO, Vector2.ONE)
	queue_redraw()


func fit_scale() -> float:
	if _dimensions == Vector2i.ZERO:
		return INF
	var room := (size - Vector2(12, 12)).max(Vector2.ONE)
	var fit := minf(room.x / _dimensions.x, room.y / _dimensions.y)
	return floorf(fit) if fit >= 1.0 else fit


func reduced_view() -> bool:
	if not _picture or Vector2i(_picture.get_size()) == _dimensions:
		return false
	var detail := _picture_area()
	return not inspectable or not _visible_pixels(detail).has_area()


func clear_selection() -> void:
	_dragging = false
	selection = Rect2i()
	_contour.clear()
	selection_changed.emit(selection)
	queue_redraw()


func _picture_area() -> Rect2:
	if _dimensions == Vector2i.ZERO:
		return Rect2()
	var scale := _scale if inspectable and _scale > 0.0 else fit_scale()
	var extent := (Vector2(_dimensions) * scale).round().max(Vector2.ONE)
	var at := _center if inspectable else Vector2(0.5, 0.5)
	return Rect2((size * 0.5 - extent * at).floor(), extent)


func _visible_pixels(detail: Rect2) -> Rect2i:
	if not _picture or _dimensions == Vector2i.ZERO or (detail.size.x <= _picture.get_width() and detail.size.y <= _picture.get_height()):
		return Rect2i()
	var visible := detail.intersection(Rect2(Vector2.ZERO, size))
	if not visible.has_area():
		return Rect2i()
	var ratio := Vector2(_dimensions) / detail.size
	var first := Vector2i(((visible.position - detail.position) * ratio).floor())
	var last := Vector2i(((visible.end - detail.position) * ratio).ceil())
	var region := Rect2i(first, last - first).intersection(Rect2i(Vector2i.ZERO, _dimensions))
	return region if region.get_area() <= 4194304 else Rect2i()


func _draw() -> void:
	if not _picture:
		return
	var detail := _picture_area()
	if scenery:
		draw_texture_rect(scenery, detail, false)
	elif backdrop.a > 0.0:
		draw_rect(detail, backdrop)
	else:
		draw_texture_rect(_checker, detail, true)
	var region := _visible_pixels(detail) if inspectable and Vector2i(_picture.get_size()) != _dimensions else Rect2i()
	if region.has_area():
		if _tile_region != region:
			_tile_region = region
			_tile = ImageTexture.create_from_image(_source.get_region(region))
		var tile_ratio := detail.size / Vector2(_dimensions)
		draw_texture_rect(_tile, Rect2(detail.position + Vector2(region.position) * tile_ratio, Vector2(region.size) * tile_ratio), false)
	else:
		draw_texture_rect(_picture, detail, false)
	if comparison:
		draw_texture_rect(comparison, detail, false, Color(1, 1, 1, 0.42))
	var artwork_scale := detail.size / Vector2(_dimensions)
	if ground >= 0:
		var y := detail.position.y + (ground + 0.5) * artwork_scale.y
		draw_line(Vector2(detail.position.x, y), Vector2(detail.end.x, y), Color("#eac47c"))
	if anchor.x >= 0 and anchor.y >= 0:
		var point := detail.position + (Vector2(anchor) + Vector2(0.5, 0.5)) * artwork_scale
		draw_line(point - Vector2(4, 0), point + Vector2(4, 0), Color("#efaa66"))
		draw_line(point - Vector2(0, 4), point + Vector2(0, 4), Color("#efaa66"))
	if crop_guide.has_area():
		var crop_at := detail.position + Vector2(crop_guide.position) * artwork_scale
		draw_rect(Rect2(crop_at, Vector2(crop_guide.size) * artwork_scale), Color("#eac47c"), false)
	if allow_selection and selection.has_area():
		var ratio := detail.size / Vector2(_dimensions)
		var marked := Rect2(detail.position + Vector2(selection.position) * ratio, Vector2(selection.size) * ratio)
		draw_rect(marked, Color(0.96, 0.71, 0.47, 0.18))
		draw_rect(marked, Color("#16131a"), false, 4)
		draw_rect(marked, Color("#ffca92"), false, 2)
	var factor := detail.size / Vector2(_dimensions)
	if freehand and _contour.size() > 1:
		var outline := PackedVector2Array()
		for point in _contour:
			outline.append(detail.position + point * factor)
		draw_polyline(outline, Color("#ffca92"), 2.0, true)
	for index in range(0, lines.size(), 2):
		draw_line(detail.position + (Vector2(lines[index]) + Vector2(0.5, 0.5)) * factor, detail.position + (Vector2(lines[index + 1]) + Vector2(0.5, 0.5)) * factor, Color("#82cddc"), 2.0, true)
	for pixel in marks:
		var point := detail.position + (Vector2(pixel) + Vector2(0.5, 0.5)) * factor
		draw_circle(point, 6.0, Color("#18151e"))
		draw_arc(point, 4.0, 0, TAU, 16, Color("#ffca92"), 2.0, true)
		draw_string(get_theme_default_font(), point + Vector2(8, -5), str(marks[pixel]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if not _picture:
		return
	var detail := _picture_area()
	if inspectable and _inspect_input(event, detail):
		accept_event()
		return
	if not allow_selection:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and detail.has_point(event.position):
			_first = _pixel(event.position, detail)
			_dragging = true
			_contour = PackedVector2Array([Vector2(_first) + Vector2(0.5, 0.5)])
		if _dragging:
			_track(_pixel(event.position, detail))
			_dragging = event.pressed
			if not _dragging:
				if freehand:
					contour_changed.emit(_contour.duplicate())
				else:
					selection_changed.emit(selection)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_track(_pixel(event.position, detail))
		accept_event()


func _inspect_input(event: InputEvent, detail: Rect2) -> bool:
	if event is InputEventMouseButton:
		if pick_color and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and detail.has_point(event.position):
			var point := _pixel(event.position, detail)
			pixel_picked.emit(_source.get_pixelv(point))
			point_picked.emit(point)
			return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var current := detail.size.x / _dimensions.x
			var zoom := clampf(current * (1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 0.025, 24.0)
			var change: Vector2 = (event.position - size * 0.5) / detail.size * (1.0 - current / zoom)
			camera_moved.emit(zoom, _center + change)
			return true
		if event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT] or (event.button_index == MOUSE_BUTTON_LEFT and not allow_selection and not pick_color):
			_panning = event.pressed
			return true
	elif event is InputEventMouseMotion and _panning:
		camera_moved.emit(detail.size.x / _dimensions.x, _center - event.relative / detail.size)
		return true
	return false


func _pixel(position: Vector2, detail: Rect2) -> Vector2i:
	var relative := (position - detail.position) / detail.size
	return Vector2i((relative * Vector2(_dimensions)).floor()).clamp(Vector2i.ZERO, _dimensions - Vector2i.ONE)


func _mark(last: Vector2i) -> void:
	var first := _first.min(last)
	selection = Rect2i(first, _first.max(last) - first + Vector2i.ONE)
	queue_redraw()


func _track(pixel: Vector2i) -> void:
	if freehand:
		var point := Vector2(pixel) + Vector2(0.5, 0.5)
		if _contour.size() < 8192 and (_contour.is_empty() or _contour[-1] != point):
			_contour.append(point)
		queue_redraw()
	else:
		_mark(pixel)
