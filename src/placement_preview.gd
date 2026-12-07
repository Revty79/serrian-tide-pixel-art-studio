extends Control

signal pixel_pressed(pixel: Vector2i)
signal moved(offset: Vector2i)
signal marked(area: Rect2i)
signal resized_by(delta: Vector2i)

var extent := Vector2i.ONE
var original: Texture2D
var foreground: Texture2D
var picture: Texture2D
var proposal_size := Vector2i.ZERO
var position_in_drawing := Vector2i.ZERO
var opacity := 1.0
var backdrop := 0
var tool := 0
var show_handle := false
var marks: Array[Dictionary] = []
var _drag := false
var _start := Vector2i.ZERO
var _delta := Vector2i.ZERO
var _resize := false


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS


func _scale() -> float:
	var room := (size - Vector2(24, 24)).max(Vector2.ONE)
	return minf(room.x / extent.x, room.y / extent.y)


func _frame() -> Rect2:
	var drawn := Vector2(extent) * _scale()
	return Rect2((size - drawn) / 2, drawn)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#121622"))
	var frame := _frame()
	draw_rect(frame, [Color("#343a4a"), Color("#dbe0e8"), Color("#151827")][backdrop])
	if backdrop == 0:
		for y in ceili(frame.size.y / 12):
			for x in ceili(frame.size.x / 12):
				if (x + y) % 2 == 0:
					draw_rect(Rect2(frame.position + Vector2(x, y) * 12, Vector2(12, 12)).intersection(frame), Color("#474d5e"))
	if original:
		draw_texture_rect(original, frame, false)
	if picture:
		var offset := _delta if _drag and tool == 0 and not _resize else Vector2i.ZERO
		var growth := _delta if _drag and _resize else Vector2i.ZERO
		var placed := Rect2(frame.position + Vector2(position_in_drawing + offset) * _scale(), Vector2((proposal_size + growth).max(Vector2i.ONE)) * _scale())
		var clipped := placed.intersection(frame)
		if clipped.has_area():
			var ratio := Vector2(picture.get_size()) / placed.size
			draw_texture_rect_region(picture, clipped, Rect2((clipped.position - placed.position) * ratio, clipped.size * ratio), Color(1, 1, 1, opacity))
		if tool == 0:
			draw_rect(placed, Color("#7be4e9"), false, 1.0)
			if show_handle:
				draw_rect(Rect2(placed.end - Vector2.ONE * 5, Vector2.ONE * 10), Color("#7be4e9"))
	if foreground:
		draw_texture_rect(foreground, frame, false)
	for mark in marks:
		var area: Rect2i = mark.area
		draw_rect(Rect2(frame.position + Vector2(area.position) * _scale(), Vector2(area.size) * _scale()), mark.ink, false, 1.5)
	if _drag and tool >= 2:
		var region := Rect2(Vector2(_start.min(_start + _delta)), Vector2(_delta.abs() + Vector2i.ONE))
		draw_rect(Rect2(frame.position + region.position * _scale(), region.size * _scale()), Color("#7be4e9") if tool == 2 else Color("#ea9e99"), false, 2.0)
	draw_rect(frame.grow(1), Color("#62677a"), false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pixel := _pixel(event.position)
		if event.pressed and _frame().has_point(event.position):
			_start = pixel
			_delta = Vector2i.ZERO
			if tool == 1:
				pixel_pressed.emit(pixel)
			else:
				var corner := _frame().position + Vector2(position_in_drawing + proposal_size) * _scale()
				_resize = show_handle and tool == 0 and corner.distance_to(event.position) <= 10.0
				_drag = true
			accept_event()
		elif _drag and not event.pressed:
			_drag = false
			if tool == 0:
				if _resize:
					resized_by.emit(_delta)
				else:
					moved.emit(_delta)
				_resize = false
			else:
				marked.emit(Rect2i(_start.min(pixel), (pixel - _start).abs() + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, extent)))
			queue_redraw()
			accept_event()
	elif event is InputEventMouseMotion and _drag:
		_delta = _pixel(event.position) - _start
		queue_redraw()


func _pixel(point: Vector2) -> Vector2i:
	return Vector2i(((point - _frame().position) / _scale()).floor())
