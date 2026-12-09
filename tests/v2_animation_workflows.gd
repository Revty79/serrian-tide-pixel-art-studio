extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Online = preload("res://src/openai_image_provider.gd")
const Animated = preload("res://src/animated_sprite.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Pick = preload("res://src/art_selection.gd")
const Piece = preload("res://src/piece_dialog.gd")
const Review = preload("res://src/animation_import_dialog.gd")
const EXPECTED := [
	"2c1b0078ee61922c62f74893d0f39982cfb252e15dbb31a0507604a260f62f98",
	"3ce72774ae3510ef6910c2b8ce6f5e6472b82757bcb7b178b7682041b2a0362b",
	"859d19449df90414582af59bc213abd5901fbda32a4279e06d36ab502c8c2e12",
	"ea948d662ece4626fe668b83d3812f018bd59bd384e0060698fb26d1a9e1c8e1",
]
const DELAYS := [70, 210, 130, 320]

var studio: Control
var folder := ""
var fixture := PackedByteArray()
var checks := 0
var failures := 0
var requests: Array[Dictionary] = []
var reject_gif := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[args.find("--receipt") + 1] if args.has("--receipt") else ProjectSettings.globalize_path("res://build/v13-tests-%d" % Time.get_ticks_usec())
	var path := args[args.find("--fixture") + 1] if args.has("--fixture") else "res://tests/fixtures/v13-signal-lantern.gif"
	fixture = FileAccess.get_file_as_bytes(path)
	DirAccess.make_dir_recursive_absolute(folder)
	studio = load("res://src/studio.gd").new()
	studio.personal_folder = folder.path_join("profile")
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(studio)
	await process_frame
	_decode()
	await _character()
	await _poses()
	await _animations()
	print("V1.3 animation workflows: %d checks, %d failures; Godot peak %.1f MiB." % [checks, failures, Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0])
	quit(int(failures != 0))


func _decode() -> void:
	var decoded := Animated.Decoder.decode(fixture)
	_check(decoded.get("frames", []).size() == 4 and decoded.get("plays") == 3, "GIF returns four actual pictures and three plays from the source file")
	if decoded.has("frames"):
		for index in decoded.frames.size():
			_check(decoded.frames[index].ms == DELAYS[index], "GIF keeps timing of picture %d" % (index + 1))
			_check(_hash(decoded.frames[index].image.get_data()) == EXPECTED[index], "Composition matches independent Pillow decoding of picture %d" % (index + 1))
	_check(Animated.Decoder.decode(fixture.slice(0, fixture.size() - 10)).has("error"), "Truncated data is rejected")
	_check(Animated.Decoder.decode("GIF89a".to_utf8_buffer()).has("error"), "Malformed GIF header is rejected")
	var oversize := fixture.duplicate()
	oversize.encode_u16(6, 6000)
	_check(Animated.Decoder.decode(oversize).has("error"), "Oversized logical screens are rejected before decoding pixels")
	var backdrop := Artwork.blank(Vector2i(32, 32))
	backdrop.fill(Color.WHITE)
	backdrop.fill_rect(Rect2i(8, 9, 8, 6), Color.NAVY_BLUE)
	var first := backdrop.get_data()
	var cleaned := Animated.prepare({"frames": [{"image": backdrop, "ms": 100}], "size": backdrop.get_size(), "plays": 1}, Vector2i(16, 16),
		{"crop": true, "clear": true, "background": Color.WHITE, "colors": 4, "locked": [int(Color.NAVY_BLUE.to_rgba32() >> 8)]})
	_check(cleaned.get("crop") == Rect2i(8, 9, 8, 6) and backdrop.get_data() == first, "Background cleanup and shared cropping leave the input pixels unchanged")


func _character() -> void:
	var view = studio._assisted
	studio._show_workspace("Create Artwork")
	var starting := _cutout()
	var path := folder.path_join("original-development-reference.png")
	starting.save_png(path)
	var saved := FileAccess.get_sha256(path)
	view.set_source(starting, "Nonprivate test character", path)
	view._set_mode(2)
	view._prompt.text = "Use this character as a reference. Make a simpler full-body scout."
	view._creation.style.select(1)
	view._creation.detail.select(1)
	view._creation.model.select(1)
	view._creation.complexity.select(2)
	view._size.select(view.cloud.sizes.size())
	view._creation.width.value = 64
	view._creation.height.value = 128
	view.cloud.connect_key("fixture-only-never-used-over-network")
	view.cloud.simulated_transport = _reply
	view.store.set_allowance(0)
	view._confirm_request()
	_check(requests.is_empty() and view._status.text.contains("divisible"), "Invalid direct 64 × 128 is blocked before spending")
	view._creation.width.value = 816
	view._creation.height.value = 816
	var job: Dictionary = view._job()
	var still_cost: int = view.cloud.request_output(job)
	_check(view.cloud.request_problem(job).is_empty() and still_cost > 0 and view.cloud.allowance_estimate(job) >= still_cost + 160000, "Smaller valid custom still size keeps input reservation distinct")
	view._confirm_request()
	_check(requests.is_empty() and view._status.text.contains("allowance"), "Valid settings still require a positive spending allowance")
	view.store.set_allowance(25000000)
	view._width.value = 64
	view._height.value = 128
	await _approve()
	_check(requests.size() == 1 and requests[0].endpoint == "edits" and requests[0].data.size == "816x816" and requests[0].data.model == Online.FLARE and requests[0].data.complexity == "medium", "Reference request keeps custom size, chosen model, and planning effort")
	_check(requests[0].data.prompt.contains("broad shapes") and requests[0].data.prompt.contains("pixel clusters") and requests[0].data.images.size() == 1, "Independent style and artistic-detail choices guide the real request")
	_check(view.prepared != null and view.prepared.get_size() == Vector2i(64, 128) and view.result.get_size() == Vector2i(96, 104), "Local finished size preserves the original generation")
	_check(FileAccess.get_sha256(path) == saved and view.result_job.simulated, "Original reference is unchanged and the result is labeled simulated")
	await _capture("01-reference-character")
	view._open_new()
	_check(studio.document != null and studio.document.dimensions == Vector2i(64, 128) and requests.size() == 1, "Keep the smaller editable sprite without another request")
	studio._save_to(folder.path_join("small-scout.pixelstudio"), Callable())
	studio._open_sprite_picture(view.result, path)
	studio._sprite.stage = 3
	studio._sprite.pattern = 1
	studio._sprite.show_step()


func _poses() -> void:
	var guide = studio._sprite
	await process_frame
	_check(guide._preview.size.y >= 310.0 and guide._preview.size.x > 430.0, "Sprite preparation has a large usable preview")
	guide._zoom_piece(1.25, 0)
	_check(guide._camera_scale > 0, "Zoom changes the view independently of artwork size")
	guide._zoom_piece(0, 0)
	var parts := [Rect2i(31, 13, 29, 20), Rect2i(22, 40, 11, 26), Rect2i(63, 40, 11, 26), Rect2i(36, 70, 10, 23), Rect2i(54, 70, 10, 23)]
	var previous := ""
	for index in parts.size():
		guide._choose_main(0)
		await process_frame
		_mark(guide._preview, parts[index])
		guide._new_part.text = ["Head", "Near arm", "Far arm", "Near leg", "Far leg"][index]
		guide._split()
		var part: Dictionary = guide.drawing.layers[guide.main_piece]
		if not previous.is_empty():
			var old_index: int = guide.drawing.layers.find_custom(func(row: Dictionary) -> bool: return row.prep_id == previous)
			_check(old_index >= 0 and guide.pivots.has(old_index), "A later split preserves an earlier marked turning point by piece identity")
			guide._remember_preparation()
			guide.links[guide.main_piece] = old_index
		guide._mode("pivot")
		guide._point(parts[index].position)
		previous = part.prep_id
	_check(guide.pivots.size() == 5 and guide.links.size() == 4, "Prepare five named parts with independent pivots and connections")
	guide._restore_preparation(false)
	_check(guide.pivots.size() == 4, "Undo removes the latest point without losing the earlier ones")
	guide._restore_preparation(true)
	_check(guide.pivots.size() == 5, "Redo restores only the undone preparation change")
	await _capture("02-large-piece-preparation")
	guide.stage = 4
	guide.pattern = 3
	guide.extent = 15.0
	guide.direction = "Front"
	guide.show_step()
	_check(guide._build(), "Build a real animation from the separated character")
	if not guide.animation:
		return
	guide._open_animation()
	var work = studio._animation
	var project: Motion = work.view.project
	var view = studio._assisted
	view._creation.model.select(0)
	work.guide_pose("Reproduce the old drawing-draft destination", true, true)
	var old_target: Dictionary = view.layer_context.target
	studio._show_workspace("Animation Studio")
	_check(not work.draft and not studio._layer_work.current(old_target), "Reproduce the old failure when the animation tab discards a clean helper draft")
	work.view.go(0)
	var original: PackedByteArray = Render.picture(project.sequence(), 0, project.dimensions).get_data()
	var count: int = project.sequence().frames.size()
	work.guide_pose("Show the same scout walking one step to the right.", true)
	var target: Dictionary = view._job().pose_context.pose_target
	await _approve()
	studio._show_workspace("Welcome")
	studio._show_workspace("Animation Studio")
	work.view.go(2)
	studio._show_workspace("Create Artwork")
	_check(not work.draft and project.locate_target(target) == Vector2i(0, 0), "Ordinary navigation and selecting another timeline picture preserve the original destination")
	view._preview_placement()
	await process_frame
	var placement := _find_piece()
	_check(placement != null and placement.choices[0] == work.POSE_ACTIONS[0], "Full-body pose defaults to the next animation picture")
	if placement:
		await _wait(func() -> bool: return placement.picture != null and placement._worker == null)
	await _capture("03-dedicated-pose")
	await _apply_piece(placement)
	_check(project.current == 1 and project.sequence().frames.size() == count + 1 and project.frame().art.layers.size() == 1, "The accepted pose is a complete new picture with no earlier character layers")
	_check(Render.picture(project.sequence(), 0, project.dimensions).get_data() == original and studio._workspace == "Animation Studio", "The anchor picture stays unchanged and the accepted picture is selected in Animation Studio")
	work.guide_pose("Change this pose slightly", true)
	await _approve()
	var stored: Dictionary = view.store.results[0]
	var spent := requests.size()
	project.set_duration([0], 550)
	view._preview_placement()
	await process_frame
	var choose := _find_window("Choose a new destination")
	_check(choose != null and project.sequence().frames.size() == count + 1, "A genuine timeline change requires a new explicit destination")
	if choose:
		choose.canceled.emit()
	await process_frame
	view._restore_result(stored)
	view._preview_placement()
	await process_frame
	choose = _find_window("Choose a new destination")
	if choose:
		choose.confirmed.emit()
	await process_frame
	await process_frame
	var recovered := _find_piece()
	_check(recovered != null and requests.size() == spent, "Reopening a saved result can choose a new destination at no additional cost")
	if recovered:
		recovered._action.select(1)
		recovered._action.item_selected.emit(1)
		await _apply_piece(recovered)
	_check(view.store.results[0].get("accepted", "") == project.name and project.sequence().frames.size() == count + 1, "Confirmed replacement records acceptance without disturbing earlier pictures")
	work._save_to(folder.path_join("scout-poses.pixelmotion"))


func _animations() -> void:
	var view = studio._assisted
	var work = studio._animation
	studio._open_ai_animation()
	view._clear_pictures()
	view._prompt.text = "A hanging signal lantern bobs over a platform."
	view._creation.count.value = 7
	view._creation.delay.value = 210
	view._creation.direction.text = "Side"
	var request: Dictionary = view._job()
	_check(request.size == Vector2i.ZERO and request.format == "gif" and view.cloud.request_output(request) > view.cloud.output_estimate(Vector2i(816, 816), request.quality), "GIF review accounts for multiple pictures and automatic provider sizing")
	var invalid := request.duplicate()
	invalid.size = Vector2i(3840, 3840)
	_check(not view.cloud.request_problem(invalid).is_empty(), "The animation pixel-budget check rejects oversized combinations")
	var unsent := requests.size()
	view._confirm_request()
	await process_frame
	var approval := _find_window("Review your OpenAI request")
	var offered := approval != null
	if approval:
		approval.hide()
		approval.canceled.emit()
	await process_frame
	_check(offered and requests.size() == unsent, "Canceling the approval sends nothing")
	reject_gif = true
	await _approve()
	_check(view._status.text.contains("GIF preview access") and view.animation_result.is_empty(), "Project access errors explain the GIF preview requirement without fallback")
	reject_gif = false
	var base := _cutout()
	view.set_source(base, "Development sprite")
	await _approve()
	var wire: Dictionary = requests[-1]
	_check(wire.endpoint == "edits" and wire.data.output_format == "gif" and wire.data.frame_count == 7 and wire.data.frame_duration_ms == 210 and wire.data.size == "auto", "The reference GIF request carries the actual image plus count, time and size")
	var earlier: Dictionary = requests[-2]
	_check(earlier.endpoint == "generations" and earlier.data.output_format == "gif" and not earlier.data.has("images"), "Description-only GIF uses the generation endpoint")
	_check(view.store.open_gif(view.store.results[0].gif) == fixture, "Original returned animation bytes are independently saved")
	var count := requests.size()
	var ledger_count: int = view.store.calls.size()
	view._review_gif()
	await _wait(func() -> bool: return _find_window("Preview and finish the animation") != null)
	var review := _find_window("Preview and finish the animation") as Review
	if not review:
		return
	_check(review.size.y <= 585 and review.position.y + review.size.y <= root.size.y, "The animation dialog and its bottom action fit inside the Windows window")
	review._width.value = 32
	review._height.value = 32
	review._colors.value = 8
	review._crop.button_pressed = true
	review._prepare()
	await _wait(func() -> bool: return review._worker == null)
	await _capture("04-returned-animation")
	_check(review._ready_project != null and requests.size() == count, "Shared crop and palette produce a smaller editable sprite locally")
	if not review._ready_project:
		return
	review._toggle()
	await _wait(func() -> bool: return review._seek.value > 0)
	review._toggle()
	review.confirmed.emit()
	await process_frame
	await process_frame
	var project: Motion = work.view.project
	_check(project.dimensions == Vector2i(32, 32) and project.sequence().frames.size() == 4 and project.sequence().plays == 3 and project.sequence().direction == "Side", "Editor keeps actual returned count, loop count, finished dimensions and direction")
	if project.sequence().frames.size() != 4:
		return
	for index in 4:
		_check(project.sequence().frames[index].ms == DELAYS[index], "Local size and palette changes preserve timing")
	work.edit_frame()
	studio.document.add_layer()
	work.keep_frame()
	var editable := folder.path_join("signal-lantern.pixelmotion")
	work._save_to(editable)
	var reopened := Motion.load_file(editable)
	_check(reopened.has("project") and reopened.project.frame().art.layers.size() == 2 and reopened.project.sequence().plays == 3, "The imported animation reopens with individually editable layers and preserved looping")
	var output := folder.path_join("signal-lantern.png")
	_check(Files.save_animated(output, project.dimensions, Files.jobs(project, false, [], false), true).is_empty() and FileAccess.file_exists(output), "Export the imported animation as timed PNG")
	_check(requests.size() == count and view.store.calls.size() == ledger_count, "Local work and history recovery do not add online requests")
	await _capture("05-editable-timeline")


func _reply(endpoint: String, body: PackedByteArray) -> Dictionary:
	var data: Dictionary = JSON.parse_string(body.get_string_from_utf8())
	requests.append({"endpoint": endpoint, "data": data})
	var is_gif: bool = data.output_format == "gif"
	if is_gif and reject_gif:
		return {"code": HTTPRequest.RESULT_SUCCESS, "http": 403, "body": "{}".to_utf8_buffer()}
	var image := _cutout()
	if requests.size() > 1:
		image.fill_rect(Rect2i(63, 67, 8, 8), Color("#e3bc6e"))
	var bytes := fixture if is_gif else image.save_png_to_buffer()
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({
		"data": [{"b64_json": Marshalls.raw_to_base64(bytes)}],
		"usage": {"input_tokens_details": {"text_tokens": 140, "image_tokens": 1100 if endpoint == "edits" else 0}, "output_tokens": 880},
	}).to_utf8_buffer()}


