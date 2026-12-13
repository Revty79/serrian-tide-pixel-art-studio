extends Node

const Project = preload("res://src/animation_project.gd")
const Art = preload("res://src/animation_art.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Components = preload("res://src/component_art.gd")
const Changes = preload("res://src/art_operations.gd")
const PictureFiles = preload("res://src/assisted_art.gd")
const View = preload("res://src/animation_view.gd")
const Sheet = preload("res://src/animation_sheet_dialog.gd")
const UI = preload("res://src/studio_style.gd")
const PieceDialog = preload("res://src/piece_dialog.gd")
const PosePixels = preload("res://src/assisted_art.gd")
const Animated = preload("res://src/animated_sprite.gd")
const AnimationReview = preload("res://src/animation_import_dialog.gd")
const MovementReview = preload("res://src/movement_review.gd")
const GamePreview = preload("res://src/game_art_preview.gd")
const FILTER := "*.pixelmotion ; Editable animation"
const POSE_ACTIONS := ["Use as the next animation picture", "Replace the current animation picture", "Insert before the current picture", "Insert after the current picture", "Add as an independent artwork layer", "Save as separate artwork"]

var studio: Control
var view: View
var draft: Artwork
var draft_token := {}
var draft_kind := ""
var _original_drawing: Artwork
var _original_fashion := false
var _sources: Array[String] = []
var _worker: Thread
var _done: Callable


func install(parent: Node) -> void:
	view = View.new()
	view.name = "AnimationStudio"
	parent.add_child(view)
	view.requested.connect(action)
	view.hide()
	set_process(false)


func frame_colors() -> Array[Color]:
	if draft and view.project:
		return Changes.palette_from_text(view.project.guides.palette)
	return []


func action(value: String) -> void:
	var project := view.project
	if _worker and value not in ["first", "last", "previous", "next", "guide"]:
		view.notice("Wait for the current animation task to finish.")
		return
	match value:
		"new": protect(_new)
		"open": protect(func() -> void: studio._choose_file("Open an animation", FILTER, FileDialog.FILE_MODE_OPEN_FILE, open_file))
		"drawing": from_drawing(studio.document)
		"layers": _choose_layers()
		"artwork": protect(func() -> void:
			studio._choose_file("Choose editable artwork", studio.ART_FILTER + "\n" + studio._components.PORTABLE_FILTER + "\n" + studio.CONSTRUCTION_FILTER + "\n" + studio.CHARACTER_FILTER,
				FileDialog.FILE_MODE_OPEN_FILE, _read_artwork)
		)
		"picture": protect(func() -> void: studio._choose_assisted_picture(_read_picture.bind(false)))
		"picture_frame":
			if project:
				studio._choose_assisted_picture(_read_picture.bind(true))
		"guide": _guide()
		"sprite_guide": studio._open_sprite()
		"generate_animation": studio._open_ai_animation()
		"import_gif":
			studio._choose_file("Choose an animated GIF", "*.gif ; Animated GIF", FileDialog.FILE_MODE_OPEN_FILE, _read_gif)
		"reduce_detail": _reduce_detail()
		"create_movement": _create_movement()
		"sheet_import": protect(func() -> void: studio._choose_assisted_picture(_sheet_import))
		"sheet_companion": protect(func() -> void: studio._choose_file("Open sprite sheet timing and layout", "*.json ; Sprite sheet companion", FileDialog.FILE_MODE_OPEN_FILE, _companion))
		"make_movable":
			if not project:
				studio._anatomy.open_picker()
			else:
				var picture := Render.editable(project.sequence(), project.current, project.dimensions)
				if picture:
					studio._anatomy.use_drawing(picture)
		_:
			if not project:
				view.notice("Open or start an animation first.")
				return
			_project_action(value, project)


func _project_action(value: String, project: Project) -> void:
	match value:
		"save": save()
		"save_as": save(true)
		"variation":
			protect(func() -> void: _show_project(project.variation(), _sources.duplicate()))
		"rename_project": _name_dialog()
		"set_master": studio._choose_file("Choose an approved editable drawing", studio.ART_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _assign_master.bind(project))
		"review_movement": _review_movement(project)
		"game_preview": GamePreview.open(studio, project, studio._choose_assisted_picture)
		"character_production": studio._show_workspace("Character Production")
		"repair_picture": _repair_picture(project)
		"new_sequence", "rename_sequence", "duplicate_sequence", "mirror_sequence": _sequence_dialog(value)
		"sequence_up", "sequence_down": _change(project.move_sequence(-1 if value == "sequence_up" else 1))
		"delete_sequence": _confirm("Remove this movement?", "Remove this movement and all its pictures. Undo restores them.", func() -> void: _change(project.delete_sequence()))
		"directions": _directions()
		"blank", "insert": _change(project.append_blank(project.current if value == "insert" else -1), "Blank picture added.")
		"between": _between()
		"duplicate_frames": _change(project.insert_frames(project.copy_frames(view.selected), project.current + 1), "Independent copies added.")
		"reverse_frames": _change(project.reverse_frames(view.selected), "Selected pictures reversed. Play to check the revised order.")
		"enable_frames", "disable_frames":
			_change(project.set_frames_enabled(view.selected, value == "enable_frames"), "Playback and finished exports use enabled pictures.")
		"enable_all":
			var indices: Array[int] = []
			indices.assign(range(project.sequence().frames.size()))
			_change(project.set_frames_enabled(indices, true), "All pictures are enabled.")
		"play_all", "play_enabled":
			view._include_disabled = value == "play_all"
			if view.playing:
				view.toggle_play()
			view.toggle_play()
		"copy_frames":
			view.clipboard = project.copy_frames(view.selected)
			view.clipboard_size = project.dimensions
			view.notice("Selected pictures copied. Paste them after the current picture.")
		"paste_frames":
			if view.clipboard.is_empty() or view.clipboard_size != project.dimensions:
				view.notice("Copy pictures from this animation first.")
			else:
				_change(project.insert_frames(view.clipboard, project.current + 1), "Pictures pasted.")
		"delete_frames": _confirm("Remove selected pictures?", "The selected pictures will be removed from this movement. Undo restores them.", func() -> void: _change(project.delete_frames(view.selected)))
		"frame_left", "frame_right": _change(project.move_frame(-1 if value == "frame_left" else 1))
		"first": view.go(0)
		"last": view.go(project.sequence().frames.size() - 1)
		"previous": view.go(project.current - 1)
		"next": view.go(project.current + 1)
		"duration":
			view._duration.apply()
			_change(project.set_duration(view.selected, int(view._duration.value)), "Time updated for the selected pictures.")
		"pose":
			_change(project.set_pose(view.picked, view.pose_values(), view.selected), "Important pose saved. Preview the movement to check how it changes.")
		"remove_pose": _change(project.remove_pose(view.picked), "Saved pose removed from this picture.")
		"discard_pose": view.go(project.current, false)
		"connection":
			var index := view._parents.selected
			_change(project.connect_pieces(view.picked, str(view._parents.get_item_metadata(index))), "Connection updated. Move the parent to preview the result.")
		"bake": _bake()
		"hide_everywhere", "show_everywhere": _show_piece(value == "show_everywhere")
		"equipment": _replace_piece_dialog()
		"guides": _guides()
		"edit_frame": edit_frame()
		"ai_pose", "ai_frame", "ai_variation", "ai_selection", "ai_direction", "ai_piece": _ai(value)
		"batch_colors", "batch_move": _batch_dialog(value)
		"paste_pixels": _batch_start(value, {})
		"sheet_export": _sheet_export()
		"export_frames", "export_sequence", "export_animated": _export(value)
		"undo": _change(project.undo())
		"redo": _change(project.redo())


func protect(proceed: Callable) -> void:
	if not view.project or not view.project.dirty():
		proceed.call()
		return
	studio._confirm_changes(view.project.name, save.bind(false, proceed), proceed, true)


func _show_project(value: Project, sources: Array = [], workspace := "Animation Studio") -> void:
	if draft:
		_problem("Finish editing the current picture", "Keep the frame edits or return to the animation before opening another project.")
		return
	view.install(value)
	_sources.assign(sources)
	studio._show_workspace(workspace)


func _new() -> void:
	var form := _dialog("New blank animation", "Create animation", 415)
	var name := _text(form.body, "Animation name", "Untitled animation", 100)
	var wide := _number(form.body, "Picture width in pixels", 1, 4096, 64)
	var tall := _number(form.body, "Picture height in pixels", 1, 4096, 64)
	form.body.add_child(UI.wrapped("All pictures in this animation share the same canvas size. You can look closer later without changing these dimensions.", 13))
	_finish_form(form, func() -> void:
		var project := Project.new(Vector2i(int(wide.value), int(tall.value)))
		var title := name.text.strip_edges()
		project.name = title if not title.is_empty() else "Untitled animation"
		_show_project(project)
	)


func _choose_layers() -> void:
	var source: Artwork = studio.document
	if not source:
		view.notice("Open a drawing with layers first.")
		return
	var form := _dialog("Choose layers to animate", "Use these layers", 420)
	var list := ItemList.new()
	list.select_mode = ItemList.SELECT_MULTI
	list.custom_minimum_size.y = 195
	for index in source.layers.size():
		list.add_item(source.layers[index].name)
		if source.layers[index].visible:
			list.select(index, false)
	form.body.add_child(list)
	form.body.add_child(UI.wrapped("Use Ctrl or Shift to choose several layers. The animation gets its own editable copies.", 13))
	form.dialog.dialog_hide_on_ok = false
	form.dialog.confirmed.connect(func() -> void:
		var chosen: Array[int] = []
		chosen.assign(Array(list.get_selected_items()))
		if chosen.is_empty():
			form.dialog.title = "Choose at least one layer"
			return
		form.dialog.hide()
		form.dialog.queue_free()
		from_drawing(source, chosen)
	)
	_popup(form.dialog)


func from_drawing(source: Artwork, layers: Array[int] = []) -> void:
	if not source:
		studio._show_workspace("Animation Studio")
		view.notice("Open a drawing first, or choose New blank animation.")
		return
	protect(_start_artwork.bind(source, layers))


func _start_artwork(source: Artwork, layers: Array[int] = []) -> void:
	if source == studio.document:
		studio._editor.canvas.finish_gesture()
	var captured := Art.capture(source, layers)
	if captured.has("error"):
		_problem("Could not start an animation", captured.error)
		return
	if captured.art.bytes > Project.MAX_MEMORY:
		_problem("The picture is too large for an animation", "Use fewer layers or a smaller region.")
		return
	var project := Project.new(source.dimensions, captured.art)
	project.name = source.title
	var original_paths := source.protected_images.duplicate()
	if not source.protected_path.is_empty():
		original_paths.append(source.protected_path)
	_show_project(project, original_paths)


func _read_artwork(path: String) -> void:
	var drawing: Artwork
	if path.get_extension().to_lower() == "pixelcharacter":
		var opened := preload("res://src/character_profile.gd").load_character(path)
		if opened.has("character"):
			drawing = opened.character.to_artwork()
	else:
		var opened := Artwork.load_project(path)
		if opened.has("document"):
			drawing = opened.document
	if not drawing:
		_problem("Could not open artwork for animation", "Choose a supported drawing, character, or reusable assembly.")
		return
	_start_artwork(drawing)


func _read_picture(path: String, append: bool) -> void:
	var loaded := PictureFiles.open_picture(path)
	if loaded.has("error"):
		_problem("Could not open that picture", loaded.error)
		return
	var photo: Image = loaded.image
	var extent := view.project.dimensions if append else photo.get_size()
	if append and photo.get_size() != extent:
		_problem("The picture uses a different size", "Choose a picture of the same size, or import it into Draw Artwork, change its drawing space, and copy it into this animation.")
		return
	var source := Artwork.new(extent)
	source.title = path.get_file().get_basename()
	source.protected_path = path
	source.layers[0] = Artwork.make_layer(source.title, photo)
	if not append:
		_start_artwork(source)
		return
	var record := Art.capture(source)
	if record.has("error"):
		_problem("Could not add the picture", record.error)
		return
	if _change(view.project.insert_frames([{"art": record.art}], view.project.current + 1), "Picture added independently."):
		_sources.append(path)


func open_file(path: String, workspace := "Animation Studio") -> void:
	var result := Project.load_file(path)
	if result.has("error"):
		_problem("Could not open animation", result.error)
		return
	_show_project(result.project, [], workspace)
	studio._remember(path, result.project.name, "Animation")


func save(force_picker := false, proceed := Callable()) -> void:
	var project := view.project
	if not project:
		return
	if not force_picker and not project.path.is_empty():
		_save_to(project.path, proceed)
		return
	studio._choose_file("Save editable animation", FILTER, FileDialog.FILE_MODE_SAVE_FILE, _save_to.bind(proceed), studio._file_stem(project.name) + "." + Project.EXTENSION, null, {"current": project.path, "preview": studio.Browser.motion_preview(project), "protected": [project.protected_path]})


func _save_to(path: String, proceed := Callable()) -> void:
	if path.get_extension().to_lower() != Project.EXTENSION:
		_problem("Choose an editable animation file", "Keep the suggested file ending to open this project later.")
		return
	if studio._same_path(path, view.project.protected_path):
		_problem("Choose a file name for the copy", "The original animation is already saved at that location.")
		return
	if view.project.save(path) != OK:
		_problem("Could not save animation", "Choose a writable folder with enough available space.")
		return
	studio._remember(path, view.project.name, "Animation")
	view._header.text = view.project.name
	view.notice("Editable animation saved.")
	if proceed.is_valid():
		proceed.call()


func _name_dialog() -> void:
	var form := _dialog("Name your animation", "Save name")
	var name := _text(form.body, "Project name", view.project.name, 100)
	_finish_form(form, func() -> void: _change(view.project.rename(name.text)))


func _sequence_dialog(action_name: String, preferred_direction := "") -> void:
	var project := view.project
	var value := project.sequence()
	var title: String = {
		"new_sequence": "Add a movement", "rename_sequence": "Describe the movement",
		"duplicate_sequence": "Duplicate this movement", "mirror_sequence": "Mirror into a different direction",
	}[action_name]
	var form := _dialog(title, "Apply", 445)
	var proposed := "New movement" if action_name == "new_sequence" else str(value.name)
	if action_name in ["duplicate_sequence", "mirror_sequence"]:
		proposed = (proposed + " copy").left(80)
	var name := _text(form.body, "Movement name", proposed, 80)
	var text := TextEdit.new()
	text.text = "" if action_name == "new_sequence" else value.description
	text.placeholder_text = "Describe what moves, if helpful"
	text.custom_minimum_size.y = 84
	text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	form.body.add_child(text)
	var direction := _pick(form.body, "Viewing direction", project.directions)
	direction.select(project.directions.find(preferred_direction if preferred_direction in project.directions else value.direction))
	if action_name == "mirror_sequence":
		form.body.add_child(UI.wrapped("A mirror may reverse lettering, lighting, and which side holds equipment. Choose a direction name and correct those details after creating the copy.", 13))
	_finish_form(form, func() -> void:
		var heading := project.directions[direction.selected]
		match action_name:
			"new_sequence": _change(project.add_sequence(name.text, heading, text.text))
			"rename_sequence": _change(project.describe_sequence(name.text, heading, text.text))
			"duplicate_sequence": _change(project.add_sequence(name.text, heading, text.text, true))
			"mirror_sequence": _change(project.mirror_sequence(name.text, heading))
	)


func _directions() -> void:
	var project := view.project
	var form := _dialog("Name your viewing directions", "Use these directions", 475)
	form.body.add_child(UI.wrapped("Choose a common set or type your own names separated by commas. Each direction can have its own drawings and movements.", 13))
	var input := _text(form.body, "Direction names", ", ".join(project.directions), 650)
	var sets := UI.row(form.body, 5)
	for item in [["One direction", ["Front"]], ["Four directions", Project.STARTERS], ["Eight directions", Project.EIGHT]]:
		sets.add_child(UI.button(item[0], "Fill in these names. Change them freely.", func() -> void: input.text = ", ".join(item[1])))
	_finish_form(form, func() -> void:
		var chosen: Array[String] = []
		chosen.assign(Array(input.text.split(",", false)))
		_change(project.set_directions(chosen))
	)


func _between() -> void:
	var project := view.project
	var room: int = Project.MAX_FRAMES - project.sequence().frames.size()
	if room <= 0:
		view.notice("This movement already holds 120 pictures.")
		return
	var form := _dialog("Make room for more poses", "Add pictures")
	form.body.add_child(UI.wrapped("Add more copies of this editable artwork without setting a new important pose. The studio can move the pieces through these pictures.", 13))
	var count := _number(form.body, "Pictures to add", 1, room, mini(4, room))
	_finish_form(form, func() -> void:
		var frames: Array[Dictionary] = []
		for _index in int(count.value):
			frames.append({"art": project.frame().art, "ms": project.frame().ms})
		_change(project.insert_frames(frames, project.current + 1), "Room for more poses added after the current picture.")
	)


func _guides() -> void:
	var project := view.project
	var form := _dialog("Set alignment guides and colors", "Apply guides", 470)
	var show := CheckButton.new()
	show.text = "Show the ground and origin"
	show.button_pressed = project.guides.enabled
	form.body.add_child(show)
	var ground := _number(form.body, "Ground line, down", 0, project.dimensions.y - 1, project.guides.ground)
	var wide := _number(form.body, "Origin, across", 0, project.dimensions.x - 1, project.guides.origin[0])
	var tall := _number(form.body, "Origin, down", 0, project.dimensions.y - 1, project.guides.origin[1])
	var colors := _text(form.body, "Shared color codes (optional)", project.guides.palette, 310)
	form.body.add_child(UI.wrapped("Use the ground line and origin to keep pictures aligned. Shared colors appear in your frame editor. Guides stay out of exported artwork.", 13))
	_finish_form(form, func() -> void: _change(project.set_guides(show.button_pressed, int(ground.value), Vector2i(int(wide.value), int(tall.value)), colors.text)))


func _guide() -> void:
	var form := _dialog("How to make a movement", "Back to studio", 510)
	for step in [
		["Choose the artwork", "Use a drawing or assemble independent parts. For a turning wheel, put the wheel on its own layer so the cart can stay in place."],
		["Set the first important pose", "Choose the piece in Pieces. Mark where it rotates, then save its starting position."],
		["Add a later pose", "In Pictures, choose Make room for more poses. In the last picture, turn or move the piece and save another pose. Choose how it starts and stops."],
		["Make related pieces follow", "Pick the equipment or moving detail. Set which piece it follows. Preview the motion before refining the drawings."],
		["Check timing and finish", "Play the movement. Shorten a picture's time to speed it up. Use Compare to line up nearby pictures, then export a sheet or save the editable project."],
	]:
		form.body.add_child(UI.label(step[0], 15, UI.TEXT, "heading"))
		form.body.add_child(UI.wrapped(step[1], 13))
	_finish_form(form, func() -> void: pass)


func _change(okay: bool, message := "") -> bool:
	if okay:
		view.changed()
		if not message.is_empty():
			view.notice(message)
	elif not view.project.edit_problem.is_empty():
		view.notice(view.project.edit_problem)
	return okay


func _dialog(heading: String, okay: String, width := 420) -> Dictionary:
	var dialog := ConfirmationDialog.new()
	dialog.title = heading
	dialog.ok_button_text = okay
	dialog.cancel_button_text = "Cancel"
	dialog.max_size = Vector2i(760, 620)
	var body := UI.column(dialog, 7)
	body.custom_minimum_size.x = width
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	return {"dialog": dialog, "body": body}


func _popup(dialog: Window) -> void:
	dialog.popup_centered()


func _finish_form(form: Dictionary, work: Callable) -> void:
	var dialog: ConfirmationDialog = form.dialog
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		dialog.queue_free()
		work.call()
	)
	_popup(dialog)


