extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Project = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Sheet = preload("res://src/animation_sheet_dialog.gd")
const Piece = preload("res://src/piece_dialog.gd")
const Selection = preload("res://src/art_selection.gd")
const Details = preload("res://src/component_details.gd")
const MOTH := "One small cyan and cream moth in flight, spread wings with bold readable outlines, centered sprite, clearly separated from a completely flat rust orange background, clean chunky hand-pixelled game art, no words"

var _studio: Control
var _work: Node
var _view: Control
var _folder: String
var _desktop := false
var _checks := 0
var _failures := 0
var _online := 0
var _windmill: Project
var _effects: Project


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.has("--benchmark"):
		_benchmark()
		quit(0 if _failures == 0 else 1)
		return
	_desktop = args.has("--desktop")
	_folder = ProjectSettings.globalize_path("res://build/pass-7-" + Crypto.new().generate_random_bytes(5).hex_encode())
	DirAccess.make_dir_recursive_absolute(_folder)
	print("Pass 7 output folder: ", _folder)
	_studio = Studio.instantiate()
	_studio.personal_folder = _folder.path_join("test-profile")
	_studio.preferences_path = ""
	_studio.component_library_path = _folder.path_join("library")
	_studio.creation_history_path = _folder.path_join("history")
	var model := _argument(args, "--model-dir")
	_studio.offline_ai_path = model if not model.is_empty() else _folder.path_join("offline")
	root.add_child(_studio)
	await process_frame
	_work = _studio._animation
	_view = _work.view
	await _capture("00-welcome-animation-entry")
	await _click(_studio.find_child("WelcomeAnimation", true, false) as Button)
	_check(_view.visible and not _studio._specialty.view.visible, "Welcome opens Animation Studio")
	_engine()
	await _walk()
	await _mill()
	await _effect()
	await _sheet_roundtrip()
	await _providers(args.has("--real"))
	_studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 7: %d checks, %d failures. Godot tracked peak %.1f MiB." % [_checks, _failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if _failures == 0 else 1)


