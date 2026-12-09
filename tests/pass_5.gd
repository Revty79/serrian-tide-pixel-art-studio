extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Operations = preload("res://src/art_operations.gd")
const Piece = preload("res://src/piece_dialog.gd")
const Workflow = preload("res://src/layer_workflow.gd")
const OpenAI = preload("res://src/openai_image_provider.gd")
const LANTERN := "A single old copper lantern with a bright amber glass flame, isolated on a perfectly flat teal background, crisp hand-pixelled video game prop, centered, full silhouette, no letters"

var _studio: Control
var _editor: Control
var _view: Control
var _checks := 0
var _failures := 0
var _folder: String
var _desktop := false
var _requests: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_desktop = args.has("--desktop")
	_folder = ProjectSettings.globalize_path("res://build/pass-5-" + Crypto.new().generate_random_bytes(5).hex_encode())
	DirAccess.make_dir_recursive_absolute(_folder)
	print("Pass 5 output folder: ", _folder)
	_studio = Studio.instantiate()
	_studio.personal_folder = _folder.path_join("test-profile")
	_studio.preferences_path = ""
	_studio.creation_history_path = _folder.path_join("history")
	var model_dir := _argument(args, "--model-dir")
	_studio.offline_ai_path = model_dir if not model_dir.is_empty() else _folder.path_join("offline")
	root.add_child(_studio)
	await process_frame
	_editor = _studio._editor
	_view = _studio._assisted
	_core()
	await _layered_environment()
	await _original_character()
	await _manual_object()
	await _local_workflows()
	await _simulation()
	if args.has("--real"):
		await _real()
	_large()
	await _large_selection()
	_studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 5: %d checks, %d failures. Godot tracked allocation peak: %.1f MiB." % [_checks, _failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if _failures == 0 else 1)


