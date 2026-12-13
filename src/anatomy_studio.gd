extends VBoxContainer

const Guide = preload("res://src/preparation_guide.gd")
const Body = preload("res://src/body_preparation.gd")
const UI = preload("res://src/studio_style.gd")
const Project = preload("res://src/anatomy_project.gd")
const Moves = preload("res://src/equipment_motion.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Canvas = preload("res://src/anatomy_canvas.gd")
const Model = preload("res://src/anatomy_model.gd")
const Renderer = preload("res://src/anatomy_render.gd")
const Reference = preload("res://src/anatomy_reference.gd")
const Artwork = preload("res://src/artwork.gd")
const Files = preload("res://src/library_files.gd")
const Motion = preload("res://src/animation_project.gd")
const Art = preload("res://src/animation_art.gd")
const Film = preload("res://src/animation_render.gd")
const Catalog = preload("res://src/component_details.gd")
const PictureFiles = preload("res://src/assisted_art.gd")
const PoseShelf = preload("res://src/anatomy_pose_shelf.gd")
const WORKSPACE := "Anatomy & Pose Studio"
const TITLES := ["Character", "Pose", "Clothing & gear", "Camera & light", "Pixel artwork", "Movement"]
const FLAT_TITLES := ["Set up drawing", "Move body parts", "Inspect & repair", "Movement"]
const TURN_NAMES := ["Bend forward or back", "Turn left or right", "Tilt sideways"]
const DIRECTIONS := {"Front": 0.0, "Front right": 45.0, "Right": 90.0, "Back right": 135.0, "Back": 180.0,
	"Back left": -135.0, "Left": -90.0, "Front left": -45.0}

var studio
var undo_key: Button
var redo_key: Button
var guide
var project := Project.new()
var flat: Flat
var mode := 0
var tab := 0
var model: Model
var canvas: Canvas
var render := Renderer.new()
var reference := Reference.new()
var shelf := PoseShelf.new()
var study := false
var take: Motion
var take_mode := -1
var take_setup := {}
var _poses := {}
var _status: Label
var _title: Label
var _caption: Label
var _tools: VBoxContainer
var _section: OptionButton
var _mode: OptionButton
var _frames: OptionButton
var _duration: SpinBox
var _capture: Button
var _play_button: Button
var _playing := false
var _elapsed := 0.0
var _busy := false
var _cancelled := false
var _last_picture: Image
var _last_token := {}
var _flat_drawing: Artwork
var _preview := "character"
var _selected := "head"
var _flat_joint := ""
var _flat_layer := 0
var _flat_action := 0
var _pointer := {}
var _marks := PackedVector2Array()
var _pose_clipboard := {}
var _pose_before := {}
var _draft_pose: Variant = null
var _ref_image: Image
var _ref_marks := []
var _ref_hand_marks := false
var _ref_pick := 0
const MARK_ORDER := [[11, "left shoulder"], [12, "right shoulder"], [13, "left elbow"], [14, "right elbow"],
	[15, "left wrist"], [16, "right wrist"], [23, "left hip"], [24, "right hip"], [25, "left knee"],
	[26, "right knee"], [27, "left ankle"], [28, "right ankle"], [31, "left toes"], [32, "right toes"]]
var _part_options := Project.parts()
var _show_joints := true
var _actual := false
var _confirm_study: ConfirmationDialog
var _movement_cursor := 0.0
var _movement_preview := false
var _clock := 0.0
var _flat_refresh := false
var _show_missing := false


func _ready() -> void:
	name = "AnatomyPoseStudio"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	add_child(render)
	add_child(reference)
	var data_home: String = studio._artwork_locations().data
	reference.configure(data_home.path_join("pose-reference-work"))
	shelf.home = data_home.path_join("pose-library")
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 7)
	add_child(top)
	top.add_child(UI.label(WORKSPACE, 19, UI.TEXT, "heading"))
	_mode = OptionButton.new()
	_mode.name = "AnatomyMode"
	_mode.add_item("3D character")
	_mode.add_item("Movable drawing")
	_mode.item_selected.connect(_choose_mode)
	top.add_child(_mode)
	top.add_child(UI.button("New", "Start a separate character or movable drawing.", new_work, "ghost"))
	top.add_child(UI.button("Open", "Open a saved character, movable drawing, or original artwork.", open_picker, "ghost", "folder"))
	top.add_child(UI.button("Save", "Keep the editable character and pose.", save, "ghost", "file"))
	undo_key = UI.button("Undo", "Reverse the last change (Ctrl+Z).", _history.bind(false), "", "undo")
	redo_key = UI.button("Redo", "Restore the last change (Ctrl+Y or Ctrl+Shift+Z).", _history.bind(true), "", "redo")
	top.add_child(undo_key)
	top.add_child(redo_key)
	_capture = UI.button("Capture Pose as Frame", "Keep this pose as independent animation pixels.", capture, "primary", "plus")
	_capture.name = "CapturePoseAsFrame"
	top.add_child(_capture)
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var left_panel := UI.panel(UI.PANEL, 9)
	left_panel.custom_minimum_size.x = 290
	split.add_child(left_panel)
	var left := UI.column(UI.margin(left_panel, 9, 8, 9, 7), 6)
	_section = OptionButton.new()
	_section.name = "AnatomySection"
	_section.item_selected.connect(_switch_tab)
	left.add_child(_section)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	left.add_child(scroll)
	_tools = VBoxContainer.new()
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools.add_theme_constant_override("separation", 7)
	scroll.add_child(_tools)
	var right_panel := UI.panel(UI.INSET, 10)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right_panel)
	var right := UI.column(UI.margin(right_panel, 8, 8, 8, 8), 5)
	var heading := UI.row(right, 8)
	_title = UI.label("", 17, UI.TEXT, "heading")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_caption = UI.label("", 12, UI.MUTED)
	_caption.clip_text=true
	_caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_caption.size_flags_stretch_ratio=1.7
	heading.add_child(_caption)
	heading.add_child(UI.button("Return to posing", "Return to the editable character.", _back_to_character, "ghost"))
	canvas = Canvas.new()
	canvas.name = "AnatomyPreview"
	canvas.custom_minimum_size = Vector2(365, 215)
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.pointer_down.connect(_pointer_down)
	canvas.pointer_drag.connect(_pointer_drag)
	canvas.pointer_up.connect(_pointer_up)
	canvas.scroll.connect(_zoom)
	canvas.resized.connect(_draw_guides)
	right.add_child(canvas)
	var timeline := HFlowContainer.new()
	timeline.add_theme_constant_override("h_separation", 5)
	right.add_child(timeline)
	_frames = OptionButton.new()
	_frames.name = "CapturedFrames"
	_frames.item_selected.connect(show_frame)
	timeline.add_child(_frames)
	_play_button = UI.button("Play", "Play or pause the captured independent pictures.", play)
	_play_button.name = "PlayCapturedFrames"
	timeline.add_child(_play_button)
	timeline.add_child(UI.button("Frames", "Insert, replace, duplicate, reorder, or delete captured pictures.", _frame_actions))
	_duration = SpinBox.new()
	_duration.name = "CapturedDuration"
	_duration.min_value = Motion.MIN_MS
	_duration.max_value = Motion.MAX_MS
	_duration.step = 5
	_duration.suffix = "ms"
	_duration.value_changed.connect(_time_selected)
	timeline.add_child(_duration)
	timeline.add_child(UI.button("Edit pixels", "Open the selected picture in Draw Artwork.", open_take.bind("edit")))
	timeline.add_child(UI.button("Save & export", "Open the captured movement in Animation Studio.", open_take.bind("open"), "primary"))
	var footer := UI.row(right, 5)
	_status = UI.wrapped("Choose a character, adjust a pose, then capture your first picture.", 13)
	_status.name = "AnatomyStatus"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status)
	footer.add_child(UI.button("Cancel work", "Cancel a picture render or local reference check.", cancel, "ghost"))
	_rebuild()
	_refresh_frames()
	hide()


func visit() -> void:
	if DisplayServer.get_name() != "headless":
		_redraw()


func _choose_mode(index: int) -> void:
	if _busy:
		_mode.select(mode)
		return
	_playing = false
	_movement_preview = false
	mode = index
	tab = 0
	_draft_pose = null
	_preview = "character"
	_rebuild()
	_redraw()


func _switch_tab(index: int) -> void:
	tab = index
	_rebuild()
	if _preview == "character":
		_draw_guides()


func _rebuild() -> void:
	_section.clear()
	for title in TITLES if mode == 0 else FLAT_TITLES:
		_section.add_item(title)
	_section.select(tab)
	for child in _tools.get_children():
		_tools.remove_child(child)
		child.queue_free()
	if mode == 0:
		match tab:
			0: _character_controls()
			1: _posing_controls()
			2: _clothes_controls()
			3: _camera_controls()
			4: _pixel_controls()
			5: _movement_controls()
	elif not flat:
		_text("Open a drawing, picture, or assembled character to keep a separate movable copy.")
		_button("Make this character movable", _choose_flat, "primary")
		_button("Create an animation-ready character", create_ready)
		_button("Try a practice character", _practice_flat)
	else:
		match tab:
			0: _flat_setup()
			1: _flat_pose_controls()
			2: _flat_repair_controls()
			3: _movement_controls()


func _text(message: String) -> void:
	_tools.add_child(UI.wrapped(message, 13))


func _button(label: String, action: Callable, prominence := "") -> Button:
	var button := UI.button(label, label, action, prominence)
	_tools.add_child(button)
	return button


func _choice(parent: Node, title: String, options: Array, index: int, on_change: Callable) -> OptionButton:
	if not title.is_empty():
		parent.add_child(UI.label(title, 13))
	var control := OptionButton.new()
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for value in options:
		control.add_item(str(value))
	control.select(clampi(index, 0, options.size() - 1))
	control.item_selected.connect(on_change)
	parent.add_child(control)
	return control


func _check(label: String, checked: bool, action: Callable) -> void:
	var control := CheckBox.new()
	control.text = label
	control.button_pressed = checked
	control.toggled.connect(action)
	_tools.add_child(control)


func _number(label: String, value: float, low: float, high: float, step: float, action: Callable, suffix := "") -> SpinBox:
	var row := UI.row(_tools, 5)
	var caption := UI.label(label, 13)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(caption)
	var number := SpinBox.new()
	number.min_value = low
	number.max_value = high
	number.step = step
	number.suffix = suffix
	number.value = value
	number.value_changed.connect(action)
	row.add_child(number)
	return number


func _line(label: String, value: String, action: Callable) -> LineEdit:
	var line := LineEdit.new()
	line.text = value
	line.max_length = 100
	line.placeholder_text = label
	line.text_submitted.connect(func(input: String) -> void: action.call(input))
	line.focus_exited.connect(func() -> void: action.call(line.text))
	_tools.add_child(line)
	return line


func _color(label: String, key: String, group := "") -> void:
	var row := UI.row(_tools, 8)
	var caption := UI.label(label, 13)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var control := ColorPickerButton.new()
	control.edit_alpha = false
	control.color = Color(project.state[key] if group.is_empty() else project.state[group][key])
	control.custom_minimum_size = Vector2(54, 28)
	control.color_changed.connect(func(value: Color) -> void: _set_character(value.to_html(false), key, group))
	row.add_child(control)


func _set_character(next_value: Variant, key: String, group := "") -> void:
	var next := project.state.duplicate(true)
	if group.is_empty():
		next[key] = next_value
	else:
		next[group][key] = next_value
	if project.change(next):
		_changed()


func _body(value: float, key: String) -> void:
	_set_character(value / 100.0, key, "body")