func _engine() -> void:
	var drawing := Artwork.new(Vector2i(32, 24))
	var body := _part(drawing, "Base", Vector2i(10, 10))
	_fill(drawing, Rect2i(9, 9, 3, 3), Color(0.3, 0.6, 0.9, 0.5))
	var lever := _part(drawing, "Lever", Vector2i(10, 10))
	_fill(drawing, Rect2i(10, 10, 7, 1), Color.GOLD)
	var tip := _part(drawing, "Lever end", Vector2i(17, 10))
	_fill(drawing, Rect2i(17, 10, 2, 1), Color.RED)
	var guide := Artwork.blank(Vector2i(8, 8))
	guide.fill(Color.LIME)
	drawing.set_reference({"image": guide, "title": "Guide only", "position": Vector2i.ONE, "opacity": 0.55, "beside": false, "visible": true})
	var packed := Art.capture(drawing)
	_check(packed.has("art"), "capture each editable source layer independently")
	if not packed.has("art"):
		return
	var project := Project.new(drawing.dimensions, packed.art)
	project.name = "Mechanical sketch"
	var before := drawing.composite().get_data()
	_check(project.set_directions(["Straight", "Away toward the marsh"]) and project.describe_sequence("Lift", "Straight", "A small mechanical lever"), "arbitrary movement and viewing direction names")
	_check(project.connect_pieces(tip, lever) and not project.connect_pieces(lever, tip), "connect a following piece and prevent a cycle")
	_check(project.insert_frames([{"art": packed.art, "ms": 120}, {"art": packed.art, "ms": 240}], 1), "insert independently editable frames with distinct timing")
	_check(project.sequence().frames.size() == 3 and project.resident_bytes() == packed.art.bytes, "duplicate pictures reuse immutable compressed artwork")
	_check(project.set_duration([0], 60) and project.set_duration([1], 60), "set frame durations")
	var pose := Project.default_pose({}, project.dimensions)
	pose.pivot = [10, 10]
	pose.angle = 0
	project.set_pose(lever, pose, [0])
	pose.angle = 90
	project.set_pose(lever, pose, [2])
	var mid := Render.pose_at(project.sequence(), 1, lever, {}, project.dimensions)
	_check(is_equal_approx(mid.angle, 45), "duration-weighted intermediate important pose")
	var final := Render.picture(project.sequence(), 2, project.dimensions)
	_check(final.get_pixel(10, 17).r8 > 220 and final.get_pixel(17, 10).a == 0, "rotation around marked origin moves connected equipment")
	_check(final.get_pixel(1, 1).a == 0 and drawing.composite().get_data() == before, "guides stay out of rendered pictures and original drawing stays intact")
	var sample := Project.playback(project.sequence().frames, 0, 125.0, 1, true)
	_check(sample.index == 2 and is_equal_approx(sample.elapsed, 5), "playback consumes variable frame duration")
	_check(Project.playback(project.sequence().frames, 0, 61.0, -1, true).index == 2 and not Project.playback(project.sequence().frames, 2, 241.0, 1, false).playing, "loop backward or stop after one pass")
	var frame_id: String = project.frame().id
	_check(project.move_frame(-1) and project.frame().id == frame_id and project.undo() and project.current == 2 and project.redo(), "reorder and undo or redo frame placement")
	project.select_frame(1)
	var plain: Artwork = (project.frame().art as Art).restore(project.dimensions)
	_fill(plain, Rect2i(0, 0, 1, 1), Color.HOT_PINK)
	var after := Art.capture(plain)
	_check(project.update_art({1: after.art}) and (project.sequence().frames[0].art as Art).restore(project.dimensions).composite().get_pixel(0, 0).a == 0 and drawing.composite().get_data() == before, "one edited frame stays independent from duplicated data and source")
	_check(project.delete_frames([1]) and project.undo() and project.sequence().frames.size() == 3, "remove selected frame with undo")
	var saved := _folder.path_join("mechanical.pixelmotion")
	project.set_guides(true, 20, Vector2i(13, 9), "#e3a891 #527a9e")
	_check(project.save(saved) == OK, "save a portable editable animation")
	var loaded := Project.load_file(saved)
	_check(loaded.has("project") and loaded.project.guides == project.guides and loaded.project.sequence().links[tip] == lever, "reload guide data, movement, duration, and connections")
	if loaded.has("project"):
		var unpacked: Artwork = loaded.project.frame().art.restore(project.dimensions)
		_check(not unpacked.reference.is_empty() and unpacked.reference.image.get_data() == guide.get_data(), "embedded drawing guide survives portable save")
	var corrupted := FileAccess.get_file_as_bytes(saved)
	corrupted[-1] = corrupted[-1] ^ 7
	var bad := _folder.path_join("corrupted.pixelmotion")
	Artwork.write_local(bad, corrupted)
	_check(Project.load_file(bad).has("error"), "checksum rejects damaged frame pixels")
	var large := Artwork.new(Vector2i(4096, 4096))
	large.layers[0] = Artwork.make_layer("Corner window", Artwork.blank(Vector2i(16, 20)), true, 1.0, false, Vector2i(3900, 4000))
	large.layers[0].image.fill(Color.AQUAMARINE)
	var stamp := Art.capture(large)
	var working := Project.new(large.dimensions, stamp.art)
	var time := Time.get_ticks_msec()
	for index in 31:
		working.insert_frames([{"art": stamp.art, "ms": 20 + index}], index + 1)
	for index in range(0, 32, 4):
		_check(Render.picture(working.sequence(), index, working.dimensions, 280) != null, "large drawing frame preview samples bounded memory")
	var large_path := _folder.path_join("compact-4096.pixelmotion")
	_check(working.save(large_path) == OK and working.resident_bytes() < 512 and Project.load_file(large_path).has("project"), "large animation keeps tiny duplicate layer regions compact")
	print("4,096 × 4,096, 32 compact pictures, eight previews and save/reopen: %d ms, %d stored pixel bytes, %d file bytes." % [Time.get_ticks_msec() - time, working.resident_bytes(), FileAccess.get_file_as_bytes(large_path).size()])
	while working.sequence().frames.size() < Project.MAX_FRAMES:
		working.append_blank()
	_check(not working.append_blank() and working.sequence().frames.size() == Project.MAX_FRAMES, "frame limit rejects additions without damaging the project")
	var legacy := Artwork.load_project("res://tests/fixtures/pass-1-two-layers.pixelstudio")
	_check(legacy.has("document") and Art.capture(legacy.document).art.layers.size() == 2, "legacy drawing turns into an editable animation")


func _benchmark() -> void:
	var extent := Vector2i(960, 640)
	var scene := Artwork.new(extent)
	var pieces: Array[String] = []
	for layer in 4:
		pieces.append(_part(scene, "Benchmark layer %d" % layer, Vector2i(480, 320)))
		var paint: Image = scene.layers[scene.selected].image
		for y in range(0, extent.y, 12 + layer * 4):
			for x in range((y + layer * 37) % 64, extent.x, 64):
				var bounds := Rect2i(x, y, 63 if layer == 0 else 29, 10).intersection(Rect2i(Vector2i.ZERO, extent))
				var ink := Color.from_hsv(float(((x * 3) ^ (y * 9) ^ (layer * 211)) % 360) / 360.0, 0.58, 0.72, 1.0 if layer == 0 else 0.7)
				paint.fill_rect(bounds, ink)
	var capture := Art.capture(scene)
	_check(capture.has("art"), "capture four dense preview layers")
	if not capture.has("art"):
		return
	var project := Project.new(extent, capture.art)
	_frames(project, 32, 100)
	_pose(project, pieces[1], 0, {"x": -10})
	_pose(project, pieces[1], 31, {"x": 26, "y": 18})
	_pose(project, pieces[2], 0, {"angle": -5})
	_pose(project, pieces[2], 31, {"angle": 8})
	var began := Time.get_ticks_usec()
	for index in 32:
		_check(Render.picture(project.sequence(), index, extent, 280) != null, "bounded dense preview")
	var smaller := (Time.get_ticks_usec() - began) / 1000.0
	began = Time.get_ticks_usec()
	for index in [0, 8, 16, 24]:
		_check(Render.picture(project.sequence(), index, extent) != null, "full-resolution dense render")
	var complete := (Time.get_ticks_usec() - began) / 1000.0
	print("Dense %d × %d four-layer movement: 32 Fit-view previews %.1f ms total (%.1f ms each), four full frames %.1f ms total (%.1f ms each), %d shared stored bytes, %.1f MiB Godot tracked peak." % [extent.x, extent.y, smaller, smaller / 32, complete, complete / 4, project.resident_bytes(), OS.get_static_memory_peak_usage() / 1048576.0])