func _core() -> void:
	var drawing := Artwork.new(Vector2i(12, 12))
	var full := Rect2i(Vector2i.ZERO, drawing.dimensions)
	var mask: Selection = Selection.polygon(PackedVector2Array([Vector2(1, 1), Vector2(11, 1), Vector2(1, 11)]), full)
	_check(mask.bits != null and mask.includes(Vector2i(2, 2)) and not mask.includes(Vector2i(8, 8)), "freehand mask retains irregular shape")
	var hole: Selection = Selection.rectangle(Rect2i(2, 2, 1, 1))
	_check(not mask.combine(hole, 2).includes(Vector2i(2, 2)), "subtract makes an exact one-pixel hole")
	_check(mask.combine(Selection.rectangle(Rect2i(8, 8, 1, 1)), 1).includes(Vector2i(8, 8)), "add retains pixels outside the original shape")
	_check(mask.reverse(drawing.dimensions).includes(Vector2i(8, 8)) and not mask.reverse(drawing.dimensions).includes(Vector2i(2, 2)), "reverse selects precisely the entire complement")
	_check(drawing.begin_pixels(mask), "begin an irregular selection paint edit")
	drawing.paint_rectangle(Vector2i.ZERO, Vector2i(11, 11), Color.ORANGE, true)
	drawing.finish_pixels()
	var image: Image = drawing.layers[0].image
	_check(image.get_pixel(2, 2).r8 == 255 and image.get_pixel(8, 8).a == 0, "native masked fill changes only selected pixels")
	drawing.begin_pixels(mask)
	drawing.paint_line(Vector2i(0, 3), Vector2i(11, 3), Color.LIME_GREEN, 2)
	drawing.finish_pixels()
	_check(image.get_pixel(2, 3).g8 > 130 and image.get_pixel(10, 3).a == 0, "thick brush cannot cross the mask")
	var snapshot := image.get_data()
	var piece := drawing.layer_piece(mask)
	_check(piece.picture.get_pixel(1, 1).a > 0 and piece.picture.get_pixel(7, 7).a == 0, "copy preserves transparent irregular edges")
	_check(drawing.put_piece(piece.picture, Vector2i(2, 2), mask, null).is_empty(), "move clears source and writes destination as one edit")
	_check(image.get_data() != snapshot and drawing.undo() and image.get_data() == snapshot, "undo restores every byte after a move")
	_check(drawing.redo() and image.get_data() != snapshot, "redo restores the moved pixels")
	_check(drawing.duplicate_layer().is_empty(), "duplicate painted layer")
	var clone: Image = drawing.layers[1].image
	_check(clone != image and clone.get_data() == image.get_data(), "duplicate owns independent pixels")
	drawing.set_layer_properties(0.45, true)
	_check(not drawing.begin_pixels() and not drawing.clear_piece().is_empty() and not drawing.remove_layer(), "locks protect paint, clear, and removal")
	_check(not drawing.put_piece(Artwork.blank(Vector2i.ONE), Vector2i.ZERO, null, null, true).is_empty() and not drawing.merge_down().is_empty(), "locks protect replace and merge")
	drawing.selected = 0
	drawing.toggle_visibility(0)
	_check(is_equal_approx(drawing.sample_color(Vector2i(3, 3)).a, 0.45) and absf(drawing.composite().get_pixel(3, 3).a - 0.45) < 0.01, "opacity matches sampling and export")
	var square := Artwork.blank(Vector2i(9, 9))
	square.fill(Color.NAVY_BLUE)
	square.fill_rect(Rect2i(2, 2, 5, 5), Color.WHITE)
	square.set_pixel(4, 4, Color.NAVY_BLUE)
	var picked: Selection = Selection.connected(square, Vector2i.ZERO, 0)
	_check(picked.includes(Vector2i.ZERO) and not picked.includes(Vector2i(4, 4)), "color selection stops at an enclosing edge")
	var isolated := Operations.isolate(square, {"seed": Vector2i.ZERO, "tolerance": 0.0, "connected": true, "cleanup": false})
	_check(isolated.get_pixel(0, 0).a == 0.0 and isolated.get_pixel(4, 4) == square.get_pixel(4, 4), "connected background removal preserves interior matching color")
	var manual := Operations.isolate(square, {"seed": Vector2i.ZERO, "tolerance": 0.0, "connected": false, "cleanup": false, "keep": Selection.rectangle(Rect2i(4, 4, 1, 1)), "remove": Selection.rectangle(Rect2i(2, 2, 1, 1))})
	_check(manual.get_pixel(4, 4).a > 0 and manual.get_pixel(2, 2).a == 0, "isolation obeys keep and remove marks")
	square.set_pixel(1, 1, Color(0.6, 0.5, 0.4, 0.4))
	var transformed := Operations.transform(square, {"crop": Rect2i(0, 0, 3, 2), "size": Vector2i(6, 4), "shear": 0, "angle": 90, "flip_x": true, "flip_y": false})
	_check(transformed.picture.get_size() == Vector2i(4, 6), "trim, independent resize, flip, and quarter-turn have correct extents")
	_check(absf(transformed.picture.get_pixel(0, 2).a - 0.4) < 0.01, "nearest transform keeps partial transparency")
	var stretched := Operations.transform(square, {"crop": Rect2i(0, 0, 9, 9), "size": Vector2i(9, 9), "shear": 4, "angle": 0, "flip_x": false, "flip_y": false})
	_check(stretched.picture.get_size() == Vector2i(13, 9) and stretched.picture.get_pixel(0, 0).a == 0 and stretched.picture.get_pixel(0, 8).a > 0, "sliding the top edge reshapes without blurring")
	var colors := Operations.colors(isolated, {"palette": "#000000 #ff0000", "levels": 0, "replace": true, "from": Color.WHITE, "to": Color.RED, "tolerance": 0.0, "dither": false, "hue": 0.0, "saturation": 1.0, "contrast": 1.0, "brightness": 0.0})
	_check(colors.get_pixel(2, 2) == Color.RED and colors.get_pixel(4, 4) == Color.BLACK and colors.get_pixel(0, 0).a == 0, "replace, match palette, and retain alpha")
	var light := Operations.lighting(isolated, {"thickness": 2, "effect": 0, "ink": Color.BLACK, "strength": 0.6, "direction": Vector2i.UP, "separate": false})
	_check(light.offset == Vector2i(-2, -2) and light.picture.get_size() == Vector2i(13, 13) and light.picture.get_pixel(4, 3).a > 0.5, "outline expands while preserving pixel placement")
	var compatibility := _folder.path_join("legacy.pixelstudio")
	var old_image := square.save_png_to_buffer()
	var legacy := {"format": Artwork.FORMAT, "version": 1, "width": 9, "height": 9, "selected": 0, "layers": [{"name": "Legacy", "visible": true, "png": Marshalls.raw_to_base64(old_image)}]}
	Artwork.write_local(compatibility, JSON.stringify(legacy).to_utf8_buffer())
	var read := Artwork.load_project(compatibility)
	_check(read.has("document") and read.document.layers[0].opacity == 1.0 and not read.document.layers[0].locked, "version 1 loads with original behavior and default metadata")


