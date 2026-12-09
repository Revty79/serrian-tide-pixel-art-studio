extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/component_art.gd")
const Details = preload("res://src/component_details.gd")
const Library = preload("res://src/component_library.gd")
const Selection = preload("res://src/art_selection.gd")
const Piece = preload("res://src/piece_dialog.gd")
const DetailsDialog = preload("res://src/component_editor.gd")
const Workflow = preload("res://src/component_workflow.gd")
const Profile = preload("res://src/character_profile.gd")
const Adjust = preload("res://src/art_operations.gd")
const PROMPT := "Single alien plant game sprite, one coral-pink blossom and three dark emerald leaves in a small ochre clay pot, centered, entire object, chunky crisp pixel art, plain light blue background, no ground shadow or text"

var _studio: Control
var _components: Workflow
var _library: Library
var _folder: String
var _desktop := false
var _checks := 0
var _failures := 0
var _door := ""
var _building: Artwork
var _fixture := Image.create_empty(28, 20, false, Image.FORMAT_RGBA8)
var _calls := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_desktop = args.has("--desktop")
	_folder = ProjectSettings.globalize_path("res://build/pass-6-" + Crypto.new().generate_random_bytes(5).hex_encode())
	DirAccess.make_dir_recursive_absolute(_folder)
	print("Pass 6 output folder: ", _folder)
	_studio = Studio.instantiate()
	_studio.personal_folder = _folder.path_join("test-profile")
	_studio.preferences_path = ""
	_studio.creation_history_path = _folder.path_join("history")
	_studio.component_library_path = _folder.path_join("library")
	var model := _argument(args, "--model-dir")
	_studio.offline_ai_path = model if not model.is_empty() else _folder.path_join("offline")
	root.add_child(_studio)
	await process_frame
	_components = _studio._components
	_library = _components.library
	_engine()
	await _character()
	await _buildings()
	await _environment()
	await _portability()
	await _providers(args.has("--real"))
	await _capture("14-library")
	_studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 6: %d checks, %d failures. Godot tracked peak %.1f MiB." % [_checks, _failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if _failures == 0 else 1)


