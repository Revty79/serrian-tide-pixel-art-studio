extends Control

const UI = preload("res://src/studio_style.gd")
const Catalog = preload("res://src/academy_lessons.gd")
const Artwork = preload("res://src/artwork.gd")
const MotionDemo = preload("res://src/sprite_motion.gd")
const LEVELS := ["Full guidance", "Helpful hints", "Help when requested", "Guidance off"]

var studio: Control
var home: String
var academy: ScrollContainer
var level := 2
var workspace_levels := {}
var data := {"records": {}, "last": "", "goal": "", "templates": []}
var lesson := ""
var step := 0
var _return_to := "Welcome"
var _target: Control
var _outline := Rect2()
var _baseline := {}
var _actions := {}
var _layout: VBoxContainer
var _sheet: PanelContainer
var _heading: Label
var _action: Label
var _feedback: Label
var _next: Button
var _hint: Label
var _problem := ""
var _browse_path := ""
var _progress_filter := 0


func install(parent: Node, folder: String) -> void:
	home = folder
	load_progress()
	academy = ScrollContainer.new()
	academy.name = "PixelArtAcademy"
	academy.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(academy)
	var margin := UI.margin(academy, 18, 13, 18, 15)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layout = UI.column(margin, 9)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet = UI.panel(UI.HEADER, 10, UI.ACCENT)
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_sheet.offset_left = -438
	_sheet.offset_right = -14
	_sheet.offset_top = -232
	_sheet.offset_bottom = -18
	var panel := UI.column(UI.margin(_sheet, 10, 7, 10, 7), 5)
	_heading = UI.label("", 15, UI.ACCENT, "heading")
	panel.add_child(_heading)
	_action = UI.wrapped("", 14)
	panel.add_child(_action)
	_feedback = UI.wrapped("", 12)
	panel.add_child(_feedback)
	var buttons := HFlowContainer.new()
	panel.add_child(buttons)
	buttons.add_child(UI.button("Back", "Review the previous step.", move.bind(-1, false)))
	_next = UI.button("Next", "Continue or complete this exercise.", move.bind(1, false), "primary")
	_next.name = "AcademyNext"
	buttons.add_child(_next)
	buttons.add_child(UI.button("Skip", "Go past this step without recording it as completed.", move.bind(1, true)))
	buttons.add_child(UI.button("Find tool", "Bring the real step control into view.", reveal))
	buttons.add_child(UI.button("Pause", "Keep this step and return to your work.", pause))
	buttons.add_child(UI.button("Restart", "Start this lesson over.", restart))
	buttons.add_child(UI.button("Exit", "Close this lesson. Your artwork stays open.", pause))
	_sheet.hide()
	set_process(false)


func load_progress() -> void:
	var records := Artwork.read_local(home.path_join("learning.json"), 512 * 1024)
	if records.has("bytes"):
		var restored: Variant = JSON.parse_string(records.bytes.get_string_from_utf8())
		if restored is Dictionary and restored.get("records") is Dictionary:
			data.records = restored.records
			data.last = str(restored.get("last", ""))
			data.goal = str(restored.get("goal", "")).left(240)
			data.templates = Artwork.Checklists.clean(restored.get("templates", []))
	level = 2
	var setting := ConfigFile.new()
	if setting.load(home.path_join("guidance.cfg")) == OK:
		level = clampi(int(setting.get_value("guidance", "level", 2)), 0, 3)
		var overrides: Variant = setting.get_value("guidance", "workspaces", {})
		if overrides is Dictionary:
			workspace_levels = overrides


func persist() -> bool:
	if DirAccess.make_dir_recursive_absolute(home) != OK:
		return false
	var encoded := JSON.stringify(data).to_utf8_buffer()
	return encoded.size() <= 512 * 1024 and Artwork.write_local(home.path_join("learning.json"), encoded) == OK


func save_templates(value: Array) -> bool:
	var before: Array = data.templates
	data.templates = Artwork.Checklists.clean(value)
	if persist():
		return true
	data.templates = before
	return false


func change_level(value: int) -> void:
	level = clampi(value, 0, LEVELS.size() - 1)
	_save_guidance()
	if level == 3 and not lesson.is_empty():
		pause()
	workspace_changed(studio._workspace)


func _save_guidance() -> void:
	var setting := ConfigFile.new()
	setting.set_value("guidance", "level", level)
	setting.set_value("guidance", "workspaces", workspace_levels)
	_problem = ""
	if DirAccess.make_dir_recursive_absolute(home) != OK or setting.save(home.path_join("guidance.cfg")) != OK:
		_problem = "The studio could not save your guidance choice. Check that your personal folder is writable."


