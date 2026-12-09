extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Project = preload("res://src/animation_project.gd")
const Artwork = preload("res://src/artwork.gd")
const GamePreview = preload("res://src/game_art_preview.gd")
var studio: Control
var _title: Label
var _master: Control
var _list: ItemList
var _details: Label
var _actions: Control
var _matrix: GridContainer
var _matrix_scroll: ScrollContainer


func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var header := UI.row(self, 8)
	_title = UI.label("Character Production", 22, UI.TEXT, "heading")
	header.add_child(_title)
	UI.spacer(header)
	header.add_child(UI.button("Open character project", "Open a saved animation with its character and movements.", _open))
	header.add_child(UI.button("New character project", "Start a blank set of editable movements.", func() -> void: studio._animation.action("new"), "primary"))
	var layout := UI.row(self, 12)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	var art := UI.column(layout, 7)
	art.custom_minimum_size.x = 230
	_master = UI.column(art, 5)
	_details = UI.wrapped("", 13)
	art.add_child(_details)
	for item in [["Choose approved master", _choose_master.bind(false)], ["Approve a directional reference", _choose_master.bind(true)], ["Open master drawing copy", _open_master.bind(false)], ["Create master variation", _open_master.bind(true)]]:
		art.add_child(UI.button(item[0], "Work with the character's approved artwork in Draw Artwork.", item[1]))
	var main := UI.column(layout, 6)
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	main.add_child(UI.label("Movements and viewing directions", 17, UI.TEXT, "heading"))
	_list = ItemList.new()
	_list.select_mode = ItemList.SELECT_MULTI
	_list.custom_minimum_size.y = 120
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_list.item_activated.connect(func(_index: int) -> void: _act("timeline"))
	_list.multi_selected.connect(func(_index: int, _enabled: bool) -> void: _update_details())
	main.add_child(_list)
	var show_matrix := CheckButton.new()
	show_matrix.text = "Show movement and direction overview"
	main.add_child(show_matrix)
	_matrix_scroll = ScrollContainer.new()
	_matrix_scroll.custom_minimum_size.y = 115
	main.add_child(_matrix_scroll)
	_matrix = GridContainer.new()
	_matrix.add_theme_constant_override("h_separation", 8)
	_matrix_scroll.add_child(_matrix)
	_matrix_scroll.hide()
	show_matrix.toggled.connect(_matrix_scroll.set_visible)
	_actions = HFlowContainer.new()
	main.add_child(_actions)
	for pair in [["Create movement", "create"], ["Add blank movement", "new_sequence"], ["Preview finished art", "preview"], ["Open timeline", "timeline"], ["Repair a picture", "repair"], ["Duplicate movement", "duplicate_sequence"], ["Remove movement", "delete_sequence"], ["Expand common space", "expand"], ["Scale every movement", "scale"], ["Export selected", "selected_export"], ["Export all as sheet", "sheet_export"], ["Save project", "save"], ["Checklists", "checklists"], ["Reusable pieces", "pieces"]]:
		_actions.add_child(UI.button(pair[0], "Use this option with the selected character movement.", _act.bind(pair[1])))
	refresh()


func _project() -> Project:
	return studio._animation.view.project


func _open() -> void:
	studio._animation.protect(func() -> void:
		studio._choose_file("Open character production project", studio._animation.FILTER, FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
			studio._animation.open_file(path)
			studio._show_workspace("Character Production")
		)
	)


func refresh() -> void:
	if not is_node_ready():
		return
	var project := _project()
	for parent in [_master, _matrix]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	_list.clear()
	_title.text = project.name + " · Character Production" if project else "Character Production"
	_actions.visible = project != null
	if not project:
		_details.text = "Open a saved animation or start a blank project. Your master and movements will appear here."
		return
	for index in project.sequences.size():
		var movement: Dictionary = project.sequences[index]
		_list.add_item("%s · %s · %d enabled pictures" % [movement.name, movement.direction, Project.active_indices(movement.frames).size()])
	_list.select(project.active)
	var names: Array[String] = []
	for movement in project.sequences:
		if movement.name not in names:
			names.append(movement.name)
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
					_list.select(index)
					_act("timeline")
			))
	_update_details()


func _update_details() -> void:
	var project := _project()
	if not project:
		return
	var index := _selected()
	var movement := project.sequences[index]
	var direction: String = movement.direction
	for child in _master.get_children():
		_master.remove_child(child)
		child.queue_free()
	var caption := "Approved " + direction + " reference" if project.directional_masters.has(direction) else "Approved master"
	_master.add_child(UI.label(caption, 16, UI.TEXT, "heading"))
	var picture := project.master_picture(direction)
	if picture:
		_master.add_child(UI.art_preview(picture, Vector2(205, 180)))
	else:
		_master.add_child(UI.wrapped("Choose an editable drawing as the approved character.", 13))
	_details.text = "%d × %d pixels · %d movements\nGround row %d · Origin %d, %d" % [project.dimensions.x, project.dimensions.y, project.sequences.size(), project.guides.ground, project.guides.origin[0], project.guides.origin[1]]


func _selected() -> int:
	return _list.get_selected_items()[0] if not _list.get_selected_items().is_empty() else _project().active


func _choose_master(use_direction: bool) -> void:
	var project := _project()
	if not project:
		return
	var direction: String = project.sequences[_selected()].direction if use_direction else ""
	studio._choose_file("Choose approved editable artwork", studio.ART_FILTER, FileDialog.FILE_MODE_OPEN_FILE, studio._animation._assign_master.bind(project, direction))


func _open_master(variation: bool) -> void:
	var project := _project()
	if not project:
		return
	var direction: String = project.sequences[_selected()].direction
	var saved: Dictionary = project.directional_masters.get(direction, project.master)
	if saved.is_empty():
		return
	var source: String = studio.approved_sources.get(Project._checksum(saved.png), "")
	if not variation and FileAccess.file_exists(source):
		studio._open_saved_path(source)
		return
	var picture := project.master_picture(direction)
	if not picture:
		return
	studio._protect_changes(func() -> void:
		var opened := Artwork.load_project(source) if FileAccess.file_exists(source) else {}
		var drawing: Artwork = opened.get("document")
		if not drawing:
			drawing = Artwork.new(picture.get_size())
			drawing.layers[0] = Artwork.make_layer("Approved character artwork", picture)
		drawing.path = ""
		drawing.protected_path = source
		drawing.title = project.name + (" · variation" if variation else " · master copy")
		studio._install_document(drawing)
	)


func _act(action: String) -> void:
	var work = studio._animation
	var project := _project()
	if not project:
		return
	var index := _selected()
	if action == "selected_export":
		work.export_selected_movements(Array(_list.get_selected_items()))
		return
	project.select_sequence(index)
	work.view.changed()
	match action:
		"create": work._create_movement(project.sequence().direction)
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
