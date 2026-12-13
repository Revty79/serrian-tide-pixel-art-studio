extends SceneTree

# Desktop close exercises. All generated work lives below a new test home.
const Scene = preload("res://studio.tscn")
const Demo = preload("res://src/demo_art.gd")
const Artwork = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")
const Files = preload("res://src/animation_files.gd")
const Browser = preload("res://src/artwork_browser.gd")
const Goals = preload("res://src/specialty_view.gd")
const Fit = preload("res://src/fitting_room.gd")
const Packages = preload("res://src/offline_catalog.gd")

class Simulated extends "res://src/openai_image_provider.gd":
	func is_simulated() -> bool:
		return true

	func ready_to_create() -> bool:
		return true

	func start(_job: Dictionary) -> String:
		busy = true
		announce("Simulated online request", 2)
		return ""

	func cancel() -> void:
		_finish({"error": "Simulated stop after submission."})


var app
var home: String
var scenario: String
var method: String
var failed := false
var count := 0
var drawing_path: String
var before: String
var provider: Simulated
var local_pid := -1


func arg(key: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(key)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""


func _initialize() -> void:
	home = arg("--artwork-home").replace("\\", "/")
	scenario = arg("--scenario")
	method = arg("--method")
	if not OS.get_cmdline_user_args().has("--testing-profile") or not home.is_absolute_path() or DirAccess.dir_exists_absolute(home):
		quit(2)
		return
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		print("FAIL ", label)
		failed = true


func request() -> void:
	match method:
		"File":
			app._populate_file_menu()
			var index: int = app._file_actions.find("close")
			check(index >= 0, "Close is on the File menu")
			if index >= 0:
				app._file_menu.index_pressed.emit(index)
		"notification":
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		"controller":
			app._close_studio()
		_:
			check(false, "Unknown close method")


func start_animation() -> void:
	app._animation._start_artwork(Demo.landscape())
	var motion: Motion = app._animation.view.project
	check(motion.insert_frames(motion.copy_frames([0]), 1), "Added editable frame")
	check(motion.save(home.path_join("Motion.pixelmotion")) == OK, "Saved motion")


func simulate() -> void:
	var assist = app._assisted
	app._show_workspace("Create Artwork")
	provider = Simulated.new()
	assist.register_provider(provider)
	assist._pick_provider(assist._providers.size() - 1)
	assist._prompt.text = "Simulated result for close testing"
	assist.store.set_allowance(5000000)
	assist._confirm_request()
	for node in assist._dialogs.get_children():
		if node is AcceptDialog and node.visible and node.title.begins_with("Review your"):
			node.get_ok_button().pressed.emit()
			break
	check(assist.activity.running and provider.busy, "Started simulated job")


func exercise() -> void:
	var anatomy = app._anatomy
	var assist = app._assisted
	match scenario:
		"startup":
			pass
		"welcome":
			await create_timer(1.0).timeout
		"workspaces", "extended":
			var workspaces := ["Draw Artwork", "Original Character", "Fashion Studio", "Create Artwork",
				"Character Production", "Animation Studio", "Anatomy & Pose Studio", "Sprite Guide",
				"Asset Library", "Artwork Library", "Pixel Art Academy"] + Goals.GOALS.keys() + ["Welcome"]
			for cycle in (6 if scenario == "extended" else 1):
				for place in workspaces:
					app._show_workspace(place)
					await process_frame
					check(app._workspace == place, "Visit " + place)
			print("V190 visits ", workspaces.size() * (6 if scenario == "extended" else 1))
		"saved", "save", "discard", "cancel", "recovery", "thumbnail", "library":
			app._install_document(Demo.landscape())
			drawing_path = app._artwork_folder.path_join("First.pixelstudio")
			app._save_to(drawing_path, Callable())
			before = FileAccess.get_sha256(drawing_path)
			check(not before.is_empty() and not app.document.is_dirty(), "Saved starting artwork")
			if scenario in ["save", "discard", "cancel", "recovery"]:
				app.document.set_palette_color(Color.RED)
				check(app.document.is_dirty(), "Made an unsaved edit")
			if scenario == "recovery":
				check(app._recovery.checkpoint(true), "Started a real checkpoint")
			if scenario == "thumbnail":
				app._open_any_dialog()
				var browser: Browser
				for child in app.get_children():
					if child is Browser:
						browser = child
				for i in 150:
					if browser and browser.worker and not browser.job.scan:
						break
					await process_frame
				check(browser and browser.worker != null and not browser.job.scan, "Thumbnail task outstanding")
				if browser:
					request()
					check(not app._closing and browser.visible, "Finish choosing a file before closing")
					browser.close_requested.emit()
					await process_frame
			if scenario == "library":
				app._show_workspace("Artwork Library")
				var paths := []
				for i in 16:
					var file := home.path_join("Indexed-%d.pixelstudio" % i)
					check(DirAccess.copy_absolute(drawing_path, file) == OK, "Made index fixture")
					paths.append(file)
				app._library._register(paths)
				check(app._library._thread != null, "Indexing outstanding")
		"conversion":
			app._show_workspace("Create Artwork")
			assist.set_source(Demo.landscape().composite(), "Demo")
			assist._set_mode(1)
			assist._convert()
			check(assist._work != null and assist._conversion_task != null, "Conversion outstanding")
		"online", "arrived", "archive":
			simulate()
			if scenario == "archive":
				provider._finish({"image": Demo.landscape().composite()})
				check(assist._work != null, "History write outstanding")
		"history-error":
			simulate()
			request()
			await process_frame
			var warning = app._close_prompt
			if not is_instance_valid(warning):
				check(false, "Outstanding job should have a warning")
				return
			warning.get_cancel_button().pressed.emit()
			await process_frame
			check(provider.busy and not app._closing, "Keep waiting leaves the job running")
			# Simulate an unreadable History index without damaging any file.
			assist.store._results_ok = false
			provider._finish({"image": Demo.landscape().composite()})
			for i in 600:
				if not assist._work:
					break
				await process_frame
			var picture: Image = assist.result
			check(assist._unarchived_result and picture != null, "Unsaved result retained")
			assist._variation_from_result()
			request()
			await process_frame
			var blocked := false
			for child in app.get_children():
				if child is AcceptDialog and child.visible and child.title == "Keep your result before closing":
					blocked = true
					child.get_ok_button().pressed.emit()
			check(blocked and not app._closing and assist.result == picture, "No implicit replacement or close")
			await process_frame
			assist._request_rejection()
			await process_frame
			var confirmed := false
			for child in assist.get_children():
				if child is ConfirmationDialog and child.visible and child.title == "Give up this result?":
					confirmed = true
					child.get_cancel_button().pressed.emit()
			await process_frame
			check(confirmed and assist.result == picture and assist._unarchived_result, "Cancel keeps the picture")
			if picture:
				var path := home.path_join("Independent.png")
				check(picture.save_png(path) == OK and Image.load_from_file(path).get_data() == picture.get_data(), "Saved separate pixels")
			assist._request_rejection()
			for child in assist.get_children():
				if child is ConfirmationDialog and child.visible and child.title == "Give up this result?":
					child.get_ok_button().pressed.emit()
			await process_frame
			check(not assist._unarchived_result and assist.result == null, "Explicit rejection releases the preview")
		"local":
			app._show_workspace("Create Artwork")
			assist.offline_install.backend = "cpu"
			assist._select_offline_model("sd15")
			var model = assist.provider
			if model.provider_id != "sd15" or model.online or not model.ready_to_create():
				check(false, "Expected the verified offline developer model")
				return
			model.working_directory = home.path_join("local")
			assist._test_offline_model("sd15")
			var deadline := Time.get_ticks_msec() + 90000
			while model.busy and model.status_done == 0 and Time.get_ticks_msec() < deadline:
				await create_timer(0.05).timeout
			local_pid = model._pid
			check(model.status_done > 0 and local_pid > 0 and OS.is_process_running(local_pid), "CPU generation in progress")
			print("V190 CPU step ", model.status_done, " of ", model.status_total)
		"installation":
			var file := arg("--package")
			check(FileAccess.file_exists(file), "Developer runtime archive")
			assist.offline_install.import_verified_package(file, Packages.runtime_package("cpu"))
			check(assist.offline_install.busy, "Verification and installation outstanding")
		"download":
			var install = assist.offline_install
			var sleeper := arg("--sleeper")
			if sleeper.get_file().to_lower() != "python.exe":
				check(false, "Need a local Python interpreter")
				return
			# Substitute a sleeping process for the curl transfer. No network.
			install._download_pid = OS.create_process(sleeper, ["-I", "-c", "import time; time.sleep(8)"])
			install._temporary = home.path_join("simulated.part")
			var part := FileAccess.open(install._temporary, FileAccess.WRITE)
			part.store_8(1)
			part.close()
			install.busy = true
			install.set_process(true)
			check(install._download_pid > 0 and OS.is_process_running(install._download_pid), "Simulated download child running")
		"playback", "export":
			start_animation()
			var workflow = app._animation
			var project = workflow.view.project
			if scenario == "playback":
				workflow.view.toggle_play()
				check(workflow.view.playing, "Timeline playing")
			else:
				var file := home.path_join("Timeline.png")
				workflow._work("Writing pictures", Files.save_animated.bind(file, project.dimensions, Files.jobs(project, false, [], false), true), workflow._exported.bind(file))
				check(workflow._worker != null, "Export outstanding")
		"practice":
			app._open_practice("first")
			await process_frame
			var practice = app._practice_window.get_child(0)
			practice.document.set_palette_color(Color.BLUE)
			request()
			check(is_instance_valid(app._practice_window) and not app._closing, "Practice stays protected")
			app._practice_window.close_requested.emit()
			await process_frame
			await process_frame
			check(FileAccess.file_exists(app.learning_home.path_join("practice/first/exercise.pixelstudio")), "Saved practice")
		"guide", "fitting", "render", "rendered", "capture":
			app._show_workspace(anatomy.WORKSPACE)
			await process_frame
			if scenario == "render":
				anatomy.preview_render()
				check(anatomy.render.busy(), "3D rendering in progress")
			elif scenario == "rendered":
				await anatomy.preview_render()
				check(anatomy._last_picture != null, "3D preview finished")
			elif scenario == "capture":
				await anatomy.capture()
				anatomy._set_character({"upperarm01.L": [-24, 0, 55]}, "pose")
				await anatomy.capture()
				anatomy.play()
				check(anatomy._playing and anatomy.take.save(home.path_join("3D.pixelmotion")) == OK, "3D captures playing")
				anatomy._frame_action("Start a new capture")
				anatomy._practice_flat()
				anatomy.flat.seed(0)
				for i in anatomy.flat.pieces.layers.size():
					if anatomy.flat.pieces.layers[i].name == "Left upper arm":
						anatomy.flat.bind_layer(i, "shoulder.L")
				await anatomy.capture()
				anatomy.flat.turn("shoulder.L", -24)
				await anatomy.capture()
				anatomy.play()
				check(anatomy._playing and anatomy.take.save(home.path_join("2D.pixelmotion")) == OK, "2D captures playing")
				check(anatomy.flat.save(home.path_join("Pose.pixelrig")) == OK, "Movable picture saved")
				check(anatomy.project.save(home.path_join("Model.pixelanatomy")) == OK, "3D project saved")
			else:
				anatomy._practice_flat()
				if scenario == "guide":
					anatomy.open_guide(1)
					await process_frame
					request()
					if method == "notification":
						await process_frame
					check(anatomy.guide.visible and not app._closing, "Preparation retained")
					anatomy.guide._dismiss()
				else:
					var room := Fit.new()
					room.present(app, false)
					await process_frame
					check(room.visible and room.rig != anatomy.flat, "Fitting preview owns a copy")
					request()
					check(room.visible and not app._closing, "Finish fitting before closing")
					room.get_ok_button().pressed.emit()
					await process_frame
		_:
			if scenario.begins_with("visit-"):
				var place: String = Goals.GOALS.keys()[int(scenario.trim_prefix("visit-"))]
				app._show_workspace(place)
				await process_frame
				check(app._specialty.view.visible and app._workspace == place, place)
			else:
				check(false, "Unknown scenario")


func run() -> void:
	app = Scene.instantiate()
	if scenario == "local":
		var store := arg("--model-store").replace("\\", "/").simplify_path()
		if not store.is_absolute_path() or not store.ends_with("/build/offline-ai-validation/cpu-store"):
			app.free()
			quit(2)
			return
		app.offline_ai_path = store
	root.add_child(app)
	check(app.personal_folder == home and app._workspace == "Welcome", "Isolated launch")
	if scenario != "startup":
		await process_frame
	await exercise()
	if failed:
		quit(1)
		return
	print("V190 ready ", scenario, " ", method, " checks=", count)
	app.tree_exiting.connect(inspect_exit)
	request()
	for frame in 6000:
		if not is_instance_valid(app):
			return
		var dialog = app._close_prompt
		if is_instance_valid(dialog) and dialog.visible and not dialog.is_queued_for_deletion():
			if scenario in ["online", "arrived", "local"] and dialog.title == "Artwork is still being created":
				check(("cost money" in dialog.dialog_text) == (scenario != "local"), "Charge warning only for remote job")
				if scenario == "arrived":
					provider._finish({"image": Demo.landscape().composite()})
				dialog.get_ok_button().pressed.emit()
			elif scenario in ["save", "discard", "cancel", "recovery", "guide", "fitting", "workspaces", "extended"]:
				check(dialog.title == "Save changes?", "Expected save choices")
				if scenario == "cancel":
					dialog.get_cancel_button().pressed.emit()
					await process_frame
					check(app.document.is_dirty() and FileAccess.get_sha256(drawing_path) == before, "Cancel keeps edits and original")
					scenario = "save"
					request()
				elif scenario in ["save", "recovery"]:
					dialog.get_ok_button().pressed.emit()
				else:
					dialog.custom_action.emit("discard")
			else:
				check(false, "Unexpected prompt " + dialog.title)
				quit(1)
				return
		await process_frame
	check(false, "Close did not complete")
	quit(1)


func inspect_exit() -> void:
	check(app._closing, "Orderly close")
	if not drawing_path.is_empty():
		var read := Artwork.load_project(drawing_path)
		check(read.has("document"), "Reopened saved drawing")
		var edited := scenario in ["save", "recovery"]
		check((FileAccess.get_sha256(drawing_path) != before) == edited, "Expected original or saved revision")
		if edited and read.has("document"):
			check(not read.document.palette.is_empty(), "Reopened palette edit")
	if scenario == "export":
		check(FileAccess.get_file_as_bytes(home.path_join("Timeline.png")).size() > 0, "Completed export")
	if scenario == "download":
		check(not FileAccess.file_exists(home.path_join("simulated.part")), "Removed incomplete transfer")
	if scenario == "local":
		check(local_pid > 0 and not OS.is_process_running(local_pid), "Local child exited")
		check(DirAccess.get_directories_at(home.path_join("local")).is_empty(), "No leftover job folder")
	if scenario == "installation":
		check(FileAccess.file_exists(home.path_join("offline-ai/runtime/" + Packages.RELEASE + "-cpu/sd-cli.exe")), "Verified installation finished")
	if scenario in ["archive", "arrived"]:
		var history = preload("res://src/assisted_history.gd").new(home.path_join("creation-history"))
		check(history.results.size() == 1 and history.results[0].simulated, "Completed simulated result survives reopen")
	print("V190 EXIT ", "FAIL" if failed else "PASS", " checks=", count)
	if failed:
		quit(1)
