extends SceneTree

const Scene = preload("res://studio.tscn")
const Demo = preload("res://src/demo_art.gd")
const Browser = preload("res://src/artwork_browser.gd")
const Piece = preload("res://src/piece_dialog.gd")
var failed := 0
var checks := 0


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		print("FAIL ", message)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--receipt")
	if not args.has("--owner-test") or i < 0 or i + 1 >= args.size():
		quit(2)
		return
	var root_path := args[i + 1].replace("\\", "/").simplify_path()
	var local := root_path.path_join("SyntheticLocal")
	var home := local.path_join("Pixel Art Studio Testing/1.9.0")
	if OS.get_environment("LOCALAPPDATA").replace("\\", "/") != local or DirAccess.dir_exists_absolute(home):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(local)
	var app = Scene.instantiate()
	root.add_child(app)
	await process_frame
	check(app.owner_test and app.personal_folder == home, "Separate test root")
	check(app._recent.is_empty() and app.document == null, "No old drawings")
	check(app._assisted.store.results.is_empty() and app._assisted.store.calls.is_empty(), "No history or calls")
	check(app._assisted.store.allowance == 0 and not app._assisted._vault.exists(), "No allowance or credential")
	check(app._recovery.store.entries().is_empty(), "No old recovery")
	app._show_workspace("Artwork Library")
	check(app._library.catalog.items.is_empty() and app._library.catalog.projects.is_empty(), "Empty library")
	for path in [app.preferences_path, app.creation_history_path, app.offline_ai_path, app.component_library_path, app.artwork_library_path, app.recovery_path, app.learning_home]:
		check(path.begins_with(home + "/"), "Storage inside the new profile")
	app._install_document(Demo.landscape())
	app._workspace_action("save_as")
	await process_frame
	var browser: Browser
	for child in app.get_children():
		if child is Browser:
			browser = child
	check(browser and browser.visible, "Save As opened")
	if browser:
		var outside := root_path.path_join("Other profile.pixelstudio")
		check(not browser._allowed(outside) and not browser._allowed(home.path_join("../Elsewhere.pixelstudio")), "Cannot browse outside")
		browser.file_selected.emit(outside)
		check(not FileAccess.file_exists(outside) and browser.visible, "Cannot send a save outside")
		browser.file_selected.emit(app._artwork_folder.path_join("Test.pixelstudio"))
		check(FileAccess.file_exists(home.path_join("Artwork/Test.pixelstudio")), "Saved inside")
	await process_frame
	app._layer_work._adjust("colors")
	for node in app.get_children():
		if node is Piece:
			var name_field := LineEdit.new()
			name_field.text = "Test palette"
			node.inputs.palette.text = "#abcdef #123456"
			node._save_palette(name_field)
			name_field.free()
			node.queue_free()
	check(FileAccess.file_exists(home.path_join("drawing-palettes.cfg")), "Palette also isolated")
	await process_frame
	app.queue_free()
	await process_frame
	var reopened = Scene.instantiate()
	root.add_child(reopened)
	await process_frame
	check(reopened._recent.size() == 1 and reopened._recent[0].path.begins_with(home + "/"), "Only new test work on restart")
	print("PROFILE_RESULT ", checks, " checks, ", failed, " failures")
	reopened.queue_free()
	await process_frame
	quit(1 if failed else 0)
