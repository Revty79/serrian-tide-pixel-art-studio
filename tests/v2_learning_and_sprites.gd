extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Builder = preload("res://src/sprite_motion.gd")
const Lists = preload("res://src/creative_checklists.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Pack = preload("res://src/library_package.gd")
const Task = preload("res://src/library_task.gd")
const Piece = preload("res://src/piece_dialog.gd")
const Vault = preload("res://src/windows_credential.gd")

var studio: Control
var folder := ""
var desktop := false
var failures := 0
var checks := 0
var requests := 0
var received_reference := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	desktop = DisplayServer.get_name() != "headless"
	var index := args.find("--receipt")
	folder = args[index + 1] if index >= 0 else ProjectSettings.globalize_path("res://build/v12-checks-" + str(Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(folder)
	var script: GDScript = load("res://src/studio.gd")
	studio = script.new()
	studio.personal_folder = folder.path_join("workspace")
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(studio)
	await process_frame
	if args.has("--check-restart"):
		_check(studio._learning.level == 3 and not studio._hint_strip.visible, "The restarted application loads Guidance off")
		_check(studio._learning.data.records.first.state == "Completed", "The restarted application retains the completed exercise")
		await _click(studio.find_child("WorkspaceHelpButton", true, false))
		_check(_window("Help me use this screen") != null, "The restarted application still opens requested help")
		await _dismiss("Help me use this screen")
		print("Restart verification: %d checks, %d failures." % [checks, failures])
		quit(int(failures != 0))
		return
	await _academy()
	await _checklists()
	await _sprites()
	await _online()
	if args.has("--real"):
		await _offline(args[args.find("--models") + 1])
	if OS.get_name() == "Windows":
		_credentials()
	print("V1.2 interactive checks: %d checks, %d failures. Godot tracked peak %.1f MiB." % [checks, failures, Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0])
	quit(int(failures != 0))


func _academy() -> void:
	_check(studio._workspace == "Welcome", "Opens Welcome with the Academy and sprite guide")
	await _click(studio.find_child("WorkspaceHelpButton", true, false))
	var help := _window("Help me use this screen")
	_check(help != null, "Welcome has contextual help")
	if help:
		help.confirmed.emit()
	await process_frame
	studio._learning.open_academy()
	await _capture("01-academy")
	var lesson = studio._learning
	_check(lesson.academy.visible and lesson._layout.get_child_count() >= 12, "Academy shows real lessons across the learning paths")
	var base := Artwork.new(Vector2i(32, 32))
	base.title = "Original lighthouse"
	studio._install_document(base)
	lesson.start("draw")
	await process_frame
	_check(lesson._target != null and lesson._target.name == "RectangleTool", "The lesson highlights the real rectangle tool")
	lesson.move(1, false)
	_check(lesson.step == 0, "Observe actual artwork changes instead of marking a clicked tool complete")
	await _click(studio.find_child("RectangleTool", true, false))
	await _stroke(Vector2i(10, 12), Vector2i(20, 27))
	_check(base.revision_number() > 0 and lesson._observed("paint"), "The rectangle paints the original object using the editor")
	await _capture("02-guided-drawing")
	lesson.move(1, false)
	lesson.pause()
	_check(lesson.lesson.is_empty() and lesson.data.records.draw.step == 1, "Pausing preserves the step and returns to the working drawing")
	lesson.start("draw")
	lesson.move(1, true)
	lesson.move(-1, false)
	_check(lesson.step == 1 and 1 in lesson.data.records.draw.skipped, "Resume, skip, and go back independently")
	lesson.restart()
	_check(lesson.step == 0, "Repeat a lesson from the beginning")
	lesson.pause()
	var base_bytes := base.composite().get_data()
	studio._open_practice("first")
	await process_frame
	var practice = studio._practice_window.get_child(0)
	_check(practice.document != base and practice.personal_folder.begins_with(lesson.home), "Separate practice owns its own artwork and storage")
	practice.document.set_palette_color(Color.RED)
	practice._close_practice()
	await process_frame
	_check(base.composite().get_data() == base_bytes and base.palette.is_empty(), "Closing practice leaves the original artwork unchanged")
	lesson.start("light")
	studio._editor._set_color(Color("#ffe39d"))
	studio._editor._choose_tool("Pencil")
	await _stroke(Vector2i(11, 13), Vector2i(11, 24))
	_check(lesson._observed("paint"), "Shading exercise applies lighter pixels to the actual object")
	lesson.pause()
	lesson.start("colors")
	lesson.move(1, false)
	for color in [Color("#ffe39d"), Color("#467196"), Color("#232c4b")]:
		studio._editor._set_color(color)
		studio._editor._keep_palette_color(false)
	_check(lesson._observed("palette") and base.palette.size() == 3, "Custom colors are saved in the drawing's palette")
	lesson.move(1, false)
	studio._editor._set_color(base.palette[1])
	await _stroke(Vector2i(12, 13), Vector2i(12, 24))
	lesson.move(1, false)
	_check(lesson.data.records.colors.state == "Completed", "Applying a saved color completes the exercise")
	await _dismiss("Lesson review")
	lesson.start("first")
	await _stroke(Vector2i(7, 27), Vector2i(25, 27))
	lesson.move(1, false)
	lesson.move(1, true)
	studio._save(false)
	await _save_choice(folder.path_join("lighthouse.pixelstudio"))
	_check(lesson._observed("save"), "Lesson detects a saved editable project")
	lesson.move(1, false)
	studio._export_dialog()
	await _save_choice(folder.path_join("lighthouse.png"))
	_check(lesson._observed("export"), "Lesson detects an actual finished export")
	lesson.move(1, false)
	await _dismiss("Lesson review")
	lesson.change_level(3)
	var saved = load("res://src/studio_learning.gd").new()
	saved.home = lesson.home
	saved.load_progress()
	_check(saved.level == 3 and saved.data.records.first.state == "Completed", "Guidance and exercise completion survive loading from disk")
	saved.free()
	await _click(studio.find_child("WorkspaceHelpButton", true, false))
	_check(_window("Help me use this screen") != null and not studio._hint_strip.visible, "Guidance off keeps requested help available")
	await _dismiss("Help me use this screen")
	var reopened := Artwork.load_project(folder.path_join("lighthouse.pixelstudio"))
	_check(reopened.has("document") and reopened.document.palette.size() == 3, "The custom palette reopens with the editable drawing")


func _checklists() -> void:
	studio._checklists()
	var form = studio._checklist_window
	_check(form != null, "Creative checklist opens from a drawing")
	form._new()
	form._title.text = "Lighthouse release"
	form._rename()
	form._task_title.text = "Paint the lantern"
	form._add(false)
	form._task_title.text = "Check its night colors"
	form._add(true)
	form._task_title.text = "Prepare web picture"
	form._add(false)
	form._status.select(2)
	form._keep()
	form._selected = 0
	form._show_task()
	form._notes.text = "The yellow band shows where the light falls."
	form._status.select(1)
	form._keep()
	form._move(1)
	_check(studio.document.checklists[0].tasks[1].title == "Paint the lantern" and studio.document.checklists[0].tasks[2].depth == 1, "Moving a task carries its subtasks in order")
	form._move(-1)
	form._template()
	_check(Lists.progress(studio.document.checklists[0]) == Vector2i(1, 2), "Custom tasks, subtasks, notes, completion, and not applicable are distinct")
	await _capture("03-checklist")
	await _dismiss("Creative checklists")
	studio._save_to(folder.path_join("lighthouse.pixelstudio"), Callable())
	var drawing := Artwork.load_project(folder.path_join("lighthouse.pixelstudio"))
	_check(drawing.has("document") and drawing.document.checklists == studio.document.checklists, "Checklists reopen in editable files")
	var catalog := Catalog.new(folder.path_join("source-index"))
	var project := catalog.make_project("Lighthouse")
	var id := catalog.register(folder.path_join("lighthouse.pixelstudio"))
	catalog.arrange(project, true, [id], true)
	var list: Array = studio.document.checklists.duplicate(true)
	list[0].tasks[0].artwork = id
	_check(catalog.update_project(project, {"checklists": list}), "Project checklists can link registered artwork")
	var copy := Pack.prepare(catalog.snapshot(), [id], project, "", false, false)
	var path := folder.path_join("portable.pixelpack")
	var task := Task.new()
	var packed := Pack.save(copy, path, task)
	_check(not packed.has("error"), "Save a portable artwork project with its checklist")
	var verified := Pack.read(path, task)
	var restored_index := Catalog.new(folder.path_join("restored-index"))
	var restored := Pack.restore(verified, restored_index, task)
	_check(not restored.has("error") and restored.library.projects[0].checklists[0].tasks[0].artwork == restored.items[0], "Restored checklist retains progress and resolves the copied artwork")


func _sprites() -> void:
	var guide = studio._sprite
	var examples := folder.path_join("examples")
	DirAccess.make_dir_recursive_absolute(examples)
	var walker := _walking_picture()
	var original := walker.get_data()
	var path := examples.path_join("walker-source.png")
	walker.save_png(path)
	studio._open_sprite()
	guide.read_source(path)
	guide.stage = 3
	guide.pattern = 1
	guide.show_step()
	await _mark(guide._preview, Rect2i(28, 39, 8, 13))
	guide._split()
	_check(guide.drawing.layers.size() == 2, "Guide separates marked pixels from the flattened source")
	guide.main_piece = 0
	guide.show_step()
	await _mark(guide._preview, Rect2i(42, 39, 8, 18))
	guide._split()
	guide.main_piece = 0
	guide.show_step()
	await _mark(guide._preview, Rect2i(28, 52, 8, 5))
	guide._split()
	guide.main_piece = 3
	guide.second_piece = 2
	guide.pivots = {3: Vector2i(32, 39), 2: Vector2i(46, 39)}
	guide.links = {1: 3}
	guide.stage = 4
	guide.movement = "Walk past the lookout"
	guide.description = "Two legs swing separately and the near boot follows its leg."
	guide.direction = "Side"
	guide.frames = 12
	guide.duration = 85
	guide.show_step()
	_check(guide._build(), "Create twelve editable walking pictures")
	if guide.animation:
		var project: Motion = guide.animation
		var state := Render.states(project.sequence(), 4, project.dimensions)
		var boot: String = project.frame().art.layers[1].group
		_check(project.sequence().links.has(boot) and state[boot].world != Transform2D.IDENTITY, "The separate boot follows the moving leg")
		_check(Render.picture(project.sequence(), 1, project.dimensions).get_data() != Render.picture(project.sequence(), 4, project.dimensions).get_data(), "In-between walking pictures display different pixels")
		_check(Image.load_from_file(path).get_data() == original, "The original flattened character file is unchanged")
		guide._open_animation()
		await process_frame
		studio._animation.edit_frame()
		studio.document.add_layer()
		studio._animation.keep_frame()
		studio._animation._save_to(examples.path_join("lookout-walk.pixelmotion"))
		studio._animation.open_file(examples.path_join("lookout-walk.pixelmotion"))
		await _export_animation(examples.path_join("lookout-walk.png"))
		_check(studio._animation.view.project.sequence().frames.size() == 12, "Walking animation stays editable after save, reopen, and export")
		await _capture("04-walking-animation")
	var chest := _chest_picture()
	path = examples.path_join("chest-source.png")
	chest.save_png(path)
	studio._open_sprite()
	guide.read_source(path)
	guide.pattern = 2
	guide.stage = 3
	guide.show_step()
	await _mark(guide._preview, Rect2i(22, 27, 37, 13))
	guide._split()
	guide.pivots = {1: Vector2i(22, 39)}
	guide._open_editor()
	var prepared: Artwork = studio.document
	prepared.selected = 0
	prepared.add_piece(_interior(), Vector2i(25, 35), "Interior", 1.0, true)
	studio._return_sprite_copy()
	guide.main_piece = 2
	guide.pivots = {2: Vector2i(22, 39)}
	guide.stage = 4
	guide.extent = -72
	guide.frames = 11
	guide.movement = "Open and close"
	guide.show_step()
	_check(guide._build(), "Build real chest movement with a separate lid, body, and hand-painted interior")
	if guide.animation:
		var project: Motion = guide.animation
		var lid: String = project.frame().art.layers[2].group
		var body: String = project.frame().art.layers[0].group
		var raised := Render.states(project.sequence(), 5, project.dimensions)
		_check(raised[lid].world != Transform2D.IDENTITY and raised[body].world == Transform2D.IDENTITY, "The lid opens while the chest body stays still")
		_check(Render.states(project.sequence(), 10, project.dimensions)[lid].world.is_equal_approx(Transform2D.IDENTITY), "The chest lid returns to the closed pose")
		guide._open_animation()
		studio._animation._save_to(examples.path_join("copper-chest.pixelmotion"))
		await _export_animation(examples.path_join("copper-chest.png"))
		studio._open_sprite()
		guide._toggle_preview()
		await _until(func() -> bool: return guide._preview_index > 0, 5000)
		guide._pause_preview()
		guide._preview_seek.value = 5
		await _capture("05-hinged-sprite")
	path = examples.path_join("symbol-source.png")
	_symbol().save_png(path)
	guide.read_source(path)
	guide.pattern = 3
	guide.extent = 360
	guide.ground = 71
	guide.frames = 120
	guide.duration = 40
	guide.cycling = false
	guide.movement = "Turn the compass"
	guide.stage = 4
	guide.show_step()
	_check(guide._build(), "Accepts the full 120-picture engine limit for a movement")
	if not guide.animation:
		return
	var project: Motion = guide.animation
	_check(project.sequence().frames[1].ms == 40 and not project.sequence().loop, "Picture timing and play-once choice are applied")
	_check(Render.picture(project.sequence(), 0, project.dimensions).get_data() == _symbol().get_data(), "Fine decorative details are unchanged in the starting picture")
	guide._open_animation()
	studio._animation._save_to(examples.path_join("turning-compass.pixelmotion"))
	await _export_animation(examples.path_join("turning-compass.png"))
	studio._learning.start("animation")
	studio._learning.move(1, true)
	project.set_duration([0], 130)
	studio._learning.move(1, false)
	studio._animation.view.toggle_play()
	studio._learning.move(1, false)
	_check(studio._learning.data.records.animation.state == "Completed", "The animation exercise recognizes changed timing and playback")
	await _dismiss("Lesson review")


func _online() -> void:
	var view = studio._assisted
	var workflow = studio._animation
	if not workflow.view.project:
		return
	var art_before: Artwork = studio.document
	var project: Motion = workflow.view.project
	project.add_sequence("AI pose exercise", project.sequence().direction, "", false, project.frame().art)
	var initial: int = project.sequence().frames.size()
	var first: PackedByteArray = Render.picture(project.sequence(), 0, project.dimensions).get_data()
	workflow.view.go(0)
	workflow.guide_pose("Turn the decorative compass clockwise and light the center.", true, true)
	view.cloud.simulated_transport = _reply
	view.cloud.connect_key("studio-test-placeholder-never-sent")
	view._pick_provider(0)
	view.store.set_allowance(0)
	view._confirm_request()
	_check(requests == 0 and view._status.text.contains("allowance"), "Even with guidance off, zero allowance stops a simulated paid request")
	view.store.set_allowance(2000000)
	view._confirm_request()
	await process_frame
	var approval := _window("Review your OpenAI request")
	_check(approval != null and requests == 0, "Tutorial and pose setup still require approval before using an online provider")
	await _capture("06-online-approval")
	if not approval:
		return
	approval.canceled.emit()
	await process_frame
	_check(requests == 0 and project.sequence().frames.size() == initial, "Canceling approval sends nothing and changes no frames")
	await _approve_request()
	_check(requests == 1 and received_reference and view.result_job.get("simulated", false), "Approved simulated request carries the reference and is labeled")
	view._reject_result()
	_check(project.sequence().frames.size() == initial, "Rejecting the result leaves timeline unchanged")
	await _approve_request()
	await _place_result()
	var layer_count: int = workflow.draft.layers.size()
	workflow.keep_frame()
	_check(project.sequence().frames.size() == initial + 1 and studio.document == art_before, "An accepted result adds one editable pose and returns the original drawing")
	_check(layer_count > project.sequence().frames[0].art.layers.size(), "The accepted simulated pose has a generated artwork layer")
	_check(Render.picture(project.sequence(), 0, project.dimensions).get_data() == first, "Adding a pose preserves the source frame")
	workflow.guide_pose("Try a brighter new version of this pose.", true, true)
	await _approve_request()
	var stale: Dictionary = view.result_job.duplicate()
	var image: Image = view.result
	workflow._finish_draft(false)
	studio._layer_work.place_result(image, stale)
	await process_frame
	var dialog := _piece()
	_check(dialog != null and dialog.choices.size() == 1 and "separate" in dialog.choices[0], "An independently regenerated stale pose cannot replace a different frame")
	if dialog:
		dialog.canceled.emit()
	view.cloud.disconnect_key()
	view.cloud.simulated_transport = Callable()
	await process_frame


func _offline(models: String) -> void:
	var view = studio._assisted
	var workflow = studio._animation
	var project: Motion = workflow.view.project
	var original: Artwork = studio.document
	project.select_frame(0)
	var first := Render.picture(project.sequence(), 0, project.dimensions).get_data()
	var count: int = project.sequence().frames.size()
	var online: int = view.store.calls.size()
	view.offline_install.directory = models
	view.offline_install.backend = "vulkan"
	view._select_offline_model("sd15")
	view.provider.working_directory = folder.path_join("offline-work")
	workflow.guide_pose("Pixel art glowing brass compass, isolated object, contrasting single color background, crisp face", false, true)
	view._confirm_request()
	_check(not view.active.is_empty() and view._status.text.contains("OpenAI") == false, "The user starts a genuine local-only pose request")
	studio._show_workspace("Draw Artwork")
	await process_frame
	_check(studio._editor.visible, "Drawing stays available while local inference runs")
	studio._show_workspace("Create Artwork")
	await _until(func() -> bool: return view.active.is_empty() and view._work == null, 180000)
	_check(view.result != null and view.store.calls.size() == online, "Real offline result arrives without touching the online ledger")
	if view.result == null:
		printerr(view._status.text)
		return
	print("Real SD1.5 pose via %s in %.2f seconds." % [view.provider.last_device, view.provider.last_elapsed_ms / 1000.0])
	await _capture("07-genuine-offline-pose")
	await _place_result()
	var layer_count: int = workflow.draft.layers.size()
	workflow.keep_frame()
	_check(original == studio.document and project.sequence().frames.size() == count + 1 and Render.picture(project.sequence(), 0, project.dimensions).get_data() == first, "Accepting an actual offline pose preserves artwork and earlier pictures")
	_check(layer_count > project.sequence().frames[0].art.layers.size() and Render.picture(project.sequence(), project.current, project.dimensions).get_data() != first, "The accepted offline pose includes genuine new generated pixels")
	workflow._save_to(folder.path_join("offline-pose.pixelmotion"))
	workflow.open_file(folder.path_join("offline-pose.pixelmotion"))
	await _export_animation(folder.path_join("offline-pose.png"))
	_check(workflow.view.project.sequence().frames.size() == count + 1, "The offline pose is still editable after saving, reopening, and exporting")


func _credentials() -> void:
	var path := folder.path_join("fake-key.dpapi")
	var vault := Vault.new(path)
	var fake := "TEST-FIXTURE-not-a-real-api-key"
	_check(vault.keep(fake), "Windows DPAPI stores a synthetic key")
	_check(vault.restore() == fake and not FileAccess.get_file_as_string(path).contains(fake), "The same Windows user can decrypt the key and the file does not contain its plaintext")
	_check(vault.forget() and not vault.exists(), "Forget removes the protected local copy")


func _reply(endpoint: String, body: PackedByteArray) -> Dictionary:
	requests += 1
	var sent: Dictionary = JSON.parse_string(body.get_string_from_utf8())
	received_reference = endpoint == "edits" and sent.get("images", []).size() == 1 and sent.images[0].image_url.begins_with("data:image/png;base64,")
	var image := Artwork.blank(Vector2i(24, 24))
	image.fill_rect(Rect2i(6, 8, 13, 7), Color.MEDIUM_TURQUOISE.lightened(minf(0.6, 0.1 * requests)))
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(image.save_png_to_buffer())}], "usage": {"output_tokens": 12}}).to_utf8_buffer()}


