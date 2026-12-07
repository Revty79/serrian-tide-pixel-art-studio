extends VBoxContainer

const Artwork = preload("res://src/artwork.gd")
const Canvas = preload("res://src/art_canvas.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const PixelPreview = preload("res://src/pixel_preview.gd")

const TOOLS := [
	["Pencil", "pencil", "B", "Paint on the selected layer. Drag to draw a stroke.", KEY_B],
	["Eraser", "eraser", "E", "Remove pixels from the selected layer to reveal what is underneath.", KEY_E],
	["Bucket Fill", "fill", "F", "Fill an area with the current color. It stops at a different color.", KEY_F],
	["Color Picker", "picker", "I", "Pick a color from the drawing to use it next.", KEY_I],
	["Straight Line", "line", "L", "Drag between two points to draw a straight line.", KEY_L],
	["Rectangle", "rectangle", "R", "Drag between opposite corners to draw a rectangle.", KEY_R],
	["Pan Canvas", "pan", "H", "Drag to move your view around the canvas.", KEY_H],
]
const PALETTE := [
	"#191d2a", "#34394e", "#555c78", "#7b849e", "#afb9cc", "#e8e8ee", "#f6e1cb", "#fff6e7",
	"#573b4c", "#81506b", "#a66d84", "#ce8c91", "#efad96", "#f2b981", "#df9a60", "#b16d50",
	"#333d60", "#49658d", "#6389a3", "#8eb7c7", "#3f6265", "#61847a", "#88a383", "#c1c489",
]
const TOOL_LABELS := {"Bucket Fill": "Fill Area", "Color Picker": "Pick a Color", "Pan Canvas": "Move View"}

signal file_action(action: String)
var document: Artwork
var canvas: Canvas
var _title: Label
var _unsaved: Label
var _undo: Button
var _redo: Button
var _zoom: Label
var _cursor: Label
var _notice: Label
var _size: Label
var _display_size := Vector2i.ZERO
var _colors: ColorPickerButton
var _hex: Label
var _tool_hint: Label
var _move_hint: PanelContainer
var _brush_controls: HBoxContainer
var _rectangle_controls: CheckButton
var _layer_rows: VBoxContainer
var _layer_count: Label
var _add: Button
var _up: Button
var _down: Button
var _rename: Button
var _remove: Button
var _timeline_preview: PixelPreview
var _timeline_caption: Label


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	_build_header()
	var horizontal := HSplitContainer.new()
	horizontal.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(horizontal)
	_build_tools(horizontal)
	var work := HSplitContainer.new()
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizontal.add_child(work)
	var workspace := VSplitContainer.new()
	workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.add_child(workspace)
	_build_canvas(workspace)
	_build_timeline(workspace)
	_build_properties(work)
	_build_status()


func _build_header() -> void:
	var header := UI.panel(UI.HEADER)
	add_child(header)
	var row := UI.row(UI.margin(header, 12, 8, 10, 8), 7)
	var document_name := UI.column(row, 0)
	document_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UI.label("Artwork", 19, UI.TEXT, "heading")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	document_name.add_child(_title)
	_unsaved = UI.label("", 12, UI.MUTED)
	document_name.add_child(_unsaved)
	var size_menu := MenuButton.new()
	size_menu.text = "Size & space"
	size_menu.tooltip_text = "Resize the artwork, change its drawing space, or size a separate finished picture."
	var popup := size_menu.get_popup()
	for caption in ["Make the drawing larger or smaller", "Change the amount of drawing space", "Choose the size of the finished picture"]:
		popup.add_item(caption)
	popup.id_pressed.connect(func(index: int) -> void: file_action.emit(["scale", "space", "export_size"][index]))
	row.add_child(size_menu)
	var assist := UI.button("Create Artwork", "Start with a description or make changes to an existing picture.", func() -> void: file_action.emit("assist"))
	assist.name = "EditorAssist"
	row.add_child(assist)
	for item in [["New", "new", "Start a new drawing (Ctrl+N).", "plus"], ["Open", "open", "Open a saved drawing (Ctrl+O).", "folder"], ["Import Picture", "import", "Open a PNG picture as a drawing and keep the original.", "import"], ["Save", "save", "Save the drawing with all the layers you can edit (Ctrl+S).", ""], ["Save Finished Image", "export", "Save a separate PNG picture with transparent areas.", ""]]:
		var action: String = item[1]
		row.add_child(UI.button(item[0], item[2], func() -> void: file_action.emit(action), "primary" if action == "export" else "", item[3]))


func _build_tools(parent: Node) -> void:
	var panel := UI.panel()
	panel.custom_minimum_size.x = 157
	parent.add_child(panel)
	var options := UI.column(UI.margin(panel, 10, 12, 10, 12), 6)
	options.add_child(UI.label("Drawing tools", 15, UI.TEXT, "heading"))
	UI.spacer(options, 1, 3)
	var group := ButtonGroup.new()
	for tool in TOOLS:
		var name_value: String = tool[0]
		var button := UI.button(TOOL_LABELS.get(name_value, name_value), "%s (%s)" % [tool[3], tool[2]], _choose_tool.bind(name_value), "ghost", tool[1])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 37
		button.toggle_mode = true
		button.button_group = group
		button.shortcut_in_tooltip = false
		button.button_pressed = name_value == "Pencil"
		if name_value == "Pencil":
			button.name = "PencilTool"
		else:
			button.name = name_value.replace(" ", "") + "Tool"
		options.add_child(button)
	UI.spacer(options)
	_move_hint = UI.panel(UI.INSET, 7, UI.LINE, 8)
	options.add_child(_move_hint)
	_move_hint.add_child(UI.wrapped("Hold Space and drag\nto move your view.", 12))


func _build_canvas(parent: Node) -> void:
	var panel := UI.panel(UI.HEADER)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(370, 265)
	parent.add_child(panel)
	var column := UI.column(UI.margin(panel, 1, 1, 1, 1), 0)
	var toolbar := UI.row(UI.margin(column, 9, 5, 9, 5), 5)
	_undo = UI.button("Undo", "Reverse the last artwork change (Ctrl+Z).", undo, "", "undo")
	_redo = UI.button("Redo", "Restore the last reversed change (Ctrl+Shift+Z).", redo, "", "redo")
	toolbar.add_child(_undo)
	toolbar.add_child(_redo)
	UI.spacer(toolbar)
	var minus := UI.button("", "Zoom out.", func() -> void: canvas.step_zoom(-1), "", "minus")
	var plus := UI.button("", "Zoom in.", func() -> void: canvas.step_zoom(1), "", "plus")
	toolbar.add_child(minus)
	_zoom = UI.label("100%", 13, UI.MUTED, "mono")
	_zoom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom.custom_minimum_size.x = 51
	toolbar.add_child(_zoom)
	toolbar.add_child(plus)
	toolbar.add_child(UI.button("Fit View", "See your whole drawing without changing its size.", func() -> void: canvas.fit()))
	var grid_button := UI.button("Grid", "Show pixel outlines when zoomed in.", func() -> void: _toggle_grid(), "", "grid")
	grid_button.toggle_mode = true
	grid_button.name = "Grid"
	toolbar.add_child(grid_button)
	canvas = Canvas.new()
	canvas.name = "ArtworkCanvas"
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(canvas)
	canvas.cursor_changed.connect(_update_cursor)
	canvas.zoom_changed.connect(func(value: float) -> void:
		var percent := value * 100.0
		_zoom.text = ("%d%%" % int(percent)) if is_equal_approx(percent, roundf(percent)) else ("%0.1f%%" % percent)
	)
	canvas.pixels_committed.connect(_update_document_status)
	canvas.color_sampled.connect(_set_color)
	canvas.notice.connect(set_notice)


func _toggle_grid() -> void:
	canvas.grid = not canvas.grid
	canvas.queue_redraw()
	set_notice("Grid on. Pixel outlines appear when zoomed in." if canvas.grid else "Grid off.")


func _build_timeline(parent: Node) -> void:
	var panel := UI.panel(UI.HEADER)
	parent.add_child(panel)
	var row := UI.row(UI.margin(panel, 12, 9, 12, 9), 12)
	var heading := UI.column(row, 3)
	heading.custom_minimum_size.x = 148
	heading.add_child(UI.label("Timeline", 16, UI.TEXT, "heading"))
	heading.add_child(UI.label("Preview only", 12, UI.ACCENT))
	heading.add_child(UI.label("Sample animation", 12, UI.MUTED))
	var frames := Demo.timeline_frames()
	var group := ButtonGroup.new()
	for index in range(frames.size()):
		var button := UI.button("%02d" % (index + 1), "Select sample frame %d. This preview does not change your artwork." % (index + 1), _show_frame.bind(frames[index], index))
		button.custom_minimum_size = Vector2(50, 68)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == 0
		button.icon = ImageTexture.create_from_image(frames[index])
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 36)
		row.add_child(button)
	UI.spacer(row)
	var preview_info := UI.column(row, 2)
	_timeline_preview = UI.art_preview(frames[0], Vector2(48, 32))
	preview_info.add_child(_timeline_preview)
	_timeline_caption = UI.label("Frame 1 of 3", 12, UI.MUTED)
	preview_info.add_child(_timeline_caption)


