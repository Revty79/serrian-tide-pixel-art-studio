extends Control

signal cell_event(at: Vector2i, phase: String)
signal section_pressed(id: String)
const UI = preload("res://src/studio_style.gd")
const Project = preload("res://src/specialty_project.gd")
const CHECKER := [Color("#303945"), Color("#414c5a")]

var mode := "picture"
var texture: Texture2D
var next_texture: Texture2D
var measured := Vector2i.ZERO
var repeats := Vector2i.ONE
var marks_x := PackedInt32Array()
var marks_y := PackedInt32Array()
var borders: Array = []
var shown := 0
var settings := {}
var section_rows: Array = []
var active := ""
var board_size := Vector2i.ONE
var tile_size := Vector2i.ONE
var ground := {}
var objects := {}
var pictures := {}
var conflicts: Array[Vector2i] = []
var failed_at := Vector2i(-1, -1)
var grid := true
var zoom := 100
var _drag := false
var _last := Vector2i(-1, -1)
var _elapsed := 0
var _last_tick := 0
var _animated := false
var _cells: Array[Dictionary] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(290, 240)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	set_process(false)


static func texture_for(image: Image) -> Texture2D:
	return ImageTexture.create_from_image(image) if image else null


func update_view(next_mode: String, options: Dictionary = {}) -> void:
	if next_mode != mode and _drag:
		finish_stroke()
	mode = next_mode
	settings = options
	texture = options.get("texture")
	next_texture = options.get("next")
	measured = options.get("measured", Vector2i.ZERO)
	repeats = options.get("repeats", Vector2i.ONE)
	marks_x = options.get("marks_x", PackedInt32Array())
	marks_y = options.get("marks_y", PackedInt32Array())
	borders = options.get("borders", [])
	shown = options.get("shown", 0)
	section_rows = options.get("sections", [])
	active = options.get("active", "")
	board_size = options.get("board_size", Vector2i.ONE)
	tile_size = options.get("tile_size", Vector2i.ONE)
	ground = options.get("board", {})
	objects = options.get("objects", {})
	pictures = options.get("pictures", {})
	conflicts.assign(options.get("conflicts", []))
	grid = options.get("grid", true)
	zoom = options.get("zoom", 100)
	var animated := false
	if mode == "board":
		for id in ground.values():
			if pictures.get(id, {}).get("clip", []).size() > 1:
				animated = true
				break
	_animated = animated
	set_process(animated and is_visible_in_tree())
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(_animated and is_visible_in_tree())
		if not is_visible_in_tree():
			finish_stroke()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tick >= 32:
		_last_tick = now
		_elapsed = now
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INSET)
	_cells.clear()
	match mode:
		"repeat": _draw_repeat()
		"board": _draw_board()
		"sections": _draw_sections()
		"pair", "panel": _draw_pair()
		_: _draw_picture()


func _checker(area: Rect2) -> void:
	var background: int = settings.get("background", 0)
	if background > 0:
		draw_rect(area, Color("#ded7c8") if background == 1 else Color("#23222c"))
		return
	var step := 12.0
	for y in ceili(area.size.y / step):
		for x in ceili(area.size.x / step):
			var point := Vector2(x, y) * step
			draw_rect(Rect2(area.position + point, (area.size - point).min(Vector2.ONE * step)), CHECKER[(x + y) % 2])


func _fit(extent: Vector2, box: Rect2, allow_up := true) -> Rect2:
	if extent.x <= 0 or extent.y <= 0:
		return Rect2()
	var scale := minf(box.size.x / extent.x, box.size.y / extent.y)
	if not allow_up:
		scale = minf(1, scale)
	elif scale >= 1:
		scale = floorf(scale)
	var pixels := extent * scale
	return Rect2((box.get_center() - pixels / 2).floor(), pixels)


func _box() -> Rect2:
	return Rect2(Vector2(20, 32), (size - Vector2(40, 62)).max(Vector2.ONE))


