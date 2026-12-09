extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Project = preload("res://src/animation_project.gd")
const Files = preload("res://src/animation_files.gd")
const Render = preload("res://src/animation_render.gd")
const Plan = preload("res://src/movement_plan.gd")
const Finish = preload("res://src/sprite_finishing.gd")
const Sprite = preload("res://src/animated_sprite.gd")
const Export = preload("res://src/library_export.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Task = preload("res://src/library_task.gd")
const SIZE := Vector2i(256, 512)
const SYNTHETIC_KEY := "fixture-only-v16-no-network"

var studio: Control
var folder: String
var fixtures: String
var front: Image
var left: Image
var path: String
var master_hash: String
var wire: Array[Dictionary] = []
var checks := 0
var failures := 0
var started: int


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback := "") -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find(name)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback


func _check(ok: bool, message: String) -> bool:
	checks += 1
	failures += int(not ok)
	print(("PASS " if ok else "FAIL ") + message)
	return ok


func _run() -> void:
	started = Time.get_ticks_msec()
	folder = _arg("--receipt", ProjectSettings.globalize_path("res://build/v16-%d" % Time.get_ticks_usec()))
	fixtures = _arg("--fixtures", "res://tests/fixtures/v16")
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	front = Artwork.decode_png(FileAccess.get_file_as_bytes(fixtures.path_join("front.png")))
	left = Artwork.decode_png(FileAccess.get_file_as_bytes(fixtures.path_join("left.png")))
	if not _check(front != null and left != null and front.get_used_rect().size == Vector2i(160, 420) and left.get_used_rect().size == Vector2i(82, 420), "Synthetic front and left have independent silhouettes and the expected visible size"):
		quit(1)
		return
	await _start()
	if await _character() and await _directional() and await _walks():
		await _timeline()
		await _requests()
		_exports()
		_capacity()
		await _restart()
	_cleanup()
	var summary := "V1.6 continuity: %d checks, %d failures; elapsed %.2f s; Godot peak %.1f MiB." % [checks, failures, (Time.get_ticks_msec() - started) / 1000.0, OS.get_static_memory_peak_usage() / 1048576.0]
	print(summary)
	var receipt := FileAccess.open(folder.path_join("receipt.txt"), FileAccess.WRITE)
	receipt.store_line(summary)
	receipt.close()
	if studio:
		studio.queue_free()
	await process_frame
	quit(int(failures > 0))


func _start() -> void:
	studio = load("res://src/studio.gd").new()
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio.personal_folder = folder.path_join("profile")
	root.add_child(studio)
	await process_frame
	studio._assisted.cloud.simulated_transport = _transport
	studio._assisted.cloud.connect_key(SYNTHETIC_KEY)
	studio._assisted.store.set_allowance(25000000)


