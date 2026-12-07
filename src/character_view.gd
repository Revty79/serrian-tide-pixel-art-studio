extends VBoxContainer

const Model = preload("res://src/character_profile.gd")
const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const PixelPreview = preload("res://src/pixel_preview.gd")

const STEPS := ["Start", "Appearance", "Clothing", "Equipment", "Review", "Finish"]
const APPEARANCE := ["skin", "hair", "hairstyle", "face", "build"]
const CLOTHING := ["outfit", "cloth"]
const EQUIPMENT := ["armor", "weapon", "shield", "accessory"]

signal action_requested(action: String)

var profile: Model
var step := 0
var extra_tips := true
var _preview: PixelPreview
var _title: Label
var _status: Label
var _preview_label: Label
var _undo: Button
var _redo: Button
var _tabs: Array[Button] = []
var _scroll: ScrollContainer
var _controls: VBoxContainer
var _back: Button
var _next: Button
var _skip: Button
var _name_edit: LineEdit


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	_build_header()
	_build_steps()
	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	_build_preview(split)
	_build_controls(split)


func _build_header() -> void:
	var header := UI.panel(UI.HEADER)
	add_child(header)
	var row := UI.row(UI.margin(header, 12, 7, 10, 7), 7)
	var title := UI.column(row, 1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UI.label("Character Builder", 20, UI.TEXT, "heading")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(_title)
	_status = UI.label("", 12, UI.MUTED)
	title.add_child(_status)
	row.add_child(UI.button("New character", "Start a separate character.", _action.bind("new"), "", "plus"))
	row.add_child(UI.button("Open character", "Continue working on a saved character.", _action.bind("open"), "", "folder"))
	row.add_child(UI.button("Save character", "Keep your choices so you can change them later.", _action.bind("save"), "primary"))


func _build_steps() -> void:
	var strip := UI.panel(UI.INSET, 7)
	add_child(strip)
	var row := UI.row(UI.margin(strip, 6, 4, 6, 4), 4)
	var group := ButtonGroup.new()
	for index in range(STEPS.size()):
		var tab := UI.button(STEPS[index], "Go to %s." % STEPS[index].to_lower(), show_step.bind(index), "ghost")
		tab.name = "CharacterStep" + str(index + 1)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.button_group = group
		row.add_child(tab)
		_tabs.append(tab)


func _build_preview(parent: Node) -> void:
	var stage := UI.panel(UI.INSET)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(stage)
	var column := UI.column(UI.margin(stage, 13, 10, 13, 10), 6)
	var header := UI.row(column)
	header.add_child(UI.label("Live character preview", 15, UI.TEXT, "heading"))
	UI.spacer(header)
	_undo = UI.button("Undo", "Reverse your last character change.", undo, "", "undo")
	_redo = UI.button("Redo", "Bring back the last change you undid.", redo, "", "redo")
	header.add_child(_undo)
	header.add_child(_redo)
	var backdrop := UI.panel(Color("#202333"), 9)
	backdrop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(backdrop)
	_preview = UI.art_preview(Artwork.blank(Demo.FIGURE), Vector2(220, 200))
	UI.margin(backdrop, 18, 14, 18, 14).add_child(_preview)
	_preview_label = UI.label("Uses temporary sample artwork.", 13, UI.MUTED)
	column.add_child(_preview_label)


func _build_controls(parent: Node) -> void:
	var panel := UI.panel()
	panel.custom_minimum_size.x = 390
	parent.add_child(panel)
	var column := UI.column(UI.margin(panel, 11, 10, 11, 10), 7)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	var margin := UI.margin(_scroll, 2, 0, 4, 3)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls = UI.column(margin, 7)
	column.add_child(HSeparator.new())
	var actions := UI.row(column, 5)
	_back = UI.button("Back", "Return to the previous step.", func() -> void: show_step(step - 1))
	_skip = UI.button("Skip for now", "Keep the current choices and move ahead.", func() -> void: show_step(step + 1), "ghost")
	_next = UI.button("Next", "Go to the next step.", func() -> void: show_step(step + 1), "primary")
	_back.name = "CharacterBack"
	_next.name = "CharacterNext"
	actions.add_child(_back)
	UI.spacer(actions)
	actions.add_child(_skip)
	actions.add_child(_next)


func set_profile(value: Model, first_step := 0) -> void:
	_name_edit = null
	profile = value
	step = first_step
	_preview_label.text = "Uses temporary sample artwork."
	_render_step()
	refresh_preview()


func show_step(index: int) -> void:
	if profile == null:
		return
	flush_name()
	step = clampi(index, 0, STEPS.size() - 1)
	_render_step()
	_scroll.set_deferred("scroll_vertical", 0)


func set_extra_tips(value: bool) -> void:
	extra_tips = value
	if profile:
		flush_name()
		_render_step()


func flush_name() -> void:
	if is_instance_valid(_name_edit):
		profile.rename(_name_edit.text)
		_update_status()


func _render_step() -> void:
	_name_edit = null
	for child in _controls.get_children():
		_controls.remove_child(child)
		child.queue_free()
	for index in range(_tabs.size()):
		_tabs[index].set_pressed_no_signal(index == step)
	_back.disabled = step == 0
	_skip.visible = step >= 1 and step <= 3
	_next.visible = step < STEPS.size() - 1
	_next.text = "Finish" if step == 4 else "Next"
	match step:
		0: _render_start()
		1: _render_appearance()
		2: _render_clothing()
		3: _render_equipment()
		4: _render_review()
		5: _render_finish()


func _section(title: String, help: String, reset := []) -> void:
	_controls.add_child(UI.label(title, 20, UI.TEXT, "heading"))
	if extra_tips:
		_controls.add_child(UI.wrapped(help, 13))
	if not reset.is_empty():
		var reset_button := UI.button("Reset this page", "Use the starting choices for this page.", _reset_group.bind(reset), "ghost")
		reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_controls.add_child(reset_button)


func _render_start() -> void:
	_section("Choose a starting character", "Choose a look, then change any of its parts. You can use the selected look to begin right away.")
	_controls.add_child(UI.label("Character name", 14, UI.TEXT, "heading"))
	_name_edit = LineEdit.new()
	_name_edit.name = "CharacterName"
	_name_edit.max_length = 80
	_name_edit.text = profile.state.name
	_name_edit.placeholder_text = "Untitled character"
	_name_edit.tooltip_text = "Give this character a name so you can find it again."
	_name_edit.focus_exited.connect(flush_name)
	_name_edit.text_submitted.connect(func(_text: String) -> void: flush_name())
	_controls.add_child(_name_edit)
	_gallery("Starting looks", "starter", Model.STARTERS)


func _render_appearance() -> void:
	_section("Change their appearance", "Pick a few features and watch them change in the large preview.", APPEARANCE)
	_swatches("Skin color", "skin", Demo.SKIN, ["Peach", "Warm brown", "Copper brown", "Deep brown"])
	_gallery("Hairstyle", "hairstyle", Demo.HAIRSTYLES)
	_swatches("Hair color", "hair", Demo.HAIR, ["Dark plum", "Chestnut", "Wheat", "Silver"])
	_gallery("Face", "face", Demo.FACES)
	_gallery("Build", "build", Demo.BUILDS)


func _render_clothing() -> void:
	_section("Choose clothing", "Pick an outfit. The color changes the main fabric so you can see how it looks with the rest of the character.", CLOTHING)
	_gallery("Outfits", "outfit", Demo.OUTFITS)
	_swatches("Clothing color", "cloth", Demo.CLOTH, ["Blue teal", "Berry", "Olive", "Violet"])


func _render_equipment() -> void:
	_section("Add equipment", "Choose what the character carries and wears. Choose None to leave a part off.", EQUIPMENT)
	_gallery("Armor", "armor", Demo.ARMORS)
	_gallery("Weapon", "weapon", Demo.WEAPONS)
	_gallery("Shield", "shield", Demo.SHIELDS)
	_gallery("Accessories", "accessory", Demo.ACCESSORIES)


func _render_review() -> void:
	_section("Review your character", "Go back to change any choice, or hide individual parts to see the character without them.")
	for part in Model.PARTS:
		var visible := CheckBox.new()
		visible.text = part
		visible.button_pressed = profile.state.visibility[part]
		visible.tooltip_text = "Show or hide the %s." % part.to_lower()
		visible.toggled.connect(_toggle_part.bind(part))
		_controls.add_child(visible)
	UI.spacer(_controls, 1, 4)
	_controls.add_child(UI.button("Reset this character…", "Restore the starting look after confirming.", _confirm_reset, "ghost"))


func _render_finish() -> void:
	_section("Finish your character", "You can save your choices and also make an image to use elsewhere.")
	_finish_action("Save editable character", "Keep your choices so you can open this character and change it later.", "save", "primary")
	_finish_action("Save finished image", "Save a PNG picture with a transparent background.", "export")
	_finish_action("Make a drawing copy", "Draw on a separate copy made from individual parts. Your original character stays available here.", "draw")
	_finish_action("Duplicate character", "Start a separate character with these same choices.", "duplicate")


func _finish_action(caption: String, explanation: String, action: String, kind := "") -> void:
	var button := UI.button(caption, explanation, _action.bind(action), kind)
	button.name = "CharacterAction_" + action
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_controls.add_child(button)
	if extra_tips:
		_controls.add_child(UI.wrapped(explanation, 13))
	UI.spacer(_controls, 1, 2)


func _gallery(caption: String, key: String, items: Array) -> void:
	_controls.add_child(UI.label(caption, 14, UI.TEXT, "heading"))
	var row := UI.row(_controls, 5)
	var group := ButtonGroup.new()
	var current: int = profile.state.starter if key == "starter" else profile.state.choices[key]
	for index in range(items.size()):
		var choice := UI.button(items[index], "Choose %s." % items[index].to_lower(), _choose.bind(index, key))
		choice.name = "%sChoice%d" % [key, index]
		choice.toggle_mode = true
		choice.button_group = group
		choice.button_pressed = current == index
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size = Vector2(100, 66)
		choice.add_theme_font_size_override("font_size", 12)
		choice.icon = ImageTexture.create_from_image(_thumbnail(key, index))
		choice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		choice.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		choice.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(choice)


func _thumbnail(key: String, index: int) -> Image:
	var choices: Dictionary = Model.DEFAULTS[index] if key == "starter" else profile.state.choices.duplicate()
	if key != "starter":
		choices[key] = index
	var parts := Demo.character(choices)
	var image := Artwork.blank(Demo.FIGURE)
	if key in ["armor", "weapon", "shield", "accessory"]:
		if index == 0:
			image = UI.icon("minus").get_image()
		else:
			var part: Image = parts[key.capitalize()]
			image = part.get_region(part.get_used_rect())
	else:
		if key == "build":
			image = parts.Body.duplicate()
			image.blend_rect(parts.Clothing, Rect2i(Vector2i.ZERO, Demo.FIGURE), Vector2i.ZERO)
		else:
			for part in Model.PARTS:
				image.blend_rect(parts[part], Rect2i(Vector2i.ZERO, Demo.FIGURE), Vector2i.ZERO)
		match key:
			"hairstyle", "face": image = image.get_region(Rect2i(14, 1, 26, 27))
			"outfit": image = parts.Clothing.get_region(Rect2i(8, 21, 34, 44))
			"build": image = image.get_region(Rect2i(4, 24, 42, 34))
	var scale := minf(54.0 / image.get_width(), 42.0 / image.get_height())
	image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_NEAREST)
	return image


