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
const GUIDED_NEXT := ["Start with this character", "Keep this hairstyle", "Keep this outfit", "Keep this equipment", "Finish and save"]
const ROLES := ["Scout wild places", "Guard a gate", "Wander the woods"]
const ROLE_NOTES := ["A fitted coat, with gear added later.", "Steel armor with a sword and shield.", "A long mantle and a walking staff."]
const HAIR_NOTES := ["A close cut that leaves the face clear.", "A swept shape with a fuller outline.", "A braid that changes the outline."]
const OUTFIT_NOTES := ["A fitted coat for a traveler.", "A shorter coat that shows more of the legs.", "A long outer layer for a heavier outline."]
const KITS := ["Light traveler", "Sword and shield", "Staff and scarf"]
const KIT_NOTES := ["Leather armor and a sword.", "Steel armor, a sword, and a shield.", "A walking staff and a scarf."]
const LIGHT_TRAVELER := {"armor": 1, "weapon": 1, "shield": 0, "accessory": 0}
const APPEARANCE_ADVICE := [
	"A swept cut frames the scout’s face and still leaves the eyes easy to see.",
	"A close cut keeps the guard’s face easy to see beneath the hair.",
	"A braid gives the wanderer a shape you can recognize even from far away.",
]
const CLOTHING_ADVICE := [
	"The fitted coat gives the scout a narrow outline. Try the mantle for a broader shape.",
	"The shorter tunic leaves more of the guard’s legs visible below the armor.",
	"The long mantle gives the wanderer a distinctive outline.",
]
const EQUIPMENT_ADVICE := [
	"Leather armor and a sword leave most of the scout’s coat in view.",
	"The sword and shield make the guard recognizable from far away.",
	"A tall staff makes the wanderer easy to spot. The scarf adds a spot of color.",
]

signal action_requested(action: String)

var profile: Model
var step := 0
var extra_tips := true
var guided := true
var _show_step_details := false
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
var _guide_mode: Button
var _suggestion: Label


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	_build_header()
	add_child(UI.label("Fashion Studio · Dress and equip a character using the available artwork.", 13, UI.MUTED))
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
	_title = UI.label("Fashion Studio", 20, UI.TEXT, "heading")
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_child(_title)
	_status = UI.label("", 12, UI.MUTED)
	title.add_child(_status)
	row.add_child(UI.button("New character", "Start a separate character.", _action.bind("new"), "", "plus"))
	row.add_child(UI.button("Open character", "Continue working on a saved character.", _action.bind("open"), "", "folder"))
	row.add_child(UI.button("Save character", "Keep your choices so you can change them later.", _action.bind("save"), "primary"))
	var custom := UI.button("Dress my own character", "Pick a body from your own artwork and assemble clothing or equipment.", _action.bind("custom_fashion"))
	custom.name = "FashionOriginalBody"
	row.add_child(custom)
	row.add_child(UI.button("Open my assembly", "Reopen an original character made with reusable artwork.", _action.bind("open_custom"), "ghost"))
	row.add_child(UI.button("Animate", "Start a separate animation from this character.", _action.bind("animate"), "ghost"))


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
	_guide_mode = UI.button("Show all choices", "Switch between step-by-step guidance and individual choices.", _switch_guide, "ghost")
	_guide_mode.name = "GuideMode"
	header.add_child(_guide_mode)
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
	_show_step_details = false
	_preview_label.text = "Uses temporary sample artwork."
	_render_step()
	refresh_preview()


func show_step(index: int) -> void:
	if profile == null:
		return
	flush_name()
	var destination := clampi(index, 0, STEPS.size() - 1)
	if destination != step:
		_show_step_details = false
	step = destination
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
	_suggestion = null
	for child in _controls.get_children():
		_controls.remove_child(child)
		child.queue_free()
	for index in range(_tabs.size()):
		_tabs[index].set_pressed_no_signal(index == step)
	_back.disabled = step == 0
	_skip.visible = step >= 1 and step <= 3
	_next.visible = step < STEPS.size() - 1
	_next.text = "Finish" if step == 4 else "Next"
	var show_guide := guided and not _show_step_details
	_guide_mode.text = "Show all choices" if show_guide else "Back to the guide"
	if guided and _next.visible:
		_next.text = "Continue the guide" if _show_step_details else GUIDED_NEXT[step]
	match step:
		0: _render_start()
		1:
			if show_guide:
				_guide_appearance()
			else:
				_render_appearance()
		2:
			if show_guide:
				_guide_clothing()
			else:
				_render_clothing()
		3:
			if show_guide:
				_guide_equipment()
			else:
				_render_equipment()
		4: _render_review()
		5: _render_finish()


