extends SceneTree

# This script runs outside the PCK using the actual Windows release executable.
var workspace: String
var source: String
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var root_index := args.find("--artwork-home")
	var picture_index := args.find("--picture")
	if root_index < 0 or root_index + 1 >= args.size() or picture_index < 0 or picture_index + 1 >= args.size():
		printerr("Supply --artwork-home and --picture for the isolated package smoke test.")
		quit(1)
		return
	workspace = args[root_index + 1]
	source = args[picture_index + 1]
	var original_hash := FileAccess.get_sha256(source)
	if original_hash.is_empty() or not workspace.is_absolute_path() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1)
		return
	await process_frame
	await process_frame
	var studio := current_scene
	if not studio or studio.get("_workspace") != "Welcome":
		printerr("The packaged main scene did not open the welcome workspace.")
		quit(1)
		return
	await _capture("packaged-welcome")
	studio.call("_show_conversion")
	var view = studio.get("_assisted")
	view._load_picture(source, false)
	_check(view.pictures.size() == 1, "Import via the production converter")
	if view.pictures.is_empty():
		quit(1)
		return
	var original: Image = view.pictures[0]
	var launch := view.find_child("AssistConvert", true, false) as Button
	_check(launch != null and launch.is_visible_in_tree(), "The conversion button is visible in the compact window")
	if not launch:
		quit(1)
		return
	launch.pressed.emit()
	await _wait_for_preview(view)
	_check(view.prepared != null and view.prepared.get_data() == original.get_data(), "The installed app keeps all original decoded pixels by default")
	await _capture("packaged-preserved")
	var colors: OptionButton = view._conversion.color_mode
	colors.select(3)
	colors.item_selected.emit(3)
	_check(view._accept_new.disabled, "The installed app disables acceptance of the old preview")
	launch.pressed.emit()
	await _wait_for_preview(view)
	_check(view.result_job.get("conversion_detail") == [793, 426] and int(view.result_job.get("conversion_count", -1)) == 64, "The installed app uses 793 × 426 working pixels with the selected 64 colors")
	if not view.prepared:
		quit(1)
		return
	var actual: PackedByteArray = view.prepared.get_data()
	await _capture("packaged-64-colors")
	view._accept_new.pressed.emit()
	await process_frame
	var drawing = studio.get("document")
	_check(drawing != null and drawing.dimensions == Vector2i(793, 426) and drawing.composite().get_data() == actual, "The packaged editor opens the actual preview pixels")
	if not drawing:
		quit(1)
		return
	var saved := workspace.path_join("Packaged conversion.pixelstudio")
	studio.call("_save_to", saved, Callable())
	studio.call("_open_saved_path", saved)
	await process_frame
	drawing = studio.get("document")
	_check(drawing.path == saved and drawing.composite().get_data() == actual, "The installed app saves and reopens the editable conversion")
	studio.call("_export_dialog")
	await process_frame
	var exported := workspace.path_join("Packaged conversion.png")
	var chooser: FileDialog
	for child in studio.get_children():
		if child is FileDialog and child.visible:
			chooser = child
			break
	_check(chooser != null, "The installed app opens the finished PNG file chooser")
	if chooser:
		chooser.file_selected.emit(exported)
		await process_frame
		var png := Image.load_from_file(exported)
		_check(png != null and png.get_data() == actual, "The installed app exports the preview pixels")
	_check(FileAccess.get_sha256(source) == original_hash, "The packaged workflow preserves the original file")
	await _capture("packaged-editable")
	print("Packaged conversion verification failures ", failures)
	quit(1 if failures else 0)


func _wait_for_preview(view: Control) -> void:
	var deadline := Time.get_ticks_msec() + 60000
	while (not view.get("active").is_empty() or view.get("_work")) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(view.get("_work") == null, "The local worker and history finish")


func _capture(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_jpg(workspace.path_join(name + ".jpg"), 0.92) == OK, "Capture the actual Windows frame")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	else:
		print("PASS: ", message)
