extends Node

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const Selection = preload("res://src/art_selection.gd")
const PieceDialog = preload("res://src/piece_dialog.gd")
const UI = preload("res://src/studio_style.gd")
const ADD := "Add as a new layer"
const REPLACE := "Replace the selected layer"
const REPLACE_AREA := "Replace only the selected area"
const SEPARATE := "Open as a separate drawing"

var studio: Control


func target() -> Dictionary:
	var artwork: Artwork = studio.document
	return {"id": artwork.get_instance_id(), "revision": artwork.revision_number(), "layer": artwork.selected, "selection": studio._editor.canvas.selection}


func current(token: Dictionary) -> bool:
	var artwork: Artwork = studio.document
	return artwork != null and token.id == artwork.get_instance_id() and token.revision == artwork.revision_number() and token.layer == artwork.selected and token.selection == studio._editor.canvas.selection


func _sample(artwork: Artwork, cleared: Selection = null, skip := -1, first := 0, end := -1) -> Image:
	var scale := minf(1.0, 320.0 / maxi(artwork.dimensions.x, artwork.dimensions.y))
	var dimensions := Vector2i((Vector2(artwork.dimensions) * scale).round()).max(Vector2i.ONE)
	if skip < 0 and scale == 1.0 and first == 0 and end < 0:
		return artwork.composite()
	if end < 0:
		end = artwork.layers.size()
	if end <= first:
		return null
	var image := Artwork.blank(dimensions)
	for y in dimensions.y:
		for x in dimensions.x:
			var at := Vector2i((Vector2(x + 0.5, y + 0.5) * Vector2(artwork.dimensions) / Vector2(dimensions)).floor())
			var color := Artwork.CLEAR
			for index in range(first, end):
				var layer := artwork.layers[index]
				if not layer.visible or not layer.image or layer.opacity <= 0 or (index == skip and (not cleared or cleared.includes(at))):
					continue
				var sample := Artwork.layer_sample(layer, at)
				sample.a *= layer.opacity
				color = color.blend(sample)
			image.set_pixel(x, y, color)
	return image


func _open_piece(picture: Image, position: Vector2i, kind: String, destinations: Array[String], caption: String, acceptance: Callable, preview: Image = null) -> PieceDialog:
	var dialog := PieceDialog.new()
	dialog.source = picture
	dialog.extent = studio.document.dimensions if studio.document and preview else picture.get_size()
	dialog.overview = preview
	dialog.origin = position
	dialog.kind = kind
	dialog.choices = destinations
	dialog.suggested_name = caption
	dialog.accept_piece = acceptance
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(880, 580))
	return dialog


func action(value: String) -> void:
	match value:
		"layer_plan": _plan()
		"ai_new", "ai_layer", "ai_selection", "ai_variation": _choose_ai(value)
		"transform", "colors", "light", "isolate", "convert_piece": _adjust(value)
		"import_layer": studio._choose_assisted_picture(_import_layer)
		"export_layer": _export_layer()
		"copy_whole_layer": _copy_layer()
		"paste", "paste_layer": _paste_piece(value == "paste_layer")
		"duplicate_piece", "copy_layer", "copy_drawing": _selection_piece(value)
		"reference": _reference()


func _adjust(kind: String) -> void:
	var artwork: Artwork = studio.document
	var token := target()
	var selection: Selection = token.selection
	var piece := artwork.layer_piece(selection)
	if piece.is_empty():
		studio._editor.set_notice("Draw or import something on this layer first.")
		return
	var name := str(artwork.layers[artwork.selected].name)
	var destinations: Array[String] = ["Apply to selected pixels" if selection else "Apply to this layer", ADD, SEPARATE]
	if kind == "transform" and selection:
		destinations[0] = "Move selected pixels"
	var preview := _sample(artwork)
	var dialog := _open_piece(piece.picture, piece.position, "convert" if kind == "convert_piece" else kind, destinations, name + " edit", _accept_adjustment.bind(token, kind), preview)
	dialog._action.item_selected.connect(func(index: int) -> void:
		if kind == "light":
			dialog.inputs.separate.button_pressed = index == 1
		_preview_destination(dialog, artwork, token, destinations[index])
	)
	dialog._action.item_selected.emit(0)