func _walk() -> void:
	var drawing := Artwork.new(Vector2i(112, 90))
	drawing.title = "Tern Keeper"
	var back := _part(drawing, "Distant leg", Vector2i(49, 58))
	_poly(drawing, [[47, 53], [53, 57], [54, 74], [61, 77], [60, 82], [50, 81], [47, 69]], "#554352")
	var front := _part(drawing, "Near leg", Vector2i(55, 58))
	_poly(drawing, [[50, 54], [60, 55], [62, 68], [56, 78], [63, 80], [62, 84], [50, 83], [50, 77], [54, 66]], "#8b675b")
	_poly(drawing, [[49, 78], [57, 77], [63, 80], [63, 84], [48, 84]], "#2a293c")
	var body := _part(drawing, "Coat and head", Vector2i(54, 49))
	_poly(drawing, [[39, 59], [43, 39], [47, 34], [61, 35], [66, 48], [68, 63], [52, 66], [46, 61]], "#263b50")
	_poly(drawing, [[42, 57], [47, 39], [61, 39], [65, 49], [65, 60], [53, 64]], "#3d7985")
	_poly(drawing, [[46, 29], [47, 18], [58, 15], [65, 22], [70, 23], [65, 27], [66, 30], [60, 36], [52, 37]], "#d59c75")
	_poly(drawing, [[44, 23], [46, 15], [58, 10], [67, 14], [70, 20], [74, 21], [67, 24], [57, 22], [49, 27]], "#644253")
	_poly(drawing, [[48, 16], [58, 12], [66, 17], [61, 20], [50, 21]], "#b76955")
	_fill(drawing, Rect2i(61, 25, 2, 2), Color("#433348"))
	_fill(drawing, Rect2i(51, 36, 13, 4), Color("#e9a257"))
	_fill(drawing, Rect2i(47, 51, 14, 2), Color("#8bb7ae"))
	var arm := _part(drawing, "Glove and sleeve", Vector2i(59, 42))
	_poly(drawing, [[56, 41], [62, 39], [66, 50], [73, 51], [74, 55], [69, 58], [62, 55]], "#315260")
	_poly(drawing, [[67, 51], [73, 51], [75, 54], [72, 58], [68, 56]], "#cc946d")
	var beacon := _part(drawing, "Hand-held beacon", Vector2i(72, 55))
	_line(drawing, Vector2i(72, 46), Vector2i(75, 70), "#9b6a53", 2)
	_poly(drawing, [[68, 36], [72, 31], [77, 35], [78, 43], [73, 47], [68, 43]], "#51394d")
	_poly(drawing, [[70, 37], [73, 34], [75, 37], [75, 43], [71, 43]], "#ffca79")
	drawing.placements[beacon].attached_to = arm
	_studio._install_document(drawing)
	_work._start_artwork(drawing)
	var project: Project = _view.project
	project.describe_sequence("Beacon crossing", "Front", "Alternating feet and an independent hand-held light.")
	project.set_guides(true, 83, Vector2i(55, 80), "#255363 #d59c75 #ffca79")
	_frames(project, 9, 85)
	var base: Art = project.sequence().frames[0].art
	_check(project.sequence().links.get(beacon, "") == arm, "reuse saved assembly connection for an animated piece")
	_check(project.connect_pieces(front, body) and project.connect_pieces(back, body) and project.connect_pieces(arm, body), "character parts follow the body assembly")
	for pair in [[front, -16, 15], [back, 15, -14], [arm, 11, -12]]:
		var id: String = pair[0]
		_pose(project, id, 0, {"angle": pair[1]})
		_pose(project, id, 4, {"angle": pair[2], "ease": 3})
		_pose(project, id, 8, {"angle": pair[1]})
	_pose(project, body, 0, {"y": 0})
	_pose(project, body, 4, {"y": -2})
	_pose(project, body, 8, {"y": 0})
	_view.changed()
	_view.go(3)
	_view.choose_piece(arm)
	_view.tabs.current_tab = 1
	_view._prior.button_pressed = true
	_view._following.button_pressed = true
	await _preview_ready()
	await _capture("01-character-important-poses")
	var one := Render.picture(project.sequence(), 0, project.dimensions)
	var two := Render.picture(project.sequence(), 4, project.dimensions)
	_check(one.get_data() != two.get_data() and project.sequence().frames[0].art == base, "walking poses move independent pieces without mutating their source pixels")
	_check(project.set_directions(["Front", "Toward reeds", "Wharf side"]), "set arbitrary directions on the same animation")
	project.select_sequence(0)
	_check(project.mirror_sequence("Crossing toward reeds", "Toward reeds"), "mirror a movement into an independent directional version")
	_check(project.add_sequence("Wharf side watch", "Wharf side", "Original profile view", false, base), "add separate original artwork for another direction")
	var profile: Artwork = base.restore(project.dimensions)
	profile.selected = profile.layers.size() - 2
	_fill(profile, Rect2i(67, 25, 4, 2), Color("#db9e72"))
	_check(project.update_art({0: Art.capture(profile).art}), "independent manual direction correction")
	_view.changed()
	await _preview_ready()
	await _capture("02-independent-viewing-directions")
	var chosen := Files.jobs(project, false, [], false)
	var profile_path := _folder.path_join("wharf-side.png")
	_check(Files.save_frames(profile_path, project.dimensions, chosen).is_empty() and FileAccess.file_exists(profile_path), "export the selected directional movement")
	project.select_sequence(0)
	_view.changed()
	_confirm_action("bake")
	await _idle()
	_check(project.sequence().frames[4].poses.is_empty() and project.sequence().frames[4].art != base, "convert important and intermediate poses to editable frame layers")
	_view.go(4)
	_check(_work.edit_frame(), "enter normal drawing tools for one animated picture")
	var draft: Artwork = _studio.document
	_studio._editor._choose_tool("Pencil")
	_studio._editor._set_color(Color("#ffe0a2"))
	await _stroke(Vector2i(74, 40), Vector2i(77, 40))
	_work.keep_frame()
	_check(not _work.draft and (project.sequence().frames[4].art as Art).restore(project.dimensions).composite().get_pixel(75, 40).r8 > 230, "manual correction is kept in the edited animation picture")
	var file := _folder.path_join("tern-keeper.pixelmotion")
	_work._save_to(file, Callable())
	_work.open_file(file)
	project = _view.project
	_check(project.sequences.size() == 3 and project.sequence().frames.size() == 9 and project.sequence().links[beacon] == arm, "reopen character animation with editable directions, follows, and frame corrections")
	_check(Files.save_animated(_folder.path_join("tern-keeper-animated.png"), project.dimensions, Files.jobs(project, false, [], false), true).is_empty(), "export lossless animated PNG for the walking movement")
	_view.toggle_play()
	await create_timer(0.35).timeout
	_check(_view.playing, "desktop play runs the selected movement")
	_view.toggle_play()
	await _preview_ready()
	await _capture("03-saved-character-walk")