func workspace_changed(workspace: String) -> void:
	var effective := 3 if level == 3 else clampi(int(workspace_levels.get(workspace, level)), 0, 3)
	studio._apply_guidance(effective)
	if workspace == "Pixel Art Academy":
		build_academy()
	if _hint:
		_hint.visible = effective < 2
		if _hint.visible:
			var text: Array = help_for(workspace)
			_hint.text = text[0] + (" " + text[1] if effective == 0 else "")
	if not lesson.is_empty():
		_outline = Rect2()
		_target = null
		queue_redraw()


func help_for(workspace: String) -> Array:
	if Catalog.HELP.has(workspace):
		return Catalog.HELP[workspace]
	var goals: Dictionary = studio.SpecialtyView.GOALS
	if goals.has(workspace):
		var spec: Array = goals[workspace]
		var steps: Array = spec[2]
		return [spec[1] + " " + steps[0][1], steps[1][1], steps[-1][1] + " Save the editable collection before exporting its pictures.", "terrain" if workspace in ["Terrain Studio", "Tileset Studio", "Connected Sections", "Building Studio", "Object Studio"] else "exports"]
	return Catalog.HELP.Welcome


func help_window(workspace: String, parent: Node = null) -> void:
	var content := help_for(workspace)
	var dialog := AcceptDialog.new()
	dialog.name = "WorkspaceHelp"
	dialog.title = "Help me use this screen"
	dialog.ok_button_text = "Back to work"
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var margin := UI.margin(scroll, 8, 7, 8, 7)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := UI.column(margin, 7)
	body.add_child(UI.label(workspace, 20, UI.TEXT, "heading"))
	for index in 3:
		var group: String = ["Explain this screen", "What can I do next?", "Save my work or recover from a mistake"][index]
		var text := UI.wrapped(content[index], 14)
		text.visible = index == 0
		var toggle := UI.button(group, "Show or hide this explanation.", func() -> void: text.visible = not text.visible)
		body.add_child(toggle)
		body.add_child(text)
	var example := Catalog.LESSONS[content[3]] as Array
	body.add_child(UI.art_preview(example_image(example[5]), Vector2(225, 100)))
	var choices := HFlowContainer.new()
	body.add_child(choices)
	choices.add_child(UI.button("Walk me through it", "Start a step-by-step lesson with the studio controls.", func() -> void:
		dialog.hide()
		dialog.queue_free()
		start(content[3])
	, "primary"))
	choices.add_child(UI.button("Help me accomplish something", "Browse lessons by creative goal and choose an exercise.", func() -> void:
		dialog.hide()
		dialog.queue_free()
		open_academy()
	))
	(parent if parent else studio).add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(645, 478))


func guidance_window() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Guidance settings"
	var body := UI.column(dialog, 8)
	var picker := OptionButton.new()
	picker.name = "AcademyGuidanceLevel"
	for title in LEVELS:
		picker.add_item(title)
	picker.select(level)
	body.add_child(picker)
	body.add_child(UI.wrapped("Choose how much automatic help appears. You can always open help and the Academy yourself. The studio still warns you about unsaved work, charges, and errors.", 14))
	var status := UI.wrapped("", 13)
	body.add_child(status)
	picker.item_selected.connect(func(index: int) -> void:
		change_level(index)
		status.text = _problem if not _problem.is_empty() else "Guidance choice saved."
	)
	var workspace: String = studio._workspace
	body.add_child(UI.label("Help shown automatically in " + workspace, 13))
	var local := OptionButton.new()
	local.add_item("Follow the studio setting")
	for title in LEVELS:
		local.add_item(title)
	local.select(int(workspace_levels.get(workspace, -1)) + 1)
	local.item_selected.connect(func(index: int) -> void:
		if index == 0:
			workspace_levels.erase(workspace)
		else:
			workspace_levels[workspace] = index - 1
		_save_guidance()
		workspace_changed(workspace)
		status.text = _problem if not _problem.is_empty() else ("Studio-wide Guidance off still applies." if level == 3 else "Workspace guidance choice saved.")
	)
	body.add_child(local)
	studio.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(475, 265))


func open_academy() -> void:
	if studio._workspace != "Pixel Art Academy":
		_return_to = studio._workspace
	studio._show_workspace("Pixel Art Academy")