func _cutout() -> Image:
	var image := Artwork.blank(Vector2i(96, 104))
	image.fill_rect(Rect2i(31, 13, 29, 20), Color("#ce9f83"))
	image.fill_rect(Rect2i(31, 13, 29, 7), Color("#544958"))
	image.fill_rect(Rect2i(42, 23, 3, 2), Color("#34283d"))
	image.fill_rect(Rect2i(34, 33, 28, 37), Color("#426a75"))
	image.fill_rect(Rect2i(36, 56, 22, 4), Color("#c3a068"))
	image.fill_rect(Rect2i(22, 40, 11, 26), Color("#5f7a83"))
	image.fill_rect(Rect2i(63, 40, 11, 26), Color("#7996a5"))
	image.fill_rect(Rect2i(36, 70, 10, 23), Color("#605777"))
	image.fill_rect(Rect2i(54, 70, 10, 23), Color("#77668e"))
	return image


func _approve() -> void:
	var view = studio._assisted
	var before := requests.size()
	view._confirm_request()
	await process_frame
	var dialog := _find_window("Review your OpenAI request")
	_check(dialog != null and requests.size() == before, "An explicit review precedes every online request")
	if dialog:
		dialog.confirmed.emit()
	await _wait(func() -> bool: return view.active.is_empty() and view._work == null)