func _mill() -> void:
	var drawing := Artwork.new(Vector2i(140, 96))
	drawing.title = "Reedwater Windmill"
	var sky := _part(drawing, "Blue hour and hills", Vector2i(69, 60))
	_fill(drawing, Rect2i(0, 0, 140, 96), Color("#354865"))
	_fill(drawing, Rect2i(0, 37, 140, 35), Color("#546883"))
	_poly(drawing, [[0, 64], [16, 56], [38, 60], [57, 45], [82, 59], [112, 45], [140, 56], [140, 96], [0, 96]], "#395764")
	_poly(drawing, [[0, 80], [22, 77], [46, 87], [81, 87], [104, 77], [132, 77], [140, 81], [140, 96], [0, 96]], "#496d76")
	for x in [7, 25, 105, 120]:
		_line(drawing, Vector2i(x, 91), Vector2i(x + 3, 78 + x % 6), "#8baa98", 1)
	var tower := _part(drawing, "Mill tower", Vector2i(74, 49))
	_poly(drawing, [[54, 81], [59, 40], [63, 31], [82, 31], [89, 44], [95, 81]], "#4c3d52")
	_poly(drawing, [[58, 79], [62, 39], [67, 35], [79, 35], [85, 46], [90, 79]], "#bc9482")
	_poly(drawing, [[55, 38], [72, 22], [90, 38]], "#7f566b")
	_fill(drawing, Rect2i(67, 58, 12, 10), Color("#e6b479"))
	_fill(drawing, Rect2i(72, 57, 2, 11), Color("#856671"))
	_fill(drawing, Rect2i(74, 70, 9, 10), Color("#6b4b57"))
	var blades := _part(drawing, "Wooden sails", Vector2i(73, 44))
	for line in [[73, 12, 73, 75], [43, 44, 103, 44]]:
		_line(drawing, Vector2i(line[0], line[1]), Vector2i(line[2], line[3]), "#4e4051", 3)
	for corner in [[74, 12, 7, 17], [85, 36, 18, 7], [65, 57, 7, 17], [43, 45, 19, 7]]:
		_fill(drawing, Rect2i(corner[0], corner[1], corner[2], corner[3]), Color("#d7af8d"))
	var hub := _part(drawing, "Brass flag on the hub", Vector2i(73, 44))
	_poly(drawing, [[68, 42], [73, 38], [79, 42], [78, 48], [71, 49]], "#bc875c")
	_line(drawing, Vector2i(74, 44), Vector2i(82, 41), "#ffcc88", 2)
	drawing.placements[hub].attached_to = blades
	_work._start_artwork(drawing)
	var project: Project = _view.project
	project.describe_sequence("Turning in estuary wind", "Front", "One turn with linked hub.")
	project.set_guides(true, 81, Vector2i(73, 44), "")
	_frames(project, 12, 65)
	_pose(project, blades, 0, {"angle": 0})
	_pose(project, blades, 11, {"angle": 330})
	project.set_duration([1, 5, 9], 90)
	_view.changed()
	_view.go(3)
	_view.choose_piece(blades)
	_view.tabs.current_tab = 1
	await _preview_ready()
	await _capture("04-windmill-linked-rotation")
	var states := Render.states(project.sequence(), 3, project.dimensions)
	_check(states[blades].world == states[hub].world and project.sequence().links[hub] == blades, "windmill hub follows the turning sail pivot")
	var path := _folder.path_join("windmill.pixelmotion")
	_check(project.save(path) == OK, "save environmental motion")
	_check(Files.save_animated(_folder.path_join("windmill-animated.png"), project.dimensions, Files.jobs(project, false, [], false), true).is_empty(), "write full loop with adjustable timing")
	_view.toggle_play()
	await create_timer(0.3).timeout
	_view.toggle_play()
	await _preview_ready()
	await _capture("05-windmill-playback")
	_windmill = project


