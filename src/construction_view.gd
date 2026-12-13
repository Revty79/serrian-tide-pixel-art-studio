extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Construction = preload("res://src/character_construction.gd")
const Preview = preload("res://src/construction_preview.gd")
const Artwork = preload("res://src/artwork.gd")
const STEPS := ["Start", "Body shape", "Outline", "Colors", "Light", "Finish"]
const GUIDANCE := [
	["Start on an empty page", "Choose the size, proportions, and view. These choices set the space and the overall shape.", "Lay out starting shapes places simple editable parts. You can use Undo and start over. Next you will move and reshape them."],
	["Build the body shape", "The size and position of the parts give the character its shape. Pick a part in the list or on the preview.", "Drag a part to move it, or change its measurements. Match the other side if you want symmetry. Undo restores the last change. Next, turn the shapes into pixels."],
	["Connect the shape and make pixels", "Look for spaces where a joint should connect. Connecting the body gives you one clear outline.", "Connect the joints brings the parts together. Set the line thickness, or go back to move a part. Undo restores the previous shape. Next, add colors."],
	["Give each part a color", "Colors help people see where the head, clothing, and feet meet.", "Try a matching set or fill one part with a color you choose. Undo reverses the fill. Next, try light and shade."],
	["Show where the light falls", "A light side and a darker side can make a flat shape easier to read.", "Pick a light direction and strength. Compare before and after, and turn off any effect you do not want. Undo restores your last choice. Next, review the finished drawing."],
	["Review your original character", "Check the outline, colors, and light. Go back to adjust any part, or use Undo to reverse a recent edit.", "Save the editable creation to keep its shapes and pixels. Make a drawing copy for precise edits, or save a transparent picture to share."],
]
const MEASUREMENTS := [["x", "Move across", 0, 100], ["y", "Move down", 0, 150], ["width", "Width", 1, 120], ["length", "Length", 1, 120], ["tilt", "Tilt", -80, 80]]

signal action_requested(action: String)

var source: Construction
var step := 0
var selected := "Torso"
var _matching := false
var _guides := true
var _before := false
var _updating := false
var _name_input: LineEdit
var _preview: Preview
var _status: Label
var _title: Label
var _caption: Label
var _fields := {}
var _tabs: Array[Button] = []
var _body: VBoxContainer
var _view_scroll: ScrollContainer
var _next: Button
var _back: Button
var _undo: Button
var _redo: Button


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	_build_header()
	_build_steps()
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var panel := UI.panel(UI.INSET)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(panel)
	var preview_column := UI.column(UI.margin(panel, 12, 9, 12, 9))
	var preview_header := UI.row(preview_column)
	_caption = UI.label("Live preview", 16, UI.TEXT, "heading")
	preview_header.add_child(_caption)
	UI.spacer(preview_header)
	_undo = UI.button("Undo", "Reverse the most recent creation change.", undo, "", "undo")
	_redo = UI.button("Redo", "Bring back the last change you undid.", redo, "", "redo")
	preview_header.add_child(_undo)
	preview_header.add_child(_redo)
	_preview = Preview.new()
	_preview.name = "OriginalPreview"
	_preview.custom_minimum_size = Vector2(240, 220)
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.part_chosen.connect(_select_part)
	_preview.part_moved.connect(_move_part)
	preview_column.add_child(_preview)
	var options := UI.panel(UI.PANEL)
	options.custom_minimum_size.x = 409
	split.add_child(options)
	var column := UI.column(UI.margin(options, 12, 10, 12, 8))
	_view_scroll = ScrollContainer.new()
	_view_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_view_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_view_scroll)
	_body = UI.column(_view_scroll, 7)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(HSeparator.new())
	var footer := UI.row(column)
	_back = UI.button("Back", "Return to the previous step.", show_step.bind(-1, true))
	footer.add_child(_back)
	UI.spacer(footer)
	_next = UI.button("Next", "Continue to the next creation step.", advance, "primary")
	_next.name = "OriginalNext"
	footer.add_child(_next)