func _character() -> bool:
	var drawing := Artwork.new(SIZE)
	drawing.title = "Juniper Courier"
	drawing.layers[0] = Artwork.make_layer("Courier colors", front)
	drawing.layers.append(Artwork.make_layer("Details to edit later", Artwork.blank(SIZE)))
	drawing.preparation = {"standing_height": 420, "standing_width": 160, "center": 128, "ground": 460, "origin": [128, 460],
		"view": "Front", "style": "Detailed original pixel art with crisp material shading",
		"asymmetry": "Dark wristband on anatomical right wrist only",
		"identity": "Juniper courier in a beige shirt, brown pants, and brown boots", "display": "64 by 128 in game",
		"align": true, "trim": true, "pixel_art": true}
	var master_path := folder.path_join("Juniper layered source.pixelstudio")
	_check(drawing.save_project(master_path) == OK, "Layered starting artwork and preparation are saved together")
	master_hash = FileAccess.get_sha256(master_path)
	studio._open_saved_path(master_path)
	await process_frame
	studio._show_workspace("Character Production")
	var ui = studio._character_production
	_button(ui, "New character project").pressed.emit()
	await process_frame
	_dialog("New character project").confirmed.emit()
	await process_frame
	await _capture("01-character-settings")
	var settings := _dialog("Character project settings")
	settings.find_child("CharacterProductionName", true, false).text = "Juniper Courier"
	settings.confirmed.emit()
	await process_frame
	var project: Project = studio._animation.view.project
	if not _check(project != null and studio._workspace == "Character Production", "New character stays in Character Production"):
		return false
	_check(project.movement_indices().is_empty() and ui._list.item_count == 0, "No blank movement appears before any movement is created")
	_check(project.dimensions == SIZE and project.directions == ["Front", "Right", "Back", "Left"] and project.preparation.standing_height == 420 and project.guides.origin == [128, 460], "Four directions and measured geometry carry forward")
	_check(project.character_name == "Juniper Courier" and project.name != project.character_name and project.master_picture().get_data() == front.get_data(), "Project and character names are distinct and master is exact")
	path = folder.path_join("Juniper production.pixelmotion")
	studio._animation._save_to(path, Callable())
	studio._animation.open_file(path, "Character Production")
	await process_frame
	project = studio._animation.view.project
	_check(project.movement_indices().is_empty() and ui._list.item_count == 0 and project.preparation.view == "Front", "Reference-only project reopens without a visible movement")
	ui._open_master(false)
	await process_frame
	_check(studio.document.layers.size() == 2 and studio.document.path.is_empty() and studio.document.protected_path == master_path, "Open master copy retains editable layers and protects the original path")
	_check(FileAccess.get_sha256(master_path) == master_hash, "The source file is byte-identical")
	studio._show_workspace("Character Production")
	return true


func _directional() -> bool:
	var project: Project = studio._animation.view.project
	var ui = studio._character_production
	ui._direction.select(3)
	ui._direction.item_selected.emit(3)
	await _capture("02-left-before-movements")
	var button := _button(ui, "Create a Left reference with AI")
	if not _check(button != null, "Left-view creation is available before any left-facing movement"):
		return false
	button.pressed.emit()
	await process_frame
	var assist = studio._assisted
	var still: Dictionary = assist._job()
	_check(not still.has("format") and still.direction == "Left" and still.images[0].get_data() == front.get_data(), "Directional request is one still from the approved front")
	_check(still.prompt.contains("facing Left") and still.prompt.contains("anatomical right wrist only") and still.prompt.contains("Leave hidden features out"), "Directional instructions preserve the asymmetric detail and chosen view")
	if not await _send(true):
		return false
	_check(wire[-1].output_format != "gif" and wire[-1].prompt == still.prompt, "The actual still payload matches the reviewed instructions")
	assist._finish_picture.pressed.emit()
	await process_frame
	var finish = _dialog("Finish the Left reference")
	if not _check(finish != null and finish._character_height.value == 420 and finish._ground.value == 460 and finish._scale.selected == 4, "Directional finishing inherits standing height and guides"):
		return false
	if not await _wait_until(func() -> bool: return finish._ready_project != null):
		return false
	await _capture("04-finish-left-reference")
	finish._approve_reference.pressed.emit()
	await process_frame
	await process_frame
	var picker := _dialog("Save the editable directional reference") as FileDialog
	if not _check(picker != null, "Approving a directional result offers its own editable file"):
		return false
	var left_path := folder.path_join("Juniper Left.pixelstudio")
	picker.file_selected.emit(left_path)
	await process_frame
	_check(project.directional_masters.has("Left") and project.master_picture().get_data() == front.get_data(), "Approving Left leaves the primary snapshot intact")
	_check(project.master_picture("Left").get_used_rect().size == Vector2i(82, 420) and Artwork.load_project(left_path).document.preparation.view == "Left", "Left stays full height, retains its own width, and saves preparation")
	studio._animation._save_to(path, Callable())
	studio._animation.open_file(path, "Character Production")
	await process_frame
	project = studio._animation.view.project
	return _check(project.directional_masters.has("Left") and project.movement_indices().is_empty(), "Both approved stills survive reopen before the first movement")