func _character_controls() -> void:
	_line("Character name", project.title(), _set_character.bind("name"))
	_choice(_tools, "Adult body foundation", ["Masculine", "Feminine"], project.state.foundation, _foundation)
	_choice(_tools, "Starting appearance", ["Choose a starting appearance…", "Realistic adult", "Stylized adventurer", "Tall athletic figure", "Compact figure"],
		0, _preset)
	_text("Choose body proportions and colors. The preview updates as you work.")
	for key in Project.BODY:
		var row := _number(Project.BODY[key], 100.0 * float(project.state.body.get(key, 0.0)), -100, 100, 5, _body.bind(key))
		row.get_line_edit().tooltip_text = "Enter 0 to restore this adjustment. Use the arrows to see changes live."
	_button("Reset body adjustments", func() -> void: _set_character({}, "body"); _rebuild())
	_color("Skin color", "skin")
	_color("Eye color", "eyes")
	_color("Hair color", "hair_color")
	_choice(_tools, "Hairstyle", ["No hair", "Side-swept crop", "Bob", "Curls"], Project.HAIR.find(project.state.hair),
		func(index: int) -> void: _set_character(Project.HAIR[index], "hair"))
	for item in [["Freckles", "freckles"], ["Facial scar", "scar"], ["Stubble", "facial_hair"]]:
		_number(item[0], project.state[item[1]] * 100, 0, 100, 5, func(value: float) -> void: _set_character(value / 100.0, item[1]))
	_button("Randomize body choices", _randomize)
	_button("Choose which adjustments to lock", _locks)
	_button("Save appearance preset", _save_appearance)
	_button("Open appearance preset", _open_appearance)
	_button("Duplicate character", _duplicate)
	_button("Reset character…", _reset_character)


func _foundation(index: int) -> void:
	var next := project.state.duplicate(true)
	next.foundation = index
	next.outfit = Project.OUTFITS[index] if index == 0 else "training_clothes"
	if index == 0:
		next.outfit = "casual_clothes"
	project.change(next)
	_rebuild()
	_changed()


func _preset(index: int) -> void:
	if index == 0:
		return
	var presets := [{}, {"face": 0.62, "r_hand": 0.32, "l_hand": 0.32, "shoulders": 0.46},
		{"height": 0.54, "muscle": 0.59, "shoulders": 0.42}, {"height": -0.42, "torso": -0.3, "hips": 0.33}]
	_set_character(presets[index - 1], "body")
	_rebuild()


func _randomize() -> void:
	var body: Dictionary = project.state.body.duplicate()
	for key in Project.BODY:
		if key not in project.state.locks:
			body[key] = snappedf(randf_range(-0.43, 0.43), 0.05)
	_set_character(body, "body")
	_rebuild()


func _locks() -> void:
	var form := _dialog("Keep these adjustments when randomizing", "Keep choices")
	var scroller := ScrollContainer.new()
	scroller.custom_minimum_size = Vector2(365, 300)
	form.body.add_child(scroller)
	var column := UI.column(scroller, 3)
	var buttons := {}
	for key in Project.BODY:
		var check := CheckBox.new()
		check.text = Project.BODY[key]
		check.button_pressed = key in project.state.locks
		buttons[key] = check
		column.add_child(check)
	_finish_dialog(form.dialog, func() -> void:
		var locked := []
		for key in buttons:
			if buttons[key].button_pressed:
				locked.append(key)
		_set_character(locked, "locks")
	)


func _clothes_controls() -> void:
	_text("Clothing and hair follow the body. Choose each hand and wrist separately.")
	_choice(_tools, "Outfit", ["Training clothes", "Casual clothes"], Project.OUTFITS.find(project.state.outfit),
		func(index: int) -> void: _set_character(Project.OUTFITS[index], "outfit"))
	_check("Shoes", project.state.shoes, _set_character.bind("shoes"))
	_check("Hat", project.state.hat, _set_character.bind("hat"))
	_check("Helmet", project.state.helmet, _set_character.bind("helmet"))
	_check("Chest guard", project.state.armor, _set_character.bind("armor"))
	_check("Belt", project.state.belt, _set_character.bind("belt"))
	_check("Pendant", project.state.pendant, _set_character.bind("pendant"))
	for side in ["left", "right"]:
		_choice(_tools, side.capitalize() + " hand", ["Empty", "Staff", "Lantern", "Sword"], Project.HELD.find(project.state[side + "_hand"]),
			func(index: int) -> void: _set_character(Project.HELD[index], side + "_hand"))
		_check(side.capitalize() + " wristband", project.state[side + "_band"], _set_character.bind(side + "_band"))
		_check(side.capitalize() + " glove", project.state[side + "_glove"], _set_character.bind(side + "_glove"))
	_button("Continue in Fashion Studio", _fashion_copy)
	_button("Return to clothing" if study else "Adult figure study…", _study_offer)
	if study:
		_text("Adult figure study is visible for this session. Return to clothing before capturing or sharing a movement.")


func _posing_controls() -> void:
	_text("Pick a body part in the list or click a dot in the preview. Bend, turn, or tilt it to find the pose.")
	var keys := _part_options.keys()
	var labels := keys.map(func(key: String) -> String: return _part_options[key][0])
	_choice(_tools, "Body part", labels, keys.find(_selected), func(index: int) -> void: _selected = keys[index]; _rebuild(); _draw_guides())
	var spec: Array = _part_options[_selected]
	var angles: Array = project.state.pose.get(_selected, [0, 0, 0])
	for axis in 3:
		_number(TURN_NAMES[axis], angles[axis], spec[1][axis], spec[2][axis], 1, _turn_3d.bind(axis), "°")
	_check("Show body-part guides", _show_joints, _toggle_guides)
	_button("Reset this body part", func() -> void:
		var pose: Dictionary = project.state.pose.duplicate(true)
		pose.erase(_selected)
		_set_character(pose, "pose")
		_rebuild()
	)
	_button("Reset pose", func() -> void: _set_character({}, "pose"); _rebuild())
	_button("Mirror pose", func() -> void: _set_character(Project.mirror(project.state.pose), "pose"); _rebuild())
	_button("Copy pose", _copy_pose)
	_button("Paste pose", _paste_pose)
	_button("Browse or save poses", _pose_library, "primary")
	_button("Match a reference picture", _reference_picker)


func _turn_3d(value: float, axis: int) -> void:
	var pose: Dictionary = project.state.pose.duplicate(true)
	var angles: Array = pose.get(_selected, [0, 0, 0]).duplicate()
	angles[axis] = value
	pose[_selected] = angles
	_set_character(pose, "pose")


func _camera_controls() -> void:
	_text("Drag to turn around the character. Right-drag to move the view. Scroll to look closer.")
	_choice(_tools, "View from", ["Choose a view…"] + DIRECTIONS.keys(), 0,
		func(index: int) -> void:
			if index > 0:
				_set_character(DIRECTIONS.values()[index - 1], "angle", "view")
				_rebuild()
	)
	for spec in [["Turn", "angle", -180, 180, 1], ["Look up or down", "tilt", -55, 65, 1], ["Camera zoom", "zoom", 0.55, 2.6, 0.05],
			["Move view sideways", "shift_x", -1.0, 1.0, 0.02], ["Move view vertically", "shift_y", -1.0, 1.0, 0.02]]:
		_number(spec[0], project.state.view[spec[1]], spec[2], spec[3], spec[4], _set_character.bind(spec[1], "view"))
	_check("Perspective view", project.state.view.perspective, _set_character.bind("perspective", "view"))
	_check("Show floor and alignment", project.state.view.guides, _set_character.bind("guides", "view"))
	_choice(_tools, "Live preview quality", ["Light", "Balanced", "Full"], [0.50, 0.75, 1.0].find(canvas.quality),
		func(index: int) -> void: canvas.quality = [0.50, 0.75, 1.0][index]; canvas._resize_preview())
	_number("Light direction", project.state.render.light, -180, 180, 1, _set_character.bind("light", "render"), "°")
	_number("Light intensity", project.state.render.energy, 0, 2.0, 0.05, _set_character.bind("energy", "render"))
	_button("Reset camera", func() -> void: _set_character(Project.defaults().view, "view"); _rebuild())


func _pixel_controls() -> void:
	var settings: Dictionary = project.state.render
	_choice(_tools, "Starting style", Project.STYLES, settings.style, _style)
	_choice(_tools, "Finished size", ["Choose size…", "64 × 128", "128 × 256", "256 × 512", "512 × 1024", "1024 × 2048"],
		0, _render_size)
	for spec in [["Width", "width", 1, 4096, 1], ["Height", "height", 1, 4096, 1], ["Rendering detail", "detail", 0.5, 2.0, 0.05],
			["Character size", "size", 0.15, 1.10, 0.025], ["Shadow levels", "shadows", 0, 9, 1], ["Color limit", "colors", 0, 128, 1],
			["Outline width", "outline", 0, 3, 1], ["Edge softness", "softness", 0, 1, 0.05]]:
		_number(spec[0], settings[spec[1]], spec[2], spec[3], spec[4], _set_character.bind(spec[1], "render"))
	_choice(_tools, "Color palette", ["From character colors", "Classic adventure", "Muted natural colors", "Warm illustrated colors"],
		settings.palette, _set_character.bind("palette", "render"))
	_check("Transparent background", settings.transparent, _set_character.bind("transparent", "render"))
	_color("Background color", "background", "render")
	_check("Show actual pixels", _actual, func(value: bool) -> void: _actual = value; _show_picture())
	_button("Render pixel artwork", preview_render, "primary")
	_button("Open as new drawing", accept_picture.bind("draw"))
	_button("Add as a layer in current drawing", accept_picture.bind("layer"))
	_button("Save drawing to Artwork Library", accept_picture.bind("library"))


func _style(index: int) -> void:
	var values: Array = Project.STYLE_DEFAULTS[index]
	var next := project.state.duplicate(true)
	next.render.merge({"style": index, "detail": values[0], "colors": values[1], "outline": values[2], "softness": values[3], "shadows": values[4]}, true)
	project.change(next)
	_changed()
	_rebuild()


func _render_size(index: int) -> void:
	if index <= 0:
		return
	var next := project.state.duplicate(true)
	next.render.width = 1 << (index + 5)
	next.render.height = next.render.width * 2
	project.change(next)
	_changed()
	_rebuild()


func _can_move() -> bool:
	if not flat or flat.connected_count()==0:
		notice(Body.NO_ART)
		return false
	return true


func _flat_setup() -> void:
	_button("Guide me through preparation", open_guide, "primary")
	_text(Body.status(flat))
	if flat.connection_warning!="":
		_text(flat.connection_warning)
	if flat.connected_count()==0:
		_text(Body.NO_ART)
		_button("Connect artwork",open_guide.bind(2))
	else:
		_button("Test movement",open_guide.bind(5))
	if not flat.state.get("view_confirmed",true):
		_text("Check the suggested direction in the guide or choose the drawn view below.")
	_line("Character name", flat.title(), _set_flat.bind("name"))
	var skeletons := ["Choose a skeleton…"] + Flat.STARTERS
	var active: int = flat.state.get("starter",Flat.STARTERS.find(flat.state.get("family","")))+1
	if not flat.state.joints.is_empty() and (flat.state.get("customized",false) or active==0):
		skeletons.append("Customized · " + (str(skeletons[active]) if active>0 else "My joints"))
		active = skeletons.size()-1
	_choice(_tools, "Starting skeleton", skeletons, active, _seed_flat)
	var views: Array = DIRECTIONS.keys() + ["Side"]
	if flat.state.view not in views:
		views.append(flat.state.view)
	_choice(_tools, "Drawn view", views, views.find(flat.state.view),
		func(index: int) -> void:
			if views[index]!="Unconfirmed":
				_set_flat(views[index], "view")
			if not Flat.Fit.ready(flat):
				notice("Some clothing is missing this view. Open Fit to character to add drawings."))
	_flat_parts()
	var operations := ["Move joint locations", "Draw around a body part", "Pick a joint"]
	_choice(_tools, "When I click the drawing", operations, clampi(_flat_action, 0, 2), _flat_tool)
	_flat_layers()
	_button("Make this layer follow the joint", _bind_flat, "primary")
	_button("Match clearly named layers", _match_layers)
	_button("Automatically place joints", open_guide.bind(1))
	_button("Automatically separate body parts", open_guide.bind(2))
	_button("Repair missing artwork", open_guide.bind(3))
	_button("Create an animation-ready character", open_guide.bind(4))
	_button("Fit to character", studio._equipment.bind(0))
	_button("Separate the marked pixels", _split_flat)
	_button("Use artwork from the library", _add_piece_picker)
	_button("Add a joint", _add_joint)
	_button("Rename or reconnect a joint", _edit_joint)
	_button("Remove selected joint…", _remove_joint)
	_button("Save skeleton template", _save_skeleton)
	_button("Open a skeleton template", _load_skeleton)
	_button("Try moving the character", func() -> void: _flat_action = 3; _switch_tab(1); _back_to_character(), "primary")
	_button("Try a practice character", _practice_flat)