func _layered_environment() -> void:
	var drawing := Artwork.new(Vector2i(144, 92))
	drawing.title = "Blue Hour Boathouse"
	_studio._install_document(drawing)
	_fill(drawing, Rect2i(0, 0, 144, 92), Color("#273657"))
	_fill(drawing, Rect2i(0, 22, 144, 31), Color("#35466b"))
	_fill(drawing, Rect2i(0, 43, 144, 17), Color("#707392"))
	drawing.rename_layer("Blue hour sky")
	drawing.add_layer()
	drawing.rename_layer("Far ridges")
	_polygon(drawing, [[0, 61], [0, 52], [17, 37], [29, 42], [43, 28], [58, 43], [68, 39], [82, 49], [104, 29], [122, 42], [137, 34], [144, 45], [144, 66]], Color("#465777"))
	_polygon(drawing, [[0, 60], [19, 56], [30, 58], [49, 47], [58, 54], [79, 48], [95, 52], [112, 43], [144, 54], [144, 70], [0, 70]], Color("#263f53"))
	drawing.add_layer()
	drawing.rename_layer("River and reed bank")
	_fill(drawing, Rect2i(0, 63, 144, 29), Color("#315a74"))
	_fill(drawing, Rect2i(12, 69, 109, 4), Color("#426a84"))
	for stripe in [[2, 65, 26], [93, 67, 35], [13, 74, 50], [99, 78, 32], [37, 84, 48], [72, 88, 29]]:
		_fill(drawing, Rect2i(stripe[0], stripe[1], stripe[2], 1), Color("#63869b"))
	_polygon(drawing, [[0, 70], [20, 71], [37, 74], [34, 79], [17, 86], [30, 92], [0, 92]], Color("#263841"))
	_polygon(drawing, [[144, 74], [127, 75], [113, 85], [102, 92], [144, 92]], Color("#263841"))
	_editor._refresh_layers()
	_studio._layer_work.action("layer_plan")
	await process_frame
	var plan = _window("Build my picture in layers")
	_check(plan != null, "layer planner opens from artwork")
	if plan:
		plan._add_step()
		plan.steps[0].name = "Set a boathouse beside the river"
		plan.steps[0].description = "Let the light from the windows catch the water."
		plan._suggest()
		plan._move(0, 1)
		plan._remove(0)
		await _capture("01-layer-plan")
		plan.confirmed.emit()
		await process_frame
	var boat := Artwork.new(Vector2i(46, 34))
	_fill(boat, Rect2i(0, 0, 46, 34), Color("#42654b"))
	_fill(boat, Rect2i(9, 14, 29, 16), Color("#a17564"))
	_fill(boat, Rect2i(23, 15, 15, 15), Color("#6e535d"))
	_polygon(boat, [[5, 15], [17, 4], [32, 4], [42, 16], [24, 16], [18, 10], [12, 16]], Color("#342b44"))
	_polygon(boat, [[17, 4], [32, 4], [40, 14], [25, 14]], Color("#925d60"))
	_fill(boat, Rect2i(13, 18, 6, 6), Color("#ffcc78"))
	_fill(boat, Rect2i(28, 18, 6, 5), Color("#ffd28a"))
	_fill(boat, Rect2i(20, 21, 3, 9), Color("#433b4b"))
	_fill(boat, Rect2i(8, 29, 32, 2), Color("#49394a"))
	var png := _folder.path_join("Boathouse.png")
	boat.composite().save_png(png)
	var base: PackedByteArray = drawing.layers[2].image.get_data()
	_studio._layer_work._import_layer(png)
	var placement := await _ready_piece()
	if not placement:
		return
	placement._set_position(Vector2i(47, 40))
	placement.inputs.isolate.button_pressed = true
	placement.inputs.flip_x.button_pressed = true
	placement.inputs.width.value = 56
	await _preview_ready(placement)
	_check(placement.picture.get_pixel(0, 0).a == 0, "imported building background removed in placement preview")
	await _capture("02-place-boathouse")
	await _apply_preview(placement)
	await process_frame
	_check(drawing.layers.size() == 4 and drawing.layers[2].image.get_data() == base, "accepted imported building preserves the river layer byte-for-byte")
	_studio._layer_work.action("colors")
	var grade := await _ready_piece()
	if not grade:
		return
	grade.inputs.contrast.value = 117
	grade.inputs.brightness.value = 4
	await _preview_ready(grade)
	await _apply_preview(grade)
	await process_frame
	drawing.add_layer()
	drawing.rename_layer("Window reflections and reeds")
	_editor._refresh_layers()
	_editor._choose_tool("Pencil")
	_editor._set_color(Color("#d1a276"))
	await _stroke([Vector2i(70, 80), Vector2i(78, 80)])
	await _stroke([Vector2i(66, 84), Vector2i(72, 84)])
	for x in [7, 12, 18, 125, 130, 135, 142]:
		_line(drawing, Vector2i(x, 92), Vector2i(x - 3, 79 + x % 7), Color("#70908b"), 1)
	_editor._refresh_layers()
	await _capture("03-layered-environment")
	await _roundtrip("environment", 5)


func _original_character() -> void:
	var drawing := Artwork.new(Vector2i(64, 72))
	drawing.title = "Mara, the Bell Keeper"
	_studio._install_document(drawing)
	_fill(drawing, Rect2i(0, 0, 64, 72), Color("#322e46"))
	_polygon(drawing, [[9, 70], [14, 53], [50, 53], [58, 70]], Color("#433a55"))
	drawing.rename_layer("Evening backdrop")
	drawing.add_layer()
	drawing.rename_layer("Bell keeper")
	_polygon(drawing, [[17, 64], [20, 41], [24, 35], [38, 35], [45, 41], [49, 64], [38, 62], [35, 67], [29, 67], [26, 62]], Color("#232331"))
	_polygon(drawing, [[20, 60], [23, 42], [27, 37], [38, 37], [42, 43], [46, 60], [35, 59], [33, 65], [30, 64], [29, 60]], Color("#548190"))
	_polygon(drawing, [[23, 33], [21, 22], [24, 16], [29, 12], [37, 13], [43, 20], [43, 28], [37, 37], [29, 37]], Color("#262038"))
	_polygon(drawing, [[24, 26], [26, 20], [35, 18], [40, 22], [40, 29], [35, 35], [29, 34]], Color("#d49975"))
	_polygon(drawing, [[23, 24], [20, 21], [21, 16], [26, 13], [37, 11], [44, 17], [47, 19], [45, 22], [39, 23], [37, 19], [28, 21]], Color("#bc6946"))
	_fill(drawing, Rect2i(28, 25, 2, 2), Color("#382e44"))
	_fill(drawing, Rect2i(36, 25, 2, 2), Color("#382e44"))
	_fill(drawing, Rect2i(31, 31, 4, 1), Color("#805060"))
	_fill(drawing, Rect2i(26, 51, 13, 2), Color("#3c3448"))
	_fill(drawing, Rect2i(31, 50, 3, 3), Color("#e0ad67"))
	var base: PackedByteArray = drawing.layers[1].image.get_data()
	drawing.add_layer()
	drawing.rename_layer("Wool scarf")
	_polygon(drawing, [[23, 35], [28, 37], [37, 35], [41, 38], [39, 42], [33, 44], [27, 42], [27, 49], [23, 52], [22, 44]], Color("#df9d50"))
	_fill(drawing, Rect2i(28, 39, 9, 2), Color("#f3c476"))
	_editor._refresh_layers()
	_studio._layer_work.action("transform")
	var dialog := await _ready_piece()
	if not dialog:
		return
	dialog.inputs.shear.value = 2
	dialog._set_position(Vector2i(21, 35))
	await _preview_ready(dialog)
	var expected := dialog.picture.get_used_rect().position + Vector2i(21, 35)
	await _capture("04-change-character-scarf")
	await _apply_preview(dialog)
	await process_frame
	_check(drawing.layers[1].image.get_data() == base and drawing.layers[2].image.get_used_rect().position == expected, "scarf reshaped while the original character pixels stay unchanged")
	drawing.set_layer_properties(0.95, true)
	_editor._refresh_layers()
	await _capture("05-original-character")
	await _roundtrip("character", 3)


