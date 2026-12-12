extends VBoxContainer

const Artwork = preload("res://src/artwork.gd")
const Canvas = preload("res://src/art_canvas.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const PixelPreview = preload("res://src/pixel_preview.gd")
const Selection = preload("res://src/art_selection.gd")

const TOOLS := [
	["Pencil", "pencil", "B", "Paint on the selected layer. Drag to draw a stroke.", KEY_B],
	["Eraser", "eraser", "E", "Remove pixels from the selected layer to reveal what is underneath.", KEY_E],
	["Bucket Fill", "fill", "F", "Fill an area with the current color. It stops at a different color.", KEY_F],
	["Color Picker", "picker", "I", "Pick a color from the drawing to use it next.", KEY_I],
	["Straight Line", "line", "L", "Drag between two points to draw a straight line.", KEY_L],
	["Rectangle", "rectangle", "R", "Drag between opposite corners to draw a rectangle.", KEY_R],
	["Pan Canvas", "pan", "H", "Drag to move your view around the canvas.", KEY_H],
	["Box Selection", "rectangle", "M", "Drag a box around the pixels you want to edit.", KEY_M],
	["Freehand Selection", "pencil", "Q", "Trace around an area and release to select the inside.", KEY_Q],
	["Color Selection", "picker", "W", "Click a color to select the area of matching pixels connected to it.", KEY_W],
	["Ellipse", "rectangle", "O", "Drag to make a circle or oval. Adjust its corners, then apply the shape.", KEY_O],
	["Polygon", "line", "G", "Click to place corners. Drag a corner to adjust it, then apply the shape.", KEY_G],
	["Freeform Shape", "pencil", "K", "Trace your own shape, release, then apply it once the preview looks right.", KEY_K],
	["Curve", "line", "U", "Click to add points to a smooth line. Drag points to refine the curve.", KEY_U],
]
const PALETTE := [
	"#191d2a", "#34394e", "#555c78", "#7b849e", "#afb9cc", "#e8e8ee", "#f6e1cb", "#fff6e7",
	"#573b4c", "#81506b", "#a66d84", "#ce8c91", "#efad96", "#f2b981", "#df9a60", "#b16d50",
	"#333d60", "#49658d", "#6389a3", "#8eb7c7", "#3f6265", "#61847a", "#88a383", "#c1c489",
]
const TOOL_LABELS := {"Bucket Fill": "Fill Area", "Color Picker": "Pick a Color", "Pan Canvas": "Move View"}

signal file_action(action: String)
signal artwork_marked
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
var _shape_actions: HBoxContainer
var _selection_options: VBoxContainer
var _selected_info: Label
var _lock: CheckButton
var _opacity: SpinBox
var clipboard: Dictionary = {}
var _fashion_strip: HBoxContainer
var _animation_strip: HBoxContainer
var _animation_palette: HBoxContainer
var _sprite_strip: HBoxContainer
var _custom_palette: GridContainer
var _specialty_strip: HBoxContainer
var _specialty_keep: Button
var _specialty_palette: HBoxContainer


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
		var button := UI.button(item[0], item[2], func() -> void: file_action.emit(action), "primary" if action == "export" else "", item[3])
		button.name = "Editor_" + action
		row.add_child(button)
	_make_menu(row, "Animate", [["Make this character movable", "make_movable"], ["Save approved character…", "save_approved_character"], ["Create an animation with AI", "ai_animation"], ["Finish a sprite copy…", "finish_still"], ["Turn this drawing into an animated sprite", "sprite_use"], ["Open Animation Studio", "animate"]])
	_sprite_strip = UI.row(self, 6)
	_sprite_strip.add_child(UI.label("Working on a separate sprite copy", 13, UI.MUTED))
	_sprite_strip.add_child(UI.button("Return to sprite guide", "Keep this copy in the guide and bring back your original drawing.", func() -> void: file_action.emit("sprite_return"), "primary"))
	_sprite_strip.hide()
	_fashion_strip = UI.row(UI.margin(self, 8, 2, 8, 1), 6)
	_fashion_strip.add_child(UI.label("Fashion Studio · My artwork", 15, UI.TEXT, "heading"))
	UI.spacer(_fashion_strip)
	_fashion_strip.add_child(UI.button("Add clothing or gear", "Choose original artwork from your own library.", func() -> void: perform("pieces"), "primary"))
	_fashion_strip.add_child(UI.button("Make drawing copy", "Open a separate editable drawing while keeping this character.", func() -> void: perform("copy_custom_drawing")))
	_fashion_strip.add_child(UI.button("Demo characters", "Browse the existing Fashion Studio characters.", func() -> void: perform("example_fashion"), "ghost"))
	_fashion_strip.get_parent().hide()
	_animation_strip = UI.row(UI.margin(self, 8, 2, 8, 1), 5)
	_animation_strip.add_child(UI.label("Editing an animation picture", 14, UI.TEXT, "heading"))
	UI.spacer(_animation_strip)
	for entry in [
		["AI for selected area", "ai_draft_selection", "Choose pixels first. Then request a change to that part of this picture."],
		["Save drawing copy", "save_frame_drawing", "Save this picture separately from the animation."],
		["Back to animation", "return_animation", "Return to the timeline and review any changes."],
		["Keep frame edits", "keep_frame", "Keep these edits in just this picture and return to Animation Studio."],
	]:
		var action: String = entry[1]
		var button := UI.button(entry[0], entry[2], func() -> void: file_action.emit(action), "primary" if action == "keep_frame" else "")
		button.name = "Frame" + action.capitalize().replace(" ", "")
		_animation_strip.add_child(button)
	_animation_strip.get_parent().hide()
	_specialty_strip = UI.row(UI.margin(self, 8, 2, 8, 1), 6)
	_specialty_strip.add_child(UI.button("Back to studio", "Preview this drawing in the studio where you started.", func() -> void: file_action.emit("return_specialty")))
	_specialty_keep = UI.button("Keep in collection", "Keep these edits in this artwork collection.", func() -> void: file_action.emit("keep_specialty"), "primary")
	_specialty_strip.add_child(_specialty_keep)
	UI.spacer(_specialty_strip)
	_specialty_palette = UI.row(_specialty_strip, 4)
	_specialty_strip.get_parent().hide()


func set_fashion_layout(enabled: bool) -> void:
	_fashion_strip.get_parent().visible = enabled


func set_specialty_layout(enabled: bool, can_keep: bool, colors: Array[Color]) -> void:
	_specialty_strip.get_parent().visible = enabled
	_specialty_keep.visible = can_keep
	if not enabled:
		return
	for child in _specialty_palette.get_children():
		_specialty_palette.remove_child(child)
		child.queue_free()
	if not colors.is_empty():
		_specialty_palette.add_child(UI.label("Collection colors", 12, UI.MUTED))
	for color in colors:
		var button := UI.button("", "Draw with this saved collection color.", _set_color.bind(color))
		button.custom_minimum_size = Vector2(18, 22)
		button.add_theme_stylebox_override("normal", UI.style(color, UI.LINE, 4, 1))
		_specialty_palette.add_child(button)


func set_animation_layout(enabled: bool, colors: Array[Color] = []) -> void:
	_animation_strip.get_parent().visible = enabled
	if not _animation_palette:
		return
	_animation_palette.visible = enabled and not colors.is_empty()
	if not enabled:
		return
	for child in _animation_palette.get_children():
		_animation_palette.remove_child(child)
		child.queue_free()
	if colors.is_empty():
		return
	_animation_palette.add_child(UI.label("Frame colors", 11, UI.MUTED))
	for color in colors.slice(0, 8):
		var button := UI.button("", "Draw with this shared animation color.", _set_color.bind(color))
		button.custom_minimum_size = Vector2(17, 22)
		button.add_theme_stylebox_override("normal", UI.style(color, UI.LINE, 4, 1))
		_animation_palette.add_child(button)


func _build_tools(parent: Node) -> void:
	var panel := UI.panel()
	panel.custom_minimum_size.x = 157
	parent.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	var options := UI.column(UI.margin(scroll, 7, 9, 7, 9), 4)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_child(UI.label("Drawing tools", 15, UI.TEXT, "heading"))
	UI.spacer(options, 1, 3)
	var group := ButtonGroup.new()
	for tool in TOOLS:
		var name_value: String = tool[0]
		if name_value in ["Box Selection", "Ellipse"]:
			options.add_child(HSeparator.new())
			options.add_child(UI.label("Select pixels" if name_value == "Box Selection" else "Draw shapes", 13, UI.MUTED, "heading"))
		var button := UI.button(TOOL_LABELS.get(name_value, name_value), "%s (%s)" % [tool[3], tool[2]], _choose_tool.bind(name_value), "ghost", tool[1])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 30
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
	panel.custom_minimum_size = Vector2(345, 265)
	parent.add_child(panel)
	var column := UI.column(UI.margin(panel, 1, 1, 1, 1), 0)
	var goals := UI.row(UI.margin(column, 8, 6, 8, 0), 5)
	_make_menu(goals, "Build in layers", [["Plan my picture", "layer_plan"], ["Create something on a new layer", "ai_new"], ["Change this layer", "ai_layer"], ["Improve this selected part", "ai_selection"], ["Make another version", "ai_variation"], ["Use a picture as my drawing reference", "reference"]])
	_make_menu(goals, "Selection", [["Select all", "select_all"], ["Clear selection", "select_none"], ["Reverse selection", "select_reverse"], ["Copy pixels (Ctrl+C)", "copy"], ["Cut pixels (Ctrl+X)", "cut"], ["Paste pixels (Ctrl+V)", "paste"], ["Delete selected pixels", "delete"], ["Move or reshape", "transform"], ["Duplicate selected pixels", "duplicate_piece"], ["Copy to a new layer", "copy_layer"], ["Open as a separate drawing", "copy_drawing"]])
	_make_menu(goals, "Adjust artwork", [["Move or reshape", "transform"], ["Change colors", "colors"], ["Add light and shadows", "light"], ["Remove the background", "isolate"], ["Turn into pixel art", "convert_piece"]])
	_make_menu(goals, "Reusable pieces", [["Add artwork I saved", "pieces"], ["Save for reuse", "save_piece"], ["Save current layer for reuse", "save_layer_piece"], ["Save selected pixels for reuse", "save_area_piece"], ["Choose layers to save for reuse", "save_layers_piece"], ["Save as a reusable assembly", "save_assembly"], ["Name, size and connection points", "edit_piece_details"]])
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
	canvas.pixels_committed.connect(_pixels_committed)
	canvas.selection_changed.connect(_update_selection)
	canvas.color_sampled.connect(_set_color)
	canvas.notice.connect(set_notice)


func _toggle_grid() -> void:
	canvas.grid = not canvas.grid
	canvas.queue_redraw()
	set_notice("Grid on. Pixel outlines appear when zoomed in." if canvas.grid else "Grid off.")


func _make_menu(parent: Node, caption: String, items: Array) -> void:
	var menu := MenuButton.new()
	menu.name = caption.replace(" ", "") + "Menu"
	menu.text = caption
	var popup := menu.get_popup()
	for item in items:
		popup.add_item(item[0])
	popup.id_pressed.connect(func(index: int) -> void: perform(items[index][1]))
	parent.add_child(menu)


func perform(action: String) -> void:
	if not document:
		return
	canvas.finish_gesture()
	match action:
		"select_all": canvas.set_selection(Selection.rectangle(Rect2i(Vector2i.ZERO, document.dimensions)))
		"select_none": canvas.set_selection(null)
		"select_reverse": canvas.reverse_selection()
		"copy", "cut", "delete":
			if not canvas.selection:
				set_notice("Select the pixels you want first.")
				return
			if action == "copy" or action == "cut":
				clipboard = document.layer_piece(canvas.selection)
			var issue := "" if action == "copy" else document.clear_piece(canvas.selection)
			_layer_change(issue, "Selected pixels copied." if action == "copy" else "Selected pixels removed. Choose Undo to restore them.")
		"duplicate_layer": _layer_change(document.duplicate_layer(), "Layer duplicated. Its pixels can be edited separately.")
		"clear_layer": _confirm_action("Clear this layer?", "Clear all pixels on the selected layer. You can undo this change.", func() -> void: _layer_change(document.clear_piece(), "Layer cleared."))
		"merge_layer": _confirm_action("Join these layers?", "Join the selected layer with the one below. They will become one editable layer. You can undo this change.", func() -> void: _layer_change(document.merge_down(), "Layers joined."))
		_: file_action.emit(action)


func _confirm_action(heading: String, description: String, work: Callable) -> void:
	var confirmation := ConfirmationDialog.new()
	confirmation.title = heading
	confirmation.dialog_text = description
	confirmation.confirmed.connect(func() -> void:
		work.call()
		confirmation.queue_free()
	)
	confirmation.canceled.connect(confirmation.queue_free)
	add_child(confirmation)
	confirmation.popup_centered()


func _layer_change(problem: String, success: String) -> void:
	if problem.is_empty():
		_refresh_layers()
	set_notice(success if problem.is_empty() else problem)


func _update_selection() -> void:
	if _selected_info:
		_selected_info.text = "Selected area · %d × %d px" % [canvas.selection.bounds.size.x, canvas.selection.bounds.size.y] if canvas.selection else "No pixels selected"


func _build_timeline(parent: Node) -> void:
	var panel := UI.panel(UI.HEADER)
	parent.add_child(panel)
	var row := UI.row(UI.margin(panel, 12, 9, 12, 9), 12)
	var heading := UI.column(row, 3)
	heading.custom_minimum_size.x = 148
	heading.add_child(UI.label("Timeline", 16, UI.TEXT, "heading"))
	heading.add_child(UI.label("Preview only", 12, UI.ACCENT))
	heading.add_child(UI.label("Sample animation", 12, UI.MUTED))
	heading.add_child(UI.button("Animate this drawing", "Start an animation with the editable artwork in this drawing.", func() -> void: file_action.emit("animate"), "ghost"))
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
	_colors.name = "CustomColor"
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
	_animation_palette = UI.row(sections, 3)
	_animation_palette.hide()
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
	var palette_tools := UI.row(sections, 4)
	var keep := UI.button("Keep color", "Add the current color to this drawing's palette.", _keep_palette_color.bind(false))
	keep.name = "KeepPaletteColor"
	palette_tools.add_child(keep)
	palette_tools.add_child(UI.button("Remove color", "Remove the current color from this drawing's palette.", _keep_palette_color.bind(true)))
	_custom_palette = GridContainer.new()
	_custom_palette.columns = 8
	sections.add_child(_custom_palette)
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
	_shape_actions = UI.row(sections, 5)
	_shape_actions.add_child(UI.button("Apply shape", "Turn this shape into editable pixels.", canvas.apply_shape, "primary"))
	_shape_actions.add_child(UI.button("Cancel", "Dismiss the shape preview.", canvas.cancel_shape))
	_shape_actions.hide()
	var assistance := UI.row(sections, 5)
	for axis in ["Across", "Down", "Snap"]:
		var toggle := UI.button(axis, "Mirror the drawing stroke %s the center." % axis.to_lower() if axis != "Snap" else "Place points at four-pixel grid intervals.", func() -> void: pass, "ghost")
		toggle.toggle_mode = true
		toggle.toggled.connect(func(value: bool) -> void:
			match axis:
				"Across": canvas.mirror_x = value
				"Down": canvas.mirror_y = value
				"Snap": canvas.grid_snap = 4 if value else 1
			canvas.queue_redraw()
		)
		assistance.add_child(toggle)
	_selected_info = UI.label("No pixels selected", 12, UI.MUTED)
	sections.add_child(_selected_info)
	_selection_options = UI.column(sections, 5)
	_make_selection_options(_selection_options)
	_selection_options.hide()
	sections.add_child(HSeparator.new())
	row = UI.row(sections)
	row.add_child(UI.label("Layers", 16, UI.TEXT, "heading"))
	UI.spacer(row)
	_layer_count = UI.label("", 12, UI.MUTED)
	row.add_child(_layer_count)
	var actions := UI.row(sections, 4)
	_add = UI.button("", "Add a blank layer above the selected one.", _add_layer, "", "plus")
	_add.name = "AddLayer"
	_up = UI.button("", "Move the selected layer up.", _move_layer.bind(1), "", "up")
	_down = UI.button("", "Move the selected layer down.", _move_layer.bind(-1), "", "down")
	_rename = UI.button("Rename", "Change the name of the selected layer.", _rename_layer)
	_remove = UI.button("", "Remove the selected layer after confirming.", _remove_layer, "", "trash")
	for button in [_add, _up, _down, _rename, _remove]:
		actions.add_child(button)
	_make_menu(sections, "Layer actions", [["Duplicate this layer", "duplicate_layer"], ["Clear this layer", "clear_layer"], ["Join with layer underneath", "merge_layer"], ["Import picture as layer", "import_layer"], ["Export this layer", "export_layer"], ["Copy layer between drawings", "copy_whole_layer"], ["Paste copied layer", "paste_layer"], ["Manage drawing reference", "reference"]])
	_make_menu(sections, "Placed piece actions", [["Fit or move this copy", "fit_piece"], ["Recolor this copy", "recolor_placed"], ["Duplicate this piece", "copy_placed"], ["Move piece up", "raise_piece"], ["Move piece down", "lower_piece"], ["Show or hide this piece", "hide_piece"], ["Update from the library", "update_placed"], ["Remove this placed copy", "remove_placed"]])
	var properties := UI.row(sections, 6)
	_lock = CheckButton.new()
	_lock.name = "LockLayer"
	_lock.text = "Lock"
	_lock.tooltip_text = "Protect this layer from accidental pixel changes."
	_lock.toggled.connect(func(value: bool) -> void:
		document.set_layer_properties(float(document.layers[document.selected].opacity), value)
		_refresh_layers(false)
	)
	properties.add_child(_lock)
	properties.add_child(UI.label("Visibility", 12, UI.MUTED))
	_opacity = SpinBox.new()
	_opacity.min_value = 0
	_opacity.max_value = 100
	_opacity.value = 100
	_opacity.suffix = "%"
	_opacity.tooltip_text = "Change how strongly this layer shows through."
	_opacity.value_changed.connect(func(value: float) -> void:
		document.set_layer_properties(value / 100.0, document.layers[document.selected].locked)
		canvas.refresh_layers()
		_update_document_status()
	)
	properties.add_child(_opacity)
	_layer_rows = UI.column(sections, 4)
	sections.add_child(UI.wrapped("Higher layers appear over lower layers.", 12))


func _make_selection_options(parent: Node) -> void:
	var mode := OptionButton.new()
	for value in ["Start a new selection", "Add to the selection", "Remove from the selection"]:
		mode.add_item(value)
	mode.item_selected.connect(func(value: int) -> void: canvas.selection_mode = value)
	parent.add_child(mode)
	var row := UI.row(parent, 5)
	row.add_child(UI.label("Similar colors", 12, UI.MUTED))
	var tolerance := SpinBox.new()
	tolerance.max_value = 100
	tolerance.suffix = "%"
	tolerance.value_changed.connect(func(value: float) -> void: canvas.selection_tolerance = value / 100.0)
	row.add_child(tolerance)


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
	if value == "Freeform Shape":
		_rectangle_controls.set_pressed_no_signal(true)
		canvas.filled_rectangle = true
	for entry in TOOLS:
		var other := find_child(str(entry[0]).replace(" ", "") + "Tool", true, false) as Button
		other.set_pressed_no_signal(entry[0] == value)
	for entry in TOOLS:
		if entry[0] == value:
			_tool_hint.text = entry[3]
			break
	_brush_controls.visible = value in ["Pencil", "Eraser", "Straight Line", "Rectangle"] or value in Canvas.SHAPES
	_rectangle_controls.visible = value == "Rectangle" or (value in Canvas.SHAPES and value != "Curve")
	_shape_actions.visible = value in Canvas.SHAPES
	_selection_options.visible = value in Canvas.SELECTION_TOOLS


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
	if document.selected != index:
		canvas.cancel_shape()
	document.selected = index
	_refresh_layer_actions()


func _toggle_layer(index: int) -> void:
	canvas.finish_gesture()
	document.toggle_visibility(index)
	_refresh_layers()


func _keep_palette_color(remove: bool) -> void:
	if document and document.set_palette_color(canvas.color, remove):
		_refresh_palette()
		_update_document_status()
	else:
		set_notice("Choose a new color to keep, or select a color already in your palette to remove. Each drawing can keep 24 colors.")


func _refresh_palette() -> void:
	for child in _custom_palette.get_children():
		_custom_palette.remove_child(child)
		child.queue_free()
	if not document:
		return
	for color in document.palette:
		var swatch := UI.button("", "Use a color from your saved palette.", _set_color.bind(color))
		swatch.custom_minimum_size = Vector2(24, 24)
		swatch.add_theme_stylebox_override("normal", UI.style(color, UI.LINE, 4, 1))
		swatch.add_theme_stylebox_override("hover", UI.style(color, UI.TEXT, 4, 1))
		_custom_palette.add_child(swatch)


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
	_refresh_palette()
	if _display_size != document.dimensions:
		_display_size = document.dimensions
		_size.text = "%d × %d px" % [_display_size.x, _display_size.y]
		canvas.set_document(document)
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
		var thumbnail := TextureRect.new()
		thumbnail.name = "LayerThumbnail%d" % index
		thumbnail.custom_minimum_size = Vector2(21, 21)
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.texture_filter = TEXTURE_FILTER_NEAREST
		thumbnail.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(thumbnail)
		_display_thumbnail(index, thumbnail)
		var name_value: String = layer.name
		var placed: Dictionary = document.placements.get(layer.group, {})
		if not placed.is_empty():
			name_value = placed.name if document.group_layers(layer.group).size() == 1 else "%s · %s" % [placed.name, layer.name]
		var button := UI.button(name_value + ("  · locked" if layer.locked else ""), "Select “%s”." % name_value, _select_layer.bind(index), "ghost")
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
	var layer := document.layers[document.selected]
	_remove.disabled = count <= 1 or layer.locked
	_lock.set_pressed_no_signal(layer.locked)
	_opacity.set_value_no_signal(roundf(float(layer.opacity) * 100))


func _display_thumbnail(index: int, display: TextureRect) -> void:
	var image: Image = document.layers[index].image
	var sample := Artwork.blank(Vector2i(21, 21))
	sample.fill(Color("#414653"))
	if image:
		for y in 21:
			for x in 21:
				var at := Vector2i((Vector2(x + 0.5, y + 0.5) * Vector2(document.dimensions) / 21.0).floor())
				sample.set_pixel(x, y, sample.get_pixel(x, y).blend(Artwork.layer_sample(document.layers[index], at)))
	display.texture = ImageTexture.create_from_image(sample)


func _pixels_committed() -> void:
	artwork_marked.emit()
	_update_document_status()
	var thumbnail := _layer_rows.find_child("LayerThumbnail%d" % document.selected, true, false) as TextureRect
	if thumbnail:
		_display_thumbnail(document.selected, thumbnail)


func _update_document_status() -> void:
	_title.text = document.title
	_unsaved.text = "Unsaved changes" if document.is_dirty() else ("Example artwork" if document.path.is_empty() else "Saved locally")
	_unsaved.add_theme_color_override("font_color", UI.ACCENT if document.is_dirty() else UI.MUTED)
	_undo.disabled = not document.can_undo()
	_redo.disabled = not document.can_redo()


func show_saved_status() -> void:
	_update_document_status()
	set_notice("Editable artwork saved locally.")