func _text(parent: Node, caption: String, value: String, limit: int) -> LineEdit:
	parent.add_child(UI.label(caption, 13, UI.MUTED))
	var edit := LineEdit.new()
	edit.max_length = limit
	edit.text = value
	parent.add_child(edit)
	return edit


func _number(parent: Node, caption: String, low: float, high: float, value: float) -> SpinBox:
	var row := UI.row(parent, 6)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.value = value
	field.custom_minimum_size.x = 88
	row.add_child(field)
	return field


func _pick(parent: Node, caption: String, items: Array) -> OptionButton:
	parent.add_child(UI.label(caption, 13, UI.MUTED))
	var field := OptionButton.new()
	for item in items:
		field.add_item(item)
	parent.add_child(field)
	return field


func _confirm(heading: String, explanation: String, work: Callable) -> void:
	var form := _dialog(heading, "Continue")
	form.body.add_child(UI.wrapped(explanation, 14))
	_finish_form(form, work)


func _problem(heading: String, explanation: String) -> void:
	studio._report_problem(heading, explanation)


func edit_frame(kind := "replace") -> bool:
	if draft or not view.project:
		return false
	var project := view.project
	var picture: Art = project.frame().art
	var drawing := picture.restore(project.dimensions)
	if not drawing:
		_problem("Could not open this picture", "Try closing another app or opening an earlier saved animation.")
		return false
	drawing.title = "%s · picture %d" % [project.sequence().name, project.current + 1]
	draft = drawing
	draft_kind = kind
	draft_token = project.token()
	_original_drawing = studio.document
	_original_fashion = studio._fashion_custom
	studio._install_document(drawing)
	studio._editor.set_notice("Draw on this picture, then choose Keep frame edits. Other pictures stay independent.")
	return true


