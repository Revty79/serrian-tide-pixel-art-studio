extends Node

const UI = preload("res://src/studio_style.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/animation_art.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const Project = preload("res://src/specialty_project.gd")
const View = preload("res://src/specialty_view.gd")
const Preview = preload("res://src/specialty_preview.gd")
const Pictures = preload("res://src/assisted_art.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Sheet = preload("res://src/animation_sheet_dialog.gd")
const Export = preload("res://src/specialty_exports.gd")
const FILTER := "*.pixelcollection ; Editable artwork collection"
const PICTURE_FILTER := "*.png, *.jpg, *.jpeg ; Pictures"
const DRAWING_FILTER := "*.pixelstudio, *.pixelpiece, *.pixelassembly ; Editable artwork"
const BRUSHES := ["place", "fill", "erase", "replace", "object", "erase_object"]

var studio
var view: View
var project := Project.new()
var last_workspace := "Terrain Studio"
var topic_drawing: Artwork
var draft := {}
var ai_started := false
var _thumbs := {}
var _source_key := []
var _drawing_texture: Texture2D
var _repeat_key := []
var _repeat_info := {}
var _panel_target := Vector2i.ZERO
var _protected_sources: Array[String] = []
var _worker: Thread
var _finished: Callable


func install(parent: Node) -> void:
	view = View.new()
	view.name = "SpecializedArtwork"
	view.project = project
	parent.add_child(view)
	view.action_requested.connect(action)
	view.preview.cell_event.connect(_board_event)
	view.preview.section_pressed.connect(_select_section)


func visit(workspace: String) -> void:
	last_workspace = workspace
	view.show_workspace(workspace)
	refresh(true)


func drawing_opened(drawing: Artwork) -> void:
	if studio._animation.draft:
		return
	if not draft.is_empty() and draft.drawing != drawing:
		draft = {}
	if drawing != topic_drawing:
		topic_drawing = null
	configure_editor(drawing)


func configure_editor(drawing: Artwork) -> void:
	var active: bool = drawing != null and (drawing == topic_drawing or not draft.is_empty()) and studio._drawing_workspace()
	var colors: Array[Color] = []
	if active:
		colors = palette()
	studio._editor.set_specialty_layout(active and not studio._animation.draft, not draft.is_empty(), colors)
	var canvas = studio._editor.canvas
	var terrain: bool = active and last_workspace == "Terrain Studio" and not studio._animation.draft
	canvas.repeat_axes = axes() if terrain else Vector2i.ZERO
	canvas.repeat_across_edges = terrain and view.layout_questions.get("wrap", false)
	canvas.match_opposite_edges = terrain and view.layout_questions.get("mirror", false)


func palette() -> Array[Color]:
	var result: Array[Color] = []
	var colors := str(project.notes.get("colors", "")).replace(",", " ").replace("\n", " ")
	for code in colors.split(" ", false):
		if code.begins_with("#") and Color.html_is_valid(code) and result.size() < 8:
			result.append(Color.html(code))
	return result


func protect(proceed: Callable) -> void:
	if _worker:
		notify("Wait for the current operation to finish.", true)
		return
	view.preview.finish_stroke()
	if project.is_dirty():
		studio._confirm_changes(project.name, save.bind(false, proceed), proceed, true)
	else:
		proceed.call()


func open(path: String) -> void:
	_work("Opening editable collection…", Project.read.bind(path), func(result: Dictionary) -> void:
		if result.has("error"):
			notify(result.error, true)
			return
		_swap(result.project)
		studio._remember(path, project.name, "Collection")
		var place := last_workspace
		if studio._workspace not in View.GOALS:
			place = "Tileset Studio" if not project.entries("tile").is_empty() else ("Connected Sections" if not project.entries("section").is_empty() else "Icon & Interface Studio")
		studio._show_workspace(place)
		notify("Opened the editable collection and its saved artwork.")
	)


func _swap(value: Project) -> void:
	project = value
	view.project = project
	view.selected = ""
	view.compare_id = ""
	draft = {}
	_thumbs.clear()
	_panel_target = Vector2i.ZERO
	refresh(true)


func save(force := false, proceed := Callable()) -> void:
	if _worker:
		notify("Wait for the current operation to finish.", true)
		return
	view.preview.finish_stroke()
	if not force and not project.path.is_empty():
		_save_to(project.path, proceed)
	else:
		studio._choose_file("Save an editable collection", FILTER, FileDialog.FILE_MODE_SAVE_FILE, _save_to.bind(proceed), studio._file_stem(project.name) + "." + Project.EXTENSION, null, {"current": project.path, "protected": [project.protected_path]})


func _save_to(path: String, proceed: Callable = Callable()) -> void:
	if path.get_extension().to_lower() != Project.EXTENSION or not safe_path(path):
		notify("Choose a separate .pixelcollection file.", true)
		return
	var saving := project
	_work("Saving editable artwork and test arrangements…", saving.save.bind(path), func(status: Error) -> void:
		if status != OK:
			notify("Could not save the collection. Check the folder and available storage.", true)
			return
		studio._remember(path, saving.name, "Collection")
		notify("Saved the collection, including its artwork, notes, and test arrangements.")
		if proceed.is_valid():
			proceed.call_deferred()
	)


func action(value: String) -> void:
	if _worker and value not in ["preview", "selected"]:
		notify("Wait for the current operation to finish.", true)
		return
	if value != "preview" and value != "selected":
		view.preview.finish_stroke()
	match value:
		"preview", "selected": refresh()
		"new": protect(func() -> void:
			_swap(Project.new())
			notify("Started a blank collection. Choose a studio or add your own artwork.")
		)
		"open": protect(func() -> void: studio._choose_file("Open editable collection", FILTER, FileDialog.FILE_MODE_OPEN_FILE, open))
		"save": save()
		"save_as": save(true)
		"variation": protect(func() -> void:
			_swap(project.variation())
			notify("This copy can be edited and saved separately.")
		)
		"undo", "redo":
			var changed := project.undo() if value == "undo" else project.redo()
			if changed:
				refresh(true)
			notify("Collection change %s." % ("undone" if value == "undo" else "restored") if changed else "There are no more collection changes to %s." % value)
		"notes": _notes()
		"load_notes": _load_notes()
		"blank": studio._protect_changes(studio._new_artwork.bind(_topic_opened))
		"draw": _draw()
		"picture", "sketch":
			studio._protect_changes(func() -> void:
				studio._choose_file("Choose a sketch or picture", PICTURE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _import.bind(value == "sketch"))
			)
		"ai": _ai()
		"pieces", "place_piece": studio._components.browse()
		"collect_library_object": studio._components.browse("test_object")
		"assembly": _editor_action("save_assembly")
		"plan": _plan()
		"light": _editor_action("light")
		"reference": _editor_action("reference")
		"fashion": studio._show_workspace("Fashion Studio")
		"body": studio._show_workspace("Original Character")
		"drawing_copy": _editor_action("duplicate")
		"animate": _editor_action("animate")
		"animation": studio._show_workspace("Animation Studio")
		"save_drawing": _editor_action("save")
		"padding": _editor_action("space")
		"use_reference", "ai_reference", "compare": _reference_action(value)
		"offset", "seam_ai": _offset(value == "seam_ai")
		"wrap", "mirror_edge":
			var key := "wrap" if value == "wrap" else "mirror"
			var enabled: bool = not view.layout_questions.get(key, false)
			view.layout_questions[key] = enabled
			_draw()
			studio._editor.set_notice(("Across-edge drawing" if value == "wrap" else "Opposite-edge matching") + (" is on for Pencil and Eraser." if enabled else " is off."))
		"tiles": studio._show_workspace("Tileset Studio")
		"tile_size", "board_size", "panel_size": _size_form(value)
		"new_tile": studio._protect_changes(_blank_tile)
		"capture_tile": _capture_current("tile")
		"capture_object": _capture_current("object")
		"capture_picture": _capture_current("picture")
		"capture_section": _capture_current("section")
		"keep_draft": keep_draft()
		"import_sheet": studio._choose_file("Open tile sheet", PICTURE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _import_sheet)
		"split": _split()
		"replace_section": _replace_section()
		"edit", "edit_neighbor": _edit(value == "edit_neighbor")
		"neighbor": _choose_neighbor()
		"details": _details()
		"duplicate", "up", "down", "remove": _record_action(value)
		"borders": _borders()
		"glow": _glow()
		"clip": _clip()
		"export_item", "export_sheet", "export_sections", "export_layout", "export_panel", "export_panel_resized": _export(value)


func _draw() -> void:
	if studio.document:
		topic_drawing = studio.document
	studio._show_workspace("Draw Artwork")
	topic_drawing = studio.document
	configure_editor(studio.document)


func _topic_opened() -> void:
	topic_drawing = studio.document
	configure_editor(studio.document)
	studio._editor.set_notice("Draw here, or return to %s to preview and keep a copy." % last_workspace)


func _editor_action(value: String) -> void:
	if not studio.document and value not in ["reference", "layer_plan"]:
		notify("Draw, import, or open artwork first.", true)
		return
	_draw()
	studio._request(value)


func _plan() -> void:
	_draw()
	var drawing: Artwork = studio.document
	if drawing.plan.is_empty():
		var suggestions := {
			"Building Studio": ["Walls and floor", "Roof and framing", "Windows and doors", "Decorations and shadows"],
			"Character Studio": ["Body silhouette", "Face and hair", "Clothing", "Equipment"],
			"Creature Studio": ["Body and head", "Limbs and other moving parts", "Surface detail", "Light and shadow"],
			"Equipment Studio": ["Outline and fit", "Materials and colors", "Fastenings and detail", "Light and shadow"],
			"Object Studio": ["Overall shape", "Moving pieces", "Surface details", "Light and shadow"],
			"Effects Studio": ["Bright core", "Halo or smoke", "Moving detail"],
		}
		var starting: Array = suggestions.get(last_workspace, [])
		if not starting.is_empty():
			_form("Use a starting plan?", "Use these suggestions", func(body: Node) -> Callable:
				body.add_child(UI.wrapped("You can edit or remove all of these steps. The plan leaves your drawing and layers as they are.", 14))
				body.add_child(UI.wrapped(", ".join(starting), 14))
				body.add_child(UI.button("Write my own plan", "Use the empty layer planner.", func() -> void:
					body.get_parent().hide()
					body.get_parent().queue_free()
					studio._request.call_deferred("layer_plan")
				))
				return func() -> bool:
					var steps: Array[Dictionary] = []
					for label in starting:
						steps.append({"name": label, "description": "", "done": false})
					drawing.set_plan(steps)
					studio._request.call_deferred("layer_plan")
					return true
			)
			return
	studio._request("layer_plan")


func _notes() -> void:
	_form("Colors, scale, and style notes", "Keep notes", func(body: Node) -> Callable:
		var title := _field(body, "Collection name", project.name, 100)
		var fields := {}
		for index in Project.NOTE_KEYS.size():
			var key: String = Project.NOTE_KEYS[index]
			fields[key] = _field(body, View.NOTES[index], project.notes.get(key, ""), 360)
		fields.colors.placeholder_text = "#A34264 #F7C580"
		fields.viewpoint.placeholder_text = "Front, side, top-down, angled, or your own"
		fields.intended_size.placeholder_text = "For example, a 2-meter door"
		body.add_child(UI.wrapped("These optional notes are shared by the studios using this collection. A finished image's size, the drawing size, and its intended size in a scene can differ.", 13))
		return func() -> bool:
			var values := {}
			for key in fields:
				values[key] = fields[key].text
			var okay := project.set_notes(title.text, values)
			if okay:
				refresh(true)
				notify("Kept the shared colors and notes.")
			return okay
	)


func _load_notes() -> void:
	studio._choose_file("Choose a collection with notes", FILTER, FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
		_work("Reading shared notes…", Project.read.bind(path), func(result: Dictionary) -> void:
			if result.has("error"):
				notify(result.error, true)
				return
			if project.notes.is_empty():
				project.set_notes(project.name, result.project.notes)
				notify("Copied shared notes into this collection.")
			else:
				_confirm("Replace this collection’s notes?", "The notes from the other collection will replace the current colors and style notes. Use Undo to recover them.", func() -> void:
					project.set_notes(project.name, result.project.notes)
					notify("Copied shared notes into this collection.")
				)
		)
	)


func _ai(reference: Image = null, name := "") -> void:
	if not studio._assisted.active.is_empty():
		studio._show_workspace("Create Artwork")
		return
	studio._assisted.leave_layer_request()
	ai_started = true
	studio._assisted._clear_pictures()
	studio._assisted._set_mode(2 if reference else 0)
	if reference:
		studio._assisted.set_source(reference, name)
	studio._assisted._prompt.text = ""
	studio._assisted._set_status("Describe your idea for %s. Choose online or offline to see what that provider can do." % last_workspace)
	studio._show_workspace("Create Artwork")


func _import(path: String, sketch: bool) -> void:
	var result := Pictures.open_picture(path)
	if result.has("error"):
		notify(result.error, true)
		return
	_protect_source(path)
	var drawing := Artwork.new(result.image.get_size())
	drawing.title = path.get_file().get_basename()
	drawing.protected_path = path
	if sketch:
		drawing.reference = {"image": result.image, "position": Vector2i.ZERO, "opacity": 0.7, "beside": true, "visible": true, "title": drawing.title}
	else:
		drawing.layers[0] = Artwork.make_layer("Imported picture", result.image)
	studio._install_document(drawing)
	_topic_opened()


func _reference_action(value: String) -> void:
	var row := _selected()
	if row.is_empty():
		return
	if value == "compare":
		var others := project.entries(view.kind()).filter(func(item: Dictionary) -> bool: return item.id != row.id)
		_form("Choose artwork to compare", "Compare", func(body: Node) -> Callable:
			var names := ["Current drawing"]
			for item in others:
				names.append(item.name)
			var choice := _pick(body, "Beside this picture", names)
			return func() -> bool:
				view.compare_id = "" if choice.selected == 0 else others[choice.selected - 1].id
				var key := "interface_mode" if last_workspace == "Icon & Interface Studio" else "subject_view"
				var index := 1 if key == "interface_mode" else 2
				view.layout_questions[key] = index
				view.visible_controls[key].select(index)
				refresh()
				return true
		)
		return
	var picture := _render_record(row)
	if not picture:
		notify("There is not enough memory to open the reference.", true)
		return
	if value == "ai_reference":
		_ai(picture, row.name)
	else:
		_draw()
		studio.document.set_reference({"image": picture, "position": Vector2i.ZERO, "opacity": 0.75, "visible": true, "beside": true, "title": row.name})
		studio._editor._refresh_layers()


func _selected() -> Dictionary:
	var row := project.item(view.selected)
	if row.is_empty():
		notify("Choose a saved piece first.", true)
	return row


func _protect_source(path: String) -> void:
	if not path.is_empty() and path not in _protected_sources:
		_protected_sources.append(path)


func safe_path(path: String) -> bool:
	var originals: Array[String] = _protected_sources.duplicate()
	if studio.document:
		originals.append(studio.document.protected_path)
		originals.append_array(studio.document.protected_images)
		originals.append(studio.document.path)
	originals.append(project.protected_path)
	for source in originals:
		if studio._same_path(path, source):
			return false
	return true


func _protect_drawing(drawing: Artwork) -> void:
	_protect_source(drawing.path)
	_protect_source(drawing.protected_path)
	for source in drawing.protected_images:
		_protect_source(source)


func notify(message: String, error := false) -> void:
	view.feedback(message, error)
	if not view.visible and studio._drawing_workspace():
		studio._editor.set_notice(message)
	elif error and not view.visible:
		studio._report_problem("Artwork collection", message)


func _work(message: String, work: Callable, completed: Callable) -> void:
	if _worker:
		notify("Wait for the current operation to finish.", true)
		return
	notify(message)
	_worker = Thread.new()
	_finished = completed
	if _worker.start(work) != OK:
		_worker = null
		_finished = Callable()
		notify("Could not start the operation. Close another app and try again.", true)


func _process(_delta: float) -> void:
	if _worker and not _worker.is_alive():
		var result: Variant = _worker.wait_to_finish()
		_worker = null
		var completed := _finished
		_finished = Callable()
		completed.call(result)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()


func _form(title: String, okay: String, supply: Callable) -> Window:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.ok_button_text = okay
	dialog.cancel_button_text = "Cancel"
	dialog.dialog_hide_on_ok = false
	var body := UI.column(dialog, 8)
	body.custom_minimum_size.x = 416
	var apply: Callable = supply.call(body)
	var error := UI.wrapped("", 13, UI.DANGER)
	body.add_child(error)
	dialog.confirmed.connect(func() -> void:
		project.issue = ""
		if apply.call():
			dialog.hide()
			dialog.queue_free()
		else:
			error.text = project.issue if not project.issue.is_empty() else "Check the values and try again."
			dialog.reset_size()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered_clamped()
	return dialog


func _confirm(title: String, body: String, proceed: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	var label := UI.wrapped(body, 14)
	label.custom_minimum_size.x = 410
	dialog.add_child(label)
	dialog.confirmed.connect(proceed)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered_clamped()


func _field(parent: Node, caption: String, initial: String, limit: int) -> LineEdit:
	var row := UI.row(parent, 6)
	var label := UI.label(caption, 13, UI.MUTED)
	label.custom_minimum_size.x = 121
	row.add_child(label)
	var field := LineEdit.new()
	field.name = caption.replace(" ", "")
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.text = initial
	field.max_length = limit
	row.add_child(field)
	return field


func _spin(parent: Node, caption: String, low: int, high: int, initial: int) -> SpinBox:
	var row := UI.row(parent, 8)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var field := SpinBox.new()
	field.name = caption.replace(" ", "")
	field.min_value = low
	field.max_value = high
	field.value = initial
	field.custom_minimum_size.x = 112
	row.add_child(field)
	return field


func _pick(parent: Node, caption: String, items: Array, index := 0) -> OptionButton:
	var row := UI.row(parent, 6)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var option := OptionButton.new()
	for item in items:
		option.add_item(item)
	option.select(index)
	row.add_child(option)
	return option


func axes() -> Vector2i:
	return [Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE][view.layout_questions.get("axes", 2)]


func refresh(list := false) -> void:
	if view.workspace.is_empty() or not view.visible:
		return
	_cache_pictures()
	if list:
		view.refresh_list(_thumbs)
	var row := project.item(view.selected)
	match view.workspace:
		"Terrain Studio": _terrain_preview()
		"Tileset Studio": _board_preview(row)
		"Connected Sections": _section_preview(row)
		"Icon & Interface Studio": _interface_preview(row)
		_: _subject_preview(row)


func _render_record(row: Dictionary, limit := 0, alt: Art = null) -> Image:
	var art: Art = alt if alt else row.art
	return _render_art(art, row.size, limit)


static func _render_art(art: Art, extent: Vector2i, limit := 0) -> Image:
	if limit == 0 or maxi(extent.x, extent.y) <= limit:
		if not Artwork.memory_available(Artwork.pixel_bytes(extent) * 2):
			return null
		var drawing := art.restore(extent, false)
		return drawing.composite() if drawing else null
	return Render.picture({"frames": [{"art": art, "poses": {}}], "links": {}}, 0, extent, limit)


func _cache_pictures() -> void:
	var kept := {}
	for row in project.records:
		var art: Art = row.art
		var signature := [art.get_instance_id(), row.size]
		for frame in row.clip:
			signature.append_array([frame.art.get_instance_id(), frame.ms])
		var cached: Dictionary = _thumbs.get(row.id, {})
		if cached.get("key", []) != signature:
			var clip: Array = []
			var duration := 0
			for frame in row.clip:
				var image := _render_record(row, 96, frame.art)
				if image:
					clip.append({"texture": Preview.texture_for(image), "ms": frame.ms})
					duration += frame.ms
			cached = {"key": signature, "texture": Preview.texture_for(_render_record(row, 156)), "clip": clip, "duration": duration}
		kept[row.id] = cached
	_thumbs = kept


func _thumb(id: String) -> Texture2D:
	return _thumbs.get(id, {}).get("texture")


func _current_preview() -> Texture2D:
	var drawing: Artwork = studio.document
	var key := [drawing.get_instance_id(), drawing.revision_number()] if drawing else []
	if _source_key != key:
		_source_key = key
		_drawing_texture = Preview.texture_for(Pixels.sample(drawing))
	return _drawing_texture


func _terrain_preview() -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		view.preview.update_view("repeat")
		view.detail("Draw or import the texture you want to repeat. You can work with any surface.")
		return
	var axis := axes()
	var marks := bool(view.layout_questions.get("seams", true))
	var edge_key := [drawing.get_instance_id(), drawing.revision_number(), axis, marks]
	if _repeat_key != edge_key:
		_repeat_key = edge_key
		_repeat_info = {
			"marks_x": Pixels.edge_marks(drawing, true) if marks and axis.x else PackedInt32Array(),
			"marks_y": Pixels.edge_marks(drawing, false) if marks and axis.y else PackedInt32Array(),
		}
	var count := 2 + int(view.layout_questions.get("repeats", 1))
	var options := {"texture": _current_preview(), "measured": drawing.dimensions, "repeats": Vector2i.ONE + axis * (count - 1), "grid": view.layout_questions.get("grid", true)}
	options.merge(_repeat_info)
	view.preview.update_view("repeat", options)
	var note := "The drawing stays %d × %d pixels. " % [drawing.dimensions.x, drawing.dimensions.y]
	if marks:
		note += "%d edge differences marked. Look at the repeated picture to see which joins need painting." % (_repeat_info.marks_x.size() + _repeat_info.marks_y.size())
	else:
		note += "Edge markers are hidden."
	view.detail(note)


func _board_preview(row: Dictionary) -> void:
	var problems := project.conflicts()
	var zoom: int = [50, 75, 100, 150, 200][view.layout_questions.get("magnification", 2)]
	view.preview.update_view("board", {"board": project.board, "board_size": project.board_size, "tile_size": project.tile_size,
		"objects": project.objects, "pictures": _thumbs, "conflicts": problems, "grid": view.layout_questions.get("tile_grid", true), "zoom": zoom})
	var text := "Tile size %d × %d px  ·  %d × %d test area" % [project.tile_size.x, project.tile_size.y, project.board_size.x, project.board_size.y]
	if not row.is_empty():
		text += "  ·  " + str(row.name)
		if row.kind == "tile":
			text += "\nTop %s   Right %s   Bottom %s   Left %s" % row.edges.map(func(edge: String) -> String: return "—" if edge.is_empty() else edge)
	if not problems.is_empty():
		text += "\n%d placed cells have an edge label that differs from its neighbor." % problems.size()
	view.detail(text)


func _board_event(at: Vector2i, phase: String) -> void:
	if _worker:
		return
	if phase == "end":
		project.finish_board_stroke()
		return
	var tool: String = BRUSHES[view.layout_questions.get("paint", 0)]
	if phase == "start":
		project.begin_board_stroke()
	elif tool in ["fill", "replace"]:
		return
	var okay := project.paint(at, view.selected, tool, view.layout_questions.get("match", false))
	view.preview.failed_at = Vector2i(-1, -1) if okay else at
	if not okay and not project.issue.is_empty():
		notify(project.issue, true)
	elif phase == "start":
		notify("Updated the temporary test area. Undo can restore the previous arrangement.")
	_board_preview(project.item(view.selected))


func _select_section(id: String) -> void:
	view.set_selected(id)
	refresh()


func _neighbor(row: Dictionary) -> Dictionary:
	var tests := Project.section_checks(project.entries("section"))
	var first := {}
	for pair in tests.neighbors:
		if row.id not in pair:
			continue
		var next := project.item(pair[1] if pair[0] == row.id else pair[0])
		if next.id == view.compare_id:
			return next
		if first.is_empty():
			first = next
	return first


func _choose_neighbor() -> void:
	var row := _selected()
	if row.is_empty():
		return
	var options: Array = []
	for pair in Project.section_checks(project.entries("section")).neighbors:
		if row.id in pair:
			options.append(project.item(pair[1] if pair[0] == row.id else pair[0]))
	if options.is_empty():
		notify("This section needs a touching neighbor before the edges can be compared.", true)
		return
	_form("Choose a neighboring section", "Compare these sections", func(body: Node) -> Callable:
		var pick := _pick(body, "Neighbor", options.map(func(item: Dictionary) -> String: return item.name))
		return func() -> bool:
			view.compare_id = options[pick.selected].id
			_pick_preview("section_mode", 1)
			refresh()
			return true
	)


func _section_preview(row: Dictionary) -> void:
	var sections := project.entries("section")
	var tests := Project.section_checks(sections)
	var together: Array = []
	for section in sections:
		together.append({"id": section.id, "name": section.name, "rect": section.rect, "texture": _thumb(section.id)})
	var detail := "%d section(s)  ·  %d shared edges  ·  %d overlapping pairs  ·  %d uncovered positions in the overview" % [sections.size(), tests.neighbors.size(), tests.overlaps, tests.gaps]
	if not row.is_empty():
		detail += "\n%s  ·  %d × %d drawing at (%d, %d)  ·  footprint %d × %d" % [row.name, row.size.x, row.size.y, row.rect.position.x, row.rect.position.y, row.rect.size.x, row.rect.size.y]
		if view.layout_questions.get("section_mode", 0) == 1:
			var beside := _neighbor(row)
			if not beside.is_empty():
				var count := _section_edge_difference(row, beside)
				view.preview.update_view("pair", {"texture": _thumb(row.id), "next": _thumb(beside.id), "left_label": row.name, "right_label": beside.name})
				view.detail(detail + ("\n%d samples differ along the shared edge with %s." % [count, beside.name] if count >= 0 else "\nThe shared edge could not be checked with the available memory."))
				return
			detail += "\nThis section does not touch another. Adjust its position to compare a shared edge."
	view.preview.update_view("sections", {"sections": together, "active": view.selected})
	view.detail(detail)


static func _edge_strip(drawing: Artwork, footprint: Rect2i, span: Vector2i, vertical: bool, end_edge: bool) -> Image:
	var length := footprint.size.y if vertical else footprint.size.x
	var offset := footprint.position.y if vertical else footprint.position.x
	var pixels := drawing.dimensions.y if vertical else drawing.dimensions.x
	var first := clampi(floori(float(span.x - offset) * pixels / length), 0, pixels - 1)
	var last := clampi(ceili(float(span.y - offset) * pixels / length), first + 1, pixels)
	if vertical:
		return drawing.composite_region(Rect2i(drawing.dimensions.x - 1 if end_edge else 0, first, 1, last - first))
	return drawing.composite_region(Rect2i(first, drawing.dimensions.y - 1 if end_edge else 0, last - first, 1))


static func _section_edge_difference(first: Dictionary, next: Dictionary) -> int:
	var a: Rect2i = first.rect
	var b: Rect2i = next.rect
	var vertical := a.end.x == b.position.x or b.end.x == a.position.x
	var span := Vector2i(maxi(a.position.y, b.position.y), mini(a.end.y, b.end.y)) if vertical else Vector2i(maxi(a.position.x, b.position.x), mini(a.end.x, b.end.x))
	if span.y <= span.x:
		return -1
	var low := a.position.x < b.position.x if vertical else a.position.y < b.position.y
	var one: Artwork = first.art.restore(first.size, false)
	var two: Artwork = next.art.restore(next.size, false)
	if not one or not two:
		return -1
	return Pixels.compare_strips(_edge_strip(one, a, span, vertical, low), _edge_strip(two, b, span, vertical, not low)).size()


func _interface_preview(row: Dictionary) -> void:
	var mode: int = view.layout_questions.get("interface_mode", 0)
	view.visible_controls["show_size"].get_parent().visible = mode == 0
	var drawing: Artwork = studio.document
	if row.is_empty() and not drawing:
		view.preview.update_view("picture")
		view.detail("Draw an icon or decorative frame, then keep a copy to save its resize regions.")
		return
	var extent: Vector2i = drawing.dimensions if row.is_empty() else row.size
	var texture: Texture2D = _current_preview() if row.is_empty() else _thumb(row.id)
	var name: String = "Current drawing" if row.is_empty() else row.name
	if mode == 2 and not row.is_empty() and not row.panel.is_empty():
		var target := _target_size(row)
		var result: Image
		var side := maxi(target.x, target.y)
		# Downsample only the preview. Exact region boundaries are used by the export.
		if side <= 1024:
			result = Pixels.panel_picture(_render_record(row), target, row.panel.borders, row.panel.repeat_edges, row.panel.repeat_center)
		else:
			result = _small_panel(row, target)
		view.preview.update_view("panel", {"texture": texture, "next": Preview.texture_for(result), "measured": extent, "borders": row.panel.borders, "left_label": "Original", "right_label": "%d × %d preview" % [target.x, target.y], "right_size": target, "background": view.layout_questions.get("interface_background", 0)})
		view.detail("%s  ·  The marked corners stay fixed. Edges %s and the center %s." % [name, "repeat" if row.panel.repeat_edges else "stretch", "repeats" if row.panel.repeat_center else "stretches"] if result else "Choose a target large enough for all four corners.")
	elif mode == 1:
		_compare_picture(row, texture, name)
	else:
		var size_to_show: int = [16, 24, 32, 48, 64, 96, 128, 0][view.layout_questions.get("show_size", 3)]
		view.preview.update_view("picture", {"texture": texture, "measured": extent, "shown": size_to_show, "label": name, "background": view.layout_questions.get("interface_background", 0)})
		view.detail("Original drawing %d × %d px. %s" % [extent.x, extent.y, "Mark corners and edges to preview a resizable panel." if mode == 2 else "Display sizes leave the drawing and export size unchanged."])


func _small_panel(row: Dictionary, target: Vector2i) -> Image:
	var image := _render_record(row, 420)
	if not image:
		return null
	var scale := minf(420.0 / maxi(target.x, target.y), 1)
	var size := Vector2i((Vector2(target) * scale).round()).max(Vector2i.ONE)
	var source := Vector2i((Vector2(row.size) * scale).round()).max(Vector2i.ONE)
	if maxi(source.x, source.y) > 420:
		image = _render_record(row)
	if not image:
		return null
	image.resize(source.x, source.y, Image.INTERPOLATE_NEAREST)
	var marks: Array = row.panel.borders.map(func(part: Variant) -> int: return floori(float(part) * scale))
	if not Pixels.valid_borders(source, marks) or not Pixels.valid_borders(size, marks):
		return null
	return Pixels.panel_picture(image, size, marks, row.panel.repeat_edges, row.panel.repeat_center)


func _subject_preview(row: Dictionary) -> void:
	var show: int = view.layout_questions.get("subject_view", 0)
	var use_saved := show > 0 and not row.is_empty()
	var title: String = row.name if use_saved else "Current drawing"
	var texture: Texture2D = _thumb(row.id) if use_saved else _current_preview()
	if show == 2:
		_compare_picture(row, texture, title)
		return
	var drawing: Artwork = studio.document
	var extent: Vector2i = row.size if use_saved else (drawing.dimensions if drawing else Vector2i.ZERO)
	view.preview.update_view("picture", {"texture": texture, "measured": extent, "label": title})
	var notes := PackedStringArray()
	for key in ["viewpoint", "light", "intended_size"]:
		if project.notes.has(key):
			notes.append(project.notes[key])
	var extra := "  ·  " + "  ·  ".join(notes) if not notes.is_empty() else ""
	view.detail("%d × %d drawing pixels%s" % [extent.x, extent.y, extra] if extent != Vector2i.ZERO else "Start from a drawing, a picture or sketch, a description, or artwork you already saved.")


func _compare_picture(row: Dictionary, first: Texture2D, title: String) -> void:
	var other := project.item(view.compare_id)
	var use_other: bool = not other.is_empty() and other.id != row.get("id", "")
	view.preview.update_view("pair", {"texture": first, "next": _thumb(other.id) if use_other else _current_preview(),
		"left_label": title, "right_label": other.name if use_other else "Current drawing",
		"background": view.layout_questions.get("interface_background", 0) if last_workspace == "Icon & Interface Studio" else 0})
	view.detail("Compare silhouette, color, light, padding, and apparent scale. This comparison keeps each drawing's own pixels.")


func _size_form(kind: String) -> void:
	var is_tile := kind == "tile_size"
	var is_board := kind == "board_size"
	if is_tile and not project.entries("tile").is_empty():
		notify("This collection already has tiles. Make a new collection for different tile dimensions.", true)
		return
	var row := project.item(view.selected)
	if not is_tile and not is_board and (row.is_empty() or row.panel.is_empty()):
		notify("Keep a picture and mark its corners and edges first.", true)
		return
	var extent: Vector2i = project.tile_size if is_tile else (project.board_size if is_board else _target_size(row))
	var title := "Tile dimensions" if is_tile else ("Temporary test area" if is_board else "Try a panel size")
	_form(title, "Use this size", func(body: Node) -> Callable:
		var top := Project.MAX_BOARD if is_board else Artwork.MAX_SIDE
		var width := _spin(body, "Width", 1, top, extent.x)
		var height := _spin(body, "Height", 1, top, extent.y)
		if is_tile:
			var sizes := [Vector2i(16, 16), Vector2i(24, 24), Vector2i(32, 32), Vector2i(48, 32), Vector2i(64, 64), Vector2i(128, 128)]
			var preset := _pick(body, "Size suggestions", ["Custom", "16 × 16", "24 × 24", "32 × 32", "48 × 32", "64 × 64", "128 × 128"])
			preset.item_selected.connect(func(index: int) -> void:
				if index > 0:
					width.value = sizes[index - 1].x
					height.value = sizes[index - 1].y
			)
		if not is_tile and not is_board:
			body.add_child(UI.wrapped("The original drawing and its marked regions stay the same. Export a separate copy to use this size.", 13))
		return func() -> bool:
			var size := Vector2i(width.value, height.value)
			var okay := true
			if is_tile:
				okay = project.set_tile_size(size)
			elif is_board:
				okay = project.set_board_size(size)
			elif not Pixels.valid_borders(size, row.panel.borders):
				project.issue = "Leave at least one pixel in the center and space for the four fixed corners."
				okay = false
			else:
				_panel_target = size
				_pick_preview("interface_mode", 2)
			refresh(true)
			return okay
	)


func _pick_preview(key: String, index: int) -> void:
	view.layout_questions[key] = index
	if view.visible_controls.has(key):
		view.visible_controls[key].select(index)


func _target_size(row: Dictionary) -> Vector2i:
	if _panel_target != Vector2i.ZERO and Pixels.valid_borders(_panel_target, row.panel.get("borders", [])):
		return _panel_target
	var native: Vector2i = row.size
	return (native + Vector2i(maxi(12, native.x / 2), maxi(8, native.y / 3))).min(Vector2i.ONE * Artwork.MAX_SIDE)


func _blank_tile() -> void:
	var drawing := Artwork.new(project.tile_size)
	drawing.title = "New tile"
	_open_draft(drawing, "tile", {})


func _capture_current(kind: String) -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		notify("Draw, import, or open artwork first.", true)
		return
	studio._editor.canvas.finish_gesture()
	if kind == "tile" and drawing.dimensions != project.tile_size:
		if not project.entries("tile").is_empty():
			notify("This drawing is a different size. Change the drawing space or start a collection with the tile size you want.", true)
			return
		_confirm("Use this drawing’s size for tiles?", "Each tile will be %d × %d pixels. Your current drawing keeps its layers and size." % [drawing.dimensions.x, drawing.dimensions.y], func() -> void:
			_capture_drawing(drawing, kind, {}, true)
		)
		return
	_capture_drawing(drawing, kind)


func keep_library_object(drawing: Artwork) -> void:
	studio._show_workspace("Tileset Studio")
	_capture_drawing(drawing, "object")


func _capture_drawing(drawing: Artwork, kind: String, replace: Dictionary = {}, adopt_tile_size := false) -> bool:
	var captured := Art.capture(drawing)
	if captured.has("error"):
		notify(captured.error, true)
		return false
	_protect_drawing(drawing)
	var good := false
	if replace.is_empty():
		var at := Vector2i.ZERO
		if kind == "section":
			for entry in project.entries("section"):
				at.x = maxi(at.x, entry.rect.end.x)
		var row := Project.entry(kind, drawing.title, drawing.dimensions, captured.art, at)
		good = project.add_tiles_at_size([row], drawing.dimensions) if adopt_tile_size else project.add_many([row])
		if good:
			view.selected = row.id
	else:
		var changes := {"art": captured.art, "size": drawing.dimensions}
		if not replace.panel.is_empty() and not Pixels.valid_borders(drawing.dimensions, replace.panel.borders):
			notify("Keep enough room for the saved corners, or keep the edit as a separate picture.", true)
			return false
		good = project.change(replace.id, changes)
		view.selected = replace.id
	if not good:
		notify(project.issue, true)
		return false
	if kind == "tile" and view.workspace == "Terrain Studio":
		var selected := view.selected
		studio._show_workspace("Tileset Studio")
		view.selected = selected
	refresh(true)
	notify("Kept an editable copy in the collection.")
	return true


func _edit(with_neighbor: bool) -> void:
	var row := _selected()
	if row.is_empty():
		return
	var before := project
	studio._protect_changes(func() -> void:
		if before != project or project.item(row.id).is_empty():
			notify("Choose the saved piece again.", true)
			return
		var drawing: Artwork = row.art.restore(row.size)
		if not drawing:
			notify("Could not open these layers. Close another app or try a smaller drawing.", true)
			return
		if with_neighbor:
			var adjacent := _neighbor(row)
			var image := _render_record(adjacent) if not adjacent.is_empty() else null
			if not image:
				notify("Choose a section with a readable neighbor.", true)
				return
			drawing.reference = {"image": image, "title": adjacent.name, "position": Vector2i.ZERO, "beside": true, "opacity": 0.8, "visible": true}
		drawing.title = row.name
		_open_draft(drawing, row.kind, row)
	)


func _open_draft(drawing: Artwork, kind: String, row: Dictionary) -> void:
	if studio._animation.draft:
		notify("Keep or close the animation picture before opening a collection piece.", true)
		return
	draft = {"drawing": drawing, "kind": kind, "row": row, "project": project}
	topic_drawing = drawing
	studio._install_document(drawing)
	configure_editor(drawing)
	studio._editor.set_notice("Edit this copy, then choose Keep in collection. You can also save a separate drawing file.")


func keep_draft() -> void:
	if draft.is_empty() or _worker:
		return
	var drawing: Artwork = draft.drawing
	if drawing != studio.document:
		return
	studio._editor.canvas.finish_gesture()
	var row: Dictionary = draft.row
	if draft.project != project or (not row.is_empty() and project.item(row.id).get("art") != row.art):
		notify("The saved piece changed while you worked. You can save this separately or keep it as a new copy.", true)
		return
	if _capture_drawing(drawing, draft.kind, project.item(row.id) if not row.is_empty() else {}):
		if drawing.path.is_empty():
			drawing.mark_clean()
		draft = {}
		studio._editor._refresh_layers(false)
		studio._show_workspace(last_workspace)
		refresh(true)


func _details() -> void:
	var row := _selected()
	if row.is_empty():
		return
	_form("Name and describe this artwork", "Keep details", func(body: Node) -> Callable:
		var name_field := _field(body, "Name", row.name, 80)
		var tag := _field(body, "Tag", row.tag, 80)
		var description := _field(body, "Description", row.description, 500)
		var inputs: Array[Control] = []
		if row.kind == "tile":
			body.add_child(UI.wrapped("Type the same label on sides that can touch. Leave a side blank if it has no planned connection. Use the same tag for tiles the test can swap automatically.", 13))
			for side in 4:
				inputs.append(_field(body, ["Top", "Right", "Bottom", "Left"][side], row.edges[side], 60))
		elif row.kind == "section":
			body.add_child(UI.wrapped("The footprint is the space this section takes in the overview. The editable drawing can have more pixels than its footprint.", 13))
			for field in [["Left position", -16384, 16384, row.rect.position.x], ["Top position", -16384, 16384, row.rect.position.y], ["Footprint width", 1, 4096, row.rect.size.x], ["Footprint height", 1, 4096, row.rect.size.y]]:
				inputs.append(_spin(body, field[0], field[1], field[2], field[3]))
		return func() -> bool:
			var values := {"name": name_field.text.strip_edges(), "tag": tag.text.strip_edges(), "description": description.text.strip_edges()}
			if row.kind == "tile":
				values.edges = inputs.map(func(field: LineEdit) -> String: return field.text.strip_edges())
			elif row.kind == "section":
				values.rect = Rect2i(inputs[0].value, inputs[1].value, inputs[2].value, inputs[3].value)
			var okay := project.change(row.id, values)
			if okay:
				refresh(true)
				notify("Kept the artwork details.")
			return okay
	)


func _record_action(value: String) -> void:
	var row := _selected()
	if row.is_empty():
		return
	match value:
		"duplicate":
			var copy := row.duplicate(true)
			copy.id = Details.new_id()
			copy.name = (str(row.name) + " copy").left(80)
			if project.add_many([copy]):
				view.selected = copy.id
				refresh(true)
				notify("Made an independent copy. This copy keeps its own edits.")
			else:
				notify(project.issue, true)
		"up", "down":
			if project.reorder(row.id, -1 if value == "up" else 1):
				refresh(true)
		"remove":
			_confirm("Remove this artwork from the collection?", "The selected copy and its placements in the temporary test area will be removed. Use Undo to restore them.", func() -> void:
				project.remove(row.id)
				refresh(true)
				notify("Removed this copy from the collection.")
			)


func _split() -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		notify("Open the overview drawing first.", true)
		return
	_form("Divide the current drawing", "Make editable sections", func(body: Node) -> Callable:
		body.add_child(UI.wrapped("Work on each section separately. All layers in the overview are preserved. Choose up to 64 sections.", 13))
		var across := _spin(body, "Columns", 1, mini(32, drawing.dimensions.x), mini(2, drawing.dimensions.x))
		var down := _spin(body, "Rows", 1, mini(32, drawing.dimensions.y), mini(2, drawing.dimensions.y))
		return func() -> bool:
			var cells := Pixels.split_grid(drawing.dimensions, int(across.value), int(down.value))
			if cells.is_empty() or cells.size() + project.records.size() > Project.MAX_RECORDS:
				project.issue = "Choose fewer rows or columns to fit this collection."
				return false
			var copy: Artwork = drawing.copy_for_variation()
			if not copy:
				project.issue = "There is not enough memory to divide this artwork. Close another app and try again."
				return false
			_protect_drawing(drawing)
			_work("Copying editable artwork sections…", _split_drawing.bind(copy, cells, int(across.value)), func(result: Dictionary) -> void:
				if result.has("error") or not project.add_many(result.get("records", [])):
					notify(result.get("error", project.issue), true)
					return
				view.selected = result.records[0].id
				refresh(true)
				notify("Divided the overview into %d editable sections." % cells.size())
			)
			return true
	)


static func _split_drawing(drawing: Artwork, cells: Array[Rect2i], across: int) -> Dictionary:
	var records: Array = []
	var bytes := 0
	for index in cells.size():
		var area := cells[index]
		var piece := Pixels.slice(drawing, area)
		if not piece:
			return {"error": "A section needed more working memory. Close another app or choose smaller sections."}
		var result := Art.capture(piece)
		if result.has("error"):
			return result
		var art: Art = result.art
		bytes += art.bytes
		if bytes > Project.MAX_BYTES:
			return {"error": "The divided sections are too large for one collection. Divide a smaller overview first."}
		records.append(Project.entry("section", "Section %d, %d" % [1 + index % across, 1 + index / across], area.size, art, area.position))
	return {"records": records}


func _replace_section() -> void:
	var row := _selected()
	if row.is_empty():
		return
	studio._choose_file("Open a separately edited section", DRAWING_FILTER + "\n" + PICTURE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _read_replacement.bind(row))


func _read_replacement(path: String, row: Dictionary) -> void:
	_confirm("Replace %s in the arrangement?" % row.name, "The new artwork can have a different drawing size. Its position and footprint stay the same. Use Undo to restore the previous section.", func() -> void:
		_work("Reading the new section…", _read_artwork.bind(path), func(result: Dictionary) -> void:
			if result.has("error"):
				notify(result.error, true)
				return
			_protect_source(path)
			_capture_drawing(result.drawing, "section", row)
		)
	)


static func _read_artwork(path: String) -> Dictionary:
	if path.get_extension().to_lower() in ["pixelstudio", "pixelpiece", "pixelassembly"]:
		var loaded := Artwork.load_project(path)
		return {"error": "Could not read the editable artwork."} if loaded.has("error") else {"drawing": loaded.document}
	var loaded := Pictures.open_picture(path)
	if loaded.has("error"):
		return loaded
	var drawing := Artwork.new(loaded.image.get_size())
	drawing.title = path.get_file().get_basename()
	drawing.protected_path = path
	drawing.layers[0] = Artwork.make_layer("Imported picture", loaded.image)
	return {"drawing": drawing}


func _import_sheet(path: String) -> void:
	var loaded := Pictures.open_picture(path)
	if loaded.has("error"):
		notify(loaded.error, true)
		return
	var dialog := Sheet.new()
	dialog.source = loaded.image
	dialog.initial_cell = project.tile_size
	dialog.import_pictures = func(cells: Array[Rect2i]) -> void:
		if cells.size() + project.records.size() > Project.MAX_RECORDS:
			notify("Choose fewer tiles to fit this collection.", true)
			return
		_work("Cutting editable tiles from the sheet…", _tiles_from_sheet.bind(loaded.image, cells, path.get_file().get_basename()), func(result: Dictionary) -> void:
			if result.has("error") or not project.add_tiles_at_size(result.get("records", []), result.get("size", Vector2i.ZERO)):
				notify(result.get("error", project.issue), true)
				return
			_protect_source(path)
			view.selected = result.records[0].id
			refresh(true)
			notify("Imported %d editable tiles." % cells.size())
		)
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(850, 555))


static func _tiles_from_sheet(source: Image, cells: Array[Rect2i], heading: String) -> Dictionary:
	var records: Array = []
	var size := Vector2i.ZERO
	var bytes := 0
	for index in cells.size():
		var area := cells[index]
		if index == 0:
			size = area.size
		if area.size != size or not Rect2i(Vector2i.ZERO, source.get_size()).encloses(area):
			return {"error": "Choose picture rectangles with the same width and height inside the sheet."}
		var drawing := Artwork.new(size)
		drawing.layers[0] = Artwork.make_layer("Sheet artwork", source.get_region(area))
		var capture := Art.capture(drawing)
		if capture.has("error"):
			return capture
		var art: Art = capture.art
		bytes += art.bytes
		if bytes > Project.MAX_BYTES:
			return {"error": "These tiles are too large to fit together. Select a smaller group."}
		records.append(Project.entry("tile", heading.left(65) + " %d" % (index + 1), size, art))
	return {"records": records, "size": size}


func _clip() -> void:
	var row := _selected()
	if row.get("kind") != "tile":
		notify("Choose a tile to animate in the test area.", true)
		return
	studio._choose_file("Choose a saved animation of the tile’s size", "*.pixelmotion ; Editable animation", FileDialog.FILE_MODE_OPEN_FILE, func(path: String) -> void:
		_work("Opening the tile animation…", Motion.load_file.bind(path), _choose_clip.bind(row, path))
	)


func _choose_clip(result: Dictionary, row: Dictionary, path: String) -> void:
	if result.has("error"):
		notify(result.error, true)
		return
	var animation: Motion = result.project
	if animation.dimensions != row.size:
		notify("The animation drawing size must match the tile size.", true)
		return
	_form("Choose a movement for the tile", "Use this movement", func(body: Node) -> Callable:
		var choice := _pick(body, "Movement", animation.sequences.map(func(item: Dictionary) -> String: return item.name + " · " + item.direction))
		body.add_child(UI.wrapped("A tile can use up to 24 pictures. A copy of the movement is stored in this collection so the test works without the original animation file.", 13))
		return func() -> bool:
			var movement: Dictionary = animation.sequences[choice.selected]
			if movement.frames.size() > Project.MAX_FRAMES:
				project.issue = "Choose a movement with 24 pictures or fewer."
				return false
			_work("Preparing animated tile pictures…", _motion_frames.bind(movement, animation.dimensions), func(frames: Dictionary) -> void:
				if frames.has("error") or not project.change(row.id, {"clip": frames.get("clip", [])}):
					notify(frames.get("error", project.issue), true)
					return
				_protect_source(path)
				refresh(true)
				notify("The tile now plays this movement in the test area.")
			)
			return true
	)


static func _motion_frames(movement: Dictionary, extent: Vector2i) -> Dictionary:
	var frames: Array = []
	var bytes := 0
	for index in movement.frames.size():
		var drawing := Render.editable(movement, index, extent, {}, false)
		if not drawing:
			return {"error": "A picture needed more memory. Try a smaller animation."}
		var captured := Art.capture(drawing)
		if captured.has("error"):
			return captured
		var art: Art = captured.art
		bytes += art.bytes
		if bytes > Project.MAX_BYTES:
			return {"error": "The animated tile needs more storage than one collection can hold."}
		frames.append({"art": art, "ms": movement.frames[index].ms})
	return {"clip": frames}


func _offset(for_ai: bool) -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		notify("Draw or import a texture first.", true)
		return
	var chosen := axes()
	var half := (drawing.dimensions / 2) * chosen
	_form("Bring the outer edges into the middle", "Make shifted copy", func(body: Node) -> Callable:
		var x := _spin(body, "Move across", -drawing.dimensions.x, drawing.dimensions.x, half.x)
		var y := _spin(body, "Move down", -drawing.dimensions.y, drawing.dimensions.y, half.y)
		body.add_child(UI.wrapped("Pixels that pass one edge come in from the opposite edge. The new copy keeps its editable layers, so you can paint over the old join.", 13))
		return func() -> bool:
			var delta := Vector2i(x.value, y.value)
			studio._protect_changes.call_deferred(func() -> void:
				var result := _shifted_copy(drawing, delta)
				if result.has("error"):
					notify(result.error, true)
					return
				studio._install_document(result.drawing)
				_topic_opened()
				studio._editor.set_notice("The old edges now meet inside the copy. Paint the join, then return to Terrain Studio to compare.")
				if for_ai:
					studio._layer_work.action("ai_variation")
			)
			return true
	)


static func _shifted_copy(drawing: Artwork, delta: Vector2i) -> Dictionary:
	var target := Artwork.new(drawing.dimensions)
	target.title = drawing.title + " shifted copy"
	target.protected_path = drawing.path if not drawing.path.is_empty() else drawing.protected_path
	target.protected_images = drawing.protected_images.duplicate()
	target.layers.clear()
	target.reference = drawing.reference.duplicate()
	target.plan.assign(drawing.plan.duplicate(true))
	target.asset = drawing.asset.duplicate(true)
	target.placements = drawing.placements.duplicate(true)
	for row in [target.asset] + target.placements.values():
		if row.has("pivot"):
			row.pivot = Details.packed(_wrap_point(Details.pair(row.pivot) + delta, target.dimensions))
		for mark in row.get("points", []):
			mark.pixel = Details.packed(_wrap_point(Details.pair(mark.pixel) + delta, target.dimensions))
		if row.has("position"):
			row.position = Details.packed(_wrap_point(Details.pair(row.position) + delta, target.dimensions))
	var total := 0
	for layer in drawing.layers:
		var ink := Artwork.layer_ink_bounds(layer)
		var image: Image
		var at := Vector2i.ZERO
		if ink.has_area():
			at = _wrap_point(ink.position + delta, drawing.dimensions)
			var wraps := at.x + ink.size.x > drawing.dimensions.x or at.y + ink.size.y > drawing.dimensions.y
			var space := Artwork.pixel_bytes(drawing.dimensions if wraps else ink.size)
			if total + space > Artwork.LAYER_BYTES_LIMIT or not Artwork.memory_available(space * (4 if wraps else 2)):
				return {"error": "This shifted copy needs more memory. Try fewer or smaller layers."}
			if wraps:
				var full := Pixels.wrap_image(Artwork.layer_region(layer, Rect2i(Vector2i.ZERO, drawing.dimensions)), delta)
				var visible := full.get_used_rect()
				at = visible.position
				image = full.get_region(visible)
			else:
				image = Artwork.layer_region(layer, ink)
			total += Artwork.pixel_bytes(image.get_size())
		target.layers.append(Artwork.make_layer(layer.name, image, layer.visible, layer.opacity, layer.locked, at, layer.group))
	target.selected = drawing.selected
	return {"drawing": target}


static func _wrap_point(point: Vector2i, size: Vector2i) -> Vector2i:
	return Vector2i(posmod(point.x, size.x), posmod(point.y, size.y))


func _borders() -> void:
	var row := _selected()
	if row.is_empty():
		return
	_form("Mark the parts of a resizable frame", "Keep marked regions", func(body: Node) -> Callable:
		var sample := UI.art_preview(_render_record(row, 144), Vector2(180, 94))
		body.add_child(sample)
		body.add_child(UI.wrapped("Count pixels from each side to mark the borders. Where two borders meet, the corner keeps its original size. Edges and the middle can repeat or stretch.", 13))
		var borders: Array = row.panel.get("borders", [row.size.x / 4, row.size.y / 4, row.size.x / 4, row.size.y / 4])
		var fields: Array[SpinBox] = []
		for index in 4:
			fields.append(_spin(body, ["Left border", "Top border", "Right border", "Bottom border"][index], 0, (row.size.x if index % 2 == 0 else row.size.y) - 1, borders[index]))
		var edge := _pick(body, "Edges", ["Stretch", "Repeat"], 1 if row.panel.get("repeat_edges", false) else 0)
		var center := _pick(body, "Center", ["Stretch", "Repeat"], 1 if row.panel.get("repeat_center", false) else 0)
		return func() -> bool:
			var values := fields.map(func(field: SpinBox) -> int: return int(field.value))
			if not Pixels.valid_borders(row.size, values):
				project.issue = "Leave at least one center pixel across and down."
				return false
			var okay := project.change(row.id, {"panel": {"borders": values, "repeat_edges": edge.selected == 1, "repeat_center": center.selected == 1}})
			if okay:
				_panel_target = Vector2i.ZERO
				_pick_preview("interface_mode", 2)
				refresh(true)
			return okay
	)


func _glow() -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		notify("Start a drawing for the effect first.", true)
		return
	_form("Paint a glow layer", "Add editable glow", func(body: Node) -> Callable:
		body.add_child(UI.wrapped("Pick a color for the middle and one for the fading edge. Place the middle of the glow by measuring from the top and left of the drawing.", 13))
		var preview := TextureRect.new()
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.custom_minimum_size = Vector2(112, 86)
		body.add_child(preview)
		var center := _color(body, "Middle color", Color("#fff0a4"))
		var edge := _color(body, "Outer color", Color("#ff6939"))
		var x := _spin(body, "Center from left", 0, drawing.dimensions.x - 1, drawing.dimensions.x / 2)
		var y := _spin(body, "Center from top", 0, drawing.dimensions.y - 1, drawing.dimensions.y / 2)
		var w := _spin(body, "Width", 1, mini(768, drawing.dimensions.x), mini(44, drawing.dimensions.x))
		var h := _spin(body, "Height", 1, mini(768, drawing.dimensions.y), mini(44, drawing.dimensions.y))
		var opacity := _spin(body, "Strength in percent", 1, 100, 80)
		var paint := func(_unused: Variant) -> void:
			var ratio := minf(1, 84.0 / maxf(w.value, h.value))
			var extent := Vector2i(Vector2(w.value, h.value) * ratio).max(Vector2i.ONE)
			preview.texture = Preview.texture_for(glow_image(extent, center.color, edge.color, opacity.value / 100))
		for field in [w, h, opacity]:
			field.value_changed.connect(paint)
		center.color_changed.connect(paint)
		edge.color_changed.connect(paint)
		paint.call(null)
		return func() -> bool:
			var extent := Vector2i(w.value, h.value)
			var at := Vector2i(x.value, y.value) - extent / 2
			var pixels := glow_image(extent, center.color, edge.color, opacity.value / 100)
			var issue := drawing.add_piece(pixels, at, "Soft glow", 1.0, true)
			if not issue.is_empty():
				project.issue = issue
				return false
			_draw()
			studio._editor._refresh_layers()
			studio._editor.set_notice("Added a separate glow layer. Move it below your artwork or change its strength at any time.")
			return true
	)


func _color(parent: Node, caption: String, initial: Color) -> ColorPickerButton:
	var row := UI.row(parent, 6)
	row.add_child(UI.label(caption, 13))
	UI.spacer(row)
	var field := ColorPickerButton.new()
	field.custom_minimum_size = Vector2(82, 27)
	field.color = initial
	row.add_child(field)
	return field


static func glow_image(extent: Vector2i, middle: Color, outer: Color, opacity: float) -> Image:
	var picture := Artwork.blank(extent)
	var size := Vector2(extent)
	for y in extent.y:
		for x in extent.x:
			var distance := ((Vector2(x, y) + Vector2(0.5, 0.5)) * 2 / size - Vector2.ONE).length()
			if distance >= 1:
				continue
			var ink := middle.lerp(outer, distance)
			ink.a *= opacity * pow(1 - distance, 1.35)
			picture.set_pixel(x, y, ink)
	return picture


func _export(value: String) -> void:
	match value:
		"export_item", "export_panel", "export_panel_resized":
			var row := _selected()
			if row.is_empty():
				return
			if value == "export_panel_resized" and row.panel.is_empty():
				notify("Mark the corners and edges before exporting a resized frame.", true)
				return
			var target := _target_size(row) if value == "export_panel_resized" else Vector2i.ZERO
			var chosen := row.duplicate()
			if value == "export_item":
				chosen.panel = {}
			studio._choose_file("Save a finished PNG", "*.png ; Transparent PNG", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
				if path.get_extension().to_lower() != "png":
					notify("Use the .png file ending for this picture.", true)
					return
				var outputs: Array[String] = [path]
				if target == Vector2i.ZERO and not chosen.panel.is_empty():
					outputs.append(path.get_basename() + ".regions.json")
				_publish(outputs, Export.panel.bind(path, chosen, target))
			, studio._file_stem(row.name) + ("-resized" if target != Vector2i.ZERO else "") + ".png", null, {"preview": studio.Browser.drawing_preview(chosen.art.restore(chosen.size, false)), "protected": _protected_sources})
		"export_sections", "export_layout":
			var full := value == "export_sections"
			var selected := view.selected_ids()
			var rows := project.entries("section").filter(func(item: Dictionary) -> bool: return not full or item.id in selected)
			if rows.is_empty():
				notify("Choose the sections you want to export.", true)
				return
			studio._choose_file("Save section positions" if not full else "Save section pictures and positions", "*.json ; Section positions", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
				_publish(Export.section_paths(path, rows, full), Export.sections.bind(path, rows, full))
			, studio._file_stem(project.name) + ".sections.json")
		"export_sheet":
			_sheet_export()


func _sheet_export() -> void:
	var rows := project.entries("tile")
	if rows.is_empty():
		notify("Add at least one tile to export a sheet.", true)
		return
	_form("Export tile sheets", "Choose where to save", func(body: Node) -> Callable:
		body.add_child(UI.wrapped("The transparent PNGs keep the original tile size. Large sheets split into numbered files. A small description file records names, coordinates, and edge labels.", 13))
		var columns := _spin(body, "Tiles across", 1, 128, mini(4, rows.size()))
		var down := _spin(body, "Rows per sheet", 1, 128, mini(8, rows.size()))
		var gap := _spin(body, "Space between tiles", 0, 512, 0)
		var padding := _spin(body, "Outside margin", 0, 512, 0)
		var extent := project.tile_size
		return func() -> bool:
			var plan := Files.layout(extent, rows.size(), {"columns": int(columns.value), "rows": int(down.value), "gap": int(gap.value), "padding": int(padding.value)})
			if plan.has("error"):
				project.issue = plan.error
				return false
			studio._choose_file.call_deferred("Save a transparent tile sheet", "*.png ; Transparent PNG", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
				if path.get_extension().to_lower() != "png":
					notify("Use the .png file ending for the sheets.", true)
					return
				_publish(Export.tile_sheet_paths(path, rows.size(), plan), Export.tiles.bind(path, rows, extent, plan))
			, studio._file_stem(project.name) + "-tiles.png", null, {"preview": studio.Browser.drawing_preview(rows[0].art.restore(rows[0].size, false))})
			return true
	)


func _publish(paths: Array[String], write: Callable) -> void:
	var overlaps := 0
	for path in paths:
		if not safe_path(path):
			notify("That destination includes an original file. Choose a different name.", true)
			return
		if FileAccess.file_exists(path):
			overlaps += 1
	var proceed := func() -> void:
		_work("Writing finished artwork…", write, func(problem: String) -> void:
			notify("Saved the finished artwork files." if problem.is_empty() else problem, not problem.is_empty())
		)
	if overlaps > 0 and paths.size() > 1:
		_confirm("Replace existing export files?", "%d file(s) already use these names. Choose OK to replace only these export files." % overlaps, proceed)
	else:
		proceed.call()
