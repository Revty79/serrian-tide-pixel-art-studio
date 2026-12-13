extends Node

signal collection_piece_requested(drawing: Artwork)

const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/component_art.gd")
const Library = preload("res://src/component_library.gd")
const LibraryView = preload("res://src/component_library_view.gd")
const DetailsView = preload("res://src/component_editor.gd")
const Adjustment = preload("res://src/art_operations.gd")
const PictureFiles = preload("res://src/assisted_art.gd")
const Piece = preload("res://src/piece_dialog.gd")
const UI = preload("res://src/studio_style.gd")

const PORTABLE_FILTER := "*.pixelpiece ; Reusable artwork\n*.pixelassembly ; Assembled artwork"
const ADD := "Add this independent copy"
const UPDATE := "Update this placed copy"
const MOVE := "Apply to this copy"

var studio: Control
var library: Library
var view: LibraryView
var _return_workspace := "Draw Artwork"
var _worker: Thread
var _pending := {}


func install(parent: Node, directory: String) -> void:
	library = Library.new(directory)
	view = LibraryView.new()
	view.name = "ReusableArtworkLibrary"
	view.library = library
	parent.add_child(view)
	view.requested.connect(_library_action)
	set_process(false)


func browse(purpose := "") -> void:
	if studio._workspace != "Asset Library":
		_return_workspace = studio._workspace if studio._workspace in ["Draw Artwork", "Fashion Studio"] else "Draw Artwork"
	view.purpose = purpose
	studio._show_workspace("Asset Library")


func action(name: String) -> void:
	match name:
		"pieces": browse()
		"save_piece", "save_layer_piece", "save_area_piece", "save_layers_piece": _capture(name)
		"save_assembly": _save_assembly()
		"edit_piece_details": edit_details()
		"fit_piece", "copy_placed", "update_placed", "remove_placed", "recolor_placed", "raise_piece", "lower_piece", "hide_piece": _placed_action(name)
		"custom_fashion": browse("body")
		"example_fashion": studio._show_demo_fashion()
		"copy_custom_drawing": _custom_drawing_copy()


func _library_action(name: String, id: String) -> void:
	match name:
		"visual": studio._choose_file("Place a reusable piece", PORTABLE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, use_catalog_piece.bind(view.purpose, _return_workspace))
		"catalog": studio._library.browse_pieces(view.purpose, _return_workspace)
		"new": studio._protect_changes(studio._new_artwork.bind(_prepare_blank))
		"picture": studio._protect_changes(func() -> void: studio._choose_assisted_picture(_import_picture))
		"ai":
			studio._assisted.leave_layer_request()
			studio._assisted._set_mode(0)
			studio._show_workspace("Create Artwork")
			studio._assisted._set_status("Describe the reusable piece. When the picture is ready, choose Edit as a reusable piece.")
		"import":
			studio._choose_file("Import portable artwork", PORTABLE_FILTER, FileDialog.FILE_MODE_OPEN_FILE, _import_portable)
		"favorite":
			var entry := library.record(id)
			if not entry.is_empty() and not library.favorite(id, not entry.favorite):
				_report("Could not change this favorite", "Make sure your library folder is writable.")
			view.refresh()
		"remove":
			_confirm("Remove saved artwork?", "This moves the library file into Removed. Drawings already using this piece keep their own copies.", func() -> void:
				var issue := library.remove(id)
				if not issue.is_empty():
					_report("Could not remove artwork", issue)
				view.refresh()
			)
		"export":
			var item := library.record(id)
			if item.is_empty():
				return
			var ext := Library.PIECE_EXT if item.asset.kind == "piece" else Library.ASSEMBLY_EXT
			var opened := library.open(id)
			if opened.has("error"):
				_report("Could not open artwork", opened.error)
				return
			studio._choose_file("Save a portable copy", "*.%s ; Editable reusable artwork" % ext, FileDialog.FILE_MODE_SAVE_FILE, _export_portable.bind(id), studio._file_stem(item.asset.name) + "." + ext, null, {"preview": studio.Browser.drawing_preview(opened.document)})
		"png": _export_png(id)
		"open", "variation":
			studio._protect_changes(_open_saved.bind(id, name == "variation"))
		"body":
			studio._protect_changes(_start_character.bind(id))
		"animate":
			var opened := library.open(id)
			if opened.has("error"):
				_report("Could not open artwork", opened.error)
			else:
				studio._animation.from_drawing(opened.document)
		"sprite":
			var opened := library.open(id)
			if opened.has("error"):
				_report("Could not open artwork", opened.error)
			else:
				studio._open_sprite_drawing(opened.document)
		"test_object":
			var opened := library.open(id)
			if opened.has("error"):
				_report("Could not open artwork", opened.error)
			else:
				collection_piece_requested.emit(opened.document)
		"place": _choose_place(id)


