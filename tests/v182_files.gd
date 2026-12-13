extends SceneTree

const Browser = preload("res://src/artwork_browser.gd")
const Practice = preload("res://src/anatomy_practice.gd")
const Demo = preload("res://src/demo_art.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Drawing = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")

var app
var output: String
var directory: String
var checks := 0
var failures := 0
var picked := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", message)
		failures += 1


func browser() -> Browser:
	for node in app.get_children():
		if node is Browser and node.visible and not node.is_queued_for_deletion():
			return node
	check(false, "The thumbnail browser should be on screen")
	quit(1)
	return null


func settle(b: Browser) -> void:
	for i in 360:
		await process_frame
		if i > 6 and not b.scan_needed and not b.worker and not b.rendering and b.detail_needed == "":
			return
	check(false, "Browser finished loading " + b.title)


func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label + ".png"))


func name_file(b: Browser, value: String) -> void:
	b.save_name.text = value
	b.save_name.text_changed.emit(value)


func file_action(action: String) -> void:
	app._populate_file_menu()
	var index: int = app._file_actions.find(action)
	check(index >= 0, action + " available in " + app._workspace)
	if index >= 0:
		app._file_menu_action(index)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not (args.has("--testing-profile") and args.has("--artwork-home") and args.has("--receipt")):
		quit(2)
		return
	output = args[args.find("--receipt") + 1].replace("\\", "/")
	var home := args[args.find("--artwork-home") + 1].replace("\\", "/")
	if not home.is_absolute_path() or not output.is_absolute_path() or (not args.has("--reopen") and DirAccess.dir_exists_absolute(home.path_join("Artwork"))):
		print("Use a fresh absolute test home and receipt folder.")
		quit(2)
		return
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app = current_scene
	check(app._same_path(home, app.personal_folder), "Isolated profile")
	directory = home.path_join("Artwork/Sketchbook")
	if args.has("--reopen"):
		await after_restart()
		return
	var courier := Practice.courier()
	app._install_document(courier)
	file_action("save")
	var b := browser()
	await settle(b)
	check(b.saving and b.incoming != null and b.suffix == "pixelstudio", "First save shows the picture and file ending")
	for bad in ["", "../lost", "NUL", "COM1", "wrong.png", "end.", "bad\\name"]:
		name_file(b, bad)
		check(b.open_button.disabled, "Invalid name blocked " + bad)
	b._new_folder()
	for dialog in b.get_children():
		if dialog is ConfirmationDialog and dialog.visible:
			await capture("00-new-folder")
			check(dialog.size.y < root.size.y, "New folder controls fit")
			var field: LineEdit = dialog.find_children("*", "LineEdit", true, false)[0]
			field.text = "Sketchbook"
			dialog.confirmed.emit()
			break
	await settle(b)
	check(app._same_path(b.folder, directory), "Create and enter a folder")
	if not DirAccess.dir_exists_absolute(directory):
		quit(1)
		return
	var examples := {"Cottage": "Buildings and scenery", "Fox": "Creatures", "Tunic": "Clothing and equipment", "Vase": "Objects and decorations"}
	for label in examples:
		Demo.idea_preview(examples[label]).save_png(directory.path_join(label + ".png"))
	Demo.landscape().save_project(directory.path_join("Sunset.pixelstudio"))
	b.refresh()
	name_file(b, "Courier.pixelstudio")
	await settle(b)
	check(b.cards.size() == 5 and b.stamps.size() >= 3, "Thumbnail cards loaded while saving")
	check(b.open_button.get_global_rect().end.y <= b.size.y, "Save is within the window")
	await capture("01-save")
	b.open_button.pressed.emit()
	await process_frame
	var original := directory.path_join("Courier.pixelstudio")
	var loaded := Drawing.load_project(original)
	check(loaded.has("document") and loaded.document.layers.size() == courier.layers.size(), "File ending appears once and editable layers survive")
	var digest := FileAccess.get_sha256(original)
	app._install_document(Demo.landscape())
	file_action("save_as")
	b = browser()
	await settle(b)
	check(b.cards.has(original) and b.folder == directory, "Save As returns to the saved folder")
	b.cards[original].pressed.emit()
	await settle(b)
	check(b.save_name.text == "Courier" and b.picture.image.get_size() == courier.dimensions, "Click compares an existing picture")
	await capture("02-compare")
	b.open_button.pressed.emit()
	await process_frame
	var warning: ConfirmationDialog = b.get_node("ExistingDestination")
	await capture("03-keep-both")
	check(warning.size.y < root.size.y and warning.get_ok_button().is_visible_in_tree(), "Keep both is visible on a small desktop")
	warning.get_cancel_button().pressed.emit()
	await process_frame
	check(b.visible and FileAccess.get_sha256(original) == digest, "Cancel leaves both the original and the picker intact")
	b.open_button.pressed.emit()
	b.get_node("ExistingDestination").get_ok_button().pressed.emit()
	await process_frame
	var copy := directory.path_join("Courier (2).pixelstudio")
	check(FileAccess.get_sha256(original) == digest and Drawing.load_project(copy).document.dimensions == app.document.dimensions, "Keep both writes an independent numbered file")
	file_action("open_any")
	b = browser()
	await settle(b)
	check(b.cards.has(original) and b.cards.has(copy), "Both drawings available to open")
	b.cards[original].pressed.emit()
	await settle(b)
	await capture("04-open")
	b.open_button.pressed.emit()
	await process_frame
	check(app.document.layers.size() == courier.layers.size() and app._same_path(app.document.path, original), "Reopen the correct layered file")
	file_action("save_as")
	b = browser()
	await settle(b)
	b._select(copy)
	b.open_button.pressed.emit()
	b.get_node("ExistingDestination").custom_action.emit(&"replace")
	await process_frame
	check(Drawing.load_project(copy).document.layers.size() == courier.layers.size() and FileAccess.get_sha256(original) == digest, "Explicit replacement changes only the selected file")
	await artwork_types(courier)
	await other_files()
	app._show_workspace("Welcome")
	for i in 180:
		await process_frame
		if not app._recent_list.worker and app._recent_list.pending.is_empty():
			break
	var shortcut: Button = app._recent_list.get_child(1)
	check("Wave copy" in shortcut.text and shortcut.icon.get_height() > 64, "Welcome shows the real file name and a thumbnail")
	app._welcome.scroll_vertical = 325
	await capture("06-welcome")
	print("RESULT files ", checks, " checks, ", failures, " failures")
	if failures:
		quit(1)
	else:
		app._finish_close()