func _accept_adjustment(action_name: String, picture: Image, position: Vector2i, title: String, opacity: float, token: Dictionary, kind: String) -> String:
	if action_name == SEPARATE:
		return _separate(picture, opacity)
	if not current(token):
		return "The drawing, layer, or selected pixels changed. Start a new preview, or open this picture on its own."
	var artwork: Artwork = studio.document
	var selection: Selection = token.selection
	var problem := ""
	if action_name == ADD:
		problem = artwork.add_piece(picture, position, title, opacity)
	elif selection and kind == "transform":
		problem = artwork.put_piece(picture, position, selection, null, false, opacity)
		if problem.is_empty():
			studio._editor.canvas.set_selection(null)
	elif selection:
		problem = artwork.put_piece(picture, position, null, selection, false, opacity)
	else:
		problem = artwork.put_piece(picture, position, null, null, true, opacity)
	return _applied(problem, "Artwork updated. Undo restores the previous pixels.")


func _separate(picture: Image, opacity: float, protected_path := "") -> String:
	studio._open_assisted_drawing.call_deferred(picture if is_equal_approx(opacity, 1.0) else Artwork.faded(picture, opacity), protected_path)
	return ""


func convert_reference(picture: Image, title: String, protected_path: String) -> void:
	_open_piece(picture, Vector2i.ZERO, "convert", [SEPARATE], title, func(_action: String, result: Image, _position: Vector2i, _name: String, opacity: float) -> String:
		return _separate(result, opacity, protected_path)
	)


func _import_layer(file_path: String) -> void:
	var loaded := Art.open_picture(file_path)
	if loaded.has("error"):
		studio._report_problem("Could not open picture", loaded.error)
		return
	_place(loaded.image, target(), file_path.get_file().get_basename(), ADD, Vector2i.ZERO, 1.0, file_path)


func _copy_layer() -> void:
	var artwork: Artwork = studio.document
	var layer := artwork.layers[artwork.selected]
	if not layer.image:
		studio._editor.set_notice("This layer is empty.")
		return
	var piece := artwork.layer_piece()
	if piece.is_empty():
		studio._editor.set_notice("This layer is empty.")
		return
	piece.name = layer.name
	piece.opacity = layer.opacity
	studio._editor.clipboard = piece
	studio._editor.set_notice("Layer copied. Open another drawing, then choose Paste copied layer.")


func _paste_piece(as_layer: bool) -> void:
	var piece: Dictionary = studio._editor.clipboard
	if piece.is_empty():
		studio._editor.set_notice("Copy some selected pixels or a layer first.")
		return
	_place(piece.picture, target(), piece.get("name", "Pasted artwork"), ADD if as_layer else "Paste onto this layer", piece.position, piece.get("opacity", 1.0))


func _selection_piece(value: String) -> void:
	var artwork: Artwork = studio.document
	var token := target()
	if not token.selection:
		studio._editor.set_notice("Select the pixels you want first.")
		return
	var piece := artwork.layer_piece(token.selection)
	if piece.is_empty():
		studio._editor.set_notice("The selected layer has no pixels to copy.")
	elif value == "copy_drawing":
		_separate(piece.picture, 1.0)
	else:
		var position: Vector2i = piece.position + (Vector2i.ONE if value == "duplicate_piece" else Vector2i.ZERO)
		_place(piece.picture, token, "Selected artwork copy", "Paste onto this layer" if value == "duplicate_piece" else ADD, position)


func _export_layer() -> void:
	var artwork: Artwork = studio.document
	var layer := artwork.layers[artwork.selected]
	var dimensions := artwork.dimensions
	if not Artwork.memory_available(Artwork.pixel_bytes(dimensions) * 3):
		studio._editor.set_notice("There is not enough room to prepare this layer for export. Try closing another app.")
		return
	var pixels := artwork.layer_full_image(artwork.selected)
	var opacity: float = layer.opacity
	var protected_path: String = artwork.protected_path
	studio._write_finished_image("Save this layer as a PNG", layer.name, protected_path, func() -> Image:
		if not pixels:
			return Artwork.blank(dimensions)
		return pixels if is_equal_approx(opacity, 1.0) else Artwork.faded(pixels, opacity)
	, func() -> void: studio._editor.set_notice("Saved just the selected layer as a separate PNG."), artwork.protected_images)