func _flat_parts() -> void:
	var rows: Array = flat.state.joints
	var names: Array = rows.map(func(value: Dictionary) -> String: return Body.label(value))
	var ids: Array = rows.map(func(value: Dictionary) -> String: return value.id)
	if ids.is_empty():
		return
	if _flat_joint not in ids:
		_flat_joint = ids[0]
	_choice(_tools, "Joint", names, ids.find(_flat_joint), func(index: int) -> void: _flat_joint = ids[index]; _rebuild(); _draw_guides()).tooltip_text = "The part turns around the joint in parentheses. Left and right belong to the character."


func _flat_layers() -> void:
	_flat_layer = clampi(_flat_layer, 0, flat.pieces.layers.size() - 1)
	_choice(_tools, "Drawing layer", flat.pieces.layers.map(func(layer: Dictionary) -> String: return layer.name), _flat_layer,
		func(index: int) -> void: _flat_layer = index; _rebuild())


func _flat_pose_controls() -> void:
	_text(Body.status(flat))
	if not _can_move():
		_text(Body.NO_ART)
		_button("Connect artwork",open_guide.bind(2),"primary")
		_button("Set up drawing",_switch_tab.bind(0))
		return
	_button("Test movement and adjust overlaps",open_guide.bind(5))
	_button("Fit to character", studio._equipment.bind(0))
	for item in flat.state.get("equipment", []):
		if item.mode == 3:
			_number("Swing " + item.name, flat.state.pose.get(item.id, 0), -180, 180, 1, func(value):
				flat.set_pose(flat.state.pose.merged({item.id: value}, true))
				_changed()
			, "°")
	_text("Drag a joint to turn that part. To raise a hand or move a foot, choose the option that lets the connected parts follow.")
	_flat_parts()
	_choice(_tools, "When I drag", ["Turn one body part", "Move a hand or foot and let connected parts follow"], int(_flat_action == 4),
		func(index: int) -> void: _flat_action = index + 3)
	if _flat_action < 3:
		_flat_action = 3
	var joint: Dictionary = flat.joint(_flat_joint)
	if not joint.is_empty():
		_number("Turn", flat.state.pose.get(_flat_joint, 0.0), joint.min, joint.max, 1, _turn_flat, "°")
		_check("Lock this joint", joint.locked, func(value: bool) -> void: flat.edit_joint(_flat_joint, "locked", value); _changed())
	_button("Reset this body part", func() -> void: _turn_flat(0); _rebuild())
	_button("Reset pose", func() -> void: flat.set_pose({}); _changed(); _rebuild())
	_button("Mirror joint positions", _mirror_flat)
	_button("Copy pose", _copy_pose)
	_button("Paste pose", _paste_pose)
	_button("Browse or save poses", _pose_library, "primary")
	_button("Match a reference picture", _reference_picker)


func _flat_repair_controls() -> void:
	_button("Repair missing artwork", open_guide.bind(3), "primary")
	_button("Review animation readiness", open_guide.bind(5))
	_text("The drawing contains only the pixels someone drew. Check newly opened spaces and add any missing artwork on a separate layer.")
	_choice(_tools, "How the artwork bends", ["Rigid pieces", "Flexible joint edges", "Smooth joint bend", "Rounded overlaps"], flat.state.deform, _set_flat.bind("deform"))
	_check("Smooth the pixels", flat.state.smooth, _set_flat.bind("smooth"))
	_flat_layers()
	var binding: Dictionary = flat.state.bindings.get(flat.pieces.layers[_flat_layer].prep_id, {})
	_check("Show this layer", binding.get("visible", true), func(value: bool) -> void: flat.bind_layer(_flat_layer, str(binding.get("joint", "")), {"visible": value}); _changed())
	_number("Layer order adjustment", binding.get("order", 0), -100, 100, 1,
		func(value: float) -> void: flat.bind_layer(_flat_layer, str(binding.get("joint", "")), {"order": int(value)}); _changed())
	_check("Highlight newly clear areas", _show_missing, func(value: bool) -> void: _show_missing = value; _redraw())
	_button("Compare original artwork", _compare_flat)
	_button("Open posed drawing for repair", _open_flat_copy.bind(false), "primary")
	_button("Repair a copy with Create Artwork", _open_flat_copy.bind(true))
	_button("Use artwork from the library", _add_piece_picker)
	_button("Save posed drawing to Artwork Library", _save_flat_copy)


func _set_flat(value: Variant, key: String) -> void:
	if key=="deform" and value==3 and not flat.state.has("coverage"):
		_rebuild()
		open_guide(5)
		if is_instance_valid(guide) and guide.page==5:
			guide._try_coverage()
		return
	var next: Dictionary = flat.state.duplicate(true)
	next[key] = value
	if key=="view":
		next.view_confirmed = true
	if flat._change(next):
		_changed()


func _seed_flat(index: int) -> void:
	if index <= 0 or index>Flat.STARTERS.size():
		_rebuild()
		return
	var seed := func() -> void:
		flat.seed(index - 1)
		_flat_joint = flat.state.joints[0].id
		_changed()
		_rebuild()
	if flat.state.joints.is_empty():
		seed.call()
	else:
		_rebuild()
		_confirm("Replace the working skeleton?", "This replaces joint positions and clears connections and the current pose. Undo restores the previous setup.", "Use this skeleton", seed)


func _flat_tool(index: int) -> void:
	_flat_action = index
	_marks.clear()
	_back_to_character()


func _turn_flat(value: float) -> void:
	if flat and _can_move():
		flat.turn(_flat_joint, value)
		_changed()


func _bind_flat() -> void:
	if _flat_joint.is_empty():
		notice("Choose or add the joint you want this layer to follow.")
		return
	flat.bind_layer(_flat_layer, _flat_joint)
	studio._learning.record_action("anatomy_bind")
	_changed()
	notice("This layer now follows " + str(flat.joint(_flat_joint).label) + ".")


func _match_layers() -> void:
	var next: Dictionary = flat.state.duplicate(true)
	var suggestions := PackedStringArray()
	for layer in flat.pieces.layers:
		var id: String = layer.prep_id
		if next.bindings.has(id):
			continue
		for joint in next.joints:
			if str(joint.label).to_lower() == str(layer.name).to_lower():
				suggestions.append(str(layer.name) + " follows " + str(joint.label))
				next.bindings[id] = {"joint": joint.id, "order": 0, "visible": true}
				break
	if suggestions.is_empty():
		notice("No unconnected layer names match a joint exactly. Choose the matching layer and joint yourself.")
		return
	_confirm("Review layer matches", "\n".join(suggestions), "Use these matches", func() -> void:
		flat._change(next)
		studio._learning.record_action("anatomy_bind")
		_changed()
		notice("Named layers connected. Check how they turn in Move body parts.")
	)


func _split_flat() -> void:
	if _marks.size() < 3 or _flat_joint.is_empty():
		notice("Choose a joint and draw around its body part to separate those pixels.")
		return
	var problem := flat.mark(_flat_layer, _marks, flat.joint(_flat_joint).label, _flat_joint)
	if not problem.is_empty():
		notice(problem)
		return
	_marks.clear()
	_flat_layer = flat.pieces.selected
	_changed()
	_rebuild()
	notice("The marked pixels are now on their own movable layer. The original drawing is preserved.")


func _add_joint() -> void:
	var form := _dialog("Add a joint", "Add joint")
	var label := LineEdit.new()
	label.placeholder_text = "Body part name"
	form.body.add_child(label)
	_finish_dialog(form.dialog, func() -> void:
		var name_value := label.text.strip_edges()
		if name_value.is_empty():
			notice("Give the new body part a name.")
			return
		var point := Vector2(flat.pieces.dimensions) * 0.5
		var current: Dictionary = flat.joint(_flat_joint)
		if not current.is_empty():
			point = (Vector2(current.point[0], current.point[1]) + Vector2(8, 5)).clamp(Vector2.ZERO, Vector2(flat.pieces.dimensions - Vector2i.ONE))
		var id := flat.add_joint(name_value, _flat_joint, point)
		if not id.is_empty():
			_flat_joint = id
			_changed()
			_rebuild()
		else:
			notice("This skeleton has reached its joint limit.")
	)


func _edit_joint() -> void:
	var current: Dictionary = flat.joint(_flat_joint)
	if current.is_empty():
		notice("Choose a joint to change.")
		return
	var form := _dialog("Edit the selected joint", "Apply changes")
	var label := LineEdit.new()
	label.text = current.label
	form.body.add_child(label)
	var ids := [""]
	var names := ["Main connection"]
	for item in flat.state.joints:
		if item.id != current.id:
			ids.append(item.id)
			names.append(item.label)
	var parent_choice := _choice(form.body, "Follows", names, ids.find(current.parent), func(_value: int) -> void: pass)
	var lower := SpinBox.new()
	var upper := SpinBox.new()
	for limit in [[lower, "Minimum turn", -180, 0, current.min], [upper, "Maximum turn", 0, 180, current.max]]:
		form.body.add_child(UI.label(limit[1], 13))
		limit[0].min_value = limit[2]
		limit[0].max_value = limit[3]
		limit[0].value = limit[4]
		form.body.add_child(limit[0])
	_finish_dialog(form.dialog, func() -> void:
		if ids[parent_choice.selected] != current.parent and not flat.edit_joint(current.id, "parent", ids[parent_choice.selected]):
			notice("A joint cannot follow one of its own connected parts.")
			return
		flat.edit_joint(current.id, "label", label.text.strip_edges().left(64) if not label.text.strip_edges().is_empty() else current.label)
		flat.edit_joint(current.id, "min", lower.value)
		flat.edit_joint(current.id, "max", upper.value)
		flat.set_pose(flat.state.pose)
		_changed()
		_rebuild()
	)


func _remove_joint() -> void:
	if flat.joint(_flat_joint).is_empty():
		return
	_confirm("Remove this joint?", "Connected body parts will follow its former parent. Undo restores the joint.", "Remove joint", func() -> void:
		flat.remove_joint(_flat_joint)
		_flat_joint = ""
		_changed()
		_rebuild()
	)


func _mirror_flat() -> void:
	var pose: Dictionary = flat.state.pose.duplicate()
	for item in flat.state.joints:
		if item.locked:
			continue
		var id: String = item.id
		var suffix := id.get_extension()
		var opposite := id.get_basename() + (".R" if suffix == "L" else ".L") if suffix in ["L", "R"] else id
		pose[id] = -float(flat.state.pose.get(opposite, 0))
	flat.set_pose(pose)
	_changed()
	_rebuild()


func _save_skeleton() -> void:
	studio._choose_file("Save skeleton template", "*.pixelskeleton ; Reusable skeleton", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		var rows: Array = flat.state.joints.duplicate(true)
		for row in rows:
			row.point = [row.point[0] / flat.pieces.dimensions.x, row.point[1] / flat.pieces.dimensions.y]
		var result := Artwork.write_local(path, JSON.stringify({"version": 1, "joints": rows}).to_utf8_buffer())
		notice("Skeleton template saved." if result == OK else "The template could not be saved. Check that the folder is writable.")
	, studio._file_stem(flat.title()) + ".pixelskeleton")


func _load_skeleton() -> void:
	studio._choose_file("Open skeleton template", "*.pixelskeleton ; Reusable skeleton", FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
		var bytes := Artwork.read_local(path, Project.MAX_FILE)
		var value: Variant = JSON.parse_string(bytes.bytes.get_string_from_utf8()) if bytes.has("bytes") else null
		if not value is Dictionary or value.get("version") != 1 or not value.get("joints") is Array:
			notice("Choose a skeleton template saved here.")
			return
		var next: Dictionary = flat.state.duplicate(true)
		next.joints = value.joints.duplicate(true)
		next.customized = true
		next.bindings.clear()
		next.pose.clear()
		for row in next.joints:
			if row is Dictionary and row.get("point") is Array and row.point.size() == 2:
				row.point = [Project.number(row.point[0], 0, 0, 1) * flat.pieces.dimensions.x, Project.number(row.point[1], 0, 0, 1) * flat.pieces.dimensions.y]
		var checked := Flat._clean(next, flat.pieces.dimensions, [])
		if checked.is_empty():
			notice("The template is damaged or contains joints that cannot be connected.")
			return
		_confirm("Apply this skeleton?", "It replaces the current joint layout and layer connections. Undo restores your previous setup.", "Apply template",
			func() -> void: flat._change(checked); _changed(); _rebuild())
	)