func after_restart() -> void:
	var expected := directory.path_join("Waving.pixelrig")
	check(app._recent.any(func(row): return row.path == expected), "Welcome did not lose the character on restart")
	var key := InputEventKey.new()
	key.pressed = true
	key.ctrl_pressed = true
	key.keycode = KEY_O
	app._unhandled_key_input(key)
	var b := browser()
	await settle(b)
	check(b.folder == directory and b.cards.has(expected), "Ctrl+O returns to the right folder after restart")
	b.navigate("@recent")
	check(b.cards.has(expected), "Recent shows the character after restart")
	b._select(expected)
	b.open_button.pressed.emit()
	await process_frame
	check(app._anatomy.flat.state.pose["elbow.L"] == 48, "Saved joints reopen after restart")
	print("RESULT restart ", checks, " checks, ", failures, " failures")
	if failures:
		quit(1)
	else:
		app._finish_close()


func artwork_types(courier: Drawing) -> void:
	file_action("export")
	var b := browser()
	await settle(b)
	check(b.saving and b.suffix == "png" and b.incoming != null, "PNG export uses the same browser")
	name_file(b, "Finished")
	b.open_button.pressed.emit()
	await process_frame
	var png := directory.path_join("Finished.png")
	check(FileAccess.file_exists(png) and Image.load_from_file(png).get_data() == courier.composite().get_data(), "Finished picture matches the drawing")
	app._import_picture(png)
	file_action("export")
	b = browser()
	await settle(b)
	b._select(png)
	b.open_button.pressed.emit()
	check(not b.dialog_busy and "protected original" in b.destination.text, "Cannot replace an imported source")
	b.canceled.emit()
	await process_frame
	var rig := Flat.new()
	rig.prepare(courier)
	rig.seed(0)
	app._anatomy.install_flat(rig)
	var path := directory.path_join("Traveler.pixelrig")
	app._anatomy._save_flat_to(path, Callable())
	var digest := FileAccess.get_sha256(path)
	rig.set_pose({"elbow.L": 48})
	file_action("save_as")
	# This older fixture deliberately has joints and zero body bindings.
	# Check the new draft warning before exercising every original Save As check.
	var warned := false
	for dialog in app._anatomy.get_children():
		if dialog is ConfirmationDialog and dialog.visible and dialog.title=="Save an unfinished drawing?":
			warned=true
			dialog.confirmed.emit()
			break
	check(warned,"Unconnected characters require an explicit draft save")
	b = browser()
	await settle(b)
	check(b.suffix == "pixelrig" and b.incoming != null and digest == FileAccess.get_sha256(path), "Anatomy Save As asks first")
	check(b.save_name.text == "Traveler" and b.folder == directory, "Save As uses the file name and location on disk")
	name_file(b, "Waving")
	b.save_name.text_submitted.emit("Waving")
	await process_frame
	var second := directory.path_join("Waving.pixelrig")
	check(digest == FileAccess.get_sha256(path) and Flat.read(second).rig.state.pose["elbow.L"] == 48, "Original pose unchanged and copy has its edits")
	app._recent.clear()
	app._load_preferences()
	check(app._recent.size() >= 2 and app._same_path(app._recent[0].path, second), "Movable characters survive preferences reload")
	file_action("open_any")
	b = browser()
	await settle(b)
	check(b.folder == directory, "Open starts where the work was saved")
	b.navigate("@recent")
	await settle(b)
	check(b.cards.has(second) and b.cards.has(path) and b.filtered[0].path == second, "Recent shows both poses in order")
	b.navigate("@library")
	check(b.cards.has(second), "New file appears in the artwork library")
	b.navigate("@recent")
	b._select(path)
	b.open_button.pressed.emit()
	await process_frame
	check(app._anatomy.flat.state.pose.is_empty(), "Open restores the first pose")
	var animation := Motion.new(courier.dimensions, Motion.Art.capture(courier).art)
	animation.insert_frames(animation.copy_frames([0]), 1)
	app._anatomy.take = animation
	file_action("save_take_as")
	b = browser()
	await settle(b)
	check(b.suffix == "pixelmotion" and b.incoming != null, "Captured movement has its own save preview")
	name_file(b, "Wave")
	b.open_button.pressed.emit()
	await process_frame
	var motion := directory.path_join("Wave.pixelmotion")
	check(FileAccess.file_exists(motion), "Captured movement saved")
	file_action("open")
	b = browser()
	await settle(b)
	b._go_path(motion)
	await settle(b)
	check(b.chosen.has(motion) and not b.play.disabled, "Find an animation by full path and preview it")
	b.open_button.pressed.emit()
	await process_frame
	check(app._workspace == "Animation Studio" and app._animation.view.project.sequence().frames.size() == 2, "Open from Anatomy keeps the entire animation")
	file_action("save_as")
	b = browser()
	await settle(b)
	name_file(b, "Wave copy")
	b.open_button.pressed.emit()
	await process_frame
	check(Motion.load_file(directory.path_join("Wave copy.pixelmotion")).project.sequence().frames.size() == 2, "Animation copy reopens with both frames")


