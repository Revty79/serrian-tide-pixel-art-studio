extends Control

const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const Editor = preload("res://src/editor_view.gd")
const Character = preload("res://src/character_view.gd")
const CharacterProfile = preload("res://src/character_profile.gd")

const PRESETS := [16, 32, 64, 128, 256, 512, 1024]
const PROJECT_EXTENSION := "pixelstudio"
const ART_FILTER := "*.pixelstudio ; Editable artwork"
const CHARACTER_FILTER := "*.pixelcharacter ; Editable character"
const PNG_FILTER := "*.png ; PNG image"
const IDEAS := ["Creatures", "Clothing and equipment", "Buildings and scenery", "Terrain and tiles", "Objects and decorations", "Visual effects", "Icons", "Create with AI"]
const FUTURE := {
	"Animation Studio": "A workspace for building motion one frame at a time. Explore the selectable sample frames in the Draw Artwork timeline.",
	"Equipment Studio": "A workspace for drawing fantasy equipment. See how separate armor and weapon artwork fits together in the Character Builder demo.",
	"Creature Studio": "A future workspace for creature concepts and modular parts. You can sketch a creature today in Draw Artwork.",
	"Terrain and Tilesets": "A future workspace for building reusable ground, water, and scenery tiles. Try drawing individual tiles in Draw Artwork.",
	"Object Studio": "A future workspace for props, decorations, and other objects. Draw Artwork supports layered object sketches today.",
	"Effects Studio": "A future workspace for effects such as fire, light, and weather. See sample fire frames in the Draw Artwork timeline.",
	"Icon Studio": "A future workspace for icon sets. Draw Artwork can create individual icons at a size you choose.",
	"Asset Library": "A future place to browse reusable artwork. Your editable projects and exported images are files you save on this computer.",
}

var document: Artwork
var character: CharacterProfile
var preferences_path := "user://workspace.cfg"
var _editor: Editor
var _character: Character
var _welcome: ScrollContainer
var _placeholder: CenterContainer
var _placeholder_title: Label
var _placeholder_summary: Label
var _workspace_buttons: Dictionary = {}
var _workspace := ""
var _folder := ""
var _recent: Array[Dictionary] = []
var _recent_list: VBoxContainer
var _tips := true
var _file_menu: PopupMenu
var _file_actions: Array[String] = []


func _ready() -> void:
	theme = UI.make_theme()
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(980, 685)
	if DisplayServer.get_name() != "headless":
		DisplayServer.set_icon(UI.icon("brand").get_image())
	_folder = OS.get_user_data_dir().path_join("Artwork")
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		_folder = OS.get_user_data_dir()
	_load_preferences()
	var backdrop := ColorRect.new()
	backdrop.color = UI.BACK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var shell := UI.column(backdrop, 0)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar(shell)
	_build_navigation(shell)
	var content := UI.margin(shell, 10, 9, 10, 9)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_welcome(content)
	_editor = Editor.new()
	_editor.name = "DrawArtwork"
	content.add_child(_editor)
	_editor.file_action.connect(_request)
	_editor.set_extra_tips(_tips)
	_character = Character.new()
	_character.name = "CharacterBuilder"
	content.add_child(_character)
	_character.action_requested.connect(_request_character)
	_character.set_extra_tips(_tips)
	_build_placeholder(content)
	_show_workspace("Welcome")


func _build_top_bar(parent: Node) -> void:
	var top := UI.panel(UI.HEADER, 0, Color.TRANSPARENT)
	parent.add_child(top)
	var header := UI.row(UI.margin(top, 14, 7, 14, 7), 9)
	var brand_icon := TextureRect.new()
	brand_icon.texture = UI.icon("brand")
	brand_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	brand_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	brand_icon.custom_minimum_size.x = 25
	header.add_child(brand_icon)
	header.add_child(UI.label("Pixel Art Studio", 20, UI.TEXT, "heading"))
	UI.spacer(header)
	var file_menu := MenuButton.new()
	file_menu.text = "File"
	file_menu.tooltip_text = "Create, open, save, import, and export artwork."
	file_menu.custom_minimum_size = Vector2(49, 32)
	header.add_child(file_menu)
	_file_menu = file_menu.get_popup()
	_file_menu.about_to_popup.connect(_populate_file_menu)
	_file_menu.index_pressed.connect(_file_menu_action)
	header.add_child(UI.button("Welcome", "Return to the welcome screen.", _show_workspace.bind("Welcome"), "ghost"))
	header.add_child(UI.button("Quick start", "Open the optional guide to drawing, saving, and exporting.", _quick_start))


