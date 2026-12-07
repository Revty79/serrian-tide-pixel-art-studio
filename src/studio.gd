extends Control

const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")
const Editor = preload("res://src/editor_view.gd")
const Character = preload("res://src/character_view.gd")

const PRESETS := [16, 32, 64, 128, 256, 512, 1024]
const PROJECT_EXTENSION := "pixelstudio"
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
var _editor: Editor
var _character: Character
var _welcome: ScrollContainer
var _placeholder: CenterContainer
var _placeholder_title: Label
var _placeholder_summary: Label
var _workspace_buttons: Dictionary = {}
var _workspace := ""
var _folder := ""


func _ready() -> void:
	theme = UI.make_theme()
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(980, 685)
	if DisplayServer.get_name() != "headless":
		DisplayServer.set_icon(UI.icon("brand").get_image())
	_folder = OS.get_user_data_dir().path_join("Artwork")
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		_folder = OS.get_user_data_dir()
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
	_character = Character.new()
	_character.name = "CharacterBuilder"
	content.add_child(_character)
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
	var menu := file_menu.get_popup()
	for option in ["New artwork", "Open project", "Import PNG", "Save project", "Save project as…", "Export PNG", "Open example project"]:
		menu.add_item(option)
	var actions := ["new", "open", "import", "save", "save_as", "export", "example"]
	menu.index_pressed.connect(func(index: int) -> void: _request(actions[index]))
	header.add_child(UI.button("Welcome", "Return to the welcome screen.", _show_workspace.bind("Welcome"), "ghost"))
	header.add_child(UI.button("Quick start", "Open the optional guide to drawing, saving, and exporting.", _quick_start))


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
	intro.add_child(UI.label("Welcome to\nPixel Art Studio", 44, UI.TEXT, "heading"))
	intro.add_child(UI.wrapped("Draw pixel by pixel, open a layered example, or assemble a fantasy character from interchangeable parts.", 17))
	UI.spacer(intro, 1, 5)
	var actions := UI.row(intro, 8)
	actions.add_child(UI.button("Create new artwork", "Start with a transparent canvas.", _request.bind("new"), "primary", "plus"))
	actions.add_child(UI.button("Open existing artwork", "Open a saved Pixel Art Studio project.", _request.bind("open"), "", "folder"))
	var import_button := UI.button("Import a PNG", "Open a PNG image without changing the original file.", _request.bind("import"), "ghost", "import")
	import_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro.add_child(import_button)
	UI.spacer(intro, 1, 9)
	var preview := UI.panel(UI.INSET, 9, UI.LINE)
	preview.custom_minimum_size.x = 420
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(preview)
	var example := UI.column(UI.margin(preview, 8, 8, 8, 8), 6)
	var art := UI.art_preview(Demo.landscape().composite(), Vector2(392, 288))
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	example.add_child(art)
	var footer := UI.row(UI.margin(example, 5, 0, 2, 0), 6)
	var caption := UI.column(footer, 0)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(UI.label("Moonrise at Alder Reach", 15, UI.TEXT, "heading"))
	caption.add_child(UI.label("Layered example · 96 × 64 px", 12, UI.MUTED))
	footer.add_child(UI.button("Open example", "Explore the five editable layers in this example.", _request.bind("example")))
	var cards := UI.row(welcome, 13)
	_welcome_card(cards, "Try the Character Builder", "Change hair, clothing, and equipment while the character updates in front of you.", "Experiment with a character", _show_workspace.bind("Character Builder"))
	_welcome_card(cards, "Learn the basics", "Get a short introduction to tools, layers, colors, and saving whenever you need it.", "Read the quick-start guide", _quick_start)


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
	_workspace = workspace
	if workspace == "Draw Artwork" and document == null:
		_install_document(Demo.landscape())
		return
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
		"import": _protect_changes(_import_dialog)
		"example": _protect_changes(func() -> void: _install_document(Demo.landscape()))
		"save": _save()
		"save_as": _save(true)
		"export": _export_dialog()


func _protect_changes(proceed: Callable) -> void:
	if document == null or not document.is_dirty():
		proceed.call()
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Save changes?"
	dialog.dialog_text = "“%s” has unsaved changes.\nSave your editable artwork before continuing?" % document.title
	dialog.ok_button_text = "Save and continue"
	dialog.add_button("Discard changes", true, "discard")
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		dialog.queue_free()
		_save(false, proceed)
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
	content.add_child(UI.label("Choose a starting size. The canvas starts transparent.", 14, UI.MUTED))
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
	picker.filters = PackedStringArray([filter])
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
	_choose_file("Open an editable project", "*.pixelstudio ; Pixel Art Studio project", FileDialog.FILE_MODE_OPEN_FILE,
		func(file_path: String) -> void:
			var result := Artwork.load_project(file_path)
			if result.has("error"):
				_report_problem("Could not open artwork", result.error)
				return
			_install_document(result.document)
			_editor.set_notice("Opened the editable project with all its layers.")
	)