func _effect() -> void:
	_work._new()
	await process_frame
	var create := _window("New blank animation")
	_check(create != null, "open new animation size dialog")
	if create:
		create.confirmed.emit()
		await process_frame
	var project: Project = _view.project
	if not project or project.name != "Untitled animation":
		return
	project.rename("Amber Lantern Bloom")
	project.describe_sequence("Spark to glow", "Front", "Hand-drawn effect with different timing.")
	project.set_guides(true, 52, Vector2i(32, 32), "#be5961 #ffbd72 #fff0a3")
	_view.changed()
	_check(_work.edit_frame(), "a blank editable frame opens with all drawing tools")
	var editor = _studio._editor
	editor._choose_tool("Ellipse")
	editor.canvas.filled_rectangle = true
	editor._set_color(Color("#b75a63"))
	await _stroke(Vector2i(23, 24), Vector2i(40, 42))
	editor.canvas.apply_shape()
	editor._choose_tool("Pencil")
	editor._set_color(Color("#ffd68a"))
	await _stroke(Vector2i(32, 30), Vector2i(32, 35))
	_work.keep_frame()
	_check(not _work.draft, "keep the first handmade shape in the animation")
	var original := Render.picture(project.sequence(), 0, project.dimensions).get_data()
	_work.action("duplicate_frames")
	_work.edit_frame()
	editor._choose_tool("Freeform Shape")
	editor.canvas.filled_rectangle = true
	editor._set_color(Color("#ffaf6b"))
	for point in [Vector2i(19, 33), Vector2i(29, 21), Vector2i(42, 28), Vector2i(47, 41), Vector2i(32, 47)]:
		if point == Vector2i(19, 33):
			editor.canvas._begin_shape_or_selection(point, false)
		else:
			editor.canvas._extend(point)
	editor.canvas.finish_gesture()
	editor.canvas.apply_shape()
	editor._choose_tool("Pencil")
	editor._set_color(Color("#fff0a3"))
	await _stroke(Vector2i(28, 35), Vector2i(35, 37))
	_work.keep_frame()
	_check(Render.picture(project.sequence(), 0, project.dimensions).get_data() == original, "editing a duplicated effect leaves the original intact")
	_work.action("duplicate_frames")
	_work.edit_frame()
	editor._choose_tool("Eraser")
	editor.canvas.brush_size = 2
	await _stroke(Vector2i(31, 32), Vector2i(34, 35))
	editor._choose_tool("Pencil")
	editor.canvas.brush_size = 1
	editor._set_color(Color("#fff0a3"))
	for point in [Vector2i(17, 26), Vector2i(49, 30), Vector2i(44, 49)]:
		await _stroke(point, point)
	_work.keep_frame()
	_view.selected.assign([1, 2])
	_work._batch_start("batch_colors", {"replace": true, "from": Color("#ffaf6b"), "to": Color("#ffba70"), "tolerance": 0.0, "palette": "", "levels": 0, "dither": false, "hue": 0.0, "saturation": 1.0, "contrast": 1.0, "brightness": 0.0})
	await _idle()
	project.set_duration([0], 80)
	project.set_duration([1], 150)
	project.set_duration([2], 230)
	_view.changed()
	_view.go(1)
	_view.tabs.current_tab = 2
	_view._prior.button_pressed = true
	_view._following.button_pressed = true
	await _preview_ready()
	await _until(func() -> bool: return _view.preview.ghosts.size() == 2, 8000, "previous and following picture overlays are available")
	_check(_view.preview.guides.origin == [32, 32] and _view.preview.guides.enabled, "visible ground and origin guides remain in the preview")
	await _capture("06-hand-drawn-effect-comparison")
	_check(project.sequence().frames.size() == 3 and Render.picture(project.sequence(), 1, project.dimensions).get_data() != original, "original handmade effect preserves separately edited pictures")
	var root_path := _folder.path_join("amber-effect")
	_check(Files.save_frames(root_path + ".png", project.dimensions, Files.jobs(project, false, [], false)).is_empty() and FileAccess.file_exists(root_path + "-003.png"), "export individual transparent effect pictures")
	_check(Files.save_animated(root_path + "-animated.png", project.dimensions, Files.jobs(project, false, [], false), false).is_empty(), "export once-played transparent effect with its frame timing")
	_check(project.save(root_path + ".pixelmotion") == OK, "save hand-drawn animation")
	_effects = project


