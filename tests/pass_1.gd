extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const Scene = preload("res://studio.tscn")
const Canvas = preload("res://src/art_canvas.gd")
const BLACK_CLEAR := Color(0, 0, 0, 0)
const GOLD := Color("#f2b981")
const BLUE := Color("#49658d")

var checks := 0
var failures := 0
var directory := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	directory = ProjectSettings.globalize_path("res://build/verify-" + Crypto.new().generate_random_bytes(5).hex_encode())
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "create isolated test output folder")
	_test_layers_and_history()
	_test_fill_and_shapes()
	_test_files()
	await _test_scene()
	print("Pass 1: %d checks, %d failures." % [checks, failures])
	quit(0 if failures == 0 else 1)


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)


func _test_layers_and_history() -> void:
	var doc := Artwork.new(Vector2i(5, 5))
	var point := Vector2i(2, 3)
	check(doc.is_dirty(), "a new artwork has no saved copy")
	check(doc.begin_pixels(), "start a stroke on a visible layer")
	doc.paint_line(point, point, GOLD)
	check(doc.finish_pixels(), "a pixel edit commits to history")
	check(doc.add_layer(), "add a separate drawing layer")
	doc.rename_layer("Highlights")
	doc.begin_pixels()
	doc.paint_line(point, point, BLUE)
	doc.finish_pixels()
	check(doc.layers[0].image.get_pixelv(point).to_rgba32() == GOLD.to_rgba32(), "the lower layer remains gold")
	check(doc.composite().get_pixelv(point).to_rgba32() == BLUE.to_rgba32(), "the upper layer is composited above the lower layer")
	doc.toggle_visibility(1)
	check(doc.composite().get_pixelv(point).to_rgba32() == GOLD.to_rgba32(), "hiding a layer reveals the layer below")
	check(not doc.begin_pixels(), "hidden layers cannot be changed by drawing")
	doc.undo()
	check(doc.layers[1].visible, "undo restores visibility")
	doc.undo()
	check(doc.layers[1].image.get_pixelv(point).a == 0.0, "undo restores only the changed layer pixels")
	check(doc.layers[0].image.get_pixelv(point).to_rgba32() == GOLD.to_rgba32(), "undo preserves unchanged layers")
	doc.redo()
	check(doc.layers[1].name == "Highlights" and doc.layers[1].image.get_pixelv(point).to_rgba32() == BLUE.to_rgba32(), "redo restores the selected layer's artwork")
	doc.move_layer(-1)
	check(doc.layers[0].name == "Highlights" and doc.selected == 0, "reordering keeps the selected layer identified")
	check(doc.composite().get_pixelv(point).to_rgba32() == GOLD.to_rgba32(), "reordering changes render order")
	doc.remove_layer()
	check(doc.layers.size() == 1 and not doc.remove_layer(), "remove a layer and protect the final layer")
	doc.undo()
	check(doc.layers.size() == 2 and doc.layers[0].name == "Highlights", "undo restores the removed layer and order")
	doc.mark_clean()
	doc.selected = 1
	check(not doc.is_dirty(), "selection alone does not change saved artwork")
	doc.undo()
	check(doc.is_dirty(), "undo marks artwork dirty when it changes the saved revision")
	doc.redo()
	check(not doc.is_dirty(), "redo back to the saved revision clears dirty status")
	doc.begin_pixels()
	doc.paint_line(point, point, BLACK_CLEAR)
	doc.finish_pixels()
	check(doc.layers[1].image.get_pixelv(point).a == 0.0, "eraser clears the selected layer")
	check(not doc.can_redo(), "a new edit clears the redo stack")


