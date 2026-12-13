extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Project = preload("res://src/animation_project.gd")
const Artwork = preload("res://src/artwork.gd")
const Preparation = preload("res://src/character_preparation.gd")
const GamePreview = preload("res://src/game_art_preview.gd")
const PictureFiles = preload("res://src/assisted_art.gd")
const SOURCE_FILTER := "*.pixelstudio ; Editable artwork\n*.png,*.jpg,*.jpeg ; Pictures"

var studio: Control
var _title: Label
var _master: VBoxContainer
var _reference_actions: VBoxContainer
var _direction: OptionButton
var _list: ItemList
var _empty_movements: Label
var _capacity: Label
var _details: Label
var _actions: Control
var _matrix: GridContainer
var _matrix_scroll: ScrollContainer
var _last_project := 0
var _view := ""


func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var header := HFlowContainer.new()
	add_child(header)
	_title = UI.label("Character Production", 22, UI.TEXT, "heading")
	header.add_child(_title)
	header.add_child(UI.button("Open character project", "Open an editable character or animation project.", _open))
	header.add_child(UI.button("New character project", "Start with a drawing, a picture, or a blank project.", _new, "primary"))
	header.add_child(UI.button("Make this character movable", "Prepare a movable copy of the approved artwork.", _make_movable))
	var layout := UI.row(self, 12)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	var left := ScrollContainer.new()
	left.custom_minimum_size.x = 262
	left.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(left)
	var art := UI.column(left, 7)
	art.size_flags_horizontal = SIZE_EXPAND_FILL
	art.add_child(UI.label("Viewing direction", 14, UI.TEXT, "heading"))
	_direction = OptionButton.new()
	_direction.name = "CharacterViewingDirection"
	_direction.fit_to_longest_item = false
	_direction.item_selected.connect(func(index: int) -> void:
		_view = _direction.get_item_text(index)
		_update_details()
	)
	art.add_child(_direction)
	_master = UI.column(art, 5)
	_details = UI.wrapped("", 13)
	art.add_child(_details)
	_reference_actions = UI.column(art, 4)
	var main := UI.column(layout, 6)
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	main.add_child(UI.label("Movements", 17, UI.TEXT, "heading"))
	_empty_movements = UI.wrapped("Approve a character reference on the left. You can add viewing directions now and make movements when you are ready.", 13)
	main.add_child(_empty_movements)
	_capacity = UI.wrapped("", 12)
	main.add_child(_capacity)
	_list = ItemList.new()
	_list.select_mode = ItemList.SELECT_MULTI
	_list.custom_minimum_size.y = 105
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_list.item_activated.connect(func(_index: int) -> void: _act("timeline"))
	main.add_child(_list)
	var show_matrix := CheckButton.new()
	show_matrix.text = "Show movements by viewing direction"
	main.add_child(show_matrix)
	_matrix_scroll = ScrollContainer.new()
	_matrix_scroll.custom_minimum_size.y = 100
	main.add_child(_matrix_scroll)
	_matrix = GridContainer.new()
	_matrix.add_theme_constant_override("h_separation", 8)
	_matrix_scroll.add_child(_matrix)
	_matrix_scroll.hide()
	show_matrix.toggled.connect(_matrix_scroll.set_visible)
	_actions = HFlowContainer.new()
	main.add_child(_actions)
	for pair in [["Create movement with AI", "create"], ["Add blank movement", "new_sequence"], ["Preview finished art", "preview"], ["Open timeline", "timeline"], ["Rename or describe", "rename_sequence"], ["Repair a picture", "repair"], ["Duplicate movement", "duplicate_sequence"], ["Remove movement", "delete_sequence"], ["Expand common space", "expand"], ["Scale every movement", "scale"], ["Export selected", "selected_export"], ["Export all as sheet", "sheet_export"], ["Save project", "save"], ["Checklists", "checklists"], ["Reusable pieces", "pieces"]]:
		var button := UI.button(pair[0], "Use this option with the character project.", _act.bind(pair[1]))
		button.set_meta("action", pair[1])
		_actions.add_child(button)
	refresh()


func _project() -> Project:
	return studio._animation.view.project


