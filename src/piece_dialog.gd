extends ConfirmationDialog

const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Operations = preload("res://src/art_operations.gd")
const Preview = preload("res://src/placement_preview.gd")
const UI = preload("res://src/studio_style.gd")
const PALETTE_PATH := "user://drawing-palettes.cfg"

var source: Image
var overview: Image
var extent: Vector2i
var origin: Vector2i
var kind := "place"
var suggested_name := "Artwork piece"
var choices: Array[String] = []
var accept_piece: Callable
var extra_controls: Callable
var placement_changed: Callable
var initial_transform := {}
var snap_step := 1
var replacement_help := ""
var picture: Image
var offset := Vector2i.ZERO
var inputs := {}
var _source_preview: Preview
var _result_preview: Preview
var _message: Label
var _action: OptionButton
var _name: LineEdit
var _worker: Thread
var _refresh := false
var _dirty := false
var _confirm: ConfirmationDialog
var _seed := Vector2i.ZERO
var _keep: Selection
var _remove: Selection
var _palettes := ConfigFile.new()
var _palette_menu: OptionButton
var _last_size := Vector2i.ZERO
var _syncing := false
var _background: Texture2D
var _front: Texture2D
var _show_drawing := true
var _preview_limit: Selection
var _layer_opacity := 1.0


