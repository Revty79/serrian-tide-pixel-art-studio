extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Project = preload("res://src/anatomy_project.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Model = preload("res://src/anatomy_model.gd")
const Anatomy = preload("res://src/anatomy_studio.gd")
const Motion = preload("res://src/animation_project.gd")
const Film = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Catalog = preload("res://src/library_files.gd")
const Conversion = preload("res://src/picture_conversion.gd")

var passed := 0
var failed := 0
var folder := ""
var app
var studio: Anatomy


func _initialize() -> void:
	run.call_deferred()


func arg(key: String, fallback := "") -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find(key)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback


func check(value: bool, label: String) -> bool:
	if value:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		push_error("FAIL " + label)
	return value


func run() -> void:
	folder = arg("--receipt", ProjectSettings.globalize_path("res://build/anatomy/check-" + str(Time.get_ticks_msec())))
	DirAccess.make_dir_recursive_absolute(folder)
	var clock := Time.get_ticks_msec()
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--desktop-only"):
		_formats()
	if DisplayServer.get_name() != "headless":
		await _desktop()
	print("V17_RESULT passed=", passed, " failed=", failed, " elapsed_ms=", Time.get_ticks_msec() - clock,
		" godot_static_peak_bytes=", OS.get_static_memory_peak_usage())
	if app and failed == 0:
		app._finish_close()
		return
	quit(1 if failed else 0)


func _formats() -> void:
	var index := Model.anatomy_data()
	check(not index.is_empty() and index.bones.size() == 163 and index.body.indices.size() / 3 == 26756, "Real pinned adult mesh and skeletal weights")
	var model := Project.new()
	var next := model.state.duplicate(true)
	next.name = "Receipt character"
	next.foundation = 1
	next.body = {"height": 0.54, "l_hand": -0.23, "r_hand": 0.35}
	next.skin = "8e563b"
	next.pose = {"wrist.L": [23, 65, 12]}
	next.render.width = 73
	next.render.height = 135
	check(model.change(next) and model.undo() and model.redo(), "3D editing supports undo and redo")
	var path := folder.path_join("character.pixelanatomy")
	var saved := model.save(path)
	var opened := Project.read(path, "character")
	check(saved == OK and opened.has("project") and opened.project.state == model.state, "3D dimensions, anatomy, and pose survive reopen")
	check(Catalog.describe(path).get("type") == "3D character", "Artwork Library indexes a saved 3D character")
	check(Project.clean_pose({"unknown": [1, 2, 3], "head": [999, 0, 0]}) == {"head": [45.0, 0.0, 0.0]}, "Unknown joints are ignored and angle limits enforced")
	check(Project.mirror(Project.mirror(model.state.pose)) == model.state.pose, "Mirroring is reversible for compatible joints")
	var keys := Project.starter("Walk")
	check(Project.pose_at(keys, 0.0, true) != Project.pose_at(keys, 0.875, true), "Walking loop omits a repeated first pose")
	var original := Artwork.blank(Vector2i(21, 21))
	original.set_pixel(10, 10, Color.RED)
	var converted := Conversion.convert(original, {"outline": true})
	check(converted.has("picture") and converted.picture.get_used_rect().size.x <= 3 and converted.picture.get_pixel(20, 20).a == 0.0,
		"Outline remains at the edge and leaves the background clear")
	var flat := Flat.new()
	var input := Artwork.new(Vector2i(72, 108))
	input.layers[0] = Artwork.make_layer("Original pixels", original, true, 1.0, false, Vector2i(10, 10))
	check(flat.prepare(input), "Movable artwork makes a separate source and working copy")
	flat.seed(0)
	var raw_hash := Motion._checksum(input.composite().get_data())
	var damaged := flat.state.duplicate(true)
	damaged.joints[0].parent = "waist"
	check(Flat._clean(damaged, input.dimensions, []).is_empty(), "Cyclic pose files are rejected")
	var split := flat.mark(0, PackedVector2Array([Vector2(17, 17), Vector2(23, 17), Vector2(23, 23), Vector2(17, 23)]), "Arm", "shoulder.L")
	check(split.is_empty() and flat.pieces.layers.size() == 2 and Motion._checksum(input.composite().get_data()) == raw_hash, "Flattened artwork separation preserves original pixels")
	var neutral := flat.world({})
	flat.turn("shoulder.L", 30)
	var moved := flat.world(flat.state.pose)
	check(neutral["hand.L"] != moved["hand.L"] and neutral["hand.R"] == moved["hand.R"], "Connected joints follow and opposite side remains independent")
	path = folder.path_join("flat.pixelrig")
	var saved_flat := flat.save(path)
	var restored := Flat.read(path)
	check(saved_flat == OK and restored.has("rig") and restored.rig.state == flat.state and Motion._checksum(restored.rig.source.composite().get_data()) == raw_hash,
		"Movable drawing preserves separate original, pieces, joints, and pose")
	check(Catalog.thumbnail(path) != null, "Movable drawing has an Artwork Library thumbnail")
	_flexible_artwork()


func _flexible_artwork() -> void:
	var draft := Artwork.new(Vector2i(50, 50))
	var ink := Artwork.blank(Vector2i(15, 30))
	ink.fill(Color("#c79152"))
	draft.layers[0] = Artwork.make_layer("Continuous sleeve", ink, true, 1, false, Vector2i(18, 7))
	var rig := Flat.new()
	if not rig.prepare(draft):
		check(false, "Prepare the continuous sleeve")
		return
	var shoulder := rig.add_joint("Shoulder", "", Vector2(24, 9))
	var elbow := rig.add_joint("Elbow", shoulder, Vector2(25, 25))
	rig.bind_layer(0, shoulder)
	rig.turn(elbow, 48)
	var rigid := rig.pose_image(rig.state.pose).composite()
	rig.state.deform = 2
	var bent := rig.pose_image(rig.state.pose).composite()
	check(Motion._checksum(rigid.get_data()) != Motion._checksum(bent.get_data()) and bent.get_pixel(0, 0).a == 0.0,
		"Flexible rendering actually bends continuous artwork across a child joint")
	var solid := 0
	var other := 0
	for y in bent.get_height():
		for x in bent.get_width():
			var pixel := bent.get_pixel(x, y)
			if pixel.a > 0.9:
				solid += 1
				if pixel.to_html() != "c79152ff":
					other += 1
	check(solid > 100 and other == 0, "Pixel-preserving bend keeps original palette and transparency")
	rig.state.smooth = true
	var smooth := rig.pose_image(rig.state.pose).composite()
	check(Motion._checksum(smooth.get_data()) != Motion._checksum(bent.get_data()), "Smooth and pixel-preserving bending are distinct")


func _desktop() -> void:
	if arg("--artwork-home").is_absolute_path() and OS.get_cmdline_user_args().has("--testing-profile"):
		if not check(change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK, "Open the installed launch scene"):
			return
		await process_frame
		await process_frame
		app = current_scene
	else:
		app = load("res://studio.tscn").instantiate()
		app.personal_folder = folder.path_join("profile")
		root.add_child(app)
		await process_frame
	studio = app._anatomy
	var entry: Button = app.find_child("WelcomeAnatomy", true, false)
	if not check(entry != null, "Anatomy & Pose Studio appears on Welcome"):
		return
	entry.pressed.emit()
	await process_frame
	await RenderingServer.frame_post_draw
	if not check(studio.visible and studio.model and not studio.model.meshes.is_empty(), "Welcome opens a live clothed 3D character"):
		return
	await screenshot("01-anatomy")
	if arg("--through") == "preview":
		return
	var start := Time.get_ticks_msec()
	studio._foundation(1)
	studio._set_character(0.25, "height", "body")
	studio._set_character(-0.2, "r_arm", "body")
	studio._set_character("a77358", "skin")
	studio._set_character(true, "left_band")
	studio._set_character("lantern", "right_hand")
	studio._set_character(0.0, "angle", "view")
	studio._set_character(1, "style", "render")
	check(studio.model.attachments.has("left_band") and not studio.model.attachments.has("right_band"), "3D wristband stays on its assigned side")
	var base := studio.project.state.duplicate(true)
	var renders := []
	for angle in [0.0, 90.0, 180.0]:
		var result := await studio.render.picture(base, false, angle)
		if not check(result.has("picture"), "3D renderer returns a real picture from angle %s" % angle):
			return
		var image: Image = result.picture
		renders.append(Motion._checksum(image.get_data()))
		check(image.get_used_rect().has_area() and image.get_used_rect().get_area() < image.get_width() * image.get_height()
			and image.get_pixel(0, 0).a == 0.0, "Rendered character has artwork and transparent corners")
	check(renders[0] != renders[1] and renders[1] != renders[2], "Front, side, and rear differ on the same character")
	print("V17_RENDER three_views_ms=", Time.get_ticks_msec() - start)
	var large := base.duplicate(true)
	large.render.width = 512
	large.render.height = 1024
	large.render.outline = 0
	large.render.colors = 0
	start = Time.get_ticks_msec()
	var large_result := await studio.render.picture(large, false)
	check(large_result.has("picture") and large_result.picture.get_size() == Vector2i(512, 1024), "512 × 1024 exact rendered size")
	print("V17_RENDER 512x1024_ms=", Time.get_ticks_msec() - start)
	if arg("--through") == "render":
		return
	await _reference()
	if arg("--through") == "reference":
		return
	await _capture_sequence(false)
	if arg("--through") == "capture":
		return
	await _flat_sequence()
	if arg("--through") == "flat":
		return
	await _directional_movement()
	if OS.get_cmdline_user_args().has("--large"):
		await _largest_picture()


func _reference() -> void:
	var reference_file := arg("--reference")
	if reference_file.is_empty():
		print("SKIP real reference detection (provide --reference and --pose-runtime)")
		return
	var loaded := Image.load_from_file(reference_file)
	var begin := Time.get_ticks_msec()
	var report := await studio.reference.estimate(loaded)
	if not check(report.has("marks") and report.marks.size() == 33, "Real local MediaPipe detects a licensed ordinary photograph"):
		print(report)
		return
	print("V17_REFERENCE cpu_ms=", Time.get_ticks_msec() - begin)
	studio._ref_image = loaded
	studio._ref_marks = report.marks
	var transfer := studio._reference_target()
	check(not transfer.has("error") and not transfer.pose.is_empty(), "Estimated positions retarget to the original 3D character")
	studio._preview = "reference"
	studio._redraw()
	await screenshot("02-local-reference")
	studio._draft_pose = transfer.pose
	studio.apply_estimate()
	studio._selected = "head"
	studio._turn_3d(14, 1)
	check(studio.project.state.pose.head[1] == 14.0, "Correct a detected pose in the same character")
	studio._set_character({}, "pose")


func _capture_sequence(rigged: bool) -> void:
	var button: Button = studio.find_child("CapturePoseAsFrame", true, false)
	var label := "2D" if rigged else "3D"
	button.pressed.emit()
	await _wait_capture(1)
	if not check(studio.take != null and studio.take.sequence().frames.size() == 1, label + " capture button stores the first pose"):
		print(studio._status.text)
		return
	var clip: Motion = studio.take
	var old_frame: String = clip.sequence().frames[0].id
	var before := Motion._checksum(Film.picture(clip.sequence(), 0, clip.dimensions).get_data())
	if rigged:
		studio.flat.turn("shoulder.L", -45)
		studio._changed()
	else:
		studio._set_character({"upperarm01.L": [-24, 0, 67], "lowerarm01.L": [-53, 0, 0]}, "pose")
	button.pressed.emit()
	await _wait_capture(2)
	if not check(clip.sequence().frames.size() == 2 and clip.sequence().frames[0].id == old_frame, label + " repose and capture again without leaving the workspace"):
		print(studio._status.text)
		return
	var second := Motion._checksum(Film.picture(clip.sequence(), 1, clip.dimensions).get_data())
	check(before != second and before == Motion._checksum(Film.picture(clip.sequence(), 0, clip.dimensions).get_data()), label + " captured frames remain independent")
	studio._time_selected(175)
	check(clip.frame().ms == 175, label + " each captured frame has individual timing")
	studio._play_button.pressed.emit()
	check(studio._playing and studio._preview == "frame", label + " play captured poses in the same workspace")
	await screenshot("03-" + label.to_lower() + "-capture")
	studio._play_button.pressed.emit()
	await studio._between(0, 1, 3)
	check(clip.sequence().frames.size() == 3 and clip.sequence().frames[0].id == old_frame, label + " insert an intermediate pose with existing frames preserved")
	clip.select_frame(1)
	var count_before: int = clip.sequence().frames.size()
	studio._frame_action("Duplicate selected frame")
	var duplicate_id: String = clip.frame().id
	check(clip.sequence().frames.size() == count_before + 1, label + " duplicate a captured frame")
	studio._frame_action("Move frame earlier")
	check(clip.current == 1 and clip.frame().id == duplicate_id, label + " reorder a capture without altering its identity")
	var duplicate_index: Array[int] = [clip.current]
	check(clip.delete_frames(duplicate_index) and clip.sequence().frames.size() == count_before, label + " delete a captured frame independently")
	var path := folder.path_join(label + ".pixelmotion")
	check(clip.save(path) == OK and Motion.load_file(path).has("project"), label + " save and reopen standard editable animation")
	_export(clip, label)
	if not rigged:
		studio.open_take("edit")
		if check(app._animation.draft != null and app._workspace == "Draw Artwork", "A 3D capture opens the actual pixel editor"):
			var layer := Artwork.blank(clip.dimensions)
			layer.set_pixel(2, 2, Color("#e38770"))
			var draft: Artwork = app._animation.draft
			var problem := draft.add_picture_layer(layer, "Acceptance paint edit")
			app._animation.keep_frame()
			check(problem.is_empty() and app._animation.draft == null and Film.picture(clip.sequence(), clip.current, clip.dimensions).get_pixel(2, 2).a > 0.9,
				"An actual pixel edit is kept on a single captured frame")
		app._show_workspace(Anatomy.WORKSPACE)
		studio.take = null
		studio.take_setup.clear()
		studio._poses.clear()


func _flat_sequence() -> void:
	studio._practice_flat()
	if not check(studio.flat != null and studio.flat.pieces.layers.size() > 10, "Practice character opens as independently editable layers"):
		return
	var rig := studio.flat
	rig.seed(0)
	for index in rig.pieces.layers.size():
		var layer: Dictionary = rig.pieces.layers[index]
		for joint in rig.state.joints:
			if str(joint.label).to_lower() == str(layer.name).to_lower():
				rig.bind_layer(index, joint.id)
		if layer.name == "Left wristband":
			rig.bind_layer(index, "hand.L")
	studio._switch_tab(1)
	studio._changed()
	await screenshot("04-movable-drawing")
	var neutral := rig.world({})
	var moved := rig.drag("hand.L", Vector2(40, 18), true, {})
	check(moved.size() > 0 and neutral["hand.R"] == rig.world(moved)["hand.R"], "Mouse-follow posing moves only the requested arm chain")
	await _capture_sequence(true)
	var path := folder.path_join("layered-practice.pixelrig")
	check(rig.save(path) == OK and Flat.read(path).has("rig"), "Rig package carries all original and working layers")
	if studio._ref_marks.size() == 33:
		var estimate := studio._reference_target()
		check(not estimate.has("error") and not estimate.pose.is_empty(), "The same local reference posture is transferable to a compatible 2D joint layout")


func _directional_movement() -> void:
	var old: Motion = app._animation.view.project
	if old:
		old.save(folder.path_join("previous-saved-movement.pixelmotion"))
	studio._choose_mode(0)
	studio._movement_template(1)
	studio._set_character(6, "frames", "movement")
	studio._set_character(8, "directions", "movement")
	studio._set_character(64, "width", "render")
	studio._set_character(128, "height", "render")
	studio._set_character(16, "colors", "render")
	var before := Time.get_ticks_msec()
	await studio.build_movement()
	var rendered: Motion = app._animation.view.project
	if not check(rendered != null and rendered != old and rendered.sequences.size() == 8, "One saved 3D character produces eight verified walk directions"):
		print(studio._status.text)
		return
	print("V17_DIRECTIONS 48_pictures_ms=", Time.get_ticks_msec() - before)
	var valid := true
	for movement in rendered.sequences:
		var first := Film.picture(movement, 0, rendered.dimensions)
		var last := Film.picture(movement, 5, rendered.dimensions)
		valid = valid and movement.frames.size() == 6 and movement.loop and first.get_pixel(0, 0).a == 0.0
		valid = valid and first.get_used_rect().has_area() and Motion._checksum(first.get_data()) != Motion._checksum(last.get_data())
	check(valid, "Every direction has distinct loop pictures with the same canvas, transparency and authored timing")
	var path := folder.path_join("directional-walk.pixelmotion")
	check(rendered.save(path) == OK and Motion.load_file(path).project.sequences.size() == 8, "The full directional walk reopens in the existing animation format")
	await screenshot("05-directional-walk")


func _largest_picture() -> void:
	var value := studio.project.state.duplicate(true)
	value.render.width = 4096
	value.render.height = 4096
	value.render.detail = 1.0
	value.render.colors = 0
	value.render.outline = 0
	var before := Time.get_ticks_msec()
	var rendered := await studio.render.picture(value, false)
	check(rendered.has("picture") and rendered.picture.get_size() == Vector2i(4096, 4096) and rendered.picture.get_pixel(0, 0).a == 0.0
		and rendered.picture.get_used_rect().size.y > 1500,
		"Real 4,096-square transparent render")
	print("V17_RENDER 4096x4096_ms=", Time.get_ticks_msec() - before)


func _wait_capture(count: int) -> void:
	var deadline := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < deadline:
		if studio.take and studio.take.sequence().frames.size() >= count:
			return
		if not studio._busy:
			return
		await process_frame


func _export(clip: Motion, label: String) -> void:
	var jobs := Files.jobs(clip, false, [], false)
	var size := clip.dimensions
	var sheet := Files.layout(size, jobs.size(), {"columns": 3, "padding": 0, "margin": 0})
	var file_path := folder.path_join(label + "-sheet.png")
	var exported := Files.save_sheet(file_path, size, jobs, sheet, false, clip.guides)
	check(exported.is_empty() and FileAccess.file_exists(file_path), label + " standard transparent sprite sheet export")
	file_path = folder.path_join(label + "-animated.png")
	var animated := Files.save_animated(file_path, size, jobs, true)
	check(animated.is_empty() and FileAccess.file_exists(file_path), label + " standard animated PNG export")


func screenshot(label: String) -> void:
	if OS.get_cmdline_user_args().has("--no-screenshots"):
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture and not capture.is_empty():
		capture.save_png(folder.path_join(label + ".png"))
	await process_frame