func _manual_object() -> void:
	var drawing := Artwork.new(Vector2i(80, 76))
	drawing.title = "The Brass Seed Kettle"
	_studio._install_document(drawing)
	_editor._choose_tool("Ellipse")
	_editor.canvas.filled_rectangle = true
	_editor._set_color(Color("#6b544f"))
	await _stroke([Vector2i(23, 23), Vector2i(57, 58)])
	_check(drawing.layers[0].image.get_pixel(35, 40).a == 0, "ellipse remains a preview before apply")
	_editor.canvas.apply_shape()
	_check(drawing.layers[0].image.get_pixel(35, 40).a > 0 and drawing.layers[0].image.get_pixel(23, 23).a == 0, "ellipse rasterizes crisp rounded corners")
	_editor._choose_tool("Freeform Shape")
	_editor.canvas.filled_rectangle = true
	_editor._set_color(Color("#9d703d"))
	await _stroke([Vector2i(24, 34), Vector2i(11, 24), Vector2i(9, 28), Vector2i(20, 44), Vector2i(26, 48)])
	_editor.canvas.apply_shape()
	drawing.rename_layer("Hand-shaped kettle")
	drawing.add_layer()
	drawing.rename_layer("Curved handle and trim")
	_editor._refresh_layers()
	_editor._choose_tool("Curve")
	_editor.canvas.brush_size = 3
	_editor._set_color(Color("#bc925b"))
	for point in [Vector2i(49, 28), Vector2i(63, 25), Vector2i(69, 37), Vector2i(62, 47), Vector2i(54, 44)]:
		await _stroke([point])
	_editor.canvas.apply_shape()
	_check(drawing.layers[1].image.get_used_rect().size.x > 16, "editable curve becomes a thick curved stroke")
	_editor._choose_tool("Polygon")
	_editor.canvas.filled_rectangle = true
	_editor._set_color(Color("#cf9f54"))
	for point in [Vector2i(24, 24), Vector2i(36, 18), Vector2i(44, 18), Vector2i(56, 24), Vector2i(50, 29), Vector2i(29, 29)]:
		await _stroke([point])
	_editor.canvas.apply_shape()
	_editor._choose_tool("Pencil")
	_editor.canvas.brush_size = 1
	_editor.canvas.mirror_x = true
	_editor._set_color(Color("#e5bd76"))
	await _stroke([Vector2i(36, 14), Vector2i(36, 16)])
	_check(drawing.layers[1].image.get_pixel(43, 15).a > 0, "horizontal symmetry mirrors the pencil around the artwork center")
	_editor.canvas.mirror_x = false
	_editor._choose_tool("Freehand Selection")
	await _stroke([Vector2i(23, 22), Vector2i(28, 16), Vector2i(48, 17), Vector2i(57, 25), Vector2i(30, 31)])
	_check(_editor.canvas.selection != null and _editor.canvas.selection.bits != null, "actual freehand gesture selects an irregular area")
	_editor.perform("copy")
	_check(not _editor.clipboard.is_empty(), "copy keeps an editable selected piece")
	_studio._layer_work.action("transform")
	var canceled := await _ready_piece()
	if not canceled:
		return
	var before := drawing.revision_number()
	canceled.inputs.angle.value = 12
	await _preview_ready(canceled)
	canceled.canceled.emit()
	await process_frame
	_check(drawing.revision_number() == before, "cancelling preview leaves drawing and undo history unchanged")
	_editor.perform("select_none")
	drawing.selected = 0
	_editor._refresh_layers()
	_studio._layer_work.action("light")
	var dialog := await _ready_piece()
	if not dialog:
		return
	dialog.inputs.effect.select(2)
	dialog.inputs.effect.item_selected.emit(2)
	dialog.inputs.ink.color = Color("#e6b663")
	dialog.inputs.thickness.value = 3
	dialog._action.select(1)
	dialog._action.item_selected.emit(1)
	dialog._name.text = "Warm edge light"
	await _preview_ready(dialog)
	await _capture("06-manual-kettle-lighting")
	await _apply_preview(dialog)
	await process_frame
	_check(drawing.layers.size() == 3 and drawing.layers[1].name == "Warm edge light", "manual lighting becomes an independent layer")
	_line(drawing, Vector2i(34, 40), Vector2i(47, 40), Color("#c89254"), 2)
	_line(drawing, Vector2i(32, 44), Vector2i(47, 44), Color("#ae7753"), 1)
	_editor._refresh_layers()
	await _capture("07-manual-kettle")
	await _roundtrip("manual", 3)