func _build_header() -> void:
	var panel := UI.panel(UI.HEADER)
	add_child(panel)
	var row := UI.row(UI.margin(panel, 12, 7, 10, 7))
	var title := UI.column(row, 1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UI.label(Construction.DEFAULT_NAME, 19, UI.TEXT, "heading")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(_title)
	_status = UI.label("", 12, UI.MUTED)
	title.add_child(_status)
	for item in [["Finished artwork", "new", "Create finished artwork from an empty drawing."], ["Animation-ready", "animation_ready", "Create an animation-ready character with independent parts."], ["Open creation", "open", "Open a saved original character."], ["Save creation", "save", "Keep the editable shapes and drawing together."]]:
		var action: String = item[1]
		row.add_child(UI.button(item[0], item[2], _request.bind(action), "primary" if action == "save" else ""))


func _build_steps() -> void:
	var panel := UI.panel(UI.INSET)
	add_child(panel)
	var bar := UI.row(UI.margin(panel, 5, 4, 5, 4), 4)
	var group := ButtonGroup.new()
	for index in range(STEPS.size()):
		var title: String = STEPS[index]
		var button := UI.button(title, "Go to the %s step." % title.to_lower(), show_step.bind(index), "ghost")
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "OriginalStep%d" % (index + 1)
		bar.add_child(button)
		_tabs.append(button)


func set_source(value: Construction) -> void:
	_name_input = null
	source = value
	step = 2 if source.state.built else (1 if not source.state.parts.is_empty() else 0)
	selected = "Torso"
	_before = false
	_preview.source = source
	_render()


func show_step(index: int, relative := false) -> void:
	flush_name()
	var destination := clampi(step + index if relative else index, 0, 5)
	if source.state.parts.is_empty() and destination > 0:
		return
	if not source.state.built and destination > 2:
		return
	step = destination
	_before = false
	_render()
	_view_scroll.set_deferred("scroll_vertical", 0)


func advance() -> void:
	flush_name()
	if step == 0 and source.state.parts.is_empty():
		source.place_shapes()
	if step == 2 and not source.state.built:
		source.set_value("built", true)
	show_step(step + 1)


func flush_name() -> void:
	if source and is_instance_valid(_name_input):
		source.set_value("name", _name_input.text.strip_edges().left(80))
		_update_status()


func _render() -> void:
	_name_input = null
	_fields.clear()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_body.add_child(UI.label("Step %d of 6" % (step + 1), 12, UI.ACCENT, "heading"))
	_body.add_child(UI.label(GUIDANCE[step][0], 21, UI.TEXT, "heading"))
	_body.add_child(UI.wrapped(GUIDANCE[step][1], 14))
	_body.add_child(UI.wrapped(GUIDANCE[step][2], 13))
	_body.add_child(HSeparator.new())
	match step:
		0: _start_fields()
		1: _part_fields()
		2: _outline_fields()
		3: _color_fields()
		4: _light_fields()
		5: _finish_fields()
	_update_preview()


func _update_status() -> void:
	_title.text = source.title()
	_status.text = "%d × %d px  ·  %s" % [source.state.width, source.state.height, "Changes to save" if source.dirty() else ("Saved on this computer" if not source.path.is_empty() else "New original artwork")]
	for index in range(_tabs.size()):
		_tabs[index].disabled = (index > 0 and source.state.parts.is_empty()) or (index > 2 and not source.state.built)
		_tabs[index].set_pressed_no_signal(step == index)
	_undo.disabled = not source.can_undo()
	_redo.disabled = not source.can_redo()
	_back.disabled = step == 0
	_next.visible = step < 5
	_next.text = ["Lay out starting shapes" if source.state.parts.is_empty() else "Keep these shapes", "Review the outline", "Make pixels and add colors" if not source.state.built else "Continue to colors", "Try light and shade", "Review and save", ""][step]


func _update_preview() -> void:
	_preview.can_drag = step == 1
	_preview.guides = _guides and step <= 2
	_preview.selected = selected
	var painted := step >= 3
	var effects := step >= 4 and not _before
	_caption.text = "Before light and shading" if _before and step == 4 else ("Shape preview" if not painted else "Artwork preview")
	_preview.refresh(source.preview(352, painted, effects, step == 2))
	_update_status()


func _start_fields() -> void:
	_body.add_child(UI.label("Drawing size", 15, UI.TEXT, "heading"))
	var row := UI.row(_body)
	var width := LineEdit.new()
	var height := LineEdit.new()
	width.name = "OriginalWidth"
	height.name = "OriginalHeight"
	for input in [width, height]:
		input.max_length = 4
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	width.text = str(source.state.width)
	height.text = str(source.state.height)
	row.add_child(UI.label("Width"))
	row.add_child(width)
	row.add_child(UI.label("Height"))
	row.add_child(height)
	var apply := UI.button("Set size", "Apply the width and height in pixels.", func() -> void:
		var wanted := Vector2i(int(width.text), int(height.text)) if width.text.is_valid_int() and height.text.is_valid_int() else Vector2i.ZERO
		if Artwork.valid_size(wanted):
			source.set_dimensions(wanted)
			_update_preview()
		else:
			_status.text = "Use a width and height from 1 to 4,096 pixels."
	)
	row.add_child(apply)
	_body.add_child(UI.wrapped("Try 128 × 192 for a first character. More pixels give you more room for detail.", 12))
	_body.add_child(UI.label("Overall proportions", 15, UI.TEXT, "heading"))
	for index in range(Construction.PROPORTIONS.size()):
		var label: String = Construction.PROPORTIONS[index]
		var note: String = ["Even proportions", "A taller outline", "A shorter stance"][index]
		var button := UI.button(("%s · %s" % [label, note]), note, _set_proportions.bind(index), "" if index == source.state.proportions else "ghost")
		var example := Construction.new()
		example.state.proportions = index
		example.place_shapes()
		button.icon = ImageTexture.create_from_image(example.preview(36, false, false))
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = not source.state.parts.is_empty()
		_body.add_child(button)
	_body.add_child(UI.label("Which way are they facing?", 15, UI.TEXT, "heading"))
	_choice(_body, Construction.ANGLES, source.state.view, _set_angle)
	_body.add_child(UI.wrapped("The slight turns narrow the far side of the drawing.", 12))
	_name_field()


func _set_proportions(choice: int) -> void:
	flush_name()
	source.set_value("proportions", choice)
	_render()


func _set_angle(choice: int) -> void:
	source.set_value("view", choice)
	_update_preview()


func _part_picker() -> void:
	_body.add_child(UI.label("Choose a body part", 15, UI.TEXT, "heading"))
	_choice(_body, Construction.PARTS, Construction.PARTS.find(selected), func(index: int) -> void: _select_part(Construction.PARTS[index]))


func _part_fields() -> void:
	_part_picker()
	var shape: Dictionary = source.state.parts[selected]
	for description in MEASUREMENTS:
		var key: String = description[0]
		var control := _number(_body, description[1], shape[key], description[2], description[3], _edit_number.bind(key))
		_fields[key] = control
	_toggle("Match the opposite side", _matching, func(value: bool) -> void: _matching = value)
	_toggle("Show proportion guide", _guides, func(value: bool) -> void:
		_guides = value
		_update_preview()
	)
	_body.add_child(UI.wrapped("The guide lines stay on the screen while you plan. Your finished artwork has a clear background.", 12))


func _outline_fields() -> void:
	_body.add_child(UI.button("Connect the joints", "Move the neck, arms, hands, legs, and feet into contact.", func() -> void:
		source.join_body()
		_update_preview()
	))
	_number(_body, "Outline thickness", source.state.outline, 0, 4, _set_number.bind("outline"))
	_toggle("Show proportion guide", _guides, func(value: bool) -> void:
		_guides = value
		_update_preview()
	)
	_body.add_child(UI.wrapped("Use zero for a clean edge without an outline.", 12))


func _color_fields() -> void:
	var swatches := UI.row(_body)
	for index in range(Construction.PALETTES.size()):
		var name_value: String = ["Sea and slate", "Plum and ink", "Olive and charcoal"][index]
		var sample := Artwork.blank(Vector2i(45, 14))
		for band in range(3):
			sample.fill_rect(Rect2i(band * 15, 0, 15, 14), Color(Construction.PALETTES[index][[0, 2, 7][band]]))
		var button := UI.button(name_value, "Fill all parts with these matching colors.", _apply_palette.bind(index))
		button.name = "OriginalPalette%d" % index
		button.icon = ImageTexture.create_from_image(sample)
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatches.add_child(button)
	_part_picker()
	var colors := UI.row(_body)
	var custom := ColorPickerButton.new()
	custom.name = "OriginalColor"
	custom.color = Color(source.state.parts[selected].color)
	custom.custom_minimum_size = Vector2(54, 35)
	custom.tooltip_text = "Choose a custom color for this part."
	custom.get_picker().edit_alpha = false
	colors.add_child(custom)
	var fill := UI.button("Fill this part", "Apply the chosen color to the entire selected shape.", func() -> void:
		source.edit_part(selected, "color", "#" + custom.color.to_html(false), _matching)
		_update_preview()
	, "primary")
	fill.name = "OriginalFill"
	colors.add_child(fill)
	_toggle("Match the opposite side", _matching, func(value: bool) -> void: _matching = value)


func _light_fields() -> void:
	_body.add_child(UI.label("Where is the light coming from?", 15, UI.TEXT, "heading"))
	_choice(_body, Construction.LIGHTS, source.state.light, func(index: int) -> void:
		source.set_value("light", index)
		_update_preview()
	)
	_number(_body, "Shading strength", source.state.shade, 0, 75, _set_number.bind("shade"))
	_number(_body, "Outline thickness", source.state.outline, 0, 4, _set_number.bind("outline"))
	_toggle("Add bright highlights", source.state.highlight, func(value: bool) -> void:
		source.set_value("highlight", value)
		_update_preview()
	)
	_toggle("See before these effects", _before, func(value: bool) -> void:
		_before = value
		_update_preview()
	)
	_body.add_child(UI.button("Clear light and shading", "Keep the base colors and outline. You can undo this change.", func() -> void:
		source.clear_light()
		_before = false
		_render()
	, "ghost"))
	_body.add_child(UI.wrapped("This adds simple bands of light and shade. You can paint finer detail in a drawing copy.", 12))


func _finish_fields() -> void:
	_name_field()
	for item in [
		["Save editable creation", "Keep the construction shapes and editable drawing layers together.", "save"],
		["Make a drawing copy", "Open the painted layers in Draw Artwork and keep the creation here.", "draw"],
		["Save finished picture", "Export a transparent PNG picture.", "export"],
		["Make a variation", "Keep this creation and start a separate copy with the same choices.", "duplicate"],
	]:
		var action: String = item[2]
		var button := UI.button(item[0], item[1], _request.bind(action), "primary" if action == "save" else "")
		button.name = "OriginalAction_" + action
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_body.add_child(button)
		_body.add_child(UI.wrapped(item[1], 12))


func _name_field() -> void:
	_body.add_child(UI.label("Character name", 14, UI.TEXT, "heading"))
	_name_input = LineEdit.new()
	_name_input.name = "OriginalName"
	_name_input.text = source.state.name
	_name_input.placeholder_text = "Name this original character"
	_name_input.max_length = 80
	_name_input.focus_exited.connect(flush_name)
	_body.add_child(_name_input)


func _choice(parent: Node, entries: Array, current: int, action: Callable) -> void:
	var menu := OptionButton.new()
	for item in entries:
		menu.add_item(item)
	menu.select(current)
	menu.item_selected.connect(action)
	if entries == Construction.LIGHTS:
		menu.name = "OriginalLightDirection"
	parent.add_child(menu)


func _number(parent: Node, caption: String, current: float, lower: int, upper: int, action: Callable) -> SpinBox:
	var row := UI.row(parent)
	var label := UI.label(caption)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var input := SpinBox.new()
	input.min_value = lower
	input.max_value = upper
	input.value = current
	input.value_changed.connect(action)
	input.name = caption.replace(" ", "")
	row.add_child(input)
	return input


func _toggle(caption: String, value: bool, action: Callable) -> void:
	var option := CheckButton.new()
	option.name = caption.replace(" ", "")
	option.text = caption
	option.button_pressed = value
	option.toggled.connect(action)
	_body.add_child(option)


func _select_part(part: String) -> void:
	selected = part
	_render()


func _edit_number(value: float, key: String) -> void:
	if not _updating:
		source.edit_part(selected, key, value, _matching)
		_update_preview()


func _move_part(part: String, at: Vector2, first: bool) -> void:
	if first:
		source.remember()
	source.edit_part(part, "x", at.x, _matching, false)
	source.edit_part(part, "y", at.y, _matching, false)
	_updating = true
	_fields.x.set_value_no_signal(at.x)
	_fields.y.set_value_no_signal(at.y)
	_updating = false
	_update_preview()


func _set_number(value: float, key: String) -> void:
	source.set_value(key, int(value))
	_update_preview()


func _apply_palette(index: int) -> void:
	source.use_palette(index)
	_render()


func undo() -> void:
	flush_name()
	source.undo()
	if source.state.parts.is_empty():
		step = 0
	elif step > 2 and not source.state.built:
		step = 2
	_render()


func redo() -> void:
	flush_name()
	source.redo()
	_render()


func show_status(message: String) -> void:
	_status.text = message


func _request(action: String) -> void:
	flush_name()
	action_requested.emit(action)