func _make_movable() -> void:
	var project: Project = studio._animation.view.project
	if not project:
		studio._anatomy.open_picker()
		return
	var record: Dictionary = project.directional_masters.get(_view, project.master)
	var path := _source(record)
	if not path.is_empty() and FileAccess.file_exists(path):
		studio._anatomy.open_path(path, _view if project.directional_masters.has(_view) else "")
		return
	var picture := project.master_picture(_view)
	if picture:
		studio._anatomy.use_drawing(studio._anatomy._picture_drawing(picture, project.character_name), _view if project.directional_masters.has(_view) else "")
	else:
		studio._anatomy.open_picker()


func _open() -> void:
	studio._animation.protect(func() -> void:
		studio._choose_file("Open character production project", studio._animation.FILTER, FileDialog.FILE_MODE_OPEN_FILE,
			studio._animation.open_file.bind("Character Production"))
	)


func _new() -> void:
	var work = studio._animation
	var form: Dictionary = work._dialog("New character project", "Continue", 440)
	var starting: OptionButton = work._pick(form.body, "Start from", ["Current drawing", "Saved editable drawing or picture", "Empty project"])
	starting.set_item_disabled(0, studio.document == null)
	starting.select(0 if studio.document else 2)
	work._finish_form(form, func() -> void:
		var choice := starting.selected
		work.protect(func() -> void:
			match choice:
				0: _setup(null, studio.document)
				1: studio._choose_file("Choose the starting character artwork", SOURCE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _load_starting_art)
				_: _setup()
		)
	)


func _load_starting_art(path: String) -> void:
	var drawing := _load_art(path)
	if drawing:
		_setup(null, drawing)


func _load_art(path: String) -> Artwork:
	if path.get_extension().to_lower() == "pixelstudio":
		var loaded := Artwork.load_project(path)
		if loaded.has("document"):
			return loaded.document
	else:
		var loaded := PictureFiles.open_picture(path)
		if loaded.has("image"):
			var image: Image = loaded.image
			var drawing := Artwork.new(image.get_size())
			drawing.layers[0] = Artwork.make_layer("Imported character", image)
			drawing.title = path.get_file().get_basename()
			drawing.protected_path = path
			return drawing
	studio._animation._problem("Could not open the character artwork", "Choose a readable editable drawing or picture file.")
	return null