func _choose_ai(action_name: String) -> void:
	if not studio.document:
		studio._show_workspace("Draw Artwork")
	var artwork: Artwork = studio.document
	var token := target()
	if action_name == "ai_selection" and not token.selection:
		studio._editor.set_notice("Select the pixels you want to improve first.")
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = {"ai_new": "Create something on a new layer", "ai_layer": "Change this layer", "ai_selection": "Improve this selected part", "ai_variation": "Make another version"}[action_name]
	dialog.max_size = Vector2i(560, 540)
	dialog.ok_button_text = "Continue to Create Artwork"
	var column := UI.column(dialog, 7)
	column.custom_minimum_size.x = 440
	column.add_child(UI.wrapped("Choose exactly what the AI can see. You will review the artwork before applying it. Online accepts a separate approval for uploads and cost.", 13))
	var name := LineEdit.new()
	name.name = "LayerAIPieceName"
	name.placeholder_text = "Name the piece you want to create"
	name.max_length = 80
	name.text = "New artwork piece" if action_name == "ai_new" else artwork.layers[artwork.selected].name
	column.add_child(name)
	var reference := OptionButton.new()
	reference.name = "LayerAIReference"
	for label in ["No reference", "Selected layer only", "Entire visible drawing", "Only selected pixels", "Drawing reference picture", "Choose a picture from this computer"]:
		reference.add_item(label)
	reference.set_item_disabled(3, not token.selection)
	reference.set_item_disabled(4, artwork.reference.is_empty())
	reference.select(3 if action_name == "ai_selection" else (1 if action_name != "ai_new" else 0))
	column.add_child(reference)
	var description := TextEdit.new()
	description.name = "LayerAIDescription"
	description.placeholder_text = "Describe this piece. What does it show, and how should it look?"
	description.custom_minimum_size.y = 90
	description.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	column.add_child(description)
	dialog.confirmed.connect(func() -> void:
		var details := {"name": name.text, "draft": description.text, "action": action_name, "reference": reference.selected}
		dialog.queue_free()
		if not current(token):
			studio._editor.set_notice("The drawing changed. Choose an AI action again to use the current drawing.")
			return
		if details.reference == 5:
			studio._choose_assisted_picture(_ai_file.bind(token, details))
		else:
			_begin_ai(token, details)
	)
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered()


func _ai_file(file_path: String, token: Dictionary, details: Dictionary) -> void:
	var opened := Art.open_picture(file_path)
	if opened.has("error"):
		studio._report_problem("Could not open that reference", opened.error)
		return
	_begin_ai(token, details, opened.image, file_path.get_file(), file_path)


func _begin_ai(token: Dictionary, details: Dictionary, image: Image = null, label := "", protected_path := "") -> void:
	if not current(token):
		studio._editor.set_notice("The drawing changed. Start the request again to choose the current drawing.")
		return
	var artwork: Artwork = studio.document
	var selection: Selection = token.selection
	if details.reference in [1, 2, 3] and not Artwork.memory_available(Artwork.pixel_bytes(artwork.dimensions) * 3):
		studio._editor.set_notice("This reference needs more room in memory. Choose a smaller area or a smaller picture.")
		return
	match details.reference:
		1:
			var layer := artwork.layers[artwork.selected]
			var source := artwork.layer_full_image(artwork.selected)
			image = source.duplicate() if source else null
			label = layer.name
		2:
			image = artwork.composite()
			label = "Visible drawing layers"
		3:
			var chosen := artwork.layer_piece(selection) if selection else {}
			image = chosen.get("picture")
			label = "Selected layer pixels"
		4:
			image = artwork.reference.image
			label = artwork.reference.title
	if details.reference != 0 and not image:
		studio._editor.set_notice("There are no pixels in that source. Choose another reference or create from a description.")
		return
	var context := {"target": token, "name": details.name, "action": details.action, "reference": details.reference}
	studio._show_workspace("Create Artwork")
	studio._assisted.begin_layer_request(context, details.draft, image, label, protected_path, artwork.dimensions)