func build_academy() -> void:
	for child in _layout.get_children():
		_layout.remove_child(child)
		child.queue_free()
	var header := UI.row(_layout, 8)
	header.add_child(UI.label("Pixel Art Academy", 26, UI.TEXT, "heading"))
	UI.spacer(header)
	header.add_child(UI.button("Return to artwork", "Go back to the workspace you were using.", studio._show_workspace.bind(_return_to)))
	_layout.add_child(UI.wrapped("Choose any lesson. Try it with real tools, take a break, or return to your own artwork whenever you like.", 15))
	var filters := UI.row(_layout, 6)
	var paths := OptionButton.new()
	paths.name = "AcademyLearningPath"
	paths.add_item("All paths")
	var names: Array[String] = [""]
	for entry in Catalog.LESSONS.values():
		if entry[0] not in names:
			names.append(entry[0])
			paths.add_item(entry[0])
	paths.select(maxi(0, names.find(_browse_path)))
	paths.item_selected.connect(func(index: int) -> void:
		_browse_path = names[index]
		build_academy()
	)
	filters.add_child(paths)
	var statuses := OptionButton.new()
	for title in ["All lessons", "Unfinished", "Completed"]:
		statuses.add_item(title)
	statuses.select(_progress_filter)
	statuses.item_selected.connect(func(index: int) -> void:
		_progress_filter = index
		build_academy()
	)
	filters.add_child(statuses)
	if not _browse_path.is_empty():
		filters.add_child(UI.button("Reset this path", "Clear this path's learning progress after confirmation.", _confirm_reset.bind(_browse_path, true)))
	filters.add_child(UI.button("Reset all progress", "Clear all lesson records after confirmation.", _confirm_reset.bind("", true)))
	var goal := LineEdit.new()
	goal.max_length = 240
	goal.placeholder_text = "Your learning goal"
	goal.text = data.goal
	_layout.add_child(goal)
	goal.text_changed.connect(func(value: String) -> void:
		data.goal = Artwork.Checklists.local_text(value, 240)
		persist()
	)
	if Catalog.LESSONS.has(data.last):
		_layout.add_child(UI.button("Return to last lesson", "Continue your previous exercise.", start.bind(data.last)))
	var path := ""
	for id in Catalog.LESSONS:
		var entry: Array = Catalog.LESSONS[id]
		var record: Dictionary = data.records.get(id, {})
		var state: String = record.get("state", "Not started")
		if (not _browse_path.is_empty() and _browse_path != entry[0]) or (_progress_filter == 1 and state == "Completed") or (_progress_filter == 2 and state != "Completed"):
			continue
		if path != entry[0]:
			path = entry[0]
			_layout.add_child(UI.label(path, 18, UI.ACCENT, "heading"))
		_lesson_card(id, entry, record, state)
	_layout.add_child(UI.wrapped("Completion records an exercise you finished or reviewed. You can repeat any lesson as your skills develop.", 13))


func _lesson_card(id: String, entry: Array, record: Dictionary, state: String) -> void:
	var card := UI.panel(UI.PANEL, 8, UI.LINE)
	_layout.add_child(card)
	var row := UI.row(UI.margin(card, 8, 6, 8, 6), 12)
	row.add_child(UI.art_preview(example_image(entry[5]), Vector2(130, 100)))
	var column := UI.column(row, 4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UI.label(entry[1], 16, UI.TEXT, "heading"))
	column.add_child(UI.wrapped(entry[3], 13))
	var buttons := HFlowContainer.new()
	column.add_child(buttons)
	buttons.add_child(UI.button("Repeat" if state == "Completed" else ("Resume" if state == "In progress" else "Start lesson"), entry[4], start.bind(id), "primary"))
	if not studio.practice_session:
		buttons.add_child(UI.button("Practice separately", "Use a separate workspace where these exercises cannot change your open artwork.", studio._open_practice.bind(id)))
	buttons.add_child(UI.button("Notes and exercise", "Read the independent exercise and save personal notes.", _notes.bind(id)))
	if not record.is_empty():
		buttons.add_child(UI.button("Reset lesson", "Clear this lesson's recorded progress.", _confirm_reset.bind(id, false)))
	buttons.add_child(UI.label(state, 13, UI.MUTED))


func _notes(id: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = Catalog.LESSONS[id][1]
	dialog.ok_button_text = "Keep notes"
	var body := UI.column(dialog, 7)
	body.add_child(UI.wrapped(Catalog.LESSONS[id][4], 14))
	var notes := TextEdit.new()
	notes.placeholder_text = "Optional notes stored on this computer"
	notes.custom_minimum_size.y = 140
	notes.text = data.records.get(id, {}).get("notes", "")
	body.add_child(notes)
	studio.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		var record: Dictionary = data.records.get(id, {})
		record.notes = Artwork.Checklists.local_text(notes.text, 2000)
		data.records[id] = record
		persist()
		dialog.queue_free()
		build_academy()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(540, 320))


