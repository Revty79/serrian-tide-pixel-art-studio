extends ConfirmationDialog

signal updated
signal create_layer(layer_name: String, description: String)
signal new_drawing

const Artwork = preload("res://src/artwork.gd")
const UI = preload("res://src/studio_style.gd")

var document: Artwork
var steps: Array[Dictionary] = []
var _rows: VBoxContainer
var _add: Button


func _ready() -> void:
	title = "Build my picture in layers"
	max_size = Vector2i(700, 580)
	ok_button_text = "Save plan"
	cancel_button_text = "Close"
	steps = document.plan.duplicate(true)
	var body := UI.column(self, 8)
	body.custom_minimum_size = Vector2(625, 435)
	body.add_child(UI.wrapped("What will be behind everything? What catches the eye? What would you want to move or change later? Give those pieces their own layers. You can follow your plan in any order or start drawing right away.", 14))
	var toolbar := UI.row(body, 6)
	_add = UI.button("Add a step", "Write your own step.", _add_step, "primary")
	toolbar.add_child(_add)
	toolbar.add_child(UI.button("Suggest a starting order", "Add three optional prompts you can edit or remove.", _suggest))
	toolbar.add_child(UI.button("Plan a blank drawing", "Start a separate drawing with a clean plan.", func() -> void:
		queue_free()
		new_drawing.emit()
	))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_rows = UI.column(scroll, 7)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirmed.connect(func() -> void:
		_save()
		queue_free()
	)
	canceled.connect(queue_free)
	_refresh()


func _refresh() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_add.disabled = steps.size() >= 20
	if steps.is_empty():
		_rows.add_child(UI.wrapped("A plan is optional. Add a step when there's something you want to work on separately.", 13))
	for index in steps.size():
		var step := steps[index]
		var card := UI.panel()
		_rows.add_child(card)
		var body := UI.column(UI.margin(card, 7, 6, 7, 6), 5)
		var row := UI.row(body, 5)
		var done := CheckBox.new()
		done.tooltip_text = "Mark this step complete."
		done.button_pressed = step.done
		done.toggled.connect(func(value: bool) -> void: step.done = value)
		row.add_child(done)
		var heading := LineEdit.new()
		heading.text = step.name
		heading.placeholder_text = "Name the piece or task"
		heading.max_length = 80
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.text_changed.connect(func(value: String) -> void: step.name = value)
		row.add_child(heading)
		var up := UI.button("", "Move this step up.", _move.bind(index, -1), "", "up")
		up.disabled = index == 0
		row.add_child(up)
		var down := UI.button("", "Move this step down.", _move.bind(index, 1), "", "down")
		down.disabled = index == steps.size() - 1
		row.add_child(down)
		row.add_child(UI.button("", "Remove this plan step. Its artwork stays in the drawing.", _remove.bind(index), "", "trash"))
		var description := TextEdit.new()
		description.placeholder_text = "Describe what belongs in this piece and how it should fit with the rest."
		description.text = step.description
		description.custom_minimum_size.y = 58
		description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		description.text_changed.connect(func() -> void: step.description = description.text.left(320))
		body.add_child(description)
		var actions := UI.row(body, 5)
		actions.add_child(UI.button("Draw on an empty layer", "Save this plan and add a blank editable layer.", _draw_step.bind(step)))
		actions.add_child(UI.button("Use AI for this piece", "Save this plan and review an individual request.", _generate.bind(step)))


func _add_step() -> void:
	if steps.size() < 20:
		steps.append({"name": "", "description": "", "done": false})
		_refresh()


func _suggest() -> void:
	var examples := [
		{"name": "Set the scene", "description": "What is behind the rest of the picture? Describe the place, mood, or base color.", "done": false},
		{"name": "Make the main piece", "description": "What should stand out? Describe its shape, material, and size in the scene.", "done": false},
		{"name": "Add smaller details", "description": "What details could move on their own? Try an object, a shadow, or a highlight on its own layer.", "done": false},
	]
	for step in examples:
		if steps.size() < 20:
			steps.append(step)
	_refresh()


func _move(index: int, offset: int) -> void:
	var step: Dictionary = steps.pop_at(index)
	steps.insert(index + offset, step)
	_refresh()


func _remove(index: int) -> void:
	steps.remove_at(index)
	_refresh()


func _save() -> void:
	document.set_plan(steps)
	updated.emit()


func _draw_step(step: Dictionary) -> void:
	_save()
	if not document.add_layer():
		title = "This drawing has reached its layer limit"
		return
	document.rename_layer(step.name)
	updated.emit()
	queue_free()


func _generate(step: Dictionary) -> void:
	_save()
	create_layer.emit(step.name, step.description)
	queue_free()