func _prepare_blank() -> void:
	var drawing: Artwork = studio.document
	drawing.set_asset(_default_details(drawing, "piece", "Hand drawn"))
	studio._editor.set_notice("Make any shape or picture. Use Save for reuse when you’re ready.")


func _import_picture(path: String) -> void:
	var result := PictureFiles.open_picture(path)
	if result.has("error"):
		_report("Could not open this picture", result.error)
		return
	var image: Image = result.image
	var source := Artwork.new(image.get_size())
	source.title = path.get_file().get_basename()
	source.protected_path = path
	source.layers[0] = Artwork.make_layer("Imported artwork", image)
	source.set_asset(_default_details(source, "piece", "Imported pixels"))
	studio._install_document(source)
	studio._editor.set_notice("Select the part to keep, or use Adjust artwork to remove the background. The source picture remains local.")


func from_ai(picture: Image, job: Dictionary) -> void:
	var review := Piece.new()
	review.title = "Prepare generated artwork for reuse"
	review.source = picture
	review.extent = picture.get_size()
	review.origin = Vector2i.ZERO
	review.kind = "place"
	review.suggested_name = str(job.get("layer_context", {}).get("name", "Generated artwork"))
	review.choices.assign(["Open as a separate drawing"])
	review.accept_piece = func(_action: String, image: Image, _at: Vector2i, name: String, opacity: float) -> String:
		studio._protect_changes.call_deferred(_install_generated.bind(image, name, opacity, job.get("source_path", ""), job.get("simulated", false)))
		return ""
	studio.add_child(review)
	review.popup_centered_clamped(Vector2i(880, 580))


func _install_generated(image: Image, name: String, opacity: float, protected_path: String, simulated: bool) -> void:
	var drawing := Artwork.new(image.get_size())
	drawing.title = name.strip_edges() if not name.strip_edges().is_empty() else "Generated artwork"
	drawing.layers[0] = Artwork.make_layer("Generated artwork", image, true, opacity)
	drawing.protected_path = protected_path
	drawing.set_asset(_default_details(drawing, "piece", "Simulated artwork" if simulated else "AI-generated artwork"))
	studio._install_document(drawing)
	studio._editor.set_notice("Refine the pixels here, then choose Save for reuse to keep this piece.")


func _default_details(drawing: Artwork, kind: String, origin: String) -> Dictionary:
	return Details.clean({"id": Details.new_id(), "revision": 1, "kind": kind, "name": drawing.title, "origin": origin}, drawing.dimensions)


