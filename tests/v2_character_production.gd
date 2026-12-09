extends SceneTree

const Project = preload("res://src/animation_project.gd")
const Artwork = preload("res://src/artwork.gd")
const AnimationArt = preload("res://src/animation_art.gd")
const Files = preload("res://src/animation_files.gd")
const Plan = preload("res://src/movement_plan.gd")
const Cloud = preload("res://src/web_image_provider.gd")
const Comfy = preload("res://src/comfy_image_provider.gd")
const Workflow = preload("res://src/animation_workflow.gd")
const Render = preload("res://src/animation_render.gd")
const Catalog = preload("res://src/library_catalog.gd")
const OpenAI = preload("res://src/openai_image_provider.gd")
const Finishing = preload("res://src/sprite_finishing.gd")
const Animated = preload("res://src/animated_sprite.gd")

var studio: Control
var profile := ""
var checks := 0
var failures := 0
var bytes := PackedByteArray()
var states := {}
var wire: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback := "") -> String:
	var args := OS.get_cmdline_user_args()
	var at := args.find(name)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else fallback


func _run() -> void:
	profile = _arg("--receipt", ProjectSettings.globalize_path("res://build/v15-tests-%d" % Time.get_ticks_usec()))
	DirAccess.make_dir_recursive_absolute(profile)
	studio = load("res://src/studio.gd").new()
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio.personal_folder = profile.path_join("profile")
	root.add_child(studio)
	await process_frame
	var image := Artwork.decode_png(FileAccess.get_file_as_bytes(_arg("--fixtures", "res://tests/fixtures/v14").path_join("approved-courier.png")))
	if not image:
		_check(false, "The original courier reference fixture is available")
		quit(1)
		return
	bytes = image.save_png_to_buffer()
	_prompts(image)
	await _project(image)
	await _providers(image)
	_cleanup()
	await _restart()
	var result := "V1.5 production: %d checks, %d failures. Godot tracked peak %.1f MiB." % [checks, failures, OS.get_static_memory_peak_usage() / 1048576.0]
	print(result)
	var file := FileAccess.open(profile.path_join("receipt.txt"), FileAccess.WRITE)
	file.store_line(result)
	studio.queue_free()
	await process_frame
	quit(int(failures != 0))


func _check(ok: bool, title: String) -> void:
	checks += 1
	failures += int(not ok)
	print(("PASS " if ok else "FAIL ") + title)


func _prompts(image: Image) -> void:
	var assist = studio._assisted
	studio._open_ai_animation()
	assist.set_source(image, "Approved courier")
	assist._creation.reference_direction.text = "Front"
	assist._creation.style.select(2)
	for index in Plan.IDEAS.size():
		assist._creation.ideas.select(index)
		assist._creation.ideas.item_selected.emit(index)
		assist._prompt.text = "Animate this courier."
		var request: Dictionary = assist._job()
		var wire_body: Dictionary = JSON.parse_string(OpenAI._make_request(request).body.get_string_from_utf8())
		var expected: String = Plan.Data.TEMPLATES[index].instruction
		expected = expected.replace("{starting_direction}", "the Front view").replace("{ending_direction}", "the chosen ending view")
		_check(wire_body.prompt.contains(expected), "Resolved default reaches assembled provider request for " + Plan.IDEAS[index])
	assist._creation.ideas.item_selected.emit(2)
	assist._creation.direction.text = "Right"
	assist._creation.count.value = 4
	var right: Dictionary = assist._job()
	_check(right.prompt.contains("right edge") and not right.prompt.contains("Palette, Outlines, Shading, Viewing direction") and not right.prompt.contains("flying"), "Side-view walk drops conflicting reference view and irrelevant actions")
	_check(right.prompt.contains("Left foot") and right.prompt.contains("Right foot") and right.prompt.contains("Create 4 ordered"), "A shorter walk still includes both steps and its actual count")
	assist._creation.ideas.item_selected.emit(Plan.IDEAS.find("Turning"))
	_check(assist._job().prompt.contains("Start in the Front view.") and not assist._job().prompt.contains("constant framing, scale and viewpoint"), "Turning keeps the camera fixed while the subject changes view")
	assist._creation.ideas.item_selected.emit(Plan.IDEAS.find("Jumping"))
	var jump: String = assist._job().prompt
	_check(jump.contains("deliberate vertical movement") and not jump.contains("keep the subject aligned within the drawing"), "Jump uses deliberate vertical motion")
	assist._creation.style.select(5)
	assist._clear_pictures()
	var original: String = assist._job().prompt
	_check(original.contains("Create a consistent original subject") and not original.contains("pixel clusters"), "Painted original avoids reference and pixel-art wording")
	assist.prompt_override = "Keep this edit verbatim."
	assist._creation.direction.text = "Back"
	_check(assist._job().prompt == "Keep this edit verbatim.", "Later settings keep explicitly edited instructions")
	assist.prompt_override = ""