func _show_frame(image: Image, index: int) -> void:
	_timeline_preview.texture = ImageTexture.create_from_image(image)
	_timeline_caption.text = "Frame %d of 3" % (index + 1)


func _build_properties(parent: Node) -> void:
	var panel := UI.panel()
	panel.custom_minimum_size.x = 266
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := UI.margin(scroll, 11, 11, 11, 11)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sections := UI.column(margin, 8)
	sections.add_child(UI.label("Color", 16, UI.TEXT, "heading"))
	var row := UI.row(sections, 8)
	_colors = ColorPickerButton.new()
	_colors.color = canvas.color
	_colors.tooltip_text = "Choose a custom color and adjust its transparency."
	_colors.custom_minimum_size = Vector2(53, 34)
	_colors.color_changed.connect(_set_color)
	row.add_child(_colors)
	var caption := UI.column(row, 1)
	caption.add_child(UI.label("Current color", 12, UI.MUTED))
	_hex = UI.label("#" + canvas.color.to_html(false).to_upper(), 13, UI.TEXT, "mono")
	caption.add_child(_hex)
	sections.add_child(UI.label("Color choices", 12, UI.MUTED))
	var swatches := GridContainer.new()
	swatches.columns = 8
	swatches.add_theme_constant_override("h_separation", 4)
	swatches.add_theme_constant_override("v_separation", 4)
	sections.add_child(swatches)
	for hex in PALETTE:
		var swatch := UI.button("", "Draw with this color (%s)." % hex.to_upper(), _set_color.bind(Color(hex)))
		swatch.custom_minimum_size = Vector2(24, 24)
		swatch.add_theme_stylebox_override("normal", UI.style(Color(hex), UI.LINE, 4, 1))
		swatch.add_theme_stylebox_override("hover", UI.style(Color(hex), UI.TEXT, 4, 1))
		swatch.add_theme_stylebox_override("pressed", UI.style(Color(hex), UI.ACCENT, 4, 1))
		swatches.add_child(swatch)
	sections.add_child(HSeparator.new())
	sections.add_child(UI.label("Tool options", 16, UI.TEXT, "heading"))
	_tool_hint = UI.wrapped(TOOLS[0][3], 13)
	sections.add_child(_tool_hint)
	_brush_controls = UI.row(sections)
	_brush_controls.add_child(UI.label("Brush width", 13, UI.MUTED))
	UI.spacer(_brush_controls)
	var brush := SpinBox.new()
	brush.min_value = 1
	brush.max_value = 8
	brush.value = 1
	brush.suffix = "px"
	brush.tooltip_text = "Set how many pixels wide the pencil or eraser is."
	brush.value_changed.connect(func(value: float) -> void: canvas.brush_size = int(value))
	_brush_controls.add_child(brush)
	_rectangle_controls = CheckButton.new()
	_rectangle_controls.text = "Fill the inside"
	_rectangle_controls.tooltip_text = "Turn on for a solid rectangle or off for an outline."
	_rectangle_controls.toggled.connect(func(value: bool) -> void: canvas.filled_rectangle = value)
	_rectangle_controls.hide()
	sections.add_child(_rectangle_controls)
	sections.add_child(HSeparator.new())
	row = UI.row(sections)
	row.add_child(UI.label("Layers", 16, UI.TEXT, "heading"))
	UI.spacer(row)
	_layer_count = UI.label("", 12, UI.MUTED)
	row.add_child(_layer_count)
	var actions := UI.row(sections, 4)
	_add = UI.button("", "Add a blank layer above the selected one.", _add_layer, "", "plus")
	_up = UI.button("", "Move the selected layer up.", _move_layer.bind(1), "", "up")
	_down = UI.button("", "Move the selected layer down.", _move_layer.bind(-1), "", "down")
	_rename = UI.button("Rename", "Change the name of the selected layer.", _rename_layer)
	_remove = UI.button("", "Remove the selected layer after confirming.", _remove_layer, "", "trash")
	for button in [_add, _up, _down, _rename, _remove]:
		actions.add_child(button)
	_layer_rows = UI.column(sections, 4)
	sections.add_child(UI.wrapped("Higher layers appear over lower layers.", 12))