func _capture(mode: String) -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		return
	if mode == "save_piece" and not drawing.asset.is_empty():
		edit_details()
		return
	var token: Dictionary = studio._layer_work.target()
	var mask: Selection = token.selection if mode == "save_area_piece" else null
	if mode == "save_area_piece" and not mask:
		_report("Select some artwork first", "Use a box, trace the shape with Freehand Selection, or click a connected color. Then choose Save selected pixels for reuse.")
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Choose what to save for reuse"
	dialog.ok_button_text = "Preview this piece"
	var content := UI.column(dialog, 7)
	content.custom_minimum_size = Vector2(530, 282)
	content.add_child(UI.wrapped("Choose the layers to keep. A selection copies only the pixels inside it. Use Remove the background in Draw Artwork if there are unwanted pixels around the subject.", 13))
	var choices := ItemList.new()
	choices.name = "ReusableLayerPicker"
	choices.select_mode = ItemList.SELECT_MULTI
	choices.custom_minimum_size.y = 180
	content.add_child(choices)
	for index in drawing.layers.size():
		var layer := drawing.layers[index]
		choices.add_item(layer.name + (" (hidden)" if not layer.visible else ""))
		if mode == "save_layer_piece" or mode == "save_area_piece":
			if index == drawing.selected:
				choices.select(index, false)
		elif mode == "save_piece" or layer.visible:
			choices.select(index, false)
	var trim := CheckButton.new()
	trim.text = "Trim empty space around the artwork"
	trim.button_pressed = mode != "save_piece"
	content.add_child(trim)
	dialog.confirmed.connect(func() -> void:
		var indices: Array[int] = []
		indices.assign(Array(choices.get_selected_items()))
		dialog.queue_free()
		if not studio._layer_work.current(token):
			_report("The drawing changed", "Choose the pixels and layers you want again.")
			return
		var result := Art.extract(drawing, indices, mask, trim.button_pressed)
		if result.has("error"):
			_report("Could not copy this artwork", result.error)
			return
		var piece: Artwork = result.document
		if indices.size() == 1:
			piece.title = drawing.layers[indices[0]].name
		var values := _default_details(piece, "piece", "Extracted artwork pixels" if mask or mode != "save_piece" else "Original drawing")
		values.points = result.points
		_details(piece, values, _save_new.bind(piece, false))
	)
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered()


func _save_assembly() -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		return
	var values: Dictionary = drawing.asset.duplicate(true)
	if values.is_empty() or values.kind == "piece":
		values = _default_details(drawing, "assembly", "Original assembly")
	_details(drawing, values, _save_drawing_details.bind(drawing, Callable(), true))


func edit_details(after := Callable()) -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		return
	var values: Dictionary = drawing.asset.duplicate(true)
	if editing_library(drawing):
		if values.is_empty():
			values = drawing.saved_asset.duplicate(true)
		values.id = drawing.saved_asset.id
		values.revision = drawing.saved_asset.revision
	if values.is_empty():
		values = _default_details(drawing, "piece", "Original drawing")
	_details(drawing, values, _save_drawing_details.bind(drawing, after, false))


func _details(drawing: Artwork, values: Dictionary, save: Callable) -> void:
	var dialog := DetailsView.new()
	dialog.document = drawing
	dialog.values = values
	dialog.save = save
	studio.add_child(dialog)
	if editing_library(drawing):
		dialog.ok_button_text = "Update saved artwork"
	dialog.popup_centered_clamped(Vector2i(870, 565))


func editing_library(drawing: Artwork) -> bool:
	return drawing and not drawing.saved_asset.is_empty() and studio._same_path(drawing.path, library._file(drawing.saved_asset.id))


func _save_drawing_details(values: Dictionary, drawing: Artwork, after: Callable, assembly: bool) -> String:
	if drawing != studio.document:
		return "This drawing is no longer open."
	var expected := int(drawing.saved_asset.revision) if editing_library(drawing) else 0
	if expected == 0 and not library.record(values.id).is_empty():
		values = values.duplicate(true)
		values.id = Details.new_id()
		values.revision = 1
	if expected > 0 and values.id != drawing.saved_asset.id and assembly:
		expected = 0
	var problem := _save_new(values, drawing, true, expected)
	if problem.is_empty() and after.is_valid():
		after.call_deferred()
	return problem