func _text(text: String, at: Vector2, color := UI.MUTED) -> void:
	draw_string(ThemeDB.fallback_font, at + Vector2(0, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)


func _draw_picture() -> void:
	if not texture:
		_text(settings.get("empty", "Choose artwork to see it here."), Vector2(18, 16))
		return
	var view_size := Vector2(measured if measured != Vector2i.ZERO else texture.get_size())
	var box := _box()
	var area := _fit(view_size, box)
	if shown > 0:
		var scaled := view_size * shown / maxf(view_size.x, view_size.y)
		area = Rect2((box.get_center() - scaled / 2).floor(), scaled)
	_checker(area)
	draw_texture_rect(texture, area, false)
	draw_rect(area, UI.LINE, false, 1)
	_text(settings.get("label", ""), Vector2(18, 12), UI.TEXT)


func _draw_repeat() -> void:
	if not texture:
		_text("Open or draw a texture to see its repeats.", Vector2(18, 16))
		return
	var native := Vector2(measured)
	var area := _fit(native * Vector2(repeats), _box())
	var cell := area.size / Vector2(repeats)
	var x_marks := _pixel_ticks(marks_x, cell.y, native.y)
	var y_marks := _pixel_ticks(marks_y, cell.x, native.x)
	_checker(area)
	for y in repeats.y:
		for x in repeats.x:
			var tile := Rect2(area.position + cell * Vector2(x, y), cell)
			draw_texture_rect(texture, tile, false)
			if grid:
				draw_rect(tile, Color(UI.ACCENT, 0.46), false, 1)
			if x > 0:
				for offset in x_marks:
					var at := tile.position + Vector2(0, offset)
					draw_line(at, at + Vector2(0, maxf(1, cell.y / native.y)), UI.DANGER, 2)
			if y > 0:
				for offset in y_marks:
					var at := tile.position + Vector2(offset, 0)
					draw_line(at, at + Vector2(maxf(1, cell.x / native.x), 0), UI.DANGER, 2)
	_text("Repeat preview", Vector2(18, 12), UI.TEXT)


static func _pixel_ticks(indices: PackedInt32Array, visible: float, native: float) -> PackedInt32Array:
	var result := PackedInt32Array()
	var previous := -1
	for index in indices:
		var pixel := floori(visible * index / native)
		if pixel != previous:
			result.append(pixel)
			previous = pixel
	return result


func _board_area() -> Rect2:
	var area := _fit(Vector2(board_size * tile_size), _box())
	var extent := area.size * zoom / 100.0
	return Rect2((_box().get_center() - extent / 2).floor(), extent)


func _draw_board() -> void:
	var area := _board_area()
	var step := area.size / Vector2(board_size)
	draw_rect(area, CHECKER[0])
	for y in board_size.y:
		for x in board_size.x:
			var at := Vector2i(x, y)
			var cell := Rect2(area.position + Vector2(at) * step, step)
			var art := _board_texture(ground.get(at, ""))
			if art:
				draw_texture_rect(art, cell, false)
			var prop := _board_texture(objects.get(at, ""))
			if prop:
				var measured_prop: Vector2 = prop.get_size()
				draw_texture_rect(prop, _fit(measured_prop, cell), false)
			if grid:
				draw_rect(cell, Color(UI.MUTED, 0.33), false, 1)
			if at in conflicts or at == failed_at:
				draw_rect(cell.grow(-1), UI.DANGER, false, 2)
	draw_rect(area, UI.LINE, false, 1)
	_text("Temporary terrain test", Vector2(18, 12), UI.TEXT)


func _board_texture(id: String) -> Texture2D:
	var info: Dictionary = pictures.get(id, {})
	var clip: Array = info.get("clip", [])
	var total: int = info.get("duration", 0)
	if total > 0:
		var cursor := posmod(_elapsed, total)
		for frame in clip:
			if cursor < frame.ms:
				return frame.texture
			cursor -= frame.ms
	return info.get("texture")


func _draw_sections() -> void:
	if section_rows.is_empty():
		_text("Divide an overview or add an independently drawn section.", Vector2(18, 16))
		return
	var bounds: Rect2i = section_rows[0].rect
	for row in section_rows:
		bounds = bounds.merge(row.rect)
	var area := _fit(Vector2(bounds.size), _box())
	var scale := area.size / Vector2(bounds.size)
	_checker(area)
	for row in section_rows:
		var rect: Rect2i = row.rect
		var placed := Rect2(area.position + Vector2(rect.position - bounds.position) * scale, Vector2(rect.size) * scale)
		if row.texture:
			draw_texture_rect(row.texture, placed, false)
		draw_rect(placed, UI.ACCENT if row.id == active else UI.MUTED, false, 2 if row.id == active else 1)
		_cells.append({"id": row.id, "box": placed})
		if placed.size.x > 60 and placed.size.y > 26:
			var caption := str(row.name).left(floori((placed.size.x - 8) / 7))
			draw_rect(Rect2(placed.position + Vector2(1, 1), Vector2(minf(placed.size.x - 2, caption.length() * 7 + 7), 18)), Color(UI.INSET, 0.9))
			_text(caption, placed.position + Vector2(4, 1), UI.TEXT)
	_text("Connected artwork", Vector2(18, 12), UI.TEXT)


func _draw_pair() -> void:
	if not texture:
		_text("Choose a picture to compare.", Vector2(18, 16))
		return
	var box := _box()
	var half := Vector2(box.size.x / 2 - 10, box.size.y)
	var left_box := Rect2(box.position, half)
	var right_box := Rect2(box.get_center().x + 10, box.position.y, half.x, half.y)
	var left := _fit(Vector2(texture.get_size()), left_box)
	var right := _fit(Vector2(next_texture.get_size()), right_box) if next_texture else Rect2()
	if mode == "panel" and next_texture:
		var original := Vector2(measured)
		var target := Vector2(settings.get("right_size", next_texture.get_size()))
		var scale := minf(half.x / maxf(original.x, target.x), half.y / maxf(original.y, target.y))
		if scale >= 1:
			scale = floorf(scale)
		left = Rect2((left_box.get_center() - original * scale / 2).floor(), original * scale)
		right = Rect2((right_box.get_center() - target * scale / 2).floor(), target * scale)
	_checker(left)
	draw_texture_rect(texture, left, false)
	if next_texture:
		_checker(right)
		draw_texture_rect(next_texture, right, false)
	if borders.size() == 4:
		var x_scale := left.size.x / maxi(1, measured.x)
		for x in [borders[0], measured.x - borders[2]]:
			var from := left.position + Vector2(x * x_scale, 0)
			draw_line(from, from + Vector2(0, left.size.y), UI.ACCENT, 1)
		var y_scale := left.size.y / maxi(1, measured.y)
		for y in [borders[1], measured.y - borders[3]]:
			var from := left.position + Vector2(0, y * y_scale)
			draw_line(from, from + Vector2(left.size.x, 0), UI.ACCENT, 1)
	_text(settings.get("left_label", "Original"), Vector2(18, 12), UI.TEXT)
	_text(settings.get("right_label", "Preview"), Vector2(box.get_center().x + 10, 12), UI.TEXT)


func _point(pos: Vector2) -> Vector2i:
	var area := _board_area()
	if not area.has_point(pos):
		return Vector2i(-1, -1)
	return Vector2i(((pos - area.position) / area.size * Vector2(board_size)).floor())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			finish_stroke()
		elif mode == "board":
			var point := _point(event.position)
			if point.x < 0:
				return
			_drag = true
			_last = point
			cell_event.emit(point, "start")
			accept_event()
		elif mode == "sections":
			for row in _cells:
				if row.box.has_point(event.position):
					section_pressed.emit(row.id)
					accept_event()
					break
	elif event is InputEventMouseMotion and _drag:
		var point := _point(event.position)
		if point.x >= 0 and _last != point:
			var span := (point - _last).abs()
			var steps := maxi(span.x, span.y)
			for index in range(1, steps + 1):
				var at := Vector2i(Vector2(_last).lerp(Vector2(point), float(index) / steps).round())
				cell_event.emit(at, "drag")
			_last = point
		accept_event()


func finish_stroke() -> void:
	if _drag:
		_drag = false
		cell_event.emit(_last, "end")