func visit() -> void:
	if not draft:
		studio._show_workspace("Animation Studio", true)
		return
	if not draft.is_dirty():
		_finish_draft(false)
		return
	studio._confirm_changes(draft.title, keep_frame, _finish_draft.bind(false), true)


func keep_frame() -> void:
	if not draft:
		return
	studio._editor.canvas.finish_gesture()
	var project := view.project
	if not project or not project.matches(draft_token):
		_problem("The target picture changed", "Keep this as a separate drawing or return to the animation and edit its current picture.")
		return
	if draft.dimensions != project.dimensions:
		_problem("Use the same drawing size for each picture", "Return to the original drawing size with Undo, or save these pixels in a separate drawing.")
		return
	var captured := Art.capture(draft)
	if captured.has("error"):
		_problem("Could not save frame edits", captured.error)
		return
	var keep := false
	if draft_kind.begins_with("direction/"):
		var direction := draft_kind.trim_prefix("direction/")
		keep = project.add_sequence("New pose", direction, "", false, captured.art)
	elif draft_kind == "insert":
		keep = project.insert_frames([{"art": captured.art, "ms": project.frame().ms}], project.current + 1)
	else:
		keep = project.update_art({project.current: captured.art})
	if not keep:
		_problem("Could not save frame edits", project.edit_problem)
		return
	_finish_draft(true)


func _finish_draft(saved: bool) -> void:
	draft = null
	draft_token = {}
	draft_kind = ""
	studio._editor.set_animation_layout(false)
	studio.document = _original_drawing
	studio._fashion_custom = _original_fashion
	_original_drawing = null
	if studio.document:
		studio._editor.show_document(studio.document)
	else:
		studio._editor.canvas.set_document(null)
	studio._show_workspace("Animation Studio", true)
	view.changed()
	view.notice("Editable picture saved in the animation." if saved else "Returned to the animation.")


func separate_draft() -> void:
	if not draft:
		return
	# Leave the draft open until the separate file has been saved successfully.
	studio._choose_file("Save a separate drawing", studio.ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		if not draft or path.get_extension().to_lower() != "pixelstudio" or draft.save_project(path) != OK:
			_problem("Could not save the separate drawing", "Choose a writable folder and keep the .pixelstudio extension.")
			return
		studio._remember(path, draft.title, "Drawing")
		studio._editor.set_notice("Separate editable drawing saved. Keep frame edits if you also want this in the animation.")
	, studio._file_stem(draft.title) + ".pixelstudio", null, {"preview": studio.Browser.drawing_preview(draft)})


func _ai(action_name: String) -> void:
	if action_name == "ai_direction":
		var form := _dialog("Create a pose for another direction", "Continue")
		var picker := _pick(form.body, "Viewing direction for the new movement", view.project.directions)
		form.body.add_child(UI.wrapped("The AI may change details or proportions. Compare the result and correct the pose before keeping it.", 13))
		_finish_form(form, func() -> void:
			guide_pose("", true, false, 0, view.project.directions[picker.selected])
		)
		return
	if action_name in ["ai_pose", "ai_variation", "ai_frame"]:
		guide_pose("", studio._assisted.provider.supports_references, false, int(action_name == "ai_frame"))
		return
	var kind := "insert" if action_name in ["ai_pose", "ai_variation"] else "replace"
	if not edit_frame(kind):
		return
	match action_name:
		"ai_piece": studio._layer_work.action("ai_new")
		"ai_selection":
			studio._editor.set_notice("Select the pixels to change, then choose AI for selected area in the frame bar.")


func guide_pose(description: String, reference: bool, legacy_layer := false, default_action := 0, direction := "") -> void:
	if not view.project or draft:
		view.notice("Finish the open picture edits before preparing a pose.")
		return
	if not studio._assisted.active.is_empty():
		view.notice("Wait for the open request before preparing another pose.")
		return
	var image: Image
	if reference:
		var project := view.project
		if not Artwork.memory_available(Artwork.pixel_bytes(project.dimensions) * 5):
			view.notice("This reference is too large for available memory. Choose a smaller drawing.")
			return
		image = Render.picture(project.sequence(), project.current, project.dimensions)
		if not image:
			view.notice("The current pose could not be pictured. Try a smaller drawing.")
			return
	var context := {"pose_target": view.project.token(), "destination": "%s · %s · picture %d" % [view.project.name, view.project.sequence().name, view.project.current + 1], "default_action": default_action, "new_direction": direction}
	if legacy_layer:
		if not edit_frame("insert"):
			return
		context = {"target": studio._layer_work.target(), "name": "New pose", "action": "ai_variation", "reference": 2 if reference else 0}
	studio._show_workspace("Create Artwork")
	if legacy_layer:
		studio._assisted.begin_layer_request(context, description, image, "Current animation picture", "", view.project.dimensions)
	else:
		studio._assisted.begin_pose_request(context, description, image, view.project.dimensions)


func preview_pose(image: Image, job: Dictionary, rebound := false) -> void:
	var project := view.project
	var context: Dictionary = job.get("pose_context", {})
	var target: Dictionary = context.get("pose_target", {})
	var at := project.locate_target(target) if project and not draft else Vector2i(-1, -1)
	if at.x < 0 and project and not draft and not rebound:
		var dialog := ConfirmationDialog.new()
		dialog.title = "Choose a new destination"
		dialog.dialog_text = "The original destination is unavailable. Use this existing result in %s, %s, picture %d?" % [project.name, project.sequence().name, project.current + 1]
		dialog.ok_button_text = "Use this destination"
		dialog.add_button("Save separately", false, "separate")
		var selected := project.token()
		dialog.confirmed.connect(func() -> void:
			var redirected := job.duplicate()
			redirected.pose_context = {"pose_target": selected, "default_action": 0}
			dialog.hide()
			preview_pose.call_deferred(image, redirected, true)
			dialog.queue_free()
		)
		dialog.custom_action.connect(func(_action: StringName) -> void:
			dialog.hide()
			dialog.queue_free()
			_save_pose_drawing.call_deferred(image)
		)
		dialog.canceled.connect(func() -> void:
			dialog.hide()
			dialog.queue_free()
		)
		studio.add_child(dialog)
		dialog.popup_centered()
		return
	if at.x < 0:
		_save_pose_drawing(image)
		return
	var movement := project.sequences[at.x]
	var older := Render.picture(movement, at.y, project.dimensions, 500)
	var fitted := PosePixels.fit_picture(image, project.dimensions, 0)
	if not fitted:
		_problem("Could not prepare the pose", "Open this result from History and choose a smaller destination or save it separately.")
		return
	var place := PieceDialog.new()
	place.kind = "place"
	place.source = fitted
	place.overview = older
	place.extent = project.dimensions
	place.suggested_name = "AI animation pose"
	place.replacement_help = "Replace all artwork in this picture with the new pose? Other pictures stay unchanged. You can undo this change."
	place.extra_controls = func(picker: PieceDialog, controls: Node) -> void:
		if older:
			var overlay := CheckButton.new()
			overlay.text = "Compare with previous artwork"
			overlay.tooltip_text = "Show the destination picture faded over this pose to line up its feet and proportions."
			overlay.toggled.connect(func(value: bool) -> void:
				picker._result_preview.alignment_guide = ImageTexture.create_from_image(older) if value else null
				picker._result_preview.queue_redraw()
			)
			controls.add_child(overlay)
	var direction: String = context.get("new_direction", "")
	place.choices.assign(POSE_ACTIONS)
	if not direction.is_empty():
		place.choices.push_front("Create a new movement for " + direction)
	place.accept_piece = _accept_pose.bind(target, job, direction)
	studio.add_child(place)
	place.title = "Choose where to keep this AI pose"
	place.ok_button_text = "Keep AI pose"
	place.add_button("Reject result", false, "reject")
	place.custom_action.connect(func(_action: StringName) -> void:
		if studio._assisted.result_job.get("history_id", "") == job.get("history_id", ""):
			studio._assisted._reject_result()
		place.hide()
		place.queue_free()
	)
	place._action.item_selected.connect(func(index: int) -> void:
		place.set_drawing_layers(older if place.choices[index] == POSE_ACTIONS[4] else null, null, null, 1.0)
	)
	place._action.select(clampi(int(context.get("default_action", 0)), 0, place.choices.size() - 1))
	place._action.item_selected.emit(place._action.selected)
	place.popup_centered_clamped(Vector2i(880, 580))


