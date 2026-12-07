extends ConfirmationDialog

const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/component_art.gd")
const Preview = preload("res://src/placement_preview.gd")
const UI = preload("res://src/studio_style.gd")

var document: Artwork
var values := {}
var save: Callable
var fields := {}
var _preview: Preview
var _tabs: TabContainer
var _point_list: OptionButton
var _point_name: LineEdit
var _point_match: LineEdit
var _direction: SpinBox
var _set_pivot: CheckButton
var _point_index := -1
var _points: Array[Dictionary] = []
var _pivot := Vector2i.ZERO
var _issue: Label


func _ready() -> void:
	title = "Save artwork for reuse"
	ok_button_text = "Save artwork"
	cancel_button_text = "Cancel"
	dialog_hide_on_ok = false
	max_size = Vector2i(900, 600)
	var body := UI.column(self, 6)
	body.custom_minimum_size = Vector2(805, 470)
	var row := UI.row(body, 8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := UI.column(row, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(UI.label("Artwork preview", 16, UI.TEXT, "heading"))
	_preview = Preview.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.extent = document.dimensions
	_preview.original = ImageTexture.create_from_image(Art.thumbnail(document, 350))
	_preview.tool = 1
	_preview.pixel_pressed.connect(_mark)
	left.add_child(_preview)
	var bounds := Art.frame_for_layers(document, Art.all_layers(document))
	left.add_child(UI.wrapped("Drawing %d × %d px · Painted area %d × %d px" % [document.dimensions.x, document.dimensions.y, bounds.size.x, bounds.size.y], 12))
	var grid := CheckButton.new()
	grid.text = "Compare against a pixel grid"
	grid.toggled.connect(func(value: bool) -> void:
		_preview.grid_step = 8 if value else 0
		_preview.queue_redraw()
	)
	left.add_child(grid)
	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.x = 446
	row.add_child(_tabs)
	_about(_page("About"))
	_connections(_page("Connections"))
	_fit(_page("Size and fit"))
	_issue = UI.wrapped("", 13, UI.ACCENT)
	body.add_child(_issue)
	confirmed.connect(_save)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	_tabs.tab_changed.connect(func(_index: int) -> void: _show_points())


func _page(name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_tabs.add_child(scroll)
	var margin := UI.margin(scroll, 11, 9, 15, 9)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UI.column(margin, 6)


func _about(panel: VBoxContainer) -> void:
	panel.add_child(UI.wrapped("Use your own names and groupings. A short description makes it easier to find the piece later.", 13))
	_text(panel, "name", "Name", 80)
	_text(panel, "category", "Category", 60)
	_text(panel, "collection", "Collection", 60)
	_text(panel, "tags", "Tags separated by commas", 420)
	panel.add_child(UI.label("Description", 13, UI.MUTED))
	var description := TextEdit.new()
	description.name = "PieceDescription"
	description.text = values.get("description", "")
	description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	description.custom_minimum_size.y = 90
	panel.add_child(description)
	fields.description = description
	if not str(values.get("origin", "")).is_empty():
		panel.add_child(UI.wrapped("Artwork source · " + str(values.origin), 12))


func _connections(panel: VBoxContainer) -> void:
	panel.add_child(UI.wrapped("Click where this piece attaches. Name that spot so you can pick it again when assembling artwork. Use a matching label on two pieces to find pairs faster.", 13))
	var buttons := UI.row(panel, 5)
	var add := UI.button("Add connection", "Click a spot on the artwork preview.", func() -> void:
		_point_index = -1
		_set_pivot.set_pressed_no_signal(false)
		_point_list.select(0)
		_update_fields()
		_issue.text = "Click on the preview to mark a new connection."
	, "primary")
	buttons.add_child(add)
	buttons.add_child(UI.button("Remove selected point", "Remove only this connection marker.", _remove_point))
	_point_list = OptionButton.new()
	_point_list.name = "PieceConnectionPoints"
	panel.add_child(_point_list)
	_point_list.item_selected.connect(func(index: int) -> void:
		_point_index = index - 1
		_update_fields()
		_show_points()
	)
	_point_name = _text(panel, "connection_name", "Point name", 42)
	_point_name.text_changed.connect(func(value: String) -> void:
		if _point_index >= 0:
			_points[_point_index].name = value
			_point_list.set_item_text(_point_index + 1, value if not value.is_empty() else "Unnamed point")
			_show_points()
	)
	_point_match = _text(panel, "connection_match", "Match label, optional", 42)
	_point_match.text_changed.connect(func(value: String) -> void:
		if _point_index >= 0:
			_points[_point_index].match = value
	)
	_direction = _number(panel, "direction", "Direction in degrees", -180, 180, 0.0)
	_direction.value_changed.connect(func(value: float) -> void:
		if _point_index >= 0:
			_points[_point_index].direction = value
			_show_points()
	)
	_set_pivot = CheckButton.new()
	_set_pivot.text = "Click to mark the rotation point"
	_set_pivot.tooltip_text = "Mark a point you want future rotation or animation to use."
	panel.add_child(_set_pivot)
	_points = Details.clean_points(values.get("points"), Rect2i(Vector2i.ZERO, document.dimensions))
	_pivot = Details.pair(values.get("pivot"), document.dimensions / 2)
	_rebuild_connections()


func _fit(panel: VBoxContainer) -> void:
	panel.add_child(UI.wrapped("Intended size is a note for your project. Placement size and export size stay under your control.", 13))
	var physical: Dictionary = values.get("physical", {})
	_text(panel, "unit", "Physical unit, optional", 28, physical.get("unit", ""))
	_number(panel, "physical_width", "Intended width", 0, 1000000000, physical.get("width", 0.0), 0.1)
	_number(panel, "physical_height", "Intended height", 0, 1000000000, physical.get("height", 0.0), 0.1)
	_text(panel, "view", "Viewing direction", 50)
	_text(panel, "style", "Art style", 50)
	_text(panel, "compatibility", "Fits these names or tags, separated by commas", 420)
	var confirmed_fit := CheckButton.new()
	confirmed_fit.text = "I checked the fit for these pieces"
	confirmed_fit.button_pressed = values.get("confirmed") == true
	panel.add_child(confirmed_fit)
	fields.confirmed = confirmed_fit
	var at := Details.pair(values.get("default_position"))
	_number(panel, "default_x", "Start across", -4096, 4096, at.x)
	_number(panel, "default_y", "Start down", -4096, 4096, at.y)


func _text(parent: Node, key: String, caption: String, limit: int, default := "") -> LineEdit:
	parent.add_child(UI.label(caption, 13, UI.MUTED))
	var edit := LineEdit.new()
	edit.name = "Piece" + key.capitalize().replace(" ", "")
	edit.max_length = limit
	var stored: Variant = values.get(key, default)
	edit.text = ", ".join(stored) if stored is Array else str(stored)
	parent.add_child(edit)
	fields[key] = edit
	return edit


func _number(parent: Node, key: String, caption: String, low: float, high: float, value: float, step := 1.0) -> SpinBox:
	var row := UI.row(parent, 5)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var edit := SpinBox.new()
	edit.min_value = low
	edit.max_value = high
	edit.step = step
	edit.value = value
	row.add_child(edit)
	fields[key] = edit
	return edit


func _update_fields() -> void:
	var active := _point_index >= 0
	_point_name.editable = active
	_point_match.editable = active
	_direction.editable = active
	_point_name.text = str(_points[_point_index].name) if active else ""
	_point_match.text = str(_points[_point_index].match) if active else ""
	_direction.set_value_no_signal(_points[_point_index].direction if active else 0.0)


func _rebuild_connections() -> void:
	_point_list.clear()
	_point_list.add_item("Add a new connection")
	for point in _points:
		_point_list.add_item(point.name)
	_point_list.select(_point_index + 1)
	_update_fields()
	_show_points()


func _remove_point() -> void:
	if _point_index >= 0:
		_points.remove_at(_point_index)
		_point_index = -1
		_rebuild_connections()


func _mark(pixel: Vector2i) -> void:
	if _tabs.current_tab != 1 or not document.contains(pixel):
		return
	if _set_pivot.button_pressed:
		_pivot = pixel
		_set_pivot.set_pressed_no_signal(false)
	elif _point_index >= 0:
		_points[_point_index].pixel = Details.packed(pixel)
	elif _points.size() < Details.MAX_POINTS:
		_points.append({"name": "Connection %d" % [_points.size() + 1], "pixel": Details.packed(pixel), "direction": 0.0, "match": ""})
		_point_index = _points.size() - 1
		_rebuild_connections()
		_point_name.grab_focus()
		_point_name.select_all()
	else:
		_issue.text = "This piece can hold 16 connection points."
	_show_points()


func _show_points() -> void:
	_preview.points.clear()
	if _tabs.current_tab == 1:
		for index in _points.size():
			var point := _points[index].duplicate()
			point.pixel = Details.pair(point.pixel)
			point.ink = Color("#ffca95") if index == _point_index else Color("#86e5e1")
			_preview.points.append(point)
		_preview.points.append({"name": "Rotation point", "pixel": _pivot, "ink": Color("#c4afd9")})
	_preview.queue_redraw()


func _save() -> void:
	var result := values.duplicate(true)
	for key in ["name", "category", "collection", "description", "tags", "view", "style", "compatibility"]:
		result[key] = fields[key].text
	if str(result.name).strip_edges().is_empty():
		_tabs.current_tab = 0
		_issue.text = "Give the piece a name before saving."
		fields.name.grab_focus()
		return
	result.confirmed = fields.confirmed.button_pressed
	result.points = _points
	result.pivot = Details.packed(_pivot)
	result.default_position = [int(fields.default_x.value), int(fields.default_y.value)]
	result.physical = {"unit": fields.unit.text, "width": fields.physical_width.value, "height": fields.physical_height.value}
	var problem: String = save.call(Details.clean(result, document.dimensions))
	if problem.is_empty():
		queue_free()
	else:
		_issue.text = problem