func _project(image: Image) -> void:
	var draw := Artwork.new(image.get_size())
	draw.layers[0] = Artwork.make_layer("Courier", image)
	var art: AnimationArt = AnimationArt.capture(draw).art
	var project := Project.new(image.get_size(), art)
	var initial := Time.get_ticks_msec()
	var source := Animated.decode_file(_arg("--fixtures", "res://tests/fixtures/v14").path_join("complete-walk.gif"))
	var prepared := Animated.prepare(source, image.get_size(), {"clear": true, "fringe": 2, "crop": true, "remove_specks": 1, "reference": image, "scale_mode": 1})
	print("MEASUREMENT Shared finishing of eight 512-square pictures %d ms" % (Time.get_ticks_msec() - initial))
	project.rename("Courier")
	project.describe_sequence("Walk", "Front", "Controlled fixture")
	project.set_directions(["Front", "Right"])
	project.set_master(image, "Courier")
	var side := image.duplicate()
	side.fill_rect(Rect2i(6, 60, 45, 5), Color.GOLD)
	project.set_master(side, "Courier right", "Right")
	project.set_guides(true, 114, Vector2i(32, 114), "")
	for i in 7:
		project.insert_frames([{"art": prepared.frames[i + 1].art if prepared.has("frames") else art, "ms": 100 + i * 10}], i + 1)
	var target: Array[int] = [6]
	var held: String = project.sequence().frames[6].id
	project.set_frames_enabled(target, false)
	_check(Files.jobs(project, false, [], false).size() == 7 and Files.jobs(project, false, [], false, true).size() == 8, "Disabled picture stays editable and is excluded by default")
	var every: Array[int] = []
	every.assign(range(8))
	_check(not project.set_frames_enabled(every, false), "A movement cannot lose its last enabled picture")
	var earlier: String = project.sequence().frames[1].id
	var timing: int = project.sequence().frames[1].ms
	var group: Array[int] = [1, 2]
	_check(project.reorder_frames(group, 8) and project.sequence().frames[6].id == earlier and project.sequence().frames[6].ms == timing, "Reordering a selected group preserves identity and timing")
	_check(project.undo() and project.sequence().frames[1].id == earlier and project.redo(), "Animation group reorder supports undo and redo")
	var production = studio._character_production
	studio._animation._show_project(project)
	studio._show_workspace("Character Production")
	_check(production._list.item_count == 1 and production._list.is_visible_in_tree(), "Character Production shows the actual editable movements")
	var view = studio._animation.view
	studio._show_workspace("Animation Studio")
	var moving: Array[int] = [6, 7]
	view.selected = moving
	var card: Button = view._frame_buttons[6]
	var drag := {"sequence": project.sequence().id, "revision": project.revision, "indices": moving}
	card.force_drag(drag, Label.new())
	var first: Button = view._frame_buttons[0]
	_check(view._frame_drag_over(Vector2.ZERO, drag, first), "Timeline drag indicates a valid insertion point")
	view._drop_frames(Vector2.ZERO, drag, first, 0)
	_check(project.sequence().frames[0].id == earlier, "Drag moves the actual selected group")
	view.toggle_play()
	_check(held not in view._play_frames.map(func(frame: Dictionary) -> String: return frame.id), "Playback uses only enabled pictures")
	view.toggle_play()
	await _capture("02-timeline")
	_check(project.expand_canvas(Vector2i(80, 128)) and project.guides.origin == [32, 114], "Common space expansion preserves origin")
	var resized := Project.scale_movements(project.snapshot(), 0.75)
	_check(resized.has("sequences") and project.accept_scale(resized) and project.dimensions == Vector2i(80, 128), "Common scale applies to editable pixels at the existing drawing dimensions")
	project.add_sequence("Idle", "Front", "Rest", true)
	project.set_duration([0], 200)
	project.add_sequence("Walk", "Right", "Side", true)
	project.set_duration([0], 130)
	var path := profile.path_join("Courier.pixelmotion")
	studio._animation._save_to(path)
	studio._show_workspace("Character Production")
	await _capture("01-character")
	var restored: Dictionary = Project.load_file(path)
	_check(restored.has("project") and restored.project.sequences.size() == 3 and restored.project.master_picture("Right").get_data() == side.get_data(), "Three movements and the approved directional artwork survive save and reopen")
	studio._show_workspace("Artwork Library")
	_check(studio._recent[0].path == path and not studio._library.catalog.identified(path).is_empty(), "Saved character is discoverable through Welcome and Artwork Library")
	studio._show_workspace("Animation Studio")
	var batch := Files.jobs(project, true, [], false)
	var layout := Files.layout(project.dimensions, batch.size(), {"columns": 6})
	_check(Files.save_sheet(profile.path_join("courier.png"), project.dimensions, batch, layout, false, project.guides).is_empty(), "A shared sprite sheet exports all enabled pictures and companion metadata")
	_check(Files.save_animated(profile.path_join("courier-side.png"), project.dimensions, Files.jobs(project, false, [], false), true).is_empty(), "The movement exports independently as animated PNG")
	studio._animation.action("game_preview")
	await process_frame
	_check(_window("Game artwork preview") != null, "Finished game artwork has a dedicated on-screen preview")
	var preview := _window("Game artwork preview")
	if preview:
		await _wait(func() -> bool: return preview._canvas._source != null)
		await _capture("03-game-preview")
		preview.confirmed.emit()
	await process_frame
	studio._animation._create_movement("Right", "Ready")
	_check(studio._assisted.pictures[0].get_data() == side.get_data() and studio._assisted.animation_preview.is_empty(), "Another movement displays the approved matching view and clears the previous result pane")
	var wide: Array[Rect2i] = [Rect2i(0, 0, 82, 104)]
	var small := Finishing.layout(wide[0], wide, Vector2i(64, 128), {"reference": image, "scale_mode": 1})
	var expanded := Finishing.layout(wide[0], wide, Vector2i(96, 128), {"reference": image, "scale_mode": 1})
	_check(small.limited and not expanded.limited and small.required.x > 64, "A wider side pose recommends added space before compromising the chosen scale")