func _swatches(caption: String, key: String, colors: Array, names: Array) -> void:
	var row := UI.row(_controls, 5)
	var label := UI.label(caption, 14, UI.TEXT, "heading")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var group := ButtonGroup.new()
	for index in range(colors.size()):
		var swatch := UI.button("", "%s · %s" % [caption, names[index]], _choose.bind(index, key))
		swatch.name = "%sChoice%d" % [key, index]
		swatch.custom_minimum_size = Vector2(32, 29)
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.button_pressed = profile.state.choices[key] == index
		var color := Color(colors[index])
		swatch.add_theme_stylebox_override("normal", UI.style(color, UI.LINE, 5, 1))
		swatch.add_theme_stylebox_override("hover", UI.style(color, UI.TEXT, 5, 1))
		var selected := UI.style(color, UI.ACCENT, 5, 1)
		selected.set_border_width_all(3)
		swatch.add_theme_stylebox_override("pressed", selected)
		row.add_child(swatch)


func _choose(index: int, key: String) -> void:
	flush_name()
	if key == "starter":
		if index == profile.state.starter:
			return
		if profile.has_custom_choices():
			_rebuild_current_step()
			_confirm_starting_look("Use a different starting look?", "This replaces the current appearance and equipment choices.\nYou can undo this change.", "Use this look", index)
			return
		profile.starter(index)
	else:
		profile.choose(key, index)
		match key:
			"skin", "hair": _refresh_galleries(["hairstyle", "face", "build"])
			"cloth": _refresh_galleries(["outfit"])
	refresh_preview()


