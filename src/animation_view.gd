extends VBoxContainer

signal project_changed

signal requested(action: String)

const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Art = preload("res://src/animation_art.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Preview = preload("res://src/animation_preview.gd")
const UI = preload("res://src/studio_style.gd")

const CACHE_LIMIT := 30
const PREVIEW_SIDE := 280

var project: Project
var selected: Array[int] = []
var picked: String = ""
var pending_pose := {}
var playing := false
var loop := true
var reverse := false
var speed := 1.0
var _include_disabled := false
var _play_indices: Array[int] = []
var _play_frames: Array = []
var _thumbnail_size := 76
var _timeline_scroll: ScrollContainer
var elapsed := 0.0
var _plays_left := 0
var selected_anchor := 0
var preview: Preview
var tabs: TabContainer
var clipboard: Array[Dictionary] = []
var clipboard_size := Vector2i.ZERO
var _cache := {}
var _thumbs := {}
var _thumb_sides := {}
var _full: Texture2D
var _full_key := ""
var _worker: Thread
var _work_key := ""
var _work_epoch := 0
var _epoch := 0
var _render_failed := {}
var _header: Label
var _status: Label
var _count: Label
var _empty: Control
var _work: VBoxContainer
var _movement: OptionButton
var _timeline: HBoxContainer
var _frame_buttons: Array[Button] = []
var _play: Button
var _cycling: CheckButton
var _undo: Button
var _redo: Button
var _duration: SpinBox
var _pieces: OptionButton
var _parents: OptionButton
var _positions: OptionButton
var _fields := {}
var _prior: CheckButton
var _following: CheckButton
var _nearby: SpinBox
var _strength: SpinBox
var _show_reference: CheckButton
var _reference_record: Art
var _inhale := false


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	_build_header()
	_build_empty()
	_work = UI.column(self, 7)
	_work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_workspace()
	_build_timeline()
	_work.hide()
	set_process(false)


func _build_header() -> void:
	var bar := UI.panel(UI.HEADER)
	add_child(bar)
	var row := UI.row(UI.margin(bar, 10, 7, 10, 7), 6)
	var titles := UI.column(row, 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header = UI.label("Animation Studio", 20, UI.TEXT, "heading")
	_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_header)
	_status = UI.label("Make movement from your own artwork.", 12, UI.MUTED)
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(_status)
	_menu(row, "Start", [["New blank animation", "new"], ["Use current drawing", "drawing"], ["Make this character movable", "make_movable"], ["Choose layers from current drawing", "layers"], ["Open saved animation", "open"], ["Use a saved drawing or assembly", "artwork"], ["Use a picture", "picture"], ["Import a sprite sheet", "sheet_import"], ["Use timing from a sprite sheet", "sheet_companion"], ["Make an animation copy", "variation"]])
	_button(row, "Save", "save", "Save the editable animation.", true)
	_menu(row, "Export", [["Preview finished game artwork", "game_preview"], ["Review movement and export readiness", "review_movement"], ["Sprite sheet", "sheet_export"], ["Selected pictures as PNG", "export_frames"], ["Current movement as PNG pictures", "export_sequence"], ["Animated PNG", "export_animated"], ["Save a separate animation file", "save_as"]])
	_button(row, "Guide", "guide", "Get help choosing which pieces and poses to start with.")
	_button(row, "Sprite guide", "sprite_guide", "Start with a picture and prepare actual editable motion.")
	_menu(row, "AI and GIF", [["Character Production", "character_production"], ["Create an animation with AI", "generate_animation"], ["Choose approved character drawing…", "set_master"], ["Create another movement", "create_movement"], ["Repair the current picture…", "repair_picture"], ["Open an animated GIF", "import_gif"], ["Finish a sprite copy…", "reduce_detail"]])


func _build_empty() -> void:
	var panel := UI.panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(panel)
	_empty = panel
	var center := CenterContainer.new()
	panel.add_child(center)
	var box := UI.column(center, 11)
	box.custom_minimum_size = Vector2(465, 260)
	box.add_child(UI.label("Bring a picture to life", 29, UI.TEXT, "heading"))
	box.add_child(UI.wrapped("Draw several pictures by hand or move pieces of a picture you already made. Try a door, a flickering light, a character, or your own subject.", 16))
	_button(box, "Create an animation with AI", "generate_animation", "Describe the full movement, optionally add a reference, and review the request.", true)
	_button(box, "Draw animation pictures manually", "new", "Choose a drawing size and paint any sequence you want.")
	_button(box, "Animate the current artwork", "drawing", "Keep the original drawing and work on an independent animation.")
	_button(box, "Animate existing artwork pieces", "sprite_guide", "Mark moving parts and preview local motion without AI.")
	_button(box, "Open an animated GIF", "import_gif", "Bring actual GIF pictures and timing into an editable animation.")
	_button(box, "Open a saved animation", "open", "Work on an editable animation file.")
	_button(box, "Import a sprite sheet", "sheet_import", "Turn the separate pictures on a sheet into editable animation frames.")


func _build_workspace() -> void:
	var body := UI.row(_work, 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := UI.panel()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(stage)
	var screen := UI.column(UI.margin(stage, 7, 6, 7, 6), 6)
	var toolbar := UI.row(screen, 5)
	_play = UI.button("Play", "Play or pause the current movement.", toggle_play, "primary")
	_play.name = "AnimationPlay"
	toolbar.add_child(_play)
	_cycling = CheckButton.new()
	_cycling.text = "Loop"
	_cycling.button_pressed = true
	_cycling.toggled.connect(func(value: bool) -> void:
		loop = value
		if project:
			project.set_loop(value)
			_header.text = project.name + (" · Unsaved" if project.dirty() else "")
	)
	toolbar.add_child(_cycling)
	var order := _choice(toolbar, ["Forward", "Backward"])
	order.item_selected.connect(func(index: int) -> void: reverse = index == 1)
	toolbar.add_child(UI.label("Speed", 12, UI.MUTED))
	var tempo := _number(toolbar, 25, 400, 100, 5)
	tempo.suffix = "%"
	tempo.value_changed.connect(func(value: float) -> void: speed = value / 100.0)
	UI.spacer(toolbar)
	var zoom := _choice(toolbar, ["Fit view", "Actual pixels", "2× view"])
	zoom.item_selected.connect(func(index: int) -> void:
		preview.zoom_mode = index
		_full = null
		_full_key = ""
		_refresh_preview()
	)
	preview = Preview.new()
	preview.name = "AnimationPicture"
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.dragged.connect(_drag_pose)
	preview.marked.connect(_mark_pivot)
	screen.add_child(preview)
	var footer := UI.row(screen, 5)
	_count = UI.label("", 12, UI.MUTED)
	footer.add_child(_count)
	UI.spacer(footer)
	var background := _choice(footer, ["Checkerboard", "Light background", "Dark background"])
	background.item_selected.connect(func(index: int) -> void:
		preview.backdrop = index
		preview.queue_redraw()
	)
	_button(footer, "Draw this picture", "edit_frame", "Open the selected picture with the full drawing tools.", true)
	var side := UI.panel()
	side.custom_minimum_size.x = 268
	body.add_child(side)
	tabs = TabContainer.new()
	side.add_child(tabs)
	_build_movement(_tab(tabs, "Movement"))
	_build_pose(_tab(tabs, "Pieces"))
	_build_alignment(_tab(tabs, "Compare"))


func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var margins := UI.margin(scroll, 10, 8, 13, 8)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.column(margins, 6)


func _build_movement(column: VBoxContainer) -> void:
	column.add_child(UI.label("Movement and direction", 15, UI.TEXT, "heading"))
	_movement = _choice(column, [])
	_movement.name = "AnimationMovement"
	_movement.item_selected.connect(func(index: int) -> void:
		project.select_sequence(index)
		changed()
	)
	_menu(column, "Manage movements", [["Add a movement", "new_sequence"], ["Name this movement or change its direction", "rename_sequence"], ["Duplicate this movement", "duplicate_sequence"], ["Mirror into another direction", "mirror_sequence"], ["Move earlier", "sequence_up"], ["Move later", "sequence_down"], ["Remove this movement", "delete_sequence"]])
	_button(column, "Viewing directions", "directions", "Name directions yourself or start with an optional set.")
	_button(column, "Name this animation", "rename_project", "Choose the name for the editable project.")
	column.add_child(HSeparator.new())
	column.add_child(UI.label("Time for selected pictures", 14, UI.TEXT, "heading"))
	var row := UI.row(column, 5)
	_duration = _number(row, Project.MIN_MS, Project.MAX_MS, Project.DEFAULT_MS, 1)
	_duration.name = "FrameDuration"
	_duration.suffix = " ms"
	_button(row, "Set time", "duration", "Apply the duration to the selected pictures.")
	column.add_child(UI.wrapped("Shorter times make movement faster. 100 milliseconds is one tenth of a second.", 12))
	_menu(column, "Artwork and AI", [["Create a new pose with AI", "ai_pose"], ["Improve this picture with AI", "ai_frame"], ["Make an AI variation of this pose", "ai_variation"], ["Change part of this picture with AI", "ai_selection"], ["Create artwork for another direction", "ai_direction"], ["Add a new artwork piece with AI", "ai_piece"], ["Add a picture from a file", "picture_frame"]])
	_menu(column, "Change selected pictures", [["Replace a color", "batch_colors"], ["Move pictures by the same amount", "batch_move"], ["Copy selected artwork to these pictures", "paste_pixels"]])


func _build_pose(column: VBoxContainer) -> void:
	column.add_child(UI.wrapped("Choose a piece, move it in the preview, then save an important pose. Place a second pose later in the movement to fill in the pictures between.", 12))
	_pieces = _choice(column, [])
	_pieces.name = "ChooseMovingPiece"
	_pieces.item_selected.connect(func(index: int) -> void: choose_piece(str(_pieces.get_item_metadata(index))))
	_fields.x = _field(column, "Move across", -4096, 4096, 0)
	_fields.y = _field(column, "Move down", -4096, 4096, 0)
	_fields.angle = _field(column, "Turn in degrees", -720, 720, 0)
	_fields.width = _field(column, "Width (%)", 1, 800, 100)
	_fields.height = _field(column, "Height (%)", 1, 800, 100)
	for key in ["width", "height"]:
		_fields[key].value_changed.connect(func(value: float) -> void:
			if not _inhale and _fields.proportion.button_pressed:
				_fields["height" if key == "width" else "width"].set_value_no_signal(value)
				_draft_change()
		)
	_fields.proportion = _toggle(column, "Keep width and height together", true)
	_fields.opacity = _field(column, "Visibility (%)", 0, 100, 100)
	_fields.order = _field(column, "Move forward in layer order", -32, 32, 0)
	_fields.visible = _toggle(column, "Show piece", true)
	_fields.flip_x = _toggle(column, "Flip left to right")
	_fields.flip_y = _toggle(column, "Flip top to bottom")
	_positions = _choice(column, ["Current rotation point"])
	_positions.item_selected.connect(_pick_pivot)
	var pivot_tool := _toggle(column, "Click the preview to set rotation point")
	pivot_tool.toggled.connect(func(value: bool) -> void: preview.mark_pivot = value)
	column.add_child(UI.label("How movement starts at this pose", 12, UI.MUTED))
	_fields.ease = _choice(column, Project.EASING)
	_fields.ease.item_selected.connect(func(_value: int) -> void: _draft_change())
	var actions := UI.row(column, 5)
	_button(actions, "Save important pose", "pose", "Keep this pose in the selected picture or pictures.", true)
	_button(actions, "Reset preview", "discard_pose", "Return to the saved movement.")
	_button(column, "Remove this saved pose", "remove_pose", "Remove the pose from the current picture.")
	column.add_child(HSeparator.new())
	column.add_child(UI.label("Follow another piece", 14, UI.TEXT, "heading"))
	_parents = _choice(column, ["Move independently"])
	_button(column, "Set connection", "connection", "Keep this piece following the other piece's movement.")
	_button(column, "Make editable pictures", "bake", "Keep each displayed pose as editable pixels in this movement.")
	_menu(column, "Equipment and pieces", [["Hide this piece throughout the movement", "hide_everywhere"], ["Show this piece throughout the movement", "show_everywhere"], ["Replace a piece across the movement", "equipment"]])


func _build_alignment(column: VBoxContainer) -> void:
	column.add_child(UI.label("See nearby pictures", 15, UI.TEXT, "heading"))
	column.add_child(UI.wrapped("Earlier pictures appear pink and following pictures appear green. Use the outlines to line up the moving pieces.", 12))
	_prior = _toggle(column, "Show previous pictures", false, false)
	_following = _toggle(column, "Show following pictures", false, false)
	_nearby = _field(column, "Nearby pictures per side", 1, 3, 1, false)
	_strength = _field(column, "How clearly they show (%)", 5, 85, 40, false)
	_show_reference = _toggle(column, "Show frame reference", false, false)
	_button(column, "Set ground line, origin and palette", "guides", "Mark a consistent position and keep colors handy.")


func _build_timeline() -> void:
	var panel := UI.panel(UI.HEADER)
	_work.add_child(panel)
	var column := UI.column(UI.margin(panel, 8, 5, 8, 5), 4)
	var row := UI.row(column, 5)
	_undo = _button(row, "Undo", "undo", "Undo the last animation change.")
	_redo = _button(row, "Redo", "redo", "Restore the last undone animation change.")
	_menu(row, "Pictures", [["Add blank picture at end", "blank"], ["Insert blank picture", "insert"], ["Make room for more poses", "between"], ["Duplicate selected pictures", "duplicate_frames"], ["Copy selected pictures", "copy_frames"], ["Paste pictures", "paste_frames"], ["Move current picture earlier", "frame_left"], ["Move current picture later", "frame_right"], ["Reverse selected pictures", "reverse_frames"], ["Remove selected pictures", "delete_frames"]])
	UI.spacer(row)
	for item in [["First", "first"], ["Previous", "previous"], ["Next", "next"], ["Last", "last"]]:
		_button(row, item[0], item[1], "Go to a different picture.")
	var actions := HFlowContainer.new()
	column.add_child(actions)
	for item in [["Edit picture", "edit_frame"], ["Repair", "repair_picture"], ["Duplicate", "duplicate_frames"], ["Disable", "disable_frames"], ["Enable", "enable_frames"], ["Remove", "delete_frames"]]:
		_button(actions, item[0], item[1], "Use this action on the selected picture or pictures.")
	_menu(actions, "Playback pictures", [["Play enabled pictures", "play_enabled"], ["Inspect complete sequence", "play_all"], ["Enable every picture", "enable_all"]])
	var size_picker := OptionButton.new()
	for caption in ["Small previews", "Medium previews", "Large previews"]:
		size_picker.add_item(caption)
	size_picker.name = "AnimationThumbnailSize"
	size_picker.item_selected.connect(_choose_thumbnail_size)
	actions.add_child(size_picker)
	var scrolling := ScrollContainer.new()
	_timeline_scroll = scrolling
	scrolling.custom_minimum_size.y = 91
	scrolling.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scrolling)
	_timeline = UI.row(scrolling, 5)


func _choose_thumbnail_size(index: int) -> void:
	_thumbnail_size = [76, 100, 132][index]
	_timeline_scroll.custom_minimum_size.y = _thumbnail_size + 15
	for button in _frame_buttons:
		button.custom_minimum_size = Vector2(_thumbnail_size, _thumbnail_size - 8)


func _number(parent: Node, minimum: float, maximum: float, value: float, step := 1.0) -> SpinBox:
	var result := SpinBox.new()
	result.min_value = minimum
	result.max_value = maximum
	result.value = value
	result.step = step
	result.custom_minimum_size.x = 78
	parent.add_child(result)
	return result


func _field(parent: Node, caption: String, minimum: float, maximum: float, value: float, pose := true) -> SpinBox:
	var row := UI.row(parent, 4)
	row.add_child(UI.label(caption, 12, UI.MUTED))
	UI.spacer(row)
	var input := _number(row, minimum, maximum, value)
	input.value_changed.connect(func(_value: float) -> void:
		if pose:
			_draft_change()
		else:
			comparison_changed()
	)
	return input


func _toggle(parent: Node, caption: String, initial := false, pose := true) -> CheckButton:
	var input := CheckButton.new()
	input.text = caption
	input.button_pressed = initial
	input.toggled.connect(func(_value: bool) -> void:
		if pose:
			_draft_change()
		else:
			comparison_changed()
	)
	parent.add_child(input)
	return input


func _choice(parent: Node, labels: Array) -> OptionButton:
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	field.custom_minimum_size.x = 99
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in labels:
		field.add_item(item)
	parent.add_child(field)
	return field


func _button(parent: Node, caption: String, action: String, help: String, accent := false) -> Button:
	var button := UI.button(caption, help, func() -> void: requested.emit(action), "primary" if accent else "")
	button.name = "Animation" + action.capitalize().replace(" ", "")
	parent.add_child(button)
	return button


func _menu(parent: Node, caption: String, choices: Array) -> void:
	var menu := MenuButton.new()
	menu.text = caption
	if caption == "AI and GIF":
		menu.name = "AnimationAiMenu"
	parent.add_child(menu)
	var popup := menu.get_popup()
	for option in choices:
		popup.add_item(option[0])
	popup.id_pressed.connect(func(index: int) -> void: requested.emit(choices[index][1]))


func notice(message: String) -> void:
	_status.text = message


func install(value: Project) -> void:
	project = value
	clipboard.clear()
	_pieces.clear()
	picked = ""
	_empty.visible = not project
	_work.visible = project != null
	if project:
		preview.extent = project.dimensions
		changed()
		notice("Choose a movement, add pictures, or set poses for your pieces.")


func changed() -> void:
	playing = false
	loop = project.sequence().get("loop", true)
	_cycling.set_pressed_no_signal(loop)
	elapsed = 0.0
	pending_pose = {}
	_epoch += 1
	_cache.clear()
	_thumbs.clear()
	_thumb_sides.clear()
	_render_failed.clear()
	_full = null
	_full_key = ""
	_play.text = "Play"
	selected = [project.current]
	selected_anchor = project.current
	_header.text = project.name + (" · Unsaved" if project.dirty() else "")
	_undo.disabled = not project.can_undo()
	_redo.disabled = not project.can_redo()
	_movement.clear()
	for item in project.sequences:
		_movement.add_item("%s · %s" % [item.name, item.direction])
	_movement.select(project.active)
	_build_frames()
	_focus_frame()
	set_process(true)
	project_changed.emit()


func _build_frames() -> void:
	for child in _timeline.get_children():
		_timeline.remove_child(child)
		child.queue_free()
	_frame_buttons.clear()
	var frames: Array = project.sequence().frames
	for index in frames.size():
		var button := Button.new()
		button.custom_minimum_size = Vector2(_thumbnail_size, _thumbnail_size - 8)
		button.toggle_mode = true
		button.tooltip_text = "Choose this picture. Hold Ctrl to choose several, or Shift for a range."
		var content := UI.column(button, 2)
		content.mouse_filter = MOUSE_FILTER_IGNORE
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_top = 5
		content.offset_bottom = -3
		var thumbnail := TextureRect.new()
		thumbnail.name = "FrameThumbnail"
		thumbnail.custom_minimum_size = Vector2(52, 42)
		thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumbnail.texture_filter = TEXTURE_FILTER_NEAREST
		thumbnail.size_flags_vertical = SIZE_EXPAND_FILL
		thumbnail.mouse_filter = MOUSE_FILTER_IGNORE
		thumbnail.texture = _thumbs.get(index)
		content.add_child(thumbnail)
		var enabled: bool = frames[index].get("enabled", true)
		thumbnail.modulate.a = 1.0 if enabled else 0.38
		var label := UI.label("%02d · %d ms%s" % [index + 1, frames[index].ms, "" if enabled else " · Off"], 11, UI.TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(label)
		button.pressed.connect(_select_click.bind(index))
		button.set_drag_forwarding(_begin_frame_drag.bind(button, index), _frame_drag_over.bind(button), _drop_frames.bind(button, index))
		_frame_buttons.append(button)
		_timeline.add_child(button)


func _begin_frame_drag(_where: Vector2, button: Button, index: int) -> Variant:
	var indices: Array[int] = selected.duplicate() if index in selected else [index]
	var badge := UI.label("Move %d selected picture(s)" % indices.size(), 14, UI.ACCENT)
	button.set_drag_preview(badge)
	return {"sequence": project.sequence().id, "revision": project.revision, "indices": indices}


func _frame_drag_over(where: Vector2, data: Variant, button: Button) -> bool:
	if not data is Dictionary or data.get("sequence") != project.sequence().id or data.get("revision") != project.revision:
		return false
	var marker := _timeline.get_node_or_null("InsertionLine") as ColorRect
	if not marker:
		marker = ColorRect.new()
		marker.name = "InsertionLine"
		marker.set_as_top_level(true)
		marker.mouse_filter = MOUSE_FILTER_IGNORE
		marker.color = UI.ACCENT
		_timeline.add_child(marker)
	marker.global_position = button.global_position + Vector2(button.size.x if where.x >= button.size.x * 0.5 else -2, 0)
	marker.size = Vector2(3, button.size.y)
	return true


func _drop_frames(where: Vector2, data: Variant, button: Button, index: int) -> void:
	if not data is Dictionary or data.get("sequence") != project.sequence().id or data.get("revision") != project.revision:
		return
	var moved: Array[String] = []
	for source: int in data.indices:
		if source >= 0 and source < project.sequence().frames.size():
			moved.append(project.sequence().frames[source].id)
	var at := index + int(where.x >= button.size.x * 0.5)
	if project.reorder_frames(data.indices, at):
		changed()
		selected.clear()
		for picture in project.sequence().frames.size():
			if project.sequence().frames[picture].id in moved:
				selected.append(picture)
		selected_anchor = project.current
		_focus_frame()
		notice("Picture order updated. Playback and export follow this order.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _timeline:
		var marker := _timeline.get_node_or_null("InsertionLine")
		if marker:
			marker.queue_free()


func _select_click(index: int) -> void:
	if Input.is_key_pressed(KEY_SHIFT):
		selected.clear()
		for i in range(mini(selected_anchor, index), maxi(selected_anchor, index) + 1):
			selected.append(i)
	elif Input.is_key_pressed(KEY_CTRL):
		if index in selected and selected.size() > 1:
			selected.erase(index)
		elif index not in selected:
			selected.append(index)
	else:
		selected.assign([index])
		selected_anchor = index
	selected.sort()
	go(index if index in selected else selected[0], false)


func go(index: int, single := true) -> void:
	if not project:
		return
	project.select_frame(index)
	if single:
		selected.assign([project.current])
		selected_anchor = project.current
	playing = false
	elapsed = 0.0
	_play.text = "Play"
	_clear_draft()
	_focus_frame()


func _focus_frame() -> void:
	if not project:
		return
	var art: Art = project.frame().art
	_pieces.clear()
	var active := -1
	for id in art.pieces:
		_pieces.add_item(art.pieces[id].name)
		_pieces.set_item_metadata(_pieces.item_count - 1, id)
		if picked == id:
			active = _pieces.item_count - 1
	if active < 0 and _pieces.item_count > 0:
		active = 0
	picked = str(_pieces.get_item_metadata(active)) if active >= 0 else ""
	if active >= 0:
		_pieces.select(active)
	_load_pose_controls()
	_duration.set_value_no_signal(project.frame().ms)
	_refresh_selection()
	_refresh_preview()


func _refresh_selection() -> void:
	_count.text = "Picture %d of %d · %d selected · %d × %d px" % [project.current + 1, project.sequence().frames.size(), selected.size(), project.dimensions.x, project.dimensions.y]
	for index in _frame_buttons.size():
		_frame_buttons[index].set_pressed_no_signal(index == project.current or index in selected)
		_frame_buttons[index].modulate = Color.WHITE if index == project.current else Color("#a4b3c9")


func choose_piece(id: String) -> void:
	if not project or not project.frame().art.pieces.has(id):
		return
	picked = id
	for index in _pieces.item_count:
		if _pieces.get_item_metadata(index) == id:
			_pieces.select(index)
			break
	_clear_draft()
	_load_pose_controls()
	_refresh_preview()


func _load_pose_controls() -> void:
	_inhale = true
	var art: Art = project.frame().art
	var info: Dictionary = art.pieces.get(picked, {})
	var pose := Render.pose_at(project.sequence(), project.current, picked, info, project.dimensions)
	_fields.pivot = Details.pair(pose.pivot)
	for field in ["x", "y", "angle", "order"]:
		_fields[field].set_value_no_signal(pose[field])
	for field in ["width", "height", "opacity"]:
		_fields[field].set_value_no_signal(pose[field] * 100)
	for field in ["visible", "flip_x", "flip_y"]:
		_fields[field].set_pressed_no_signal(pose[field])
	_fields.ease.select(pose.ease)
	_positions.clear()
	_positions.add_item("Current rotation point")
	for item in info.get("points", []):
		_positions.add_item(item.name)
		_positions.set_item_metadata(_positions.item_count - 1, item.pixel)
	_parents.clear()
	_parents.add_item("Move independently")
	_parents.set_item_metadata(0, "")
	var parent: String = project.sequence().links.get(picked, "")
	for id in art.pieces:
		if id != picked:
			_parents.add_item(art.pieces[id].name)
			_parents.set_item_metadata(_parents.item_count - 1, id)
			if id == parent:
				_parents.select(_parents.item_count - 1)
	preview.drag_piece = not picked.is_empty()
	_inhale = false


func _pick_pivot(index: int) -> void:
	if index >= 1:
		_fields.pivot = Details.pair(_positions.get_item_metadata(index))
		_draft_change()


func _mark_pivot(pixel: Vector2i) -> void:
	if picked.is_empty():
		return
	var states := Render.states(project.sequence(), project.current, project.dimensions, pending_pose)
	var world: Transform2D = states[picked].world
	var local := Vector2i((world.affine_inverse() * (Vector2(pixel) + Vector2(0.5, 0.5))).floor()).clamp(Vector2i.ZERO, project.dimensions - Vector2i.ONE)
	_fields.pivot = local
	_positions.select(0)
	_draft_change()


func _drag_pose(delta: Vector2) -> void:
	if picked.is_empty() or playing:
		return
	var parent: String = project.sequence().links.get(picked, "")
	var states := Render.states(project.sequence(), project.current, project.dimensions, pending_pose)
	if states.has(parent):
		var world: Transform2D = states[parent].world
		delta = world.affine_inverse().basis_xform(delta)
	_fields.x.set_value_no_signal(_fields.x.value + delta.x)
	_fields.y.set_value_no_signal(_fields.y.value + delta.y)
	_draft_change()


func _draft_change() -> void:
	if _inhale or not project:
		return
	if not picked.is_empty():
		pending_pose = {picked: pose_values()}
		notice("Previewing a pose. Save important pose to keep these changes.")
	_epoch += 1
	_full = null
	_render_failed.clear()
	_refresh_preview()
	set_process(true)


func comparison_changed() -> void:
	if not project:
		return
	_refresh_preview()
	set_process(true)


func pose_values() -> Dictionary:
	return {
		"x": _fields.x.value, "y": _fields.y.value, "angle": _fields.angle.value,
		"width": _fields.width.value / 100, "height": _fields.height.value / 100,
		"opacity": _fields.opacity.value / 100, "visible": _fields.visible.button_pressed,
		"order": int(_fields.order.value), "flip_x": _fields.flip_x.button_pressed, "flip_y": _fields.flip_y.button_pressed,
		"pivot": Details.packed(_fields.pivot), "ease": _fields.ease.selected,
	}


func _clear_draft() -> void:
	if pending_pose.is_empty():
		return
	pending_pose = {}
	_epoch += 1
	_full = null


func toggle_play() -> void:
	if not project:
		return
	if not playing:
		_plays_left = int(project.sequence().get("plays", 0 if loop else 1))
		_clear_draft()
		_play_indices = Project.active_indices(project.sequence().frames)
		if _include_disabled:
			_play_indices.assign(range(project.sequence().frames.size()))
		_play_frames.clear()
		for index in _play_indices:
			_play_frames.append(project.sequence().frames[index])
		if project.current not in _play_indices or (not loop and project.current == (_play_indices[0] if reverse else _play_indices[-1])):
			project.select_frame(_play_indices[-1] if reverse else _play_indices[0])
		_refresh_preview()
	playing = not playing
	elapsed = 0.0
	_play.text = "Pause" if playing else "Play"
	if not playing:
		_focus_frame()
	set_process(true)


func _key(index: int) -> String:
	if index == project.current and (preview.zoom_mode > 0 or not pending_pose.is_empty()):
		return "%d:%d:%d" % [index, preview.zoom_mode, _epoch]
	return str(index)


func _refresh_preview() -> void:
	if not project:
		return
	var index := project.current
	var key := _key(index)
	if _full_key == key and _full:
		preview.current = _full
	elif _cache.has(key):
		preview.current = _cache[key]
	else:
		preview.current = _cache.get(str(index))
	preview.ghosts.clear()
	if not playing:
		for distance in range(int(_nearby.value), 0, -1):
			for sign_value: int in [-1, 1]:
				var at := index + sign_value * distance
				if (sign_value < 0 and not _prior.button_pressed) or (sign_value > 0 and not _following.button_pressed):
					continue
				if _cache.has(str(at)):
					var tint := Color("#ffa0a3") if sign_value < 0 else Color("#99ecbf")
					tint.a = float(_strength.value) / 100.0 / distance
					preview.ghosts.append({"texture": _cache[str(at)], "color": tint})
	preview.guides = project.guides
	preview.pivot = Vector2(-1, -1)
	if not playing and not picked.is_empty():
		var states := Render.states(project.sequence(), index, project.dimensions, pending_pose)
		if states.has(picked):
			var world: Transform2D = states[picked].world
			preview.pivot = world * (Vector2(Details.pair(states[picked].pose.pivot)) + Vector2(0.5, 0.5))
	var art: Art = project.frame().art
	if _show_reference.button_pressed and not art.guide.is_empty():
		if _reference_record != art:
			var source := Artwork.decode_png(art.guide.png, art.guide.size)
			preview.reference = ImageTexture.create_from_image(source) if source else null
			_reference_record = art
		preview.reference_extent = art.guide.size
		preview.reference_position = art.guide.position
		preview.reference_opacity = art.guide.opacity
	else:
		preview.reference = null
		_reference_record = null
	preview.queue_redraw()
	set_process(true)


func _launch_preview(index: int, key: String, full: bool, thumb_side := 0) -> void:
	var draft := pending_pose.duplicate(true) if index == project.current and thumb_side == 0 else {}
	var movement := project.sequence().duplicate(true)
	_worker = Thread.new()
	_work_key = key
	_work_epoch = _epoch
	if _worker.start(_render.bind(movement, index, project.dimensions, 0 if full else (thumb_side if thumb_side > 0 else PREVIEW_SIDE), draft, thumb_side)) != OK:
		_worker = null
		_render_failed[key] = true


static func _render(movement: Dictionary, index: int, extent: Vector2i, side: int, draft: Dictionary, thumbnail := 0) -> Dictionary:
	return {"image": Render.picture(movement, index, extent, side, draft), "index": index, "full": side == 0, "thumbnail": thumbnail}


func _process(delta: float) -> void:
	if _worker and not _worker.is_alive():
		var output: Dictionary = _worker.wait_to_finish()
		_worker = null
		if project and _work_epoch == _epoch:
			_keep_preview(output)
	if not visible or not project:
		return
	if playing:
		elapsed += delta * 1000.0 * speed
		var next := Project.playback(_play_frames, maxi(0, _play_indices.find(project.current)), elapsed, -1 if reverse else 1, loop, _plays_left)
		_plays_left = next.plays_left
		elapsed = next.elapsed
		var next_picture: int = _play_indices[next.index]
		if project.current != next_picture:
			project.select_frame(next_picture)
			_refresh_selection()
			_refresh_preview()
		if not next.playing:
			playing = false
			_play.text = "Play"
			_focus_frame()
	if _worker:
		return
	var count: int = project.sequence().frames.size()
	var index := project.current
	var look := [index]
	for step in range(1, mini(7, count)):
		look.append(posmod(index + step * (-1 if reverse else 1), count))
		if step <= 3:
			look.append(posmod(index - step * (-1 if reverse else 1), count))
	for at: int in look:
		var key := _key(at)
		if not _cache.has(key) and not _render_failed.has(key) and not (_full and _full_key == key):
			_launch_preview(at, key, at == index and preview.zoom_mode > 0)
			return
	if not playing:
		var side := _thumbnail_size - 21
		for at in count:
			var key := "thumbnail/%d/%d" % [at, side]
			if _thumb_sides.get(at, 0) != side and not _render_failed.has(key):
				_launch_preview(at, key, false, side)
				return


func _keep_preview(data: Dictionary) -> void:
	var image: Image = data.image
	if not image:
		_render_failed[_work_key] = true
		notice("This picture needs more memory to preview. Try Fit view or a smaller picture.")
		return
	var texture := ImageTexture.create_from_image(image)
	if data.thumbnail > 0:
		if data.thumbnail == _thumbnail_size - 21 and data.index >= 0 and data.index < _frame_buttons.size():
			_thumbs[data.index] = texture
			_thumb_sides[data.index] = data.thumbnail
			_frame_buttons[data.index].find_child("FrameThumbnail", true, false).texture = texture
		return
	if data.full:
		_full = texture
		_full_key = _work_key
	else:
		_cache[_work_key] = texture
		while _cache.size() > CACHE_LIMIT:
			_cache.erase(_cache.keys()[0])
	if not _work_key.contains(":") and not _thumbs.has(data.index) and data.index < _frame_buttons.size():
		var extent := image.get_size()
		var ratio := minf(1.0, float(_thumbnail_size - 21) / maxi(extent.x, extent.y))
		var size_value := Vector2i((Vector2(extent) * ratio).round()).max(Vector2i.ONE)
		if size_value != extent:
			image.resize(size_value.x, size_value.y, Image.INTERPOLATE_NEAREST)
		var thumbnail := ImageTexture.create_from_image(image)
		_thumbs[data.index] = thumbnail
		_thumb_sides[data.index] = _thumbnail_size - 21
		_frame_buttons[data.index].find_child("FrameThumbnail", true, false).texture = thumbnail
	_refresh_preview()


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