func _populate_file_menu() -> void:
	_file_menu.clear()
	_file_actions.clear()
	var options := [
		["New drawing", "new"], ["Open editable drawing", "open"], ["Import a picture", "import"],
		["Save editable drawing", "save"], ["Save drawing as…", "save_as"], ["Save finished image", "export"],
		["Duplicate drawing", "duplicate"], ["Open example drawing", "example"],
	]
	if _workspace == "Character Builder":
		options = [
			["New character", "new"], ["Open character", "open"], ["Save editable character", "save"],
			["Save character as…", "save_as"], ["Save finished image", "export"],
			["Duplicate character", "duplicate"], ["Make a drawing copy", "draw"],
		]
	elif _workspace != "Draw Artwork":
		options[1] = ["Open saved work", "open_any"]
	for option in options:
		_file_menu.add_item(option[0])
		_file_actions.append(option[1])


func _file_menu_action(index: int) -> void:
	if _workspace == "Character Builder":
		_request_character(_file_actions[index])
	else:
		_request(_file_actions[index])


func _build_navigation(parent: Node) -> void:
	var background := UI.panel(UI.INSET, 0, UI.LINE)
	parent.add_child(background)
	var bar := ScrollContainer.new()
	bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bar.follow_focus = true
	bar.custom_minimum_size.y = 44
	background.add_child(bar)
	var tabs := UI.row(UI.margin(bar, 8, 3, 8, 3), 2)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	var workspaces := ["Draw Artwork", "Character Builder"]
	workspaces.append_array(FUTURE.keys())
	for workspace in workspaces:
		var button := UI.button(workspace, "Open %s." % workspace, _show_workspace.bind(workspace), "ghost")
		button.name = workspace.replace(" ", "") + "Tab"
		button.add_theme_font_size_override("font_size", 13)
		button.custom_minimum_size.y = 33
		button.toggle_mode = true
		button.button_group = group
		if FUTURE.has(workspace):
			button.tooltip_text = "Preview the future %s workspace." % workspace
		tabs.add_child(button)
		_workspace_buttons[workspace] = button