func _setup(project: Project = null, drawing: Artwork = null, initial := {}) -> void:
	var work = studio._animation
	var form: Dictionary = work._dialog("Character project settings", "Save settings" if project else "Start character project", 470)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(476, 465)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form.body.add_child(scroll)
	var fields := UI.column(scroll, 7)
	fields.size_flags_horizontal = SIZE_EXPAND_FILL
	var extent := project.dimensions if project else (drawing.dimensions if drawing else Vector2i(128, 128))
	var title: LineEdit = work._text(fields, "Project name", project.name if project else (drawing.title + " movements" if drawing else "New character project"), 100)
	var identity: LineEdit = work._text(fields, "Character name", project.character_name if project and not project.character_name.is_empty() else (drawing.title if drawing else "New character"), 100)
	identity.name = "CharacterProductionName"
	var sizes := UI.row(fields, 6)
	var width: SpinBox = work._number(sizes, "Width in pixels", 1, 4096, extent.x)
	var height: SpinBox = work._number(sizes, "Height in pixels", 1, 4096, extent.y)
	sizes.visible = project == null
	var values: Dictionary = project.preparation.merged(initial, true) if project else initial
	if project:
		var approved := project.master_picture()
		if approved:
			values = Preparation.measure(approved).merged(values, true)
		values.ground = initial.get("ground", project.guides.ground)
		values.origin = initial.get("origin", project.guides.origin)
	if drawing:
		var picture := drawing.composite()
		if picture:
			values = Preparation.measure(picture).merged(drawing.preparation, true)
	var views: LineEdit = work._text(fields, "Viewing directions (separate names with commas)", ", ".join(project.directions) if project else "Front, Right, Back, Left", 650)
	var sets := UI.row(fields, 5)
	for choice in [["One", ["Front"]], ["Four", Project.STARTERS], ["Eight", Project.EIGHT]]:
		sets.add_child(UI.button(choice[0], "Fill in common viewing directions.", func() -> void: views.text = ", ".join(choice[1])))
	var master_view: LineEdit = work._text(fields, "View shown by the primary reference", values.get("view", project.directions[0] if project else "Front"), 40)
	var approve := CheckBox.new()
	approve.text = "Approve the starting artwork as the primary reference"
	approve.visible = drawing != null
	approve.button_pressed = drawing != null
	fields.add_child(approve)
	fields.add_child(UI.wrapped("Set how this character fits in the picture. The origin is the point the game places, often between the feet.", 13))
	var axes := UI.row(fields, 5)
	var measures := UI.row(fields, 5)
	var ground: SpinBox = work._number(axes, "Ground row", 0, 4095, values.get("ground", extent.y - 1))
	var center: SpinBox = work._number(axes, "Center X", 0, 4095, values.get("center", extent.x / 2))
	var origin: Array = values.get("origin", [center.value, ground.value])
	var x: SpinBox = work._number(axes, "Origin X", 0, 4096, origin[0])
	var y: SpinBox = work._number(axes, "Origin Y", 0, 4096, origin[1])
	var standing: SpinBox = work._number(measures, "Standing height", 1, 4096, values.get("standing_height", extent.y))
	var standing_width: SpinBox = work._number(measures, "Standing width", 1, 4096, values.get("standing_width", extent.x))
	var padding: SpinBox = work._number(measures, "Clear margin", 0, 256, values.get("margin", 0))
	var display: LineEdit = work._text(fields, "Intended size in a game (optional)", values.get("display", ""), 100)
	var choices := {}
	for item in [["align", "Use the center and ground to align pictures", true], ["trim", "Ignore clear space around the edges when fitting", true],
			["ignore_noise", "Ignore isolated dots when measuring", false], ["remove_specks", "Remove isolated dots in finished copies", false],
			["reference_palette", "Use reference colors when reducing the number of colors", false], ["pixel_art", "Preserve pixel-art edges", true]]:
		var check := CheckBox.new()
		check.text = item[1]
		check.button_pressed = values.get(item[0], item[2])
		fields.add_child(check)
		choices[item[0]] = check
	var scale: OptionButton = work._pick(fields, "Preferred movement scale", ["Choose based on the movement", "Fit inside drawing space", "Match reference height", "Match reference width", "Keep the size of the returned pixels"])
	var saved_scale: int = values.get("scale_mode", -1)
	scale.select(saved_scale + 1 if saved_scale < 4 else 0)
	fields.add_child(UI.wrapped("Optional artistic details apply to future views and movements. Review each request before sending.", 13))
	var source_request: String = values.get("source_request", "")
	for entry in studio._assisted.store.results:
		if not source_request.is_empty() and entry.id == source_request and not str(entry.get("instructions", "")).is_empty():
			fields.add_child(UI.button("Read the source request", "Review the original wording and copy reusable character details into the fields below.",
				studio._assisted._dialogs.read_instructions.bind("Request that produced this artwork", entry.instructions, form.dialog)))
			break
	var artistic := {}
	for key in Preparation.ARTISTIC_FIELDS:
		artistic[key] = work._text(fields, Preparation.ARTISTIC_FIELDS[key], str(values.get(key, "")), 500)
	var background: LineEdit = work._text(fields, "Background preference (optional)", values.get("background", ""), 500)
	work._finish_form(form, func() -> void:
		var configured := project if project else Project.new(Vector2i(int(width.value), int(height.value)))
		if not project:
			configured.begin_character(title.text, identity.text)
		var directions: Array[String] = []
		directions.assign(Array(views.text.split(",", false)))
		var settings := {"ground": int(ground.value), "center": int(center.value), "origin": [int(x.value), int(y.value)], "standing_height": int(standing.value),
			"standing_width": int(standing_width.value), "margin": int(padding.value), "display": display.text, "view": master_view.text, "background": background.text,
			"source_request": source_request}
		if scale.selected > 0:
			settings.scale_mode = scale.selected - 1
		for key in choices:
			settings[key] = choices[key].button_pressed
		for key in artistic:
			settings[key] = artistic[key].text
		if title.text.strip_edges().is_empty() or identity.text.strip_edges().is_empty() or not configured.set_directions(directions) or not configured.set_character_details(title.text, identity.text, settings):
			work._problem("Check the character settings", "Enter names for the project and character, and one to sixteen viewing directions.")
			return
		if not project:
			work._show_project(configured, [], "Character Production")
			if approve.button_pressed:
				work._approve_drawing(drawing, configured, "", drawing.path, false)
		else:
			work._change(true)
	)


