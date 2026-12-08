extends RefCounted

const UI = preload("res://src/studio_style.gd")
const Lists = preload("res://src/creative_checklists.gd")

var host: Control
var dialog: AcceptDialog
var lists: Array[Dictionary]
var templates: Array[Dictionary]
var save_lists: Callable
var save_templates: Callable
var linked := {}
var _body: VBoxContainer
var _list_menu: OptionButton
var _tasks: ItemList
var _summary: Label
var _message: Label
var _title: LineEdit
var _task_title: LineEdit
var _notes: TextEdit
var _status: OptionButton
var _hide: CheckButton
var _current := -1
var _selected := -1


func open(parent: Control, target: String, data: Array, saved_templates: Array, commit: Callable, keep_template: Callable, item := {}) -> void:
	host = parent
	lists = Lists.clean(data)
	templates = Lists.clean(saved_templates)
	save_lists = commit
	save_templates = keep_template
	linked = item
	dialog = AcceptDialog.new()
	dialog.title = "Creative checklists"
	dialog.ok_button_text = "Close"
	host.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var margin := UI.margin(scroll, 9, 7, 9, 7)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body = UI.column(margin, 6)
	_body.add_child(UI.wrapped("For %s. Check off the work you decide is ready. Use Artwork readiness to check facts before exporting." % target, 14))
	_list_menu = OptionButton.new()
	_list_menu.item_selected.connect(func(index: int) -> void:
		_current = index
		_selected = -1
		_refresh()
	)
	_body.add_child(_list_menu)
	var actions := HFlowContainer.new()
	_body.add_child(actions)
	actions.add_child(UI.button("New checklist", "Create a list for any artwork goal.", _new))
	actions.add_child(UI.button("Duplicate", "Make a copy with its current progress.", _duplicate))
	actions.add_child(UI.button("Save as template", "Keep a reusable starting list with unchecked tasks.", _template))
	var starters := MenuButton.new()
	starters.name = "ChecklistTemplate"
	starters.text = "Start from a template"
	for title in Lists.EXAMPLES:
		starters.get_popup().add_item(title)
	for entry in templates:
		starters.get_popup().add_item(entry.title)
	starters.get_popup().index_pressed.connect(_from_template)
	actions.add_child(starters)
	_title = _line(_body, "Checklist name", 120)
	_title.text_submitted.connect(func(_value: String) -> void: _rename())
	_body.add_child(UI.button("Keep name", "Save the checklist name.", _rename))
	var row := UI.row(_body, 7)
	_summary = UI.label("", 13, UI.ACCENT)
	row.add_child(_summary)
	UI.spacer(row)
	_hide = CheckButton.new()
	_hide.text = "Hide completed"
	_hide.toggled.connect(func(_value: bool) -> void: _refresh_tasks())
	row.add_child(_hide)
	_tasks = ItemList.new()
	_tasks.name = "CreativeChecklistTasks"
	_tasks.custom_minimum_size.y = 126
	_tasks.item_selected.connect(func(index: int) -> void:
		_selected = _tasks.get_item_metadata(index)
		_show_task()
	)
	_body.add_child(_tasks)
	_task_title = _line(_body, "Task or subtask name", 160)
	_notes = TextEdit.new()
	_notes.name = "CreativeChecklistNotes"
	_notes.placeholder_text = "Optional task notes"
	_notes.custom_minimum_size.y = 61
	_body.add_child(_notes)
	_status = OptionButton.new()
	for label in ["To do", "Complete", "Does not apply"]:
		_status.add_item(label)
	_status.name = "CreativeChecklistState"
	_body.add_child(_status)
	var task_buttons := HFlowContainer.new()
	_body.add_child(task_buttons)
	task_buttons.add_child(UI.button("Add task", "Add a new top-level task with this name.", _add.bind(false)))
	task_buttons.add_child(UI.button("Add subtask", "Add this name under the selected task.", _add.bind(true)))
	task_buttons.add_child(UI.button("Keep task changes", "Save the note, name, and your chosen completion state.", _keep, "primary"))
	task_buttons.add_child(UI.button("Move earlier", "Move a task and its subtasks up.", _move.bind(-1)))
	task_buttons.add_child(UI.button("Move later", "Move a task and its subtasks down.", _move.bind(1)))
	if not linked.is_empty():
		task_buttons.add_child(UI.button("Link selected library artwork", "Remember the artwork chosen in the library.", _link))
	task_buttons.add_child(UI.button("Open linked artwork", "Open the piece recorded for this task.", _open_link))
	_message = UI.wrapped("", 13)
	_body.add_child(_message)
	_current = 0 if not lists.is_empty() else -1
	_refresh()
	dialog.popup_centered_clamped(Vector2i(720, 630))


func _line(parent: Node, caption: String, limit: int) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = caption
	input.max_length = limit
	parent.add_child(input)
	return input


func _store(previous: Array) -> bool:
	var cleaned := Lists.clean(lists)
	if save_lists.call(cleaned):
		lists = cleaned
		_message.text = "Checklist updated."
		_refresh()
		return true
	lists.assign(previous)
	_message.text = "Could not keep the changes. Check storage or shorten long notes."
	_refresh()
	return false