func _local_workflows() -> void:
	var drawing := Artwork.new(Vector2i(32, 26))
	_studio._install_document(drawing)
	_fill(drawing, Rect2i(4, 4, 12, 10), Color("#779bb4"))
	_fill(drawing, Rect2i(9, 6, 4, 2), Color("#ebbb70"))
	_fill(drawing, Rect2i(18, 16, 2, 2), Color("#d7a26d"))
	_editor._refresh_layers()
	_editor.canvas.set_selection(Selection.rectangle(Rect2i(4, 4, 12, 10)))
	var before: PackedByteArray = drawing.layers[0].image.get_data()
	_studio._layer_work.action("convert_piece")
	var conversion := await _ready_piece()
	if not conversion:
		return
	conversion.inputs.detail.value = 5
	conversion.inputs.contrast.value = 130
	conversion.inputs.levels.value = 2
	conversion.inputs.dither.button_pressed = true
	conversion.inputs.outline.button_pressed = true
	await _preview_ready(conversion)
	await _apply_preview(conversion)
	await process_frame
	_check(_outside_unchanged(drawing.layers[0].image, before, _editor.canvas.selection) and drawing.layers[0].image.get_data() != before, "advanced conversion applies optional operations only inside the selection")
	_check(drawing.undo() and drawing.layers[0].image.get_data() == before, "conversion uses a single reversible edit")
	var reference := Artwork.blank(Vector2i(8, 12))
	reference.fill(Color.CADET_BLUE)
	var path := _folder.path_join("drawing-reference.png")
	reference.save_png(path)
	_studio._layer_work._import_reference(path, _studio._layer_work.target())
	_check(drawing.reference.beside and _editor.canvas._guide_texture and path in drawing.protected_images, "imported reference guides the canvas and its source receives overwrite protection")
	_studio._layer_work.action("reference")
	await process_frame
	var dialog := _window("Drawing reference")
	_check(dialog != null, "reference management opens for an existing guide")
	if dialog:
		dialog.confirmed.emit()
		await process_frame


func _simulation() -> void:
	var drawing := Artwork.new(Vector2i(24, 24))
	_studio._install_document(drawing)
	_fill(drawing, Rect2i(0, 0, 24, 24), Color("#496779"))
	drawing.add_layer()
	_fill(drawing, Rect2i(0, 0, 24, 24), Color("#9d6077"))
	var selected: Selection = Selection.polygon(PackedVector2Array([Vector2(4, 4), Vector2(16, 4), Vector2(4, 16)]), Rect2i(0, 0, 24, 24))
	_editor.canvas.set_selection(selected)
	var lower: PackedByteArray = drawing.layers[0].image.get_data()
	var upper: PackedByteArray = drawing.layers[1].image.get_data()
	_view._pick_provider(0)
	_view.cloud.connect_key("local-test-placeholder-only")
	_view.cloud.simulated_transport = _simulate
	_view.store.set_allowance(2000000)
	var token: Dictionary = _studio._layer_work.target()
	_studio._layer_work._begin_ai(token, {"reference": 3, "name": "Change a triangle", "draft": "Tint just the triangle", "action": "ai_selection"})
	var job: Dictionary = _view._job()
	_check(job.images.size() == 1 and job.images[0].get_pixel(10, 10).a == 0 and job.mask.bits, "only specifically selected reference pixels are included")
	_view._confirm_request()
	await process_frame
	var review := _window("Review your OpenAI request")
	_check(review != null and _requests.is_empty(), "online approval comes before any simulated transport")
	if review:
		review.confirmed.emit()
	await _until(func() -> bool: return _view.active.is_empty() and _view._work == null, 20000, "simulated provider returns and writes history")
	_check(_requests.size() == 1 and _view.result != null and _view.result_job.get("simulated", false), "simulation produces a marked result without live credits")
	if _requests.size() == 1:
		var payload := _requests[0]
		var uploaded_mask := Artwork.decode_png(Marshalls.base64_to_raw(str(payload.mask.image_url).get_slice(",", 1)))
		_check(uploaded_mask != null and uploaded_mask.get_pixel(0, 0).a == 0 and uploaded_mask.get_pixel(10, 10).a == 1.0, "online request carries the exact irregular alpha mask")
	if not _view.result:
		return
	var red := Artwork.blank(selected.bounds.size)
	red.fill(Color.CRIMSON)
	_check(_studio._layer_work._accept_placement(Workflow.REPLACE_AREA, red, selected.bounds.position, "Tint", 1.0, token).is_empty(), "apply the selected-area result to the intended layer")
	var output: Image = drawing.layers[1].image
	_check(_outside_unchanged(output, upper, selected) and output.get_pixel(4, 4).r8 > 200 and drawing.layers[0].image.get_data() == lower, "accepted result does not touch outside the exact mask or other layers")
	_check(not _studio._layer_work._accept_placement(Workflow.ADD, red, Vector2i.ZERO, "Stale", 1.0, token).is_empty(), "reject a stale drawing revision")
	var fresh: Dictionary = _studio._layer_work.target()
	drawing.selected = 0
	_check(not _studio._layer_work._accept_placement(Workflow.REPLACE, red, Vector2i.ZERO, "", 1.0, fresh).is_empty(), "reject a stale layer selection without any pixel edits")
	drawing.selected = 1
	_editor.canvas.set_selection(Selection.rectangle(Rect2i(0, 0, 3, 4)))
	_check(not _studio._layer_work._accept_placement(Workflow.REPLACE_AREA, red, Vector2i.ZERO, "", 1.0, fresh).is_empty(), "reject a stale pixel selection without any project changes")
	_studio._install_document(Artwork.new(Vector2i(24, 24)))
	_check(not _studio._layer_work._accept_placement(Workflow.ADD, red, Vector2i.ZERO, "", 1.0, fresh).is_empty(), "reject a different drawing with matching dimensions")
	_view._select_offline_model("sd15")
	_view.leave_layer_request()
	_view._clear_pictures()
	_view._set_mode(0)
	_view._prompt.text = "A different local request"
	var attempts := _requests.size()
	if not _view.provider.ready_to_create():
		_view._confirm_request()
		_check(_view.active.is_empty() and _requests.size() == attempts, "unavailable local AI never switches to the online transport")
	_view.cloud.disconnect_key()
	_view.cloud.simulated_transport = Callable()


