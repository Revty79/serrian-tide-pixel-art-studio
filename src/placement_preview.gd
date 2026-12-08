extends Control

signal pixel_pressed(pixel: Vector2i)
signal moved(offset: Vector2i)
signal marked(area: Rect2i)
signal resized_by(delta: Vector2i)

var extent := Vector2i.ONE
var original: Texture2D
var foreground: Texture2D
var alignment_guide: Texture2D
var picture: Texture2D
var proposal_size := Vector2i.ZERO
var position_in_drawing := Vector2i.ZERO
var opacity := 1.0
var backdrop := 0
var tool := 0
var show_handle := false
var marks: Array[Dictionary] = []
var points: Array[Dictionary] = []
var grid_step := 0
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
	if grid_step > 0:
		var gap := _scale() * grid_step
		if gap >= 4.0:
			var grid_color := Color(0.57, 0.78, 0.81, 0.25)
			for x in range(1, ceili(frame.size.x / gap)):
				var x_pos := frame.position.x + x * gap
				draw_line(Vector2(x_pos, frame.position.y), Vector2(x_pos, frame.end.y), grid_color)
			for y in range(1, ceili(frame.size.y / gap)):
				var y_pos := frame.position.y + y * gap
				draw_line(Vector2(frame.position.x, y_pos), Vector2(frame.end.x, y_pos), grid_color)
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
	if alignment_guide:
		draw_texture_rect(alignment_guide, frame, false, Color(0.65, 0.85, 1.0, 0.40))
	for mark in marks:
		var area: Rect2i = mark.area
		draw_rect(Rect2(frame.position + Vector2(area.position) * _scale(), Vector2(area.size) * _scale()), mark.ink, false, 1.5)
	for mark in points:
		var at := frame.position + (Vector2(mark.pixel) + Vector2(0.5, 0.5)) * _scale()
		var ink: Color = mark.get("ink", Color("#86e5e1"))
		draw_circle(at, 5, Color("#1b2837"))
		draw_arc(at, 4.0, 0, TAU, 12, ink, 2.0, true)
		draw_line(at, at + Vector2.from_angle(deg_to_rad(float(mark.get("direction", 0)))) * 13.0, ink, 2.0)
		draw_string(ThemeDB.fallback_font, at + Vector2(7, -5), mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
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