func _accept_pose(action_name: String, image: Image, position: Vector2i, layer_name: String, opacity: float, target: Dictionary, job: Dictionary, direction: String) -> String:
	if action_name == POSE_ACTIONS[5]:
		_save_pose_drawing.call_deferred(image)
		return ""
	var project := view.project
	var at := project.locate_target(target) if project and not draft else Vector2i(-1, -1)
	if at.x < 0:
		return "The animation changed. Reopen this result from History to choose a new destination."
	var movement := project.sequences[at.x]
	var picture: Dictionary = movement.frames[at.y]
	var drawing: Artwork = picture.art.restore(project.dimensions) if action_name == POSE_ACTIONS[4] else Artwork.new(project.dimensions)
	if not drawing:
		return "Could not open the picture for editing. The result remains in History."
	if action_name == POSE_ACTIONS[4]:
		drawing.selected = drawing.layers.size() - 1
	else:
		drawing.layers[0].name = layer_name
	var issue := drawing.add_piece(image, position, layer_name, opacity, true)
	if not issue.is_empty():
		return issue
	if action_name != POSE_ACTIONS[4]:
		drawing.layers.remove_at(0)
	var captured := Art.capture(drawing)
	if captured.has("error"):
		return captured.error
	var old_movement := project.active
	var old_frame := project.current
	project.select_sequence(at.x)
	project.select_frame(at.y)
	var accepted := false
	if action_name.begins_with("Create a new movement"):
		accepted = project.add_sequence("AI pose", direction, "", false, captured.art)
	elif action_name in [POSE_ACTIONS[1], POSE_ACTIONS[4]]:
		accepted = project.update_art({at.y: captured.art}, action_name == POSE_ACTIONS[1])
	else:
		accepted = project.insert_frames([{"art": captured.art, "ms": picture.ms}], at.y + int(action_name != POSE_ACTIONS[2]))
	if not accepted:
		project.select_sequence(old_movement)
		project.select_frame(old_frame)
		return project.edit_problem
	studio._assisted.mark_accepted(job, project.name)
	studio._show_workspace("Animation Studio", true)
	view.changed()
	view.notice("AI picture kept in the animation. You can edit its layers or undo the change.")
	return ""


func _save_pose_drawing(image: Image) -> void:
	studio._choose_file("Save the AI picture as separate editable artwork", studio.ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		var drawing := Artwork.new(image.get_size())
		drawing.layers[0] = Artwork.make_layer("AI picture", image)
		if path.get_extension().to_lower() != "pixelstudio" or drawing.save_project(path) != OK:
			_problem("Could not save the AI picture", "Choose a writable folder. The existing result can be reopened from History.")
			return
		studio._remember(path, path.get_file().get_basename(), "Drawing")
	, "AI-picture.pixelstudio", null, {"preview": image})


func preview_ai_gif(bytes: PackedByteArray, job: Dictionary) -> void:
	if job.has("decoded"):
		_review_returned_gif(job.decoded, bytes, job)
	else:
		_work("Opening the returned animation…", Animated.Decoder.decode.bind(bytes), _review_returned_gif.bind(bytes, job))


func _review_returned_gif(result: Dictionary, bytes: PackedByteArray, job: Dictionary) -> void:
	var target: Vector2i = job.get("drawing_size", Vector2i.ZERO)
	var captions: PackedStringArray = []
	for value in [job.get("character_name", ""), job.get("movement_name", ""), job.get("direction", "")]:
		if not str(value).strip_edges().is_empty():
			captions.append(str(value))
	var title := " · ".join(captions) if not captions.is_empty() else "AI animation"
	_show_import_review(result, target, title, job.get("direction", ""), [], job, save_original_gif.bind(bytes, result.frames[0].image if not result.get("frames", []).is_empty() else null))


func finish_still(image: Image, job: Dictionary) -> void:
	if not image or not Artwork.memory_available(Artwork.pixel_bytes(image.get_size()) * 3):
		_problem("Could not prepare this picture", "Close another app or use a smaller picture.")
		return
	_show_import_review(Animated.still_frame(image), job.get("drawing_size", image.get_size()), str(job.get("character_name", "Finished sprite")), job.get("direction", ""), [], job, Callable(), true)


func _protected_reference(path: String, original: String) -> bool:
	if studio._same_path(path, original):
		return true
	for source in studio.approved_sources.values():
		if source is String and studio._same_path(path, source):
			return true
	return false


func _assign_master(path: String, project: Project, direction := "") -> void:
	if view.project != project:
		return
	var drawing: Artwork = studio._character_production._load_art(path)
	if drawing:
		_approve_drawing(drawing, project, direction, path)


func _approve_drawing(drawing: Artwork, project: Project, direction: String, path := "", inherit := true, accepted := Callable()) -> void:
	var picture := drawing.composite()
	if not picture or not picture.get_used_rect().has_area():
		_problem("This picture is empty", "Draw or open a visible character before approving it.")
		return
	var prepared := Artwork.Preparation.measure(picture).merged(drawing.preparation, true)
	var assign := func() -> void:
		if project == view.project:
			if _change(project.set_master(picture, drawing.title, direction, prepared), "Approved character reference attached."):
				var saved: Dictionary = project.directional_masters.get(direction, project.master)
				if not path.is_empty():
					studio.approved_sources[Project._checksum(saved.png)] = path
					studio._save_preferences()
				studio._character_production.refresh()
				if accepted.is_valid():
					accepted.call()
				if inherit and direction.is_empty() and not project.character_name.is_empty():
					studio._character_production._setup(project, null, prepared)
	if (direction.is_empty() and project.master.is_empty()) or (not direction.is_empty() and not project.directional_masters.has(direction)):
		assign.call()
	else:
		_confirm("Replace this project's approved reference?", "Existing movements and the original editable drawing stay as they are. Undo can restore the saved reference.", assign)


func _create_directional(direction: String) -> void:
	var project := view.project
	if not project or project.master.is_empty():
		_problem("Choose a primary reference", "Approve the character's starting picture first.")
		return
	if studio._assisted.start_directional(project, direction):
		studio._show_workspace("Create Artwork")


func _finish_directional_file(path: String, direction: String) -> void:
	var project := view.project
	var source := PictureFiles.open_picture(path)
	if not project or direction not in project.directions:
		return
	if source.has("error"):
		_problem("Could not open the reference picture", source.error)
		return
	var primary := project.master_picture()
	var images: Array[Image] = [primary] if primary else []
	finish_still(source.image, {"character_name": path.get_file().get_basename(), "direction": direction,
		"drawing_size": project.dimensions, "source_path": path, "images": images, "character_preparation": project.preparation,
		"reference_destination": {"project": project.get_instance_id(), "revision": project.revision, "guides": project.guides}})


func _create_movement(direction := "", movement := "", use_primary := false) -> void:
	var project := view.project
	var assisted = studio._assisted
	if not project or not assisted.active.is_empty() or assisted._work or assisted._unarchived_result:
		view.notice("Open an animation and finish any active AI request first.")
		return
	if direction.is_empty():
		direction = project.sequence().direction
	var has_direction := project.directional_masters.has(direction) and not use_primary
	var reference := project.master_picture(direction if has_direction else "")
	if not reference:
		_problem("Choose an approved character reference", "Approve a picture of your character in Character Production first.")
		return
	var template: Dictionary = {}
	for index in project.movement_indices():
		var existing: Dictionary = project.sequences[index]
		if not movement.is_empty() and existing.name == movement:
			template = existing
			if existing.direction == project.sequence().direction:
				break
	studio._show_workspace("Create Artwork")
	assisted.start_animation(project.dimensions)
	var record: Dictionary = project.directional_masters[direction] if has_direction else project.master
	assisted.set_source(reference, record.name)
	assisted._creation.character_name.text = project.character_name if not project.character_name.is_empty() else project.master.get("name", project.name)
	assisted._creation.direction.text = direction
	assisted._creation.reference_direction.text = direction if has_direction else project.preparation.get("view", project.directions[0])
	assisted._creation.movement_name.text = movement
	assisted._creation.style.select(0)
	assisted._creation.detail.select(0)
	assisted.options = {"background": "auto"}
	if not template.is_empty():
		assisted._creation.seed_movement(template)
	assisted.character_preparation = project.preparation.duplicate(true)
	assisted._display_size.text = project.preparation.get("display", "")
	assisted.animation_destination = {"project": project.get_instance_id(), "revision": project.revision, "name": project.name, "guides": project.guides.duplicate(), "preparation": project.preparation.duplicate(true)}
	assisted.use_approved_motion(project)
	assisted._set_status("Uses the approved %s reference. Review the movement stages and timing." % direction if has_direction else "Uses the primary reference. A different view may need to be reconstructed. Review the exact instructions before sending.")


