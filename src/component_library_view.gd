extends VBoxContainer

signal requested(action: String, id: String)

const Library = preload("res://src/component_library.gd")
const Details = preload("res://src/component_details.gd")
const UI = preload("res://src/studio_style.gd")
const Preview = preload("res://src/placement_preview.gd")
const PAGE_SIZE := 35

var library: Library
var fit := {}
var purpose := ""
var _entries: Array[Dictionary] = []
var _page := 0
var _id := ""
var _name: LineEdit
var _category: OptionButton
var _collection: OptionButton
var _scope: OptionButton
var _grid: ItemList
var _page_label: Label
var _preview: Preview
var _title: Label
var _detail: Label
var _help: Label
var _buttons := {}


func _ready() -> void:
	add_child(UI.button("Browse folders and place artwork", "Find a saved piece by its picture.", func() -> void: requested.emit("visual", "")))
	add_child(UI.button("Search the full Artwork Library", "Find reusable pieces in larger libraries, then bring a copy back here.", func() -> void: requested.emit("catalog", "")))
	var top := UI.panel(UI.HEADER)
	add_child(top)
	var heading := UI.column(UI.margin(top, 12, 8, 12, 8), 3)
	var header := UI.row(heading, 6)
	header.add_child(UI.label("Reusable artwork", 21, UI.TEXT, "heading"))
	UI.spacer(header)
	for item in [["Draw a new piece", "new"], ["Import a picture", "picture"], ["Create with AI", "ai"], ["Import reusable artwork", "import"]]:
		header.add_child(UI.button(item[0], "Start with your own artwork.", _send.bind(item[1])))
	_help = UI.wrapped("Save your own pictures here so you can reuse them in any drawing.", 13)
	heading.add_child(_help)
	var body := UI.row(self, 9)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UI.column(body, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var filter := UI.row(left, 5)
	_name = LineEdit.new()
	_name.name = "LibrarySearch"
	_name.placeholder_text = "Search names and tags"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(_value: String) -> void: _new_search())
	filter.add_child(_name)
	_category = _picker(filter, ["All categories"])
	_collection = _picker(filter, ["All collections"])
	_scope = _picker(filter, ["All artwork", "Favorites", "Recently used"])
	_grid = ItemList.new()
	_grid.name = "LibraryArtwork"
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.max_columns = 0
	_grid.fixed_column_width = 133
	_grid.icon_mode = ItemList.ICON_MODE_TOP
	_grid.fixed_icon_size = Vector2i(84, 84)
	_grid.max_text_lines = 2
	_grid.texture_filter = TEXTURE_FILTER_NEAREST
	_grid.item_selected.connect(_choose)
	_grid.item_activated.connect(func(_index: int) -> void: _send(purpose if purpose in ["body", "test_object", "sprite"] else "place"))
	left.add_child(_grid)
	var pager := UI.row(left, 6)
	pager.add_child(UI.button("Previous", "See the previous set of pieces.", _turn.bind(-1)))
	_page_label = UI.label("", 13, UI.MUTED)
	pager.add_child(_page_label)
	pager.add_child(UI.button("Next", "See the next set of pieces.", _turn.bind(1)))
	var side := UI.panel()
	side.custom_minimum_size.x = 276
	body.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	side.add_child(scroll)
	var margins := UI.margin(scroll, 10, 10, 10, 10)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info := UI.column(margins, 6)
	_title = UI.wrapped("Choose a piece", 17, UI.TEXT)
	info.add_child(_title)
	_preview = Preview.new()
	_preview.custom_minimum_size.y = 157
	_preview.mouse_filter = MOUSE_FILTER_IGNORE
	info.add_child(_preview)
	_detail = UI.wrapped("", 13)
	info.add_child(_detail)
	for item in [
		["Add to my drawing", "place", "Preview position, size and connections before placing a copy."],
		["Keep as a test object", "test_object", "Keep an independent layered copy in the temporary tile test."],
		["Use as a character body", "body", "Dress this body with original artwork in Fashion Studio."],
		["Animate this artwork", "animate", "Use the saved layers and connection points to start an independent animation."],
		["Prepare an animated sprite", "sprite", "Prepare moving parts in a separate editable copy."],
		["Open for editing", "open", "Open all layers and make changes."],
		["Make a separate version", "variation", "Start an independent copy in the editor."],
		["Add to favorites", "favorite", "Keep this piece easy to find."],
		["Save portable copy", "export", "Save a file you can open on another computer."],
		["Save a finished PNG", "png", "Save a transparent image with the current artwork dimensions."],
		["Remove from library", "remove", "Move this saved piece to Removed. Existing drawings keep their own copies."],
	]:
		var button := UI.button(item[0], item[2], _send.bind(item[1]), "primary" if item[1] == "place" else "")
		info.add_child(button)
		_buttons[item[1]] = button
	refresh()


