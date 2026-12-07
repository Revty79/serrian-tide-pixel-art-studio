extends Control

const Construction = preload("res://src/character_construction.gd")

signal part_chosen(part: String)
signal part_moved(part: String, center: Vector2, first_move: bool)

var source: Construction
var selected := ""
var guides := true
var can_drag := false
var _image: ImageTexture
var _drag_part := ""
var _initial_mouse := Vector2.ZERO
var _initial_center := Vector2.ZERO
var _moved := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	resized.connect(queue_redraw)


func refresh(picture: Image) -> void:
	if not can_drag:
		_drag_part = ""
	_image = ImageTexture.create_from_image(picture)
	queue_redraw()


func _frame() -> Rect2:
	var pixels := _image.get_size()
	var available := (size - Vector2(48, 44)).max(Vector2.ONE)
	var scale := minf(available.x / pixels.x, available.y / pixels.y)
	if scale >= 1.0:
		scale = floorf(scale)
	var extent := (pixels * scale).round().max(Vector2.ONE)
	return Rect2(((size - extent) * 0.5).round(), extent)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#11151f"))
	if _image == null:
		return
	var frame := _frame()
	draw_rect(frame.grow(2), Color("#303b4b"), false)
	draw_rect(frame, Color("#171d29"))
	draw_texture_rect(_image, frame, false)
	if not guides or source == null:
		return
	var pixels := Vector2i(_image.get_size())
	var to_screen := Transform2D(0.0, frame.size / Vector2(pixels), 0.0, frame.position)
	var anatomy := to_screen * source.layout(pixels)
	for index in range(1, 8):
		var y := index * 150.0 / 8.0
		draw_line(anatomy * Vector2(6, y), anatomy * Vector2(94, y), Color(0.63, 0.72, 0.82, 0.20))
	draw_line(anatomy * Vector2(50, 6), anatomy * Vector2(50, 144), Color(0.76, 0.81, 0.89, 0.40))
	if can_drag and source.state.parts.has(selected):
		var points := to_screen * source.part_polygon(selected, pixels)
		points.append(points[0])
		draw_polyline(points, Color("#f0c491"), 2)
		var part: Dictionary = source.state.parts[selected]
		var center := anatomy * Vector2(part.x, part.y)
		draw_circle(center, 3, Color("#f0c491"))


func _gui_input(event: InputEvent) -> void:
	if not can_drag or source == null or _image == null:
		return
	var frame := _frame()
	var pixels := Vector2i(_image.get_size())
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_drag_part = ""
			return
		if not frame.has_point(event.position):
			return
		var at: Vector2 = (event.position - frame.position) * Vector2(pixels) / frame.size
		var order := Construction.DRAW_ORDER.duplicate()
		order.reverse()
		for part in order:
			if source.state.parts.has(part) and Geometry2D.is_point_in_polygon(at, source.part_polygon(part, pixels)):
				_drag_part = part
				_initial_mouse = event.position
				_initial_center = Vector2(source.state.parts[part].x, source.state.parts[part].y)
				_moved = false
				part_chosen.emit(part)
				accept_event()
				return
	elif event is InputEventMouseMotion and not _drag_part.is_empty():
		var delta: Vector2 = (event.position - _initial_mouse) * Vector2(pixels) / frame.size / source.layout(pixels).get_scale()
		if source.state.view != 0:
			delta.x /= 0.83
		var next: Vector2 = (_initial_center + delta).round().clamp(Vector2.ZERO, Vector2(100, 150))
		if next != _initial_center or _moved:
			part_moved.emit(_drag_part, next, not _moved)
			_moved = true
			accept_event()