func _repair_picture(project: Project) -> void:
	var form := _dialog("Plan a repair for picture %d" % (project.current + 1), "Prepare request", 530)
	form.body.add_child(UI.wrapped("Describe this picture's intended stage and what needs fixing. You can also cancel and choose Edit picture to fix it locally.", 14))
	var entry := TextEdit.new()
	entry.placeholder_text = "For example, right foot makes contact. Keep the shield on the character's left arm."
	entry.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	entry.custom_minimum_size.y = 112
	form.body.add_child(entry)
	var plan: String = project.sequence().get("plan", project.sequence().description)
	if not plan.is_empty():
		form.body.add_child(UI.wrapped("Movement notes\n" + plan.left(260), 12))
		var stages := plan.split("\n", false)
		if stages.size() == project.sequence().frames.size():
			entry.text = stages[project.current]
	var ref_options := HFlowContainer.new()
	form.body.add_child(ref_options)
	var has_directional: bool = project.directional_masters.has(project.sequence().direction)
	var reference_checks: Array[CheckBox] = []
	for pair in [["Approved master", not project.master.is_empty(), not has_directional], ["Approved reference for this view", has_directional, true],
		["Previous picture", project.current > 0, true], ["Following picture", project.current + 1 < project.sequence().frames.size(), true], ["Picture being repaired", true, false]]:
		var check := CheckBox.new()
		check.text = pair[0]
		check.disabled = not pair[1]
		check.button_pressed = pair[1] and pair[2]
		ref_options.add_child(check)
		reference_checks.append(check)
	var target := project.token()
	_finish_form(form, func() -> void:
		if view.project != project or project.token() != target:
			view.notice("The selected picture changed. Open a new repair plan.")
			return
		if entry.text.strip_edges().is_empty():
			view.notice("Describe what to fix before preparing this request.")
			return
		guide_pose(entry.text.left(3000), true, false, 1)
		var assist = studio._assisted
		if assist.pose_context.get("pose_target") != target or not assist.provider:
			return
		assist._clear_pictures()
		for choice in reference_checks.size():
			if assist.pictures.size() >= assist.provider.max_references:
				break
			if not reference_checks[choice].button_pressed:
				continue
			var neighbor: Image
			if choice < 2:
				neighbor = project.master_picture(project.sequence().direction if choice == 1 else "")
			else:
				neighbor = Render.picture(project.sequence(), project.current + [-1, 1, 0][choice - 2], project.dimensions)
			if neighbor:
				assist.pictures.append(neighbor)
				assist.names.append(reference_checks[choice].text)
		if assist.pictures.is_empty():
			assist._set_mode(0)
		assist.show_sources()
	)


func _review_movement(project: Project) -> void:
	var index := project.active
	var revision := project.revision
	_work("Checking the movement locally…", MovementReview.inspect.bind(project.sequence().duplicate(true), project.dimensions, project.guides.duplicate()), func(report: Dictionary) -> void:
		if view.project != project or project.active != index or project.revision != revision:
			view.notice("This movement changed. Open the review again.")
			return
		if report.has("error"):
			_problem("Could not review the movement", report.error)
			return
		_show_movement_review(project, report)
	)


func _show_movement_review(project: Project, report: Dictionary) -> void:
	var form := _dialog("Review movement · " + str(project.sequence().name), "Done", 680)
	form.body.add_child(UI.wrapped("Picture measurements", 15, UI.TEXT))
	for fact: String in report.facts:
		form.body.add_child(UI.wrapped(fact, 12))
	var actions := UI.row(form.body, 5)
	for play in [["Normal speed", 1.0, 0], ["Half speed", 0.5, 0], ["Play from last picture", 0.5, report.thumbs.size() - 1]]:
		actions.add_child(UI.button(play[0], "Return to the canvas and play the movement.", _play_review.bind(form.dialog, int(play[2]), float(play[1]))))
	var strip := ScrollContainer.new()
	strip.custom_minimum_size.y = 235
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	form.body.add_child(strip)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(grid)
	for index in report.thumbs.size():
		var tile := UI.column(grid, 2)
		tile.add_child(UI.art_preview(report.thumbs[index], Vector2(100, 100)))
		var label := "%d · %d ms" % [index + 1, report.times[index]]
		if not project.sequence().frames[index].get("enabled", true):
			label += " · Off"
		tile.add_child(UI.button(label, "Inspect this picture in the timeline.", _play_review.bind(form.dialog, index, 0.0)))
	if report.thumbs.size() > 1:
		var seam := UI.row(form.body, 8)
		seam.add_child(UI.label("Loop join", 13, UI.MUTED))
		seam.add_child(UI.art_preview(report.thumbs[-1], Vector2(50, 50)))
		seam.add_child(UI.label("→", 14))
		seam.add_child(UI.art_preview(report.thumbs[0], Vector2(50, 50)))
	var stages: String = project.sequence().get("plan", "")
	if not stages.is_empty():
		var reveal := CheckButton.new()
		reveal.text = "Check intended stages"
		form.body.add_child(reveal)
		var stage_scroll := ScrollContainer.new()
		stage_scroll.custom_minimum_size.y = 100
		stage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		form.body.add_child(stage_scroll)
		var checklist := UI.column(stage_scroll)
		checklist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for stage in stages.split("\n", false):
			var check := CheckBox.new()
			check.text = stage.left(100) + ("…" if stage.length() > 100 else "")
			check.tooltip_text = stage
			checklist.add_child(check)
		stage_scroll.hide()
		reveal.toggled.connect(func(shown: bool) -> void:
			stage_scroll.visible = shown
			strip.custom_minimum_size.y = 135 if shown else 235
		)
	form.body.add_child(UI.wrapped("Your review: compare the first and last poses, check which feet and arms move, and look for changes in identity, light or equipment. Compare can overlay neighboring pictures and a reference.", 12))
	_finish_form(form, func() -> void: pass)


func _common_canvas() -> void:
	var project := view.project
	var form := _dialog("Expand the drawing space for every movement", "Expand common space", 480)
	form.body.add_child(UI.wrapped("Every movement keeps its current pixels, scale, ground and origin. This adds clear space on the right or bottom. You can undo the change.", 14))
	var width := _number(form.body, "New width", project.dimensions.x, 4096, mini(4096, project.dimensions.x + 16))
	var height := _number(form.body, "New height", project.dimensions.y, 4096, project.dimensions.y)
	_finish_form(form, func() -> void:
		if _change(project.expand_canvas(Vector2i(int(width.value), int(height.value))), "Common drawing space expanded."):
			studio._character_production.refresh()
	)


func _common_scale() -> void:
	var project := view.project
	var form := _dialog("Scale every movement equally", "Preview the shared scale", 500)
	form.body.add_child(UI.wrapped("Keep the common drawing dimensions. All movement pictures will use the same whole-pixel scaling around the saved origin. The approved source artwork stays available.", 14))
	var percent := _number(form.body, "New scale (%)", 25, 100, 95)
	var revision := project.revision
	_finish_form(form, func() -> void:
		if int(percent.value) == 100:
			return
		_work("Preparing shared scale locally…", Project.scale_movements.bind(project.snapshot(), percent.value / 100.0), func(result: Dictionary) -> void:
			if result.has("error") or view.project != project or project.revision != revision:
				_problem("Could not prepare a common scale", result.get("error", "The project changed while the preview was preparing."))
				return
			var sample := _dialog("Review the current movement at the new scale", "Apply to all movements", 500)
			var pair := UI.row(sample.body, 8)
			pair.add_child(UI.art_preview(Render.picture(project.sequence(), project.current, project.dimensions, 190), Vector2(185, 165)))
			pair.add_child(UI.art_preview(Render.picture(result.sequences[project.active], project.current, project.dimensions, 190), Vector2(185, 165)))
			sample.body.add_child(UI.wrapped("Left is current. Right is the revised scale. All movements will change together. Origin and ground remain where they are.", 14))
			_finish_form(sample, func() -> void:
				if view.project == project and project.revision == revision:
					_change(project.accept_scale(result), "Shared scale applied. Undo restores all prior movement pictures.")
					studio._character_production.refresh()
			)
		)
	)