func _refresh_galleries(keys: Array) -> void:
	for key in keys:
		for index in range(Model.CHOICE_COUNTS[key]):
			var button := _controls.find_child("%sChoice%d" % [key, index], true, false) as Button
			if button:
				button.icon = ImageTexture.create_from_image(_thumbnail(key, index))


func _toggle_part(visible: bool, part: String) -> void:
	profile.set_visible(part, visible)
	refresh_preview()


func _reset_group(keys: Array) -> void:
	profile.reset_choices(keys)
	_rebuild_current_step()


func _confirm_reset() -> void:
	_confirm_starting_look("Reset this character?", "Restore all of the starting choices for this character?\nYou can undo this change.", "Reset character", profile.state.starter)


func _confirm_starting_look(heading: String, explanation: String, caption: String, index: int) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = heading
	dialog.dialog_text = explanation
	dialog.ok_button_text = caption
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		profile.starter(index)
		_rebuild_current_step()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func undo() -> void:
	flush_name()
	profile.undo()
	_rebuild_current_step()


func redo() -> void:
	flush_name()
	profile.redo()
	_rebuild_current_step()


func _rebuild_current_step() -> void:
	var scroll_position := _scroll.scroll_vertical
	_render_step()
	_scroll.set_deferred("scroll_vertical", scroll_position)
	refresh_preview()


func _action(action: String) -> void:
	flush_name()
	action_requested.emit(action)


func preview_image() -> Image:
	return profile.to_artwork().composite()


func refresh_preview() -> void:
	_preview.texture = ImageTexture.create_from_image(preview_image())
	_update_status()


func show_notice(message: String) -> void:
	_preview_label.text = message


func _update_status() -> void:
	_title.text = profile.title()
	_status.text = "Changes to save" if profile.dirty() else ("New character" if profile.path.is_empty() else "Saved on this computer")
	_status.add_theme_color_override("font_color", UI.ACCENT if profile.dirty() else UI.MUTED)
	_undo.disabled = not profile.can_undo()
	_redo.disabled = not profile.can_redo()