func _walks() -> bool:
	var work = studio._animation
	var project: Project = work.view.project
	var assist = studio._assisted
	work._create_movement("Front")
	assist._creation.ideas.item_selected.emit(Plan.IDEAS.find("Walking"))
	assist._creation.count.value = 8
	assist._creation.delay.value = 130
	assist._creation.stages.text = Plan.stages(2, 8) + "\nKeep the camera fixed."
	assist._prompt.text = "An eight-picture walk in place."
	if not await _send():
		return false
	_check(wire[-1].output_format == "gif" and wire[-1].prompt.contains("Create 8 ordered") and wire[-1].prompt.contains("130"), "Actual front GIF payload retains the eight phases and timing")
	if not await _finish_movement():
		return false
	if not _check(project.movement_indices().size() == 1 and project.sequence().frames.size() == 8, "Accepting the first front walk replaces the internal empty slot"):
		return false
	var ui = studio._character_production
	assist.prompt_override = "An unrelated exact override."
	var matrix := _button(ui._matrix, "Create", "Walking · Left")
	if not _check(matrix != null, "The movement overview exposes the missing Left walk"):
		return false
	matrix.pressed.emit()
	var next: Dictionary = assist._job()
	_check(next.direction == "Left" and next.images[0].get_data() == project.master_picture("Left").get_data(), "Missing Left walk uses the approved independent Left standing picture")
	_check(next.frame_count == 8 and next.frame_duration_ms == 130 and next.stage_plan.ends_with("Keep the camera fixed.") and next.movement_settings.preset == "Walking", "Requested timing, preset and ordered stages inherit from the front walk")
	_check(not next.prompt.contains("An unrelated exact override"), "The previous movement's override is cleared")
	if not await _send() or not await _finish_movement():
		return false
	_check(project.movement_indices().size() == 2 and project.sequences[0].direction == "Front" and project.sequences[1].direction == "Left", "Both movements are independent in the same character project")
	await _capture("05-two-approved-directions")
	return true


func _finish_movement() -> bool:
	studio._assisted._review_gif()
	if not await _wait_until(func() -> bool: return _dialog("Preview and finish the animation") != null):
		return false
	var dialog = _dialog("Preview and finish the animation")
	if not await _wait_until(func() -> bool: return dialog._ready_project != null):
		return false
	_check(dialog._ground.value == 460 and dialog._scale.selected == 1 and dialog._append.button_pressed, "Walk finishing matches reference height and uses the common ground and project")
	if not _check(not dialog.get_ok_button().disabled, "The common fit keeps the full sprite without accepting clipping"):
		return false
	dialog.confirmed.emit()
	await process_frame
	await process_frame
	return true