func _sheet_roundtrip() -> void:
	if not _effects:
		_check(false, "hand-drawn animation available for sprite sheet roundtrip")
		return
	_work._show_project(_effects)
	_view._prior.button_pressed = false
	_view._following.button_pressed = false
	_work.action("sheet_export")
	var dialog := await _sheet()
	if not dialog:
		return
	dialog.widgets.columns.value = 2
	dialog.widgets.rows.value = 2
	dialog.widgets.gap.value = 3
	dialog.widgets.padding.value = 2
	await _until(func() -> bool: return not dialog.get_ok_button().disabled, 16000, "visual sprite sheet preview shows final geometry")
	await _capture("07-export-transparent-sprite-sheet")
	dialog._accept()
	await _file(_folder.path_join("amber-sheet.png"), "Save sprite sheet PNG")
	await _idle()
	var path := _folder.path_join("amber-sheet.png")
	var pixels := Artwork.decode_png(FileAccess.get_file_as_bytes(path))
	_check(pixels and pixels.get_size() == Vector2i(135, 135) and pixels.get_pixel(0, 0).a == 0, "sprite sheet padding, dimensions, and transparent background")
	var data := Files.read_companion(_folder.path_join("amber-sheet.frames.json"))
	_check(data.has("frames") and data.frames[1].x == 69 and data.frames[2].y == 69 and data.frames[1].duration_ms == 150 and Details.pair(data.origin) == Vector2i(32, 32), "sprite sheet companion coordinates and timing agree with its pixels")
	_work._sheet_import(path)
	var incoming := await _sheet()
	if incoming:
		incoming.widgets.wide.value = 64
		incoming.widgets.tall.value = 64
		incoming.widgets.columns.value = 2
		incoming.widgets.rows.value = 2
		incoming.widgets.margin_x.value = 2
		incoming.widgets.margin_y.value = 2
		incoming.widgets.gap_x.value = 3
		incoming.widgets.gap_y.value = 3
		incoming._frame_list.deselect(3)
		incoming._show_cell(1)
		_check(incoming._cells.size() == 4 and incoming._frame_list.get_selected_items().size() == 3, "import grid previews and lets users exclude a cell")
		await _capture("08-import-sprite-sheet-grid")
		incoming._accept()
		await _idle()
		var imported: Project = _view.project
		_check(imported != _effects and imported.sequence().frames.size() == 3 and imported.dimensions == _effects.dimensions, "sheet pixels are editable in a separate animation")
	var imported := Files.import_companion(_folder.path_join("amber-sheet.frames.json"))
	_check(imported.has("movements") and imported.movements[0].frames[2].ms == 230, "roundtrip restores companion timing")
	if imported.has("movements"):
		_work._imported(imported, path)
		await _preview_ready()
		var open: Project = _view.project
		for index in 3:
			var actual := Render.picture(open.sequence(), index, open.dimensions)
			var expected := Render.picture(_effects.sequence(), index, _effects.dimensions)
			_check(actual and actual.get_data() == expected.get_data(), "companion roundtrip preserves order, all pixels, and alpha")
		await _capture("09-reopened-sprite-sheet-animation")
	if pixels:
		var manual := Files.extract(pixels, [Rect2i(69, 2, 64, 64), Rect2i(2, 2, 40, 40)])
		_check(manual.has("frames") and manual.frames.size() == 2 and manual.size == Vector2i(64, 64), "hand-marked irregular sheet rectangles keep independent frame sizes aligned to a common canvas")
	var split := Files.layout(Vector2i(2048, 2048), 5, {"columns": 2, "padding": 1})
	_check(split.per_page == 1, "large sheets split without silently shrinking artwork")


