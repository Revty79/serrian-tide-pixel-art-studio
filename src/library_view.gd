extends VBoxContainer

signal requested(action: String)
signal filtered
signal page_changed
signal selected
const UI = preload("res://src/studio_style.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Details = preload("res://src/component_details.gd")
const Files = preload("res://src/library_files.gd")
const PAGE := 30
const SORT := ["name", "recent", "modified", "added", "pixels"]

var catalog: Catalog
var scope := ""
var project := ""
var advanced := {}
var page := 0
var rows: Array[Dictionary] = []
var focus_id := ""
var focus_ids := {}
var project_list: OptionButton
var collection_list: OptionButton
var search: LineEdit
var filter_mode: OptionButton
var sorting: OptionButton
var grid: ItemList
var preview: TextureRect
var detail: Label
var heading: Label
var notice: Label
var page_label: Label
var progress: ProgressBar
var piece_picker := false
var use_piece: Button
var leave_picker: Button
var cancel: Button
var summary: Label
var cover: TextureRect
var _timer: Timer
var _previous: Button
var _next: Button
var _project_ids: Array = []
var _collection_ids: Array = []


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var banner := UI.row(self, 7)
	cover = TextureRect.new()
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cover.custom_minimum_size = Vector2(57, 48)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.hide()
	banner.add_child(cover)
	var title := UI.column(banner, 1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(UI.label("Artwork Library", 27, UI.TEXT, "heading"))
	summary = UI.wrapped("Find, organize, and export the editable artwork you have saved.", 13)
	title.add_child(summary)
	banner.add_child(_button("Add artwork", "Link saved drawings, animations, or pictures.", "add"))
	banner.add_child(_button("Export selected…", "Preview the finished files and choose what to export.", "export", "primary"))
	_make_menu(banner, "Move & back up", [
		["Make a portable copy", "pack"], ["Import artwork package", "import"], ["Back up this library", "backup"],
		["Restore a backup", "restore"], ["Storage and cleanup", "storage"], ["Choose library folder", "library_folder"],
	])
	var body := UI.row(self, 9)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sidebar(body)
	_browser(body)
	_inspector(body)
	var status := UI.row(self, 7)
	notice = UI.wrapped("", 13, UI.ACCENT)
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(notice)
	progress = ProgressBar.new()
	progress.custom_minimum_size.x = 120
	progress.show_percentage = false
	progress.hide()
	status.add_child(progress)
	cancel = _button("Cancel", "Finish the current write and leave completed files available.", "cancel")
	cancel.hide()
	status.add_child(cancel)
	_timer = Timer.new()
	_timer.wait_time = 0.14
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_filter)


func _sidebar(body: Node) -> void:
	var panel := UI.panel(UI.PANEL, 8, UI.LINE)
	panel.custom_minimum_size.x = 215
	body.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := UI.margin(scroll, 9, 9, 9, 9)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := UI.column(margin, 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UI.label("Organize", 17, UI.TEXT, "heading"))
	column.add_child(UI.label("Project", 13, UI.MUTED))
	project_list = OptionButton.new()
	project_list.name = "LibraryProject"
	project_list.fit_to_longest_item = false
	column.add_child(project_list)
	project_list.item_selected.connect(func(index: int) -> void:
		project = _project_ids[index]
		scope = ""
		update_groups()
		_filter()
	)
	column.add_child(_button("New project", "Start a named project for related artwork.", "project"))
	column.add_child(_button("Project preferences", "Set optional colors, viewing notes, standards, or a cover.", "project_edit"))
	column.add_child(UI.label("Collection", 13, UI.MUTED))
	collection_list = OptionButton.new()
	collection_list.name = "LibraryCollection"
	collection_list.fit_to_longest_item = false
	column.add_child(collection_list)
	collection_list.item_selected.connect(func(index: int) -> void:
		scope = _collection_ids[index]
		_filter()
	)
	column.add_child(_button("New collection", "Organize a group of artwork within or outside a project.", "collection"))
	_make_menu(column, "Collection actions", [
		["Rename collection", "collection_edit"], ["Make a nested collection", "nested"], ["Duplicate arrangement", "collection_copy"],
		["Move collection earlier", "collection_up"], ["Move collection later", "collection_down"],
		["Add selected artwork here", "group_add"], ["Remove selected artwork from this group", "group_remove"],
	])
	column.add_child(_button("Browse reusable pieces", "Open the placement library with attachment and fitting tools.", "legacy"))
	column.add_child(_button("Add a folder of artwork", "Find supported artwork files in a folder without moving them.", "add_folder"))


func _browser(body: Node) -> void:
	var middle := UI.column(body, 6)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := UI.row(middle, 5)
	search = LineEdit.new()
	search.name = "FindArtwork"
	search.placeholder_text = "Find artwork by name, tag, or description"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	bar.add_child(search)
	search.text_changed.connect(func(_value: String) -> void: _timer.start())
	var filters := UI.row(middle, 5)
	filter_mode = OptionButton.new()
	for name in ["All artwork", "Favorites", "Recently used", "Archived"]:
		filter_mode.add_item(name)
	filters.add_child(filter_mode)
	filter_mode.item_selected.connect(func(_index: int) -> void: _filter())
	sorting = OptionButton.new()
	for name in ["Name", "Recently opened", "Recently changed", "Date added", "Largest"]:
		sorting.add_item(name)
	filters.add_child(sorting)
	sorting.item_selected.connect(func(_index: int) -> void: _filter())
	filters.add_child(_button("Filters…", "Narrow by type, category, view, size, use, source, or date.", "filters"))
	grid = ItemList.new()
	grid.name = "ArtworkGrid"
	grid.select_mode = ItemList.SELECT_MULTI
	grid.icon_mode = ItemList.ICON_MODE_TOP
	grid.fixed_icon_size = Vector2i(72, 66)
	grid.fixed_column_width = 116
	grid.max_columns = 0
	grid.max_text_lines = 2
	grid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(grid)
	grid.multi_selected.connect(func(index: int, added: bool) -> void:
		var id: String = grid.get_item_metadata(index)
		if added:
			focus_id = id
			focus_ids[id] = true
		else:
			focus_ids.erase(id)
			if focus_id == id:
				focus_id = focus_ids.keys().back() if not focus_ids.is_empty() else ""
		selected.emit()
	)
	grid.item_activated.connect(func(index: int) -> void:
		focus_id = grid.get_item_metadata(index)
		requested.emit("open")
	)
	var pages := UI.row(middle, 6)
	_previous = UI.button("Previous", "Browse the previous page of artwork.", _shift.bind(-1))
	pages.add_child(_previous)
	page_label = UI.label("", 13, UI.MUTED)
	page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pages.add_child(page_label)
	_next = UI.button("Next", "Browse the next page of artwork.", _shift.bind(1))
	pages.add_child(_next)


func _inspector(body: Node) -> void:
	var panel := UI.panel(UI.PANEL, 8, UI.LINE)
	panel.custom_minimum_size.x = 239
	body.add_child(panel)
	var scrolling := ScrollContainer.new()
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scrolling)
	var margin := UI.margin(scrolling, 9, 9, 9, 9)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := UI.column(margin, 7)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading = UI.wrapped("Choose artwork", 16, UI.TEXT)
	column.add_child(heading)
	preview = TextureRect.new()
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.y = 122
	column.add_child(preview)
	detail = UI.wrapped("Add files from this computer, or save artwork from any studio to find it here.", 13)
	column.add_child(detail)
	use_piece = _button("Use this reusable piece", "Preview an independent copy in your workspace.", "place_piece", "primary")
	column.add_child(use_piece)
	leave_picker = _button("Back to Reusable artwork", "Return to the reusable artwork shelf.", "leave_picker")
	column.add_child(leave_picker)
	column.add_child(_button("Open artwork", "Open the saved editable item in its workspace.", "open", "primary"))
	column.add_child(_button("Make this character movable", "Prepare a separate rigged copy of the selected artwork.", "make_movable"))
	column.add_child(_button("Compare selected", "Compare details, color, and proportions across pictures.", "compare"))
	_make_menu(column, "Artwork actions", [
		["Name, tags and details", "details"], ["Add to another group", "add_to"], ["Mark or unmark favorite", "favorite"],
		["Archive or restore", "archive"], ["Make a separate variation", "variation"], ["Keep a named revision", "revision"], ["Review previous revisions", "history"],
		["Use this artwork as a reference", "reference"], ["Locate a moved file", "locate"], ["Add this drawing as reusable artwork", "reuse"],
		["Turn artwork into an animated sprite", "sprite"], ["Project checklist", "checklist"],
	])