func _build_status() -> void:
	var panel := UI.panel(UI.HEADER, 7)
	add_child(panel)
	var row := UI.row(UI.margin(panel, 10, 5, 10, 5), 13)
	_size = UI.label("", 12, UI.TEXT, "mono")
	row.add_child(_size)
	_cursor = UI.label("Across —  Down —", 12, UI.MUTED, "mono")
	_cursor.custom_minimum_size.x = 151
	row.add_child(_cursor)
	_notice = UI.label("Scroll to look closer · Hold Space and drag to move around", 12, UI.MUTED)
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_notice)


func show_document(value: Artwork) -> void:
	document = value
	canvas.set_document(value)
	_display_size = value.dimensions
	_size.text = "%d × %d px" % [value.dimensions.x, value.dimensions.y]
	_refresh_layers(false)
	set_notice("Scroll to look closer · Hold Space and drag to move around")


func set_extra_tips(enabled: bool) -> void:
	_tool_hint.visible = enabled
	_move_hint.visible = enabled


func set_notice(message: String) -> void:
	_notice.text = message


func _update_cursor(point: Vector2i) -> void:
	_cursor.text = "Across %d  Down %d" % [point.x, point.y] if point.x >= 0 else "Across —  Down —"


func _set_color(value: Color) -> void:
	canvas.color = value
	_colors.color = value
	_hex.text = "#" + value.to_html(false).to_upper()
	if value.a < 1.0:
		_hex.text += " · %d%% opacity" % roundi(value.a * 100.0)