func _new() -> void:
	if lists.size() >= 30:
		_message.text = "This artwork already has 30 checklists."
		return
	var before := lists.duplicate(true)
	lists.append({"title": "New checklist", "tasks": []})
	_current = lists.size() - 1
	_selected = -1
	if _store(before):
		_title.grab_focus()
		_title.select_all()


func _rename() -> void:
	if _current < 0 or _title.text.strip_edges().is_empty():
		return
	var before := lists.duplicate(true)
	lists[_current].title = _title.text.strip_edges()
	_store(before)


func _duplicate() -> void:
	if _current < 0 or lists.size() >= 30:
		return
	var before := lists.duplicate(true)
	var copy := lists[_current].duplicate(true)
	copy.title = (copy.title + " copy").left(120)
	lists.append(copy)
	_current = lists.size() - 1
	_selected = -1
	_store(before)


func _template() -> void:
	if _current < 0 or templates.size() >= 30:
		return
	var copy := Lists.template(lists[_current])
	var updated := templates.duplicate(true)
	updated.append(copy)
	if save_templates.call(updated):
		templates.assign(updated)
		var menu: MenuButton = _body.find_child("ChecklistTemplate", true, false)
		if menu:
			menu.get_popup().add_item(copy.title)
		_message.text = "Saved a reusable template."
	else:
		_message.text = "Could not save this template. Make sure your learning folder is writable."


func _from_template(index: int) -> void:
	if lists.size() >= 30:
		return
	var copy: Dictionary
	var choices := Lists.EXAMPLES.keys()
	if index < choices.size():
		copy = {"title": choices[index], "tasks": []}
		for title in Lists.EXAMPLES[choices[index]]:
			copy.tasks.append(Lists.task(title))
	else:
		copy = templates[index - choices.size()].duplicate(true)
	var before := lists.duplicate(true)
	lists.append(copy)
	_current = lists.size() - 1
	_selected = -1
	_store(before)


func _add(child: bool) -> void:
	if _current < 0 or _task_title.text.strip_edges().is_empty():
		_message.text = "Create a checklist and enter a task name first."
		return
	var entries: Array = lists[_current].tasks
	if entries.size() >= Lists.TASK_LIMIT:
		_message.text = "This list has reached its task limit."
		return
	var at := entries.size()
	if child:
		if _selected < 0:
			_message.text = "Select the task this subtask belongs to, then enter its name."
			return
		at = _selected + 1
		while at < entries.size() and entries[at].depth == 1:
			at += 1
	var before := lists.duplicate(true)
	var item := Lists.task(_task_title.text, int(child))
	item.notes = _notes.text.left(1000)
	entries.insert(at, item)
	_selected = at
	_store(before)


func _keep() -> void:
	var item := _item()
	if item.is_empty() or _task_title.text.strip_edges().is_empty():
		_message.text = "Choose a task to update."
		return
	var before := lists.duplicate(true)
	item.title = _task_title.text.strip_edges()
	item.notes = _notes.text.left(1000)
	item.state = _status.selected
	_store(before)


func _item() -> Dictionary:
	if _current < 0 or _selected < 0 or _selected >= lists[_current].tasks.size():
		return {}
	return lists[_current].tasks[_selected]


func _link() -> void:
	var item := _item()
	if item.is_empty():
		_message.text = "Select a task before linking the artwork."
		return
	var before := lists.duplicate(true)
	item.artwork = linked.id
	_store(before)


func _open_link() -> void:
	var item := _item()
	var catalog = host._library.catalog
	var id: String = item.get("artwork", "")
	var record: Dictionary = catalog.items.get(id, {}) if catalog else {}
	if record.is_empty() or not FileAccess.file_exists(record.path):
		_message.text = "Choose a task with artwork available in this library."
		return
	var path: String = record.path
	dialog.hide()
	dialog.queue_free()
	host._open_saved_path.call_deferred(path)


func _move(direction: int) -> void:
	if _item().is_empty():
		return
	var before := lists.duplicate(true)
	_selected = Lists.move_task(lists[_current].tasks, _selected, direction)
	_store(before)


func _refresh() -> void:
	_list_menu.clear()
	for item in lists:
		_list_menu.add_item(item.title)
	_current = mini(_current, lists.size() - 1)
	if _current >= 0:
		_list_menu.select(_current)
	_title.text = lists[_current].title if _current >= 0 else ""
	_refresh_tasks()


func _refresh_tasks() -> void:
	_tasks.clear()
	if _current < 0:
		_summary.text = "No checklists yet"
	else:
		var progress := Lists.progress(lists[_current])
		_summary.text = "%d of %d applicable tasks complete" % [progress.x, progress.y]
		var entries: Array = lists[_current].tasks
		for index in entries.size():
			var item: Dictionary = entries[index]
			if _hide.button_pressed and item.state == 1:
				continue
			var index_in_view := _tasks.item_count
			_tasks.add_item(("     " if item.depth > 0 else "") + ["□ ", "✓ ", "– "][item.state] + item.title + (" · Artwork linked" if not item.artwork.is_empty() else ""))
			_tasks.set_item_metadata(index_in_view, index)
			if _selected == index:
				_tasks.select(index_in_view)
	_show_task()


func _show_task() -> void:
	var item := _item()
	_task_title.text = item.get("title", "")
	_notes.text = item.get("notes", "")
	_status.select(item.get("state", 0))