func _providers(image: Image) -> void:
	var assist = studio._assisted
	assist._end_animation_request()
	assist._set_mode(0)
	assist._prompt.text = "Create a small lantern."
	assist.set_source(image, "Reference")
	for id in ["gemini", "stability", "flux"]:
		var service: Cloud
		for entry in assist._providers:
			if entry.provider_id == id:
				service = entry
		assist._select_offline_model(id)
		service.simulated_transport = _fake.bind(id)
		service.connect_key("fixture-" + id + "-credential")
		assist.store.set_provider_allowance(id, 400000)
		var job: Dictionary = assist._job()
		_check(service.ready_to_create() and not service.supports_animation and service.max_references > 0, "Independent credentials and capability controls for " + id)
		assist._confirm_request()
		await process_frame
		var review := _window("Review your ")
		_check(review != null and assist.active.is_empty(), "No " + id + " request before review")
		if review:
			review.confirmed.emit()
		await _wait(func() -> bool: return assist.active.is_empty() and assist._work == null)
		_check(assist.result != null and assist.result_job.provider == id and assist.result_job.simulated and not service.verified, "Receive and archive a labeled simulated " + id + " image")
		_check(assist.store.monthly_estimate("openai") == 0 and assist.store.monthly_estimate(id) > 0, "The request reserves only the " + id + " allowance")
	var masked: Dictionary = assist._job()
	masked.area = Rect2i(18, 20, 12, 15)
	var stability_wire := Cloud.make_request("stability", "Stable Image Core", 0, masked)
	_check(stability_wire.url.ends_with("/edit/inpaint") and stability_wire.body.hex_encode().contains("name=\"mask\"".to_utf8_buffer().hex_encode()), "A marked-area edit builds the Stability inpaint request")
	var stored: Dictionary = assist.store.results[0]
	var count: int = assist.store.calls.size()
	assist._select_offline_model("openai")
	assist._restore_result(stored)
	_check(assist.result_job.provider == "flux" and assist.store.calls.size() == count, "Switching providers and recovering paid artwork sends nothing")
	assist.manage_providers()
	await process_frame
	var manager := _window("Manage AI Providers")
	_check(manager != null and manager.position.y + manager.size.y <= root.size.y, "Provider manager fits the window")
	await _capture("04-provider-manager")
	if manager:
		manager.confirmed.emit()
	await process_frame
	_check(Comfy.valid_endpoint("http://127.0.0.1:8188") and not Comfy.valid_endpoint("http://example.com:8188") and not Comfy.valid_endpoint("https://name@example.com"), "ComfyUI requires local HTTP or remote HTTPS")
	var graph := {"1": {"class_type": "CLIPTextEncode", "inputs": {"text": "Prompt"}}, "2": {"class_type": "SaveImage", "inputs": {}}}
	_check(Comfy.validate_graph(graph, "1").is_empty() and not Comfy.validate_graph({"1": {"class_type": "Unknown", "inputs": {}}}, "1").is_empty(), "ComfyUI rejects unknown workflow nodes")
	var endpoint := _arg("--comfy")
	if not endpoint.is_empty():
		var comfy: Comfy = assist.comfy
		comfy.configure(endpoint, graph, "1")
		comfy.test_connection()
		await _wait(func() -> bool: return not comfy.busy)
		_check(comfy.verified, "ComfyUI performs a non-generating check over a real localhost HTTP connection")
		assist._select_offline_model("comfyui")
		assist._clear_pictures()
		assist._confirm_request()
		await _wait(func() -> bool: return assist.active.is_empty() and assist._work == null)
		_check(assist.result_job.provider == "comfyui" and assist.result.get_size() == Vector2i(64, 128), "ComfyUI submits, checks history, and retrieves an image through the localhost test server")
		assist._confirm_request()
		await _wait(func() -> bool: return not comfy.job_id.is_empty())
		assist._cancel()
		await _wait(func() -> bool: return assist.active.is_empty())
		_check(assist.result_job.provider == "comfyui", "Cancelling a queued ComfyUI request preserves the earlier artwork")