func _save_new(values: Dictionary, drawing: Artwork, attach_to_drawing: bool, expected := 0) -> String:
	var result := library.save_piece(drawing, values, expected)
	if result.has("error"):
		return result.error
	if attach_to_drawing:
		drawing.mark_saved(result.path)
		drawing.title = result.asset.name
		studio._editor._refresh_layers()
	studio._editor.set_notice("Saved “%s” in Reusable artwork." % result.asset.name)
	view.refresh()
	return ""


func _open_saved(id: String, variation: bool) -> void:
	var loaded := library.open(id)
	if loaded.has("error"):
		_report("Could not open artwork", loaded.error)
		return
	var drawing: Artwork = loaded.document
	if variation:
		drawing = drawing.copy_for_variation()
		if not drawing:
			_report("Could not copy artwork", "Try a smaller drawing or close another app to free memory.")
			return
	drawing.title = drawing.asset.name
	studio._install_document(drawing, "Fashion Studio" if drawing.asset.kind == "character" else "Draw Artwork")
	studio._editor.set_notice("Make and save an independent version." if variation else "Edit the artwork or choose Save for reuse to update the library.")


func _export_portable(path: String, id: String) -> void:
	var issue := library.export_file(id, path)
	if not issue.is_empty():
		_report("Could not save a portable copy", issue)
	else:
		studio._remember(path, path.get_file().get_basename(), "Drawing")
		view._help.text = "Portable copy saved. Open it on another computer to keep editing."


func _export_png(id: String) -> void:
	var loaded := library.open(id)
	if loaded.has("error"):
		_report("Could not open artwork", loaded.error)
		return
	var drawing: Artwork = loaded.document
	studio._write_finished_image("Save reusable artwork as PNG", drawing.asset.name, "", func() -> Image: return drawing.composite(), func() -> void:
		view._help.text = "Finished picture saved with clear areas preserved."
	, drawing.protected_images, studio.Browser.drawing_preview(drawing))


func _import_portable(path: String, separate := false) -> void:
	var imported := library.import_file(path, separate)
	if imported.get("duplicate", false):
		_confirm("Keep a separate imported version?", imported.error, _import_portable.bind(path, true))
	elif imported.has("error"):
		_report("Could not import reusable artwork", imported.error)
	else:
		view.refresh()
		view.select_piece(imported.asset.id)
		view._help.text = "Imported the editable artwork and its details."


func _custom_drawing_copy() -> void:
	var drawing: Artwork = studio.document
	if not drawing or drawing.asset.get("kind") != "character":
		return
	studio._protect_changes(func() -> void:
		var copy: Artwork = drawing.copy_for_variation()
		if not copy:
			_report("Could not copy the character", "This copy needs more memory.")
			return
		var values := copy.asset.duplicate(true)
		values.kind = "assembly"
		copy.set_asset(values)
		studio._install_document(copy)
	)


func _start_character(id: String) -> void:
	var loaded := library.open(id)
	if loaded.has("error"):
		_report("Could not open the character body", loaded.error)
		return
	var body: Artwork = loaded.document
	_dress_body(body)


func _dress_body(body: Artwork) -> void:
	var drawing := Artwork.new(body.dimensions)
	drawing.title = body.asset.name + " outfit"
	var values := _default_details(drawing, "character", "Original character assembly")
	for key in ["category", "tags", "view", "style", "physical"]:
		values[key] = body.asset[key]
	values.tags.append(body.asset.name)
	drawing.set_asset(values)
	var prepared := Art.transformed(body, Art.settings(body.dimensions), Vector2i.ZERO, body.dimensions, 1.0)
	if prepared.has("error"):
		_report("Could not set up the character", prepared.error)
		return
	var issue := drawing.place_layers(prepared.layers, prepared.detail, Details.new_id())
	if not issue.is_empty():
		_report("Could not set up the character", issue)
		return
	library.mark_used(body.asset.id)
	studio._install_document(drawing, "Fashion Studio")
	studio._editor.set_notice("Add hair, clothes, or gear from Reusable pieces. Use connection points to help align them.")