func _timeline() -> void:
	var work = studio._animation
	var view = work.view
	var project: Project = view.project
	var ui = studio._character_production
	_check(ui._list.item_count == 2, "Character Production refreshes immediately when each movement is accepted")
	var initial_id: String = project.sequence().id
	_check(work._change(project.add_sequence("Training copy", "Left", "", true)) and ui._list.item_count == 3, "Duplicate refreshes the list without leaving Character Production")
	_check(work._change(project.describe_sequence("Practice", "Left", "")) and ui._list.get_item_text(2).begins_with("Practice"), "Renaming refreshes the selected action and display")
	_check(work._change(project.delete_sequence()) and ui._list.item_count == 2, "Removal refreshes the same workspace")
	project.select_sequence(1)
	studio._show_workspace("Animation Studio")
	view.changed()
	var sizes := view.find_child("AnimationThumbnailSize", true, false) as OptionButton
	await _wait_until(func() -> bool: return view._thumbs.size() == 8)
	var first: int = view._thumbs[0].get_height()
	for index in [2, 0, 2, 1, 2]:
		sizes.select(index)
		sizes.item_selected.emit(index)
		var thumbnail: TextureRect = view._frame_buttons[0].find_child("FrameThumbnail", true, false)
		_check(thumbnail != null and thumbnail.texture != null, "Changing thumbnail size never drops existing artwork")
	await _wait_until(func() -> bool: return view._thumb_sides.get(0) == 111)
	_check(view._thumbs[0].get_height() > first and project.sequence().id == initial_id, "Larger thumbnails use higher-resolution rendering and keep the movement")
	view.selected.assign([1, 3])
	var original_ids: Array = project.sequence().frames.map(func(item: Dictionary) -> String: return item.id)
	var data := {"sequence": project.sequence().id, "revision": project.revision, "indices": view.selected.duplicate()}
	view._drop_frames(Vector2.ZERO, data, view._frame_buttons[6], 6)
	_check(view.selected.size() == 2, "A grouped drag retains both moved pictures selected")
	_check(project.sequence().frames.map(func(item: Dictionary) -> String: return item.id) != original_ids, "Grouped ordering changes positions while retaining identities")
	work.action("undo")
	_check(project.sequence().frames.map(func(item: Dictionary) -> String: return item.id) == original_ids, "Undo restores the ordered picture identities")
	work.action("redo")
	work.action("undo")
	view._select_click(1)
	var single := {"sequence": project.sequence().id, "revision": project.revision, "indices": view.selected.duplicate()}
	view._drop_frames(Vector2.ZERO, single, view._frame_buttons[5], 5)
	_check(view.selected.size() == 1 and project.sequence().frames[view.selected[0]].id == original_ids[1], "A single drag moves the selected picture and preserves its identity")
	work.action("undo")
	view.go(1)
	var neighbor := Render.picture(project.sequence(), 0, SIZE).get_data()
	var old := Render.picture(project.sequence(), 1, SIZE).get_data()
	if _check(work.edit_frame(), "A timeline picture opens in the normal drawing editor"):
		work.draft.begin_pixels()
		work.draft.paint_line(Vector2i(128, 164), Vector2i(128, 164), Color.MAGENTA)
		work.draft.finish_pixels()
		work.keep_frame()
		_check(Render.picture(project.sequence(), 1, SIZE).get_data() != old and Render.picture(project.sequence(), 0, SIZE).get_data() == neighbor, "Local picture repair changes only its selected picture")
		work.action("undo")
	var inspected_id: String = project.sequence().frames[2].id
	view.selected.assign([2])
	work.action("disable_frames")
	_check(project.sequence().frames[2].id == inspected_id and not project.sequence().frames[2].enabled and Files.jobs(project, false, [], false).size() == 7, "Disabled picture stays in the editable timeline and drops out of finished playback/export")
	work.action("play_all")
	_check(view._include_disabled, "Complete-sequence inspection is explicit")
	if view.playing:
		view.toggle_play()
	view.selected.assign([2])
	work.action("enable_frames")
	_check(Project.active_indices(project.sequence().frames).size() == 8, "Re-enabling restores the picture to playback")
	view.selected.assign([2])
	work.action("disable_frames")
	project.set_play_count(3)
	project.set_duration([0], 175)
	view.changed()
	await _wait_until(func() -> bool: return view._thumbs.size() == 8)
	await _capture("06-large-thumbnails-disabled-frame")
	studio._animation._save_to(path, Callable())
	studio._animation.open_file(path, "Character Production")
	await process_frame
	project = work.view.project
	_check(project.sequence().frames[2].id == inspected_id and not project.sequence().frames[2].enabled and project.sequence().frames[0].ms == 175 and project.sequence().plays == 3, "Reopen retains the disabled art, timing, IDs and finite playback")


