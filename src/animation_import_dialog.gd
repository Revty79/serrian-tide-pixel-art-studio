extends ConfirmationDialog

const UI = preload("res://src/studio_style.gd")
const Sprite = preload("res://src/animated_sprite.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Preview = preload("res://src/assisted_preview.gd")

var source := {}
var target_size := Vector2i.ZERO
var title_text := "Imported animation"
var direction := ""
var keep: Callable
var save_original: Callable
var _worker: Thread
var _ready_project: Project
var _before: Preview
var _after: Preview
var _note: Label
var _seek: HSlider
var _play: Button
var _width: SpinBox
var _height: SpinBox
var _colors: SpinBox
var _crop: CheckButton
var _clear: CheckButton
var _background: ColorPickerButton
var _protect: CheckButton
var _color: ColorPickerButton
var _actual: CheckButton
var _elapsed := 0.0
var _plays_left := 0
var _last := -1
var _playing := false


func _ready() -> void:
	title = "Preview and finish the animation"
	ok_button_text = "Open editable animation"
	dialog_hide_on_ok = false
	max_size = Vector2i(900, 585)
	var body := UI.column(self, 6)
	body.custom_minimum_size = Vector2(780, 440)
	_note = UI.wrapped("%d returned pictures · %d × %d pixels · %s" % [source.frames.size(), source.size.x, source.size.y, _loop_text()], 14)
	body.add_child(_note)
	var display := UI.row(body, 9)
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := UI.column(display, 5)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pictures := UI.row(stage, 8)
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_before = _preview(pictures, "Original animation")
	_after = _preview(pictures, "Finished sprite")
	var playback := UI.row(stage, 6)
	_play = UI.button("Play", "Preview the returned timing and loop.", _toggle)
	playback.add_child(_play)
	_seek = HSlider.new()
	_seek.name = "ImportAnimationSeek"
	_seek.max_value = source.frames.size() - 1
	_seek.step = 1
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.value_changed.connect(func(index: float) -> void: _show_picture(int(index)))
	playback.add_child(_seek)
	_actual = _check(playback, "Actual pixels")
	_actual.toggled.connect(func(value: bool) -> void:
		for view in [_before, _after]:
			view.camera(1.0 if value else 0.0, Vector2(0.5, 0.5))
		_show_picture(int(_seek.value))
	)
	var options := ScrollContainer.new()
	options.custom_minimum_size.x = 245
	options.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options.follow_focus = true
	display.add_child(options)
	var settings := UI.column(options, 5)
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var presets := OptionButton.new()
	presets.add_item("Finished size presets")
	presets.add_item("Original size")
	for extent in Sprite.SIZES:
		presets.add_item("%d × %d" % [extent.x, extent.y])
	presets.item_selected.connect(func(index: int) -> void:
		if index == 0:
			return
		var selected: Vector2i = source.size if index == 1 else Sprite.SIZES[index - 2]
		_width.value = selected.x
		_height.value = selected.y
	)
	settings.add_child(presets)
	target_size = source.size if target_size == Vector2i.ZERO else target_size
	_width = _number(settings, "Finished width", 1, 4096, target_size.x)
	_height = _number(settings, "Finished height", 1, 4096, target_size.y)
	_colors = _number(settings, "Colors (0 keeps all)", 0, 256, 0)
	_crop = _check(settings, "Trim shared clear edges")
	var background := UI.row(settings, 5)
	_clear = _check(background, "Clear this color")
	_background = ColorPickerButton.new()
	_background.color = Color.WHITE
	_background.custom_minimum_size.x = 36
	background.add_child(_background)
	var protected := UI.row(settings, 5)
	_protect = _check(protected, "Keep this color")
	_color = ColorPickerButton.new()
	_color.custom_minimum_size.x = 36
	protected.add_child(_color)
	var actions := UI.row(body, 6)
	var update := UI.button("Update local preview", "Apply one shared fit and palette to every picture.", _prepare, "primary")
	update.name = "ImportAnimationPrepare"
	actions.add_child(update)
	if save_original.is_valid():
		actions.add_child(UI.button("Save original GIF", "Keep a copy of the original animation unchanged.", save_original))
	for field in [_width, _height, _colors]:
		field.value_changed.connect(func(_value: float) -> void: _invalidate())
	for check in [_crop, _clear, _protect]:
		check.toggled.connect(func(_value: bool) -> void: _invalidate())
	for picker in [_background, _color]:
		picker.color_changed.connect(func(_value: Color) -> void: _invalidate())
	confirmed.connect(_keep)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	_invalidate()
	_show_picture(0)
	set_process(false)


func _preview(parent: Node, label: String) -> Preview:
	var column := UI.column(parent)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(UI.label(label, 13, UI.MUTED))
	var display := Preview.new()
	display.inspectable = true
	display.custom_minimum_size = Vector2(190, 190)
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	display.camera_moved.connect(display.camera)
	column.add_child(display)
	return display


func _number(parent: Node, label: String, minimum: int, maximum: int, initial: int) -> SpinBox:
	var column := UI.column(parent, 2)
	column.add_child(UI.label(label, 12, UI.MUTED))
	var field := SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.value = initial
	column.add_child(field)
	return field


func _check(parent: Node, label: String) -> CheckButton:
	var check := CheckButton.new()
	check.text = label
	parent.add_child(check)
	return check


func _loop_text() -> String:
	return "Repeats continuously" if source.plays == 0 else ("Plays once" if source.plays == 1 else "Plays %d times" % source.plays)


func _invalidate() -> void:
	_ready_project = null
	get_ok_button().disabled = true
	_after.show_picture(null)


func _prepare() -> void:
	if _worker:
		return
	var args := _current_settings()
	set_meta("settings", args)
	_note.text = "Preparing every picture locally…"
	_worker = Thread.new()
	if _worker.start(Sprite.prepare.bind(source, args[0], args[1])) != OK:
		_worker = null
		_note.text = "The preview could not start. Try a smaller size."
		return
	set_process(true)


func _current_settings() -> Array:
	var locked := [int(_color.color.to_rgba32() >> 8)] if _protect.button_pressed else []
	return [Vector2i(int(_width.value), int(_height.value)), {"crop": _crop.button_pressed, "colors": int(_colors.value), "clear": _clear.button_pressed, "background": _background.color, "tolerance": 0.05, "locked": locked}]


func _keep() -> void:
	if not _ready_project:
		return
	var result := _ready_project
	hide()
	queue_free()
	keep.call_deferred(result)


func _toggle() -> void:
	_playing = not _playing
	_elapsed = 0.0
	_plays_left = source.plays
	if _playing and _seek.value == _seek.max_value:
		_seek.value = 0
	_play.text = "Pause" if _playing else "Play"
	set_process(_playing or _worker != null)


func _show_picture(index: int) -> void:
	var picture: Image = source.frames[index].image
	_before.show_picture(picture)
	if _ready_project:
		_after.show_picture(Render.picture(_ready_project.sequence(), index, _ready_project.dimensions, 0 if _actual.button_pressed else 440))


func _process(delta: float) -> void:
	if _worker and not _worker.is_alive():
		var result: Dictionary = _worker.wait_to_finish()
		_worker = null
		if result.has("error"):
			_note.text = result.error
		elif _current_settings() != get_meta("settings"):
			_note.text = "The settings changed. Update the preview again."
		else:
			_ready_project = Sprite.project(result, title_text, direction)
			_note.text = "%d pictures · %d × %d finished pixels · %s. The original stays available." % [result.frames.size(), result.size.x, result.size.y, _loop_text()]
			get_ok_button().disabled = not _ready_project
			_show_picture(int(_seek.value))
	if _playing:
		_elapsed += delta * 1000.0
		if _elapsed >= maxi(10, int(source.frames[int(_seek.value)].ms)):
			_elapsed = 0.0
			if _seek.value < _seek.max_value:
				_seek.value += 1
			elif _plays_left == 1:
				_toggle()
			else:
				if _plays_left > 1:
					_plays_left -= 1
				_seek.value = 0
	set_process(_playing or _worker != null)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