func _build_welcome(parent: Node) -> void:
	_welcome = ScrollContainer.new()
	_welcome.name = "Welcome"
	_welcome.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_welcome)
	var outer := UI.margin(_welcome, 34, 30, 34, 24)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var welcome := UI.column(outer, 14)
	var hero := UI.panel(UI.PANEL, 13, UI.LINE)
	welcome.add_child(hero)
	var hero_row := UI.row(UI.margin(hero, 29, 24, 24, 24), 25)
	var intro := UI.column(hero_row, 13)
	intro.custom_minimum_size.x = 360
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.spacer(intro, 1, 7)
	intro.add_child(UI.label("What would you like\nto create today?", 38, UI.TEXT, "heading"))
	intro.add_child(UI.wrapped("Build a character from pictured choices or start a drawing with a blank page.", 16))
	UI.spacer(intro, 1, 5)
	var actions := UI.row(intro, 8)
	var character_button := UI.button("Create a character", "Choose a starting character and make it your own.", _request_character.bind("new"), "primary", "plus")
	character_button.name = "WelcomeCharacter"
	actions.add_child(character_button)
	actions.add_child(UI.button("Draw from scratch", "Start with a blank drawing.", _request.bind("new"), "", "pencil"))
	var files := UI.row(intro, 6)
	files.add_child(UI.button("Open saved work", "Open a saved drawing or character.", _request.bind("open_any"), "ghost", "folder"))
	files.add_child(UI.button("Import a picture", "Open a PNG picture and keep the original on disk.", _request.bind("import"), "ghost", "import"))
	UI.spacer(intro, 1, 9)
	var preview := UI.panel(UI.INSET, 9, UI.LINE)
	preview.custom_minimum_size.x = 420
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(preview)
	var example := UI.column(UI.margin(preview, 8, 8, 8, 8), 6)
	var art := UI.art_preview(Demo.landscape().composite(), Vector2(392, 260))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	example.add_child(art)
	var footer := UI.row(UI.margin(example, 5, 0, 2, 0), 6)
	var caption := UI.column(footer, 0)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(UI.label("Moonrise at Alder Reach", 15, UI.TEXT, "heading"))
	caption.add_child(UI.label("Layered example · 96 × 64 px", 12, UI.MUTED))
	footer.add_child(UI.button("Open example", "Explore the five editable layers in this example.", _request.bind("example")))
	var cards := UI.row(welcome, 13)
	var recent := UI.panel(UI.PANEL, 10)
	recent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_child(recent)
	_recent_list = UI.column(UI.margin(recent, 13, 10, 13, 10), 3)
	_refresh_recent()
	_welcome_card(cards, "Learn the basics", "Learn what the drawing tools do and how to save your work.", "Read the quick-start guide", _quick_start)
	welcome.add_child(UI.label("Coming later", 18, UI.TEXT, "heading"))
	var ideas := GridContainer.new()
	ideas.columns = 4
	ideas.add_theme_constant_override("h_separation", 8)
	ideas.add_theme_constant_override("v_separation", 8)
	welcome.add_child(ideas)
	for idea in IDEAS:
		var card := UI.panel(UI.PANEL, 8)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ideas.add_child(card)
		var column := UI.column(UI.margin(card, 9, 6, 9, 7), 3)
		column.add_child(UI.art_preview(Demo.idea_preview(idea), Vector2(46, 35)))
		var label := UI.label(idea, 13, UI.MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		if idea == "Create with AI":
			card.tooltip_text = "A future way to make artwork from a written description."


func _welcome_card(parent: Node, title: String, summary: String, caption: String, action: Callable) -> void:
	var card := UI.panel(UI.PANEL, 10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var column := UI.column(UI.margin(card, 15, 12, 15, 12), 6)
	column.add_child(UI.label(title, 17, UI.TEXT, "heading"))
	column.add_child(UI.wrapped(summary, 14))
	var button := UI.button(caption, summary, action, "ghost")
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(button)


func _build_placeholder(parent: Node) -> void:
	_placeholder = CenterContainer.new()
	parent.add_child(_placeholder)
	var card := UI.panel(UI.PANEL, 12)
	card.custom_minimum_size.x = 500
	_placeholder.add_child(card)
	var content := UI.column(UI.margin(card, 25, 23, 25, 23), 11)
	content.add_child(UI.label("Workspace preview", 13, UI.ACCENT))
	_placeholder_title = UI.label("", 30, UI.TEXT, "heading")
	content.add_child(_placeholder_title)
	_placeholder_summary = UI.wrapped("", 16)
	_placeholder_summary.custom_minimum_size.x = 485
	content.add_child(_placeholder_summary)
	var controls := UI.row(content)
	controls.add_child(UI.button("Go to Draw Artwork", "Use the working drawing tools.", _show_workspace.bind("Draw Artwork"), "primary"))
	controls.add_child(UI.button("Try Character Builder", "Open the customizable character demonstration.", _show_workspace.bind("Character Builder")))


func _show_workspace(workspace: String) -> void:
	if _editor.canvas != null:
		_editor.canvas.finish_gesture()
	if _workspace == "Character Builder":
		_character.flush_name()
	_workspace = workspace
	if workspace == "Draw Artwork" and document == null:
		_install_document(Demo.landscape())
		return
	if workspace == "Character Builder" and character == null:
		_install_character(CharacterProfile.new())
	_welcome.visible = workspace == "Welcome"
	_editor.visible = workspace == "Draw Artwork"
	_character.visible = workspace == "Character Builder"
	_placeholder.visible = FUTURE.has(workspace)
	if _placeholder.visible:
		_placeholder_title.text = workspace
		_placeholder_summary.text = FUTURE[workspace]
	for item in _workspace_buttons:
		_workspace_buttons[item].set_pressed_no_signal(item == workspace)


func _install_document(value: Artwork) -> void:
	document = value
	_show_workspace("Draw Artwork")
	_editor.show_document(document)


func _request(action: String) -> void:
	_editor.canvas.finish_gesture()
	match action:
		"new": _protect_changes(_new_artwork)
		"open": _protect_changes(_open_project_dialog)
		"open_any": _open_any_dialog()
		"import": _protect_changes(_import_dialog)
		"example": _protect_changes(func() -> void: _install_document(Demo.landscape()))
		"save": _save()
		"save_as": _save(true)
		"export": _export_dialog()
		"duplicate": _duplicate_drawing()


func _protect_changes(proceed: Callable, allow_discard := true) -> void:
	if document == null or not document.is_dirty():
		proceed.call()
		return
	_confirm_changes(document.title, _save.bind(false, proceed), proceed, allow_discard)


func _protect_character(proceed: Callable, allow_discard := true) -> void:
	_character.flush_name()
	if character == null or not character.dirty():
		proceed.call()
		return
	_confirm_changes(character.title(), _save_character.bind(false, proceed), proceed, allow_discard)


func _confirm_changes(title: String, save_action: Callable, proceed: Callable, allow_discard: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Save changes?"
	dialog.dialog_text = "“%s” has unsaved changes.\nSave your work before continuing?" % title.left(60)
	if not allow_discard:
		dialog.dialog_text = "Save “%s” first so you can keep the original and make a separate copy." % title.left(45)
	dialog.ok_button_text = "Save and continue"
	if allow_discard:
		dialog.add_button("Discard changes", true, "discard")
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		dialog.queue_free()
		save_action.call()
	)
	dialog.custom_action.connect(func(_action: StringName) -> void:
		dialog.hide()
		dialog.queue_free()
		proceed.call()
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _new_artwork() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Create artwork"
	dialog.dialog_hide_on_ok = false
	dialog.ok_button_text = "Create artwork"
	dialog.add_cancel_button("Cancel")
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 360
	content.add_theme_constant_override("separation", 8)
	dialog.add_child(content)
	content.add_child(UI.label("Choose a drawing size. A pixel is one small square.\nThe drawing starts with a clear background.", 14, UI.MUTED))
	var preset := OptionButton.new()
	for side in PRESETS:
		preset.add_item("%d × %d pixels" % [side, side])
	preset.add_item("Custom size")
	preset.select(1)
	content.add_child(preset)
	var dimensions := UI.row(content, 8)
	var width := LineEdit.new()
	var height := LineEdit.new()
	for input in [width, height]:
		input.text = "32"
		input.max_length = 5
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	width.placeholder_text = "Width"
	height.placeholder_text = "Height"
	dimensions.add_child(UI.label("Width"))
	dimensions.add_child(width)
	dimensions.add_child(UI.label("Height"))
	dimensions.add_child(height)
	dimensions.hide()
	var error := UI.label("", 13, UI.DANGER)
	content.add_child(error)
	preset.item_selected.connect(func(index: int) -> void:
		dimensions.visible = index == PRESETS.size()
		error.text = ""
		dialog.reset_size()
	)
	dialog.confirmed.connect(func() -> void:
		var size_value := Vector2i.ZERO
		if preset.selected < PRESETS.size():
			size_value = Vector2i.ONE * PRESETS[preset.selected]
		elif width.text.strip_edges().is_valid_int() and height.text.strip_edges().is_valid_int():
			size_value = Vector2i(int(width.text), int(height.text))
		if not Artwork.valid_size(size_value):
			error.text = "Use whole numbers from 1 to 1024 for width and height."
			return
		dialog.hide()
		dialog.queue_free()
		_install_document(Artwork.new(size_value))
	)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()


func _choose_file(heading: String, filter: String, mode: FileDialog.FileMode, handle: Callable, suggested := "") -> void:
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = mode
	picker.filters = filter.split("\n", false)
	picker.title = heading
	add_child(picker)
	if DirAccess.dir_exists_absolute(_folder):
		picker.current_dir = _folder
	if not suggested.is_empty():
		picker.current_file = suggested
	picker.file_selected.connect(func(file_path: String) -> void:
		_folder = file_path.get_base_dir()
		picker.hide()
		picker.queue_free()
		handle.call(file_path)
	)
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_clamped(Vector2i(770, 510))


func _open_project_dialog() -> void:
	_choose_file("Open an editable project", ART_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_drawing)


func _open_drawing(file_path: String) -> void:
	var result := Artwork.load_project(file_path)
	if result.has("error"):
		_report_problem("Could not open artwork", "The drawing could not be read. Choose a drawing saved by Pixel Art Studio or try an earlier copy.", result.error)
		return
	_install_document(result.document)
	_remember(file_path, document.title, "Drawing")
	_editor.set_notice("Opened the editable drawing with all its layers.")


func _open_any_dialog() -> void:
	_choose_file("Open saved work", ART_FILTER + "\n" + CHARACTER_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_saved_path)


func _open_saved_path(file_path: String) -> void:
	match file_path.get_extension().to_lower():
		PROJECT_EXTENSION: _protect_changes(_open_drawing.bind(file_path))
		CharacterProfile.EXTENSION: _protect_character(_open_character.bind(file_path))
		_: _report_problem("Could not open this file", "Choose a saved drawing or character. For a PNG picture, use Import a picture.")


func _import_dialog() -> void:
	_choose_file("Import a PNG image", PNG_FILTER, FileDialog.FILE_MODE_OPEN_FILE,
		func(file_path: String) -> void:
			var result := Artwork.read_local(file_path, 16 * 1024 * 1024)
			if result.has("error"):
				_report_problem("Could not import picture", "The picture could not be read. Make sure it is available on this computer and try again.", result.error)
				return
			var picture := Artwork.decode_png(result.bytes)
			if picture == null:
				_report_problem("Could not import picture", "Choose a PNG picture between 1 and 1,024 pixels wide and tall.")
				return
			var imported := Artwork.new(picture.get_size())
			imported.title = file_path.get_file().get_basename()
			imported.protected_path = file_path
			imported.layers[0] = Artwork.make_layer("Imported image", picture)
			_install_document(imported)
			_editor.set_notice("PNG imported. Save an editable project to keep your changes.")
	)


func _save(force_picker := false, proceed := Callable()) -> void:
	if document == null:
		_report_problem("No artwork to save", "Create or open artwork first.")
		return
	if not force_picker and not document.path.is_empty():
		_save_to(document.path, proceed)
		return
	_choose_file("Save editable artwork", ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		_save_to.bind(proceed), _file_stem(document.title) + "." + PROJECT_EXTENSION)


func _save_to(file_path: String, proceed: Callable) -> void:
	if file_path.get_extension().to_lower() != PROJECT_EXTENSION:
		_report_problem("Choose an editable drawing file", "Keep the suggested file ending so you can open and edit this drawing later.")
		return
	if _same_path(file_path, document.protected_path):
		_report_problem("Choose a different file name", "That file is the original drawing. Save the copy under a new name.")
		return
	var error := Artwork.write_local(file_path, document.serialize())
	if error != OK:
		_report_problem("Could not save artwork", "Choose a writable folder and check that the file is not open in another app.")
		return
	document.mark_saved(file_path)
	_remember(file_path, document.title, "Drawing")
	_editor.show_saved_status()
	if proceed.is_valid():
		proceed.call()


func _export_dialog() -> void:
	if document == null:
		_report_problem("No artwork to export", "Create or open artwork first.")
		return
	_write_finished_image("Export a transparent PNG", document.title, document.protected_path, document.composite,
		func() -> void: _editor.set_notice("Finished image saved with transparent areas preserved."))


func _file_stem(title: String) -> String:
	var base := title.validate_filename().strip_edges()
	return base if not base.is_empty() else "Untitled"


func _same_path(left: String, right: String) -> bool:
	if right.is_empty():
		return false
	left = left.replace("\\", "/").simplify_path()
	right = right.replace("\\", "/").simplify_path()
	return left.nocasecmp_to(right) == 0 if OS.get_name() == "Windows" else left == right


func _duplicate_drawing() -> void:
	if document == null:
		_report_problem("No drawing to duplicate", "Create or open a drawing first.")
		return
	_protect_changes(func() -> void:
		_install_document(document.copy_for_variation())
		_editor.set_notice("This copy can be saved under a new name.")
	, false)


func _install_character(profile: CharacterProfile, first_step := 0) -> void:
	character = profile
	_character.set_profile(profile, first_step)
	if _workspace != "Character Builder":
		_show_workspace("Character Builder")


func _request_character(action: String) -> void:
	_character.flush_name()
	match action:
		"new":
			_protect_character(func() -> void: _install_character(CharacterProfile.new()))
		"open":
			_protect_character(func() -> void:
				_choose_file("Open an editable character", CHARACTER_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _open_character)
			)
		"save": _save_character()
		"save_as": _save_character(true)
		"export":
			_write_finished_image("Save a finished character image", character.title(), "", _character.preview_image,
				func() -> void: _character.show_notice("Finished image saved. Your character choices are still here."))
		"duplicate":
			_protect_character(func() -> void: _install_character(character.copy_for_variation(), 5), false)
		"draw":
			_protect_changes(func() -> void:
				_install_document(character.to_artwork())
				_editor.set_notice("Drawing copy created. Your original is still in Character Builder.")
			)


func _open_character(file_path: String) -> void:
	var result := CharacterProfile.load_character(file_path)
	if result.has("error"):
		_report_problem("Could not open character", result.error)
		return
	_install_character(result.character)
	_remember(file_path, character.title(), "Character")


func _save_character(force_picker := false, proceed := Callable()) -> void:
	if character == null:
		_report_problem("No character to save", "Create a character first.")
		return
	if not force_picker and not character.path.is_empty():
		_save_character_to(character.path, proceed)
		return
	_choose_file("Save an editable character", CHARACTER_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		_save_character_to.bind(proceed), _file_stem(character.title()) + "." + CharacterProfile.EXTENSION)


func _save_character_to(file_path: String, proceed: Callable) -> void:
	if file_path.get_extension().to_lower() != CharacterProfile.EXTENSION:
		_report_problem("Choose an editable character file", "Keep the suggested file ending so you can change this character later.")
		return
	if _same_path(file_path, character.protected_path):
		_report_problem("Choose a different file name", "That file is the original character. Save this copy under a new name.")
		return
	var status := Artwork.write_local(file_path, character.serialize())
	if status != OK:
		_report_problem("Could not save character", "Choose a folder you can save to. If this file is open in another app, close it and try again.", error_string(status))
		return
	character.mark_saved(file_path)
	_character.refresh_preview()
	_remember(file_path, character.title(), "Character")
	if proceed.is_valid():
		proceed.call()


func _write_finished_image(heading: String, title: String, protected_path: String, render: Callable, done: Callable) -> void:
	_choose_file(heading, PNG_FILTER, FileDialog.FILE_MODE_SAVE_FILE,
		func(file_path: String) -> void:
			if file_path.get_extension().to_lower() != "png":
				_report_problem("Choose a PNG picture", "Keep the suggested PNG file ending for the finished picture.")
				return
			if _same_path(file_path, protected_path):
				_report_problem("Choose a different file name", "That is the original picture. Save the finished picture under a new name.")
				return
			var picture: Image = render.call()
			var error := Artwork.write_local(file_path, picture.save_png_to_buffer())
			if error != OK:
				_report_problem("Could not save finished image", "Choose a folder you can save to. If this file is open in another app, close it and try again.", error_string(error))
				return
			done.call()
	, _file_stem(title) + "-finished.png")


func _load_preferences() -> void:
	if preferences_path.is_empty():
		return
	var settings := ConfigFile.new()
	if settings.load(preferences_path) != OK:
		return
	_tips = settings.get_value("help", "tips", true) == true
	var recent: Variant = settings.get_value("files", "recent", [])
	if recent is Array:
		for entry in recent:
			if _recent.size() >= 5:
				break
			if entry is Dictionary and entry.get("path") is String and entry.get("title") is String and entry.get("kind") in ["Drawing", "Character"]:
				_recent.append(entry)


func _save_preferences() -> void:
	if preferences_path.is_empty():
		return
	var settings := ConfigFile.new()
	settings.set_value("help", "tips", _tips)
	settings.set_value("files", "recent", _recent)
	var status := Artwork.write_local(ProjectSettings.globalize_path(preferences_path), settings.encode_to_text().to_utf8_buffer())
	if status != OK:
		print_verbose("Could not save workspace preferences: " + error_string(status))


func _remember(file_path: String, title: String, kind: String) -> void:
	_recent = _recent.filter(func(entry: Dictionary) -> bool: return not _same_path(file_path, entry.path))
	_recent.push_front({"path": file_path, "title": title, "kind": kind})
	if _recent.size() > 5:
		_recent.pop_back()
	_refresh_recent()
	_save_preferences()


func _refresh_recent() -> void:
	for child in _recent_list.get_children():
		_recent_list.remove_child(child)
		child.queue_free()
	_recent_list.add_child(UI.label("Recently opened", 17, UI.TEXT, "heading"))
	if _recent.is_empty():
		_recent_list.add_child(UI.wrapped("Drawings and characters you open or save will appear here.", 13))
		return
	for entry in _recent:
		var button := UI.button("%s · %s" % [entry.title, entry.kind], "Open this %s." % entry.kind.to_lower(), _open_recent.bind(entry.path), "ghost", "file")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_recent_list.add_child(button)


func _open_recent(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		_recent = _recent.filter(func(entry: Dictionary) -> bool: return not _same_path(file_path, entry.path))
		_refresh_recent()
		_save_preferences()
		_report_problem("Could not find this file", "It may have moved. Choose Open saved work to look for it.")
		return
	_open_saved_path(file_path)


func _report_problem(heading: String, explanation: String, diagnostic := "") -> void:
	if not diagnostic.is_empty():
		print_verbose(diagnostic)
	var dialog := AcceptDialog.new()
	dialog.title = heading
	dialog.dialog_text = explanation
	var message := dialog.get_label()
	message.set_anchors_preset(Control.PRESET_TOP_LEFT)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 388
	message.size.x = 388
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(420, 132))


func _quick_start() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Quick start"
	dialog.ok_button_text = "Done"
	var sections := VBoxContainer.new()
	sections.custom_minimum_size.x = 450
	sections.add_theme_constant_override("separation", 6)
	dialog.add_child(sections)
	for item in [
		["Create a character", "Choose a starting look, then work through the pages.\nSave your choices or make a finished picture on the last page."],
		["Draw and choose colors", "Paint with Pencil. Use Eraser to clear. Fill colors a joined area.\nChoose from the color squares or pick a color from your drawing."],
		["Work in layers", "Layers are like clear sheets. Choose which sheet to draw on.\nUse the eye to show or hide any sheet."],
		["Move around your drawing", "Scroll to look closer. Hold Space and drag to move around.\nFit view centers the drawing. Grid shows the small squares."],
		["Save your work", "Save keeps the parts you can change. Saving a finished image\nmakes a separate picture you can share."],
	]:
		sections.add_child(UI.label(item[0], 16, UI.TEXT, "heading"))
		sections.add_child(UI.label(item[1], 14, UI.MUTED))
		UI.spacer(sections, 1, 2)
	var tips := CheckBox.new()
	tips.text = "Show extra guidance"
	tips.button_pressed = _tips
	tips.tooltip_text = "Show extra explanations beside drawing and character controls."
	tips.toggled.connect(_change_tips)
	sections.add_child(tips)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _change_tips(enabled: bool) -> void:
	_tips = enabled
	_editor.set_extra_tips(enabled)
	_character.set_extra_tips(enabled)
	_save_preferences()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_N: _workspace_action("new")
			KEY_O: _workspace_action("open" if _workspace != "Welcome" else "open_any")
			KEY_S: _workspace_action("save_as" if event.shift_pressed else "save")
			KEY_Z:
				if _workspace == "Draw Artwork":
					if event.shift_pressed:
						_editor.redo()
					else:
						_editor.undo()
				elif _workspace == "Character Builder":
					if event.shift_pressed:
						_character.redo()
					else:
						_character.undo()
			KEY_Y:
				if _workspace == "Draw Artwork":
					_editor.redo()
				elif _workspace == "Character Builder":
					_character.redo()
			_: return
		get_viewport().set_input_as_handled()
	elif _workspace == "Draw Artwork" and not event.alt_pressed:
		if _editor.select_tool_shortcut(event.keycode):
			get_viewport().set_input_as_handled()


func _workspace_action(action: String) -> void:
	if _workspace == "Character Builder":
		_request_character(action)
	else:
		_request(action)


func _close_studio() -> void:
	_protect_changes(func() -> void: _protect_character(get_tree().quit))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_editor.canvas.finish_gesture()
		_close_studio()