func _requests() -> void:
	var project: Project = studio._animation.view.project
	var assist = studio._assisted
	var work = studio._animation
	work._create_movement("Left", "Walking")
	assist.prompt_override = "Exact user instructions including a final line.\n"
	assist._override_context = assist._instruction_context()
	var checkpoint := wire.size()
	assist._creation.direction.text = "Back"
	assist._confirm_request()
	await process_frame
	_check(_dialog("Full artwork instructions") != null and wire.size() == checkpoint, "Changing a direction requires reviewing the full edited instructions again")
	var instructions := _dialog("Full artwork instructions")
	if instructions:
		instructions.canceled.emit()
	assist._end_animation_request()
	_check(assist.prompt_override.is_empty() and not assist._job().has("format"), "Switching from GIF to still clears movement-specific override")
	work._create_movement("Left", "Walking")
	assist._creation.count.value = 16
	_check(assist._creation.delay.value == 70, "Keeping total time increases pictures and revises per-picture time with rounding")
	var history: Dictionary = assist.store.results.filter(func(entry: Dictionary) -> bool: return entry.has("gif"))[0]
	assist._reject_result()
	assist._restore_result(history)
	await _wait_until(func() -> bool: return assist._work == null)
	_check(not assist.animation_result.is_empty() and assist.result_job.history_id == history.id and wire.size() == checkpoint, "Rejected GIF reopens locally from History without sending another request")
	_check(assist.result_job.instructions == wire[-1].prompt, "History retains the submitted instructions exactly")
	var before: PackedByteArray = project.master.png
	_check(project.remove_directional_reference("Left") and project.movement_indices().size() == 2 and project.master.png == before, "Removing a directional reference leaves both walks and the primary master intact")
	project.undo()


func _exports() -> void:
	var project: Project = studio._animation.view.project
	var catalog := Catalog.new(folder.path_join("export-index"))
	catalog.register(path)
	var row: Dictionary = catalog.items.values()[0]
	for name in ["godot", "phaser", "atlas", "website", "frames", "include", "once"]:
		var mode: String = "frames" if name == "frames" else "game"
		var profile: String = name if name in ["godot", "phaser", "atlas", "website"] else "game"
		var destination := folder.path_join("exports").path_join(name)
		var plan := Export.plan([row], destination, {"profile": profile, "action": mode, "direction": "Left", "include_disabled": name == "include", "playback": "once" if name == "once" else "authored"}, [path])
		if not _check(not plan.jobs.is_empty() and plan.jobs[0].count == (8 if name == "include" else 7), "Preview counts agree with picture selection for " + name):
			continue
		var built := Export.write(plan, Task.new())
		_check(not built.has("error") and built.get("finished", built.get("written", 1)) != 0, "Writes " + name + " output")
		var job: Dictionary = plan.jobs[0]
		if job.kind != "sheet":
			continue
		var companion := destination.path_join(job.base) + ".frames.json"
		var manifest := Files.read_companion(companion)
		_check(manifest.frames.size() == job.count and manifest.frames[0].duration_ms == 175 and manifest.frames[0].plays == (1 if name == "once" else 3) and Vector2i(int(manifest.origin[0]), int(manifest.origin[1])) == Vector2i(128, 460), "Sheet timing, playback and origin agree for " + name)
		_check(manifest.frames[2].enabled == (name != "include") and manifest.frames[2].frame == (3 if name == "include" else 4), "Sheet preserves original picture number and enabled state for " + name)
		if name == "godot":
			var helper := GDScript.new()
			helper.source_code = FileAccess.get_file_as_string(_arg("--godot-helper", "res://tools/godot_artwork_import.gd.txt"))
			if _check(helper.reload() == OK, "Independent Godot consumer loads"):
				var sprite: Dictionary = helper.sprite_frames(companion)
				_check(sprite.movements[0].plays == 3 and sprite.frames.get_frame_count(sprite.movements[0].key) == 7 and sprite.frames.get_frame_duration(sprite.movements[0].key, 0) == 175.0, "Godot decodes exact picture count, duration and authored play count")
	_check(project.sequence().plays == 3 and project.sequence().frames.size() == 8, "Export overrides preserve editable movement state")