func _choose_place(id: String) -> void:
	if not studio.document:
		studio._new_artwork(_choose_place.bind(id))
		return
	var loaded := library.open(id)
	if loaded.has("error"):
		_report("Could not open the piece", loaded.error)
		return
	var source: Artwork = loaded.document
	studio._show_workspace(_return_workspace)
	_place_on_drawing(source)


func use_catalog_piece(path: String, purpose: String, workspace: String) -> void:
	var source := _catalog_piece(path)
	if not source:
		_report("Could not open reusable artwork", "Choose a saved piece or assembly that is still available on this computer.")
		return
	match purpose:
		"sprite": studio._open_sprite_drawing(source)
		"body":
			studio._protect_changes(_dress_body.bind(source))
		"test_object":
			studio._show_workspace("Object Studio")
			collection_piece_requested.emit(source)
		_:
			studio._show_workspace(workspace)
			_place_on_drawing(source)


func _catalog_piece(path: String) -> Artwork:
	var loaded := Artwork.load_project(path)
	var source: Artwork = loaded.get("document")
	return source if source and not source.asset.is_empty() else null


func _place_on_drawing(source: Artwork) -> void:
	var suggested := Details.pair(source.asset.default_position)
	if suggested == Vector2i.ZERO:
		suggested = Artwork.placement(source.dimensions, studio.document.dimensions, Vector2i.ONE)
	_place(source, ADD, "", suggested)


func _placed_action(action_name: String) -> void:
	var drawing: Artwork = studio.document
	if not drawing:
		return
	var group_id: String = drawing.layers[drawing.selected].group
	var group: Dictionary = drawing.placements.get(group_id, {})
	if group.is_empty():
		_report("Choose a placed piece", "Select one of its layers on the right. You can add a piece from Reusable artwork.")
		return
	match action_name:
		"remove_placed":
			_confirm("Remove this placed copy?", "Remove all layers of this copy. You can undo the change.", func() -> void:
				var issue := drawing.remove_group(group_id)
				_finish_change(issue, "Placed copy removed.")
			)
		"raise_piece", "lower_piece":
			if drawing.move_group(group_id, action_name == "raise_piece"):
				_finish_change("", "Placed piece reordered.")
			else:
				studio._editor.set_notice("This piece is already at the end of that layer order.")
		"hide_piece":
			var show_it: bool = not drawing.layers[drawing.selected].visible
			drawing.show_group(group_id, show_it)
			_finish_change("", "Placed piece shown." if show_it else "Placed piece hidden.")
		"update_placed":
			_update_group(group_id, group)
		_:
			_adjust_group(action_name, group_id, group)


func _update_group(group_id: String, group: Dictionary) -> void:
	var loaded := library.open(group.source)
	var source: Artwork = loaded.get("document")
	if not source:
		var path: String = studio._library.placement_source(group.source)
		if not path.is_empty():
			source = _catalog_piece(path)
	if not source or source.asset.id != group.source:
		_report("Library version unavailable", "Add the saved piece to the Artwork Library. If several files share its identity, keep one active source.")
		return
	if source.asset.revision <= group.revision:
		studio._editor.set_notice("This copy already uses the current library version.")
		return
	_place(source, UPDATE, group_id, Details.pair(group.position), group)


func _adjust_group(action_name: String, group_id: String, group: Dictionary) -> void:
	var drawing: Artwork = studio.document
	var extracted := Art.extract(drawing, drawing.group_layers(group_id), null, true)
	if extracted.has("error"):
		_report("Could not prepare this piece", extracted.error)
		return
	var source: Artwork = extracted.document
	var frame: Rect2i = extracted.frame
	var points: Array = group.points.duplicate(true)
	for point in points:
		point.pixel = Details.packed(Details.pair(point.pixel) - frame.position)
	source.asset = Details.clean({"id": group.source, "revision": group.revision, "kind": "piece", "name": group.name, "points": points, "pivot": Details.packed(Details.pair(group.pivot) - frame.position)}, frame.size)
	var position := frame.position + (Vector2i(5, 5) if action_name == "copy_placed" else Vector2i.ZERO)
	if action_name == "copy_placed":
		_place(source, ADD, "", position)
	elif action_name == "recolor_placed":
		_place(source, MOVE, group_id, position, {}, true)
	else:
		_place(source, MOVE, group_id, position)