func _switch_guide() -> void:
	flush_name()
	if _show_step_details:
		_show_step_details = false
	else:
		guided = not guided
	show_step(step)


func _show_details(caption: String, explanation: String) -> void:
	var button := UI.button(caption, explanation, _open_step_details, "ghost")
	button.name = "GuidePageDetails"
	_controls.add_child(button)


func _open_step_details() -> void:
	_show_step_details = true
	show_step(step)


func _guide_question(question: String, explanation: String) -> void:
	_controls.add_child(UI.label("Step %d of %d" % [step + 1, STEPS.size()], 12, UI.ACCENT, "heading"))
	_controls.add_child(UI.wrapped(question, 21, UI.TEXT))
	_controls.add_child(UI.wrapped(explanation, 14))
	UI.spacer(_controls, 1, 4)


func _section(title: String, help: String, reset := []) -> void:
	_controls.add_child(UI.label(title, 20, UI.TEXT, "heading"))
	if extra_tips:
		_controls.add_child(UI.wrapped(help, 13))
	if not reset.is_empty():
		var reset_button := UI.button("Reset this page", "Use the starting choices for this page.", _reset_group.bind(reset), "ghost")
		reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_controls.add_child(reset_button)


func _render_start() -> void:
	if guided:
		_guide_question("What will this character do?", "Choose a role. The guide will suggest a look, clothes, and equipment to match.")
		var group := ButtonGroup.new()
		for index in range(ROLES.size()):
			_guide_card(ROLES[index], ROLE_NOTES[index], "starterChoice%d" % index, _thumbnail("starter", index, 67), profile.state.starter == index, group, _choose.bind(index, "starter"))
		UI.spacer(_controls, 1, 6)
	else:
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
	if not guided:
		_gallery("Starting looks", "starter", Model.STARTERS)


func _guide_appearance() -> void:
	_guide_question("How should their hair look?", APPEARANCE_ADVICE[profile.state.starter])
	_guide_options("hairstyle", Demo.HAIRSTYLES, HAIR_NOTES)
	_show_details("Change more appearance details", "Adjust skin tone, hair color, face, and build.")


func _guide_clothing() -> void:
	_guide_question("What should they wear?", CLOTHING_ADVICE[profile.state.starter])
	_guide_options("outfit", Demo.OUTFITS, OUTFIT_NOTES)
	_show_details("Choose a fabric color", "Open the clothing color choices.")


func _guide_equipment() -> void:
	_guide_question("What should they carry?", EQUIPMENT_ADVICE[profile.state.starter] + " Try a set to see it on your character.")
	_guide_options("kit", KITS, KIT_NOTES)
	_show_details("Change one item", "Choose armor, weapon, shield, and accessories individually.")


func _guide_options(key: String, names: Array, notes: Array) -> void:
	var group := ButtonGroup.new()
	var recommendation: int = profile.state.starter if key == "kit" else Model.DEFAULTS[profile.state.starter][key]
	var present: int = _current_kit() if key == "kit" else profile.state.choices[key]
	for index in range(names.size()):
		var detail: String = notes[index]
		var heading: String = names[index] + ("  ·  Suggested" if index == recommendation else "")
		var thumbnail := _kit_thumbnail(index) if key == "kit" else _thumbnail(key, index, 67)
		_guide_card(heading, detail, "%sChoice%d" % [key, index], thumbnail, index == present, group, _apply_kit.bind(index) if key == "kit" else _choose.bind(index, key))
	var current := _equipment_summary() if key == "kit" else String(names[present])
	_suggestion = UI.wrapped("Current choice · " + current, 13, UI.ACCENT)
	_controls.add_child(_suggestion)


func _guide_card(heading: String, detail: String, id: String, artwork: Image, selected: bool, group: ButtonGroup, action: Callable) -> void:
	var option := UI.button("%s\n%s" % [heading, detail], heading + ". " + detail, action)
	option.name = id
	option.toggle_mode = true
	option.button_group = group
	option.button_pressed = selected
	option.alignment = HORIZONTAL_ALIGNMENT_LEFT
	option.custom_minimum_size.y = 74
	option.add_theme_font_size_override("font_size", 13)
	option.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	option.icon = ImageTexture.create_from_image(artwork)
	_controls.add_child(option)