func _providers(real: bool) -> void:
	if not _effects:
		return
	var project: Project = _effects.variation()
	project.name = "Mothlight Study"
	_work._show_project(project)
	var earlier := Render.picture(project.sequence(), 0, project.dimensions).get_data()
	var later := Render.picture(project.sequence(), 2, project.dimensions).get_data()
	_view.go(1)
	_work.edit_frame()
	var provider_view = _studio._assisted
	provider_view._pick_provider(0)
	provider_view.cloud.connect_key("animation-simulation-only")
	provider_view.cloud.simulated_transport = _simulated
	provider_view.store.set_allowance(2000000)
	_start_ai(provider_view, "A simulated artwork piece", "Simulated moth")
	provider_view._confirm_request()
	await process_frame
	var confirm := _window("Review your OpenAI request")
	_check(confirm and _online == 0, "animation AI needs online approval before transport")
	if confirm:
		confirm.confirmed.emit()
	await _until(func() -> bool: return provider_view.active.is_empty() and provider_view._work == null, 15000, "simulated animation artwork arrives")
	_check(_online == 1 and provider_view.result_job.get("simulated", false), "simulated result is labeled and one approval sent one request")
	var job: Dictionary = provider_view.result_job.duplicate()
	var image: Image = provider_view.result
	_work._finish_draft(false)
	_studio._layer_work.place_result(image, job)
	var stale := await _piece()
	if stale:
		_check(stale.choices.size() == 1 and "separate" in stale.choices[0], "stale AI request cannot apply to a different animation picture")
		stale.canceled.emit()
		await process_frame
	var calls := _online
	provider_view._select_offline_model("sd15")
	provider_view.cloud.disconnect_key()
	provider_view.cloud.simulated_transport = Callable()
	if not real:
		provider_view._confirm_request()
		_check(provider_view.active.is_empty() and _online == calls, "unavailable local model cannot switch to a chargeable provider")
		_studio._show_workspace("Animation Studio")
		return
	var provider = provider_view.provider
	_check(provider.ready_to_create(), "existing approved offline engine and model ready")
	if not provider.ready_to_create():
		return
	_view.go(1)
	_work.edit_frame()
	_start_ai(provider_view, MOTH, "Cyan lamp moth")
	var charges: int = provider_view.store.calls.size()
	var real_job: Dictionary = provider_view._job()
	real_job.seed = 70717
	real_job.quality = 1
	provider_view._submit(real_job, provider, 0)
	_studio._show_workspace("Draw Artwork")
	await process_frame
	_check(_studio._editor.visible and not provider_view.active.is_empty(), "studio remains editable while offline generation runs")
	await _until(func() -> bool: return provider_view.active.is_empty() and provider_view._work == null, 240000, "real offline animation artwork arrives")
	_check(provider_view.result_job.get("provider") == "sd15" and provider_view.result != null, "approved local engine creates real original artwork")
	if provider_view.result_job.get("provider") != "sd15":
		printerr(provider_view._status.text)
		return
	print("Real in-app offline generation: %s, %.2f s, %s." % [provider.last_device, provider.last_elapsed_ms / 1000.0, provider_view.result.get_size()])
	provider_view.result.save_png(_folder.path_join("moth-original.png"))
	_studio._show_workspace("Create Artwork")
	await _capture("10-offline-generated-moth")
	provider_view._preview_placement()
	var place := await _piece()
	if not place:
		return
	place.inputs.width.value = 31
	place.inputs.isolate.button_pressed = true
	place.inputs.connected.button_pressed = false
	place.inputs.tolerance.value = 23
	place._sample(Vector2i(6, 6))
	place._set_position(Vector2i(30, 9))
	await _until(func() -> bool: return not place._dirty and place._worker == null, 15000, "local color isolation preview finishes")
	await _capture("11-isolate-and-place-moth")
	place._review_apply()
	await process_frame
	var draft: Artwork = _work.draft
	_check(draft.layers.size() >= 2 and draft.layers[draft.selected].image != null, "real offline result is a separate editable picture layer")
	_studio._editor._choose_tool("Pencil")
	_studio._editor.canvas.brush_size = 1
	_studio._editor._set_color(Color("#ffe9ad"))
	await _stroke(Vector2i(47, 20), Vector2i(48, 20))
	_work.keep_frame()
	_check(Render.picture(project.sequence(), 0, project.dimensions).get_data() == earlier and Render.picture(project.sequence(), 2, project.dimensions).get_data() == later, "offline frame changes leave surrounding pictures byte-for-byte intact")
	_check(provider_view.store.calls.size() == charges and _online == calls, "offline generation has no paid request or new usage entry")
	var path := _folder.path_join("mothlight.pixelmotion")
	_work._save_to(path, Callable())
	_work.open_file(path)
	var reopened: Project = _view.project
	_check(reopened.sequence().frames.size() == 3 and reopened.sequence().frames[1].art.layers.size() >= 2, "reopen saved layered offline frame and surrounding animation")
	_check(Files.save_animated(_folder.path_join("mothlight-animated.png"), reopened.dimensions, Files.jobs(reopened, false, [], false), true).is_empty(), "export offline-assisted motion")
	_view.go(1)
	await _preview_ready()
	await _capture("12-edited-offline-animation-frame")


func _start_ai(view: Control, description: String, layer: String) -> void:
	view.leave_layer_request()
	view.options = {}
	var token: Dictionary = _studio._layer_work.target()
	var drawing: Artwork = _studio.document
	_studio._show_workspace("Create Artwork")
	view.begin_layer_request({"target": token, "name": layer, "action": "ai_new", "reference": 0}, description, null, "", "", drawing.dimensions)


func _simulated(_endpoint: String, _data: PackedByteArray) -> Dictionary:
	_online += 1
	var image := Artwork.blank(Vector2i(32, 32))
	image.fill_rect(Rect2i(6, 10, 15, 10), Color.AQUAMARINE)
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(image.save_png_to_buffer())}], "usage": {"output_tokens": 10}}).to_utf8_buffer()}