func _pick_nearest(point: Vector2) -> String:
	var best := 140.0
	var id := ""
	for key in canvas.joints:
		var offset: Vector2 = canvas.project(canvas.joints[key]) - point if canvas.picture else canvas.joints[key] - point
		var squared := offset.length_squared()
		if squared < best:
			best = squared
			id = key
	return id


func _pointer_down(point: Vector2, button: int) -> void:
	if _preview == "reference" and _ref_hand_marks and button == MOUSE_BUTTON_LEFT:
		var rect := canvas.area()
		if rect.has_point(point) and _ref_pick < MARK_ORDER.size():
			var location := (point - rect.position) / rect.size
			var index: int = MARK_ORDER[_ref_pick][0]
			_ref_marks[index] = [location.x, location.y, location.x - 0.5, location.y - 0.5, 0.0, 1.0]
			_next_mark()
		return
	if _preview != "character" or _busy:
		return
	_pointer = {"point": point, "button": button, "moved": false}
	if mode == 0:
		_pointer.view = project.state.view.duplicate()
		_pointer.draft = _pointer.view.duplicate()
		return
	if not flat:
		return
	if tab==1 and not _can_move():
		_pointer.clear()
		return
	var pixel := canvas.pixel(point)
	if not Rect2(Vector2.ZERO, Vector2(flat.pieces.dimensions)).has_point(pixel):
		_pointer.clear()
		return
	if tab == 0 and _flat_action == 1:
		_marks = PackedVector2Array([pixel])
		_draw_guides()
		return
	var candidate := _pick_nearest(point)
	if not candidate.is_empty():
		_flat_joint = candidate
	if tab == 1:
		_pose_before = flat.state.pose.duplicate()
	_draw_guides()


func _pointer_drag(point: Vector2, _change: Vector2) -> void:
	if _pointer.is_empty():
		return
	var delta: Vector2 = point - _pointer.point
	if delta.length_squared() < 9.0 and not _pointer.moved:
		return
	_pointer.moved = true
	if mode == 0 and model:
		var view: Dictionary = _pointer.draft
		if _pointer.button == MOUSE_BUTTON_RIGHT:
			view.shift_x = clampf(_pointer.view.shift_x - delta.x / maxf(1.0, canvas.size.x), -1, 1)
			view.shift_y = clampf(_pointer.view.shift_y + delta.y / maxf(1.0, canvas.size.y), -1, 1)
		else:
			view.angle = wrapf(_pointer.view.angle - delta.x * 0.45, -180, 180)
			view.tilt = clampf(_pointer.view.tilt + delta.y * 0.33, -55, 65)
		model._state = project.state.duplicate()
		model._state.view = view
		model.place_camera()
		_draw_guides()
	elif flat:
		var pixel := canvas.pixel(point).clamp(Vector2.ZERO, Vector2(flat.pieces.dimensions - Vector2i.ONE))
		if tab == 0 and _flat_action == 1:
			if _marks.is_empty() or _marks[-1].distance_to(pixel) >= 0.65:
				_marks.append(pixel)
				_draw_guides()
		elif tab == 0 and _flat_action == 0 and not _flat_joint.is_empty():
			_pointer.pixel = pixel
			_draw_guides()
		elif tab == 1:
			_draft_pose = flat.drag(_flat_joint, pixel, _flat_action == 4, _pose_before)
			_flat_refresh = true


func _pointer_up(point: Vector2, _button_value: int) -> void:
	if _pointer.is_empty():
		return
	var previous := _pointer
	_pointer = {}
	if mode == 0:
		if previous.moved:
			_set_character(previous.draft, "view")
		elif tab == 1:
			var id := _pick_nearest(point)
			if not id.is_empty():
				_selected = id
	elif flat:
		if previous.has("pixel"):
			flat.edit_joint(_flat_joint, "point", [previous.pixel.x, previous.pixel.y])
		if _draft_pose is Dictionary:
			flat.set_pose(_draft_pose)
		_draft_pose = null
		_changed()
	_rebuild()
	_draw_guides()


func _zoom(amount: float) -> void:
	if mode == 0 and _preview == "character":
		_set_character(float(project.state.view.zoom) * pow(1.10, amount), "zoom", "view")


func _toggle_guides(value: bool) -> void:
	_show_joints = value
	_draw_guides()


func _draw_guides() -> void:
	if not is_instance_valid(canvas):
		return
	canvas.joints.clear()
	canvas.links.clear()
	canvas.selected = ""
	canvas.marks = PackedVector2Array()
	if _preview == "character":
		if mode == 0 and tab == 1 and model and _show_joints and model.size.x > 1:
			for key in _part_options:
				if str(key).begins_with("finger") and not _selected.begins_with("finger"):
					continue
				canvas.joints[key] = model.projected_joint(key) * canvas.size / Vector2(model.size)
				var parent := model.rig.get_bone_parent(model.bone_indices[key])
				if parent >= 0:
					canvas.links[key] = model.rig.get_bone_name(parent)
			canvas.selected = _selected
		elif mode == 1 and flat and tab in [0, 1]:
			var transforms: Dictionary = flat.world(_draft_pose if _draft_pose is Dictionary else flat.state.pose)
			for item in flat.state.joints:
				var base := Vector2(item.point[0], item.point[1])
				var moved: Vector2 = transforms[item.id] * base if tab == 1 else base
				canvas.joints[item.id] = _pointer.pixel if item.id == _flat_joint and _pointer.has("pixel") else moved
				canvas.links[item.id] = item.parent
			canvas.selected = _flat_joint
			canvas.marks = _marks
	canvas.queue_redraw()


func _changed() -> void:
	studio._learning.record_action("anatomy_change")
	_movement_preview = false
	_playing = false
	_preview = "character"
	_redraw()


func _redraw() -> void:
	var current = flat if mode==1 else project
	if undo_key:
		undo_key.disabled = not current or current._undo.is_empty() or _busy
		redo_key.disabled = not current or current._redo.is_empty() or _busy
	if not is_inside_tree() or not is_visible_in_tree() or not canvas:
		return
	_title.text = project.title() if mode == 0 else (flat.title() if flat else "Make this character movable")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	canvas.reference_marks = []
	canvas.missing = null
	canvas.model = null
	if _preview == "character":
		canvas.image(null)
		if mode == 0 and DisplayServer.get_name() != "headless":
			if not model:
				model = Model.new()
				canvas.add_child(model)
			canvas.model = model
			canvas._resize_preview()
			if not model.show_character(project.state, study, false, INF, _draft_pose):
				notice("The character model could not be opened. Re-extract the studio and try again.")
			_caption.text = "Adult figure study" if study else "Live 3D view"
		elif flat and mode == 1:
			var pose: Dictionary = _draft_pose if _draft_pose is Dictionary else flat.state.pose
			_flat_drawing = flat.pieces if tab == 0 else flat.pose_image(pose)
			var picture := _flat_drawing.composite() if _flat_drawing else null
			canvas.image(picture)
			var file := flat.path.get_file() if flat.path!="" else (flat.protected_path.get_file() if flat.protected_path!="" else "Unsaved")
			_caption.text=file+" · %d × %d · " % [flat.pieces.dimensions.x,flat.pieces.dimensions.y]+flat.state.view
			_caption.tooltip_text=_caption.text
			if _show_missing and tab == 2 and picture:
				_show_clear_areas(picture)
		else:
			_caption.text = "Local artwork"
	elif _preview == "picture":
		canvas.image(_last_picture, _actual)
	elif _preview == "reference":
		canvas.image(_ref_image)
		canvas.reference_marks = _ref_marks
		_caption.text = "Reference picture · local"
	elif _preview == "original" and flat:
		canvas.image(flat.source.composite())
		_caption.text = "Original artwork"
	_draw_guides()
	_refresh_frames()


func _show_clear_areas(picture: Image) -> void:
	if picture.get_width() * picture.get_height() > 1024 * 1024:
		notice("Missing-area highlighting is available up to one million pixels. You can still compare with the original.")
		return
	var review := Body.gaps(flat.source.composite(),picture)
	var highlight := Artwork.blank(picture.get_size())
	var color := Artwork.blank(picture.get_size())
	color.fill(Color("#e99066bb"))
	highlight.blit_rect_mask(color,review.mask,Rect2i(Vector2i.ZERO,picture.get_size()),Vector2i.ZERO)
	notice("Orange marks possible gaps. Review edge movement separately in Repair missing artwork.")
	canvas.missing = ImageTexture.create_from_image(highlight)


func _back_to_character() -> void:
	_playing = false
	_movement_preview = false
	_draft_pose = null
	_preview = "character"
	_redraw()


func _compare_flat() -> void:
	if flat:
		_preview = "character" if _preview == "original" else "original"
		_redraw()


func notice(message: String) -> void:
	if _status:
		_status.text = message


func _dialog(title: String, submit: String) -> Dictionary:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.ok_button_text = submit
	dialog.dialog_hide_on_ok = false
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 390
	body.add_theme_constant_override("separation", 7)
	dialog.add_child(body)
	add_child(dialog)
	return {"dialog": dialog, "body": body}


func _finish_dialog(dialog: ConfirmationDialog, action: Callable) -> void:
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		action.call()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()


func _confirm(title: String, message: String, submit: String, action: Callable) -> void:
	var form := _dialog(title, submit)
	form.body.add_child(UI.wrapped(message))
	_finish_dialog(form.dialog, action)


func _study_offer() -> void:
	if study:
		study = false
		_changed()
		_rebuild()
		return
	var form := _dialog("Adult figure study", "Open adult study")
	_confirm_study = form.dialog
	form.body.add_child(UI.wrapped("This study shows an unclothed adult model for figure drawing. Use it only where adult anatomy is appropriate."))
	var agreement := CheckBox.new()
	agreement.text = "I am 18 or older and want to study adult anatomy"
	form.body.add_child(agreement)
	form.dialog.get_ok_button().disabled = true
	agreement.toggled.connect(func(allowed: bool) -> void: form.dialog.get_ok_button().disabled = not allowed)
	_finish_dialog(form.dialog, func() -> void:
		if agreement.button_pressed:
			study = true
			_changed()
			_rebuild()
	)


func protect(proceed: Callable) -> void:
	_protect_take(func() -> void:
		_protect_flat(func() -> void:
			_protect_model(proceed)
		)
	)


func _protect_model(proceed: Callable) -> void:
	if project.dirty():
		studio._confirm_changes(project.title(), _save_model.bind(false, proceed), proceed, true)
	else:
		proceed.call()


func _protect_flat(proceed: Callable) -> void:
	if flat and flat.dirty():
		studio._confirm_changes(flat.title(), _save_flat.bind(false, proceed), proceed, true)
	else:
		proceed.call()


func _protect_take(proceed: Callable) -> void:
	if take and take != studio._animation.view.project and take.dirty():
		studio._confirm_changes(take.name, _save_take.bind(proceed), proceed, true)
	else:
		proceed.call()


func new_work() -> void:
	if mode == 1:
		_choose_flat()
	else:
		_protect_model(func() -> void:
			project = Project.new()
			study = false
			_rebuild()
			_changed()
		)


func open_picker() -> void:
	studio._choose_file("Open a character or artwork", Project.FILTER + "\n" + Flat.FILTER + "\n" + Files.FILTER,
		FileDialog.FILE_MODE_OPEN_FILE, func(path: String):
			if Files.extension(path) == Motion.EXTENSION:
				studio._open_saved_path(path)
			else:
				open_path(path)
	)


func open_path(path: String, direction := "") -> void:
	match path.get_extension().to_lower():
		"pixelfit": studio._equipment(0, path)
		Project.EXTENSION:
			var loaded := Project.read(path, "character")
			if loaded.has("error"):
				notice(loaded.error)
				return
			_protect_model(func() -> void: install_model(loaded.project); studio._remember(path, project.title(), "3D character"))
		Project.POSE_EXTENSION:
			var loaded := PoseShelf.read(path)
			if loaded.has("error"):
				notice(loaded.error)
				return
			_stay_here()
			_preview_saved_pose(loaded, true)
		Flat.EXTENSION:
			var loaded := Flat.read(path)
			if loaded.has("error"):
				notice(loaded.error)
				return
			_protect_flat(func() -> void: install_flat(loaded.rig); studio._remember(path, flat.title(), "Movable drawing"))
		_:
			var loaded := Files.open_artwork(path)
			if loaded.has("document"):
				use_drawing(loaded.document,direction)
			elif loaded.has("image"):
				var converted := Artwork.new(loaded.image.get_size())
				converted.title = path.get_file().get_basename()
				converted.protected_path = path
				converted.layers[0] = Artwork.make_layer("Imported picture", loaded.image)
				use_drawing(converted,direction)
			elif loaded.has("collection"):
				var first := Files.image(loaded)
				if first:
					use_drawing(_picture_drawing(first, path.get_file().get_basename()))
				else:
					notice("Choose a collection that contains artwork.")
			elif loaded.has("motion"):
				var drawn := Film.editable(loaded.motion.sequence(), loaded.motion.current, loaded.motion.dimensions)
				if drawn:
					use_drawing(drawn,loaded.motion.sequence().direction)
			else:
				studio._report_problem("Could not open this artwork", "Choose an editable drawing, a supported character, a PNG or JPEG picture, or an animation.")


