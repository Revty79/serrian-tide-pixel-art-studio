extends Control

var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	if texture == null:
		return
	var pixels := texture.get_size()
	var fit := minf(size.x / pixels.x, size.y / pixels.y)
	var scale := floorf(fit) if fit >= 1.0 else fit
	var extent := (pixels * scale).round()
	draw_texture_rect(texture, Rect2(((size - extent) / 2.0).floor(), extent), false)