func _fake(phase: String, url: String, headers: PackedStringArray, _method: int, body: PackedByteArray, id: String) -> Dictionary:
	wire.append(id + " " + phase)
	if id == "gemini":
		var payload: Dictionary = JSON.parse_string(body.get_string_from_utf8())
		_check(payload.input.size() == 2 and "x-goog-api-key: fixture-gemini-credential" in headers, "Gemini authentication and reference data use the documented interaction request")
		return {"code": 200, "body": JSON.stringify({"steps": [{"type": "model_output", "content": [{"type": "image", "data": Marshalls.raw_to_base64(bytes)}]}]}).to_utf8_buffer()}
	if id == "stability":
		_check(url.ends_with("/control/structure") and "Authorization: Bearer fixture-stability-credential" in headers, "Stability reference request uses its own multipart route and credential")
		return {"code": 200, "body": bytes}
	if phase == "submit":
		var payload: Dictionary = JSON.parse_string(body.get_string_from_utf8())
		_check(payload.has("input_image") and "x-key: fixture-flux-credential" in headers, "FLUX submits the selected model with its own key and reference")
		return {"code": 200, "body": '{"polling_url":"https://api.us.bfl.ai/v1/get_result?id=fixture"}'.to_utf8_buffer()}
	if phase == "poll":
		return {"code": 200, "body": '{"status":"Ready","result":{"sample":"https://delivery.us.bfl.ai/sample.png"}}'.to_utf8_buffer()}
	_check(headers.is_empty() and url.begins_with("https://delivery."), "FLUX image downloads without sending the account credential")
	return {"code": 200, "body": bytes}


func _cleanup() -> void:
	var catalog := Catalog.new(profile.path_join("isolated-cleanup"))
	catalog.register(profile.path_join("Courier.pixelmotion"))
	var receipt := catalog.reset_index()
	_check(not receipt.is_empty() and FileAccess.file_exists(receipt) and catalog.items.is_empty() and FileAccess.file_exists(profile.path_join("Courier.pixelmotion")), "Clean index keeps a verified backup and leaves artwork on disk")


func _restart() -> void:
	studio.queue_free()
	await process_frame
	studio = load("res://src/studio.gd").new()
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio.personal_folder = profile.path_join("profile")
	root.add_child(studio)
	await process_frame
	_check(not studio._recent.is_empty(), "The saved character stays listed after reopening the studio")
	if not studio._recent.is_empty():
		studio._open_recent(studio._recent[0].path)
		await process_frame
		var reopened: Project = studio._animation.view.project
		_check(reopened != null and reopened.sequences.size() == 3, "Welcome reopens the character with all movements without a filesystem search")


func _window(fragment: String) -> AcceptDialog:
	var nodes: Array[Node] = [studio]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		if node is AcceptDialog and node.visible and not node.is_queued_for_deletion() and node.title.contains(fragment):
			return node
		nodes.append_array(node.get_children())
	return null


func _wait(ready: Callable) -> void:
	var end := Time.get_ticks_msec() + 10000
	while not ready.call() and Time.get_ticks_msec() < end:
		await create_timer(0.025).timeout
	_check(ready.call(), "Background work completed")


func _capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(profile.path_join(name + ".jpg"), 0.9)