func _stay_here() -> void:
	if studio._workspace != WORKSPACE:
		studio._show_workspace(WORKSPACE)


func install_model(value: Project) -> void:
	project = value
	study = false
	_mode.select(0)
	_choose_mode(0)
	_stay_here()


func install_fitted(value: Flat) -> void:
	install_flat(value)
	_switch_tab(1)
	_back_to_character()


func install_flat(value: Flat) -> void:
	if is_instance_valid(guide) and value!=flat:
		guide._dismiss()
	flat = value
	_flat_joint = ""
	_flat_layer = 0
	_flat_action = 0
	_marks.clear()
	_mode.select(1)
	_choose_mode(1)
	_stay_here()


func use_drawing(source: Artwork, direction := "", guided := false) -> void:
	if not source:
		notice("Open the character artwork you want to make movable.")
		return
	var saved := Flat.new()
	if not saved.prepare(source):
		studio._report_problem("Could not keep a working copy", "This drawing needs more memory to prepare its layers. Try a smaller copy.")
		return
	var hint := Body.direction(source)
	saved.state.view = direction if direction!="" else (hint.view if hint.view!="" else "Unconfirmed")
	saved.state.view_confirmed = direction!="" or hint.origin=="Saved artwork"
	_protect_flat(func() -> void:
		install_flat(saved)
		notice("Review the view and joints in the guide, or continue manually.")
		if guided:
			open_guide()
	)


func create_ready(drawing: Artwork = null) -> void:
	var form := _dialog("Create an animation-ready character", "Start preparation")
	var fresh := CheckBox.new()
	fresh.text = "Start with an empty drawing"
	fresh.button_pressed = not drawing
	fresh.disabled = not drawing
	form.body.add_child(fresh)
	var extent := drawing.dimensions if drawing else Vector2i(256,512)
	var wide = studio._animation._number(form.body,"Width in pixels for a new drawing",1,4096,extent.x)
	var tall = studio._animation._number(form.body,"Height in pixels for a new drawing",1,4096,extent.y)
	form.body.add_child(UI.wrapped("Build independent parts or start with a working copy. Existing artwork keeps its size. Guided pixel tools support up to 1,048,576 pixels.",13))
	_finish_dialog(form.dialog,func():
		var source := Artwork.new(Vector2i(int(wide.value),int(tall.value))) if fresh.button_pressed else drawing
		use_drawing(source,"",true)
	)


func open_guide(step := 0) -> void:
	if not flat or _busy:
		return
	if flat.pieces.dimensions.x * flat.pieces.dimensions.y > Body.LIMIT:
		notice("For guided work use a copy up to 1,048,576 pixels. Manual controls remain available here.")
		return
	if is_instance_valid(guide):
		guide.reopen()
		return
	_playing=false
	guide = Guide.new()
	guide.present(self,step)


func _choose_flat() -> void:
	studio._choose_file("Choose artwork to make movable", Files.FILTER, FileDialog.FILE_MODE_OPEN_FILE, open_path)


func _practice_flat() -> void:
	use_drawing(preload("res://src/anatomy_practice.gd").courier(),"Front")


func _add_piece_picker() -> void:
	studio._choose_file("Choose a reusable piece or drawing", "*.pixelstudio,*.pixelpiece,*.pixelassembly,*.pixelcharacter,*.pixelbuild,*.png,*.jpg,*.jpeg,*.webp ; Artwork", FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
		var opened := Files.open_artwork(path)
		var image := Files.image(opened)
		if not image:
			notice("Choose a piece or drawing that contains visible artwork.")
			return
		var work: Artwork = flat.pieces.copy_for_variation(true)
		if not work:
			notice("This drawing needs more memory for another layer.")
			return
		var item: Dictionary = flat.joint(_flat_joint)
		var at := work.dimensions / 2
		if not item.is_empty():
			at = Vector2i(item.point[0], item.point[1])
		var error := work.add_piece(image, at - image.get_size() / 2, path.get_file().get_basename(), 1.0, true)
		if not error.is_empty():
			notice(error)
			return
		var key := Catalog.new_id()
		work.layers[work.selected].prep_id = key
		var next: Dictionary = flat.state.duplicate(true)
		next.bindings[key] = {"joint": _flat_joint, "order": 0, "visible": true}
		flat._change(next, work)
		_flat_layer = work.selected
		_changed()
		_rebuild()
		notice("A separate copy of the artwork was attached. Its original file is preserved.")
	)


func save(force_picker := false) -> void:
	if mode == 0:
		_save_model(force_picker)
	elif flat:
		_save_flat(force_picker)
	else:
		notice("Open or prepare a movable drawing before saving.")


func _save_model(force_picker := false, proceed := Callable()) -> void:
	if not force_picker and not project.path.is_empty():
		_save_model_to(project.path, proceed)
	else:
		studio._choose_file("Save editable 3D character", "*.pixelanatomy ; Editable 3D character", FileDialog.FILE_MODE_SAVE_FILE,
			_save_model_to.bind(proceed), studio._file_stem(project.title()) + "." + Project.EXTENSION, null, {"current": project.path, "protected": [project.protected_path]})


func _save_model_to(path: String, proceed: Callable) -> void:
	if not project.protected_path.is_empty() and studio._same_path(path, project.protected_path):
		notice("Choose a new name so the earlier character stays available.")
		return
	if project.save(path) != OK:
		notice("The character could not be saved. Check that the folder is writable.")
		return
	studio._remember(path, project.title(), "3D character")
	notice("Saved 3D character in " + path)
	if proceed.is_valid():
		proceed.call()


func _save_flat(force_picker := false, proceed := Callable(), confirmed := false) -> void:
	if not confirmed and not flat.state.joints.is_empty() and flat.connected_count()==0:
		_confirm("Save an unfinished drawing?",Body.NO_ART+" Save a separate draft to finish later?", "Save draft",_save_flat.bind(true,proceed,true))
		return
	if not force_picker and not flat.path.is_empty():
		_save_flat_to(flat.path, proceed)
	else:
		studio._choose_file("Save movable drawing", Flat.FILTER, FileDialog.FILE_MODE_SAVE_FILE, _save_flat_to.bind(proceed),
			studio._file_stem(flat.title()) + "." + Flat.EXTENSION, null, {"current": flat.path, "protected": [flat.protected_path]})


func _save_flat_to(path: String, proceed: Callable) -> void:
	if path.get_extension().to_lower() != Flat.EXTENSION or (not flat.protected_path.is_empty() and studio._same_path(path, flat.protected_path)):
		notice("Choose a new name so the source artwork stays available.")
		return
	if flat.save(path) != OK:
		notice("The movable drawing could not be saved. Check the folder, available space, and the number of drawing layers.")
		return
	studio._remember(path, flat.title(), "Movable drawing")
	_redraw()
	notice("Saved %d connected layers in " % flat.connected_count()+path)
	if proceed.is_valid():
		proceed.call()


func _save_appearance() -> void:
	studio._choose_file("Save appearance preset", "*.pixelappearance ; Character appearance", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		var value := project.state.duplicate(true)
		for key in ["pose", "view", "movement", "render"]:
			value.erase(key)
		notice("Appearance preset saved." if Artwork.write_local(path, JSON.stringify(value).to_utf8_buffer()) == OK else "The preset could not be saved.")
	, studio._file_stem(project.title()) + ".pixelappearance")


func _open_appearance() -> void:
	studio._choose_file("Apply an appearance preset", "*.pixelappearance ; Character appearance", FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
		var opened := Project.read(path, "character")
		if opened.has("error"):
			notice(opened.error)
			return
		var next: Dictionary = opened.project.state
		for key in ["name", "pose", "view", "movement", "render"]:
			next[key] = project.state[key]
		project.change(next)
		_changed()
		_rebuild()
	)


func _duplicate() -> void:
	_save_model(false, func() -> void:
		var result := project.copy() as Project
		result.protected_path = project.path
		result.change(result.state.merged({"name": project.title() + " copy"}, true))
		install_model(result)
		notice("A separate character is open. Give it a new filename when you save.")
	)


func _reset_character() -> void:
	_confirm("Reset this character?", "Reset returns to the starting character and pose. Undo restores your previous choices.", "Reset character", func() -> void:
		project.change(Project.defaults())
		study = false
		_changed()
		_rebuild()
	)


func _history(forward: bool) -> void:
	if _busy:
		return
	var updated := flat.history(forward) if mode == 1 and flat else (project.redo() if forward else project.undo()) if mode == 0 else false
	if updated:
		_changed()
		_rebuild()


func _reference_picker() -> void:
	studio._choose_file("Choose an appropriate reference picture", "*.png, *.jpg, *.jpeg ; PNG or JPEG picture",
		FileDialog.FILE_MODE_OPEN_FILE, load_reference)


func load_reference(path: String) -> void:
	var loaded := PictureFiles.open_picture(path)
	if loaded.has("error"):
		notice(loaded.error)
		return
	_ref_image = loaded.image
	_ref_marks = []
	_ref_hand_marks = false
	_preview = "reference"
	_redraw()
	_reference_review()


func _reference_review() -> void:
	var form := _dialog("Match the posture in a picture", "Find joint positions")
	form.body.add_child(UI.wrapped("Use a picture you have permission to use. Choose a single visible person. The picture stays on this computer."))
	var row := UI.row(form.body, 6)
	row.add_child(UI.button("Mark by hand", "Use the picture as a guide while you adjust the joints.", func() -> void:
		form.dialog.hide()
		form.dialog.queue_free()
		_begin_marks()
	))
	_finish_dialog(form.dialog, estimate_reference)