func _picker(parent: Node, names: Array) -> OptionButton:
	var control := OptionButton.new()
	control.fit_to_longest_item = false
	control.custom_minimum_size.x = 116
	for name in names:
		control.add_item(name)
	parent.add_child(control)
	control.item_selected.connect(func(_value: int) -> void: _new_search())
	return control


func refresh() -> void:
	if not library or not _grid:
		return
	library.refresh()
	for filters in [[_category, "category", "All categories"], [_collection, "collection", "All collections"]]:
		var picker: OptionButton = filters[0]
		var chosen := picker.get_item_text(picker.selected) if picker.selected > 0 else ""
		picker.clear()
		picker.add_item(filters[2])
		var names: Array[String] = []
		for entry in library.records:
			var label: String = entry.asset[filters[1]]
			if not label.is_empty() and label not in names:
				names.append(label)
		names.sort()
		for label in names:
			picker.add_item(label)
		picker.select(names.find(chosen) + 1)
	match purpose:
		"sprite": _help.text = "Choose a piece and select Prepare an animated sprite. Your saved piece stays as it is."
		"body": _help.text = "Choose the body you want to dress. Its saved connection points can help position hair and equipment."
		"test_object": _help.text = "Choose an artwork piece to place over tiles in your temporary test."
		_: _help.text = "Choose a piece to add to your drawing, change its artwork, or keep a portable copy."
	_fill()


func _new_search() -> void:
	_page = 0
	_fill()


func _turn(offset: int) -> void:
	_page = clampi(_page + offset, 0, maxi(0, ceili(float(_entries.size()) / PAGE_SIZE) - 1))
	_fill()


func _fill() -> void:
	var category := _category.get_item_text(_category.selected) if _category.selected > 0 else ""
	var collection := _collection.get_item_text(_collection.selected) if _collection.selected > 0 else ""
	_entries = library.query(_name.text, category, collection, _scope.selected)
	_page = clampi(_page, 0, maxi(0, ceili(float(_entries.size()) / PAGE_SIZE) - 1))
	_grid.clear()
	var start := _page * PAGE_SIZE
	var end := mini(_entries.size(), start + PAGE_SIZE)
	for index in range(start, end):
		var item := _entries[index]
		var image := library.thumbnail(item.asset.id)
		var icon := ImageTexture.create_from_image(image) if image else UI.icon("folder")
		var i := _grid.add_item(("★ " if item.favorite else "") + str(item.asset.name), icon)
		_grid.set_item_tooltip(i, item.asset.category if not str(item.asset.category).is_empty() else item.asset.name)
		if _id == item.asset.id:
			_grid.select(i)
	_page_label.text = "%d–%d of %d" % [start + 1, end, _entries.size()] if end else "No matching pieces"
	if _grid.get_selected_items().is_empty():
		_id = ""
	_show_info()


func select_piece(id: String) -> void:
	_id = id
	_page = 0
	_name.text = ""
	_category.select(0)
	_collection.select(0)
	_scope.select(0)
	var all := library.query("", "", "", 0)
	for index in all.size():
		if all[index].asset.id == id:
			_page = index / PAGE_SIZE
			break
	_fill()


func _choose(index: int) -> void:
	_id = _entries[_page * PAGE_SIZE + index].asset.id
	_show_info()


func _show_info() -> void:
	var item := library.record(_id)
	var ready := not item.is_empty()
	for action in _buttons:
		_buttons[action].disabled = not ready
	_buttons.place.visible = purpose.is_empty()
	_buttons.test_object.visible = purpose == "test_object"
	_buttons.body.visible = true
	_buttons.favorite.text = "Remove from favorites" if ready and item.favorite else "Add to favorites"
	var cover := library.thumbnail(_id) if ready else null
	_preview.original = ImageTexture.create_from_image(cover) if cover else null
	_preview.extent = item.size if ready else Vector2i.ONE
	_preview.queue_redraw()
	if not ready:
		_title.text = "Choose a saved piece"
		_detail.text = "Save artwork for reuse from the drawing editor or import a portable file."
		return
	var meta: Dictionary = item.asset
	_title.text = meta.name
	var lines: Array[String] = ["%d × %d pixels · %s" % [item.size.x, item.size.y, "Assembled artwork" if meta.kind != "piece" else "Reusable piece"]]
	for field in ["category", "collection", "view", "style", "description"]:
		var value: String = meta[field]
		if not value.is_empty():
			lines.append(value)
	if not meta.tags.is_empty():
		lines.append(", ".join(meta.tags))
	if not meta.physical.is_empty():
		lines.append("Intended size %s × %s %s" % [str(meta.physical.width), str(meta.physical.height), meta.physical.unit])
	if not fit.is_empty():
		lines.append(Details.compatibility(meta, fit))
	if not meta.points.is_empty():
		lines.append("%d places to connect" % meta.points.size())
	_detail.text = "\n".join(lines)


func _send(action: String) -> void:
	requested.emit(action, _id)