func _ready() -> void:
	title = {"place": "Place artwork", "component": "Place reusable artwork", "transform": "Move or reshape artwork", "colors": "Change colors", "light": "Add light and shadows", "isolate": "Remove the background", "convert": "Turn a picture into pixel art"}.get(kind, "Preview artwork")
	max_size = Vector2i(890, 600)
	ok_button_text = "Apply"
	cancel_button_text = "Cancel"
	dialog_hide_on_ok = false
	confirmed.connect(_review_apply)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	var body := UI.column(self, 7)
	body.custom_minimum_size = Vector2(820, 470)
	var row := UI.row(body, 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_source_preview = _preview(row, "Original piece")
	_source_preview.extent = source.get_size()
	_source_preview.original = _texture(source)
	_source_preview.tool = 1
	_source_preview.pixel_pressed.connect(_sample)
	_source_preview.marked.connect(_mark)
	_result_preview = _preview(row, "Preview in drawing" if overview else "Preview")
	_result_preview.extent = extent
	if overview:
		_background = _texture(overview)
		_result_preview.original = _background
	_result_preview.moved.connect(func(delta: Vector2i) -> void: _set_position(_position() + delta))
	_result_preview.show_handle = not _separate_only() and kind in ["place", "transform", "convert", "component"]
	if _separate_only():
		_result_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_result_preview.tool = -1
	_result_preview.resized_by.connect(_resize_with_handle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 292
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	row.add_child(scroll)
	var margin := UI.margin(scroll, 4, 4, 10, 4)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var controls := UI.column(margin, 6)
	if extra_controls.is_valid():
		extra_controls.call(self, controls)
	if kind in ["place", "transform", "convert", "component"]:
		_build_transform(controls)
	if kind in ["place", "isolate"]:
		_build_isolation(controls)
	if kind in ["colors", "convert"]:
		_build_colors(controls)
	if kind == "light":
		_build_lighting(controls)
	var backdrop := _choice(controls, "Preview background", ["Checkerboard", "Light", "Dark"])
	backdrop.item_selected.connect(func(index: int) -> void:
		for preview in [_source_preview, _result_preview]:
			preview.backdrop = index
			preview.queue_redraw()
	)
	if overview:
		var compare := _toggle(controls, "Show existing drawing", true)
		compare.toggled.connect(func(value: bool) -> void:
			_show_drawing = value
			_result_preview.original = _background if value else null
			_result_preview.foreground = _front if value else null
			_result_preview.queue_redraw()
		)
	var footer := UI.row(body, 7)
	_action = _choice(footer, "", choices)
	_action.name = "PieceDestination"
	_name = LineEdit.new()
	_name.name = "PieceLayerName"
	_name.text = suggested_name
	_name.placeholder_text = "Layer name"
	_name.max_length = 80
	_name.custom_minimum_size.x = 180
	footer.add_child(_name)
	_message = UI.wrapped("", 13, UI.ACCENT)
	body.add_child(_message)
	_set_position(origin)
	_load_transform()
	set_process(true)
	_schedule()


func _preview(parent: Node, caption: String) -> Preview:
	var panel := UI.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := UI.column(UI.margin(panel, 6, 6, 6, 6), 5)
	column.add_child(UI.label(caption, 14, UI.TEXT, "heading"))
	var preview := Preview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(preview)
	return preview


func _texture(image: Image) -> Texture2D:
	if maxi(image.get_width(), image.get_height()) <= 720:
		return ImageTexture.create_from_image(image)
	var preview: Image = image.duplicate()
	var sample := (Vector2(image.get_size()) * (720.0 / maxi(image.get_width(), image.get_height()))).round().max(Vector2.ONE)
	preview.resize(int(sample.x), int(sample.y), Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(preview)


func _number(parent: Node, key: String, caption: String, low: float, high: float, value: float, step := 1.0) -> SpinBox:
	var row := UI.row(parent, 6)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var field := SpinBox.new()
	field.name = "Piece" + key.capitalize().replace(" ", "")
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = value
	field.custom_minimum_size.x = 82
	row.add_child(field)
	inputs[key] = field
	field.value_changed.connect(func(_next: float) -> void: _schedule())
	return field


func _choice(parent: Node, caption: String, labels: Array) -> OptionButton:
	if not caption.is_empty():
		parent.add_child(UI.label(caption, 13, UI.MUTED))
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in labels:
		field.add_item(item)
	parent.add_child(field)
	field.item_selected.connect(func(_next: int) -> void: _schedule())
	return field


func _toggle(parent: Node, caption: String, checked := false) -> CheckButton:
	var button := CheckButton.new()
	button.text = caption
	button.button_pressed = checked
	parent.add_child(button)
	button.toggled.connect(func(_next: bool) -> void: _schedule())
	return button


func _color(parent: Node, key: String, caption: String, default: Color) -> ColorPickerButton:
	var row := UI.row(parent)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var field := ColorPickerButton.new()
	field.color = default
	field.custom_minimum_size = Vector2(54, 31)
	row.add_child(field)
	inputs[key] = field
	field.color_changed.connect(func(_next: Color) -> void: _schedule())
	return field


func _build_transform(parent: Node) -> void:
	if _separate_only():
		parent.add_child(UI.wrapped("Choose the size and shape of the piece before opening it for editing.", 12))
	else:
		parent.add_child(UI.wrapped("Drag to place the proposal. Drag its corner to resize it, or type exact values below.", 12))
		_number(parent, "x", "Across", -4096, 4096, origin.x)
		_number(parent, "y", "Down", -4096, 4096, origin.y)
	_last_size = source.get_size()
	var wide := _number(parent, "width", "Width in pixels", 1, 4096, source.get_width())
	var tall := _number(parent, "height", "Height in pixels", 1, 4096, source.get_height())
	inputs.proportion = _toggle(parent, "Keep proportions", true)
	wide.value_changed.connect(_proportions.bind(true))
	tall.value_changed.connect(_proportions.bind(false))
	if kind == "convert":
		_number(parent, "detail", "Pixel detail", 1, Artwork.MAX_SIDE, maxi(source.get_width(), source.get_height()))
		return
	_number(parent, "angle", "Turn in degrees", -180, 180, 0)
	_number(parent, "shear", "Slide top edge", -4095, 4095, 0)
	inputs.flip_x = _toggle(parent, "Flip left to right")
	inputs.flip_y = _toggle(parent, "Flip top to bottom")
	_number(parent, "opacity", "Visibility (%)", 0, 100, 100)
	var crop := _choice(parent, "Trim edges", ["Keep full picture", "Trim pixels from edges"])
	inputs.crop = crop
	var section := UI.column(parent, 4)
	for edge in ["left", "top", "right", "bottom"]:
		_number(section, "trim_" + edge, "Trim " + edge, 0, 4095, 0)
	section.hide()
	crop.item_selected.connect(func(index: int) -> void: section.visible = index == 1)


func _load_transform() -> void:
	if initial_transform.is_empty() or not inputs.has("width"):
		return
	var size_value: Vector2i = initial_transform.size
	_last_size = size_value
	inputs.width.set_value_no_signal(size_value.x)
	inputs.height.set_value_no_signal(size_value.y)
	inputs.angle.set_value_no_signal(initial_transform.angle)
	inputs.shear.set_value_no_signal(initial_transform.shear)
	inputs.flip_x.set_pressed_no_signal(initial_transform.flip_x)
	inputs.flip_y.set_pressed_no_signal(initial_transform.flip_y)
	inputs.opacity.set_value_no_signal(float(initial_transform.get("opacity", 1.0)) * 100.0)
	var crop: Rect2i = initial_transform.crop
	if crop != Rect2i(Vector2i.ZERO, source.get_size()):
		inputs.crop.select(1)
		inputs.crop.item_selected.emit(1)
		inputs.trim_left.set_value_no_signal(crop.position.x)
		inputs.trim_top.set_value_no_signal(crop.position.y)
		inputs.trim_right.set_value_no_signal(source.get_width() - crop.end.x)
		inputs.trim_bottom.set_value_no_signal(source.get_height() - crop.end.y)


func _proportions(value: float, width: bool) -> void:
	if _syncing:
		return
	_syncing = true
	if inputs.proportion.button_pressed:
		if width:
			inputs.height.value = roundi(value * _last_size.y / _last_size.x)
		else:
			inputs.width.value = roundi(value * _last_size.x / _last_size.y)
	_syncing = false


func _resize_with_handle(delta: Vector2i) -> void:
	if not inputs.has("width"):
		return
	if inputs.proportion.button_pressed:
		inputs.width.value += delta.x if absi(delta.x) >= absi(delta.y) else roundi(delta.y * _last_size.x / float(_last_size.y))
	else:
		inputs.width.value += delta.x
		inputs.height.value += delta.y


func _build_isolation(parent: Node) -> void:
	if kind == "place":
		inputs.isolate = _toggle(parent, "Remove background")
	parent.add_child(UI.wrapped("Choose a color on the original. Connected removal leaves matching colors inside the subject when an edge separates them.", 12))
	inputs.connected = _toggle(parent, "Only connected pixels", true)
	_number(parent, "tolerance", "Similar colors (%)", 0, 100, 0)
	inputs.cleanup = _toggle(parent, "Clean stray edge pixels")
	var mark := _choice(parent, "Click or drag on the original", ["Pick background color", "Mark a region to keep", "Mark a region to remove"])
	mark.item_selected.connect(func(index: int) -> void: _source_preview.tool = index + 1)
	parent.add_child(UI.button("Clear keep and remove marks", "Forget the regions you marked on the original.", func() -> void:
		_keep = null
		_remove = null
		_source_preview.marks.clear()
		_source_preview.queue_redraw()
		_schedule()
	))


func _build_colors(parent: Node) -> void:
	if kind == "colors":
		inputs.replace = _toggle(parent, "Replace a color")
		_color(parent, "from", "Color to replace", source.get_pixel(0, 0))
		_color(parent, "to", "New color", Color("#dfac71"))
		_number(parent, "tolerance", "Similar colors (%)", 0, 100, 0)
	_number(parent, "brightness", "Brightness", -100, 100, 0)
	_number(parent, "saturation", "Color intensity (%)", 0, 200, 100)
	_number(parent, "hue", "Shift colors (degrees)", -180, 180, 0)
	_number(parent, "contrast", "Contrast (%)", 0, 250, 100)
	_number(parent, "levels", "Color limit (0 to keep original)", 0, 1024, 0)
	inputs.dither = _toggle(parent, "Blend with alternating pixels")
	parent.add_child(UI.wrapped("Alternating pixels can soften jumps between colors in a small palette.", 12))
	if kind == "convert":
		inputs.cleanup = _toggle(parent, "Remove stray and faint pixels")
		inputs.outline = _toggle(parent, "Add a dark outline")
	_build_palettes(parent)


func _build_palettes(parent: Node) -> void:
	_palettes.load(PALETTE_PATH)
	_palette_menu = _choice(parent, "Match a color palette", ["Original colors", "Suggest from picked color"] + Operations.MATERIALS.keys() + Array(_palettes.get_sections()))
	var palette := LineEdit.new()
	palette.placeholder_text = "#6e382f #a85944 #de9c6f"
	palette.tooltip_text = "Type or paste color codes separated by spaces. Add your own with the color button."
	palette.max_length = 310
	parent.add_child(palette)
	inputs.palette = palette
	palette.text_changed.connect(func(_value: String) -> void: _schedule())
	_palette_menu.item_selected.connect(_load_palette)
	var swatches := UI.row(parent, 5)
	var color := _color(swatches, "swatch", "", Color("#dfac71"))
	swatches.add_child(UI.button("Add color", "Add the chosen color to the editable palette.", func() -> void:
		palette.text = (palette.text + " #" + color.color.to_html(false)).strip_edges()
		_schedule()
	))
	var save_name := LineEdit.new()
	save_name.placeholder_text = "Name your palette"
	save_name.max_length = 50
	parent.add_child(save_name)
	parent.add_child(UI.button("Save palette", "Keep these colors for other drawings.", _save_palette.bind(save_name)))


func _load_palette(index: int) -> void:
	var label := _palette_menu.get_item_text(index)
	if index == 0:
		inputs.palette.text = ""
	elif index == 1:
		inputs.palette.text = Operations.suggested_colors(source.get_pixelv(_seed))
	elif Operations.MATERIALS.has(label):
		inputs.palette.text = " ".join(Operations.MATERIALS[label])
	else:
		inputs.palette.text = _palettes.get_value(label, "colors", "")
	_schedule()


func _save_palette(field: LineEdit) -> void:
	var label := field.text.strip_edges().replace("[", "").replace("]", "")
	if label.is_empty() or label in ["Original colors", "Suggest from picked color"] or Operations.MATERIALS.has(label) or Operations.palette_from_text(inputs.palette.text).is_empty():
		_message.text = "Choose a new palette name and at least one color."
		return
	var existed := _palettes.has_section(label)
	_palettes.set_value(label, "colors", inputs.palette.text)
	var error := Artwork.write_local(PALETTE_PATH, _palettes.encode_to_text().to_utf8_buffer())
	if error == OK and not existed:
		_palette_menu.add_item(label)
	_message.text = "Palette saved on this computer." if error == OK else "The palette could not be saved."


func _build_lighting(parent: Node) -> void:
	parent.add_child(UI.wrapped("Add a simple edge highlight, outline, or cast shadow. You can also draw details by hand after applying it.", 12))
	inputs.effect = _choice(parent, "Effect", ["Outline", "Cast shadow", "Edge highlight", "Edge shadow"])
	inputs.direction = _choice(parent, "Light comes from", ["Upper left", "Above", "Upper right", "Right", "Lower right", "Below", "Lower left", "Left"])
	_number(parent, "thickness", "Width in pixels", 1, 16, 1)
	_number(parent, "strength", "Strength (%)", 0, 100, 90)
	_color(parent, "ink", "Effect color", Color("#312539"))
	inputs.separate = _toggle(parent, "Show only the effect")


func _sample(point: Vector2i) -> void:
	_seed = point.clamp(Vector2i.ZERO, source.get_size() - Vector2i.ONE)
	if inputs.has("from"):
		inputs.from.color = source.get_pixelv(_seed)
		inputs.replace.set_pressed_no_signal(true)
	_schedule()


func _mark(area: Rect2i) -> void:
	if not area.has_area():
		return
	var mark: Selection = Selection.rectangle(area)
	if _source_preview.marks.size() < 100:
		_source_preview.marks.append({"area": area, "ink": Color("#7be4e9") if _source_preview.tool == 2 else Color("#ea9e99")})
	_source_preview.queue_redraw()
	if _source_preview.tool == 2:
		_keep = _keep.combine(mark, 1) if _keep else mark
		if _remove:
			_remove = _remove.combine(mark, 2)
	else:
		_remove = _remove.combine(mark, 1) if _remove else mark
		if _keep:
			_keep = _keep.combine(mark, 2)
	_schedule()


func _number_value(key: String, default: float) -> float:
	return inputs[key].value if inputs.has(key) else default


func _flag(key: String, default := false) -> bool:
	return inputs[key].button_pressed if inputs.has(key) else default


func _position() -> Vector2i:
	return Vector2i(int(_number_value("x", origin.x)), int(_number_value("y", origin.y)))


func _separate_only() -> bool:
	return not overview and choices.size() == 1 and choices[0] == "Open as a separate drawing"


func _set_position(point: Vector2i, snap := true) -> void:
	if snap and snap_step > 1:
		point = Vector2i((Vector2(point) / snap_step).round()) * snap_step
	if inputs.has("x"):
		inputs.x.set_value_no_signal(point.x)
		inputs.y.set_value_no_signal(point.y)
	_placement_changed()


func set_drawing_layers(back: Image, front: Image, selection: Selection, layer_opacity: float) -> void:
	_background = _texture(back) if back else null
	_front = _texture(front) if front else null
	_preview_limit = selection
	_layer_opacity = layer_opacity
	_result_preview.original = _background if _show_drawing else null
	_result_preview.foreground = _front if _show_drawing else null
	_placement_changed()


func _placement_changed() -> void:
	_result_preview.position_in_drawing = _position() + offset
	if picture and _separate_only():
		_result_preview.extent = picture.get_size()
		_result_preview.position_in_drawing = Vector2i.ZERO
	_result_preview.opacity = _number_value("opacity", 100) / 100.0 * _layer_opacity
	if picture and _preview_limit:
		var dimensions := picture.get_size()
		var scale := minf(1.0, 512.0 / maxi(dimensions.x, dimensions.y))
		var size := Vector2i((Vector2(dimensions) * scale).round()).max(Vector2i.ONE)
		var masked := Artwork.blank(size)
		var ratio := Vector2(dimensions) / Vector2(size)
		for y in size.y:
			for x in size.x:
				var at := Vector2i(Vector2(x + 0.5, y + 0.5) * ratio)
				if _preview_limit.includes(_result_preview.position_in_drawing + at):
					masked.set_pixel(x, y, picture.get_pixelv(at))
		_result_preview.picture = ImageTexture.create_from_image(masked)
	elif picture:
		_result_preview.picture = _texture(picture)
	if placement_changed.is_valid():
		placement_changed.call(self)
	_result_preview.queue_redraw()


func _schedule() -> void:
	_dirty = true
	if _message:
		_message.text = "Updating the preview on this computer…"
		get_ok_button().disabled = true
	if not _refresh:
		_refresh = true
		get_tree().create_timer(0.14).timeout.connect(func() -> void: _refresh = false)


func _settings() -> Dictionary:
	var dimensions := Vector2i(int(_number_value("width", source.get_width())), int(_number_value("height", source.get_height())))
	var detail := int(_number_value("detail", 96))
	var crop := Rect2i(Vector2i.ZERO, source.get_size())
	if inputs.has("crop") and inputs.crop.selected == 1:
		crop.position = Vector2i(int(inputs.trim_left.value), int(inputs.trim_top.value))
		crop.size -= crop.position + Vector2i(int(inputs.trim_right.value), int(inputs.trim_bottom.value))
	return {
		"crop": crop, "size": dimensions, "angle": _number_value("angle", 0), "shear": int(_number_value("shear", 0)),
		"flip_x": _flag("flip_x"), "flip_y": _flag("flip_y"),
		"isolate": _flag("isolate", kind == "isolate"), "seed": _seed, "keep": _keep, "remove": _remove,
		"tolerance": _number_value("tolerance", 0) / 100.0, "connected": _flag("connected", true), "cleanup": _flag("cleanup"),
		"replace": _flag("replace"), "from": inputs.from.color if inputs.has("from") else Color.BLACK, "to": inputs.to.color if inputs.has("to") else Color.WHITE,
		"brightness": _number_value("brightness", 0) / 100.0, "contrast": _number_value("contrast", 100) / 100.0,
		"saturation": _number_value("saturation", 100) / 100.0, "hue": _number_value("hue", 0) / 360.0,
		"palette": inputs.palette.text if inputs.has("palette") else "", "levels": int(_number_value("levels", 0)), "dither": _flag("dither"),
		"detail": Vector2i((Vector2(source.get_size()) * (float(detail) / maxi(source.get_width(), source.get_height()))).round()).max(Vector2i.ONE), "outline": _flag("outline"),
		"effect": inputs.effect.selected if inputs.has("effect") else 0,
		"direction": [Vector2i(-1, -1), Vector2i.UP, Vector2i(1, -1), Vector2i.RIGHT, Vector2i.ONE, Vector2i.DOWN, Vector2i(-1, 1), Vector2i.LEFT][inputs.direction.selected if inputs.has("direction") else 0],
		"ink": inputs.ink.color if inputs.has("ink") else Color.BLACK, "strength": _number_value("strength", 100) / 100.0,
		"thickness": int(_number_value("thickness", 1)), "separate": _flag("separate"),
	}


static func _calculate(image: Image, operation: String, settings: Dictionary) -> Dictionary:
	if not Artwork.memory_available(Artwork.pixel_bytes(image.get_size()) * 6 + Artwork.pixel_bytes(settings.size) * 2):
		return {"error": "This preview needs more memory. Try a smaller area or close another app."}
	match operation:
		"colors":
			var adjusted := Operations.colors(image, settings)
			return {"picture": adjusted, "offset": Vector2i.ZERO} if adjusted else {"error": "This color adjustment needs more memory. Try a smaller selection or close another app."}
		"light": return Operations.lighting(image, settings)
		"isolate": return {"picture": Operations.isolate(image, settings), "offset": Vector2i.ZERO}
		"convert": return Operations.convert_picture(image, settings)
		_:
			if settings.isolate:
				image = Operations.isolate(image, settings)
			return Operations.transform(image, settings)


func _process(_delta: float) -> void:
	if _worker:
		if _worker.is_alive():
			return
		var outcome: Dictionary = _worker.wait_to_finish()
		_worker = null
		if not _dirty:
			_show(outcome)
	if _dirty and not _refresh:
		_dirty = false
		_worker = Thread.new()
		if _worker.start(_calculate.bind(source, kind, _settings())) != OK:
			_worker = null
			_show({"error": "The preview could not start. Close another app and try again."})


func _show(outcome: Dictionary) -> void:
	picture = outcome.get("picture")
	_message.text = outcome.get("error", "Preview ready. Your drawing changes when you choose Apply.")
	get_ok_button().disabled = picture == null
	if not picture:
		return
	offset = outcome.offset
	_result_preview.proposal_size = picture.get_size()
	_placement_changed()


func _review_apply() -> void:
	if not picture or _dirty or _worker or is_instance_valid(_confirm):
		return
	var action := choices[_action.selected]
	var destination := Rect2i(Vector2i.ZERO, extent)
	var proposed := Rect2i(_position() + offset, picture.get_size())
	if action != "Open as a separate drawing" and not destination.intersects(proposed):
		_message.text = "Move at least part of the proposal into the drawing first."
		return
	var clipped := action != "Open as a separate drawing" and not destination.encloses(proposed)
	if not clipped and not action.begins_with("Replace") and not action.begins_with("Update"):
		_apply(action)
		return
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Apply this change?"
	var change := "This replaces pixels on the selected layer. You can undo the change." if action.begins_with("Replace") else "Move the piece inward to keep all of it."
	if action.begins_with("Update"):
		change = "This replaces the artwork in this placed copy with the current library version. You can undo the change."
	_confirm.dialog_text = ("Pixels outside the drawing will be trimmed. " if clipped else "") + (replacement_help if action.begins_with("Replace") and not replacement_help.is_empty() else change)
	_confirm.ok_button_text = "Apply change"
	_confirm.confirmed.connect(func() -> void: _confirm.queue_free(); _apply(action))
	_confirm.canceled.connect(_confirm.queue_free)
	add_child(_confirm)
	_confirm.popup_centered()


func _apply(action: String) -> void:
	var issue: String = accept_piece.call(action, picture, _position() + offset, _name.text, _number_value("opacity", 100) / 100.0)
	if issue.is_empty():
		queue_free()
	else:
		_message.text = issue


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