func _simulate(_endpoint: String, body: PackedByteArray) -> Dictionary:
	_requests.append(JSON.parse_string(body.get_string_from_utf8()))
	var image := Artwork.blank(Vector2i(24, 24))
	image.fill(Color.CRIMSON)
	var reply := {"data": [{"b64_json": Marshalls.raw_to_base64(image.save_png_to_buffer())}], "usage": {"output_tokens": 20, "input_tokens_details": {"text_tokens": 20, "image_tokens": 20}}}
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify(reply).to_utf8_buffer()}


func _real() -> void:
	var drawing := Artwork.new(Vector2i(160, 108))
	drawing.title = "Lamplight on the Quay"
	_studio._install_document(drawing)
	_fill(drawing, Rect2i(0, 0, 160, 108), Color("#242e48"))
	_fill(drawing, Rect2i(0, 78, 160, 30), Color("#36445a"))
	_fill(drawing, Rect2i(0, 79, 160, 2), Color("#637483"))
	for x in [12, 29, 46, 117, 136, 153]:
		_fill(drawing, Rect2i(x, 84 + x % 11, 10, 2), Color("#49576a"))
	drawing.rename_layer("Quay at midnight")
	drawing.add_layer()
	drawing.rename_layer("Stone plinth")
	_fill(drawing, Rect2i(59, 69, 42, 11), Color("#766b75"))
	_fill(drawing, Rect2i(63, 80, 34, 17), Color("#494755"))
	_fill(drawing, Rect2i(61, 95, 38, 4), Color("#615965"))
	_editor._refresh_layers()
	var untouched := drawing.composite().get_data()
	var charges: int = _view.store.calls.size()
	_view._select_offline_model("sd15")
	_view.options = {}
	var provider = _view.provider
	_check(provider.ready_to_create(), "existing SD 1.5 and Vulkan runtime are ready")
	if not provider.ready_to_create():
		return
	_studio._layer_work.action("ai_new")
	await process_frame
	var setup := _window("Create something on a new layer")
	_check(setup != null, "layer-specific AI setup opens from Draw Artwork")
	if not setup:
		return
	setup.find_child("LayerAIPieceName", true, false).text = "Generated copper lantern"
	setup.find_child("LayerAIDescription", true, false).text = LANTERN
	setup.confirmed.emit()
	await process_frame
	var job: Dictionary = _view._job()
	_check(not provider.online and job.images.is_empty() and job.has("layer_context"), "real request uses the explicitly selected local provider without references")
	job.seed = 81149
	job.quality = 1
	_view._submit(job, provider, 0)
	_studio._show_workspace("Draw Artwork")
	_editor.canvas.step_zoom(1)
	await process_frame
	_check(not _view.active.is_empty() and _editor.visible, "drawing stays usable during local generation")
	_editor.canvas.fit()
	await _until(func() -> bool: return _view.active.is_empty() and _view._work == null, 240000, "local result and history finished")
	_check(_view.result != null and _view.result_job.get("provider") == "sd15", "real SD 1.5 result returns to shared preview and history")
	if not _view.result or _view.result_job.get("provider") != "sd15":
		printerr(_view._status.text)
		return
	print("Pass 5 real in-app: %s, %.2f s, %s" % [provider.last_device, provider.last_elapsed_ms / 1000.0, _view.result.get_size()])
	_view.result.save_png(_folder.path_join("in-app-original.png"))
	_studio._show_workspace("Create Artwork")
	await _capture("08-real-offline-result")
	_view._preview_placement()
	var dialog := await _ready_piece()
	if not dialog:
		return
	dialog.inputs.width.value = 62
	dialog.inputs.isolate.button_pressed = true
	dialog.inputs.connected.button_pressed = false
	dialog.inputs.tolerance.value = 28
	dialog._set_position(Vector2i(49, 9))
	await _preview_ready(dialog)
	_check(dialog.picture != null and dialog.picture.get_used_rect().has_area(), "local isolation preview retains generated artwork")
	await _capture("09-place-real-offline-piece")
	await _apply_preview(dialog)
	await process_frame
	_check(drawing.layers.size() == 3 and drawing == _studio.document, "real offline result is accepted as an independent layer")
	if drawing.layers.size() != 3:
		return
	drawing.toggle_visibility(2)
	_check(drawing.composite().get_data() == untouched, "hiding the AI piece reveals every original pixel unchanged")
	drawing.toggle_visibility(2)
	_editor._refresh_layers()
	_editor._choose_tool("Pencil")
	_editor.canvas.brush_size = 1
	_editor._set_color(Color("#ffd282"))
	await _stroke([Vector2i(80, 62), Vector2i(82, 62)])
	_check(drawing.layers[2].image.get_pixel(81, 62) == Color("#ffd282"), "paint edits the same independent generated layer")
	_check(_view.store.calls.size() == charges and not _view.cloud.ready_to_create(), "real generation uses no online allowance or key")
	await _capture("10-layered-real-offline-piece")
	await _roundtrip("offline-lantern", 3)