func _test_fill_and_shapes() -> void:
	for side in [16, 32, 64, 128, 256, 512, 1024, 2048, 4096]:
		check(Artwork.valid_size(Vector2i(side, side)), "preset %d accepted" % side)
	check(Artwork.valid_size(Vector2i(7, 81)), "non-square custom dimensions are accepted")
	check(not Artwork.valid_size(Vector2i(0, 32)) and not Artwork.valid_size(Vector2i(32, 4097)), "zero and oversized sides are rejected")
	var doc := Artwork.new(Vector2i(16, 16))
	doc.begin_pixels()
	doc.paint_line(Vector2i(7, 0), Vector2i(7, 15), BLUE)
	doc.fill(Vector2i(0, 0), GOLD)
	doc.finish_pixels()
	var image: Image = doc.layers[0].image
	check(image.get_pixel(0, 15).to_rgba32() == GOLD.to_rgba32(), "fill covers connected space")
	check(image.get_pixel(8, 15).a == 0.0, "fill does not cross an existing line")
	doc.begin_pixels()
	doc.paint_rectangle(Vector2i(10, 3), Vector2i(8, 1), BLUE, false)
	doc.paint_rectangle(Vector2i(11, 1), Vector2i(13, 3), GOLD, true)
	doc.finish_pixels()
	image = doc.layers[0].image
	check(image.get_pixel(9, 2).a == 0.0 and image.get_pixel(10, 2).to_rgba32() == BLUE.to_rgba32(), "outline rectangle leaves its center transparent")
	check(image.get_pixel(12, 2).to_rgba32() == GOLD.to_rgba32(), "filled rectangle paints its center")
	doc.begin_pixels()
	doc.fill(Vector2i.ZERO, GOLD)
	check(not doc.finish_pixels(), "filling with the existing color adds no history")
	var large := Artwork.new(Vector2i(1024, 1024))
	var started := Time.get_ticks_msec()
	large.begin_pixels()
	large.fill(Vector2i.ZERO, GOLD)
	large.finish_pixels()
	print("1024 × 1024 fill: %d ms" % (Time.get_ticks_msec() - started))
	check(large.layers[0].image.get_pixel(1023, 1023).to_rgba32() == GOLD.to_rgba32(), "large canvas fill reaches the far corner")


func _test_files() -> void:
	var project := directory.path_join("layered.pixelstudio")
	var png := directory.path_join("transparent.png")
	var doc := Artwork.new(Vector2i(5, 7))
	doc.rename_layer("Base")
	doc.begin_pixels()
	doc.paint_line(Vector2i.ONE, Vector2i.ONE, Color("#f2b98180"))
	doc.finish_pixels()
	doc.add_layer()
	doc.rename_layer("Hidden details")
	doc.begin_pixels()
	doc.paint_line(Vector2i(3, 4), Vector2i(3, 4), BLUE)
	doc.finish_pixels()
	doc.toggle_visibility(1)
	check(Artwork.write_local(project, doc.serialize()) == OK, "write editable project")
	doc.mark_saved(project)
	check(not doc.is_dirty(), "save marks the current revision clean")
	doc.selected = 0
	doc.rename_layer("Renamed base")
	check(Artwork.write_local(project, doc.serialize()) == OK, "replace an existing project file")
	var reopened := Artwork.load_project(project)
	check(reopened.has("document"), "reopen editable project")
	if reopened.has("document"):
		var copy: Artwork = reopened.document
		check(copy.dimensions == Vector2i(5, 7) and copy.layers.size() == 2, "project preserves dimensions and layer count")
		check(copy.layers[0].name == "Renamed base" and copy.layers[1].name == "Hidden details", "project preserves names and layer order")
		check(not copy.layers[1].visible and copy.selected == 0 and not copy.is_dirty(), "project preserves visibility, selection, and clean status")
		check(copy.layers[0].image.get_pixelv(Vector2i.ONE).to_rgba32() == Color("#f2b98180").to_rgba32(), "project preserves partially transparent layer pixels")
		check(copy.layers[1].image.get_pixel(3, 4).to_rgba32() == BLUE.to_rgba32(), "project preserves hidden-layer pixels")
	var file_data: Dictionary = JSON.parse_string(doc.serialize().get_string_from_utf8())
	file_data.version = 99
	var unsupported := directory.path_join("unsupported.pixelstudio")
	Artwork.write_local(unsupported, JSON.stringify(file_data).to_utf8_buffer())
	check(Artwork.load_project(unsupported).has("error"), "future project versions are rejected explicitly")
	check(Artwork.write_local(png, doc.composite().save_png_to_buffer()) == OK, "write flattened PNG")
	var data := Artwork.read_local(png, 1024 * 1024)
	check(data.has("bytes"), "read local PNG data")
	if data.has("bytes"):
		var image := Artwork.decode_png(data.bytes)
		check(image != null and image.get_size() == Vector2i(5, 7), "decode PNG at original dimensions")
		if image != null:
			check(image.get_pixel(0, 0).a == 0.0 and image.get_pixel(3, 4).a == 0.0, "PNG preserves transparency and omits hidden artwork")
			check(image.get_pixel(1, 1).to_rgba32() == Color("#f2b98180").to_rgba32(), "PNG preserves semi-transparent color")
		check(Artwork.decode_png(data.bytes, Vector2i(6, 7)) == null, "reject a layer PNG of the wrong size")
		var oversized: PackedByteArray = data.bytes.duplicate()
		oversized[18] = 16
		check(Artwork.decode_png(oversized) == null, "reject oversized PNG before decoding")
	check(Artwork.decode_png("not PNG".to_utf8_buffer()) == null, "reject invalid PNG before decoding")