func _place(source: Artwork, action_name: String, replace_group: String, position: Vector2i, previous := {}, colors := false) -> void:
	var drawing: Artwork = studio.document
	if not drawing or _worker:
		_report("Cannot start placement", "Wait for the open placement to finish and try again.")
		return
	if not Artwork.memory_available(Artwork.pixel_bytes(source.dimensions) * 3):
		_report("Cannot preview this piece", "Try using a smaller piece or closing another app.")
		return
	var token: Dictionary = studio._layer_work.target()
	var dialog := Piece.new()
	dialog.source = source.composite()
	dialog.extent = drawing.dimensions
	dialog.overview = Art.thumbnail(drawing, 320)
	dialog.origin = position
	dialog.kind = "colors" if colors else "component"
	dialog.suggested_name = source.asset.name
	dialog.choices.assign([action_name])
	dialog.initial_transform = Art.settings(source.dimensions, previous) if not colors else {}
	if not previous.is_empty():
		dialog.initial_transform.opacity = previous.opacity
	if not colors:
		dialog.extra_controls = _placement_controls.bind(source, drawing, replace_group)
		dialog.placement_changed = _show_connections.bind(source, drawing, replace_group)
	dialog.accept_piece = func(_choice: String, _picture: Image, at: Vector2i, name: String, opacity: float) -> String:
		if not studio._layer_work.current(token):
			return "The drawing or selected layer changed. Open a new preview to place the piece."
		var settings: Dictionary = dialog._settings()
		if dialog.inputs.has("attach_to"):
			settings.attached_to = dialog.inputs.attach_to
		return _submit_placement(source, name, token, replace_group, action_name, at, opacity, settings, colors)
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(880, 580))
	var affected := drawing.group_layers(replace_group)
	var split := drawing.selected + 1 if affected.is_empty() else affected[0]
	var lower := _preview_layers(drawing, replace_group, dialog.overview.get_size(), 0, split)
	var higher := _preview_layers(drawing, replace_group, dialog.overview.get_size(), split, drawing.layers.size())
	dialog.set_drawing_layers(lower, higher, null, 1.0)


func _preview_layers(drawing: Artwork, group: String, extent: Vector2i, first: int, end: int) -> Image:
	if first >= end:
		return null
	var result := Artwork.blank(extent)
	for y in extent.y:
		for x in extent.x:
			var at := Vector2i((Vector2(x + 0.5, y + 0.5) * Vector2(drawing.dimensions) / Vector2(extent)).floor())
			var pixel := Artwork.CLEAR
			for index in range(first, end):
				var layer := drawing.layers[index]
				if (not group.is_empty() and layer.group == group) or not layer.visible or layer.opacity == 0.0:
					continue
				var next := Artwork.layer_sample(layer, at)
				next.a *= layer.opacity
				pixel = pixel.blend(next)
			result.set_pixel(x, y, pixel)
	return result