func place_result(picture: Image, job: Dictionary) -> void:
	if not studio.document:
		studio._show_workspace("Draw Artwork")
	var context: Dictionary = job.get("layer_context", {})
	var token: Dictionary = context.get("target", job.get("drawing_target", target()))
	var action_name: String = context.get("action", "")
	var main_action := REPLACE_AREA if action_name == "ai_selection" else (REPLACE if action_name == "ai_layer" else ADD)
	var name: String = context.get("name", "Created artwork")
	studio._show_workspace("Draw Artwork")
	var marked: Selection = token.selection
	var position := marked.bounds.position if main_action == REPLACE_AREA and marked else Vector2i.ZERO
	var fit := marked.bounds.size if main_action == REPLACE_AREA and marked else studio.document.dimensions as Vector2i
	var fitted: Image = picture
	if main_action == REPLACE_AREA and marked:
		var original: Image = job.images[0] if not job.images.is_empty() else null
		if original and context.get("reference", -1) in [1, 2] and original.get_size() == studio.document.dimensions:
			fitted = Art.selection_patch(picture, original.get_size(), marked.bounds)
		else:
			fitted = Art.fit_picture(picture, fit, 2)
	_place(fitted if fitted else picture, token, name, main_action, position, 1.0, job.get("source_path", ""))


func _place(picture: Image, token: Dictionary, caption: String, first: String, position := Vector2i.ZERO, opacity := 1.0, protected_path := "") -> void:
	var artwork: Artwork = studio.document
	var destinations: Array[String] = []
	var preview := _sample(artwork)
	if current(token):
		destinations.append(first)
		for item in [ADD, REPLACE, REPLACE_AREA]:
			if item not in destinations and (item != REPLACE_AREA or token.selection):
				destinations.append(item)
	else:
		studio._editor.set_notice("The request's drawing, layer, or selection changed. Open the result on its own.")
	destinations.append(SEPARATE)
	var dialog := _open_piece(picture, position, "place", destinations, caption, _accept_placement.bind(token, protected_path), preview)
	if not is_equal_approx(opacity, 1.0):
		dialog.inputs.opacity.value = roundf(opacity * 100)
	if current(token):
		dialog._action.item_selected.connect(func(index: int) -> void:
			_preview_destination(dialog, artwork, token, destinations[index])
		)
		dialog._action.item_selected.emit(0)
	else:
		dialog.set_drawing_layers(null, null, null, 1.0)


func _preview_destination(dialog: PieceDialog, artwork: Artwork, token: Dictionary, action_name: String) -> void:
	if action_name == SEPARATE:
		dialog.set_drawing_layers(null, null, null, 1.0)
		return
	var active_layer: int = token.layer
	var replacement := action_name in [REPLACE, REPLACE_AREA, "Apply to this layer", "Apply to selected pixels", "Move selected pixels"]
	var limit: Selection = token.selection if action_name in [REPLACE_AREA, "Apply to selected pixels"] else null
	var clear: Selection = token.selection if limit or action_name == "Move selected pixels" else null
	var lower := _sample(artwork, clear, active_layer if replacement else -1, 0, active_layer + 1)
	var upper := _sample(artwork, null, -1, active_layer + 1)
	var opacity: float = artwork.layers[active_layer].opacity if action_name != ADD else 1.0
	dialog.set_drawing_layers(lower, upper, limit, opacity)


func _accept_placement(action_name: String, picture: Image, position: Vector2i, name: String, opacity: float, token: Dictionary, protected_path := "") -> String:
	if action_name == SEPARATE:
		return _separate(picture, opacity, protected_path)
	if not current(token):
		return "The drawing, selected layer, or selected pixels changed. Start a fresh preview or open this result on its own."
	var artwork: Artwork = studio.document
	var problem := ""
	match action_name:
		ADD: problem = artwork.add_piece(picture, position, name, opacity)
		REPLACE: problem = artwork.put_piece(picture, position, null, null, true, opacity)
		REPLACE_AREA: problem = artwork.put_piece(picture, position, null, token.selection, false, opacity)
		_: problem = artwork.put_piece(picture, position, null, null, false, opacity)
	if problem.is_empty() and not protected_path.is_empty() and protected_path not in artwork.protected_images:
		artwork.protected_images.append(protected_path)
	return _applied(problem, "Artwork placed. You can edit it in Draw Artwork or undo the change.")


