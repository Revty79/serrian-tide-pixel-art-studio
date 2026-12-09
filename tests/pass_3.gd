extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Construction = preload("res://src/character_construction.gd")
const Studio = preload("res://studio.tscn")
const BLUE := Color("#607f9f")
const GOLD := Color("#f0b475")
const MIB := 1048576.0

var _checks := 0
var _failures := 0
var _folder := ""
var _desktop := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_desktop = OS.get_cmdline_user_args().has("--desktop")
	_folder = ProjectSettings.globalize_path("res://build/pass-3-run-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_folder)
	print("Pass 3 output folder: %s" % _folder)
	var studio = Studio.instantiate()
	studio.personal_folder = _folder.path_join("test-profile")
	studio.preferences_path = ""
	root.add_child(studio)
	await process_frame
	await _construction_walk(studio)
	await _drawing_work(studio)
	_memory_budget()
	_check(Artwork.load_project("res://tests/fixtures/pass-1-two-layers.pixelstudio").has("document"), "old saved drawings remain readable")
	studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 3: %d checks, %d failures." % [_checks, _failures])
	print("Godot tracked memory peak: %.1f MiB" % (OS.get_static_memory_peak_usage() / MIB))
	quit(0 if _failures == 0 else 1)


func _construction_walk(studio: Node) -> void:
	await _press(studio, "WelcomeOriginal")
	var view = studio._construction
	var model: Construction = studio.construction
	_check(model != null and model.state.parts.is_empty() and not model.to_artwork().composite().get_used_rect().has_area(), "welcome begins on an empty drawing")
	await _capture("01-blank")
	await _press(view, "OriginalNext")
	_check(view.step == 1 and model.state.parts.size() == 11, "Guide lays out eleven editable construction parts")
	var first := model.preview(192, false, false).get_data()
	view._select_part("Left arm")
	var mirror := view.find_child("Matchtheoppositeside", true, false) as CheckButton
	mirror.button_pressed = true
	_set_number(view, "Width", 18)
	_set_number(view, "Tilt", 24)
	_set_number(view, "Moveacross", 24)
	_check(model.state.parts["Right arm"].width == 18 and model.state.parts["Right arm"].x == 76 and model.state.parts["Right arm"].tilt == -24, "mirrored width, position, and tilt are applied")
	_check(first != model.preview(192, false, false).get_data(), "construction changes alter the actual rendered shape")
	view.undo()
	_check(model.state.parts["Left arm"].x != 24, "construction undo restores geometry")
	view.redo()
	_check(model.state.parts["Left arm"].x == 24, "construction redo restores the move")
	await _capture("02-shapes")
	await _press(view, "OriginalNext")
	var sample := model.preview(192, false, false)
	model.join_body()
	view._render()
	_set_number(view, "Outlinethickness", 2)
	var outlined := model.preview(192, false, false, true)
	_check(sample.get_data() != outlined.get_data(), "joining parts and adding an outline updates the silhouette")
	await _capture("03-outline")
	await _press(view, "OriginalNext")
	var before_palette := model.preview(192, true, false).get_data()
	await _press(view, "OriginalPalette1")
	view._select_part("Left hand")
	mirror = view.find_child("Matchtheoppositeside", true, false)
	mirror.button_pressed = false
	var custom := view.find_child("OriginalColor", true, false) as ColorPickerButton
	custom.color = Color("#b88b70")
	await _press(view, "OriginalFill")
	_check(model.state.parts["Left hand"].color != model.state.parts["Right hand"].color, "one part can use a custom color")
	_check(before_palette != model.preview(192, true, false).get_data(), "base colors fill whole shapes")
	await _capture("04-colors")
	await _press(view, "OriginalNext")
	var menu := view.find_child("OriginalLightDirection", true, false) as OptionButton
	menu.select(2)
	menu.item_selected.emit(2)
	_set_number(view, "Shadingstrength", 55)
	var unshaded := model.preview(192, true, false)
	var shaded := model.preview(192, true, true)
	_check(unshaded.get_data() != shaded.get_data(), "directional assistance changes real pixels")
	model.set_value("light", 0)
	_check(model.preview(192, true, true).get_data() != shaded.get_data(), "light direction changes the image")
	menu.item_selected.emit(2)
	await _capture("05-light")
	await _press(view, "OriginalNext")
	model.set_value("name", "Harbor Sentinel")
	view._render()
	var saved_path := _folder.path_join("sentinel.pixelbuild")
	await _press(view, "OriginalAction_save")
	await _select_file(studio, "Save original character", saved_path)
	var saved := Artwork.load_project(saved_path)
	_check(saved.has("document") and saved.construction is Dictionary, "source and painted layers share one editable file")
	if saved.has("document"):
		_check(saved.document.layers.size() == 12, "saved artwork keeps all body part layers and outline separately editable")
		_check(saved.document.composite().get_data() == model.to_artwork().composite().get_data(), "editable raster layers reopen pixel-for-pixel")
	var finished := _folder.path_join("sentinel.png")
	await _press(view, "OriginalAction_export")
	await _select_file(studio, "Save a finished original character image", finished)
	var png := Artwork.decode_png(FileAccess.get_file_as_bytes(finished))
	_check(png != null and png.get_pixel(0, 0).a == 0.0 and png.get_used_rect().has_area(), "transparent export has original shape and clear background")
	await _capture("06-saved")
	await _press(view, "OriginalAction_duplicate")
	var variation: Construction = studio.construction
	variation.edit_part("Head", "width", 30.0, false)
	_check(variation != model and variation.path.is_empty() and model.state.parts.Head.width != variation.state.parts.Head.width, "variations do not change the saved original")
	studio._open_original(saved_path)
	_check(studio.construction != model and studio.construction.state == model.state, "reopening restores geometry, colors, lighting, and name")
	studio._original_drawing_copy()
	_check(studio._workspace == "Draw Artwork" and studio.document.layers.size() == 12, "original artwork opens in the manual editor")
	var copy: Artwork = studio.document
	copy.begin_pixels()
	copy.paint_line(Vector2i.ZERO, Vector2i.ZERO, GOLD)
	copy.finish_pixels()
	_check(copy.sample_color(Vector2i.ZERO).a == 1.0 and studio.construction.to_artwork().sample_color(Vector2i.ZERO).a == 0.0, "manual pixels stay independent from the construction source")


func _drawing_work(studio: Node) -> void:
	studio._new_artwork()
	await process_frame
	var create := _window(studio, "Create artwork") as AcceptDialog
	_check(create != null, "maximum preset is available in the drawing creation window")
	if create == null:
		return
	var presets := create.find_child("DrawingSizePreset", true, false) as OptionButton
	presets.select(studio.PRESETS.find(4096))
	create.confirmed.emit()
	await process_frame
	var big: Artwork = studio.document
	_check(big != null and big.dimensions == Vector2i(4096, 4096), "the maximum preset opens the real drawing canvas")
	if big == null or big.dimensions != Vector2i(4096, 4096):
		return
	if _desktop:
		var canvas = studio._editor.canvas
		var display_size: Vector2 = Vector2(big.dimensions) * canvas.zoom
		_check(display_size.x <= canvas.size.x and display_size.y <= canvas.size.y, "Fit View keeps the maximum drawing inside the visible editor")
	_check(big.allocated_bytes() == 0, "a blank maximum size drawing is lazy")
	var timed := Time.get_ticks_msec()
	big.begin_pixels()
	big.paint_line(Vector2i(490, 510), Vector2i(620, 540), GOLD)
	big.finish_pixels()
	var layer: Image = big.layers[0].image
	var first_edit := Time.get_ticks_msec() - timed
	big.begin_pixels()
	big.paint_line(Vector2i(509, 518), Vector2i(527, 518), BLUE)
	big.finish_pixels()
	_check(big.layers[0].image == layer and big.history_bytes() <= 64 * 1024, "wide-canvas stroke keeps its layer and stores only touched patches")
	_check(big.undo() and big.redo() and big.sample_color(Vector2i(520, 518)).to_rgba32() == BLUE.to_rgba32(), "maximum size stroke crosses a display boundary and survives undo/redo")
	big.add_layer()
	big.begin_pixels()
	big.paint_rectangle(Vector2i(2044, 2045), Vector2i(2078, 2090), BLUE, true)
	big.finish_pixels()
	big.add_layer()
	_check(big.allocated_bytes() == 128 * 1024 * 1024, "two max-size painted layers use 128 MiB and a blank layer adds no buffer")
	var project := _folder.path_join("maximum.pixelstudio")
	timed = Time.get_ticks_msec()
	_check(big.save_project(project) == OK, "maximum layered drawing saves successfully")
	var save_ms := Time.get_ticks_msec() - timed
	timed = Time.get_ticks_msec()
	var loaded := Artwork.load_project(project)
	var open_ms := Time.get_ticks_msec() - timed
	_check(loaded.has("document"), "maximum layered drawing reopens")
	if loaded.has("document"):
		var drawing: Artwork = loaded.document
		_check(drawing.dimensions == Vector2i(4096, 4096) and drawing.layers.size() == 3 and drawing.layers[2].image == null, "maximum project retains size, layer order, and an empty layer")
		_check(drawing.sample_color(Vector2i(2050, 2050)).to_rgba32() == BLUE.to_rgba32() and drawing.sample_color(Vector2i.ZERO).a == 0.0, "maximum project retains painted pixels and transparency")
		loaded.clear()
	var export_path := _folder.path_join("maximum.png")
	timed = Time.get_ticks_msec()
	_check(Artwork.write_local(export_path, big.composite().save_png_to_buffer()) == OK, "maximum drawing exports PNG")
	var export_ms := Time.get_ticks_msec() - timed
	print("4096 × 4096, two populated layers: first edit %d ms, save %d ms, reopen %d ms, export %d ms, layer buffers %.1f MiB, history %.3f MiB" %
		[first_edit, save_ms, open_ms, export_ms, big.allocated_bytes() / MIB, big.history_bytes() / MIB])
	if _desktop:
		studio._install_document(big)
		await process_frame
		studio._editor.canvas._fit = false
		studio._editor.canvas.zoom = 4.0
		studio._editor.canvas.pan = Vector2(6144, 6104)
		studio._editor.canvas.zoom_changed.emit(4.0)
		studio._editor.canvas.queue_redraw()
		await _capture("07-large-edit")
	big = null
	layer = null
	studio._import_dialog()
	await _select_file(studio, "Import a picture", export_path)
	var imported: Artwork = studio.document
	_check(imported.dimensions == Vector2i(4096, 4096) and imported.protected_path == export_path and imported.sample_color(Vector2i.ZERO).a == 0.0, "maximum PNG imports through the studio and protects the transparent original")
	imported = null
	studio._install_document(Artwork.new(Vector2i(16, 12)))
	var drawing: Artwork = studio.document
	drawing.begin_pixels()
	drawing.paint_line(Vector2i(2, 2), Vector2i(2, 2), GOLD)
	drawing.finish_pixels()
	_check(drawing.change_size(Vector2i(32, 24), true, Vector2i.ONE).is_empty() and drawing.sample_color(Vector2i(5, 5)).to_rgba32() == GOLD.to_rgba32(), "enlarging pixels uses nearest-neighbor scaling")
	_check(drawing.undo() and drawing.dimensions == Vector2i(16, 12), "undo restores the original drawing dimensions")
	_check(drawing.change_size(Vector2i(12, 10), false, Vector2i.ZERO).is_empty() and drawing.sample_color(Vector2i(2, 2)).to_rgba32() == GOLD.to_rgba32(), "cropping the canvas does not scale its pixel")
	studio._editor.show_document(drawing)
	studio._request("export_size")
	await process_frame
	var dialog := _window(studio, "Choose the size of the finished picture")
	_check(dialog != null, "size export opens a distinct preview dialog")
	if dialog is AcceptDialog:
		var width := dialog.find_child("ResizeWidth", true, false) as LineEdit
		var height := dialog.find_child("ResizeHeight", true, false) as LineEdit
		width.text = "24"
		height.text = "20"
		height.text_changed.emit("20")
		await _capture("08-size-options")
		dialog.confirmed.emit()
		var copy_png := _folder.path_join("resized-copy.png")
		await _select_file(studio, "Export a transparent PNG", copy_png)
		var scaled := Artwork.decode_png(FileAccess.get_file_as_bytes(copy_png))
		_check(scaled != null and scaled.get_size() == Vector2i(24, 20) and drawing.dimensions == Vector2i(12, 10), "picture sizing changes only the exported copy")


func _memory_budget() -> void:
	var stack := Artwork.new(Vector2i(4096, 4096))
	while stack.layers.size() < Artwork.MAX_LAYERS:
		stack.add_layer()
	_check(stack.allocated_bytes() == 0 and not stack.add_layer(), "32 empty layers at the maximum size consume no pixel buffers")
	var started := Time.get_ticks_msec()
	for i in range(4):
		stack.selected = i
		_check(stack.begin_pixels(), "allocate maximum-size painted layer %d" % (i + 1))
		if i == 0:
			stack.fill(Vector2i.ZERO, BLUE)
			print("4096 × 4096 first fill: %d ms" % (Time.get_ticks_msec() - started))
		else:
			stack.paint_line(Vector2i(i, i), Vector2i(i, i), GOLD)
		stack.finish_pixels()
	_check(stack.sample_color(Vector2i(4095, 4095)).to_rgba32() == BLUE.to_rgba32(), "full maximum-size fill reaches the last pixel")
	stack.selected = 4
	_check(stack.allocated_bytes() == Artwork.LAYER_BYTES_LIMIT and not stack.begin_pixels() and not stack.edit_problem.is_empty(), "the fifth maximum-size buffer is refused with a user explanation")
	var wide := Artwork.new(Vector2i(4096, 257))
	wide.begin_pixels()
	wide.paint_line(Vector2i(4095, 256), Vector2i(4095, 256), GOLD)
	wide.finish_pixels()
	_check(wide.dimensions == Vector2i(4096, 257) and wide.sample_color(Vector2i(4095, 256)).to_rgba32() == GOLD.to_rgba32(), "large width and height work independently")
	var ordinary := Artwork.new(Vector2i(64, 64))
	started = Time.get_ticks_msec()
	for y in range(64):
		ordinary.begin_pixels()
		ordinary.paint_line(Vector2i(0, y), Vector2i(63, y), GOLD)
		ordinary.finish_pixels()
	print("64 × 64, 64 pencil strokes: %d ms" % (Time.get_ticks_msec() - started))


func _set_number(parent: Node, control_name: String, value: float) -> void:
	var input := parent.find_child(control_name, true, false) as SpinBox
	_check(input != null, "find %s control" % control_name)
	if input:
		input.value = value


func _press(parent: Node, control_name: String) -> void:
	var button := parent.find_child(control_name, true, false) as Button
	_check(button != null, "find %s" % control_name)
	if not button:
		return
	if _desktop and button.is_visible_in_tree():
		var ancestor := button.get_parent()
		while ancestor:
			if ancestor is ScrollContainer:
				ancestor.ensure_control_visible(button)
			ancestor = ancestor.get_parent()
		await process_frame
		await process_frame
		var at := button.get_global_rect().get_center()
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = at
			event.global_position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = down
			Input.parse_input_event(event)
		await process_frame
	else:
		button.pressed.emit()
		await process_frame


func _select_file(parent: Node, title: String, path: String) -> void:
	await process_frame
	var picker := _window(parent, title) as FileDialog
	_check(picker != null, "find %s" % title)
	if picker:
		picker.file_selected.emit(path)
		await process_frame


func _window(parent: Node, title: String) -> Window:
	for child in parent.get_children():
		if child is Window and child.title == title:
			return child
	return null


func _capture(name_value: String) -> void:
	if not _desktop:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	_check(picture != null and not picture.is_empty() and picture.save_jpg(_folder.path_join(name_value + ".jpg"), 0.92) == OK, "capture %s" % name_value)


func _check(condition: bool, detail: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + detail)