func _capacity() -> void:
	var start := Time.get_ticks_msec()
	var original: Project = studio._animation.view.project
	var project: Project = original.variation()
	while project.sequences.size() < Project.MAX_SEQUENCES:
		if not project.add_sequence("Size test %02d" % project.sequences.size(), "Left", "", true):
			break
	var test_path := folder.path_join("Capacity test.pixelmotion")
	var saved := project.save(test_path)
	var reopened := Project.load_file(test_path)
	_check(saved == OK and reopened.has("project") and reopened.project.sequences.size() == 24 and Files.jobs(reopened.project, true, [], false, true).size() == 192,
		"Existing 24-movement and 192-picture case saves and reopens with compressed artwork reuse")
	_check(not project.add_sequence("Above the verified limit", "Left", "", true), "A 25th movement leaves the project intact")
	print("CAPACITY 24 movements / 192 stored pictures; %d B file; %d B compressed art. Save and reopen scenario %d ms." %
		[FileAccess.get_file_as_bytes(test_path).size(), project.resident_bytes(), Time.get_ticks_msec() - start])


func _restart() -> void:
	studio._show_workspace("Character Production")
	var work = studio._animation
	var project: Project = work.view.project
	var assist = studio._assisted
	var original_profile: Dictionary = studio._artwork_locations()
	_check(original_profile.profile == "Isolated testing" and original_profile.artwork == studio.personal_folder.path_join("Artwork") and original_profile.saved == folder, "Profile, Artwork and project folders are separately reported")
	_check(assist._vault.keep(SYNTHETIC_KEY), "Windows protection saves only the synthetic test credential")
	assist.store.set_allowance(17000000)
	var count: int = assist.store.results.size()
	var usage: int = assist.store.monthly_estimate("openai")
	assist.provider_preferences.set_value("prompt", "custom", "One legacy local template.")
	assist.save_providers()
	work._save_to(path, Callable())
	studio.queue_free()
	await process_frame
	await _start()
	assist = studio._assisted
	_check(assist._vault.restore() == SYNTHETIC_KEY and assist.store.results.size() == count and assist.store.monthly_estimate("openai") == usage, "Protected test credential, History, and spending records survive a restart")
	_check(studio._recent.any(func(entry: Dictionary) -> bool: return entry.path == path), "Recent artwork survives a restart")
	assist._open_instruction_tools()
	await process_frame
	var edit := _dialog("Full artwork instructions")
	if edit:
		_button(edit, "Saved templates").pressed.emit()
		await process_frame
		_check(assist.provider_preferences.get_value("prompt", "templates", [])[0].text == "One legacy local template.", "The V1.5 single saved prompt migrates to the local named library")
		var library := _dialog("Saved artwork instruction templates")
		await _capture("07-local-instruction-library")
		if library:
			library.confirmed.emit()
		edit.canceled.emit()
	studio._animation.open_file(path, "Character Production")
	project = studio._animation.view.project
	_check(project.directional_masters.has("Left") and project.preparation.standing_height == 420 and project.movement_indices().size() == 2, "Version 1 project container preserves the new preparation, refs and movements")


