extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const Online = preload("res://src/openai_image_provider.gd")
const Animated = preload("res://src/animated_sprite.gd")
const Plan = preload("res://src/movement_plan.gd")
const Finish = preload("res://src/sprite_finishing.gd")
const Motion = preload("res://src/animation_project.gd")
const Review = preload("res://src/animation_import_dialog.gd")
const Inspect = preload("res://src/movement_review.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Task = preload("res://src/conversion_task.gd")
const SIZE := Vector2i(64, 128)
const COLORS := [Color("#c33134"), Color("#309747"), Color("#2945b5"), Color("#ebc72d")]
const CORNERS := [Vector2i(10, 10), Vector2i(85, 10), Vector2i(10, 132), Vector2i(85, 132)]

var studio: Control
var assist
var workflow
var folder := ""
var fixtures := "res://tests/fixtures/v14"
var fixture := PackedByteArray()
var reference: Image
var requests: Array[Dictionary] = []
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--fixtures"):
		fixtures = args[args.find("--fixtures") + 1]
	folder = args[args.find("--receipt") + 1] if args.has("--receipt") else ProjectSettings.globalize_path("res://build/v14-tests-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	fixture = FileAccess.get_file_as_bytes(fixtures.path_join("one-sided-walk.gif"))
	reference = Art.open_picture(fixtures.path_join("approved-courier.png")).get("image")
	_check(reference and not fixture.is_empty(), "Original fixtures are available")
	if not reference or fixture.is_empty():
		quit(1)
		return
	studio = load("res://src/studio.gd").new()
	studio.personal_folder = folder.path_join("profile")
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(studio)
	await process_frame
	assist = studio._assisted
	workflow = studio._animation
	studio._show_workspace("Create Artwork")
	assist.cloud.simulated_transport = _reply
	assist.cloud.connect_key("fixture-only-no-network")
	assist.store.set_allowance(25000000)
	_orientations()
	_finishing()
	await _simulate_workflow()
	var summary := "V1.4 game sprites: %d checks, %d failures; Godot peak %.1f MiB." % [checks, failures, Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0]
	print(summary)
	var receipt := FileAccess.open(folder.path_join("receipt.txt"), FileAccess.WRITE)
	if receipt:
		receipt.store_line(summary)
	quit(int(failures > 0))


func _orientations() -> void:
	for orientation in range(1, 9):
		var path := fixtures.path_join("orientation-%d.jpg" % orientation)
		var bytes := FileAccess.get_file_as_bytes(path)
		var opened := Art.open_picture(path)
		var image: Image = opened.get("image")
		_check(opened.get("orientation") == orientation and image and image.get_size() == Vector2i(96, 144), "EXIF %d reads and has expected upright dimensions" % orientation)
		if not image:
			continue
		assist.set_source(image, "Fixture photo", path)
		var wire: Dictionary = Online._make_request(assist._job())
		var body: Dictionary = JSON.parse_string(wire.body.get_string_from_utf8())
		var uploaded := _upload(body.images[0].image_url)
		var correct := true
		for corner in CORNERS.size():
			var actual: Color = assist._before._source.get_pixelv(CORNERS[corner])
			var expected: Color = COLORS[corner]
			correct = correct and Vector3(actual.r, actual.g, actual.b).distance_to(Vector3(expected.r, expected.g, expected.b)) < 0.06
		_check(correct and uploaded.get_data() == image.get_data(), "EXIF %d displays and prepares the same upright reference pixels" % orientation)
		assist._orient_source(6)
		_check(assist.pictures[0].get_size() == Vector2i(144, 96) and FileAccess.get_file_as_bytes(path) == bytes, "Manual rotation keeps original JPEG %d byte-for-byte" % orientation)
	_check(Art.jpeg_orientation(PackedByteArray([255, 216, 255, 225, 255, 255])) == 1, "Truncated metadata falls back safely")


func _finishing() -> void:
	var source := Animated.Decoder.decode(fixture)
	_check(not source.has("error") and source.size == Vector2i(512, 512) and source.frames.size() == 8, "GIF fixture has eight decoded 512-square pictures")
	if not source.has("frames"):
		return
	var still: Image = Art.open_picture(fixtures.path_join("white-background.png")).image
	var pixel := Vector2i(235, 149)
	_check(still.get_pixelv(pixel) == Color.WHITE, "The original fixture has a white eye pixel inside the silhouette")
	var start := Time.get_ticks_msec()
	var options := {"background_method": 1, "background": Color.WHITE, "tolerance": 0.08, "fringe": 2, "remove_specks": 1, "ignore_noise": true, "crop": true, "padding": 2,
		"reference": reference, "scale_mode": 1, "align": true}
	var clean := Finish.clean(still, options)
	_check(clean.get_pixel(0, 0).a == 0 and clean.get_pixelv(pixel).a == 1, "Edge-connected cleanup removes near-white background and keeps enclosed white markings")
	var low := Finish.clean(still, options.merged({"tolerance": 0.0, "fringe": 0}, true))
	_check(low.get_pixel(0, 0).a == 1, "Reducing tolerance retains the differently shaded background")
	var no_halo := Finish.clean(still, options.merged({"fringe": 0}, true))
	_check(no_halo.get_used_rect().get_area() > clean.get_used_rect().get_area(), "Optional halo cleanup pulls the crop inside the gray rim")
	var band := Vector2i(245, 95)
	_check(no_halo.get_pixelv(band).a == 1 and clean.get_pixelv(band).a == 0, "A gray fringe several source pixels wide clears before nearest-pixel resizing")
	var any := Finish.clean(still, options.merged({"background_method": 2}, true))
	var saved := Finish.clean(still, options.merged({"background_method": 2, "protection": Rect2i(pixel - Vector2i.ONE, Vector2i(3, 3))}, true))
	_check(any.get_pixelv(pixel).a == 0 and saved.get_pixelv(pixel).a > 0, "Global cleanup is explicit and respects marked protection")
	var finished_still := Animated.prepare(Animated.still_frame(still), SIZE, options)
	print("MEASUREMENT still cleanup, comparisons and finish %d ms" % (Time.get_ticks_msec() - start))
	_check(finished_still.has("frames") and still.get_pixel(0, 0).a == 1, "One-picture finishing preserves the opaque original")
	still.save_png(folder.path_join("sprite-before.png"))
	clean.save_png(folder.path_join("sprite-after.png"))
	var empty := Artwork.blank(Vector2i(32, 32))
	var blank_result := Animated.prepare(Animated.still_frame(empty), SIZE, options)
	_check(blank_result.has("frames") and not blank_result.bounds[0].has_area(), "All-transparent artwork is safe")
	var cancelled := Task.new()
	cancelled.cancel()
	_check(Animated.prepare(source, SIZE, options, cancelled).get("cancelled", false), "Cancelled finishing does not produce a replacement")
	var jump := Animated.decode_file(fixtures.path_join("jump-and-drift.gif"))
	start = Time.get_ticks_msec()
	var result := Animated.prepare(jump, SIZE, options)
	print("MEASUREMENT 8 × 512 × 512 to 64 × 128 with jump and drift %d ms" % (Time.get_ticks_msec() - start))
	_check(result.has("bounds") and result.clipping == 0 and result.bounds[4].position.y < result.bounds[0].position.y, "Common crop preserves intentional upward movement")
	if result.has("bounds"):
		_check(result.bounds[4].get_center().x != result.bounds[0].get_center().x, "The default shared transform preserves horizontal travel")
	var clipped := Animated.prepare(source, SIZE, options.merged({"manual_crop": Rect2i(200, 200, 60, 60), "fringe": 0}, true))
	_check(clipped.get("clipping", 0) == 8, "A manual crop that cuts artwork flags all affected pictures")
	var walk := Plan.stages(2, 8)
	_check(walk.split("\n").size() == 8 and walk.contains("Left foot makes forward contact") and walk.contains("Right foot makes forward contact") and walk.contains("first picture"), "Walking plan covers both steps and the return to the first picture")
	_check(Plan.IDEAS.size() >= 27 and Plan.instructions("Lift the lantern", false, true).contains("Lift the lantern"), "Movement ideas include an editable custom plan")


func _simulate_workflow() -> void:
	assist.set_source(reference, "Courier")
	assist._width.value = 64
	assist._height.value = 128
	assist._prompt.text = "Keep a courier's white eyes and the brown satchel on one side."
	assist._creation.style.select(2)
	assist._creation.detail.select(2)
	assist._choose_generation_quality(0)
	assist._quality.select(0)
	assist._size.select(assist.cloud.sizes.size())
	assist._choose_generation_size(assist._size.selected)
	assist._creation.width.value = 640
	assist._creation.height.value = 1024
	await _approve()
	_check(assist.prepared and assist.prepared.get_size() == SIZE and requests[0].size == "640x1024", "The returned still keeps the deliberate drawing size and custom AI size")
	if not assist.prepared:
		return
	assist._open_new()
	await process_frame
	var master_path := folder.path_join("courier.pixelstudio")
	studio._save_to(master_path, Callable())
	_check(Artwork.load_project(master_path).document.dimensions == SIZE, "The approved drawing is saved and opens independently")
	studio._request("ai_animation")
	assist._creation.movement_name.text = "Walk"
	assist._creation.character_name.text = "Courier"
	assist._creation.direction.text = "Front"
	assist._creation.count.value = 8
	assist._creation.delay.value = 130
	assist._creation.stages.text = Plan.stages(2, 8) + "\nKeep the satchel on the same side."
	assist._creation.enlarge_reference.button_pressed = true
	var plan: Dictionary = assist._job()
	_check(plan.drawing_size == SIZE and plan.size == Vector2i.ZERO and plan.quality == 1 and plan.prompt.contains("same side"), "The movement starts with independent GIF generation settings and keeps the drawing size and custom stage")
	assist._size.select(assist.cloud.sizes.size())
	assist._choose_generation_size(assist._size.selected)
	assist._creation.width.value = 640
	assist._creation.height.value = 1024
	assist._quality.select(0)
	assist._choose_generation_quality(0)
	await _capture("01-approved-movement-plan")
	await _approve()
	if assist.animation_preview.is_empty():
		_check(false, "Simulated GIF opens a preview")
		return
	_check(assist._after._source.get_size() == Vector2i(512, 512) and assist._gif_info.text.contains("64 × 128") and assist._gif_info.text.contains("130 ms"), "The first GIF frame appears automatically with requested and actual details")
	_check(_upload(requests[-1].images[0].image_url).get_size() == Vector2i(256, 512) and assist._before._source.get_size() == SIZE, "Optional sharp upload enlargement preserves the approved preview size")
	assist._gif_play.pressed.emit()
	await _wait(func() -> bool: return assist._gif_seek.value > 0)
	assist._gif_play.pressed.emit()
	await _capture("02-first-returned-gif")
	var stored: Dictionary = assist.store.results[0].duplicate(true)
	var spent: int = assist.store.calls.size()
	assist._reject_result()
	assist._restore_result(stored)
	await _wait(func() -> bool: return assist._work == null)
	_check(assist.animation_result == fixture and assist._gif_seek.value == 0 and assist._after._source != null, "History restores raw GIF, reference and playable first picture")
	assist._review_gif()
	await process_frame
	var dialog := _find("Preview and finish the animation") as Review
	_check(dialog and dialog._width.value == 64 and dialog._height.value == 128, "Finishing opens at the approved dimensions")
	if not dialog:
		return
	_check(dialog.size.y <= 585 and dialog.position.y + dialog.size.y <= root.size.y, "Finishing actions fit in this desktop window")
	dialog._live.button_pressed = false
	dialog._clear.button_pressed = true
	dialog._fringe.value = 2
	dialog._specks.button_pressed = true
	dialog._ignore.button_pressed = true
	dialog._crop.button_pressed = true
	dialog._scale.select(1)
	dialog._align.button_pressed = true
	dialog._prepare()
	await _wait(func() -> bool: return dialog._worker == null)
	_check(dialog._ready_project and dialog._visual.clipping == 0, "The live finishing dialog creates a preview without clipping")
	if not dialog._ready_project or dialog.get_ok_button().disabled:
		return
	await _capture("03-cleaned-and-sized")
	dialog.confirmed.emit()
	await _accept_window_if_open("Keep changes")
	await _wait(func() -> bool: return workflow.view.project != null)
	var project: Motion = workflow.view.project
	if not project:
		return
	_check(project.dimensions == SIZE and project.master_picture() and project.sequence().name == "Walk" and project.sequence().frames.size() == 8, "The finished GIF opens as eight editable pictures using the approved character")
	var earlier: String = project.frame().id
	var indices: Array[int] = [0, 1]
	_check(project.reverse_frames(indices) and project.sequence().frames[1].id == earlier and project.undo(), "Reversing selected pictures preserves their identities and can be undone")
	var complete := Animated.decode_file(fixtures.path_join("complete-walk.gif"))
	var complete_result := Animated.prepare(complete, SIZE, {"clear": true, "fringe": 2, "crop": true, "remove_specks": 1, "scale_mode": 1, "reference": reference, "align": true})
	var corrected := Animated.project(complete_result, "Courier", "Right")
	_check(corrected.describe_sequence("Run", "Right", "Different direction and timing") and corrected.set_duration([0], 90), "A second direction and independent timing can be prepared locally")
	var ledger: int = requests.size()
	_check(project.append_movement(corrected) and project.sequences.size() == 2 and project.sequence().frames[0].ms == 90 and project.sequences[0].frames[0].ms == 130, "One project keeps two named, separately timed movements")
	workflow.view.changed()
	var report := Inspect.inspect(project.sequence(), project.dimensions, project.guides)
	_check(report.thumbs.size() == 8 and report.facts[0].contains("1000 ms"), "Readiness measures all pictures, actual total time and direction")
	var motion_path := folder.path_join("courier-movements.pixelmotion")
	workflow._save_to(motion_path)
	var loaded: Dictionary = Motion.load_file(motion_path)
	_check(loaded.has("project") and loaded.project.dimensions == SIZE and loaded.project.master_picture().get_data() == reference.get_data() and loaded.project.sequences.size() == 2, "Finished size, master pixels and both movements survive save and reopen")
	var output := folder.path_join("courier-walk.png")
	_check(Files.save_animated(output, SIZE, Files.jobs(project, false, [], false), true).is_empty() and FileAccess.file_exists(output), "Game-ready movement exports as animated PNG")
	for index in project.sequence().frames.size():
		Render.picture(project.sequence(), index, SIZE).save_png(folder.path_join("walk-%d.png" % (index + 1)))
	_check(assist.store.calls.size() == spent and requests.size() == ledger, "History, cleanup, edit, save and export add zero online requests and usage entries")
	workflow.action("review_movement")
	await _wait(func() -> bool: return workflow._worker == null)
	await _capture("04-movement-review")
	var contact := _find("Review movement")
	_check(contact and contact.position.y + contact.size.y <= root.size.y, "The contact sheet and its controls fit in this window")
	if contact:
		contact.confirmed.emit()
	await process_frame
	await _exercise_repair(project)
	await _exercise_another_movement(project)


func _exercise_repair(project: Motion) -> void:
	workflow.view.go(3)
	workflow.action("repair_picture")
	await process_frame
	var repair := _find("Plan a repair")
	_check(repair != null, "Repair is available for an individual timeline picture")
	if not repair:
		return
	var edit := repair.find_children("*", "TextEdit", true, false)[0] as TextEdit
	edit.text = "The right foot reaches forward. Keep the satchel fixed on the same side."
	var target := project.token()
	var count := requests.size()
	repair.confirmed.emit()
	await process_frame
	var plan: Dictionary = assist._job()
	_check(plan.pose_context.get("pose_target") == target and plan.pose_context.default_action == 1 and plan.images.size() == 3 and plan.prompt.contains("right foot reaches"), "Repair prepares master, previous and next pictures for the exact replacement target")
	_check(requests.size() == count, "Preparing the repair does not automatically send it")


func _exercise_another_movement(project: Motion) -> void:
	workflow.action("create_movement")
	var earlier := project.sequences[0].frames[0].id as String
	var job: Dictionary = assist._job()
	_check(job.animation_destination.project == project.get_instance_id() and job.drawing_size == SIZE and job.images[0].get_data() == reference.get_data(), "Create another movement reuses the same project, master and finished size")
	assist._creation.direction.text = "Back"
	assist._creation.movement_name.text = "Idle"
	assist._prompt.text = "Face away from the camera and idle in place."
	await _approve()
	assist._review_gif()
	await process_frame
	var dialog := _find("Preview and finish the animation") as Review
	_check(dialog and dialog._append.button_pressed and dialog.append_to == project.name, "Finishing offers to add the movement to the source project")
	if not dialog:
		return
	# Exercise the destination path without making claims about the simulated artwork's new view.
	dialog._live.button_pressed = false
	dialog._clear.button_pressed = true
	dialog._fringe.value = 2
	dialog._specks.button_pressed = true
	dialog._ignore.button_pressed = true
	dialog._crop.button_pressed = true
	dialog._scale.select(0)
	dialog._align.button_pressed = false
	dialog._prepare()
	await _wait(func() -> bool: return dialog._worker == null)
	if not dialog._ready_project or dialog.get_ok_button().disabled:
		_check(false, "The new movement is ready for acceptance")
		return
	dialog.confirmed.emit()
	await _wait(func() -> bool: return project.sequences.size() == 3)
	_check(workflow.view.project == project and project.sequence().name == "Idle" and project.sequence().direction == "Back" and project.sequences[0].frames[0].id == earlier, "Appending a returned movement keeps the earlier animation untouched")


func _upload(data: String) -> Image:
	var decoded := Image.new()
	decoded.load_png_from_buffer(Marshalls.base64_to_raw(data.get_slice(",", 1)))
	decoded.convert(Image.FORMAT_RGBA8)
	return decoded


func _reply(_endpoint: String, body: PackedByteArray) -> Dictionary:
	var data: Dictionary = JSON.parse_string(body.get_string_from_utf8())
	requests.append(data)
	var bytes := fixture if data.output_format == "gif" else reference.save_png_to_buffer()
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(bytes)}],
		"usage": {"input_tokens_details": {"text_tokens": 140, "image_tokens": 1100}, "output_tokens": 880}}).to_utf8_buffer()}


func _approve() -> void:
	var count := requests.size()
	assist._confirm_request()
	await process_frame
	var approval := _find("Review your OpenAI request")
	_check(approval and requests.size() == count, "No simulated request is sent until approval")
	if approval:
		approval.confirmed.emit()
	await _wait(func() -> bool: return assist.active.is_empty() and assist._work == null)


func _accept_window_if_open(fragment: String) -> void:
	await process_frame
	var window := _find(fragment)
	if window:
		window.confirmed.emit()


func _find(fragment: String) -> Window:
	var nodes: Array[Node] = [studio]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is Window and node.visible and not node.is_queued_for_deletion() and node.title.contains(fragment):
			return node
		nodes.append_array(node.get_children())
	return null


func _wait(condition: Callable) -> void:
	var timeout := Time.get_ticks_msec() + 12000
	while not condition.call() and Time.get_ticks_msec() < timeout:
		await create_timer(0.025).timeout
	_check(condition.call(), "Background task or playback becomes ready")


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	if shot:
		shot.save_jpg(folder.path_join(name + ".jpg"), 0.90)


func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
	print(("PASS " if value else "FAIL ") + description)