func select_tool_shortcut(key: Key) -> bool:
	for entry in TOOLS:
		if entry[4] == key:
			_choose_tool(entry[0])
			return true
	return false


func _choose_tool(value: String) -> void:
	canvas.set_tool(value)
	var button := find_child(value.replace(" ", "") + "Tool", true, false) as Button
	button.set_pressed_no_signal(true)
	for entry in TOOLS:
		if entry[0] == value:
			_tool_hint.text = entry[3]
			break
	_brush_controls.visible = value == "Pencil" or value == "Eraser"
	_rectangle_controls.visible = value == "Rectangle"


func undo() -> void:
	canvas.finish_gesture()
	if document != null and document.undo():
		_refresh_layers()
		set_notice("Undid the last artwork change.")


func redo() -> void:
	canvas.finish_gesture()
	if document != null and document.redo():
		_refresh_layers()
		set_notice("Restored the last artwork change.")


func _add_layer() -> void:
	if document.add_layer():
		_refresh_layers()


func _move_layer(offset: int) -> void:
	if document.move_layer(offset):
		_refresh_layers()


func _select_layer(index: int) -> void:
	canvas.finish_gesture()
	document.selected = index
	_refresh_layer_actions()


func _toggle_layer(index: int) -> void:
	canvas.finish_gesture()
	document.toggle_visibility(index)
	_refresh_layers()


func _rename_layer() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Rename layer"
	dialog.ok_button_text = "Rename"
	var name_edit := LineEdit.new()
	name_edit.custom_minimum_size.x = 310
	name_edit.max_length = 80
	name_edit.text = document.layers[document.selected].name
	dialog.add_child(name_edit)
	dialog.register_text_enter(name_edit)
	dialog.confirmed.connect(func() -> void:
		document.rename_layer(name_edit.text)
		_refresh_layers(false)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()
	name_edit.grab_focus()
	name_edit.select_all()


func _remove_layer() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Remove layer?"
	dialog.dialog_text = "Remove “%s” and its pixels? You can undo this change." % document.layers[document.selected].name
	dialog.ok_button_text = "Remove layer"
	dialog.confirmed.connect(func() -> void:
		if document.remove_layer():
			_refresh_layers()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _refresh_layers(refresh_canvas := true) -> void:
	if _display_size != document.dimensions:
		_display_size = document.dimensions
		_size.text = "%d × %d px" % [_display_size.x, _display_size.y]
		canvas.fit()
	if refresh_canvas:
		canvas.refresh_layers()
	for child in _layer_rows.get_children():
		_layer_rows.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	for index in range(document.layers.size() - 1, -1, -1):
		var layer := document.layers[index]
		var row := UI.row(_layer_rows, 4)
		var hint := "Hide" if layer.visible else "Show"
		row.add_child(UI.button("", "%s layer “%s”." % [hint, layer.name], _toggle_layer.bind(index), "", "eye" if layer.visible else "eye_off"))
		var button := UI.button(layer.name, "Select “%s” to draw on it." % layer.name, _select_layer.bind(index), "ghost")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == document.selected
		row.add_child(button)
	_refresh_layer_actions()
	_update_document_status()


func _refresh_layer_actions() -> void:
	var count := document.layers.size()
	_layer_count.text = "%d" % count
	_add.disabled = count >= Artwork.MAX_LAYERS
	_up.disabled = document.selected >= count - 1
	_down.disabled = document.selected <= 0
	_remove.disabled = count <= 1


func _update_document_status() -> void:
	_title.text = document.title
	_unsaved.text = "Unsaved changes" if document.is_dirty() else ("Example artwork" if document.path.is_empty() else "Saved locally")
	_unsaved.add_theme_color_override("font_color", UI.ACCENT if document.is_dirty() else UI.MUTED)
	_undo.disabled = not document.can_undo()
	_redo.disabled = not document.can_redo()


func show_saved_status() -> void:
	_update_document_status()
	set_notice("Editable artwork saved locally.")