func _cleanup() -> void:
	var opaque := Artwork.decode_png(FileAccess.get_file_as_bytes(fixtures.path_join("near-white.png")))
	var other := Artwork.decode_png(FileAccess.get_file_as_bytes(fixtures.path_join("near-white-next.png")))
	var opts := {"background_method": 1, "background": Color(0.96, 0.96, 0.96), "tolerance": 0.11, "fringe": 2, "remove_specks": 1,
		"crop": true, "ignore_noise": true, "scale_mode": 3, "protected_color": Color.html("fff1da")}
	var clean := Finish.clean(opaque, opts)
	_check(clean.get_pixel(0, 0).a == 0 and clean.get_pixel(230, 300).a == 0 and opaque.get_pixel(0, 0).a == 1, "Edge cleanup removes matching background and preserves the original and existing transparency")
	_check(clean.get_pixel(110, 82).a == 1 and clean.get_pixel(11, 7).a == 0, "Protected eye color remains while an isolated dot is removed")
	var light := Finish.clean(opaque, opts.merged({"tolerance": 0.0, "fringe": 0, "remove_specks": 0}, true))
	_check(light.get_pixel(0, 0).a == 1, "Exact color leaves a mismatched gradient rather than widening cleanup automatically")
	var prepared := Sprite.prepare({"frames": [{"image": opaque, "ms": 130}, {"image": other, "ms": 110}], "size": SIZE, "plays": 1}, SIZE, opts)
	_check(prepared.has("frames") and prepared.cleanup_sample > 0.10 and prepared.frames.size() == 2, "Varying backgrounds use a common crop and provide measured cleanup feedback")
	clean.save_png(folder.path_join("cleaned-fixture.png"))


func _transport(_endpoint: String, bytes: PackedByteArray) -> Dictionary:
	var request: Dictionary = JSON.parse_string(bytes.get_string_from_utf8())
	wire.append(request)
	var side: bool = str(request.prompt).to_lower().contains("left view") or str(request.prompt).to_lower().contains("left edge") or str(request.prompt).contains("left-facing")
	var returned := FileAccess.get_file_as_bytes(fixtures.path_join("left-walk.gif" if side else "front-walk.gif")) if request.output_format == "gif" else left.save_png_to_buffer()
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(returned)}],
		"usage": {"input_tokens_details": {"text_tokens": 140, "image_tokens": 1100}, "output_tokens": 880}}).to_utf8_buffer()}


func _send(capture := false) -> bool:
	var assist = studio._assisted
	var previous := wire.size()
	assist._confirm_request()
	await process_frame
	var approval := _dialog("Review your OpenAI request")
	if not _check(approval != null and wire.size() == previous, "Nothing is sent before the online approval dialog"):
		return false
	if capture:
		await _capture("03-reviewed-directional-request")
		_button(approval, "Read all instructions").pressed.emit()
		await process_frame
		var full := _dialog("Complete request instructions")
		if _check(full != null, "The full exact instructions open on top of the approval dialog"):
			await _capture("03b-full-request-instructions")
			full.confirmed.emit()
			await process_frame
	approval.confirmed.emit()
	if not await _wait_until(func() -> bool: return wire.size() == previous + 1 and assist.active.is_empty() and assist._work == null):
		return false
	return _check(assist.result != null or not assist.animation_result.is_empty(), "The test transport returns archived artwork without a network request")


func _wait_until(ready: Callable) -> bool:
	var end := Time.get_ticks_msec() + 16000
	while not ready.call() and Time.get_ticks_msec() < end:
		await create_timer(0.025).timeout
	return _check(ready.call(), "Background work or dialog becomes ready")


func _button(container: Node, title: String, tip := "") -> Button:
	var todo: Array[Node] = [container]
	while not todo.is_empty():
		var item: Node = todo.pop_back()
		if item is Button and item.text == title and (tip.is_empty() or item.tooltip_text == tip):
			return item
		todo.append_array(item.get_children())
	return null


func _dialog(title: String) -> Window:
	var todo: Array[Node] = [studio]
	while not todo.is_empty():
		var item: Node = todo.pop_back()
		if item is Window and item.visible and not item.is_queued_for_deletion() and item.title.contains(title):
			return item
		todo.append_array(item.get_children())
	return null


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_jpg(folder.path_join(name + ".jpg"), 0.90) == OK, "Capture rendered Windows workflow " + name)