func _confirm_reset(key: String, path: bool) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Reset learning progress?"
	dialog.dialog_text = "This clears recorded lesson steps and personal notes for the selection. Saved practice files and your artwork remain available."
	studio.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		for id in Catalog.LESSONS:
			if id == key or (path and (key.is_empty() or Catalog.LESSONS[id][0] == key)):
				data.records.erase(id)
				if data.last == id:
					data.last = ""
		persist()
		dialog.queue_free()
		build_academy()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func start(id: String) -> void:
	if not Catalog.LESSONS.has(id):
		return
	var record: Dictionary = data.records.get(id, {})
	step = int(record.get("step", 0)) if record.get("state") == "In progress" else 0
	lesson = id
	data.last = id
	studio._show_workspace(Catalog.LESSONS[id][2])
	_show_step()
	_record("In progress")


func _record(state: String) -> void:
	var saved: Dictionary = data.records.get(lesson, {})
	saved.state = state
	saved.step = step
	data.records[lesson] = saved
	persist()


func _show_step() -> void:
	var entry: Array = Catalog.LESSONS[lesson]
	var steps: Array = entry[6]
	step = clampi(step, 0, steps.size() - 1)
	var current: Array = steps[step]
	_heading.text = "%d/%d · %s" % [step + 1, steps.size(), current[1]]
	_action.text = current[2]
	_next.text = "Finish" if step + 1 == steps.size() else "Next"
	_feedback.text = ""
	_baseline = _snapshot()
	_sheet.show()
	set_process(true)
	reveal.call_deferred()


func move(offset: int, skip: bool) -> void:
	if lesson.is_empty() or offset == 0:
		return
	var entry: Array = Catalog.LESSONS[lesson]
	var measure: String = entry[6][step][3]
	if offset > 0 and not skip and not measure.is_empty() and not _observed(measure):
		_feedback.text = "Try this action, or use Skip. Find tool shows where to start."
		return
	var record: Dictionary = data.records.get(lesson, {})
	if offset > 0 and skip:
		var skipped: Array = record.get("skipped", [])
		if step not in skipped:
			skipped.append(step)
		record.skipped = skipped
		data.records[lesson] = record
	if step + offset >= entry[6].size():
		_record("In progress" if skip else "Completed")
		var summary := AcceptDialog.new()
		summary.title = "Lesson review"
		summary.dialog_text = entry[3] + "\n\nTry on your own: " + entry[4]
		studio.add_child(summary)
		summary.confirmed.connect(summary.queue_free)
		summary.canceled.connect(summary.queue_free)
		summary.popup_centered_clamped(Vector2i(525, 240))
		_close()
		return
	step = maxi(0, step + offset)
	_record("In progress")
	_show_step()


func pause() -> void:
	if lesson.is_empty():
		return
	if studio.practice_session:
		studio._save_practice_progress()
	_record("In progress")
	_close()


func restart() -> void:
	if lesson.is_empty():
		return
	step = 0
	data.records[lesson].erase("skipped")
	_record("In progress")
	_show_step()


func _close() -> void:
	lesson = ""
	_sheet.hide()
	_outline = Rect2()
	_target = null
	queue_redraw()
	set_process(false)


func record_action(action: String) -> void:
	_actions[action] = int(_actions.get(action, 0)) + 1


func _snapshot() -> Dictionary:
	var drawing: Artwork = studio.document
	var project = studio._animation.view.project
	return {"paint": _actions.get("paint", 0), "layer": drawing.layers.size() if drawing else 0,
		"palette": drawing.palette.size() if drawing else 0, "timing": project.frame().ms if project else 0,
		"source": studio._assisted.source_path, "pictures": studio._assisted.pictures.size(),
		"result": studio._assisted.result, "description": studio._assisted._prompt.text,
		"save": _actions.get("save", 0), "export": _actions.get("export", 0),
		"reuse": studio._components.library.records.size(), "project": studio._library.catalog.projects.size() if studio._library.catalog else 0}.merged(_actions)


func _observed(kind: String) -> bool:
	match kind:
		"lock": return studio.document and studio.document.layers[studio.document.selected].locked
		"play": return studio._animation.view.playing
		"selection": return studio._editor.canvas.selection != null
		"source": return not studio._assisted.pictures.is_empty() and (studio._assisted.source_path != _baseline.source or studio._assisted.pictures.size() != _baseline.pictures)
	return _snapshot().get(kind) != _baseline.get(kind)