func _applied(problem: String, message: String) -> String:
	if problem.is_empty():
		studio._editor._refresh_layers()
		studio._editor.set_notice(message)
	return problem


func _reference() -> void:
	var artwork: Artwork = studio.document
	if artwork.reference.is_empty():
		studio._choose_assisted_picture(_import_reference.bind(target()))
		return
	var token := target()
	var dialog := ConfirmationDialog.new()
	dialog.title = "Drawing reference"
	dialog.ok_button_text = "Apply"
	var column := UI.column(dialog, 7)
	column.add_child(UI.label(artwork.reference.title, 16, UI.TEXT, "heading"))
	column.add_child(UI.wrapped("Use this picture while you draw. It stays out of finished images.", 13))
	var placement := OptionButton.new()
	placement.add_item("Beside the drawing")
	placement.add_item("Behind the drawing")
	placement.select(0 if artwork.reference.beside else 1)
	column.add_child(placement)
	var offset := UI.row(column, 4)
	var across := _reference_number(offset, "Across ", artwork.reference.position.x)
	var down := _reference_number(offset, "Down ", artwork.reference.position.y)
	var opacity := _reference_number(column, "Visibility % ", roundf(artwork.reference.opacity * 100), 0, 100)
	var visible_box := CheckButton.new()
	visible_box.text = "Show reference"
	visible_box.button_pressed = artwork.reference.visible
	column.add_child(visible_box)
	column.add_child(UI.button("Open a different picture", "Replace this reference with another file.", func() -> void:
		dialog.queue_free()
		studio._choose_assisted_picture(_import_reference.bind(token))
	))
	column.add_child(UI.button("Remove reference", "Remove the guide. Undo restores it.", func() -> void:
		dialog.queue_free()
		if current(token):
			artwork.set_reference({})
			_reference_changed()
	))
	dialog.confirmed.connect(func() -> void:
		if current(token):
			var value := artwork.reference.duplicate()
			value.beside = placement.selected == 0
			value.position = Vector2i(int(across.value), int(down.value))
			value.visible = visible_box.button_pressed
			value.opacity = opacity.value / 100
			artwork.set_reference(value)
			_reference_changed()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered()


func _reference_number(parent: Node, caption: String, value: float, low := -4096, high := 4096) -> SpinBox:
	var field := SpinBox.new()
	field.min_value = low
	field.max_value = high
	field.prefix = caption
	field.value = value
	parent.add_child(field)
	return field


func _import_reference(path: String, token: Dictionary) -> void:
	if not current(token):
		return
	var loaded := Art.open_picture(path)
	if loaded.has("error"):
		studio._report_problem("Could not open drawing reference", loaded.error)
		return
	var artwork: Artwork = studio.document
	if path not in artwork.protected_images:
		artwork.protected_images.append(path)
	artwork.set_reference({"image": loaded.image, "title": path.get_file(), "position": Vector2i.ZERO, "opacity": 0.65, "beside": true, "visible": true})
	_reference_changed()


func _reference_changed() -> void:
	_applied("", "Drawing reference updated.")
	studio._editor.canvas.fit()


func _plan() -> void:
	var planner := preload("res://src/layer_plan.gd").new()
	planner.document = studio.document
	planner.create_layer.connect(func(name: String, description: String) -> void:
		_begin_ai(target(), {"name": name, "draft": description, "action": "ai_new", "reference": 0})
	)
	planner.updated.connect(studio._editor._refresh_layers)
	planner.new_drawing.connect(func() -> void: studio._protect_changes(studio._new_artwork.bind(_plan)))
	studio.add_child(planner)
	planner.popup_centered_clamped(Vector2i(690, 570))