func _approve_request() -> void:
	var view = studio._assisted
	view._confirm_request()
	await process_frame
	var dialog := _window("Review your OpenAI request")
	_check(dialog != null, "Every additional AI pose requires individual approval")
	if dialog:
		dialog.confirmed.emit()
	await _until(func() -> bool: return view.active.is_empty() and view._work == null, 15000)


func _place_result() -> void:
	studio._assisted._preview_placement()
	await process_frame
	var dialog := _piece()
	_check(dialog != null, "Generated result opens the shared editable placement preview")
	if dialog:
		await _until(func() -> bool: return dialog.picture != null and dialog._worker == null, 15000)
		dialog._review_apply()
		await process_frame
		var confirmation := _window("Apply this change?")
		if confirmation:
			confirmation.confirmed.emit()
			await process_frame
		_check(not is_instance_valid(dialog) or dialog.is_queued_for_deletion(), "The generated piece is actually kept in the draft")


func _piece() -> Piece:
	for child in studio.get_children():
		if child is Piece and child.visible and not child.is_queued_for_deletion():
			return child
	return null


func _export_animation(path: String) -> void:
	var workflow = studio._animation
	var expected_ms: int = workflow.view.project.sequence().frames[0].ms
	var expected_count: int = workflow.view.project.sequence().frames.size()
	var expected_plays: int = 0 if workflow.view.loop else 1
	workflow._export("export_animated")
	await process_frame
	var settings := _window("Export finished animation pictures")
	if settings:
		settings.confirmed.emit()
	await _save_choice(path)
	await _until(func() -> bool: return workflow._worker == null, 45000)
	var file := FileAccess.open(path, FileAccess.READ)
	var animation_ok := false
	var timing_ok := false
	if file:
		file.big_endian = true
		file.seek(8)
		while file.get_position() + 12 <= file.get_length():
			var length := file.get_32()
			var kind := file.get_buffer(4).get_string_from_ascii()
			var payload := file.get_position()
			if kind == "acTL":
				animation_ok = file.get_32() == expected_count and file.get_32() == expected_plays
			if kind == "fcTL":
				file.seek(payload + 20)
				timing_ok = file.get_16() == expected_ms and file.get_16() == 1000
				break
			file.seek(payload + length + 4)
	_check(animation_ok and timing_ok, "Export retains actual sequence timing, frame count, and loop choice")