func _engine() -> void:
	var drawing := Artwork.new(Vector2i(40, 32))
	_rect(drawing, Rect2i(6, 4, 18, 18), "#6f768b")
	drawing.add_layer()
	drawing.rename_layer("Glazed detail")
	_rect(drawing, Rect2i(8, 7, 12, 12), Color(0.4, 0.65, 0.9, 0.5))
	var exact: Selection = Selection.polygon(PackedVector2Array([Vector2(8, 6), Vector2(23, 6), Vector2(8, 21)]), Rect2i(Vector2i.ZERO, drawing.dimensions))
	var before := drawing.composite().get_data()
	var extract := Art.extract(drawing, [0, 1], exact, true)
	_check(extract.has("document"), "copy irregular pixels from two chosen layers")
	if not extract.has("document"):
		return
	var piece: Artwork = extract.document
	var frame: Rect2i = extract.frame
	_check(piece.layers.size() == 2 and frame.size.x <= 15 and frame.size.y <= 15 and drawing.composite().get_data() == before, "crop empty space and preserve original and separate layers")
	var artwork := Details.clean({
		"id": Details.new_id(), "name": "Test ornament", "kind": "piece", "category": "Blue quarry curios",
		"collection": "Rainmarket", "tags": "glass, oddities", "description": "Original test artwork",
		"points": [_point("First joint", Vector2i(1, 1), "quarry-joint", 45.0)], "pivot": [2, 2], "default_position": [5, 6],
		"compatibility": ["body-42"], "confirmed": true, "style": "low-colour", "view": "turning left",
		"physical": {"width": 11.5, "height": 9.25, "unit": "metres"}
	}, piece.dimensions)
	var saved := _library.save_piece(piece, artwork)
	_check(saved.has("asset"), "save an independently editable layered component")
	if not saved.has("asset"):
		printerr(saved.error)
		return
	var reloaded := _library.open(artwork.id)
	_check(reloaded.has("document"), "open library piece by stable identity")
	if not reloaded.has("document"):
		printerr(reloaded.error)
		return
	var read: Artwork = reloaded.document
	_check(read.layers.size() == 2 and read.layers[1].image.get_pixel(1, 1).a8 in [127, 128], "version 4 preserves independent layers and partial alpha")
	_check(read.asset.physical == artwork.physical and read.asset.points == artwork.points and read.asset.pivot == [2, 2], "optional intended dimensions, pivot and directed connections round-trip")
	_check(_library.favorite(artwork.id, true) and _library.query("quarry", "Blue quarry curios", "Rainmarket", 1).size() == 1, "find arbitrary category and favorite by search")
	_library.mark_used(artwork.id)
	_check(_library.query("glass", "", "", 2).size() == 1, "used artwork is searchable in recent items")
	_check("Confirmed" in Details.compatibility(artwork, {"tags": ["body-42"]}) and Details.compatibility(artwork, {}) == "May need fitting" and Details.compatibility({}, {}) == "No fit information", "three compatibility states with no fitting restrictions")
	var edit := Art.settings(read.dimensions)
	edit.angle = 90
	edit.flip_y = true
	var shown := Adjust.transform(read.composite(), edit)
	var prepared := Art.transformed(read, edit, Vector2i.ZERO, shown.picture.get_size(), 1.0)
	var check_draw := Artwork.new(shown.picture.get_size())
	if prepared.has("layers"):
		check_draw.place_layers(prepared.layers, prepared.detail, Details.new_id())
	_check(check_draw.composite().get_data() == shown.picture.get_data(), "layered quarter-turn and flip reproduce the placement preview")
	var started := Time.get_ticks_msec()
	var large := Artwork.new(Vector2i(4096, 4096))
	var positioned := Art.transformed(read, Art.settings(read.dimensions), Vector2i(4081, 4060), large.dimensions, 1.0)
	_check(positioned.has("layers"), "compact placement at 4,096 pixels")
	if positioned.has("layers"):
		var group := Details.new_id()
		_check(large.place_layers(positioned.layers, positioned.detail, group).is_empty() and large.allocated_bytes() < 2048, "4,096 placement stores a compact independent pixel region")
		_check(large.undo() and large.group_layers(group).is_empty() and large.redo() and large.group_layers(group).size() == 2, "one undo restores or redoes all placed layers")
		var path := _folder.path_join("large.pixelstudio")
		_check(large.save_project(path) == OK, "save compact placement in maximum-size drawing")
		var reopened := Artwork.load_project(path)
		_check(reopened.has("document") and reopened.document.allocated_bytes() == large.allocated_bytes(), "large V4 drawing reopens with the same compact storage")
		print("4,096 compact place, undo, redo, save and reopen: %d ms; %d painted bytes." % [Time.get_ticks_msec() - started, large.allocated_bytes()])
	var tiny := Artwork.new(Vector2i(48, 40))
	var stack := Art.transformed(read, Art.settings(read.dimensions), Vector2i(4, 4), tiny.dimensions, 1)
	if stack.has("layers"):
		var first := Details.new_id()
		var second := Details.new_id()
		tiny.place_layers(stack.layers, stack.detail, first)
		var moved := Art.transformed(read, Art.settings(read.dimensions), Vector2i(25, 4), tiny.dimensions, 1)
		tiny.place_layers(moved.layers, moved.detail, second)
		var copy: Image = tiny.layers[tiny.group_layers(first)[0]].image
		var copy_bytes := copy.get_data()
		var reference: Image = tiny.layers[tiny.selected].image
		var begin := Time.get_ticks_msec()
		_check(tiny.begin_pixels(), "manual editor expands just the edited compact layer")
		tiny.paint_line(Vector2i(25, 4), Vector2i(25, 4), Color.RED)
		tiny.finish_pixels()
		_check(copy.get_data() == copy_bytes and tiny.layers[tiny.selected].image != reference, "manual edits cannot mutate another placed copy or shared pixels")
		_check(tiny.undo() and tiny.layers[tiny.selected].image == reference and tiny.redo(), "undo and redo retain compact or edited raster state")
		print("48 × 40 independent placed-layer stroke and undo/redo: %d ms." % (Time.get_ticks_msec() - begin))
	var at_limit := Artwork.new(Vector2i(24, 24))
	for _index in range(Artwork.MAX_LAYERS - 1):
		at_limit.add_layer()
	_check(not at_limit.place_layers(stack.layers, stack.detail, Details.new_id()).is_empty() and at_limit.layers.size() == Artwork.MAX_LAYERS, "layer limit rejects a multi-layer placement atomically")
	var fixture := Artwork.load_project("res://tests/fixtures/pass-1-two-layers.pixelstudio")
	_check(fixture.has("document") and fixture.document.layers.size() == 2, "original version 1 fixture still opens")