func _test_scene() -> void:
	var studio = Scene.instantiate()
	studio.preferences_path = ""
	root.add_child(studio)
	await process_frame
	check(studio._welcome.visible and studio.document == null, "initial welcome opens without a document")
	studio._request("new")
	await process_frame
	var create_dialog := _find_dialog(studio, "Create artwork")
	check(create_dialog != null, "new artwork opens the canvas size dialog")
	if create_dialog != null:
		check(create_dialog.size.y <= 260, "canvas size dialog leaves its action buttons within reach")
		create_dialog.confirmed.emit()
		await process_frame
	check(studio.document != null and studio.document.dimensions == Vector2i(32, 32), "new artwork creates the default transparent canvas")
	if studio.document == null:
		studio.queue_free()
		return
	var canvas: Canvas = studio._editor.canvas
	check(canvas.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "drawing view displays all pixels with nearest-neighbor filtering")
	var point := Vector2i(4, 5)
	var view_point := canvas._origin() + (Vector2(point) + Vector2(0.5, 0.5)) * canvas.zoom
	canvas._gui_input(_mouse(view_point, true))
	canvas._gui_input(_mouse(view_point, false))
	check(studio.document.layers[0].image.get_pixelv(point).a > 0.0, "canvas input draws on the selected layer")
	canvas.set_tool("Eraser")
	canvas._gui_input(_mouse(view_point, true))
	canvas._gui_input(_mouse(view_point, false))
	check(studio.document.layers[0].image.get_pixelv(point).a == 0.0, "canvas input erases the selected pixel")
	studio._editor.undo()
	check(studio.document.layers[0].image.get_pixelv(point).a > 0.0, "editor undo restores an erased pixel")
	canvas.color = BLUE
	canvas.set_tool("Color Picker")
	canvas._gui_input(_mouse(view_point, true))
	canvas._gui_input(_mouse(view_point, false))
	check(canvas.color.to_rgba32() == GOLD.to_rgba32(), "picker samples the visible artwork")
	studio._editor.find_child("Grid", true, false).pressed.emit()
	check(canvas.grid, "grid button turns on pixel outlines")
	var initial_zoom := canvas.zoom
	canvas.step_zoom(1)
	check(canvas.zoom > initial_zoom, "zoom changes the rendered scale")
	canvas.set_tool("Pan Canvas")
	var pan_before := canvas.pan
	canvas._gui_input(_mouse(view_point, true))
	var motion := InputEventMouseMotion.new()
	motion.position = view_point + Vector2(7, 11)
	motion.relative = Vector2(7, 11)
	canvas._gui_input(motion)
	canvas._gui_input(_mouse(motion.position, false))
	check(canvas.pan == pan_before + Vector2(7, 11), "pan changes the view without editing artwork")
	studio._request("open")
	await process_frame
	var guard := _find_dialog(studio, "Save changes?")
	check(guard != null, "replacing unsaved artwork prompts for confirmation")
	if guard != null:
		guard.canceled.emit()
		await process_frame
	var kept: Artwork = studio.document
	for workspace in studio._workspace_buttons:
		studio._show_workspace(workspace)
		check(studio._workspace == workspace and studio.document == kept, "%s navigation preserves the drawing" % workspace)
	var specialties = studio._studios_menu.get_popup()
	for index in specialties.item_count:
		var workspace: String = specialties.get_item_text(index)
		specialties.index_pressed.emit(index)
		check(studio._workspace == workspace and studio.document == kept, "%s navigation preserves the drawing" % workspace)
	studio._show_workspace("Animation Studio")
	check(studio._animation.view.visible and not studio._specialty.view.visible, "Animation Studio opens its working workspace")
	studio._show_workspace("Fashion Studio")
	var character = studio._character
	var character_before: PackedByteArray = character.preview_image().get_data()
	character._choose(2, "hairstyle")
	character._choose(2, "armor")
	character._choose(2, "weapon")
	check(character_before != character.preview_image().get_data(), "character selections change the live preview")
	var equipped: PackedByteArray = character.preview_image().get_data()
	character._toggle_part(false, "Weapon")
	check(equipped != character.preview_image().get_data(), "character component visibility changes the preview")
	check(Demo.landscape().layers.size() == 5, "example provides five editable layers")
	await _test_file_commands(studio)
	studio._quick_start()
	await process_frame
	var guide := _find_dialog(studio, "Quick start")
	check(guide != null and guide.size.y <= 550, "quick start fits at the minimum supported window height")
	studio.queue_free()
	await process_frame


