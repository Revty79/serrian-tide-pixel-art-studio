extends ConfirmationDialog

const UI = preload("res://src/studio_style.gd")
const Sprite = preload("res://src/animated_sprite.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Preview = preload("res://src/assisted_preview.gd")
const Task = preload("res://src/conversion_task.gd")
const Finish = preload("res://src/sprite_finishing.gd")
const Demo = preload("res://src/demo_art.gd")

var source := {}
var target_size := Vector2i.ZERO
var title_text := "Imported animation"
var direction := ""
var movement_name := ""
var stage_plan := ""
var character_name := ""
var reference: Image
var still := false
var append_to := ""
var saved_guides := {}
var saved_preparation := {}
var requested := {}
var approval_direction := ""
var keep: Callable
var save_original: Callable
var _worker: Thread
var _task: Task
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
var _method: OptionButton
var _tolerance: SpinBox
var _fringe: SpinBox
var _specks: CheckButton
var _ignore: CheckButton
var _padding: SpinBox
var _scale: OptionButton
var _align: CheckButton
var _center: SpinBox
var _ground: SpinBox
var _character_height: SpinBox
var _origin_x: SpinBox
var _origin_y: SpinBox
var _steady: CheckButton
var _palette: CheckButton
var _comparison: OptionButton
var _crop_box := Rect2i()
var _protect_box := Rect2i()
var _mark: OptionButton
var _accept_crop: CheckButton
var _accept_smaller: CheckButton
var _append: CheckButton
var _approve_reference: Button
var _live: CheckButton
var _live_delay: Timer
var _visual := {}
var _loop: OptionButton
var _finished_name: LineEdit
var _status_detail: Label
var _stop: Button
var _show_guides: CheckButton
var _scenery: ImageTexture
var _elapsed := 0.0
var _plays_left := 0
var _last := -1
var _playing := false


func _ready() -> void:
	title = "Preview and finish the picture" if still else "Preview and finish the animation"
	ok_button_text = "Open editable drawing" if still else "Open editable animation"
	dialog_hide_on_ok = false
	max_size = Vector2i(900, 585)
	var body := UI.column(self, 6)
	body.custom_minimum_size = Vector2(780, 440)
	_note = UI.wrapped("%d returned pictures · %d × %d pixels · %s" % [source.frames.size(), source.size.x, source.size.y, _loop_text()], 14)
	body.add_child(_note)
	_status_detail = UI.wrapped("", 12)
	body.add_child(_status_detail)
	var display := UI.row(body, 9)
	display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := UI.column(display, 5)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pictures := UI.row(stage, 8)
	pictures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_before = _preview(pictures, "Original picture" if still else "Returned picture")
	_after = _preview(pictures, "Finished sprite")
	var playback := UI.row(stage, 6)
	_play = UI.button("Play", "Preview the returned timing and loop.", _toggle)
	playback.add_child(_play)
	_play.visible = not still
	_seek = HSlider.new()
	_seek.name = "ImportAnimationSeek"
	_seek.max_value = source.frames.size() - 1
	_seek.step = 1
	_seek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek.value_changed.connect(func(index: float) -> void: _show_picture(int(index)))
	playback.add_child(_seek)
	_seek.visible = not still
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
	_append = _check(settings, "Add to " + append_to.left(23))
	_append.tooltip_text = "Keep this as a new movement in the current animation. Uncheck to open a separate project."
	_append.visible = not append_to.is_empty()
	_append.button_pressed = _append.visible
	_finished_name = LineEdit.new()
	_finished_name.max_length = 100
	_finished_name.text = title_text
	_finished_name.tooltip_text = "Name this editable drawing or animation."
	settings.add_child(_finished_name)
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
	_method = _choices(settings, ["Clear from outside edges", "Clear matching color anywhere"])
	_method.tooltip_text = "Outside edges leave enclosed matching details in place. Anywhere can remove matching details inside the artwork."
	_tolerance = _number(settings, "Color tolerance (%)", 0, 100, 8)
	_fringe = _number(settings, "Remove edge halo (0–4)", 0, 4, 0)
	_fringe.tooltip_text = "Clear faint light or dark rims similar to the chosen background. Check thin marks at stronger settings."
	_specks = _check(settings, "Remove isolated dots")
	_ignore = _check(settings, "Ignore dots when trimming")
	_mark = _choices(settings, ["Inspect picture", "Drag a shared crop", "Drag an area to protect", "Pick background color", "Pick a color to keep"])
	_mark.item_selected.connect(_mark_changed)
	_before.selection_changed.connect(_mark_area)
	_before.pixel_picked.connect(_pick_color)
	settings.add_child(UI.button("Reset areas and cleanup", "Restore original pixels and remove any marked areas.", _reset_cleanup))
	_padding = _number(settings, "Clear margin (pixels)", 0, 4096, 0)
	_scale = _choices(settings, Finish.BASIS)
	_scale.set_item_disabled(1, reference == null)
	_scale.set_item_disabled(2, reference == null)
	_character_height = _number(settings, "Custom visible height", 1, 4096, target_size.y)
	_align = _check(settings, "Align to feet and center")
	_center = _number(settings, "Center X (−1 suggests)", -1, 4095, -1)
	_ground = _number(settings, "Ground Y (−1 suggests)", -1, 4095, -1)
	_origin_x = _number(settings, "Origin X (−1 suggests)", -1, 4095, -1)
	_origin_y = _number(settings, "Origin Y (−1 suggests)", -1, 4095, -1)
	_show_guides = _check(settings, "Show ground and origin guides")
	_show_guides.button_pressed = true
	_show_guides.toggled.connect(func(_enabled: bool) -> void: _show_picture(int(_seek.value)))
	if saved_guides.get("enabled", false):
		_align.set_pressed_no_signal(true)
		_center.set_value_no_signal(saved_guides.origin[0])
		_ground.set_value_no_signal(saved_guides.ground)
		_origin_x.set_value_no_signal(saved_guides.origin[0])
		_origin_y.set_value_no_signal(saved_guides.origin[1])
		_crop.set_pressed_no_signal(true)
		if reference:
			_scale.select(1)
	if not saved_preparation.is_empty():
		_crop.set_pressed_no_signal(saved_preparation.get("trim", _crop.button_pressed))
		_align.set_pressed_no_signal(saved_preparation.get("align", _align.button_pressed))
		_ignore.set_pressed_no_signal(saved_preparation.get("ignore_noise", false))
		_specks.set_pressed_no_signal(saved_preparation.get("remove_specks", false))
		_center.set_value_no_signal(saved_preparation.get("center", _center.value))
		_padding.set_value_no_signal(saved_preparation.get("margin", 0))
		if still and saved_preparation.has("standing_height"):
			_scale.select(4)
			_character_height.set_value_no_signal(saved_preparation.standing_height)
		elif not still and reference:
			var preset: String = requested.get("preset", "")
			var default_mode := 1 if preset in ["Walking", "Running", "Sprinting", "Sneaking"] else 3
			var choice := int(saved_preparation.get("scale_mode", default_mode))
			_scale.select(default_mode if choice == 4 else choice)
	_steady = _check(settings, "Steady horizontal position")
	_steady.visible = not still
	_steady.tooltip_text = "Only use for a fixed-camera action. It can remove deliberate side-to-side travel."
	_palette = _check(settings, "Use reference colors")
	_palette.visible = reference != null
	_palette.set_pressed_no_signal(reference != null and saved_preparation.get("reference_palette", false))
	_accept_crop = _check(settings, "Accept cutting visible pixels")
	_accept_crop.tooltip_text = "Review potentially cut artwork before keeping it."
	_accept_smaller = _check(settings, "Keep this smaller visible size")
	_accept_smaller.toggled.connect(func(_enabled: bool) -> void: _allow_accept())
	settings.add_child(UI.button("Use space needed for the chosen scale", "Increase finished width or height to fit the current shared crop without shrinking the character.", func() -> void:
		if _visual.has("geometry"):
			var desired: Vector2i = _visual.geometry.required
			_width.value = maxi(int(_width.value), desired.x)
			_height.value = maxi(int(_height.value), desired.y)
	))
	if not approval_direction.is_empty():
		title = "Finish the " + approval_direction + " reference"
		_approve_reference = add_button("Approve " + approval_direction + " reference", true, "approve_reference")
		_approve_reference.pressed.connect(func() -> void:
			if _ready_project and not get_ok_button().disabled:
				_ready_project.set_meta("approve_reference", true)
				_keep()
		)
	_comparison = _choices(settings, ["Compare with original", "Reference next to result", "Reference over result", "Previous finished picture over result"])
	_comparison.set_item_disabled(1, reference == null)
	_comparison.set_item_disabled(2, reference == null)
	_comparison.set_item_disabled(3, still)
	_comparison.item_selected.connect(func(_index: int) -> void:
		_mark.select(0)
		_mark_changed(0)
	)
	_loop = _choices(settings, ["Keep returned repeat setting", "Repeat continuously", "Play once"])
	_loop.visible = not still
	var backdrop := _choices(settings, ["Checker background", "White background", "Black background", "Choose a background color", "Sample game scenery"])
	var background_preview := ColorPickerButton.new()
	background_preview.color = Color("#597485")
	background_preview.text = "Preview color"
	background_preview.visible = false
	settings.add_child(background_preview)
	backdrop.item_selected.connect(func(index: int) -> void:
		background_preview.visible = index == 3
		if index == 4 and not _scenery:
			_scenery = ImageTexture.create_from_image(Demo.landscape().composite())
		for preview in [_before, _after]:
			preview.scenery = _scenery if index == 4 else null
		_show_backdrop([Color.TRANSPARENT, Color.WHITE, Color.BLACK, background_preview.color, Color.TRANSPARENT][index])
	)
	background_preview.color_changed.connect(_show_backdrop)
	_live = _check(settings, "Update preview while I adjust")
	_live.button_pressed = source.size.x * source.size.y * source.frames.size() <= 2097152
	_live.toggled.connect(func(enabled: bool) -> void:
		if enabled:
			_live_delay.start()
	)
	_live_delay = Timer.new()
	_live_delay.one_shot = true
	_live_delay.wait_time = 0.38
	_live_delay.timeout.connect(_prepare)
	add_child(_live_delay)
	var actions := UI.row(body, 6)
	var update := UI.button("Update local preview", "Apply one shared fit and palette to every picture.", _prepare, "primary")
	update.name = "ImportAnimationPrepare"
	actions.add_child(update)
	_stop = UI.button("Stop preview", "Stop local processing and keep the original.", func() -> void:
		if _task:
			_task.cancel()
		_live_delay.stop()
	)
	_stop.hide()
	actions.add_child(_stop)
	if save_original.is_valid():
		actions.add_child(UI.button("Save original GIF", "Keep a copy of the original animation unchanged.", save_original))
	for field in [_width, _height, _colors, _tolerance, _fringe, _padding, _center, _ground, _origin_x, _origin_y, _character_height]:
		field.value_changed.connect(func(_value: float) -> void: _invalidate())
	for check in [_crop, _clear, _protect, _specks, _ignore, _align, _steady, _palette, _accept_crop]:
		check.toggled.connect(func(_value: bool) -> void: _invalidate())
	for picker in [_background, _color]:
		picker.color_changed.connect(func(_value: Color) -> void: _invalidate())
	for choices in [_method, _scale]:
		choices.item_selected.connect(func(_index: int) -> void: _invalidate())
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


func _choices(parent: Node, values: Array) -> OptionButton:
	var control := OptionButton.new()
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for value: String in values:
		control.add_item(value)
	parent.add_child(control)
	return control


func _show_backdrop(color: Color) -> void:
	for preview in [_before, _after]:
		preview.backdrop = color
		preview.queue_redraw()


func _mark_changed(index: int) -> void:
	if index > 0:
		_comparison.select(0)
	_before.allow_selection = index == 1 or index == 2
	_before.pick_color = index == 3 or index == 4
	_before.selection = _crop_box if index == 1 else (_protect_box if index == 2 else Rect2i())
	_show_picture(int(_seek.value))


func _mark_area(area: Rect2i) -> void:
	if _mark.selected == 1:
		_crop_box = area
	elif _mark.selected == 2:
		_protect_box = area
	else:
		return
	_invalidate()


func _pick_color(color: Color) -> void:
	if _mark.selected == 3:
		_background.color = color
		_clear.button_pressed = true
	elif _mark.selected == 4:
		_color.color = color
		_protect.button_pressed = true
	_invalidate()


func _reset_cleanup() -> void:
	for check in [_clear, _crop, _protect, _specks, _ignore, _accept_crop]:
		check.set_pressed_no_signal(false)
	_crop_box = Rect2i()
	_protect_box = Rect2i()
	_background.color = Color.WHITE
	_method.select(0)
	_tolerance.set_value_no_signal(8)
	_fringe.set_value_no_signal(0)
	_mark.select(0)
	_mark_changed(0)
	_invalidate()


func _loop_text() -> String:
	return "Repeats continuously" if source.plays == 0 else ("Plays once" if source.plays == 1 else "Plays %d times" % source.plays)


func _invalidate() -> void:
	_ready_project = null
	get_ok_button().disabled = true
	if not _visual.is_empty():
		_status_detail.text = "Earlier preview. Update to see the new settings."
	if _live.button_pressed:
		_live_delay.start()


func _prepare() -> void:
	if _worker:
		return
	_live_delay.stop()
	var args := _current_settings()
	set_meta("settings", args)
	_note.text = "Preparing every picture locally…"
	_worker = Thread.new()
	_task = Task.new()
	if _worker.start(Sprite.prepare.bind(source, args[0], args[1], _task)) != OK:
		_worker = null
		_note.text = "The preview could not start. Try a smaller size."
		return
	_stop.show()
	set_process(true)


func _current_settings() -> Array:
	var locked := [int(_color.color.to_rgba32() >> 8)] if _protect.button_pressed else []
	var colors := int(_colors.value)
	if _palette.button_pressed and colors == 0:
		colors = 32
	return [Vector2i(int(_width.value), int(_height.value)), {"crop": _crop.button_pressed, "colors": colors,
		"background_method": _method.selected + 1 if _clear.button_pressed else 0, "background": _background.color, "tolerance": _tolerance.value / 100.0,
		"locked": locked, "protected_color": _color.color if _protect.button_pressed else Color.TRANSPARENT, "manual_crop": _crop_box, "protection": _protect_box,
		"fringe": int(_fringe.value), "remove_specks": int(_specks.button_pressed), "ignore_noise": _ignore.button_pressed, "padding": int(_padding.value),
		"scale_mode": _scale.selected, "reference": reference, "reference_palette": _palette.button_pressed, "align": _align.button_pressed, "center": int(_center.value),
		"ground": int(_ground.value), "origin_x": int(_origin_x.value), "origin_y": int(_origin_y.value), "steady_x": _steady.button_pressed,
		"character_height": int(_character_height.value), "allow_clipping": _accept_crop.button_pressed}]


func _keep() -> void:
	if not _ready_project:
		return
	var result := _ready_project
	if still:
		var preparation: Dictionary = saved_preparation.duplicate(true)
		var prepared_picture := Render.picture(result.sequence(), 0, result.dimensions)
		if prepared_picture:
			preparation.merge(Project.Preparation.measure(prepared_picture), true)
		preparation.merge({"align": _align.button_pressed, "trim": _crop.button_pressed, "ignore_noise": _ignore.button_pressed,
			"remove_specks": _specks.button_pressed, "reference_palette": _palette.button_pressed,
			"center": int(_center.value) if _center.value >= 0 else preparation.get("center", result.dimensions.x / 2),
			"ground": result.guides.ground, "origin": result.guides.origin, "margin": int(_padding.value), "scale_mode": _scale.selected}, true)
		if not approval_direction.is_empty():
			preparation.view = approval_direction
		result.set_meta("finished_preparation", Project.Preparation.clean(preparation, result.dimensions))
	elif not requested.is_empty():
		result.sequence().requested = requested.duplicate(true)
	var groups: Array = source.get("groups", [])
	if not groups.is_empty():
		result = null
		for group in groups:
			var data := _visual.merged({"frames": _visual.frames.slice(group.start, group.start + group.count), "plays": group.plays}, true)
			var movement := Sprite.project(data, title_text, group.direction)
			if not movement:
				_note.text = "This copy could not be kept. Try fewer pictures or movements."
				return
			movement.describe_sequence(group.name, movement.sequence().direction, group.description)
			if _loop.selected != 0:
				movement.set_play_count(0 if _loop.selected == 1 else 1)
			if result == null:
				result = movement
			elif not result.append_movement(movement):
				_note.text = result.edit_problem
				return
	if not _finished_name.text.strip_edges().is_empty():
		result.name = _finished_name.text.strip_edges()
	if groups.is_empty() and _loop.selected != 0:
		result.set_play_count(0 if _loop.selected == 1 else 1)
	result.set_meta("append_movement", _append.button_pressed)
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
	_before.show_picture(reference if _comparison.selected == 1 else picture)
	_after.comparison = null
	_after.ground = -1
	_after.anchor = Vector2i(-1, -1)
	if _ready_project:
		if _mark.selected == 0 and _comparison.selected != 1 and (_crop.button_pressed or _crop_box.has_area()):
			_before.allow_selection = false
			_before.crop_guide = _visual.crop
		else:
			_before.crop_guide = Rect2i()
		_before.queue_redraw()
		var finished := Render.picture(_ready_project.sequence(), index, _ready_project.dimensions, 0 if _actual.button_pressed else 440)
		_after.show_picture(finished)
		if finished and _show_guides.button_pressed and _ready_project.guides.enabled:
			var ratio := Vector2(finished.get_size()) / Vector2(_ready_project.dimensions)
			_after.ground = floori(_ready_project.guides.ground * ratio.y)
			_after.anchor = Vector2i(Vector2(_ready_project.guides.origin[0], _ready_project.guides.origin[1]) * ratio)
		if _comparison.selected == 2 and reference and reference.get_size() == _ready_project.dimensions:
			_after.comparison = ImageTexture.create_from_image(reference)
		elif _comparison.selected == 3 and source.frames.size() > 1:
			var previous := Render.picture(_ready_project.sequence(), posmod(index - 1, source.frames.size()), _ready_project.dimensions, 440)
			_after.comparison = ImageTexture.create_from_image(previous) if previous else null
		var area: Rect2i = _visual.bounds[index]
		var visible: Vector2i = _visual.geometry.visible
		var master_bounds: Rect2i = _visual.geometry.reference_bounds
		_note.text = "Picture %d/%d · %d ms · %d × %d finished pixels · %s" % [index + 1, source.frames.size(), source.frames[index].ms, _ready_project.dimensions.x, _ready_project.dimensions.y, _loop_text()]
		var margins: Vector2i = _ready_project.dimensions - area.end
		_status_detail.text = "Visible %d × %d · Source typically %d × %d · Shared scale %.1f%%\nClear space left/right %d/%d, top/bottom %d/%d pixels." % [area.size.x, area.size.y, visible.x, visible.y, 100.0 * _visual.geometry.scale, area.position.x, margins.x, area.position.y, margins.y]
		if master_bounds.has_area():
			_status_detail.text += " Reference %d × %d." % [master_bounds.size.x, master_bounds.size.y]
		if _visual.clipping > 0:
			_status_detail.text += " %d pictures may be cut." % _visual.clipping
		elif _visual.geometry.limited:
			_status_detail.text += " The chosen scale needs %d × %d. Expand the picture or confirm a smaller visible size." % [_visual.geometry.required.x, _visual.geometry.required.y]
		var cleared: float = _visual.get("cleanup_sample", -1.0)
		if cleared >= 0.0:
			if cleared < 0.015:
				_status_detail.text += "\nLittle visible change in the sampled areas. Pick a color from the original background and check any protected color or area."
			else:
				_status_detail.text += "\nAbout %d%% of sampled visible pixels became clear. Check the outline and pale details on a dark preview." % roundi(cleared * 100.0)
			if _method.selected == 1:
				_status_detail.text += " Edge cleanup follows connected color. Enclosed patches can remain."
			elif _method.selected == 2:
				_status_detail.text += " Whole-picture cleanup can remove matching clothing or highlights. Protect those areas before keeping the result."
			if area.size == Vector2i.ZERO:
				_status_detail.text += " This picture is completely clear."
	_after.queue_redraw()


func _process(delta: float) -> void:
	if _worker and _worker.is_alive():
		_note.text = _task.status()
	if _worker and not _worker.is_alive():
		var result: Dictionary = _worker.wait_to_finish()
		_worker = null
		_stop.hide()
		if result.has("cancelled"):
			_note.text = "Preview stopped. Your artwork is unchanged."
		elif result.has("error"):
			_note.text = result.error
		elif _current_settings() != get_meta("settings"):
			_note.text = "The settings changed. Update the preview again."
			if _live.button_pressed:
				_live_delay.start()
		else:
			_ready_project = Sprite.project(result, title_text, direction)
			_visual = result
		if _ready_project:
			if not movement_name.is_empty():
				_ready_project.describe_sequence(movement_name, _ready_project.sequence().direction, "")
			if not stage_plan.is_empty():
				_ready_project.set_movement_plan(stage_plan)
			_allow_accept()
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
		_task.cancel()
		_worker.wait_to_finish()


func _allow_accept() -> void:
	get_ok_button().disabled = not _ready_project or (_visual.clipping > 0 and not _accept_crop.button_pressed) or (_visual.geometry.limited and not _accept_crop.button_pressed and not _accept_smaller.button_pressed)
	if _approve_reference:
		_approve_reference.disabled = get_ok_button().disabled
