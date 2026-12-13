extends SceneTree

const Browser = preload("res://src/artwork_browser.gd")
const Demo = preload("res://src/demo_art.gd")
const Collection = preload("res://src/specialty_project.gd")
const Anatomy = preload("res://src/anatomy_project.gd")
var app
var folder := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", label)
		failures += 1


func choose() -> Browser:
	app._populate_file_menu()
	var action: int = app._file_actions.find("save_as")
	if action >= 0:
		app._file_menu_action(action)
	for node in app.get_children():
		if node is Browser and node.visible and not node.is_queued_for_deletion():
			return node
	check(false, "Save As must show a browser in " + app._workspace)
	quit(1)
	return null


func settle(b: Browser) -> void:
	for i in 420:
		await process_frame
		if i > 4 and not b.scan_needed and not b.worker and not b.rendering:
			return
	check(false, "Finished loading " + b.title)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--testing-profile") or not args.has("--artwork-home"):
		quit(2)
		return
	var home := args[args.find("--artwork-home") + 1].replace("\\", "/")
	folder = home.path_join("Artwork")
	if not home.is_absolute_path() or DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app = current_scene
	if not app._same_path(home, app.personal_folder):
		quit(2)
		return
	for pair in [["Original Character", "pixelbuild"], ["Fashion Studio", "pixelcharacter"], ["Terrain Studio", "pixelcollection"], ["Anatomy & Pose Studio", "pixelanatomy"]]:
		app._show_workspace(pair[0])
		if pair[1] == "pixelcollection":
			var art := Demo.landscape()
			var row := Collection.entry("picture", "Sky", art.dimensions, Collection.Art.capture(art).art)
			check(app._specialty.project.add_many([row]), "Set up a collection")
		await process_frame
		await save_pair(pair[1])
	await guards()
	print("RESULT Save As ", checks, " checks, ", failures, " failures")
	if failures:
		quit(1)
	else:
		app._finish_close()


func save_pair(ext: String) -> void:
	var first := folder.path_join("First." + ext)
	var second := folder.path_join("Second." + ext)
	var b := choose()
	await settle(b)
	check(b.saving and b.suffix == ext and b.folder == folder, "First save destination " + ext)
	if ext != "pixelanatomy":
		check(b.incoming != null, "Save preview " + ext)
	b.save_name.text = "First"
	b.save_name.grab_focus()
	await process_frame
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	b.push_input(enter)
	for i in 180:
		await process_frame
		if FileAccess.file_exists(first) and not app._specialty._worker:
			break
	check(FileAccess.file_exists(first), "Save using Enter " + ext)
	if not FileAccess.file_exists(first):
		quit(1)
		return
	var hash_before := FileAccess.get_sha256(first)
	b = choose()
	await settle(b)
	check(b.save_name.text == "First" and b.cards.has(first), "Current name and thumbnail available " + ext)
	b.save_name.text = "Second"
	b.open_button.pressed.emit()
	for i in 180:
		await process_frame
		if FileAccess.file_exists(second) and not app._specialty._worker:
			break
	check(FileAccess.get_sha256(first) == hash_before, "First file kept " + ext)
	var data := Anatomy.read(second, "character") if ext == "pixelanatomy" else Browser.Files.open_artwork(second)
	check(not data.is_empty() and not data.has("error"), "Second file opens " + ext)


func guards() -> void:
	app._install_document(Demo.landscape())
	var b := choose()
	await settle(b)
	b.address.text = folder.path_join("missing/folder")
	b.save_name.text = "Unexpected"
	b.open_button.pressed.emit()
	check(b.visible and not FileAccess.file_exists(folder.path_join("Unexpected.pixelstudio")), "Unconfirmed address cannot write to an old folder")
	b.navigate(folder)
	var existing := folder.path_join("Occupied.pixelstudio")
	Demo.landscape().save_project(existing)
	b.save_name.text = "Occupied"
	b.open_button.pressed.emit()
	Browser.Drawing.write_local(existing, "changed while confirming".to_utf8_buffer())
	var digest := FileAccess.get_sha256(existing)
	b.get_node("ExistingDestination").custom_action.emit(&"replace")
	await process_frame
	check(b.visible and FileAccess.get_sha256(existing) == digest, "Changed file survives a stale confirmation")
	b.canceled.emit()
	await process_frame
	app._choose_file("Save portable artwork", "*.pixelpack ; Package", FileDialog.FILE_MODE_SAVE_FILE, func(_path): check(false, "Do not replace the archive"), "Pieces.pixelpack")
	for picker in app.get_children():
		if picker is Browser and picker.visible:
			b = picker
			break
	await settle(b)
	Browser.Drawing.write_local(folder.path_join("Pieces.pixelpack"), "example".to_utf8_buffer())
	b.open_button.pressed.emit()
	var dialog: ConfirmationDialog = b.get_node("ExistingDestination")
	check(b.use_new_name and dialog.find_children("*", "Button", true, false).all(func(button): return button.text != "Replace existing"), "Archive requires a new name")
	dialog.get_cancel_button().pressed.emit()
	b.canceled.emit()
	await process_frame