func _walking_picture() -> Image:
	var image := Artwork.blank(Vector2i(80, 72))
	image.fill_rect(Rect2i(28, 23, 23, 17), Color("#397774"))
	image.fill_rect(Rect2i(33, 12, 18, 14), Color("#daaa80"))
	image.fill_rect(Rect2i(31, 8, 20, 8), Color("#38475b"))
	image.fill_rect(Rect2i(42, 19, 12, 3), Color("#38475b"))
	image.fill_rect(Rect2i(43, 27, 8, 14), Color("#53a089"))
	image.fill_rect(Rect2i(29, 39, 7, 14), Color("#cb8558"))
	image.fill_rect(Rect2i(28, 52, 8, 5), Color("#c0ab80"))
	image.fill_rect(Rect2i(42, 39, 8, 15), Color("#6a8fa7"))
	image.fill_rect(Rect2i(42, 53, 8, 4), Color("#3b5269"))
	image.fill_rect(Rect2i(33, 31, 7, 2), Color("#edd8a0"))
	return image


func _chest_picture() -> Image:
	var image := Artwork.blank(Vector2i(80, 72))
	image.fill_rect(Rect2i(23, 39, 34, 16), Color("#624950"))
	image.fill_rect(Rect2i(25, 41, 30, 11), Color("#955e55"))
	image.fill_rect(Rect2i(22, 31, 37, 9), Color("#c18057"))
	image.fill_rect(Rect2i(26, 27, 29, 9), Color("#d59866"))
	image.fill_rect(Rect2i(22, 37, 37, 3), Color("#f3ba79"))
	image.fill_rect(Rect2i(37, 34, 6, 9), Color("#f4cc8d"))
	return image