func export_selected_movements(indices: Array) -> void:
	var project := view.project
	if not project:
		return
	if indices.is_empty():
		indices = [project.active]
	indices = indices.filter(func(index: int) -> bool: return index in project.movement_indices())
	if indices.is_empty():
		_problem("There are no movements to export", "Add or create a movement in Character Production first.")
		return
	var form := _dialog("Export character movements", "Choose output folder", 505)
	var format := OptionButton.new()
	for value in ["One animated PNG for each movement", "Individual PNG pictures", "Sprite sheets with companion data"]:
		format.add_item(value)
	form.body.add_child(format)
	var playback := _pick(form.body, "Playback in the exported copy", ["Keep each movement's playback", "Repeat continuously", "Play once"])
	var include := CheckBox.new()
	include.text = "Include disabled pictures"
	form.body.add_child(include)
	form.body.add_child(UI.wrapped("This creates finished copies for %d selected movements. Your editable project will remain available." % indices.size(), 13))
	_finish_form(form, func() -> void:
		var bundle := []
		for index: int in indices:
			var movement := Files.with_playback(project.sequences[index].duplicate(true), ["authored", "repeat", "once"][playback.selected])
			var jobs: Array[Dictionary] = []
			for picture in Files.indices(movement.frames, [], false, include.button_pressed):
				jobs.append({"movement": movement, "index": picture, "ms": movement.frames[picture].ms})
			bundle.append({"jobs": jobs, "name": studio._file_stem(project.name + "-" + movement.name + "-" + movement.direction) + "-%02d" % (index + 1)})
		var guides := project.guides.merged({"character": project.character_name if not project.character_name.is_empty() else project.master.get("name", project.name)}, true)
		var kind := format.selected
		studio._choose_file("Choose a folder for finished movements", "", FileDialog.FILE_MODE_OPEN_DIR, func(folder: String) -> void:
			_work("Exporting character movements…", _write_movements.bind(folder, bundle, project.dimensions, guides, kind), func(issue: String) -> void:
				if not issue.is_empty():
					_problem("Could not finish all exports", issue)
				else:
					view.notice("Finished movement copies were saved in the selected folder.")
			)
		)
	)


static func _write_movements(folder: String, bundle: Array, size: Vector2i, guides: Dictionary, kind: int) -> String:
	var manifest_path := folder.path_join("character-movements.json")
	if FileAccess.file_exists(manifest_path):
		return "This folder already has a character movement companion. Use a new folder for this export."
	var index: Array[Dictionary] = []
	for entry in bundle:
		var base: String = folder.path_join(entry.name)
		if FileAccess.file_exists(base + ".png") or FileAccess.file_exists(base + Files.MANIFEST):
			return "This folder already has an export with that name. Use another folder."
		var jobs: Array[Dictionary] = []
		jobs.assign(entry.jobs)
		var movement: Dictionary = jobs[0].movement
		var error := ""
		if kind == 0:
			error = Files.save_animated(base + ".png", size, jobs, movement.loop)
		elif kind == 1:
			error = Files.save_frames(base + ".png", size, jobs)
		else:
			var plan := Files.layout(size, jobs.size(), {"columns": 4})
			error = plan.error if plan.has("error") else Files.save_sheet(base + ".png", size, jobs, plan, false, guides)
		if not error.is_empty():
			return error
		index.append({"file": entry.name, "movement": movement.name, "direction": movement.direction, "movement_id": movement.id, "plays": Files.play_count(movement),
			"enabled_count": Project.active_indices(movement.frames).size(), "exported_count": jobs.size(), "frames": jobs.map(Files.frame_metadata),
			"order": jobs.map(func(job: Dictionary) -> int: return job.index + 1), "timing_ms": jobs.map(func(job: Dictionary) -> int: return job.ms)})
	var manifest := {"version": 1, "character": guides.character, "size": Details.packed(size), "origin": guides.origin, "ground": guides.ground, "movements": index}
	return "" if Artwork.write_local(manifest_path, JSON.stringify(manifest, "\t").to_utf8_buffer()) == OK else "Pictures were saved. Their companion file could not be written."


func _play_review(dialog: Window, picture: int, rate: float) -> void:
	dialog.queue_free()
	if view.playing:
		view.toggle_play()
	view.go(picture)
	if rate > 0.0:
		view.speed = rate
		view.toggle_play()


func _read_gif(path: String) -> void:
	_work("Opening the GIF…", Animated.decode_file.bind(path), func(result: Dictionary) -> void:
		_show_import_review(result, Vector2i.ZERO, path.get_file().get_basename(), "", [path])
	)


func _reduce_detail() -> void:
	if not view.project or draft:
		return
	var project := view.project
	var form := _dialog("Choose what to finish in a separate copy", "Continue to finishing", 510)
	var scope := OptionButton.new()
	for caption in ["Current picture", "Selected pictures", "Current movement", "Chosen movements"]:
		scope.add_item(caption)
	scope.select(2)
	form.body.add_child(scope)
	var list := ScrollContainer.new()
	list.custom_minimum_size.y = 180
	form.body.add_child(list)
	var choices := UI.column(list, 4)
	var checks: Array[CheckBox] = []
	for movement in project.sequences:
		var check := CheckBox.new()
		check.text = "%s · %s" % [movement.name, movement.direction]
		check.button_pressed = movement == project.sequence()
		choices.add_child(check)
		checks.append(check)
	list.hide()
	scope.item_selected.connect(func(index: int) -> void: list.visible = index == 3)
	_finish_form(form, func() -> void:
		var movements: Array[Dictionary] = []
		var indices: Array[int] = []
		if scope.selected == 3:
			for index in checks.size():
				if checks[index].button_pressed:
					movements.append(project.sequences[index].duplicate(true))
		else:
			movements.append(project.sequence().duplicate(true))
			if scope.selected == 0:
				indices.append(project.current)
			elif scope.selected == 1:
				indices.assign(view.selected)
		if movements.is_empty() or (scope.selected == 1 and indices.is_empty()):
			view.notice("Select pictures or movements to finish.")
			return
		_work("Preparing the chosen pictures…", _gather_finishing_frames.bind(movements, project.dimensions, indices), _review_existing_motion.bind(project, movements[0].direction))
	)


static func _gather_finishing_frames(movements: Array[Dictionary], extent: Vector2i, indices: Array[int]) -> Dictionary:
	var count := 0
	for movement in movements:
		count += movement.frames.size() if indices.is_empty() else indices.size()
	if count > Project.MAX_FRAMES or count * extent.x * extent.y > Animated.Decoder.MAX_PIXELS:
		return {"error": "Choose fewer pictures or movements to finish in one preview."}
	var result := {"size": extent, "frames": [], "groups": [], "plays": 0}
	for movement in movements:
		var source := Animated.movement_frames(movement, extent, indices)
		if source.has("error"):
			return source
		result.groups.append({"start": result.frames.size(), "count": source.frames.size(), "name": movement.name, "direction": movement.direction, "description": movement.description, "plays": source.plays})
		result.frames.append_array(source.frames)
	if result.groups.size() == 1:
		result.plays = result.groups[0].plays
	return result


func _review_existing_motion(result: Dictionary, project: Project, direction: String) -> void:
	var paths: Array[String] = []
	if not project.path.is_empty():
		paths.append(project.path)
	var master := project.master_picture()
	var job := {"images": [master], "character_name": project.master.name, "approved_reference": true} if master else {}
	_show_import_review(result, project.dimensions, project.name + " sprite copy", direction, paths, job)


func _show_import_review(result: Dictionary, target: Vector2i, heading: String, direction: String, paths: Array[String], job := {}, save_original := Callable(), still := false) -> void:
	if result.has("error"):
		_problem("Could not open the animation", result.error + (" The returned file remains available under Save original GIF and in History." if job.has("history_id") else ""))
		return
	var dialog := AnimationReview.new()
	dialog.source = result
	dialog.target_size = target
	dialog.title_text = heading
	dialog.direction = direction
	dialog.still = still
	dialog.movement_name = job.get("movement_name", "")
	dialog.stage_plan = job.get("stage_plan", "")
	dialog.character_name = job.get("character_name", "")
	dialog.saved_preparation = Artwork.Preparation.from_request(job) if still else job.get("character_preparation", {})
	dialog.requested = job.get("movement_settings", {})
	var references: Array = job.get("images", [])
	if not references.is_empty():
		dialog.reference = references[0]
	dialog.save_original = save_original
	var reference_destination: Dictionary = job.get("reference_destination", {})
	var destination: Dictionary = reference_destination if still else job.get("animation_destination", {})
	var existing := view.project
	if existing and existing.get_instance_id() == destination.get("project"):
		dialog.append_to = "" if still else existing.name
		dialog.saved_guides = destination.guides
		if still:
			dialog.approval_direction = job.get("direction", "")
	dialog.keep = func(project: Project) -> void:
		if still:
			studio._protect_changes(func() -> void:
				var drawing: Artwork = project.frame().art.restore(project.dimensions)
				if drawing:
					drawing.title = project.name
					drawing.preparation = project.get_meta("finished_preparation", {})
					drawing.protected_path = job.get("source_path", "")
					if not reference_destination.is_empty() and project.get_meta("approve_reference", false):
						if existing != view.project or existing.revision != destination.revision:
							_problem("The character project changed", "Open the picture from History and approve it from Character Production.")
							return
						studio._choose_file("Save the editable directional reference", studio.ART_FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
							if _protected_reference(path, drawing.protected_path):
								drawing.set_meta("protect_approved", true)
								studio._install_document(drawing)
								_problem("Save a separate copy", "This file is a source or approved reference. Your new picture is open in Draw Artwork. Save it under a new name, then choose it for approval.")
								return
							if path.get_extension().to_lower() != "pixelstudio" or drawing.save_project(path) != OK:
								_problem("Could not save the editable reference", "Choose a writable location and keep the .pixelstudio ending.")
								return
							if existing == view.project and existing.revision == destination.revision:
								studio._show_workspace("Character Production")
								_approve_drawing(drawing, existing, job.direction, path, false, studio._assisted.mark_accepted.bind(job, drawing.title, drawing.dimensions))
								studio._remember(path, drawing.title, "Drawing")
						, "Directional reference.pixelstudio", null, {"preview": studio.Browser.drawing_preview(drawing), "protected": [drawing.protected_path]})
						return
					studio._install_document(drawing)
					studio._assisted.mark_accepted(job, drawing.title, drawing.dimensions)
			)
			return
		if draft:
			_problem("Finish the open picture first", "You can reopen this animation from its original file or History afterward.")
			return
		if not paths.is_empty() and paths[0].get_extension().to_lower() == Project.EXTENSION:
			project.protected_path = paths[0]
		if project.get_meta("append_movement", false):
			if existing != view.project or existing.revision != destination.revision:
				_problem("The destination changed", "Reopen the result from History and keep it as a separate animation.")
				return
			if existing.dimensions != project.dimensions and project.dimensions.x >= existing.dimensions.x and project.dimensions.y >= existing.dimensions.y:
				var message := "All existing movements will have %d × %d pixels of drawing space. Their visible size, positions, ground and origin stay the same. This change can be undone." % [project.dimensions.x, project.dimensions.y]
				_confirm("Expand common space and add this movement?", message, _keep_appended.bind(existing, project, job, true))
			else:
				_keep_appended(existing, project, job, false)
			return
		if not references.is_empty() and job.get("approved_reference", false):
			var reference_name := str(job.get("character_name", "")).strip_edges()
			project.set_master(references[0], reference_name)
		protect(func() -> void:
			_show_project(project, paths)
			studio._assisted.mark_accepted(job, project.name, project.dimensions)
		)
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(840, 545))


