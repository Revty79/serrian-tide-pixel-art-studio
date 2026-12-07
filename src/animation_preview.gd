extends Control

signal dragged(delta: Vector2)
signal marked(pixel: Vector2i)

var extent := Vector2i.ONE
var current: Texture2D
var ghosts: Array[Dictionary] = []
var reference: Texture2D
var reference_position := Vector2i.ZERO
var reference_extent := Vector2i.ZERO
var reference_opacity := 0.45
var guides := {}
var pivot := Vector2(-1, -1)
var zoom_mode := 0
var backdrop := 0
var mark_pivot := false
var drag_piece := false
var _pressed := false
var _distance := Vector2.ZERO
var _checker: ImageTexture


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	clip_contents = true
	var tile := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	tile.fill(Color("#242a3a"))
	tile.fill_rect(Rect2i(0, 0, 10, 10), Color("#30384c"))
	tile.fill_rect(Rect2i(10, 10, 10, 10), Color("#30384c"))
	_checker = ImageTexture.create_from_image(tile)
	resized.connect(queue_redraw)


func scale_factor() -> float:
	if zoom_mode > 0:
		return float(zoom_mode)
	var room := (size - Vector2(44, 44)).max(Vector2.ONE)
	var fit := minf(room.x / extent.x, room.y / extent.y)
	return maxf(0.01, floorf(fit) if fit >= 1.0 else fit)


func picture_rect() -> Rect2:
	var dimensions := Vector2(extent) * scale_factor()
	return Rect2(((size - dimensions) * 0.5).round(), dimensions)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#10141e"))
	var area := picture_rect()
	if backdrop == 0 and _checker:
		draw_texture_rect(_checker, area, true)
	else:
		draw_rect(area, Color("#dee6ef") if backdrop == 1 else Color("#21293a"))
	draw_rect(area.grow(1.0), Color("#657086"), false)
	if reference and reference_extent.x > 0:
		var reference_area := Rect2(area.position + Vector2(reference_position) * scale_factor(), Vector2(reference_extent) * scale_factor())
		var visible := reference_area.intersection(area)
		if visible.has_area():
			var from := Rect2((visible.position - reference_area.position) / scale_factor() * Vector2(reference.get_size()) / Vector2(reference_extent), visible.size / scale_factor() * Vector2(reference.get_size()) / Vector2(reference_extent))
			draw_texture_rect_region(reference, visible, from, Color(1, 1, 1, reference_opacity))
	for ghost in ghosts:
		if ghost.texture:
			draw_texture_rect(ghost.texture, area, false, ghost.color)
	if current:
		draw_texture_rect(current, area, false)
	if guides.get("enabled", false):
		var base: float = area.position.y + (float(guides.ground) + 0.5) * scale_factor()
		draw_dashed_line(Vector2(area.position.x, base), Vector2(area.end.x, base), Color("#95caff"), 1.0, 6.0)
		var origin := area.position + (Vector2(guides.origin[0], guides.origin[1]) + Vector2(0.5, 0.5)) * scale_factor()
		draw_line(origin - Vector2(7, 0), origin + Vector2(7, 0), Color("#95caff"))
		draw_line(origin - Vector2(0, 7), origin + Vector2(0, 7), Color("#95caff"))
	if pivot.x >= 0:
		var at := area.position + pivot * scale_factor()
		draw_circle(at, 6.0, Color("#1d273d"))
		draw_arc(at, 5.0, 0, TAU, 16, Color("#fac18a"), 2.0, true)
		draw_line(at - Vector2(8, 0), at + Vector2(8, 0), Color("#fac18a"))
		draw_line(at - Vector2(0, 8), at + Vector2(0, 8), Color("#fac18a"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var area := picture_rect()
		if event.pressed and area.has_point(event.position):
			if mark_pivot:
				marked.emit(Vector2i(((event.position - area.position) / scale_factor()).floor()))
			elif drag_piece:
				_pressed = true
				_distance = Vector2.ZERO
			accept_event()
		elif not event.pressed and _pressed:
			_pressed = false
			_distance = Vector2.ZERO
			accept_event()
	elif event is InputEventMouseMotion and _pressed:
		_distance += event.relative / scale_factor()
		var used := _distance.round()
		if used != Vector2.ZERO:
			_distance -= used
			dragged.emit(used)
		accept_event()