func _button(caption: String, tip: String, action: String, style := "") -> Button:
	var button := UI.button(caption, tip, func() -> void: requested.emit(action), style)
	button.name = "Library_" + action
	return button


func _make_menu(parent: Node, caption: String, actions: Array) -> void:
	var button := MenuButton.new()
	button.text = caption
	var menu := button.get_popup()
	for row in actions:
		menu.add_item(row[0])
	menu.index_pressed.connect(func(index: int) -> void: requested.emit(actions[index][1]))
	parent.add_child(button)


func options() -> Dictionary:
	var data := advanced.duplicate()
	data.pieces = piece_picker
	data.merge({"words": search.text, "project": project, "collection": scope, "sort": SORT[sorting.selected], "favorite": filter_mode.selected == 1,
		"recent": filter_mode.selected == 2, "archived": filter_mode.selected == 3}, true)
	return data


func _filter() -> void:
	page = 0
	focus_id = ""
	focus_ids.clear()
	filtered.emit()


func _shift(by: int) -> void:
	page = clampi(page + by, 0, maxi(0, ceili(float(rows.size()) / PAGE) - 1))
	page_changed.emit()


func update_groups() -> void:
	project_list.clear()
	_project_ids = [""]
	project_list.add_item("All projects")
	for row in catalog.projects:
		project_list.add_item(row.name)
		_project_ids.append(row.id)
	project_list.select(maxi(0, _project_ids.find(project)))
	collection_list.clear()
	_collection_ids = [""]
	collection_list.add_item("All artwork in view")
	for row in catalog.collections:
		if not project.is_empty() and row.project != project:
			continue
		var prefix := ""
		var parent: String = row.parent
		var depth := 0
		while not parent.is_empty() and depth < 8:
			prefix += "  "
			parent = catalog.group(parent, false).get("parent", "")
			depth += 1
		collection_list.add_item(prefix + str(row.name))
		_collection_ids.append(row.id)
	collection_list.select(maxi(0, _collection_ids.find(scope)))
	var project_row := catalog.group(project, true)
	var selected_name := str(project_row.get("name", "All artwork"))
	var description := str(project_row.get("description", ""))
	summary.text = "%s · %s" % [selected_name, description] if not description.is_empty() else selected_name + " · find, organize, and export your artwork."


