extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const Convert = preload("res://src/picture_conversion.gd")
const Palette = preload("res://src/conversion_palette.gd")
const Task = preload("res://src/conversion_task.gd")
const Baseline = preload("res://tests/v1_conversion_baseline.gd")
const Editor = preload("res://src/assisted_view.gd")

var output: String
var samples := ""
var desktop := false
var checks := 0
var failures := 0
var studio: Control
var work: Editor
var traffic := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	desktop = "--desktop" in args and DisplayServer.get_name() != "headless"
	var index := args.find("--samples")
	samples = args[index + 1] if index >= 0 and index + 1 < args.size() else ""
	output = ProjectSettings.globalize_path("res://build/v2-conversion-" + Crypto.new().generate_random_bytes(5).hex_encode())
	DirAccess.make_dir_recursive_absolute(output)
	print("Conversion verification output: ", output)
	_sizes_and_alpha()
	_controls()
	var scene := _islands()
	_palette(scene)
	if not samples.is_empty():
		_public_images()
	await _workspace(scene)
	print("V2 conversion: %d checks, %d failures. Peak Godot tracked allocations %.1f MiB." % [checks, failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(1 if failures else 0)


func _sizes_and_alpha() -> void:
	var source := Artwork.blank(Vector2i(63, 31))
	source.fill_rect(Rect2i(4, 4, 51, 21), Color8(63, 159, 113, 129))
	source.set_pixel(0, 0, Color8(190, 210, 40, 0))
	source.set_pixel(8, 8, Color8(233, 136, 18, 255))
	source.set_pixel(14, 14, Color8(133, 54, 240, 45))
	var initial := source.get_data()
	var exact := Convert.convert(source, {})
	_check(exact.has("picture") and exact.picture.get_data() == initial and exact.picture != source, "preserve every decoded byte and make an independent result")
	if not exact.has("picture"):
		return
	exact.picture.set_pixel(8, 8, Color.BLUE)
	_check(source.get_data() == initial, "editing a result never mutates the input image")
	var nearest := Convert.convert(source, {"detail": Vector2i(63, 31), "size": Vector2i(126, 62), "method": 1})
	_check(nearest.picture.get_pixel(16, 16) == source.get_pixel(8, 8) and nearest.picture.get_pixel(28, 28).a == source.get_pixel(14, 14).a, "nearest pixel preserves RGB and partial alpha at an integer scale")
	var padded := Convert.convert(source, {"size": Vector2i(100, 100)})
	_check(padded.picture.get_size() == Vector2i(100, 100) and padded.picture.get_pixel(50, 0).a == 0.0, "an independently sized square keeps proportions and pads with transparency")
	var stretched := Convert.convert(source, {"detail": Vector2i(16, 17), "size": Vector2i(121, 62), "fit": 2, "method": 1})
	_check(stretched.detail_size == Vector2i(16, 17) and stretched.picture.get_size() == Vector2i(121, 62), "independent working and finished dimensions with explicit stretch")
	var cropped := Convert.convert(source, {"size": Vector2i(31, 31), "fit": 1})
	_check(cropped.picture.get_pixel(0, 15).a > 0.0, "explicit crop fills the target aspect")
	var reduced := Convert.convert(source, {"detail": Vector2i(40, 20), "size": Vector2i(80, 40), "colors": 2})
	_check(reduced.picture.get_pixel(0, 0).a == 0.0 and reduced.picture.get_pixel(45, 24).a > 0.4, "smooth reduction and a limited palette keep transparency")
	_check(Convert.convert(source, {"detail": Vector2i(4097, 7)}).has("error"), "reject dimensions beyond verified limits")
	var stopped := Task.new()
	stopped.cancel()
	_check(Convert.convert(source, {"colors": 16}, stopped).get("cancelled", false), "cancel before allocating conversion images")


func _controls() -> void:
	var shade := Artwork.blank(Vector2i(80, 48))
	for y in shade.get_height():
		for x in shade.get_width():
			shade.set_pixel(x, y, Color8(40 + x * 2, 26 + y * 3, 70 + x, 255))
	var bytes := shade.get_data()
	for item in [["brightness", 0.2], ["contrast", 1.4], ["intensity", 0.25]]:
		var adjusted := Convert.convert(shade, {item[0]: item[1]})
		_check(adjusted.picture.get_data() != bytes, str(item[0]) + " changes real output pixels")
	var textured := shade.duplicate()
	textured.set_pixel(21, 21, Color8(90, 96, 98))
	var softened := Convert.convert(textured, {"texture": 0.8})
	_check(softened.picture.get_data() != textured.get_data(), "texture simplification softens a shallow surface variation")
	var extra := Artwork.blank(Vector2i(32, 24))
	extra.fill_rect(Rect2i(4, 4, 22, 14), Color8(75, 162, 98))
	extra.set_pixel(10, 10, Color.RED)
	var specks := Convert.convert(extra, {"cleanup": true})
	_check(specks.picture.get_pixel(10, 10) == extra.get_pixel(9, 10), "cleanup removes an isolated differently colored pixel")
	var line := Convert.convert(extra, {"outline": true, "outline_color": Color.GOLD, "thickness": 2})
	var thin := Convert.convert(extra, {"outline": true, "outline_color": Color.BLUE, "thickness": 1})
	_check(line.picture.get_pixel(2, 9) == Color8(255, 215, 0) and thin.picture.get_pixel(2, 9).a == 0.0 and thin.picture.get_pixel(3, 9) == Color.BLUE, "outline color and thickness control actual transparent-edge pixels")
	var matte := Convert.convert(extra, {"background": 2, "background_color": Color("#102747")})
	var removed := Convert.convert(extra, {"background": 1, "background_color": Color8(76, 163, 99), "tolerance": 0.05})
	_check(matte.picture.get_pixel(0, 0).a == 1.0 and removed.picture.get_pixel(5, 5).a == 0.0 and removed.picture.get_pixel(10, 10) == Color.RED, "matte, background sampling and tolerance change only intended pixels")
	var bw := {"colors": 2, "custom": [0, 16777215]}
	var two := Convert.convert(shade, bw)
	var dither := Convert.convert(shade, bw.merged({"dither": true}))
	_check(two.count <= 2 and dither.count <= 2 and two.picture.get_data() != dither.picture.get_data(), "dithering changes pattern without adding colors")
	var nearest := Convert.convert(shade, {"detail": Vector2i(38, 23), "method": 1})
	var smooth := Convert.convert(shade, {"detail": Vector2i(38, 23)})
	_check(nearest.picture.get_data() != smooth.picture.get_data(), "reduction offers different effective sampling methods")
	var shading := Convert.convert(shade, {"colors": 23, "accuracy": 0.0})
	var likeness := Convert.convert(shade, {"colors": 23, "accuracy": 1.0})
	_check(shading.picture.get_data() != likeness.picture.get_data(), "color accuracy changes automatic palette matching")
	var exact_colors := Convert.convert(shade, {"colors": 0})
	_check(exact_colors.count > 1024 and exact_colors.picture.get_data() == bytes, "Keep original colors performs no palette reduction")


func _islands() -> Image:
	var picture := Artwork.blank(Vector2i(512, 320))
	for y in picture.get_height():
		for x in picture.get_width():
			var bands := int((x + y * 31) % 256)
			picture.set_pixel(x, y, Color8(12 + bands % 4 * 11, 43 + bands / 4 % 8 * 8, 134 + bands / 32 * 14))
	for item in [[Rect2i(108, 100, 8, 7), Color8(52, 152, 79)], [Rect2i(182, 150, 7, 8), Color8(151, 88, 37)],
		[Rect2i(282, 85, 8, 7), Color8(239, 180, 66)], [Rect2i(357, 212, 6, 7), Color8(236, 48, 79)]]:
		picture.fill_rect(item[0], item[1])
	return picture


func _palette(scene: Image) -> void:
	var old := Baseline.local_pixels(scene, scene.get_size(), 512, 32, 0)
	var current := Convert.convert(scene, {"colors": 32})
	var repeat := Convert.convert(scene, {"colors": 32})
	var anchors := [Vector2i(112, 104), Vector2i(185, 155), Vector2i(285, 89), Vector2i(359, 214)]
	var old_distinct := 0
	var new_distinct := 0
	for at: Vector2i in anchors:
		var expected := scene.get_pixelv(at)
		if _rgb_error(old.get_pixelv(at), expected) < 115:
			old_distinct += 1
		if _rgb_error(current.picture.get_pixelv(at), expected) < 115:
			new_distinct += 1
	print("Small color accents represented out of 4, V1 %d, V2 %d" % [old_distinct, new_distinct])
	_check(new_distinct >= 3 and new_distinct > old_distinct, "limited palette retains small green, brown, gold and red accents in a blue-heavy image")
	_check(current.picture.get_data() == repeat.picture.get_data() and current.count <= 32, "automatic conversion is deterministic and respects its color count")
	for limit in [8, 16, 64, 128, 256, 257, 1024]:
		var values := Convert.convert(scene, {"colors": limit})
		_check(values.count > 0 and values.count <= limit, "automatic palette respects %d colors" % limit)
	var green := scene.get_pixelv(anchors[0]).to_rgba32() >> 8
	var brown := scene.get_pixelv(anchors[1]).to_rgba32() >> 8
	var conflict := Convert.convert(scene, {"colors": 1, "locked": [green, brown]})
	_check(conflict.has("error") and "protected" in conflict.error, "too many locked colors give an explanation")
	var custom := Convert.convert(scene, {"colors": 2, "custom": [0, 16777215], "locked": [green]})
	_check(custom.has("error") and "missing" in custom.error, "a custom palette cannot discard a locked color silently")
	var protected := Convert.convert(scene, {"colors": 8, "locked": [green, brown], "families": 3, "brightness": -0.05,
		"area": Rect2i(280, 83, 13, 12)})
	_check(protected.has("picture") and protected.picture.get_pixelv(anchors[0]) == scene.get_pixelv(anchors[0])
		and protected.picture.get_pixelv(anchors[1]) == scene.get_pixelv(anchors[1]), "protected exact colors survive reduction and light changes")
	if protected.has("picture"):
		_check(protected.picture.get_pixelv(anchors[2]) == scene.get_pixelv(anchors[2]), "the marked area bypasses color changes")
	_check(Palette.parse("#287b54 , #a96036 #287b54").colors.size() == 2 and Palette.parse("mist").has("error"), "custom palette accepts valid unique colors and rejects invalid entries")
	_sheet("small-color-regions", scene, old, current.picture)


func _public_images() -> void:
	var map := _load("world-793x426.png")
	var portrait := _load("fantasy-cartographer.png")
	var linework := _load("golden-fine-lines.png")
	var photo := _load("grand-prismatic.jpg")
	var sprite := _load(ProjectSettings.globalize_path("res://assets/character/trail-scout.png"), true)
	var dense := _load("world-4096.png")
	if not (map and portrait and linework and photo and sprite and dense):
		return
	var exact := _timed("Map preservation", map, {})
	_check(map.get_size() == Vector2i(793, 426) and exact.picture.get_data() == map.get_data(), "keep all decoded pixels of the 793 × 426 world map")
	var old := Baseline.local_pixels(map, map.get_size(), 512, 64, 0)
	var like := _timed("World map, matched 512 detail, 64 colors", map, {"detail": Vector2i(512, 275), "colors": 64, "method": 1})
	var mapped := _timed("World map, full detail, 64 colors", map, {"colors": 64})
	_check(mapped.detail_size == Vector2i(793, 426) and mapped.count <= 64, "full map detail can coexist with a 64-color palette")
	_map_metrics(map, old, like.picture, mapped.picture)
	_sheet("world-map", map, old, mapped.picture)
	var detail := Vector2i((Vector2(portrait.get_size()) * minf(1.0, 512.0 / maxi(portrait.get_width(), portrait.get_height()))).round())
	var studied := _timed("Fantasy cartographer, matched detail, 64 colors", portrait, {"detail": detail, "colors": 64, "method": 1})
	var old_portrait := Baseline.local_pixels(portrait, portrait.get_size(), 512, 64, 0)
	_sheet("fantasy-character", portrait, old_portrait, studied.picture)
	var ordinary := _timed("Fine gold lines, smooth", linework, {"detail": Vector2i(360, 360), "colors": 32})
	var emphatic := _timed("Fine gold lines, protect edges", linework, {"detail": Vector2i(360, 360), "colors": 32, "edges": 1.0})
	_check(ordinary.picture.get_data() != emphatic.picture.get_data(), "fine-line protection affects downscaled decorative strokes")
	print("Gold pixels above red threshold 154, smooth %d, edges %d" % [_gold(ordinary.picture), _gold(emphatic.picture)])
	_sheet("golden-lines", linework, ordinary.picture, emphatic.picture)
	var natural := _timed("Yellowstone photo, 128 colors", photo, {"detail": Vector2i(1250, 948), "colors": 128})
	_check(natural.count <= 128 and natural.original_size == photo.get_size(), "JPEG photo retains original dimensions with its own working detail")
	var kept := Convert.convert(sprite, {})
	_check(sprite.detect_alpha() != Image.ALPHA_NONE and kept.picture.get_data() == sprite.get_data(), "transparent original game sprite is preserved exactly")
	var low := Artwork.blank(Vector2i(24, 19))
	low.blit_rect(sprite, Rect2i(0, 0, 24, 19), Vector2i.ZERO)
	var low_result := Convert.convert(low, {"size": Vector2i(96, 76), "method": 1})
	_check(low_result.picture.get_pixel(48, 36) == low.get_pixel(12, 9), "low-resolution pixel art can be enlarged with crisp pixels")
	var big := _timed("Dense 4096-square terrain, 64 colors", dense, {"colors": 64})
	_check(big.picture.get_size() == Vector2i(4096, 4096) and big.detail_size == Vector2i(4096, 4096) and big.count <= 64, "dense maximum-size image processes the full 4096-square grid")
	var full := _timed("Dense 4096-square preservation", dense, {})
	_check(full.picture.get_data() == dense.get_data(), "maximum-size preservation matches all decoded bytes")


func _timed(label: String, image: Image, values: Dictionary) -> Dictionary:
	var start := Time.get_ticks_usec()
	var outcome := Convert.convert(image, values)
	if not outcome.has("picture"):
		_check(false, label + " completes: " + str(outcome))
		return {"picture": image, "detail_size": image.get_size(), "count": -1, "original_size": image.get_size()}
	print("%s: %s → %s → %s, %d colors, %.2f s, peak %.1f MiB" % [label, outcome.original_size, outcome.detail_size, outcome.size,
		outcome.count, (Time.get_ticks_usec() - start) / 1000000.0, OS.get_static_memory_peak_usage() / 1048576.0])
	return outcome


func _map_metrics(source: Image, before: Image, matched: Image, after: Image) -> void:
	var totals := PackedInt64Array([0, 0, 0])
	var original_land := 0
	var kept := PackedInt64Array([0, 0, 0])
	for y in range(0, source.get_height(), 2):
		for x in range(0, source.get_width(), 2):
			var color := source.get_pixel(x, y)
			var land := _family(color)
			original_land += 1 if land else 0
			for index in 3:
				var version: Image = [before, matched, after][index]
				var pixel := version.get_pixel(x, y)
				totals[index] += _rgb_error(color, pixel)
				if land and _family(pixel) == land:
					kept[index] += 1
	var sampled := float(ceili(source.get_width() / 2.0) * ceili(source.get_height() / 2.0))
	print("Map V1 / V2 matched / V2 full sampled mean absolute RGB channel error: %.2f / %.2f / %.2f" % [
		totals[0] / sampled / 3, totals[1] / sampled / 3, totals[2] / sampled / 3])
	print("Map V1 / V2 matched / V2 full correct warm and green families: %s out of %d" % [Array(kept), original_land])
	_check(kept[2] > kept[0] and totals[2] < totals[0], "full-resolution palette improves map family and pixel error measurements")


func _family(color: Color) -> int:
	if color.s < 0.16 or color.v < 0.07:
		return 0
	if color.h >= 0.18 and color.h < 0.48:
		return 1
	if color.h >= 0.035 and color.h < 0.18:
		return 2
	return 0


func _gold(image: Image) -> int:
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).r8 > 154:
				total += 1
	return total


func _rgb_error(a: Color, b: Color) -> int:
	return absi(a.r8 - b.r8) + absi(a.g8 - b.g8) + absi(a.b8 - b.b8)


func _load(name: String, absolute := false) -> Image:
	var path := name if absolute else samples.path_join(name)
	var opened := Art.open_picture(path)
	_check(opened.has("image"), "decode " + path.get_file())
	return opened.get("image")


func _sheet(name: String, first: Image, second: Image, third: Image) -> void:
	var wide := mini(480, first.get_width())
	var high := mini(550, roundi(first.get_height() * float(wide) / first.get_width()))
	wide = roundi(first.get_width() * float(high) / first.get_height())
	var board := Artwork.blank(Vector2i(wide * 3 + 8, high))
	board.fill(Color("#202633"))
	for index in 3:
		var sample: Image = [first, second, third][index].duplicate()
		sample.resize(wide, high, Image.INTERPOLATE_NEAREST)
		board.blit_rect(sample, Rect2i(Vector2i.ZERO, sample.get_size()), Vector2i(index * (wide + 4), 0))
	board.save_jpg(output.path_join(name + "-comparison.jpg"), 0.94)


func _workspace(fallback: Image) -> void:
	studio = Studio.instantiate()
	studio.set("personal_folder", output.path_join("personal"))
	root.add_child(studio)
	await process_frame
	work = studio.get("_assisted")
	work.cloud.simulated_transport = func(_endpoint: String, _body: PackedByteArray) -> Dictionary:
		traffic += 1
		return {}
	studio.call("_show_conversion")
	var source := _load("world-793x426.png") if not samples.is_empty() else fallback
	var protected_source := samples.path_join("world-793x426.png") if not samples.is_empty() else output.path_join("original.png")
	if samples.is_empty():
		source.save_png(protected_source)
	var source_hash := FileAccess.get_sha256(protected_source)
	work.set_source(source, "Physical world map" if not samples.is_empty() else "Small color regions", protected_source)
	var control := work._conversion
	_check(control.keep_detail.button_pressed and control.detail_size() == source.get_size() and control.color_mode.selected == 0
		and work._drawing_size() == source.get_size(), "opening a picture initializes original detail, colors, and both finished dimensions")
	work._convert()
	await _idle()
	_check(work.prepared != null and work.prepared.get_data() == source.get_data() and traffic == 0, "local preview uses original pixels and sends no request")
	if not work.prepared:
		return
	await _capture("01-default-preservation")
	control.style_mode.select(2)
	control.style_mode.item_selected.emit(2)
	_check(control.detail_size() != source.get_size() and work._stale_conversion() and work._accept_new.disabled, "a style changes actual options and gates an earlier result")
	control.keep_detail.button_pressed = false
	control.lock_ratio.button_pressed = false
	control.detail_width.value = 401
	control.detail_height.value = 215
	control.color_mode.select(3)
	control.color_mode.item_selected.emit(3)
	work._width.value = 793
	work._height.value = 426
	work._fit.select(0)
	work._convert()
	await _idle()
	_check(work.prepared != null and work.prepared.get_size() == Vector2i(793, 426) and work.result_job.conversion_detail == [401, 215], "preview retains exact independent working dimensions and finished size")
	if not work.prepared or work._stale_conversion():
		return
	var finished := work.prepared.get_data()
	var library_entry: Dictionary = work.store.results[0]
	work._restore_result(library_entry)
	_check(not work._stale_conversion() and work.prepared.get_data() == finished and control.detail_size() == Vector2i(401, 215)
		and work.result_job.source_path == protected_source, "history preserves the recorded dimensions, exact result, and original-file protection")
	work._zoom_inspection(0.0, 1.0)
	_check(work._before._scale == 1.0 and work._after._scale == 1.0, "100 percent shows both sides at matching scale")
	work._move_inspection(2.0, Vector2(0.31, 0.53))
	_check(work._before._center == work._after._center and work._before._scale == work._after._scale, "both previews share pan and zoom")
	work._flip_comparison()
	_check(work._after._source == work.pictures[0], "comparison switches the right pane to the original at the same camera")
	work._flip_comparison()
	work._reset_inspection()
	await _capture("02-map-converted-and-compared")
	control.open_advanced()
	if is_instance_valid(control._advanced):
		await _capture("03-advanced-conversion-controls")
		control._close_advanced()
		await process_frame
	work._start_sample(false)
	work._picked_conversion_color(source.get_pixel(source.get_width() / 2, source.get_height() / 2))
	_check(control.lock_colors.size() == 1 and not work._before.pick_color and work._accept_new.disabled, "picking from the original protects color and invalidates the earlier rendition")
	work._convert()
	work._width.value = 785
	await _idle()
	_check(work._stale_conversion() and work._accept_new.disabled, "changes during background work reject the old preview")
	work._convert()
	work._cancel()
	await _idle()
	_check("stopped" in work._status.text and work._accept_new.disabled, "Cancel leaves the old settings gated")
	work._convert()
	await _idle()
	var kept := work.prepared.get_data() if work.prepared else PackedByteArray()
	work._open_new()
	await process_frame
	var doc: Artwork = studio.get("document")
	_check(doc != null and doc.dimensions == Vector2i(785, 426) and doc.composite().get_data() == kept, "accepted result opens as independent editable pixels matching the preview")
	if doc:
		var saved := output.path_join("converted-artwork.pixelstudio")
		_check(doc.save_project(saved) == OK and Artwork.load_project(saved).has("document"), "save and reopen converted editable work")
		var png := output.path_join("converted-artwork.png")
		_check(doc.composite().save_png(png) == OK and Art.open_picture(png).image.get_data() == kept, "save finished PNG with preview-identical pixels")
		studio.call("_show_conversion")
		work._reject_result()
		_check(studio.get("document") == doc and doc.composite().get_data() == kept, "reject a preview without mutating the existing drawing")
		var first: Image = doc.layers[0].image
		var first_pixels := first.get_data()
		work.set_source(source, "Original picture", protected_source)
		work._convert()
		await _idle()
		work._add_layer()
		_check(doc.layers.size() == 2 and doc.layers[0].image.get_data() == first_pixels and protected_source in doc.protected_images,
			"adding a conversion creates an independent layer and keeps the original file protected")
		_check(FileAccess.get_sha256(protected_source) == source_hash, "normal previews, history, and editor operations preserve the source file")
	studio.queue_free()
	await process_frame


func _idle() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while (not work.active.is_empty() or work._work) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(work.active.is_empty() and work._work == null, "studio remains responsive while conversion and local history finish")


func _capture(name: String) -> void:
	if desktop:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(output.path_join(name + ".jpg"), 0.91)


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL V2 conversion: ", message)