func _keep_appended(existing: Project, added: Project, job: Dictionary, expand: bool) -> void:
	if existing != view.project or existing.revision != job.animation_destination.revision:
		_problem("The project changed", "Review the returned movement again from Create Artwork.")
		return
	if not existing.append_movement(added, expand):
		_problem("Could not add this movement", existing.edit_problem + " You can reopen the returned GIF and keep it separately.")
		return
	studio._show_workspace("Animation Studio", true)
	view.changed()
	studio._assisted.mark_accepted(job, existing.name + " · " + added.sequence().name, added.dimensions)
	if not existing.character_name.is_empty():
		studio._show_workspace("Character Production")


func save_original_gif(bytes: PackedByteArray, preview: Image = null) -> void:
	if not preview and studio._assisted.animation_result == bytes and not studio._assisted.animation_preview.get("frames", []).is_empty():
		preview = studio._assisted.animation_preview.frames[0].image
	studio._choose_file("Save original GIF", "*.gif ; Animated GIF", FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		if path.get_extension().to_lower() != "gif" or Artwork.write_local(path, bytes) != OK:
			_problem("Could not save original GIF", "Keep the .gif extension and choose a writable folder.")
		else:
			studio.Browser.remember_artwork(studio._artwork_locations().data, path)
	, "original-animation.gif", null, {"preview": preview})


func ai_for_draft_selection() -> void:
	if draft and studio._editor.canvas.selection:
		studio._layer_work.action("ai_selection")
	else:
		studio._editor.set_notice("Use a box, freehand outline, or connected color to select the area first.")


func _bake() -> void:
	_confirm("Make every pose an editable picture?", "The studio will keep the visible positions and layers of this movement and turn the calculated poses into editable pictures. Undo restores the saved poses.", func() -> void:
		var project := view.project
		var token := project.token()
		var indices_values: Array[int] = []
		for index in project.sequence().frames.size():
			indices_values.append(index)
		_work("Making editable animation pictures…", _edit_batch.bind(project.sequence().duplicate(true), project.dimensions, indices_values, "bake", {}), _accept_batch.bind(token, true))
	)


func _show_piece(visible: bool) -> void:
	var project := view.project
	if view.picked.is_empty():
		view.notice("Choose a piece first.")
		return
	var before := project.snapshot()
	var movement := project.sequence()
	var frames: Array = movement.frames
	var captured: Array[Dictionary] = []
	for index in frames.size():
		var art: Art = frames[index].art
		if art.pieces.has(view.picked):
			var pose := Render.pose_at(movement, index, view.picked, art.pieces[view.picked], project.dimensions)
			pose.visible = visible
			captured.append({"index": index, "pose": pose})
	for item in captured:
		frames[item.index].poses[view.picked] = item.pose
	_change(project._apply(before), "Piece visibility updated across this movement.")


func _replace_piece_dialog() -> void:
	if view.picked.is_empty():
		view.notice("Choose a piece to replace first.")
		return
	var library = studio._components.library
	library.refresh()
	if library.records.is_empty():
		view.notice("Save an artwork piece for reuse before replacing this piece.")
		return
	var form := _dialog("Replace this piece throughout the movement", "Review replacement", 475)
	var labels: Array[String] = []
	for entry in library.records:
		labels.append(entry.asset.name)
	var picker := _pick(form.body, "Choose reusable artwork", labels)
	form.body.add_child(UI.wrapped("The new art uses the current piece’s rotation point. Its artwork and proportions are kept. Check how it fits before applying it to every picture.", 13))
	_finish_form(form, func() -> void:
		var loaded: Dictionary = library.open(library.records[picker.selected].asset.id)
		if loaded.has("error"):
			_problem("Could not open the reusable piece", loaded.error)
			return
		_replacement_preview(loaded.document)
	)


func _replacement_preview(source: Artwork) -> void:
	var project := view.project
	var token := project.token()
	var form := _dialog("Preview equipment or piece replacement", "Replace this piece across the movement", 540)
	var reviews := UI.row(form.body, 6)
	var old := Render.picture(project.sequence(), project.current, project.dimensions, 220)
	var temp := _edit_batch(project.sequence(), project.dimensions, [project.current], "equipment", {"id": view.picked, "source": source})
	if temp.has("error"):
		form.dialog.queue_free()
		_problem("Could not preview the replacement", temp.error)
		return
	var move := project.sequence().duplicate(true)
	move.frames[project.current].art = temp.changed[project.current]
	var next := Render.picture(move, project.current, project.dimensions, 220)
	for data in [["Current", old], ["Proposed", next]]:
		var col := UI.column(reviews, 4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label(data[0], 14, UI.TEXT, "heading"))
		if data[1]:
			col.add_child(UI.art_preview(data[1], Vector2(228, 208)))
	form.body.add_child(UI.wrapped("The replacement is positioned at the existing rotation point. Artwork extending beyond the canvas will be trimmed. Undo keeps the previous version available.", 12))
	_finish_form(form, func() -> void:
		if not project.matches(token):
			view.notice("The target picture changed. Open a new replacement preview.")
			return
		var values: Array[int] = []
		for index in project.sequence().frames.size():
			values.append(index)
		_work("Replacing the selected piece…", _edit_batch.bind(project.sequence().duplicate(true), project.dimensions, values, "equipment", {"id": view.picked, "source": source}), _accept_batch.bind(token, false))
	)


func _batch_dialog(kind: String) -> void:
	var form := _dialog("Change selected pictures", "Apply to selected pictures", 420)
	form.body.add_child(UI.wrapped("Apply the same change to %d selected picture(s). Undo restores the previous pixels." % view.selected.size(), 13))
	if kind == "batch_move":
		var x := _number(form.body, "Move across", -4096, 4096, 0)
		var y := _number(form.body, "Move down", -4096, 4096, 0)
		form.body.add_child(UI.wrapped("Any pixels moved past the edges will be trimmed.", 12))
		_finish_form(form, func() -> void: _batch_start(kind, {"delta": Vector2i(int(x.value), int(y.value))}))
	else:
		var sampled := _picker_color(form.body, "Color to replace", Color("#ffffff"))
		var replacement := _picker_color(form.body, "New color", Color("#ffb171"))
		var tolerance := _number(form.body, "Include similar colors (%)", 0, 100, 0)
		_finish_form(form, func() -> void:
			_batch_start(kind, {"replace": true, "from": sampled.color, "to": replacement.color, "tolerance": tolerance.value / 100.0, "palette": "", "levels": 0, "dither": false, "hue": 0.0, "saturation": 1.0, "contrast": 1.0, "brightness": 0.0})
		)


func _picker_color(parent: Node, caption: String, value: Color) -> ColorPickerButton:
	var row := UI.row(parent, 5)
	row.add_child(UI.label(caption, 13, UI.MUTED))
	UI.spacer(row)
	var picker := ColorPickerButton.new()
	picker.color = value
	picker.custom_minimum_size = Vector2(55, 27)
	row.add_child(picker)
	return picker


func _batch_start(kind: String, settings: Dictionary) -> void:
	if kind == "paste_pixels":
		var copied: Dictionary = studio._editor.clipboard
		if copied.is_empty():
			view.notice("Copy selected artwork in Draw Artwork first. Then return and select the destination pictures.")
			return
		settings = copied.duplicate()
	var project := view.project
	var chosen := view.selected.duplicate()
	var token := project.token()
	_work("Updating the selected pictures…", _edit_batch.bind(project.sequence().duplicate(true), project.dimensions, chosen, kind, settings), _accept_batch.bind(token, false))