func _character() -> void:
	var base := Artwork.new(Vector2i(84, 100))
	base.title = "Iona of Bracken Vale"
	_poly(base, [[27, 85], [29, 51], [32, 43], [52, 43], [57, 53], [61, 85], [49, 83], [45, 92], [36, 92], [32, 83]], "#302a43")
	_poly(base, [[31, 80], [32, 55], [38, 47], [49, 47], [54, 55], [56, 79], [46, 80], [43, 88], [38, 88], [36, 80]], "#557d8b")
	_poly(base, [[29, 26], [34, 17], [47, 16], [55, 24], [56, 35], [50, 45], [35, 44], [29, 37]], "#684353")
	_poly(base, [[32, 27], [37, 19], [47, 20], [53, 27], [52, 35], [47, 42], [37, 41], [32, 35]], "#de9d77")
	_rect(base, Rect2i(37, 29, 2, 3), "#453041")
	_rect(base, Rect2i(48, 29, 2, 3), "#453041")
	_rect(base, Rect2i(41, 37, 5, 1), "#8a485a")
	_rect(base, Rect2i(23, 87, 17, 5), "#3b334a")
	_rect(base, Rect2i(43, 86, 18, 6), "#3b334a")
	var marks := [_point("Crown", Vector2i(42, 24), "crown"), _point("Collar", Vector2i(43, 49), "collar"), _point("Right hand", Vector2i(58, 67), "grip", 180)]
	var body_id := await _save_via_editor(base, "Vale body", "Woodland figures", marks, ["vale", "three-quarter"])
	if body_id.is_empty():
		return
	var hair := Artwork.new(Vector2i(35, 24))
	_poly(hair, [[0, 15], [4, 6], [13, 2], [28, 3], [34, 10], [33, 21], [26, 24], [24, 16], [15, 12], [7, 18]], "#542e44")
	_poly(hair, [[3, 13], [9, 5], [20, 3], [29, 6], [32, 12], [20, 9], [12, 12]], "#a55757")
	var hair_id := _stash(hair, "Fox-red braid", "Hair and braids", [_point("Under braid", Vector2i(17, 13), "crown")], ["vale"])
	var coat := Artwork.new(Vector2i(43, 42))
	_poly(coat, [[8, 4], [16, 0], [23, 2], [31, 1], [39, 18], [42, 38], [29, 41], [25, 33], [13, 41], [2, 36], [1, 14]], "#344654")
	_poly(coat, [[10, 6], [17, 3], [24, 6], [31, 4], [36, 17], [38, 34], [30, 37], [25, 28], [12, 37], [6, 33], [5, 15]], "#3c6871")
	_rect(coat, Rect2i(14, 10, 14, 3), "#e0aa75")
	_rect(coat, Rect2i(21, 19, 3, 4), "#edc587")
	var coat_id := _stash(coat, "Vale riding coat", "Handmade outerwear", [_point("Neckline", Vector2i(21, 7), "collar")], ["vale"])
	var staff := Artwork.new(Vector2i(16, 61))
	_line(staff, Vector2i(7, 8), Vector2i(9, 60), "#946551", 3)
	_poly(staff, [[2, 14], [1, 4], [6, 0], [13, 4], [15, 10], [10, 15]], "#d9a862")
	_rect(staff, Rect2i(5, 5, 5, 5), "#ffe5a6")
	var staff_id := _stash(staff, "Sunseed walking staff", "Road equipment", [_point("Grip", Vector2i(8, 34), "grip", 0)], ["vale"])
	_studio._show_demo_fashion()
	await process_frame
	_check(_studio._character.visible and _studio.character is Profile, "legacy Fashion Studio opens its example character")
	await _click(_studio._character.find_child("FashionOriginalBody", true, false) as Button)
	_check(_components.view.visible and _components.view.purpose == "body", "Fashion Studio opens the body library browser")
	_components.view.select_piece(body_id)
	await _capture("01-original-body-library")
	_components._library_action("body", body_id)
	await process_frame
	_check(_studio._workspace == "Fashion Studio" and _studio.document.asset.kind == "character" and _studio._editor.visible, "original body enters Fashion Studio's editable assembly")
	if _studio.document.asset.get("kind") != "character":
		return
	await _place(hair_id, Vector2i.ZERO, "crown", "02-connect-hair")
	await _place(coat_id, Vector2i.ZERO, "collar")
	await _place(staff_id, Vector2i.ZERO, "grip")
	var character: Artwork = _studio.document
	_check(character.placements.size() == 4, "original hair, clothing, and equipment retain independent pieces")
	await _capture("03-original-fashioned-character")
	var character_path := _folder.path_join("bracken-vale.pixelassembly")
	_studio._save_to(character_path, Callable())
	var frozen := character.composite().get_data()
	_studio._open_drawing(character_path)
	await process_frame
	var open: Artwork = _studio.document
	_check(_studio._workspace == "Fashion Studio" and open.composite().get_data() == frozen and open.placements.size() == 4, "editable original Fashion Studio assembly reopens")
	_studio._export_dialog()
	await _file(_folder.path_join("bracken-vale.png"))
	_check(Artwork.png_dimensions(FileAccess.get_file_as_bytes(_folder.path_join("bracken-vale.png"))) == character.dimensions, "Fashion Studio uses the transparent finished image export")
	var variant: Artwork = open.copy_for_variation()
	_check(variant.asset.id != open.asset.id and variant.placements.size() == open.placements.size(), "character variation preserves pieces with a new independent identity")
	var copied: String = variant.layers[variant.selected].group
	variant.show_group(copied, false)
	_check(variant.composite().get_data() != frozen and open.composite().get_data() == frozen, "changing the character variation preserves the original")