func other_files() -> void:
	app._library._folder("Choose an artwork folder", func(value): picked = value)
	var b := browser()
	b.navigate(directory)
	await settle(b)
	check(b.choosing_folder and b.cards.size() >= 5, "Folder chooser previews the contents")
	await capture("05-folder")
	b.navigate("@recent")
	check(b.open_button.disabled, "Cannot write into a list of shortcuts")
	b._select(directory.path_join("Wave.pixelmotion"))
	b.location_button.pressed.emit()
	await settle(b)
	b.open_button.pressed.emit()
	await process_frame
	check(picked == directory, "Show in folder leads to the real destination")
	var files := PackedStringArray()
	app._choose_file("Choose pictures", "*.png ; Pictures", FileDialog.FILE_MODE_OPEN_FILES, func(value): files.append_array(value))
	b = browser()
	b.navigate(directory)
	await settle(b)
	for label in ["Fox", "Vase"]:
		b._select(directory.path_join(label + ".png"))
	b.open_button.pressed.emit()
	await process_frame
	check(files.size() == 2, "Multiple pictures are returned together")
	var package := directory.path_join("Example.pixelpack")
	Drawing.write_local(package, "metadata test only".to_utf8_buffer())
	app._choose_file("Open artwork package", "*.pixelpack ; Package", FileDialog.FILE_MODE_OPEN_FILE, func(value): picked = value)
	b = browser()
	b.navigate(directory)
	await settle(b)
	check(b.cards.size() == 1 and b.cards.has(package), "Only matching packages appear")
	b._select(package)
	await settle(b)
	check(b.picture.image == null and "no picture" in b.notes.text, "An archive shows type and size without being decoded as a picture")
	b.canceled.emit()
	await process_frame
	check(Browser.extensions("*.json, *.gguf, *.safetensors, *.zip, *.pixelbackup ; Files").size() == 5, "Workflow, model and backup types supported")
