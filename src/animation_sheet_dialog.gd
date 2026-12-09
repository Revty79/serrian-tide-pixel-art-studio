extends ConfirmationDialog

const Files = preload("res://src/animation_files.gd")
const Project = preload("res://src/animation_project.gd")
const Preview = preload("res://src/assisted_preview.gd")
const UI = preload("res://src/studio_style.gd")

var project: Project
var source: Image
var initial_cell := Vector2i.ZERO
var frames_selected: Array[int] = []
var import_pictures: Callable
var export_sheet: Callable
var widgets := {}
var manual: Array[Rect2i] = []
var _cells: Array[Rect2i] = []
var _source_preview: Preview
var _result_preview: Preview
var _frame_list: ItemList
var _status: Label
var _working: Thread
var _needs_preview := false
var _last := {}
var _entering := true


func _ready() -> void:
	title = "Import a sprite sheet" if source else "Export a sprite sheet"
	ok_button_text = "Import selected pictures" if source else "Choose where to save"
	cancel_button_text = "Cancel"
	dialog_hide_on_ok = false
	max_size = Vector2i(900, 595)
	var body := UI.column(self, 6)
	body.custom_minimum_size = Vector2(780, 460)
	var row := UI.row(body, 7)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_source_preview = _panel(row, "Original sprite sheet" if source else "Transparent sheet preview")
	if source:
		_result_preview = _panel(row, "Selected picture")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 287
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	row.add_child(scroll)
	var margins := UI.margin(scroll, 8, 5, 12, 6)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var controls := UI.column(margins, 6)
	_status = UI.wrapped("", 13, UI.ACCENT)
	body.add_child(_status)
	if source:
		_import_controls(controls)
	else:
		_export_controls(controls)
	_entering = false
	_update()
	confirmed.connect(_accept)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	set_process(true)


func _panel(row: Node, caption: String) -> Preview:
	var card := UI.panel()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(card)
	var stack := UI.column(UI.margin(card, 7, 6, 7, 6), 5)
	stack.add_child(UI.label(caption, 14, UI.TEXT, "heading"))
	var view := Preview.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(view)
	return view


func _spin(parent: Node, key: String, label: String, lower: int, upper: int, value: int) -> SpinBox:
	var row := UI.row(parent, 5)
	row.add_child(UI.label(label, 12, UI.MUTED))
	UI.spacer(row)
	var field := SpinBox.new()
	field.name = "Sheet" + key.capitalize().replace(" ", "")
	field.min_value = lower
	field.max_value = upper
	field.value = value
	field.custom_minimum_size.x = 82
	row.add_child(field)
	widgets[key] = field
	field.value_changed.connect(func(_value: float) -> void: _update())
	return field


func _menu(parent: Node, key: String, items: Array) -> OptionButton:
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	for item in items:
		field.add_item(item)
	parent.add_child(field)
	widgets[key] = field
	field.item_selected.connect(func(_index: int) -> void: _update())
	return field


func _check(parent: Node, key: String, label: String) -> CheckButton:
	var field := CheckButton.new()
	field.text = label
	parent.add_child(field)
	widgets[key] = field
	field.toggled.connect(func(_value: bool) -> void: _update())
	return field


func _export_controls(controls: Node) -> void:
	_menu(controls, "scope", ["Current movement", "Selected pictures", "All movements and directions"])
	controls.add_child(UI.wrapped("Set how the pictures fit on the sheet. Larger movements can be split across PNG sheets. A companion file keeps frame positions and timing.", 12))
	_spin(controls, "columns", "Columns (0 for as many as fit)", 0, 120, 4)
	_spin(controls, "rows", "Rows (0 for as many as fit)", 0, 120, 0)
	_spin(controls, "padding", "Empty outer border", 0, 512, 2)
	_spin(controls, "gap", "Space between pictures", 0, 512, 2)
	_menu(controls, "order", ["Across rows first", "Down columns first"])
	_check(controls, "reverse", "Reverse picture order")
	_check(controls, "include_disabled", "Include disabled pictures")
	_check(controls, "opaque", "Use a white background")
	_spin(controls, "wide", "Exported picture width", 1, 4096, project.dimensions.x)
	_spin(controls, "tall", "Exported picture height", 1, 4096, project.dimensions.y)
	_spin(controls, "sheet_wide", "Fixed sheet width (0 is automatic)", 0, 4096, 0)
	_spin(controls, "sheet_tall", "Fixed sheet height (0 is automatic)", 0, 4096, 0)