static func _edit_batch(movement: Dictionary, extent: Vector2i, selected: Array[int], kind: String, settings: Dictionary) -> Dictionary:
	var changed := {}
	var bytes := 0
	var moves := {}
	for index in selected:
		var art: Art = movement.frames[index].art
		var drawing := Render.editable(movement, index, extent) if kind == "bake" else art.restore(extent)
		if not drawing:
			return {"error": "The studio could not prepare all selected pictures. Try changing fewer pictures."}
		match kind:
			"batch_colors":
				for layer in drawing.layers:
					if layer.image and not layer.locked:
						layer.image = Changes.colors(layer.image, settings)
			"batch_move":
				var delta: Vector2i = settings.delta
				for layer in drawing.layers:
					if not layer.image or layer.locked:
						continue
					var old := Artwork.layer_bounds(layer)
					var requested := Rect2i(old.position + delta, old.size)
					var destination := Rect2i(Vector2i.ZERO, extent).intersection(requested)
					layer.image = layer.image.get_region(Rect2i(destination.position - requested.position, destination.size)) if destination.has_area() else null
					layer.offset = destination.position if destination.has_area() else Vector2i.ZERO
				for id in drawing.placements:
					if drawing.layers.any(func(layer: Dictionary) -> bool: return layer.group == id and layer.locked):
						continue
					var info: Dictionary = drawing.placements[id]
					info.pivot = Details.packed((Details.pair(info.pivot) + delta).clamp(Vector2i.ZERO, extent - Vector2i.ONE))
					for mark in info.points:
						mark.pixel = Details.packed(Details.pair(mark.pixel) + delta)
					info.points = Details.clean_points(info.points, Rect2i(Vector2i.ZERO, extent))
					if movement.frames[index].poses.has(id):
						var pose: Dictionary = movement.frames[index].poses[id].duplicate()
						pose.pivot = Details.packed((Details.pair(pose.pivot) + delta).clamp(Vector2i.ZERO, extent - Vector2i.ONE))
						if not moves.has(index):
							moves[index] = {}
						moves[index][id] = pose
			"paste_pixels":
				var issue := drawing.add_piece(settings.picture, settings.position, settings.get("name", "Pasted frame pixels"), settings.get("opacity", 1.0))
				if not issue.is_empty():
					return {"error": issue}
			"equipment":
				var id: String = settings.id
				if not drawing.placements.has(id):
					continue
				var source: Artwork = settings.source
				var original: Dictionary = drawing.placements[id]
				var position := Details.pair(original.pivot) - Details.pair(source.asset.get("pivot"), source.dimensions / 2)
				var item := Components.transformed(source, Components.settings(source.dimensions), position, extent, 1.0)
				if item.has("error"):
					return item
				item.detail.attached_to = original.get("attached_to", "")
				item.detail.pivot = original.pivot
				var issue := drawing.place_layers(item.layers, item.detail, id, id)
				if not issue.is_empty():
					return {"error": issue}
		var captured := Art.capture(drawing)
		if captured.has("error"):
			return captured
		bytes += captured.art.bytes
		if bytes > Project.MAX_MEMORY:
			return {"error": "The edited pictures need too much room. Change fewer pictures at a time."}
		changed[index] = captured.art
	return {"changed": changed, "poses": moves}


func _accept_batch(result: Dictionary, token: Dictionary, baked: bool) -> void:
	if result.has("error"):
		_problem("Could not update the pictures", result.error)
		return
	var project := view.project
	if not project or not project.matches(token):
		view.notice("The target changed before the task finished. Nothing was applied.")
		return
	if project.update_art(result.changed, baked):
		for index in result.poses:
			for id in result.poses[index]:
				project.sequence().frames[index].poses[id] = result.poses[index][id]
		_change(true, "Editable pictures saved. Use Undo to restore the previous artwork.")
	else:
		_change(false)


func _work(message: String, task: Callable, done: Callable) -> void:
	if _worker:
		view.notice("Wait for the current animation task to finish.")
		return
	view.notice(message)
	_worker = Thread.new()
	if _worker.start(task) != OK:
		_worker = null
		_problem("Could not start the animation task", "Try closing another app to free memory.")
		return
	_done = done
	set_process(true)


func _process(_delta: float) -> void:
	if not _worker or _worker.is_alive():
		return
	var result: Variant = _worker.wait_to_finish()
	_worker = null
	set_process(false)
	var callback := _done
	_done = Callable()
	callback.call(result)


func _sheet_import(path: String) -> void:
	var loaded := PictureFiles.open_picture(path)
	if loaded.has("error"):
		_problem("Could not open the sprite sheet", loaded.error)
		return
	var dialog := Sheet.new()
	dialog.source = loaded.image
	dialog.import_pictures = func(cells: Array[Rect2i]) -> void:
		_work("Reading pictures from the sheet…", Files.extract.bind(loaded.image, cells), _imported.bind(path))
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(850, 555))


func _companion(path: String) -> void:
	_work("Reading sheet timing and pictures…", Files.import_companion.bind(path), _imported.bind(path))


func _imported(result: Dictionary, path: String) -> void:
	if result.has("error"):
		_problem("Could not import the sprite sheet", result.error)
		return
	var project := Project.new(result.size)
	project.name = path.get_file().get_basename().trim_suffix(".frames")
	var movements: Array = result.get("movements", [{"name": "Imported pictures", "direction": "Front", "frames": result.get("frames", [])}])
	project.sequences.clear()
	project.directions.clear()
	for entry in movements:
		if entry.direction not in project.directions:
			project.directions.append(entry.direction)
		var movement := Project._sequence(entry.name, entry.direction, "")
		if entry.has("plays"):
			movement.plays = entry.plays
			movement.loop = entry.plays != 1
		movement.frames.clear()
		for item in entry.frames:
			var frame := Project._frame(item.art, item.ms)
			if not item.get("enabled", true):
				frame.enabled = false
			movement.frames.append(frame)
		project.sequences.append(movement)
	if Details.valid_pair(result.get("origin")):
		project.guides.origin = result.origin
	if Details.whole(result.get("ground")):
		project.guides.ground = int(result.ground)
	project.guides = Project._clean_guides(project.guides, project.dimensions)
	var sources: Array[String] = [path]
	sources.append_array(result.get("sources", []))
	_show_project(project, sources)
	view.notice("Imported %d named movement(s). Each picture can be edited." % movements.size())


func _sheet_export() -> void:
	var dialog := Sheet.new()
	dialog.project = view.project
	dialog.frames_selected = view.selected.duplicate()
	dialog.export_sheet = _choose_sheet_destination
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(850, 555))


func _choose_sheet_destination(plan: Dictionary) -> void:
	var project := view.project
	studio._choose_file("Save sprite sheet PNG", studio.PNG_FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		if not _safe_export(path):
			return
		_work("Writing sprite sheet and timing…", Files.save_sheet.bind(path, project.dimensions, plan.batch, plan.plan, plan.opaque, project.guides.duplicate()), _exported.bind(path))
	, studio._file_stem(project.name) + "-sheet.png", null, {"protected": _sources, "companion": Files.MANIFEST})


func _export(kind: String) -> void:
	var project := view.project
	var one := kind == "export_frames"
	var chosen: Array[int] = []
	if one:
		chosen.assign(view.selected)
	var animated := kind == "export_animated"
	var form := _dialog("Export finished animation pictures", "Choose where to save", 448)
	var include := CheckBox.new()
	include.text = "Include pictures turned off in the timeline"
	form.body.add_child(include)
	var playback := _pick(form.body, "Playback in the exported copy", ["Keep authored playback", "Repeat continuously", "Play once"])
	playback.visible = animated
	_finish_form(form, func() -> void:
		var batch := Files.jobs(project, false, chosen, false, include.button_pressed)
		if batch.is_empty():
			_problem("There are no selected pictures to export", "Enable a picture or choose to include pictures turned off in the timeline.")
			return
		if animated and playback.selected != 0:
			var movement := Files.with_playback(batch[0].movement, ["authored", "repeat", "once"][playback.selected])
			for job in batch:
				job.movement = movement
		_save_export(project, batch, animated)
	)


func _save_export(project: Project, batch: Array[Dictionary], animated: bool) -> void:
	var filter: String = "*.png ; Animated PNG" if animated else studio.PNG_FILTER
	var heading := "Save animated PNG" if animated else "Save animation pictures as PNG"
	studio._choose_file(heading, filter, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
		if not _safe_export(path):
			return
		var job := Files.save_animated.bind(path, project.dimensions, batch, Files.play_count(batch[0].movement) != 1) if animated else Files.save_frames.bind(path, project.dimensions, batch)
		_work("Writing the selected animation pictures…", job, _exported.bind(path))
	, studio._file_stem(project.name + "-" + project.sequence().name) + ".png", null, {"protected": _sources, "preview": studio.Browser.motion_preview(project)})


func _safe_export(path: String) -> bool:
	if path.get_extension().to_lower() != "png":
		_problem("Choose a PNG picture", "Use the suggested .png file ending.")
		return false
	for original in _sources:
		if studio._same_path(path, original):
			_problem("Choose a new file name", "Keep the original picture and export the animation under another name.")
			return false
	return true


func _exported(problem: String, path := "") -> void:
	if problem.is_empty():
		view.notice("Export finished. Your editable animation stays available.")
		if not path.is_empty():
			studio._last_export = path
			if FileAccess.file_exists(path):
				studio.Browser.remember_artwork(studio._artwork_locations().data, path)
		studio._learning.record_action("export")
	else:
		_problem("Could not finish export", problem)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