func _interior() -> Image:
	var image := Artwork.blank(Vector2i(31, 13))
	image.fill_rect(Rect2i(0, 2, 31, 7), Color("#3a2943"))
	image.fill_rect(Rect2i(4, 4, 7, 4), Color("#c18750"))
	image.fill_rect(Rect2i(14, 3, 4, 5), Color("#e7bb75"))
	image.fill_rect(Rect2i(20, 4, 5, 5), Color("#78bfa9"))
	return image


func _symbol() -> Image:
	var image := Artwork.blank(Vector2i(76, 72))
	for y in image.get_height():
		for x in image.get_width():
			var point := Vector2(x - 37, y - 35)
			var distance := point.length()
			if distance > 25 and distance < 29:
				image.set_pixel(x, y, Color("#dbad71") if (x + y) % 3 else Color("#7a5556"))
			elif absf(point.x) + absf(point.y) * 0.65 < 13.0 or absf(point.x) * 0.65 + absf(point.y) < 13.0:
				image.set_pixel(x, y, Color("#75adab") if (point.x + point.y) < 0 else Color("#527b97"))
	return image


func _window(title: String) -> AcceptDialog:
	var candidates: Array[Node] = [studio]
	while not candidates.is_empty():
		var node: Node = candidates.pop_back()
		if node is AcceptDialog and node.title == title and node.visible and not node.is_queued_for_deletion():
			return node
		candidates.append_array(node.get_children())
	return null


