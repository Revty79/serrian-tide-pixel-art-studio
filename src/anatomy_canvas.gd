extends Control

const Model = preload("res://src/anatomy_model.gd")
const UI = preload("res://src/studio_style.gd")
const Reference = preload("res://src/anatomy_reference.gd")

signal pointer_down(point: Vector2, button: int)
signal pointer_drag(point: Vector2, change: Vector2)
signal pointer_up(point: Vector2, button: int)
signal scroll(amount: float)

var model: Model
var picture: Texture2D
var output := Vector2i.ZERO
var joints := {}
var links := {}
var marks := PackedVector2Array()
var selected := ""
var quality := 1.0
var actual := false
var reference_marks := []
var missing: Texture2D
var _held := false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	resized.connect(_resize_preview)
	visibility_changed.connect(_resize_preview)


func _resize_preview() -> void:
	if is_instance_valid(model) and is_visible_in_tree():
		model.size = Vector2i((size * quality).round()).clamp(Vector2i(2, 2), Vector2i(1600, 1200))
		model.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func image(value: Image, at_actual_size := false) -> void:
	picture = ImageTexture.create_from_image(value) if value and not value.is_empty() else null
	output = value.get_size() if picture else Vector2i.ZERO
	actual = at_actual_size
	queue_redraw()


func area() -> Rect2:
	if output == Vector2i.ZERO:
		return Rect2(Vector2.ZERO, size)
	var fitting := minf((size.x - 30) / maxf(1.0, output.x), (size.y - 26) / maxf(1.0, output.y))
	var fit := 1.0 if actual else maxf(0.01, fitting)
	var extent := (Vector2(output) * fit).round().max(Vector2.ONE)
	return Rect2(((size - extent) * 0.5).floor(), extent)


func pixel(point: Vector2) -> Vector2:
	var rect := area()
	return (point - rect.position) * Vector2(output) / rect.size


func project(point: Vector2) -> Vector2:
	var rect := area()
	return rect.position + point * rect.size / Vector2(output).max(Vector2.ONE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#151d2b"))
	if picture:
		var rect := area()
		var visible_area := rect.intersection(Rect2(Vector2.ZERO, size))
		var start := Vector2i(((visible_area.position - rect.position) / 14.0).floor())
		var finish := Vector2i(((visible_area.end - rect.position) / 14.0).ceil())
		for y in range(start.y, finish.y):
			for x in range(start.x, finish.x):
				var corner := rect.position + Vector2(x, y) * 14.0
				draw_rect(Rect2(corner, Vector2(14, 14)).intersection(rect), Color("#222b3b") if (x + y) % 2 == 0 else Color("#2a3445"))
		draw_texture_rect(picture, rect, false)
		if missing:
			draw_texture_rect(missing, rect, false)
	elif is_instance_valid(model) and model.get_texture():
		draw_texture_rect(model.get_texture(), Rect2(Vector2.ZERO, size), false)
	for key in links:
		if joints.has(key) and joints.has(links[key]):
			draw_line(_joint_point(joints[key]), _joint_point(joints[links[key]]), Color("#8eabccbf"), 1.5, true)
	for key in joints:
		var point := _joint_point(joints[key])
		draw_circle(point, 5.5 if key == selected else 3.5, UI.ACCENT if key == selected else Color("#96b7d7"), true, -1, true)
		draw_arc(point, 7.5 if key == selected else 5.0, 0, TAU, 14, Color("#151d2b"), 1.5, true)
	if marks.size() > 1:
		var screen := PackedVector2Array()
		for point in marks:
			screen.append(project(point))
		draw_polyline(screen, UI.ACCENT, 2.0, true)
	if reference_marks.size() == 33:
		for pair in Reference.OVERLAY:
			if reference_marks[pair[0]][5] == 0.0 or reference_marks[pair[1]][5] == 0.0:
				continue
			var start := _reference_point(pair[0])
			var finish := _reference_point(pair[1])
			var certain := Reference.trusted(reference_marks, pair[0]) and Reference.trusted(reference_marks, pair[1])
			draw_line(start, finish, Color("#7ff3c3") if certain else Color("#f3ae70"), 2.5, true)
		for i in 33:
			if reference_marks[i][5] == 0.0:
				continue
			var point := _reference_point(i)
			draw_circle(point, 3.5, Color("#b4ffd9") if Reference.trusted(reference_marks, i) else Color("#ff9e74"), true, -1, true)


func _reference_point(index: int) -> Vector2:
	return project(Vector2(reference_marks[index][0], reference_marks[index][1]) * Vector2(output))


func _joint_point(point: Vector2) -> Vector2:
	return project(point) if picture else point


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			scroll.emit(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
			accept_event()
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_held = event.pressed
			if event.pressed:
				grab_focus()
				pointer_down.emit(event.position, event.button_index)
			else:
				pointer_up.emit(event.position, event.button_index)
			accept_event()
	elif event is InputEventMouseMotion and _held:
		pointer_drag.emit(event.position, event.relative)
		accept_event()