func _kit_options(index: int) -> Dictionary:
	if index == 0:
		return LIGHT_TRAVELER
	var parts := {}
	for key in EQUIPMENT:
		parts[key] = Model.DEFAULTS[index][key]
	return parts


func _current_kit() -> int:
	var parts := {}
	for key in EQUIPMENT:
		parts[key] = profile.state.choices[key]
		if parts[key] != 0 and not profile.state.visibility[Model.CHOICE_PARTS[key]]:
			return -1
	for index in range(KITS.size()):
		if parts == _kit_options(index):
			return index
	return -1


func _equipment_summary() -> String:
	var kit := _current_kit()
	if kit >= 0:
		return KITS[kit]
	for key in EQUIPMENT:
		if profile.state.choices[key] > 0 and profile.state.visibility[Model.CHOICE_PARTS[key]]:
			return "Your own equipment mix"
	return "No equipment"


func _apply_kit(index: int) -> void:
	profile.choose_parts(_kit_options(index))
	_suggestion.text = "Current choice · " + KITS[index]
	refresh_preview()


func _kit_thumbnail(index: int) -> Image:
	var candidate: Dictionary = profile.state.choices.duplicate()
	candidate.merge(_kit_options(index), true)
	return _fit_thumbnail(_assemble(candidate), 67)


func _render_appearance() -> void:
	_section("Change their appearance", "Pick a few features and watch them change in the large preview.", APPEARANCE)
	_swatches("Skin color", "skin", Demo.SKIN, ["Warm tan", "Honey brown", "Copper brown", "Deep brown"])
	_gallery("Hairstyle", "hairstyle", Demo.HAIRSTYLES)
	_swatches("Hair color", "hair", Demo.HAIR, ["Dark brown", "Chestnut", "Wheat", "Silver"])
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
	if guided and not _show_step_details:
		_guide_question("Does the character fit the role?", "Look at the whole character. If their face, clothes, or equipment feels off, go straight back to that choice.")
		_review_choice("Appearance", Demo.HAIRSTYLES[profile.state.choices.hairstyle], 1)
		_review_choice("Clothing", Demo.OUTFITS[profile.state.choices.outfit], 2)
		_review_choice("Equipment", _equipment_summary(), 3)
		_show_details("Show or hide parts", "See each part and decide which ones show in the finished character.")
		return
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


func _review_choice(caption: String, value: String, destination: int) -> void:
	var row := UI.row(_controls, 5)
	var current := UI.wrapped("%s · %s" % [caption, value], 14, UI.TEXT)
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(current)
	row.add_child(UI.button("Change", "Go back to %s." % caption.to_lower(), show_step.bind(destination)))


func _render_finish() -> void:
	if guided:
		_guide_question("Keep your character", "Save the editable character first so you can pick up where you left off. When you want a picture to share, save a finished image too.")
	else:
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
	if extra_tips or guided:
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


func _thumbnail(key: String, index: int, max_height := 42) -> Image:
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
			image = _assemble(choices, parts)
		match key:
			"hairstyle", "face": image = image.get_region(Demo.HEAD_PREVIEW)
			"outfit": image = parts.Clothing.get_region(Demo.OUTFIT_PREVIEW)
			"build": image = image.get_region(Demo.BUILD_PREVIEW)
	return _fit_thumbnail(image, max_height)


func _assemble(choices: Dictionary, parts := {}) -> Image:
	var image := Artwork.blank(Demo.FIGURE)
	if parts.is_empty():
		parts = Demo.character(choices)
	for part in Model.PARTS:
		image.blend_rect(parts[part], Rect2i(Vector2i.ZERO, Demo.FIGURE), Vector2i.ZERO)
	return image


func _fit_thumbnail(image: Image, max_height: int) -> Image:
	var scale := minf(58.0 / image.get_width(), float(max_height) / image.get_height())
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
		if _suggestion:
			var names := Demo.HAIRSTYLES if key == "hairstyle" else Demo.OUTFITS
			_suggestion.text = "Current choice · " + names[index]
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