func _begin_marks() -> void:
	_ref_marks.clear()
	for _index in 33:
		_ref_marks.append([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	_ref_pick = 0
	_ref_hand_marks = true
	_preview = "reference"
	_switch_tab(1)
	_button("Skip this joint", _next_mark)
	_button("Try the marked pose", _use_marks, "primary")
	_button("Keep picture beside the controls", _manual_reference)
	_redraw()
	notice("Click the person's " + MARK_ORDER[0][1] + ". Skip any joint that is hidden.")


func _next_mark() -> void:
	_ref_pick = mini(_ref_pick + 1, MARK_ORDER.size())
	canvas.reference_marks = _ref_marks
	canvas.queue_redraw()
	if _ref_pick < MARK_ORDER.size():
		notice("Click the person's " + MARK_ORDER[_ref_pick][1] + ", or skip it if hidden.")
	else:
		notice("Try the marked pose. The marks describe positions in the picture; adjust depth by hand.")


func _use_marks() -> void:
	var result := _reference_target()
	if result.has("error"):
		notice(result.error)
		return
	_ref_hand_marks = false
	_draft_pose = result.pose
	_preview = "character"
	_redraw()
	_button("Apply marked pose", apply_estimate, "primary")
	notice("This preview uses the marks in the picture plane. Review the pose and adjust depth by hand.")


func estimate_reference() -> void:
	if _busy or not _ref_image:
		return
	_busy = true
	notice("Looking for visible joints on this computer…")
	var result := await reference.estimate(_ref_image)
	_busy = false
	if result.has("error"):
		notice(result.error)
		if visible:
			_tools.add_child(UI.button("Mark visible joints by hand", "Keep the reference and mark the visible joints yourself.", _begin_marks, "primary"))
		return
	if result.has("cancelled"):
		notice("Reference check stopped.")
		return
	_ref_marks = result.marks
	_preview = "reference"
	_redraw()
	var target := _reference_target()
	if target.has("error"):
		notice(target.error)
		return
	var form := _dialog("Review the estimated posture", "Try estimated pose")
	form.body.add_child(UI.wrapped("Green marks show clearer joints. Orange marks show joints the studio is less certain about."))
	if not target.skipped.is_empty():
		form.body.add_child(UI.wrapped("Keep or adjust these by hand: " + ", ".join(target.skipped)))
	_finish_dialog(form.dialog, func() -> void:
		_draft_pose = target.pose
		_preview = "character"
		_switch_tab(1)
		_redraw()
		_tools.add_child(UI.button("Apply estimated pose", "Keep the estimate and continue correcting the pose.", apply_estimate, "primary"))
		_tools.add_child(UI.button("Go back to the reference", "Review the reference marks again.", func() -> void: _preview = "reference"; _redraw()))
		notice("Compare the estimate with the picture. Apply it when you are ready to adjust individual parts.")
	)


func _reference_target() -> Dictionary:
	if mode == 0 and model:
		return Reference.retarget(_ref_marks, model, project.state.pose)
	if flat and not _can_move():
		return {"error":Body.NO_ART}
	if flat and not flat.state.joints.is_empty():
		return Reference.flat_angles(_ref_marks, flat, float(_ref_image.get_width()) / maxf(1.0, _ref_image.get_height()))
	return {"error": "Set up a character and its joints before applying a reference pose."}


func apply_estimate() -> void:
	if mode==1 and not _can_move():
		return
	if not _draft_pose is Dictionary:
		return
	if mode == 0:
		_set_character(_draft_pose, "pose")
	elif flat:
		flat.set_pose(_draft_pose)
	_draft_pose = null
	_changed()
	_rebuild()
	studio._learning.record_action("anatomy_reference")
	notice("Pose applied. Correct any body part with the manual controls.")


func _manual_reference() -> void:
	_ref_hand_marks = false
	_switch_tab(1)
	_preview = "character"
	_redraw()
	var window := AcceptDialog.new()
	window.title = "Reference for manual posing"
	var preview := UI.art_preview(_ref_image, Vector2(420, 440))
	window.add_child(preview)
	window.confirmed.connect(window.queue_free)
	window.close_requested.connect(window.queue_free)
	window.exclusive = false
	add_child(window)
	window.popup_centered()


func _copy_pose() -> void:
	_pose_clipboard = _pose_record("Copied pose", "", "")
	notice("Pose copied. Open a compatible character and choose Paste pose.")


func _paste_pose() -> void:
	if _pose_clipboard.is_empty():
		notice("Copy a pose first.")
	else:
		_preview_saved_pose(_pose_clipboard, true)


func _pose_record(label: String, category: String, collection: String) -> Dictionary:
	return {"name": label, "category": category, "collection": collection, "mode": mode,
		"pose": (flat.state.pose if mode == 1 and flat else project.state.pose).duplicate(true),
		"view": flat.state.view if mode == 1 and flat else "Front",
		"rig_signature": _rig_signature() if mode == 1 and flat else ""}


func _rig_signature() -> String:
	var structure: Array = flat.state.joints.map(func(row: Dictionary) -> Array: return [row.id, row.parent, row.link])
	return JSON.stringify(structure).sha256_text()


func _pose_library() -> void:
	var form := _dialog("Pose library", "Preview selected pose")
	var search := LineEdit.new()
	search.placeholder_text = "Search pose, category, or collection"
	form.body.add_child(search)
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(415, 245)
	form.body.add_child(list)
	var rows: Array[Dictionary] = shelf.entries()
	var filtered: Array[Dictionary] = []
	var fill := func(query: String) -> void:
		list.clear()
		filtered.clear()
		var term := query.to_lower()
		for row in rows:
			if not term.is_empty() and not ("%s %s %s" % [row.name, row.category, row.collection]).to_lower().contains(term):
				continue
			filtered.append(row)
			list.add_item(("★ " if row.favorite else "") + row.name + "  ·  " + row.category)
		if not filtered.is_empty():
			list.select(0)
	search.text_changed.connect(fill)
	fill.call("")
	var controls := HFlowContainer.new()
	form.body.add_child(controls)
	for action in ["Save current pose", "Rename or categorize", "Favorite", "Duplicate", "Delete", "Save portable copy"]:
		controls.add_child(UI.button(action, action, func() -> void:
			var picked := list.get_selected_items()
			var selected: Dictionary = filtered[picked[0]] if not picked.is_empty() else {}
			form.dialog.hide()
			form.dialog.queue_free()
			_shelf_action(action, selected)
		))
	_finish_dialog(form.dialog, func() -> void:
		var picked := list.get_selected_items()
		if not picked.is_empty():
			_preview_saved_pose(filtered[picked[0]], false)
	)


func _shelf_action(action: String, row: Dictionary) -> void:
	match action:
		"Save current pose":
			_pose_name(_pose_record("", "Custom", ""), false)
		"Duplicate":
			if not row.is_empty():
				var copied := row.duplicate(true)
				copied.name = row.name + " copy"
				copied.path = ""
				copied.favorite = false
				_pose_name(copied, false)
		"Rename or categorize":
			if not row.get("path", "").is_empty():
				_pose_name(row, true)
			else:
				notice("Duplicate a starter pose to edit its name or category.")
		"Favorite":
			if not row.is_empty():
				row.favorite = not row.favorite
				var problem := shelf.write(row, row.path)
				notice("Pose library updated." if problem.is_empty() else problem)
		"Delete":
			if not row.get("path", "").is_empty():
				_confirm("Delete this saved pose?", "Existing characters keep their current posture.", "Delete pose", func() -> void:
					notice("Saved pose removed." if DirAccess.remove_absolute(row.path) == OK else "The saved pose could not be removed.")
				)
		"Save portable copy":
			if not row.is_empty():
				studio._choose_file("Save reusable pose", "*.pixelpose ; Reusable pose", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
					var problem := shelf.write(row, path)
					if problem.is_empty():
						studio._remember(path, row.name, "Body pose")
					notice("Reusable pose saved." if problem.is_empty() else problem)
				, studio._file_stem(row.name) + ".pixelpose")


func _pose_name(row: Dictionary, editing: bool) -> void:
	var form := _dialog("Name and organize this pose", "Save pose")
	var fields := {}
	for spec in [["Pose name", "name"], ["Category", "category"], ["Collection", "collection"]]:
		var line := LineEdit.new()
		line.max_length = 100
		line.placeholder_text = spec[0]
		line.text = row.get(spec[1], "")
		form.body.add_child(line)
		fields[spec[1]] = line
	_finish_dialog(form.dialog, func() -> void:
		for key in fields:
			row[key] = fields[key].text.strip_edges()
		if row.name.is_empty():
			notice("Give the pose a name before saving it.")
			return
		var problem := shelf.write(row, row.path if editing else "")
		notice("Pose saved in the shared library." if problem.is_empty() else problem)
	)


func _preview_saved_pose(row: Dictionary, immediate: bool) -> void:
	if mode==1 and not _can_move():
		return
	if row.mode == 1 and (mode != 1 or not flat or row.get("rig_signature", "") != _rig_signature() or row.get("view", "") != flat.state.view):
		notice("This pose needs the same joint layout and drawing view. Open a compatible movable drawing.")
		return
	var candidate: Dictionary = row.pose.duplicate(true)
	if mode == 1 and row.mode == 0 and flat:
		candidate = flat.state.pose.duplicate(true)
		var found := false
		for item in flat.state.joints:
			if not item.link.is_empty() and not item.locked:
				var angles: Array = row.pose.get(item.link, [0, 0, 0])
				candidate[item.id] = angles[0] if flat.state.view == "Side" else -float(angles[2])
				found = true
		if not found:
			notice("This drawing does not have compatible body joints for that pose.")
			return
		notice("Only turns visible in this drawing view can transfer. Check each joint.")
	_draft_pose = candidate
	if immediate:
		apply_estimate()
		return
	_switch_tab(1)
	_preview = "character"
	_redraw()
	_tools.add_child(UI.button("Apply previewed pose", "Keep this pose on your character.", apply_estimate, "primary"))
	_tools.add_child(UI.button("Cancel pose preview", "Return to the earlier pose.", func() -> void: _back_to_character(); _rebuild()))


func preview_render() -> void:
	if mode != 0 or _busy:
		return
	_busy = true
	_playing = false
	var snapshot := project.state.duplicate(true)
	var figure_study := study
	notice("Rendering the character, then finishing the pixels…")
	var result := await render.picture(snapshot, figure_study)
	_busy = false
	if not result.has("picture"):
		notice(result.get("error", "Rendering stopped."))
		return
	if snapshot != project.state or figure_study != study or mode != 0:
		notice("The character or view changed while rendering. Render the updated picture to use it.")
		return
	_last_picture = result.picture
	studio._learning.record_action("anatomy_render")
	_last_token = {"state": snapshot, "study": study}
	_show_picture()
	notice("Picture ready. View the actual pixels or open it for editing.")


func _show_picture() -> void:
	if not _last_picture:
		return
	_playing = false
	_preview = "picture"
	_caption.text = "%d × %d pixels" % [_last_picture.get_width(), _last_picture.get_height()]
	_redraw()


func accept_picture(destination: String) -> void:
	if not _last_picture or _last_token.get("state") != project.state or _last_token.get("study") != study:
		notice("Render a fresh preview before keeping the picture.")
		return
	var editable := _picture_drawing(_last_picture, project.title())
	match destination:
		"draw":
			_open_drawing(editable)
		"layer":
			if not studio.document:
				notice("Open a drawing first, or choose Open as new drawing.")
				return
			var current: Artwork = studio.document
			if current.dimensions != _last_picture.get_size():
				notice("The picture needs the same size as the open drawing. Change Finished size or open a separate drawing.")
				return
			var error := current.add_picture_layer(_last_picture, project.title())
			if not error.is_empty():
				notice(error)
				return
			studio._show_workspace("Draw Artwork")
			studio._editor.show_document(current)
			studio._editor.set_notice("The character was added to a new editable layer.")
		"library":
			_save_drawing(editable)


static func _picture_drawing(image: Image, label: String) -> Artwork:
	var drawing := Artwork.new(image.get_size())
	drawing.title = label
	drawing.layers[0] = Artwork.make_layer("Rendered character", image)
	return drawing


func _open_drawing(drawing: Artwork, workspace := "Draw Artwork") -> void:
	studio._protect_changes(func() -> void: studio._install_document(drawing, workspace))


func _save_drawing(drawing: Artwork) -> void:
	studio._choose_file("Save editable artwork in the library", "*.pixelstudio ; Editable artwork", FileDialog.FILE_MODE_SAVE_FILE,
		func(path: String) -> void:
			var error := drawing.save_project(path)
			if error == OK:
				studio._remember(path, drawing.title, "Drawing")
			notice("Editable drawing saved in Artwork Library." if error == OK else "The drawing could not be saved. Check that the folder is writable.")
	, studio._file_stem(drawing.title) + ".pixelstudio", null, {"preview": studio.Browser.drawing_preview(drawing)})


func _fashion_copy() -> void:
	if not _last_picture or _last_token.get("state") != project.state or _last_token.get("study") != study or study:
		notice("Render a clothed picture first. Fashion Studio can dress a separate editable drawing.")
		return
	var drawing := _picture_drawing(_last_picture, project.title() + " · Fashion")
	var draft := func() -> void:
		studio._install_document(drawing, "Draw Artwork")
		studio._components.action("save_piece")
		notice("Save the rendered body as reusable artwork, then open Dress my own character in Fashion Studio.")
	studio._protect_changes(draft)


func _open_flat_copy(assisted: bool) -> void:
	var drawing := flat.pose_image(flat.state.pose)
	if not drawing:
		notice("The posed drawing needs more memory. Try fewer layers or a smaller drawing.")
		return
	drawing.protected_path = flat.protected_path
	if not assisted:
		_open_drawing(drawing)
	else:
		studio._protect_changes(func() -> void:
			studio._install_document(drawing)
			studio._request("assist")
			studio._share_current_drawing()
		)


func _save_flat_copy() -> void:
	var drawing := flat.pose_image(flat.state.pose)
	if drawing:
		_save_drawing(drawing)
	else:
		notice("The posed drawing needs more memory.")


func _current_pose() -> Dictionary:
	if _draft_pose is Dictionary and not _movement_preview:
		return _draft_pose.duplicate(true)
	if mode == 1 and flat:
		return flat.state.pose.duplicate(true)
	return project.state.pose.duplicate(true)


func _capture_setup() -> Dictionary:
	if mode == 1 and flat:
		return {"owner": flat.get_instance_id(), "mode": 1, "direction": flat.state.view, "dimensions": flat.pieces.dimensions}
	var snapshot := project.state.duplicate(true)
	snapshot.render.transparent = true
	snapshot.view.guides = false
	var direction := "Custom view"
	for name in DIRECTIONS:
		if absf(angle_difference(deg_to_rad(snapshot.view.angle), deg_to_rad(DIRECTIONS[name]))) < 0.05:
			direction = name
			break
	return {"owner": project.get_instance_id(), "mode": 0, "direction": direction, "dimensions": Vector2i(snapshot.render.width, snapshot.render.height),
		"state": snapshot}


func resume_rig(project_copy: Motion) -> void:
	var loaded := Moves.resume(project_copy)
	if not loaded.has("rig"):
		notice(loaded.error)
		studio._report_problem("Could not reopen the skeleton", loaded.error)
		return
	var next: Flat = loaded.rig
	var install := func():
		install_flat(next)
		take = project_copy
		take_mode = 1
		take_setup = _capture_setup()
		take_setup.signature = Flat.Fit.signature(flat)
		take_setup.sequence = take.sequence().id
		_poses.clear()
		for frame in take.sequence().frames:
			if frame.has("rig_pose"):
				_poses[frame.id] = frame.rig_pose
		flat.set_pose(take.frame().get("rig_pose", {}))
		_switch_tab(1)
		_back_to_character()
		_notify_take()
		notice("Skeleton restored. Repose and capture another frame, or preview an outfit change.")
	_protect_take(_protect_flat.bind(install))


func capture() -> void:
	await _capture_at("append")


func _capture_at(operation: String) -> void:
	if _busy or (mode == 1 and not flat):
		notice("Open a movable drawing or wait for the current work to finish.")
		return
	if mode==1 and not flat.state.get("view_confirmed",true):
		notice("Confirm the drawn view in Set up drawing before capturing this direction.")
		return
	if mode==1 and not _can_move():
		return
	if take and take == studio._animation.view.project and studio._animation.draft:
		notice("Finish the open frame edit before capturing more poses in this movement.")
		return
	if study:
		notice("Return to clothing before capturing a movement.")
		return
	var current := _capture_setup()
	var earlier_take := take
	var new_take := not take
	if not new_take and (take_mode != mode or current.owner != take_setup.owner or take.dimensions != current.dimensions):
		notice("These frames belong to another character or canvas. Save the movement and start a new capture.")
		return
	if take and take.sequence().frames.size() >= Motion.MAX_FRAMES and operation != "replace":
		notice("This movement already has 120 pictures. Save it and start a new movement.")
		return
	if not new_take and mode == 1 and not _same_take():
		notice("This fit changed. Refit a movement copy or start a new capture.")
		return
	if not new_take and mode == 1 and current.direction != take_setup.direction:
		notice("This view needs a separate movement. Start a new capture.")
		return
	var setup: Dictionary = current if new_take else take_setup
	var source_pose := _current_pose()
	_playing = false
	_movement_preview = false
	_busy = true
	notice("Capturing the pose as independent pixels…")
	var result := await _frame_art(setup, source_pose)
	_busy = false
	if mode != setup.mode or _capture_setup().owner != setup.owner or take != earlier_take:
		notice("The capture destination changed. Take another frame when it is ready.")
		return
	if not result.has("art"):
		notice(result.get("error", "Capture stopped."))
		return
	var time_value := int(project.state.movement.ms) if mode == 0 else 110
	if new_take:
		take = Motion.new(setup.dimensions, result.art)
		take.name = (_title.text + " movement").left(100)
		take.set_directions([setup.direction])
		take.describe_sequence("Captured poses", setup.direction, "Captured from Anatomy & Pose Studio")
		take.set_guides(false, result.origin.y, result.origin, "")
		if mode == 1 and flat.state.has("profile"):
			var profile := Flat.Fit.profile(flat)
			take.set_guides(true, profile.ground, Catalog.pair(profile.origin), "")
		if mode == 1:
			var saved := flat.packed_copy()
			if not saved.is_empty() and saved.size() + take.resident_bytes() <= Motion.MAX_MEMORY:
				take.sequence().rig = saved
			else:
				notice("The drawing is too large to keep its skeleton in this movement. Save the movable drawing separately.")
				if flat.state.has("equipment"):
					take = null
					return
		take_mode = mode
		take_setup = setup
		if mode == 1:
			take_setup.signature = Flat.Fit.signature(flat)
			take_setup.sequence = take.sequence().id
		var first: Array[int] = [0]
		take.set_duration(first, time_value)
	elif operation == "replace":
		if not take.update_art({take.current: result.art}, true):
			notice(take.edit_problem)
			return
	else:
		var insertion: int = take.current + 1 if operation == "insert" else take.sequence().frames.size()
		var frame_batch: Array[Dictionary] = [{"art": result.art, "ms": time_value}]
		if not take.insert_frames(frame_batch, insertion):
			notice(take.edit_problem)
			return
	_poses[take.frame().id] = source_pose
	if mode == 1 and take.sequence().has("rig"):
		take.frame().rig_pose = source_pose
	studio._learning.record_action("anatomy_capture")
	_notify_take()
	notice("Frame %d captured · %s · %d × %d. Repose the character to capture again." %
		[take.current + 1, take.sequence().direction, take.dimensions.x, take.dimensions.y])


func _frame_art(setup: Dictionary, pose: Dictionary, angle := INF, lift := 0.0) -> Dictionary:
	var drawing: Artwork
	var origin := Vector2i(setup.dimensions.x / 2, setup.dimensions.y - 1)
	if setup.mode == 0:
		var result := await render.picture(setup.state, false, angle, pose, lift)
		if not result.has("picture"):
			return result
		origin = result.origin
		drawing = _picture_drawing(result.picture, setup.state.name)
	else:
		drawing = flat.pose_image(pose)
		if drawing and flat.state.has("equipment") and not Flat.Fit.ready(flat):
			return {"error": "Check the missing views or attachments in Fit to character before capturing."}
	if not drawing:
		return {"error": "The current pose needs more memory. Try fewer layers or a smaller drawing."}
	var captured := Art.capture(drawing)
	captured.origin = origin
	return captured


func _refresh_frames() -> void:
	if not is_instance_valid(_frames):
		return
	var count: int = take.sequence().frames.size() if take else 0
	if _frames.item_count != count or (count == 0 and _frames.item_count == 0):
		_frames.clear()
		if count == 0:
			_frames.add_item("No frames yet")
		else:
			for i in count:
				_frames.add_item("Frame %d of %d" % [i + 1, count])
	_frames.disabled = count == 0
	_duration.editable = count > 0
	_play_button.disabled = count < 2
	_play_button.text = "Pause" if _playing else "Play"
	if take:
		_frames.select(take.current)
		_duration.set_value_no_signal(take.frame().ms)
	else:
		_duration.set_value_no_signal(110)


func _time_selected(value: float) -> void:
	if take:
		var indices: Array[int] = [take.current]
		if take.set_duration(indices, roundi(value)):
			_notify_take()


func _notify_take() -> void:
	_refresh_frames()
	if take and take == studio._animation.view.project:
		studio._animation.view.install(take)


func show_frame(index: int) -> void:
	if not take:
		return
	_movement_preview = false
	take.select_frame(index)
	_preview = "frame"
	canvas.model = null
	canvas.missing = null
	canvas.reference_marks = []
	canvas.image(Film.picture(take.sequence(), take.current, take.dimensions, 920))
	_caption.text = "%s · frame %d · %d ms" % [take.sequence().direction, take.current + 1, take.frame().ms]
	if mode==1 and flat and flat.path!="":
		_caption.text=flat.path.get_file()+" · "+_caption.text
	_caption.tooltip_text=_caption.text
	_draw_guides()
	_refresh_frames()


func play() -> void:
	if not take or take.sequence().frames.size() < 2:
		return
	_playing = not _playing
	_elapsed = 0
	if _playing:
		show_frame(take.current)
	_refresh_frames()


func _process(delta: float) -> void:
	if not visible:
		return
	if _flat_refresh:
		_flat_refresh = false
		_redraw()
	if _playing and take:
		_elapsed += delta * 1000.0
		if _elapsed >= float(take.frame().ms):
			var result := Motion.playback(take.sequence().frames, take.current, _elapsed, 1, take.sequence().loop)
			_playing = bool(result.playing) if result.has("playing") else not result.get("ended", false)
			_elapsed = result.get("elapsed", 0.0)
			show_frame(result.index)
	if _movement_preview and mode == 0 and model:
		var data: Dictionary = project.state.movement
		_clock += delta / (float(data.frames * data.ms) * 0.001)
		if _clock >= 1.0 and not data.loop:
			_clock = 1.0
			_movement_preview = false
		_draft_pose = Project.pose_at(_movement_keys(), fposmod(_clock, 1.0) if data.loop else _clock, data.loop)
		model.apply_pose(_draft_pose, _lift(data.name, _clock))
		_draw_guides()
	if _busy and render.busy() and not render.status().is_empty():
		notice(render.status())


func _frame_actions() -> void:
	var form := _dialog("Captured frames", "Close")
	form.body.add_child(UI.wrapped("Each capture keeps its own pixels. Actions apply to the selected frame."))
	for option in ["Insert current pose after selection", "Replace selected frame…", "Duplicate selected frame", "Move frame earlier",
			"Move frame later", "Delete selected frame…", "Add in-between frames", "Undo frame change", "Redo frame change", "Start a new capture"]:
		form.body.add_child(UI.button(option, option, func() -> void:
			form.dialog.hide()
			form.dialog.queue_free()
			_frame_action(option)
		))
	_finish_dialog(form.dialog, func() -> void: pass)


func _frame_action(action: String) -> void:
	if _busy:
		notice("Finish or cancel the current work before changing captured frames.")
		return
	if action == "Start a new capture":
		_protect_take(func() -> void:
			take = null
			take_setup.clear()
			_poses.clear()
			_playing = false
			_back_to_character()
			notice("Ready for the first frame of a new movement.")
		)
		return
	if not take:
		notice("Capture a pose first.")
		return
	var current: Array[int] = [take.current]
	match action:
		"Insert current pose after selection":
			await _capture_at("insert")
		"Replace selected frame…":
			_confirm("Replace this captured frame?", "This replaces the selected pixels, including any manual edits. Undo restores the earlier picture.", "Replace frame", _capture_at.bind("replace"))
		"Duplicate selected frame":
			var pose: Dictionary = _poses.get(take.frame().id, {})
			if take.insert_frames(take.copy_frames(current), take.current + 1):
				_poses[take.frame().id] = pose
		"Move frame earlier":
			take.move_frame(-1)
		"Move frame later":
			take.move_frame(1)
		"Delete selected frame…":
			_confirm("Delete this frame?", "Undo restores the removed picture.", "Delete frame", func() -> void:
				if take and take.delete_frames(current):
					_notify_take()
					show_frame(take.current)
				else:
					notice("Keep at least one frame, or start a new capture.")
			)
		"Add in-between frames":
			_between_dialog()
		"Undo frame change":
			take.undo()
		"Redo frame change":
			take.redo()
	_notify_take()


func _between_dialog() -> void:
	if not take or take.current + 1 >= take.sequence().frames.size():
		notice("Select a captured frame with another frame after it.")
		return
	var current := take.current
	var first: String = take.sequence().frames[current].id
	var second: String = take.sequence().frames[current + 1].id
	if not _poses.has(first) or not _poses.has(second):
		notice("These two frames need stored poses from the current capture session.")
		return
	var form := _dialog("Add pictures between captured poses", "Create in-betweens")
	var count := SpinBox.new()
	count.min_value = 1
	count.max_value = 12
	count.value = 3
	form.body.add_child(count)
	var ease := _choice(form.body, "How the parts move", Motion.EASING.slice(0, 4), 3, func(_value: int) -> void: pass)
	_finish_dialog(form.dialog, func() -> void: _between(current, int(count.value), ease.selected))


func _same_take() -> bool:
	return flat and take and take_setup.get("owner") == flat.get_instance_id() and take_setup.get("sequence") == take.sequence().id and take_setup.get("signature") == Flat.Fit.signature(flat)


func _between(index: int, count: int, easing: int) -> void:
	if mode==1 and not _can_move():
		return
	if take_mode == 1 and not _same_take():
		notice("Reopen the matching movement with Continue posing before adding frames.")
		return
	if _busy or not take or take.sequence().frames.size() + count > Motion.MAX_FRAMES:
		notice("This movement has room for fewer frames. Choose a smaller count.")
		return
	var first: String = take.sequence().frames[index].id
	var last: String = take.sequence().frames[index + 1].id
	if take_mode == 1 and take.sequence().has("rig"):
		for i in [index, index + 1]:
			var frame: Dictionary = take.sequence().frames[i]
			if not frame.has("rig_pose"):
				notice("A picture has separate edits. Choose two captured poses with stored joints.")
				return
			_poses[frame.id] = frame.rig_pose
	if not _poses.has(first) or not _poses.has(last):
		return
	_busy = true
	_cancelled = false
	var items: Array[Dictionary] = []
	var poses: Array[Dictionary] = []
	for i in count:
		var time := float(i + 1) / float(count + 1)
		match easing:
			1: time *= time
			2: time = 1.0 - (1.0 - time) * (1.0 - time)
			3: time = smoothstep(0.0, 1.0, time)
		var pose := _blend_capture(_poses[first], _poses[last], time)
		notice("Creating in-between picture %d of %d…" % [i + 1, count])
		var art := await _frame_art(take_setup, pose)
		if not art.has("art") or _cancelled:
			_busy = false
			notice(art.get("error", "Stopped. Existing frames are unchanged."))
			return
		poses.append(pose)
		items.append({"art": art.art, "ms": take.sequence().frames[index].ms})
	_busy = false
	if take.insert_frames(items, index + 1):
		for i in count:
			_poses[take.sequence().frames[index + 1 + i].id] = poses[i]
			if take_mode == 1 and take.sequence().has("rig"):
				take.sequence().frames[index + 1 + i].rig_pose = poses[i]
		_notify_take()
		notice("Added %d in-between frames." % count)
	else:
		notice(take.edit_problem)


func _blend_capture(first: Dictionary, last: Dictionary, time: float) -> Dictionary:
	if take_mode == 0:
		return Project.pose_at([[0.0, first], [1.0, last]], time, false)
	var result := {}
	var all := first.duplicate()
	all.merge(last)
	for key in all:
		result[key] = lerpf(first.get(key, 0), last.get(key, 0), time)
	return result


func _save_take(proceed: Callable, force_picker := false) -> void:
	if not take:
		return
	var current := take
	var save_action := func(path: String) -> void:
		if studio._same_path(path, current.protected_path):
			notice("Choose a different name to keep the original movement.")
			return
		if current.save(path) == OK:
			studio._remember(path, current.name, "Animation")
			notice("Saved movement in " + path)
			if proceed.is_valid():
				proceed.call()
		else:
			notice("The movement could not be saved. Check that the folder has space and is writable.")
	if force_picker or current.path.is_empty():
		studio._choose_file("Save captured movement", "*.pixelmotion ; Editable animation", FileDialog.FILE_MODE_SAVE_FILE,
			save_action, studio._file_stem(current.name) + ".pixelmotion", null, {"current": current.path, "preview": studio.Browser.motion_preview(current), "protected": [current.protected_path]})
	else:
		save_action.call(current.path)


func open_take(action: String) -> void:
	if not take:
		notice("Capture a pose first.")
		return
	if studio._animation.draft:
		notice("Keep or close the animation frame already open in Draw Artwork first.")
		return
	_playing = false
	var current := take
	var open := func() -> void:
		studio._animation._show_project(current)
		if action == "edit":
			studio._animation.edit_frame()
	if take == studio._animation.view.project:
		open.call()
	else:
		studio._animation.protect(open)


func _movement_controls() -> void:
	if mode == 1:
		_text("Position the drawing and capture a frame. Capture more poses, then play them here. Frames can make in-betweens from two captured poses.")
		_button("Capture Pose as Frame", capture, "primary")
		_button("Play captured frames", play)
		_button("Save captured movement", _save_take.bind(Callable()))
		_button("Open in Animation Studio", open_take.bind("open"))
		return
	var data: Dictionary = project.state.movement
	_choice(_tools, "Movement template", Project.MOTIONS, Project.MOTIONS.find(data.name), _movement_template)
	_line("Movement name", data.name, _set_character.bind("name", "movement"))
	_check("Loop this movement", data.loop, _set_character.bind("loop", "movement"))
	_choice(_tools, "Rendered views", ["Current view", "Four directions", "Eight directions"], [1, 4, 8].find(data.directions),
		func(index: int) -> void: _set_character([1, 4, 8][index], "directions", "movement"))
	_number("Frames per view", data.frames, 2, Motion.MAX_FRAMES, 1, _set_character.bind("frames", "movement"))
	_number("Time per frame", data.ms, 20, 5000, 5, _set_character.bind("ms", "movement"), "ms")
	_number("Place in the movement", _movement_cursor * 100, 0, 100, 1, _move_cursor, "%")
	_button("Keep current pose at this point", _add_key)
	_button("Remove pose at this point", _remove_key)
	_button("Use a different time for a frame", _movement_timings)
	_button("Keep this named movement with the character", _store_movement)
	if not project.state.movements.is_empty():
		var names: Array = project.state.movements.map(func(spec: Dictionary) -> String: return spec.name)
		_choice(_tools, "Saved movements", ["Choose a saved movement…"] + names, 0, _choose_saved_movement)
	_button("Make a separate movement variation", _movement_variant)
	_button("Preview the movement", _play_skeletal, "primary")
	_button("Render movement into Animation Studio", build_movement, "primary")


func _store_movement() -> void:
	var data: Dictionary = project.state.movement.duplicate(true)
	data.keys = _movement_keys().duplicate(true)
	var all: Array = project.state.movements.duplicate(true)
	for i in all.size():
		if str(all[i].name).nocasecmp_to(data.name) == 0:
			_confirm("Update the saved movement?", "This updates its editable pose plan. Previously rendered pictures keep their pixels.", "Update movement", func() -> void:
				all[i] = data
				_set_character(all, "movements")
				_rebuild()
			)
			return
	if all.size() >= 18:
		notice("This character can keep 18 movement plans. Save a character copy to develop more.")
		return
	all.append(data)
	_set_character(all, "movements")
	_rebuild()
	notice("Movement plan kept with this editable character. Save the character to keep it on disk.")


func _choose_saved_movement(index: int) -> void:
	if index <= 0:
		return
	var value: Dictionary = project.state.movements[index - 1].duplicate(true)
	_confirm("Open this movement plan?", "Keep the current named plan first if you want to return to it. Undo restores the previous working plan.", "Open movement",
		func() -> void: _set_character(value, "movement"); _rebuild())


func _movement_variant() -> void:
	var next: Dictionary = project.state.movement.duplicate(true)
	next.keys = _movement_keys().duplicate(true)
	next.name += " copy"
	_set_character(next, "movement")
	_rebuild()
	notice("A variation is open. Keep it under its own name to preserve both movement plans.")


func _movement_template(index: int) -> void:
	var next := project.state.duplicate(true)
	var name_value: String = Project.MOTIONS[index]
	next.movement.name = name_value
	next.movement.keys = Project.starter(name_value)
	next.movement.loop = name_value in ["Walk", "Run", "Idle", "Dance", "Custom"]
	project.change(next)
	_movement_cursor = 0.0
	_rebuild()
	_changed()


func _movement_keys() -> Array:
	var data: Dictionary = project.state.movement
	return data.keys if not data.keys.is_empty() else Project.starter(data.name)


func _move_cursor(value: float) -> void:
	_movement_cursor = value / 100.0
	_draft_pose = Project.pose_at(_movement_keys(), _movement_cursor, project.state.movement.loop)
	_preview = "character"
	_redraw()
	notice("Showing the pose at %d%% of the movement." % roundi(value))


func _add_key() -> void:
	var pose := _current_pose()
	var rows := _movement_keys().duplicate(true)
	rows = rows.filter(func(row: Array) -> bool: return not is_equal_approx(row[0], _movement_cursor))
	if rows.size() >= Project.MAX_KEYS:
		notice("This movement has 24 important poses. Remove one before adding another.")
		return
	rows.append([_movement_cursor, pose])
	_set_character(rows, "keys", "movement")
	notice("Pose saved at %d%% of the movement." % roundi(_movement_cursor * 100.0))


func _remove_key() -> void:
	var rows := _movement_keys().filter(func(row: Array) -> bool: return not is_equal_approx(row[0], _movement_cursor))
	if rows.is_empty():
		notice("Keep at least one important pose.")
		return
	_set_character(rows, "keys", "movement")


func _movement_timings() -> void:
	var form := _dialog("Set the time for one frame", "Apply timing")
	var frame := SpinBox.new()
	frame.min_value = 1
	frame.max_value = project.state.movement.frames
	form.body.add_child(frame)
	var time := SpinBox.new()
	time.min_value = 20
	time.max_value = 5000
	time.value = project.state.movement.ms
	time.suffix = "ms"
	form.body.add_child(time)
	_finish_dialog(form.dialog, func() -> void:
		var timing: Dictionary = project.state.movement.timing.duplicate()
		timing[str(int(frame.value) - 1)] = int(time.value)
		_set_character(timing, "timing", "movement")
	)


func _play_skeletal() -> void:
	_playing = false
	_back_to_character()
	_movement_preview = true
	_clock = 0.0


static func _lift(name_value: String, moment: float) -> float:
	return maxf(0.0, sin(clampf((moment - 0.23) / 0.59, 0.0, 1.0) * PI) * 0.46) if name_value == "Jump" else 0.0


func build_movement() -> void:
	if _busy or study or mode != 0:
		notice("Return to the clothed 3D character and finish the current operation first.")
		return
	var snapshot := _capture_setup()
	var data: Dictionary = snapshot.state.movement
	var pixels: int = snapshot.dimensions.x * snapshot.dimensions.y
	if pixels * data.frames * data.directions > 96 * 1024 * 1024 or data.frames * data.directions > Motion.MAX_TOTAL_FRAMES:
		notice("This batch is too large. Choose fewer frames, fewer viewing directions, or a smaller finished size.")
		return
	_busy = true
	_cancelled = false
	var directions: Array[String] = []
	directions.assign([snapshot.direction] if data.directions == 1 else (Motion.STARTERS if data.directions == 4 else Motion.EIGHT))
	var generated := Motion.new(snapshot.dimensions)
	generated.begin_character(snapshot.state.name, "")
	generated.name = "%s · %s" % [snapshot.state.name.left(60), data.name.left(35)]
	generated.set_directions(directions)
	var keys: Array = data.keys if not data.keys.is_empty() else Project.starter(data.name)
	for direction in directions:
		var angle: float = DIRECTIONS.get(direction, INF) if data.directions > 1 else INF
		var records: Array[Dictionary] = []
		var ground := Vector2i.ZERO
		for frame in data.frames:
			var moment := float(frame) / float(data.frames if data.loop else data.frames - 1)
			var pose := Project.pose_at(keys, moment, data.loop)
			notice("Rendering %s · picture %d of %d…" % [direction, frame + 1, data.frames])
			var art := await _frame_art(snapshot, pose, angle, _lift(data.name, moment))
			if not art.has("art") or _cancelled:
				_busy = false
				notice(art.get("error", "Movement rendering stopped."))
				return
			ground = art.origin
			records.append({"art": art.art, "ms": data.timing.get(str(frame), data.ms)})
		if not generated.add_sequence(data.name, direction, "Rendered from an editable 3D movement", false, records[0].art):
			_busy = false
			notice(generated.edit_problem)
			return
		generated.set_loop(data.loop)
		var first: Array[int] = [0]
		generated.set_duration(first, records[0].ms)
		if not generated.insert_frames(records.slice(1), 1):
			_busy = false
			notice(generated.edit_problem)
			return
		generated.set_guides(false, ground.y, ground, "")
	_busy = false
	generated.select_sequence(0)
	generated.select_frame(0)
	studio._animation.protect(func() -> void:
		studio._animation._show_project(generated)
		studio._animation.view.notice("Rendered pictures are editable. The 3D character and movement remain separate.")
	)


func cancel() -> void:
	_cancelled = true
	_movement_preview = false
	_playing = false
	render.stop()
	reference.cancel()
	_back_to_character()
	notice("Stopped. Saved artwork is still available.")


func release_graphics() -> void:
	_playing = false
	_movement_preview = false
	reference.cancel()
	render.release_preview()
	canvas.model = null
	canvas.missing = null
	canvas.image(null)
	_last_picture = null
	_ref_image = null
	if is_instance_valid(model):
		model.queue_free()
		model = null