func _frames(project: Project, count: int, duration: int) -> void:
	var values: Array[Dictionary] = []
	var art: Art = project.frame().art
	for _index in range(1, count):
		values.append({"art": art, "ms": duration})
	project.set_duration([0], duration)
	project.insert_frames(values, 1)
	project.select_frame(0)


func _pose(project: Project, id: String, index: int, update: Dictionary) -> void:
	var info: Dictionary = project.sequence().frames[index].art.pieces[id]
	var pose := Project.default_pose(info, project.dimensions)
	pose.merge(update, true)
	project.set_pose(id, pose, [index])


func _part(drawing: Artwork, name: String, pivot: Vector2i) -> String:
	if not drawing.layers[0].group.is_empty():
		drawing.add_layer()
	var id := Details.new_id()
	drawing.layers[drawing.selected].name = name
	drawing.layers[drawing.selected].group = id
	drawing.placements[id] = {"name": name, "source": id, "revision": 1, "points": [{"name": "Rotation point", "pixel": Details.packed(pivot), "direction": 0.0, "match": ""}], "pivot": Details.packed(pivot), "attached_to": ""}
	return id


func _fill(drawing: Artwork, area: Rect2i, color: Color) -> void:
	if drawing.begin_pixels():
		drawing.paint_rectangle(area.position, area.end - Vector2i.ONE, color, true)
		drawing.finish_pixels()


func _line(drawing: Artwork, from: Vector2i, to: Vector2i, color: String, width: int) -> void:
	if drawing.begin_pixels():
		drawing.paint_line(from, to, Color(color), width)
		drawing.finish_pixels()


func _poly(drawing: Artwork, vertices: Array, color: String) -> void:
	var points := PackedVector2Array()
	for item in vertices:
		points.append(Vector2(item[0], item[1]))
	if drawing.begin_pixels():
		drawing.paint_coverage(Selection.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)), Color(color))
		drawing.finish_pixels()


func _confirm_action(action: String) -> void:
	_work.action(action)
	for child in _studio.get_children():
		if child is ConfirmationDialog and child.visible and not child.is_queued_for_deletion():
			child.confirmed.emit()
			return
	_check(false, "confirmation opens for " + action)


func _file(path: String, heading: String) -> void:
	await process_frame
	var dialog := _window(heading) as FileDialog
	_check(dialog != null, "file picker opens for " + path.get_file())
	if dialog:
		dialog.file_selected.emit(path)
		await process_frame


func _window(heading: String, parent: Node = _studio) -> Window:
	for child in parent.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion() and child.title == heading:
			return child
		var nested := _window(heading, child)
		if nested:
			return nested
	return null


func _preview_ready() -> void:
	await _until(func() -> bool: return _view.preview.current != null, 15000, "animation preview renders pixels")


func _sheet() -> Sheet:
	await process_frame
	for child in _studio.get_children():
		if child is Sheet and child.visible and not child.is_queued_for_deletion():
			return child
	_check(false, "sprite sheet dialog opens")
	return null


func _piece() -> Piece:
	await process_frame
	for child in _studio.get_children():
		if child is Piece and child.visible and not child.is_queued_for_deletion():
			await _until(func() -> bool: return child.picture != null, 15000, "shared artwork placement preview renders")
			return child
	_check(false, "shared artwork placement dialog opens")
	return null


func _idle() -> void:
	await _until(func() -> bool: return _work._worker == null, 30000, "background animation task completes")
	await process_frame


func _click(button: Button) -> void:
	_check(button != null, "have the desired control")
	if not button:
		return
	if not _desktop:
		button.pressed.emit()
		await process_frame
		return
	await process_frame
	var at := button.get_global_rect().get_center()
	_check(root.get_visible_rect().has_point(at), "control is reachable on the Windows desktop")
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _stroke(from: Vector2i, to: Vector2i) -> void:
	await process_frame
	var canvas = _studio._editor.canvas
	for index in 3:
		var pixel := from if index == 0 else to
		var at: Vector2 = canvas._origin() + (Vector2(pixel) + Vector2(0.5, 0.5)) * canvas.zoom
		var event: InputEvent
		if index == 1:
			var movement := InputEventMouseMotion.new()
			movement.button_mask = MOUSE_BUTTON_MASK_LEFT
			event = movement
		else:
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = index == 0
			event = button
		if _desktop:
			event.position = canvas.global_position + at
			event.global_position = event.position
			Input.parse_input_event(event)
		else:
			event.position = at
			canvas._gui_input(event)
		await process_frame


func _capture(caption: String) -> void:
	if not _desktop:
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and image.save_jpg(_folder.path_join(caption + ".jpg"), 0.92) == OK, "capture " + caption)


func _until(predicate: Callable, timeout: int, caption: String) -> void:
	var deadline := Time.get_ticks_msec() + timeout
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(predicate.call(), caption)


func _check(okay: bool, caption: String) -> void:
	_checks += 1
	if not okay:
		_failures += 1
		printerr("FAIL: ", caption)


func _argument(args: Array, label: String) -> String:
	var at := args.find(label)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""
