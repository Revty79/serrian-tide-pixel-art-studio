extends AcceptDialog

const UI = preload("res://src/studio_style.gd")
const Project = preload("res://src/animation_project.gd")
const Preview = preload("res://src/assisted_preview.gd")
const Renderer = preload("res://src/animation_render.gd")
const Art = preload("res://src/assisted_art.gd")
var _canvas: Preview
var _frames: Array[int] = []
var _movement := {}
var _extent := Vector2i.ZERO
var _seek: HSlider
var _scale: OptionButton
var _summary: Label
var _play: Button
var _timer := 0.0
var _plays := 0
var _playing := false
var _images := {}
var _worker: Thread
var _render_key := ""
var choose_picture: Callable


static func open(parent: Control, project: Project, picker: Callable) -> void:
	var dialog = new()
	dialog._movement = project.sequence().duplicate(true)
	dialog._extent = project.dimensions
	dialog._frames = Project.active_indices(dialog._movement.frames)
	dialog.choose_picture = picker
	parent.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(760, 535))


func _ready() -> void:
	title = "Game artwork preview"
	var layout := UI.column(self, 5)
	layout.custom_minimum_size = Vector2(690, 440)
	_summary = UI.wrapped("", 14)
	layout.add_child(_summary)
	_canvas = Preview.new()
	_canvas.inspectable = true
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.camera_moved.connect(_canvas.camera)
	layout.add_child(_canvas)
	var row := HFlowContainer.new()
	layout.add_child(row)
	_play = UI.button("Play", "Play enabled pictures at their saved timing.", _toggle)
	row.add_child(_play)
	_seek = HSlider.new()
	_seek.custom_minimum_size.x = 138
	_seek.max_value = _frames.size() - 1
	_seek.step = 1
	_seek.value_changed.connect(func(_value: float) -> void: _show_picture())
	row.add_child(_seek)
	var colors := OptionButton.new()
	for name_text in ["Checkerboard", "Black", "White", "Custom color"]:
		colors.add_item(name_text)
	row.add_child(colors)
	var color := ColorPickerButton.new()
	color.color = Color("#64808f")
	color.hide()
	row.add_child(color)
	colors.item_selected.connect(func(index: int) -> void:
		color.visible = index == 3
		_canvas.scenery = null
		_backdrop([Color.TRANSPARENT, Color.BLACK, Color.WHITE, color.color][index])
	)
	color.color_changed.connect(_backdrop)
	var scenery := UI.button("Choose scenery", "Use a local picture behind the sprite preview.", _scenery)
	row.add_child(scenery)
	_scale = OptionButton.new()
	for caption in ["Fit", "Actual pixels", "200% display", "400% display"]:
		_scale.add_item(caption)
	_scale.item_selected.connect(func(index: int) -> void:
		_canvas.camera([0.0, 1.0, 2.0, 4.0][index], Vector2(0.5, 0.5))
		_show_picture()
	)
	row.add_child(_scale)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	_show_picture()


func _scenery() -> void:
	choose_picture.call(func(path: String) -> void:
		if not is_instance_valid(_canvas):
			return
		var opened := Art.open_picture(path)
		if opened.has("image"):
			_canvas.scenery = ImageTexture.create_from_image(opened.image)
			_canvas.queue_redraw()
		else:
			_summary.text = opened.error
	)


func _backdrop(color: Color) -> void:
	_canvas.backdrop = color
	_canvas.queue_redraw()


func _show_picture() -> void:
	var index := _frames[int(_seek.value)]
	var limit := 520 if _scale.selected == 0 else 0
	var key := "%d/%d" % [index, limit]
	if _images.has(key):
		_canvas.show_picture(_images[key])
	elif not _worker:
		_worker = Thread.new()
		_render_key = key
		if _worker.start(Renderer.picture.bind(_movement, index, _extent, limit)) == OK:
			set_process(true)
		else:
			_worker = null
	_summary.text = "%s · %s · %d × %d pixels · Picture %d of %d · %d ms" % [_movement.name, _movement.direction, _extent.x, _extent.y, int(_seek.value) + 1, _frames.size(), _movement.frames[index].ms]


func _toggle() -> void:
	_playing = not _playing
	_plays = _movement.get("plays", 0 if _movement.loop else 1)
	_timer = 0.0
	_play.text = "Pause" if _playing else "Play"
	set_process(_playing or _worker != null)


func _process(delta: float) -> void:
	if _worker and not _worker.is_alive():
		var rendered: Image = _worker.wait_to_finish()
		_worker = null
		var room := clampi(16777216 / (_extent.x * _extent.y * 4), 1, 8)
		if _images.size() >= room:
			_images.erase(_images.keys()[0])
		_images[_render_key] = rendered
		_show_picture()
	if not _playing:
		set_process(_worker != null)
		return
	_timer += delta * 1000.0
	if _timer < _movement.frames[_frames[int(_seek.value)]].ms:
		return
	_timer = 0.0
	if _seek.value >= _seek.max_value:
		if _plays == 1:
			_toggle()
			return
		if _plays > 1:
			_plays -= 1
		_seek.value = 0
	else:
		_seek.value += 1


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