func _roundtrip(name: String, layer_count: int) -> void:
	var drawing: Artwork = _studio.document
	var composite := drawing.composite()
	var guide := Artwork.blank(Vector2i(4, 4))
	guide.fill(Color.FUCHSIA)
	drawing.set_reference({"image": guide, "title": "Drawing study", "position": Vector2i(4, 4), "beside": false, "visible": true, "opacity": 0.4})
	_check(drawing.composite().get_data() == composite.get_data(), name + " reference stays out of exported art")
	var file := _folder.path_join(name + ".pixelstudio")
	_studio._save_to(file, Callable())
	var imported := Artwork.load_project(file)
	_check(imported.has("document"), name + " version 3 saves and reopens")
	if not imported.has("document"):
		return
	var restored: Artwork = imported.document
	_check(restored.layers.size() == layer_count and restored.composite().get_data() == composite.get_data() and restored.reference.image.get_data() == guide.get_data() and restored.plan == drawing.plan, name + " preserves layers, plan, guide and exact pixels")
	_studio._open_drawing(file)
	_studio._export_dialog()
	var png := _folder.path_join(name + "-finished.png")
	await _choose_file(png)
	var exported := Artwork.decode_png(FileAccess.get_file_as_bytes(png))
	_check(exported != null and exported.get_data() == composite.get_data(), name + " uses the finished image export path")
	_studio._layer_work.action("export_layer")
	var layer_path := _folder.path_join(name + "-layer.png")
	await _choose_file(layer_path)
	var one := Artwork.decode_png(FileAccess.get_file_as_bytes(layer_path))
	var selected_layer := restored.layers[restored.selected]
	var expected := Artwork.faded(selected_layer.image, selected_layer.opacity) if selected_layer.opacity < 1.0 else selected_layer.image as Image
	_check(one != null and one.get_data() == expected.get_data(), name + " exports the selected layer alone with its visibility strength")


func _large() -> void:
	var began := Time.get_ticks_msec()
	var drawing := Artwork.new(Vector2i(4096, 4096))
	var selection: Selection = Selection.polygon(PackedVector2Array([Vector2(3900, 3900), Vector2(3964, 3900), Vector2(3900, 3964)]), Rect2i(0, 0, 4096, 4096))
	_check(drawing.begin_pixels(selection), "4,096 canvas accepts a compact irregular selection")
	drawing.paint_line(Vector2i(3910, 3910), Vector2i(3935, 3910), Color.CORAL, 3)
	drawing.finish_pixels()
	var compact := drawing.layer_piece(selection)
	_check(compact.picture.get_size() == Vector2i(64, 64) and Artwork.pixel_bytes(compact.picture.get_size()) == 16384, "large canvas copies only the selected 16 KiB piece")
	_check(drawing.add_piece(compact.picture, Vector2i(150, 160), "Small piece").is_empty(), "large canvas places a small piece in a separate layer")
	var elapsed := Time.get_ticks_msec() - began
	_check(drawing.allocated_bytes() == 128 * 1048576 and drawing.history_bytes() <= Artwork.HISTORY_BYTES_LIMIT, "large drawing stays within painted and undo caps")
	_check(drawing.duplicate_layer().is_empty() and drawing.duplicate_layer().is_empty(), "four painted maximum-size layers occupy the configured allowance")
	_check(not drawing.duplicate_layer().is_empty() and not drawing.merge_down().is_empty() and drawing.layers.size() == 4, "reject fifth painted layer and unsafe merge without discarding pixels")
	print("4,096 layer test: compact select, copy, and second layer in %d ms, %.1f MiB painted after four layers, %.2f MiB Undo." % [elapsed, drawing.allocated_bytes() / 1048576.0, drawing.history_bytes() / 1048576.0])
	var small := Artwork.new(Vector2i(64, 64))
	began = Time.get_ticks_msec()
	for index in 64:
		_line(small, Vector2i(0, index), Vector2i(63, index), Color.ORANGE, 1)
	print("64 × 64, 64 line edits: %d ms" % (Time.get_ticks_msec() - began))