func visible_rows() -> Array:
	return rows.slice(page * PAGE, (page + 1) * PAGE)


func draw_page(thumbs: Dictionary = {}) -> void:
	var cover_id: String = catalog.group(project, true).get("cover", "")
	cover.texture = thumbs.get(cover_id)
	cover.visible = cover.texture != null
	grid.clear()
	for row in visible_rows():
		var image: Texture2D = thumbs.get(row.id)
		var index := grid.add_item(("★ " if row.favorite else "") + _caption(row.name), image)
		grid.set_item_metadata(index, row.id)
		grid.set_item_tooltip(index, "%s · %s" % [row.name, row.type])
		if row.id in focus_ids:
			grid.select(index, false)
	var pages := maxi(1, ceili(float(rows.size()) / PAGE))
	page_label.text = "%d artworks · Page %d of %d" % [rows.size(), page + 1, pages]
	_previous.disabled = page == 0
	_next.disabled = page + 1 >= pages


func _caption(label: String) -> String:
	if label.length() <= 18:
		return label
	var words := label.split(" ", false)
	var lines := ["", ""]
	var width := 16
	var line := 0
	for word in words:
		var next: String = word if lines[line].is_empty() else lines[line] + " " + word
		if next.length() > width:
			if line == 1:
				lines[1] = (lines[1] if not lines[1].is_empty() else word).left(width - 1) + "…"
				break
			if lines[0].is_empty():
				lines[0] = word.left(width - 1) + "…"
				break
			line = 1
			lines[1] = word
		else:
			lines[line] = next
	return "\n".join(lines).strip_edges()


