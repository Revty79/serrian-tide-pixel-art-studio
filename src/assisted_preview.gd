extends Control

signal selection_changed(area: Rect2i)

var allow_selection := false
var selection := Rect2i()
var _dimensions := Vector2i.ZERO
var _picture: ImageTexture
var _checker: ImageTexture
var _dragging := false
var _first := Vector2i.ZERO


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var pattern := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	pattern.fill(Color("#262b39"))
	pattern.fill_rect(Rect2i(0, 0, 8, 8), Color("#303647"))
	pattern.fill_rect(Rect2i(8, 8, 8, 8), Color("#303647"))
	_checker = ImageTexture.create_from_image(pattern)
	resized.connect(queue_redraw)


func show_picture(image: Image) -> void:
	_dimensions = image.get_size() if image else Vector2i.ZERO
	_picture = null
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


func clear_selection() -> void:
	_dragging = false
	selection = Rect2i()
	selection_changed.emit(selection)
	queue_redraw()


func _picture_area() -> Rect2:
	if _dimensions == Vector2i.ZERO:
		return Rect2()
	var room := (size - Vector2(12, 12)).max(Vector2.ONE)
	var fit := minf(room.x / _dimensions.x, room.y / _dimensions.y)
	var scale := floorf(fit) if fit >= 1.0 else fit
	var extent := (Vector2(_dimensions) * scale).round().max(Vector2.ONE)
	return Rect2(((size - extent) / 2).floor(), extent)


func _draw() -> void:
	if not _picture:
		return
	var detail := _picture_area()
	draw_texture_rect(_checker, detail, true)
	draw_texture_rect(_picture, detail, false)
	if allow_selection and selection.has_area():
		var ratio := detail.size / Vector2(_dimensions)
		var marked := Rect2(detail.position + Vector2(selection.position) * ratio, Vector2(selection.size) * ratio)
		draw_rect(marked, Color(0.96, 0.71, 0.47, 0.18))
		draw_rect(marked, Color("#16131a"), false, 4)
		draw_rect(marked, Color("#ffca92"), false, 2)


func _gui_input(event: InputEvent) -> void:
	if not allow_selection or not _picture:
		return
	var detail := _picture_area()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and detail.has_point(event.position):
			_first = _pixel(event.position, detail)
			_dragging = true
		if _dragging:
			_mark(_pixel(event.position, detail))
			_dragging = event.pressed
			if not _dragging:
				selection_changed.emit(selection)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_mark(_pixel(event.position, detail))
		accept_event()


func _pixel(position: Vector2, detail: Rect2) -> Vector2i:
	var relative := (position - detail.position) / detail.size
	return Vector2i((relative * Vector2(_dimensions)).floor()).clamp(Vector2i.ZERO, _dimensions - Vector2i.ONE)


func _mark(last: Vector2i) -> void:
	var first := _first.min(last)
	selection = Rect2i(first, _first.max(last) - first + Vector2i.ONE)
	queue_redraw()