func refresh() -> void:
	if not is_node_ready():
		return
	var project := _project()
	var selected := _selected_ids()
	var id := project.get_instance_id() if project else 0
	if id != _last_project:
		_view = ""
		selected.clear()
		_last_project = id
	for parent in [_master, _matrix, _reference_actions]:
		_clear(parent)
	_list.clear()
	_direction.clear()
	_title.text = project.name + " · Character Production" if project else "Character Production"
	_actions.visible = project != null
	_empty_movements.visible = project == null or project.movement_indices().is_empty()
	_direction.visible = project != null
	_capacity.visible = project != null
	if not project:
		_details.text = "Open a project or start with a drawing, a picture, or a blank character."
		return
	if _view not in project.directions:
		_view = project.sequence().direction
	for direction in project.directions:
		_direction.add_item(direction)
	_direction.select(project.directions.find(_view))
	var names: Array[String] = []
	var picture_count := 0
	for index in project.movement_indices():
		var movement: Dictionary = project.sequences[index]
		picture_count += movement.frames.size()
		_list.add_item("%s · %s · %d enabled pictures" % [movement.name, movement.direction, Project.active_indices(movement.frames).size()])
		_list.set_item_metadata(_list.item_count - 1, {"index": index, "id": movement.id})
		if movement.id in selected or (selected.is_empty() and index == project.active):
			_list.select(_list.item_count - 1, false)
		if movement.name not in names:
			names.append(movement.name)
	_capacity.text = "%d of %d movements · %d of %d pictures" % [project.movement_indices().size(), Project.MAX_SEQUENCES, picture_count, Project.MAX_TOTAL_FRAMES]
	_capacity.tooltip_text = "Artwork in a project can use up to 128 MB of compressed storage. Detailed or multilayer pictures may reach that limit sooner."
	_matrix.columns = project.directions.size() + 1
	_matrix.add_child(UI.label("Movement", 13, UI.MUTED))
	for direction in project.directions:
		_matrix.add_child(UI.label(direction, 13, UI.MUTED))
	for movement_name in names:
		_matrix.add_child(UI.label(movement_name, 13))
		for direction in project.directions:
			var index := project.sequences.find_custom(func(movement: Dictionary) -> bool: return movement.name == movement_name and movement.direction == direction)
			_matrix.add_child(UI.button("Open" if index >= 0 else "Create", movement_name + " · " + direction, func() -> void:
				if index < 0:
					studio._animation._create_movement(direction, movement_name)
				else:
					project.select_sequence(index)
					studio._animation.view.changed()
					studio._show_workspace("Animation Studio")
			))
	for button in _actions.get_children():
		button.disabled = names.is_empty() and button.get_meta("action") not in ["create", "new_sequence", "save", "checklists", "pieces", "expand"]
	_update_details()


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _update_details() -> void:
	var project := _project()
	if not project:
		return
	_clear(_master)
	_clear(_reference_actions)
	var has_direction := project.directional_masters.has(_view)
	var primary_view: String = project.preparation.get("view", project.directions[0])
	var selected: Dictionary = project.directional_masters.get(_view, project.master)
	var picture := project.master_picture(_view)
	_master.add_child(UI.label("Approved " + _view + " reference" if has_direction else "Primary reference · " + primary_view, 15, UI.TEXT, "heading"))
	if picture:
		_master.add_child(UI.art_preview(picture, Vector2(213, 145)))
		_master.add_child(UI.wrapped("%s · %d × %d pixels\n%s" % [selected.name, picture.get_width(), picture.get_height(),
			"Linked editable source" if _source(selected).get_extension() == "pixelstudio" and FileAccess.file_exists(_source(selected)) else "Saved picture inside this project"], 12))
	if not has_direction and _view != primary_view:
		_master.add_child(UI.wrapped("There is no approved " + _view + " reference. A request will have to reconstruct this view from the primary picture.", 13))
	var count := project.sequences.filter(func(item: Dictionary) -> bool: return not Project.is_placeholder(item) and item.direction == _view).size()
	_details.text = "%d × %d pixels · %d in this view\nGround row %d · Origin %d, %d" % [project.dimensions.x, project.dimensions.y, count, project.guides.ground, project.guides.origin[0], project.guides.origin[1]]
	for item in [["Create a " + _view + " reference with AI", studio._animation._create_directional.bind(_view), not project.master.is_empty()],
			["Approve a " + _view + " reference", _choose_master.bind(true), true], ["Choose primary reference", _choose_master.bind(false), true], ["Character settings", _setup.bind(project), true],
			["Finish an imported " + _view + " picture", _finish_picture.bind(_view), true],
			["Create movement using primary reference", studio._animation._create_movement.bind(_view, "", true), has_direction and not project.master.is_empty()],
			["Open master drawing copy", _open_master.bind(false), picture != null], ["Create reference variation", _open_master.bind(true), picture != null],
			["Edit linked original drawing", _open_original, FileAccess.file_exists(_source(selected)) and _source(selected).get_extension() == "pixelstudio"],
			["Remove " + _view + " reference", _remove_reference, has_direction]]:
		if item[2]:
			_reference_actions.add_child(UI.button(item[0], "Work with the approved character artwork for this project.", item[1]))