func _buildings() -> void:
	var wall := Artwork.new(Vector2i(71, 43))
	_rect(wall, Rect2i(0, 0, 71, 43), "#8e6a65")
	_rect(wall, Rect2i(2, 2, 67, 37), "#baa088")
	for y in [9, 17, 25, 33]:
		_rect(wall, Rect2i(2, y, 67, 1), "#a4877a")
		for x in range(3 + (y % 3) * 3, 65, 12):
			_rect(wall, Rect2i(x, y - 7, 1, 7), "#ad8e81")
	var wall_id := _stash(wall, "Rose-quartz wall", "Stone building parts", [_point("Roof edge", Vector2i(35, 1), "roof"), _point("Door opening", Vector2i(35, 41), "door")])
	var roof := Artwork.new(Vector2i(94, 29))
	_poly(roof, [[0, 27], [25, 3], [60, 0], [94, 27]], "#3c3449")
	_poly(roof, [[8, 24], [27, 6], [56, 3], [84, 24]], "#815367")
	for y in [10, 15, 21]:
		_rect(roof, Rect2i(29 - (y - 10) / 2, y, 28 + y / 2, 1), "#b07278")
	var roof_id := _stash(roof, "Mulberry roof", "Stone building parts", [_point("Roof bottom", Vector2i(47, 26), "roof")])
	var door := Artwork.new(Vector2i(20, 29))
	_poly(door, [[0, 29], [0, 9], [5, 1], [14, 1], [20, 9], [20, 29]], "#372d43")
	_poly(door, [[3, 28], [3, 10], [7, 4], [13, 4], [17, 10], [17, 28]], "#416977")
	_rect(door, Rect2i(12, 18, 3, 3), "#e2a96f")
	_door = _stash(door, "Arched tide door", "Openings", [_point("Threshold", Vector2i(10, 28), "door")])
	var pane := Artwork.new(Vector2i(16, 15))
	_rect(pane, Rect2i(0, 1, 16, 14), "#5d4859")
	_rect(pane, Rect2i(2, 3, 12, 10), "#e5bb86")
	_rect(pane, Rect2i(7, 3, 2, 10), "#8a605b")
	_rect(pane, Rect2i(2, 7, 12, 1), "#8a605b")
	var window := _stash(pane, "Amber crossbar window", "Openings")
	var crest := Artwork.new(Vector2i(12, 9))
	_poly(crest, [[0, 2], [6, 0], [12, 2], [10, 7], [6, 9], [2, 7]], "#deb382")
	_rect(crest, Rect2i(5, 2, 2, 4), "#7c5960")
	var sign_id := _stash(crest, "Stone guild crest", "Facade decorations")
	var drawing := _blank("Tidewatch Hall", Vector2i(152, 106))
	_backdrop(drawing, "#465977", "#35495b", "#71858e")
	await _place(wall_id, Vector2i(40, 49))
	await _place(roof_id, Vector2i.ZERO, "roof", "04-connect-building-roof")
	await _place(_door, Vector2i.ZERO, "door")
	await _place(window, Vector2i(45, 62))
	await _place(window, Vector2i(91, 62))
	await _place(sign_id, Vector2i(70, 52))
	var other_pixels := drawing.composite().get_data()
	_check(drawing.placements.size() == 6, "assemble wall, door, roof, two reusable windows, and decoration")
	await _capture("05-tidewatch-hall")
	_components.action("save_assembly")
	var dialog := await _metadata()
	if dialog:
		dialog._save()
		await process_frame
	_check(drawing.asset.get("kind") == "assembly" and _library.open(drawing.asset.get("id", "")).has("document"), "save the building as a reusable layered assembly")
	_building = drawing
	var annex := _blank("The Ferry Annex", Vector2i(134, 101))
	_backdrop(annex, "#5c6680", "#4a5265", "#8b848f")
	await _place(wall_id, Vector2i(33, 53))
	await _place(roof_id, Vector2i(24, 30))
	await _place(_door, Vector2i(44, 67))
	await _place(window, Vector2i(73, 64))
	_check(annex.placements.size() == 4 and drawing.composite().get_data() == other_pixels, "reuse building parts in a different drawing without changing the hall")
	await _capture("06-ferry-annex")