func _apply_piece(piece: Piece) -> void:
	if not piece:
		return
	await _wait(func() -> bool: return piece.picture != null and piece._worker == null)
	piece._review_apply()
	await process_frame
	var confirm := _find_window("Apply this change?")
	if confirm:
		confirm.confirmed.emit()
	await process_frame


func _mark(preview: Control, region: Rect2i) -> void:
	var area: Rect2 = preview._picture_area()
	var scale: Vector2 = area.size / Vector2(preview._dimensions)
	var local := [area.position + (Vector2(region.position) + Vector2(0.5, 0.5)) * scale, area.position + (Vector2(region.end) - Vector2(0.5, 0.5)) * scale]
	for index in 2:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = index == 0
		event.position = local[index]
		preview._gui_input(event)


func _find_piece() -> Piece:
	for child in studio.get_children():
		if child is Piece and child.visible and not child.is_queued_for_deletion():
			return child
	return null


func _find_window(heading: String) -> AcceptDialog:
	var nodes: Array[Node] = [studio]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is AcceptDialog and node.title == heading and node.visible and not node.is_queued_for_deletion():
			return node
		nodes.append_array(node.get_children())
	return null


func _wait(ready: Callable) -> void:
	var deadline := Time.get_ticks_msec() + 17000
	while not ready.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(ready.call(), "Background work finishes")


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.92) == OK, "Capture actual desktop stage")


func _hash(data: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(data)
	return hashing.finish().hex_encode()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)
	else:
		print("PASS ", what)