func _source(reference: Dictionary) -> String:
	return studio.approved_sources.get(Project._checksum(reference.png), "") if not reference.is_empty() else ""


func _selected_ids() -> Array[String]:
	var ids: Array[String] = []
	for index in _list.get_selected_items():
		ids.append(_list.get_item_metadata(index).id)
	return ids


func _choose_master(use_direction: bool) -> void:
	var project := _project()
	var direction := _view if use_direction else ""
	studio._choose_file("Choose artwork to approve", SOURCE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, studio._animation._assign_master.bind(project, direction))


func _finish_picture(direction: String) -> void:
	studio._choose_file("Choose a picture to finish", "*.png,*.jpg,*.jpeg ; Pictures", FileDialog.FILE_MODE_OPEN_FILE,
		studio._animation._finish_directional_file.bind(direction))


func _open_original() -> void:
	var project := _project()
	var source := _source(project.directional_masters.get(_view, project.master))
	studio._animation._confirm("Edit the original drawing?", "Changes saved to the original leave the approved picture in this project as it is. Approve the new drawing to update it.", studio._open_saved_path.bind(source))


func _remove_reference() -> void:
	var project := _project()
	var direction := _view
	studio._animation._confirm("Remove the approved " + direction + " reference?", "The primary reference, linked drawing, and existing movements stay in place. You can undo this change.", func() -> void:
		if project == _project():
			studio._animation._change(project.remove_directional_reference(direction))
	)


func _open_master(variation: bool) -> void:
	var project := _project()
	var saved: Dictionary = project.directional_masters.get(_view, project.master)
	var source := _source(saved)
	var picture := project.master_picture(_view)
	if not picture:
		return
	studio._protect_changes(func() -> void:
		var opened := Artwork.load_project(source) if source.get_extension() == "pixelstudio" and FileAccess.file_exists(source) else {}
		var drawing: Artwork = opened.get("document")
		if not drawing or drawing.composite().get_data() != picture.get_data():
			drawing = Artwork.new(picture.get_size())
			drawing.layers[0] = Artwork.make_layer("Approved character picture", picture)
		drawing.preparation = drawing.preparation.merged(saved.get("preparation", {}), true)
		drawing.path = ""
		drawing.protected_path = source
		drawing.set_meta("protect_approved", true)
		drawing.title = saved.name + (" · variation" if variation else " · reference copy")
		studio._install_document(drawing)
	)


func _act(action: String) -> void:
	var work = studio._animation
	var project := _project()
	if not project:
		return
	var indices := []
	for row in _list.get_selected_items():
		indices.append(_list.get_item_metadata(row).index)
	if action == "selected_export":
		work.export_selected_movements(indices)
		return
	if not indices.is_empty() and project.active != indices[0]:
		project.select_sequence(indices[0])
		work.view.changed()
	match action:
		"create": work._create_movement(_view)
		"new_sequence": work._sequence_dialog(action, _view)
		"preview": GamePreview.open(studio, project, studio._choose_assisted_picture)
		"timeline": studio._show_workspace("Animation Studio")
		"repair":
			studio._show_workspace("Animation Studio")
			work.action("repair_picture")
		"expand": work._common_canvas()
		"scale": work._common_scale()
		"checklists": studio._checklists()
		"pieces": studio._components_browse()
		_: work.action(action)