func _placement_controls(dialog: Piece, column: Node, source: Artwork, target: Artwork, current_group: String) -> void:
	var points := _target_points(target, current_group)
	var instructions := UI.wrapped("Drag the piece to fit. Use connections if both pieces have a place to meet.", 12)
	column.add_child(instructions)
	var snap := CheckButton.new()
	snap.text = "Snap dragging to a 4-pixel grid"
	snap.toggled.connect(func(value: bool) -> void:
		dialog.snap_step = 4 if value else 1
		dialog._result_preview.grid_step = 4 if value else 0
		dialog._result_preview.queue_redraw()
	)
	column.add_child(snap)
	if source.asset.points.is_empty() or points.is_empty():
		return
	var align := OptionButton.new()
	align.name = "TargetConnection"
	var matching := OptionButton.new()
	matching.name = "SourceConnection"
	for mark in points:
		align.add_item(mark.label)
	for mark in source.asset.points:
		matching.add_item(mark.name)
		for index in points.size():
			var key: String = mark.match
			if not key.is_empty() and key.nocasecmp_to(points[index].match) == 0:
				align.select(index)
				matching.select(matching.item_count - 1)
				break
	column.add_child(UI.label("Where it attaches on the drawing", 12, UI.MUTED))
	column.add_child(align)
	column.add_child(UI.label("Where it attaches on this piece", 12, UI.MUTED))
	column.add_child(matching)
	var direction := CheckButton.new()
	direction.text = "Line up the two directions"
	column.add_child(direction)
	column.add_child(UI.button("Connect these points", "Move the chosen points together. You can fine-tune the result.", func() -> void:
		_connect_points(dialog, source.asset.points[matching.selected], points[align.selected], direction.button_pressed)
	))


func _target_points(target: Artwork, skip: String) -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	for mark in target.asset.get("points", []):
		var point: Dictionary = mark.duplicate()
		point.label = "Drawing · " + str(point.name)
		point.group = ""
		points.append(point)
	for key in target.placements:
		if key == skip or target.group_layers(key).is_empty():
			continue
		var group: Dictionary = target.placements[key]
		for mark in group.points:
			var point: Dictionary = mark.duplicate()
			point.label = "%s · %s" % [group.name, point.name]
			point.group = key
			points.append(point)
	return points


func _connect_points(dialog: Piece, source: Dictionary, target: Dictionary, rotate: bool) -> void:
	var settings := dialog._settings()
	var geo := Art.geometry(dialog.source.get_size(), settings)
	if not geo.is_empty() and rotate:
		var u := Vector2(Details.pair(source.pixel))
		var v := u + Vector2.from_angle(deg_to_rad(float(source.direction))) * 8
		var existing_direction := rad_to_deg((Art.project_location(v, geo) - Art.project_location(u, geo)).angle())
		dialog.inputs.angle.value = wrapf(float(settings.angle) + float(target.direction) + 180.0 - existing_direction, -180.0, 180.0)
		geo = Art.geometry(dialog.source.get_size(), dialog._settings())
	if geo.is_empty() or not geo.crop.has_point(Details.pair(source.pixel)):
		dialog._message.text = "This point is outside the cropped piece. Keep it in the trim preview to connect it."
		return
	var select := Vector2i(Art.project_location(Vector2(Details.pair(source.pixel)), geo).round())
	dialog.inputs.attach_to = target.group
	dialog._set_position(Details.pair(target.pixel) - select, false)


func _show_connections(dialog: Piece, source: Artwork, target: Artwork, group: String) -> void:
	if not dialog.inputs.has("width"):
		return
	var geo := Art.geometry(source.dimensions, dialog._settings())
	if geo.is_empty():
		return
	dialog._source_preview.points.clear()
	dialog._result_preview.points.clear()
	for point in _target_points(target, group):
		dialog._result_preview.points.append({"name": point.name, "pixel": Details.pair(point.pixel), "direction": point.direction, "ink": Color("#9bcced")})
	for point in source.asset.points:
		var at := Details.pair(point.pixel)
		dialog._source_preview.points.append({"name": point.name, "pixel": at, "direction": point.direction})
		if geo.crop.has_point(at):
			var moved := dialog._position() + Vector2i(Art.project_location(Vector2(at), geo).round())
			dialog._result_preview.points.append({"name": point.name, "pixel": moved, "ink": Color("#ffce9b")})
	dialog._source_preview.queue_redraw()