func _dismiss(title: String) -> void:
	var window := _window(title) as AcceptDialog
	if window:
		window.confirmed.emit()
	await process_frame


func _save_choice(path: String) -> void:
	await process_frame
	for child in studio.get_children():
		if child is FileDialog and child.visible and not child.is_queued_for_deletion():
			child.file_selected.emit(path)
			await process_frame
			return
	_check(false, "Expected file picker for " + path.get_file())


func _capture(name: String) -> void:
	if not desktop:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.91) == OK, "Capture rendered Windows desktop stage")


func _click(button: Button) -> void:
	if not button:
		_check(false, "Expected a visible control")
		return
	if desktop:
		await process_frame
		var point := button.get_global_rect().get_center()
		_check(root.get_visible_rect().has_point(point), "Control is reachable at the desktop size")
		await _mouse(button, point, true)
		await _mouse(button, point, false)
	else:
		button.pressed.emit()
	await process_frame


func _stroke(first: Vector2i, last: Vector2i) -> void:
	var canvas = studio._editor.canvas
	await process_frame
	await _mouse(canvas, canvas._origin() + (Vector2(first) + Vector2(0.5, 0.5)) * canvas.zoom, true, true)
	await _mouse(canvas, canvas._origin() + (Vector2(last) + Vector2(0.5, 0.5)) * canvas.zoom, false, true)


func _mark(preview: Control, box: Rect2i) -> void:
	await process_frame
	var area: Rect2 = preview._picture_area()
	var scale := area.size / Vector2(preview._dimensions)
	await _mouse(preview, area.position + (Vector2(box.position) + Vector2(0.5, 0.5)) * scale, true, true)
	await _mouse(preview, area.position + (Vector2(box.end) - Vector2(0.5, 0.5)) * scale, false, true)


func _mouse(control: Control, position: Vector2, pressed: bool, local := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position + control.global_position if local and desktop else position
	event.global_position = event.position
	if desktop:
		var hover := InputEventMouseMotion.new()
		hover.position = event.position
		hover.global_position = hover.position
		hover.button_mask = 0 if pressed else MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(hover)
		Input.parse_input_event(event)
	else:
		control._gui_input(event)
	await process_frame


func _until(ready: Callable, limit: int) -> void:
	var deadline := Time.get_ticks_msec() + limit
	while not ready.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(ready.call(), "Artwork processing finishes within the allotted time")


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if ok:
		print("PASS ", detail)
	else:
		failures += 1
		printerr("FAIL ", detail)
