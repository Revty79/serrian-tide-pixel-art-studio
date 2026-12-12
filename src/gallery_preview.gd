extends Control

signal marked(pixel: Vector2i)
var marking := false
var mark := Vector2i(-1,-1)
var drawn := Rect2()
var image: Image
var texture: ImageTexture
var actual := false
var pan := Vector2.ZERO
var zoom := 1.0


func show_image(value: Image) -> void:
	image = value
	texture = ImageTexture.create_from_image(value) if value else null
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_DRAG
	tooltip_text = "Scroll to zoom. Drag to look around."
	resized.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	if marking and image and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and drawn.has_point(event.position):
		marked.emit(Vector2i((event.position - drawn.position) * texture.get_size() / drawn.size))
		accept_event()
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan += event.relative
	elif event is InputEventMouseButton and event.pressed and event.button_index in [4, 5]:
		zoom = clampf(zoom * (1.25 if event.button_index == 4 else 0.8), 0.1, 32)
		accept_event()
	queue_redraw()


func reset(one := false) -> void:
	actual = one
	pan = Vector2.ZERO
	zoom = 1.0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#343b49"))
	for y in range(0, int(size.y), 12):
		for x in range((y / 12 % 2) * 12, int(size.x), 24):
			draw_rect(Rect2(x, y, 12, 12), Color("#41495a"))
	if texture:
		var pixels := texture.get_size()
		var ratio := 1.0 if actual else minf(size.x / pixels.x, size.y / pixels.y)
		var area := (pixels * ratio * zoom).round()
		drawn = Rect2(((size - area) * 0.5 + pan).round(), area)
		draw_texture_rect(texture, drawn, false)
		if marking and mark.x >= 0:
			var center := drawn.position + (Vector2(mark) + Vector2(0.5,0.5)) * area / pixels
			draw_circle(center, 7, Color("#141823"))
			draw_circle(center, 5, Color("#ffc073"))
			draw_circle(center, 2, Color("#141823"))
