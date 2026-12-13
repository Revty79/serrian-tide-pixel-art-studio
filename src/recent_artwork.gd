extends VBoxContainer

# Only read visible Welcome shortcuts, one at a time. Keep large files and
# 3D rendering in the full browser. No thumbnail files are written here.
const Reader = preload("res://src/gallery_reader.gd")
const Guard = preload("res://src/conversion_task.gd")

var pending: Array[Button] = []
var worker: Thread
var target: Button
var guard := Guard.new()


func reset() -> void:
	guard.cancel()
	pending.clear()
	guard = Guard.new()
	target = null


func add_shortcut(button: Button, path: String) -> void:
	button.set_meta("path", path)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 40)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.custom_minimum_size.y = 48
	button.clip_text = true
	add_child(button)
	if path.get_extension().to_lower() not in ["pixelanatomy", "pixelpose"]:
		pending.append(button)


func _process(_delta: float) -> void:
	if worker:
		if worker.is_alive():
			return
		var result: Variant = worker.wait_to_finish()
		worker = null
		if is_instance_valid(target) and result is Dictionary and result.get("image") is Image:
			target.icon = ImageTexture.create_from_image(result.image)
		target = null
	if pending.is_empty() or not is_visible_in_tree():
		return
	target = pending.pop_front()
	worker = Thread.new()
	if worker.start(Reader.load_picture.bind(target.get_meta("path"), false, guard)) != OK:
		worker = null


func _exit_tree() -> void:
	guard.cancel()
	if worker:
		worker.wait_to_finish()