func _environment() -> void:
	var tree := Artwork.new(Vector2i(32, 47))
	_rect(tree, Rect2i(14, 30, 5, 17), "#674a52")
	_poly(tree, [[0, 33], [6, 24], [4, 24], [9, 17], [8, 17], [16, 1], [24, 16], [22, 17], [29, 25], [26, 25], [32, 33]], "#2f5158")
	_poly(tree, [[3, 29], [9, 22], [12, 14], [16, 5], [19, 18], [17, 23], [17, 31]], "#54807b")
	tree.add_layer()
	tree.rename_layer("Light on needles")
	_rect(tree, Rect2i(11, 22, 6, 1), "#8ca696")
	var tree_id := _stash(tree, "Pale cypress", "Marsh trees")
	var rock := Artwork.new(Vector2i(19, 13))
	_poly(rock, [[0, 11], [2, 5], [8, 1], [15, 3], [19, 8], [18, 13], [3, 13]], "#55576f")
	_poly(rock, [[3, 7], [9, 2], [15, 4], [17, 7], [10, 8]], "#969099")
	var rock_id := _stash(rock, "Shale bank stone", "Wetland stone")
	var sedge := Artwork.new(Vector2i(15, 13))
	for x in [1, 4, 7, 11, 13]:
		_line(sedge, Vector2i(7, 12), Vector2i(x, abs(x - 7)), "#b5be83", 1)
	var sedge_id := _stash(sedge, "Pond sedge", "Wetland plants")
	var drawing := _blank("Silver Sedge Pool", Vector2i(152, 101))
	_backdrop(drawing, "#59677e", "#386477", "#7695a1")
	await _place(tree_id, Vector2i(15, 27))
	_components.action("copy_placed")
	var duplicate := await _preview()
	if duplicate:
		duplicate._set_position(Vector2i(38, 36))
		duplicate.inputs.width.value = 25
		await _apply_placement(duplicate)
	_components.action("recolor_placed")
	var palette := await _preview()
	if palette:
		palette.inputs.hue.value = -24
		palette.inputs.brightness.value = 8
		await _apply_placement(palette)
	await _place(rock_id, Vector2i(99, 70))
	await _place(sedge_id, Vector2i(115, 78))
	await _place(sedge_id, Vector2i(70, 82))
	_check(drawing.placements.size() == 5 and drawing.layers.size() == 8, "duplicate and recolor a two-layer tree independently among landscape pieces (%d pieces, %d layers)" % [drawing.placements.size(), drawing.layers.size()])
	await _capture("07-sedge-pool")
	_studio._export_dialog()
	await _file(_folder.path_join("sedge-pool.png"))
	_components._library_action("png", tree_id)
	await _file(_folder.path_join("cypress.png"))
	_check(FileAccess.file_exists(_folder.path_join("sedge-pool.png")) and Artwork.png_dimensions(FileAccess.get_file_as_bytes(_folder.path_join("cypress.png"))) == tree.dimensions, "export the full landscape and one separate component")
	var frozen := drawing.composite().get_data()
	var other := _blank("North Reach", Vector2i(120, 90))
	_backdrop(other, "#685f78", "#435464", "#9991a0")
	await _place(tree_id, Vector2i(74, 28))
	await _place(rock_id, Vector2i(20, 72))
	await _place(sedge_id, Vector2i(49, 73))
	_check(other.placements.size() == 3 and drawing.composite().get_data() == frozen, "reuse the same landscape pieces in a completely independent drawing")
	await _capture("08-north-reach")


func _portability() -> void:
	if not _building or _door.is_empty():
		_check(false, "building available for portability walkthrough")
		return
	var transfer := _folder.path_join("transferred-on-its-own")
	DirAccess.make_dir_recursive_absolute(transfer)
	var assembly_file := transfer.path_join("tidewatch.pixelassembly")
	var door_file := transfer.path_join("tide-door.pixelpiece")
	_check(_library.export_file(_door, door_file).is_empty() and _library.export_file(_building.asset.id, assembly_file).is_empty(), "write independent portable files")
	var copy_library := Library.new(transfer.path_join("fresh-library"))
	var imported := copy_library.import_file(door_file)
	_check(imported.has("asset") and imported.asset.id == _door and copy_library.open(_door).has("document"), "a fresh local library imports the same stable identity")
	_check(copy_library.import_file(door_file).get("duplicate", false) and copy_library.import_file(door_file, true).has("asset"), "duplicate ID import offers a separate artwork version")
	_studio._open_drawing(assembly_file)
	await process_frame
	var assembled: Artwork = _studio.document
	var untouched := assembled.composite().get_data()
	_check(assembled.placements.size() == 6 and untouched == _building.composite().get_data(), "portable assembly opens with embedded independent copies and connections")
	var opened := _library.open(_door)
	if not opened.has("document"):
		return
	var newer: Artwork = opened.document
	var before_revision: int = newer.asset.revision
	_rect(newer, Rect2i(4, 13, 12, 12), "#ae6949")
	_check(_library.save_piece(newer, newer.asset, before_revision).has("asset") and newer.asset.revision == before_revision + 1, "editing the original library piece creates a new revision")
	_check(_library.save_piece(newer, newer.asset, before_revision).has("error"), "a stale original edit cannot overwrite the new revision")
	_check(assembled.composite().get_data() == untouched and (Artwork.load_project(assembly_file).document as Artwork).composite().get_data() == untouched, "source revision change leaves the running and saved assemblies unchanged")
	var door_group := ""
	for id in assembled.placements:
		if assembled.placements[id].source == _door:
			door_group = id
			break
	_check(not door_group.is_empty(), "the assembly preserves stable source links")
	if door_group.is_empty():
		return
	_studio._editor._select_layer(assembled.group_layers(door_group)[0])
	_components.action("update_placed")
	var update := await _preview()
	if not update:
		return
	await _capture("09-preview-library-update")
	update._review_apply()
	await process_frame
	_check(is_instance_valid(update._confirm) and assembled.composite().get_data() == untouched, "an explicit confirmation protects an assembled copy from a source revision")
	if is_instance_valid(update._confirm):
		update._confirm.confirmed.emit()
	await _wait_placement()
	_check(assembled.composite().get_data() != untouched and assembled.placements[door_group].revision == before_revision + 1, "approved update applies just the chosen library revision")
	_check(assembled.undo() and assembled.composite().get_data() == untouched and assembled.redo(), "explicit update is undoable and redoable")
	_check(_library.remove(_door).is_empty() and _library.open(_door).has("error"), "safe deletion removes the source from the library")
	var missing := Artwork.load_project(assembly_file)
	_check(missing.has("document") and missing.document.composite().get_data() == untouched, "saved assembly reopens after its library source is deleted")
	_check(FileAccess.file_exists(transfer.path_join("tide-door.pixelpiece")), "portable exported piece remains intact after local deletion")
	await _capture("10-portable-assembly")
	var corrupt := transfer.path_join("broken.pixelpiece")
	Artwork.write_local(corrupt, "PIXART4\n".to_utf8_buffer())
	_check(copy_library.import_file(corrupt).has("error"), "truncated portable project rejected")
	var unsupported := transfer.path_join("future.pixelpiece")
	var write := FileAccess.open(unsupported, FileAccess.WRITE)
	var bad := JSON.stringify({"format": Artwork.FORMAT, "version": 99}).to_utf8_buffer()
	write.store_buffer(Artwork.COMPONENT_HEADER.to_ascii_buffer())
	write.store_32(bad.size())
	write.store_buffer(bad)
	write.close()
	_check(copy_library.import_file(unsupported).has("error"), "unsupported newer portable version rejected")