func _import_dialog() -> void:
	_choose_file("Import a PNG image", "*.png ; PNG image", FileDialog.FILE_MODE_OPEN_FILE,
		func(file_path: String) -> void:
			var result := Artwork.read_local(file_path, 16 * 1024 * 1024)
			if result.has("error"):
				_report_problem("Could not import PNG", result.error)
				return
			var picture := Artwork.decode_png(result.bytes)
			if picture == null:
				_report_problem("Could not import PNG", "Choose a readable PNG with a width and height between 1 and 1024 pixels.")
				return
			var imported := Artwork.new(picture.get_size())
			imported.title = file_path.get_file().get_basename()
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
	_choose_file("Save editable artwork", "*.pixelstudio ; Pixel Art Studio project", FileDialog.FILE_MODE_SAVE_FILE,
		_save_to.bind(proceed), _file_stem() + "." + PROJECT_EXTENSION)


func _save_to(file_path: String, proceed: Callable) -> void:
	if file_path.get_extension().to_lower() != PROJECT_EXTENSION:
		_report_problem("Choose an editable project file", "Use the .pixelstudio file ending for editable projects.")
		return
	var error := Artwork.write_local(file_path, document.serialize())
	if error != OK:
		_report_problem("Could not save artwork", "Choose a writable folder and check that the file is not open in another app.")
		return
	document.mark_saved(file_path)
	_editor.show_saved_status()
	if proceed.is_valid():
		proceed.call()


func _export_dialog() -> void:
	if document == null:
		_report_problem("No artwork to export", "Create or open artwork first.")
		return
	_choose_file("Export a transparent PNG", "*.png ; PNG image", FileDialog.FILE_MODE_SAVE_FILE,
		func(file_path: String) -> void:
			if file_path.get_extension().to_lower() != "png":
				_report_problem("Choose a PNG file", "Use the .png file ending for the exported image.")
				return
			var error := Artwork.write_local(file_path, document.composite().save_png_to_buffer())
			if error != OK:
				_report_problem("Could not export PNG", "Choose a writable folder and check that the file is not open in another app.")
				return
			_editor.set_notice("PNG exported with transparent areas preserved.")
	, _file_stem() + "-export.png")


func _file_stem() -> String:
	var base := document.title.validate_filename().strip_edges()
	return base if not base.is_empty() else "Untitled"


func _report_problem(heading: String, explanation: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = heading
	dialog.dialog_text = explanation
	var message := dialog.get_label()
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
		["1. Start a drawing", "Create new artwork or open the example. Use Pencil to paint,\nEraser to clear pixels, and Bucket Fill to color a connected area."],
		["2. Pick a color", "Choose a palette square, click the active color for more choices,\nor use Color Picker on a painted pixel."],
		["3. Work in layers", "Layers are like transparent sheets. Select the sheet you want\nto draw on. Use the eye to hide or show it."],
		["4. Move around", "Scroll to zoom. Hold Space and drag to move the canvas.\nUse Fit to center it and Grid to show pixel outlines."],
		["5. Save and export", "Save keeps the editable layers. Export PNG saves a separate\nimage of the visible layers and preserves transparent areas."],
	]:
		sections.add_child(UI.label(item[0], 16, UI.TEXT, "heading"))
		sections.add_child(UI.label(item[1], 14, UI.MUTED))
		UI.spacer(sections, 1, 2)
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_N: _request("new")
			KEY_O: _request("open")
			KEY_S: _request("save_as" if event.shift_pressed else "save")
			KEY_Z:
				if _workspace == "Draw Artwork":
					if event.shift_pressed:
						_editor.redo()
					else:
						_editor.undo()
			KEY_Y:
				if _workspace == "Draw Artwork":
					_editor.redo()
			_: return
		get_viewport().set_input_as_handled()
	elif _workspace == "Draw Artwork" and not event.alt_pressed:
		if _editor.select_tool_shortcut(event.keycode):
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_editor.canvas.finish_gesture()
		_protect_changes(get_tree().quit)