func _import_controls(controls: Node) -> void:
	_source_preview.show_picture(source)
	_menu(controls, "mode", ["Pick a grid of pictures", "Mark rectangles by hand"])
	controls.add_child(UI.wrapped("Use Ctrl or Shift to select pictures in the list. For hand-marked rectangles, drag on the original sheet in the order you want.", 12))
	_spin(controls, "wide", "Picture width in pixels", 1, 4096, initial_cell.x if initial_cell.x > 0 else mini(32, source.get_width()))
	_spin(controls, "tall", "Picture height in pixels", 1, 4096, initial_cell.y if initial_cell.y > 0 else mini(32, source.get_height()))
	_spin(controls, "columns", "Columns", 1, 120, 1)
	_spin(controls, "rows", "Rows", 1, 120, 1)
	_spin(controls, "margin_x", "Left margin", 0, 4095, 0)
	_spin(controls, "margin_y", "Top margin", 0, 4095, 0)
	_spin(controls, "gap_x", "Space across", 0, 4095, 0)
	_spin(controls, "gap_y", "Space down", 0, 4095, 0)
	_menu(controls, "order", ["Across rows first", "Down columns first"])
	_check(controls, "reverse", "Reverse picture order")
	var reset := UI.button("Remove last hand-marked rectangle", "Correct the most recent rectangle.", func() -> void:
		if not manual.is_empty():
			manual.pop_back()
			_update()
	)
	controls.add_child(reset)
	_frame_list = ItemList.new()
	_frame_list.name = "ImportedSheetFrames"
	_frame_list.select_mode = ItemList.SELECT_MULTI
	_frame_list.custom_minimum_size.y = 145
	_frame_list.multi_selected.connect(func(index: int, _selected: bool) -> void: _show_cell(index))
	controls.add_child(_frame_list)
	_source_preview.selection_changed.connect(func(area: Rect2i) -> void:
		if widgets.mode.selected == 1 and area.has_area() and manual.size() < Project.MAX_FRAMES:
			manual.append(area)
			_update()
	)


func _value(key: String) -> int:
	return int(widgets[key].value)


func _update() -> void:
	if _entering:
		return
	if source:
		_update_import()
	else:
		_needs_preview = true
		_status.text = "Preparing the sheet preview…"
		get_ok_button().disabled = true


func _update_import() -> void:
	_source_preview.allow_selection = widgets.mode.selected == 1
	if widgets.mode.selected == 0:
		_cells = Files.grid_cells(source.get_size(), Vector2i(_value("wide"), _value("tall")), _value("columns"), _value("rows"),
			Vector2i(_value("margin_x"), _value("margin_y")), Vector2i(_value("gap_x"), _value("gap_y")), widgets.order.selected == 1, widgets.reverse.button_pressed)
	else:
		_cells = manual.duplicate()
		if widgets.reverse.button_pressed:
			_cells.reverse()
	_frame_list.clear()
	for index in _cells.size():
		var area := _cells[index]
		_frame_list.add_item("Picture %d · %d × %d" % [index + 1, area.size.x, area.size.y])
		_frame_list.select(index, false)
	_show_cell(0)


func _show_cell(index: int) -> void:
	var valid := index >= 0 and index < _cells.size()
	var area := _cells[index] if valid else Rect2i()
	_result_preview.show_picture(source.get_region(area) if valid else null)
	if valid:
		_source_preview.selection = area
		_source_preview.allow_selection = true
	else:
		_source_preview.selection = Rect2i()
	_source_preview.queue_redraw()
	var count := _frame_list.get_selected_items().size()
	get_ok_button().disabled = count == 0
	_status.text = "%d of %d pictures selected. The original sheet stays intact." % [count, _cells.size()] if count else "Adjust the grid to fit the sheet, or mark a rectangle by hand."


func _process(_delta: float) -> void:
	if _working:
		if _working.is_alive():
			return
		var result: Dictionary = _working.wait_to_finish()
		_working = null
		if not _needs_preview:
			_show_export(result)
	if not _needs_preview:
		return
	_needs_preview = false
	var scope: int = widgets.scope.selected
	var batch := Files.jobs(project, scope == 2, frames_selected if scope == 1 else [], widgets.reverse.button_pressed, widgets.include_disabled.button_pressed)
	var options := {
		"frame_size": Vector2i(_value("wide"), _value("tall")), "padding": _value("padding"), "gap": _value("gap"),
		"columns": _value("columns"), "rows": _value("rows"), "by_columns": widgets.order.selected == 1,
	}
	if _value("sheet_wide") > 0 or _value("sheet_tall") > 0:
		if _value("sheet_wide") == 0 or _value("sheet_tall") == 0:
			_show_export({"error": "Enter both fixed sheet dimensions, or leave both at zero."})
			return
		options.sheet_size = Vector2i(_value("sheet_wide"), _value("sheet_tall"))
	var plan := Files.layout(project.dimensions, batch.size(), options)
	if plan.has("error"):
		_show_export(plan)
		return
	_last = {"batch": batch, "plan": plan, "opaque": widgets.opaque.button_pressed}
	_working = Thread.new()
	if _working.start(Files.render_sheet.bind(project.dimensions, batch, plan, 0, _last.opaque)) != OK:
		_working = null
		_show_export({"error": "Could not prepare the sheet preview. Try a smaller sheet."})


func _show_export(result: Dictionary) -> void:
	if result.has("error"):
		_source_preview.show_picture(null)
		_status.text = result.error
		get_ok_button().disabled = true
		return
	_source_preview.show_picture(result.image)
	var count := ceili(float(_last.batch.size()) / _last.plan.per_page)
	_status.text = "%d picture(s) · %d sheet(s) · first sheet %d × %d px" % [_last.batch.size(), count, result.image.get_width(), result.image.get_height()]
	get_ok_button().disabled = false


func _accept() -> void:
	if get_ok_button().disabled:
		return
	if source:
		var chosen: Array[Rect2i] = []
		for index in _frame_list.get_selected_items():
			chosen.append(_cells[index])
		hide()
		import_pictures.call(chosen)
	else:
		hide()
		export_sheet.call(_last)
	queue_free()


func _exit_tree() -> void:
	if _working:
		_working.wait_to_finish()