func _submit_placement(source: Artwork, name: String, token: Dictionary, group: String, action_name: String, at: Vector2i, opacity: float, settings: Dictionary, colors: bool) -> String:
	if _worker:
		return "Another piece is already being placed. Wait for it to finish."
	var drawing: Artwork = studio.document
	_pending = {"token": token, "name": name, "group": group, "action": action_name, "source": source.asset.id}
	_worker = Thread.new()
	if _worker.start(_prepare_placement.bind(source, settings, at, drawing.dimensions, opacity, colors)) != OK:
		_worker = null
		_pending = {}
		return "Could not prepare the piece. Try closing another app to free memory."
	studio._editor.set_notice("Preparing the piece and its editable layers…")
	set_process(true)
	return ""


static func _prepare_placement(source: Artwork, settings: Dictionary, at: Vector2i, extent: Vector2i, opacity: float, colors: bool) -> Dictionary:
	if colors:
		if not Artwork.memory_available(source.allocated_bytes() * 4):
			return {"error": "This recolor needs more memory. Try changing one layer at a time."}
		for layer in source.layers:
			if layer.image:
				var adjusted := Adjustment.colors(layer.image, settings)
				if not adjusted:
					return {"error": "This recolor needs more memory. Try changing one layer at a time."}
				layer.image = adjusted
		settings = Art.settings(source.dimensions)
	return Art.transformed(source, settings, at, extent, opacity)


func _process(_delta: float) -> void:
	if not _worker or _worker.is_alive():
		return
	var result: Dictionary = _worker.wait_to_finish()
	_worker = null
	set_process(false)
	var operation := _pending
	_pending = {}
	if not studio._layer_work.current(operation.token):
		_finish_change("The drawing, layer, or selection changed. Place the piece again with the new target.", "")
		return
	if result.has("error"):
		_finish_change(result.error, "")
		return
	var destination: Artwork = studio.document
	var group_id: String = operation.group
	if not str(operation.name).strip_edges().is_empty():
		result.detail.name = str(operation.name).strip_edges().left(80)
	if operation.action == MOVE and destination.placements.has(group_id):
		_keep_source_placement(result.detail, destination.placements[group_id])
	var issue := destination.place_layers(result.layers, result.detail, Details.new_id() if group_id.is_empty() else group_id, group_id)
	if issue.is_empty():
		library.mark_used(operation.source)
	_finish_change(issue, "Saved this independent copy in your drawing. Undo is available.")


func _keep_source_placement(result: Dictionary, previous: Dictionary) -> void:
	var earlier_size := Details.pair(previous.size)
	var relative_size := Vector2(Details.pair(result.size)) / Vector2(Details.pair(result.frame, Vector2i.ONE))
	result.size = Details.packed(Vector2i((Vector2(earlier_size) * relative_size).round()).clamp(Vector2i.ONE, Vector2i.ONE * Artwork.MAX_SIDE))
	result.frame = previous.frame
	result.crop = previous.crop
	result.angle = wrapf(float(result.angle) + float(previous.angle), -180.0, 180.0)
	result.flip_x = result.flip_x != previous.flip_x
	result.flip_y = result.flip_y != previous.flip_y
	var shift := Details.pair(previous.position) - Details.pair(previous.get("pivot"))
	result.position = Details.packed((Details.pair(result.pivot) + shift).clamp(-Vector2i.ONE * 4096, Vector2i.ONE * 4096))
	result.opacity *= previous.opacity
	if result.attached_to.is_empty():
		result.attached_to = previous.attached_to


func _finish_change(issue: String, message: String) -> void:
	if not issue.is_empty():
		_report("Could not change this piece", issue)
		return
	studio._editor._refresh_layers()
	studio._editor.set_notice(message)


func _confirm(heading: String, body: String, confirmed: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = heading
	dialog.dialog_text = body
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		confirmed.call()
	)
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered()


func _report(heading: String, body: String) -> void:
	studio._report_problem(heading, body)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