func update_detail(row: Dictionary, picture: Texture2D) -> void:
	use_piece.visible = piece_picker and Files.is_reusable(row)
	leave_picker.visible = piece_picker
	preview.texture = picture
	if row.is_empty():
		heading.text = "Choose artwork"
		detail.text = "Try another search or add saved artwork from this computer." if rows.is_empty() else "Select one piece to see its details. Select several to compare or export together."
		return
	heading.text = row.name
	var size := Details.pair(row.size)
	var lines := PackedStringArray([str(row.type)])
	if size.x > 0 and size.y > 0:
		lines.append("%d × %d pixels" % [size.x, size.y])
	if int(row.get("layers", 0)) > 0:
		lines.append("%s editable layers" % row.layers)
	if int(row.get("frames", 0)) > 0:
		lines.append("%s animation pictures" % row.frames)
		for movement in row.movements.slice(0, 6):
			lines.append("%s · %s" % [movement.name, movement.direction])
	if int(row.get("tiles", 0)) or int(row.get("sections", 0)):
		lines.append("%d tiles · %d sections" % [row.get("tiles", 0), row.get("sections", 0)])
	for field in ["description", "category", "use", "source", "viewpoint"]:
		if not str(row.get(field, "")).is_empty():
			lines.append(row[field])
	if not row.tags.is_empty():
		lines.append(" · ".join(row.tags))
	if not row.physical.is_empty():
		lines.append("Intended size %s × %s %s" % [row.physical.width, row.physical.height, row.physical.unit])
	if not row.points.is_empty():
		var labels := PackedStringArray()
		for point in row.points:
			labels.append(point.name)
		lines.append("Connections · " + ", ".join(labels))
	if int(row.get("relationship_count", 0)) > 0:
		lines.append("%d placed pieces" % row.relationship_count)
	lines.append("Added " + _date(int(row.added)) + " · Edited " + _date(int(row.modified)))
	lines.append("%d named revisions · %d recorded exports" % [row.revisions.size(), row.exports.size()])
	if row.revision > 0:
		lines.append("Source revision %d" % row.revision)
	if not row.exports.is_empty():
		var latest: Dictionary = row.exports[0]
		lines.append("Last export · " + str(latest.files[0]).get_file())
	if not FileAccess.file_exists(row.path):
		lines.append("Saved file missing. Use Locate a moved file.")
	detail.text = "\n".join(lines)


static func _date(value: int) -> String:
	var offset := Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system()) - int(Time.get_unix_time_from_system())
	return Time.get_date_string_from_unix_time(value + offset) if value > 0 else "unknown"


func status(message: String, error := false) -> void:
	notice.text = message
	notice.add_theme_color_override("font_color", UI.DANGER if error else UI.ACCENT)


func busy(value: bool, completed := 0, total := 0) -> void:
	progress.visible = value
	cancel.visible = value
	progress.max_value = maxi(1, total)
	progress.value = completed