func _large_selection() -> void:
	var drawing := Artwork.new(Vector2i(4096, 4096))
	_studio._install_document(drawing)
	_editor.canvas.set_selection(Selection.rectangle(Rect2i(100, 150, 60, 90)))
	var began := Time.get_ticks_msec()
	_editor.perform("select_reverse")
	_check(_editor.canvas._selection_worker != null, "large reverse selection starts off the main thread")
	await process_frame
	_editor.canvas.step_zoom(1)
	await _until(func() -> bool: return _editor.canvas._selection_worker == null, 25000, "large selection finishes while rendering frames")
	_check(_editor.canvas.selection.includes(Vector2i(4095, 4095)) and not _editor.canvas.selection.includes(Vector2i(100, 150)), "large reverse selection retains a hole at the exact coordinates")
	print("4,096 reverse selection with visible mask: %d ms" % (Time.get_ticks_msec() - began))


func _outside_unchanged(image: Image, before: PackedByteArray, selection: Selection) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var point := Vector2i(x, y)
			if selection.includes(point):
				continue
			var i := (y * image.get_width() + x) * 4
			var previous := Color8(before[i], before[i + 1], before[i + 2], before[i + 3])
			if image.get_pixelv(point) != previous:
				return false
	return true


func _fill(drawing: Artwork, area: Rect2i, color: Color) -> void:
	drawing.begin_pixels()
	drawing.paint_rectangle(area.position, area.end - Vector2i.ONE, color, true)
	drawing.finish_pixels()


func _line(drawing: Artwork, from: Vector2i, to: Vector2i, color: Color, width: int) -> void:
	drawing.begin_pixels()
	drawing.paint_line(from, to, color, width)
	drawing.finish_pixels()


func _polygon(drawing: Artwork, coordinates: Array, color: Color) -> void:
	var points := PackedVector2Array()
	for pair in coordinates:
		points.append(Vector2(pair[0], pair[1]))
	drawing.begin_pixels()
	drawing.paint_coverage(Selection.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)), color)
	drawing.finish_pixels()


func _stroke(points: Array) -> void:
	await process_frame
	var canvas = _editor.canvas
	var relative := Vector2.ZERO
	for index in range(points.size() + 1):
		var point := Vector2(points[mini(index, points.size() - 1)]) + Vector2(0.5, 0.5)
		var at: Vector2 = canvas._origin() + point * canvas.zoom
		var event: InputEvent
		if index == 0 or index == points.size():
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = index == 0
			event = button
		else:
			var move := InputEventMouseMotion.new()
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			move.relative = at - relative
			event = move
		relative = at
		if _desktop:
			event.position = canvas.global_position + at
			event.global_position = event.position
			Input.parse_input_event(event)
		else:
			event.position = at
			canvas._gui_input(event)
		await process_frame


func _ready_piece() -> Piece:
	await process_frame
	for child in _studio.get_children():
		if child is Piece and not child.is_queued_for_deletion():
			await _preview_ready(child)
			if _desktop:
				var apply: Vector2 = Vector2(child.position) + child.get_ok_button().get_global_rect().get_center()
				_check(root.get_visible_rect().has_point(apply), "%s keeps Apply accessible" % child.title)
			return child
	_check(false, "open piece preview")
	return null


func _preview_ready(dialog: Piece) -> void:
	await _until(func() -> bool: return not dialog._dirty and dialog._worker == null, 20000, "piece preview finishes")
	_check(dialog.picture != null, "piece preview renders a valid image")


func _apply_preview(dialog: Piece) -> void:
	if not _desktop:
		dialog._review_apply()
		return
	var at := Vector2(dialog.position) + dialog.get_ok_button().get_global_rect().get_center()
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.global_position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		Input.parse_input_event(mouse)
		await process_frame
	_check(not is_instance_valid(dialog) or dialog.is_queued_for_deletion(), "clicking Apply accepts the open preview")


func _choose_file(path: String) -> void:
	await process_frame
	for child in _studio.get_children():
		if child is FileDialog and child.visible:
			child.file_selected.emit(path)
			await process_frame
			return
	_check(false, "open file picker for " + path.get_file())


func _window(heading: String) -> Window:
	return _find_window(_studio, heading)


func _find_window(parent: Node, heading: String) -> Window:
	for child in parent.get_children():
		if child is Window and child.title == heading and not child.is_queued_for_deletion():
			return child
		var found := _find_window(child, heading)
		if found:
			return found
	return null


func _capture(caption: String) -> void:
	if not _desktop:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_jpg(_folder.path_join(caption + ".jpg"), 0.92) == OK, "capture " + caption)


func _until(predicate: Callable, limit_ms: int, label: String) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(predicate.call(), label)


func _argument(args: Array, key: String) -> String:
	var index := args.find(key)
	return str(args[index + 1]) if index >= 0 and index + 1 < args.size() else ""


func _check(okay: bool, caption: String) -> void:
	_checks += 1
	if not okay:
		_failures += 1
		printerr("FAIL: ", caption)