func _test_file_commands(studio: Node) -> void:
	studio._show_workspace("Draw Artwork")
	var doc: Artwork = studio.document
	doc.add_layer()
	doc.rename_layer("Separate details")
	var saved := directory.path_join("from-editor.pixelstudio")
	studio._request("save")
	await process_frame
	await _choose_dialog_file(studio, "Save editable artwork", saved)
	check(FileAccess.file_exists(saved) and not doc.is_dirty(), "Save creates an editable file and clears the unsaved warning")
	var png := directory.path_join("from-editor.png")
	studio._request("export")
	await process_frame
	await _choose_dialog_file(studio, "Export a transparent PNG", png)
	var exported := Artwork.decode_png(FileAccess.get_file_as_bytes(png))
	check(exported != null and exported.get_pixel(0, 0).a == 0.0, "Export keeps transparent pixels through the editor command")
	var original := FileAccess.get_file_as_bytes(png)
	studio._request("import")
	await process_frame
	await _choose_dialog_file(studio, "Import a PNG image", png)
	check(studio.document != doc and studio.document.layers[0].name == "Imported image" and studio.document.is_dirty(), "Import opens the PNG as unsaved editable artwork")
	check(FileAccess.get_file_as_bytes(png) == original, "Import preserves the original PNG")
	studio._request("open")
	await process_frame
	var guard := _find_dialog(studio, "Save changes?") as ConfirmationDialog
	check(guard != null, "opening another file protects imported changes")
	if guard != null:
		guard.custom_action.emit(&"discard")
		await process_frame
	await _choose_dialog_file(studio, "Open an editable project", saved)
	check(studio.document.path == saved and studio.document.layers.size() == 2 and studio.document.layers[-1].name == "Separate details", "Open restores the previously saved layered document")


func _choose_dialog_file(studio: Node, heading: String, file_path: String) -> void:
	var picker: FileDialog
	for child in studio.get_children():
		if child is FileDialog and child.title == heading:
			picker = child
			break
	check(picker != null, "%s opens its file chooser" % heading)
	if picker != null:
		picker.file_selected.emit(file_path)
		await process_frame


func _find_dialog(studio: Node, heading: String) -> AcceptDialog:
	for child in studio.get_children():
		if child is AcceptDialog and child.title == heading:
			return child
	return null


func _mouse(position: Vector2, down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	return event