func _providers(real: bool) -> void:
	var view = _studio._assisted
	view.leave_layer_request()
	view._clear_pictures()
	view.options = {}
	view._set_mode(0)
	view._pick_provider(0)
	view.cloud.connect_key("simulation-only-key")
	view.cloud.simulated_transport = _simulated
	view.store.set_allowance(2000000)
	view._prompt.text = "Test simulated reusable artwork workflow"
	_studio._show_workspace("Create Artwork")
	view._confirm_request()
	await process_frame
	var review := _window("Review your OpenAI request")
	_check(review != null and _calls == 0, "simulated online component work still requires each approval")
	if review:
		review.confirmed.emit()
	await _until(func() -> bool: return view.active.is_empty() and view._work == null, 20000, "simulated generation and history finish")
	_check(_calls == 1 and view.result_job.get("simulated", false), "shared generated preview uses labeled simulated transport")
	view._select_offline_model("sd15")
	if not real:
		view._confirm_request()
		_check(view.active.is_empty() and _calls == 1, "offline model absence does not cause a paid online fallback")
	view.cloud.disconnect_key()
	view.cloud.simulated_transport = Callable()
	if not real:
		_components.browse()
		return
	var provider = view.provider
	_check(provider.ready_to_create(), "existing SD 1.5 and Vulkan are ready for true component generation")
	if not provider.ready_to_create():
		return
	var charges: int = view.store.calls.size()
	view._prompt.text = PROMPT
	var job: Dictionary = view._job()
	job.seed = 49177
	job.quality = 1
	view._submit(job, provider, 0)
	_studio._show_workspace("Draw Artwork")
	await process_frame
	_check(not view.active.is_empty() and _studio._editor.visible, "desktop remains responsive while the local component generates")
	await _until(func() -> bool: return view.active.is_empty() and view._work == null, 240000, "real local generation finishes")
	_check(view.result != null and view.result_job.get("provider") == "sd15", "real local image arrives in the shared creation preview")
	if view.result_job.get("provider") != "sd15":
		printerr(view._status.text)
		return
	print("Real in-app offline piece: %s, %.2f s, %s." % [provider.last_device, provider.last_elapsed_ms / 1000.0, view.result.get_size()])
	view.result.save_png(_folder.path_join("offline-plant-source.png"))
	var existing := _blank("Midnight Conservatory", Vector2i(160, 125))
	_backdrop(existing, "#354658", "#455461", "#697b82")
	_rect(existing, Rect2i(56, 95, 48, 8), "#7c666d")
	_rect(existing, Rect2i(61, 103, 38, 13), "#4f475b")
	var existing_pixels := existing.composite().get_data()
	existing.mark_clean()
	_studio._show_workspace("Create Artwork")
	await _capture("11-real-offline-source")
	await _click(view.find_child("AssistReusablePiece", true, false) as Button)
	var prepare := await _preview()
	if not prepare:
		return
	prepare._name.text = "Coral star nursery pot"
	prepare.inputs.width.value = 80
	prepare._sample(Vector2i(9, 9))
	prepare.inputs.isolate.button_pressed = true
	prepare.inputs.connected.button_pressed = false
	prepare.inputs.tolerance.value = 23
	await _preview_ready(prepare)
	await _capture("12-isolate-generated-piece")
	prepare._review_apply()
	await process_frame
	await process_frame
	var generated: Artwork = _studio.document
	_check(generated != existing and generated.asset.get("origin") == "AI-generated artwork", "the real result opens as a reusable editable draft")
	if generated == existing:
		return
	var ink := generated.composite()
	_check(ink.get_used_rect().has_area() and ink.get_pixel(0, 0).a < 1.0, "local isolation keeps painted artwork and transparent background")
	_rect(generated, Rect2i(38, 68, 3, 1), "#ffe1a9")
	_components.edit_details()
	var dialog := await _metadata()
	if not dialog:
		return
	dialog.fields.category.text = "Alien conservatory plants"
	dialog._save()
	await process_frame
	var id: String = generated.asset.id
	_check(_library.open(id).has("document"), "save the real generated component with editable pixels")
	_components._open_saved(id, false)
	var revision: int = _studio.document.asset.revision
	_rect(_studio.document, Rect2i(41, 68, 2, 1), "#ffd121")
	_components.edit_details()
	var edited := await _metadata()
	if edited:
		edited._save()
	await process_frame
	_check(_studio.document.asset.revision == revision + 1, "reopen and edit the saved offline component")
	_components._open_saved(id, true)
	_check(_studio.document.asset.id != id, "make an independent offline component variation")
	_components.edit_details()
	var version := await _metadata()
	if version:
		version._save()
	await process_frame
	_studio._install_document(existing)
	await _place(id, Vector2i(41, 17))
	_check(existing.placements.size() == 1, "reuse the earlier offline result in an independently created drawing")
	if not existing.placements.is_empty():
		existing.show_group(existing.placements.keys()[0], false)
		_check(existing.composite().get_data() == existing_pixels, "offline piece leaves surrounding drawn artwork byte-identical")
		existing.show_group(existing.placements.keys()[0], true)
		_studio._editor._refresh_layers()
	_check(view.store.calls.size() == charges and _calls == 1 and not view.cloud.ready_to_create(), "reusing the saved piece issues no new AI request or credit entry")
	await _capture("13-offline-piece-in-drawing")
	_components.browse()