func reveal() -> void:
	if lesson.is_empty():
		return
	var entry: Array = Catalog.LESSONS[lesson]
	var current: Array = entry[6][step]
	var name_value: String = current[0]
	var workspace: String = current[4] if current.size() > 4 else entry[2]
	_target = studio.find_child(name_value, true, false) as Control
	if not _target or not _target.is_visible_in_tree():
		if studio._workspace != workspace:
			studio._show_workspace(workspace)
		_target = studio.find_child(name_value, true, false) as Control
	if not _target or not _target.is_visible_in_tree():
		return
	var ancestor: Node = _target.get_parent()
	while ancestor and ancestor != studio:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(_target)
		ancestor = ancestor.get_parent()


func _process(_delta: float) -> void:
	if lesson.is_empty():
		return
	if not is_instance_valid(_target):
		var entry: Array = Catalog.LESSONS[lesson]
		_target = studio.find_child(entry[6][step][0], true, false) as Control
	var position_rect := Rect2()
	if is_instance_valid(_target) and _target.is_visible_in_tree():
		position_rect = _target.get_global_rect()
		var ancestor: Node = _target.get_parent()
		while ancestor and ancestor != studio:
			if ancestor is ScrollContainer:
				position_rect = position_rect.intersection(ancestor.get_global_rect())
			ancestor = ancestor.get_parent()
		position_rect.position -= global_position
	if position_rect != _outline:
		_outline = position_rect
		queue_redraw()
		var place_left := position_rect.has_area() and position_rect.get_center().x > size.x * 0.66
		_sheet.anchor_left = 0.0 if place_left else 1.0
		_sheet.anchor_right = _sheet.anchor_left
		_sheet.offset_left = 14 if place_left else -438
		_sheet.offset_right = 438 if place_left else -14
	var measurement: String = Catalog.LESSONS[lesson][6][step][3]
	if not measurement.is_empty() and _observed(measurement):
		_feedback.text = "The studio saw this change. Continue when you are ready."


func _draw() -> void:
	if _outline.has_area():
		draw_rect(_outline.grow(2), UI.ACCENT, false, 2)


static func example_image(kind: String) -> Image:
	var pixels := Artwork.blank(Vector2i(56, 38))
	match kind:
		"landscape":
			pixels.fill(Color("#303754"))
			for y in range(12, 38):
				for x in 56:
					var distant := 23 + int(sin(x * 0.16) * 6.0)
					var near := 32 + int(sin((x + 19) * 0.13) * 5.0)
					if y >= distant:
						pixels.set_pixel(x, y, Color("#77729a"))
					if y >= near:
						pixels.set_pixel(x, y, Color("#385b63"))
		"color", "material", "pixels":
			for y in range(6, 32):
				for x in range(6, 50):
					var colors := [Color("#392f63"), Color("#d16b6c"), Color("#f9c485"), Color("#55a8a1")]
					var index := clampi((x - 6) / 11, 0, 3)
					if kind == "pixels" and (x + y) % 2 == 0 and index < 3:
						index += 1
					elif kind == "material" and (x * 3 + y * 5) % 11 < 2:
						index = maxi(0, index - 1)
					pixels.set_pixel(x, y, colors[index])
		"light", "ball":
			for y in range(5, 32):
				for x in range(12, 43):
					var relative := Vector2(x - 27, y - 18)
					if relative.length() < 13:
						var color := Color("#423666") if relative.x + relative.y > 6 else Color("#a45f89")
						if relative.x + relative.y < -5:
							color = Color("#fac88b")
						pixels.set_pixel(x, y, color)
		"character":
			pixels.fill_rect(Rect2i(21, 5, 14, 10), Color("#f9c485"))
			pixels.fill_rect(Rect2i(17, 15, 23, 11), Color("#55a8a1"))
			pixels.fill_rect(Rect2i(21, 26, 5, 8), Color("#d16b6c"))
			pixels.fill_rect(Rect2i(30, 26, 5, 8), Color("#c993db"))
		_:
			pixels.fill_rect(Rect2i(23, 4, 10, 11), Color("#a47959"))
			pixels.fill_rect(Rect2i(14, 13, 28, 20), Color("#585b85"))
			pixels.fill_rect(Rect2i(17, 15, 22, 15), Color("#55a8a1"))
			pixels.fill_rect(Rect2i(19, 17, 3, 10), Color("#b9e6cb"))
	return pixels