func _simulated(_endpoint: String, _data: PackedByteArray) -> Dictionary:
	_calls += 1
	_fixture.fill(Color.MEDIUM_PURPLE)
	var reply := {"data": [{"b64_json": Marshalls.raw_to_base64(_fixture.save_png_to_buffer())}], "usage": {"output_tokens": 10}}
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify(reply).to_utf8_buffer()}


func _save_via_editor(drawing: Artwork, caption: String, category: String, marks: Array, tags: Array) -> String:
	_studio._install_document(drawing)
	_components.edit_details()
	var dialog := await _metadata()
	if not dialog:
		return ""
	dialog.fields.name.text = caption
	dialog.fields.category.text = category
	dialog.fields.tags.text = ", ".join(tags)
	dialog.fields.view.text = "Three-quarter view"
	dialog._tabs.current_tab = 1
	for mark in marks:
		dialog._point_index = -1
		dialog._mark(Details.pair(mark.pixel))
		dialog._point_name.text = mark.name
		dialog._point_name.text_changed.emit(mark.name)
		dialog._point_match.text = mark.match
		dialog._point_match.text_changed.emit(mark.match)
		dialog._direction.value = mark.direction
	_check(dialog._points.size() == marks.size(), "visually mark and name arbitrary connection points")
	await _capture("00-mark-original-body")
	dialog._save()
	await process_frame
	_check(not drawing.asset.is_empty() and _library.open(drawing.asset.id).has("document"), "artwork details editor saves the original body")
	return drawing.asset.get("id", "")


func _place(id: String, at: Vector2i, connection := "", capture := "") -> void:
	if id.is_empty():
		_check(false, "piece available in the library")
		return
	_components.browse()
	await process_frame
	_components.view.select_piece(id)
	_components._library_action("place", id)
	var dialog := await _preview()
	if not dialog:
		return
	if connection.is_empty():
		dialog._set_position(at)
	else:
		var picker := dialog.find_child("SourceConnection", true, false) as OptionButton
		var card := _library.record(id)
		var source: Dictionary = {}
		for mark in card.asset.points:
			if mark.match == connection:
				source = mark
				break
		var target: Dictionary = {}
		for mark in _components._target_points(_studio.document, ""):
			if mark.match == connection:
				target = mark
				break
		_check(picker != null and not source.is_empty() and not target.is_empty(), "compatible connection points are offered in the visual placement preview")
		if not source.is_empty() and not target.is_empty():
			_components._connect_points(dialog, source, target, false)
			_check(dialog._position() + Details.pair(source.pixel) == Details.pair(target.pixel), "chosen connection pixels align exactly")
	if not capture.is_empty():
		await _preview_ready(dialog)
		await _capture(capture)
	await _apply_placement(dialog)


func _stash(drawing: Artwork, name: String, category: String, points: Array = [], fit: Array = []) -> String:
	var values := {"id": Details.new_id(), "kind": "piece", "name": name, "category": category, "points": points, "compatibility": fit, "confirmed": not fit.is_empty()}
	var saved := _library.save_piece(drawing, values)
	_check(saved.has("asset"), "save original reusable artwork " + name)
	return saved.asset.id if saved.has("asset") else ""


func _blank(name: String, dimensions: Vector2i) -> Artwork:
	var drawing := Artwork.new(dimensions)
	drawing.title = name
	_studio._install_document(drawing)
	return drawing


func _backdrop(drawing: Artwork, sky: String, ground: String, detail: String) -> void:
	var size := drawing.dimensions
	_rect(drawing, Rect2i(Vector2i.ZERO, size), sky)
	_rect(drawing, Rect2i(0, size.y / 2, size.x, size.y - size.y / 2), ground)
	for y in range(size.y / 2 + 5, size.y - 3, 7):
		_rect(drawing, Rect2i((y * 11) % (size.x - 26), y, 18 + y % 8, 1), detail)
	drawing.rename_layer("Painted setting")
	_studio._editor._refresh_layers()


func _point(name: String, position: Vector2i, joint: String, angle := 0.0) -> Dictionary:
	return {"name": name, "pixel": Details.packed(position), "match": joint, "direction": angle}


func _rect(drawing: Artwork, area: Rect2i, color: Variant) -> void:
	if drawing.begin_pixels():
		drawing.paint_rectangle(area.position, area.end - Vector2i.ONE, Color(color), true)
		drawing.finish_pixels()


func _line(drawing: Artwork, first: Vector2i, last: Vector2i, color: String, size: int) -> void:
	if drawing.begin_pixels():
		drawing.paint_line(first, last, Color(color), size)
		drawing.finish_pixels()


func _poly(drawing: Artwork, vertices: Array, color: String) -> void:
	var points := PackedVector2Array()
	for vertex in vertices:
		points.append(Vector2(vertex[0], vertex[1]))
	if drawing.begin_pixels():
		drawing.paint_coverage(Selection.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)), Color(color))
		drawing.finish_pixels()


func _metadata() -> DetailsDialog:
	await process_frame
	for child in _studio.get_children():
		if child is DetailsDialog and child.visible and not child.is_queued_for_deletion():
			return child
	_check(false, "reusable artwork details dialog opens")
	return null


func _preview() -> Piece:
	await process_frame
	for child in _studio.get_children():
		if child is Piece and child.visible and not child.is_queued_for_deletion():
			await _preview_ready(child)
			return child
	_check(false, "placement preview opens")
	return null


func _preview_ready(dialog: Piece) -> void:
	await _until(func() -> bool: return not dialog._dirty and dialog._worker == null, 15000, "placement preview finishes")
	_check(dialog.picture != null, "placement preview contains usable pixels")


func _apply_placement(dialog: Piece) -> void:
	await _preview_ready(dialog)
	var revision: int = _studio.document.revision_number()
	await _click(dialog.get_ok_button(), dialog)
	if is_instance_valid(dialog) and is_instance_valid(dialog._confirm):
		await _click(dialog._confirm.get_ok_button(), dialog._confirm)
	await _wait_placement()
	_check(_studio.document.revision_number() != revision, "placement is accepted as one new drawing revision")


func _wait_placement() -> void:
	await _until(func() -> bool: return _components._worker == null, 25000, "editable layer placement completes")
	await process_frame


func _click(button: Button, window: Window = null) -> void:
	if not button:
		_check(false, "control is present")
		return
	if not _desktop:
		button.pressed.emit()
		await process_frame
		return
	await process_frame
	var at := button.get_global_rect().get_center()
	_check((window.get_visible_rect() if window else root.get_visible_rect()).has_point(at), "control is reachable on this desktop")
	if window:
		button.pressed.emit()
		await process_frame
		return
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


func _capture(name: String) -> void:
	if not _desktop:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image and image.save_jpg(_folder.path_join(name + ".jpg"), 0.92) == OK, "capture " + name)


func _file(path: String) -> void:
	await process_frame
	for child in _studio.get_children():
		if child is FileDialog and child.visible:
			child.file_selected.emit(path)
			await process_frame
			return
	_check(false, "file chooser opens for " + path.get_file())


func _window(heading: String, where: Node = _studio) -> Window:
	for child in where.get_children():
		if child is Window and child.visible and child.title == heading:
			return child
		var nested := _window(heading, child)
		if nested:
			return nested
	return null


func _until(predicate: Callable, timeout: int, label: String) -> void:
	var stop := Time.get_ticks_msec() + timeout
	while not predicate.call() and Time.get_ticks_msec() < stop:
		await process_frame
	_check(predicate.call(), label)


func _check(okay: bool, caption: String) -> void:
	_checks += 1
	if not okay:
		_failures += 1
		printerr("FAIL: ", caption)


func _argument(args: Array, label: String) -> String:
	var at := args.find(label)
	return args[at + 1] if at >= 0 and at + 1 < args.size() else ""
