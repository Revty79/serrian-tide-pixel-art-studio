extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Details = preload("res://src/component_details.gd")
const Selection = preload("res://src/art_selection.gd")
const Project = preload("res://src/specialty_project.gd")
const Work = preload("res://src/specialty_workflow.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const Export = preload("res://src/specialty_exports.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Files = preload("res://src/animation_files.gd")
const Piece = preload("res://src/piece_dialog.gd")
const View = preload("res://src/specialty_view.gd")
const SD_PROMPT := "One small fantasy copper lantern with a teal glass flame, three-quarter view, bold readable outline, hand-pixelled game prop, centered and separated from a perfectly flat dark purple background, no letters"
const GRASS := "#567756"
const SOIL := "#866249"
const WATER := "#346c86"
const CREAM := "#eac58e"

var studio: Control
var work: Work
var view: View
var folder: String
var desktop := false
var checks := 0
var failures := 0
var online_hits := 0
var character: Artwork
var terrain: Artwork
var light_motion: Motion


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	desktop = args.has("--desktop")
	folder = ProjectSettings.globalize_path("res://build/pass-8-" + Crypto.new().generate_random_bytes(5).hex_encode())
	DirAccess.make_dir_recursive_absolute(folder)
	print("Pass 8 output folder: ", folder)
	studio = Studio.instantiate()
	studio.personal_folder = folder.path_join("test-profile")
	studio.preferences_path = ""
	studio.component_library_path = folder.path_join("library")
	studio.creation_history_path = folder.path_join("history")
	var model := _argument(args, "--model-dir")
	studio.offline_ai_path = model if not model.is_empty() else folder.path_join("offline")
	root.add_child(studio)
	await process_frame
	work = studio._specialty
	view = work.view
	_engine()
	await _navigation()
	await _terrain()
	await _sections()
	await _building()
	await _characters()
	await _equipment()
	await _effects()
	await _interface()
	await _ai(args.has("--real"))
	studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 8: %d checks, %d failures. Godot tracked peak %.1f MiB." % [checks, failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if failures == 0 else 1)


func _engine() -> void:
	var blank := Artwork.new(Vector2i(12, 9))
	_fill(blank, Rect2i(3, 4, 2, 2), "#ffcf92")
	var before := blank.composite().get_data()
	_check(blank.begin_pixels(), "begin an ordinary editable stroke")
	blank.paint_line(Vector2i(11, 2), Vector2i(13, 2), Color.RED, 1, Vector2i(1, 0))
	blank.finish_pixels()
	_check(blank.sample_color(Vector2i(11, 2)) == Color.RED and blank.sample_color(Vector2i(0, 2)) == Color.RED and blank.sample_color(Vector2i(1, 2)) == Color.RED, "pencil continues across only enabled edges")
	_check(blank.undo() and blank.composite().get_data() == before and blank.redo(), "wrapped stroke supports drawing Undo and Redo")
	blank.begin_pixels()
	blank.paint_line(Vector2i.ZERO, Vector2i.ZERO, Color.BLUE, 1, Vector2i.ONE, true, false)
	blank.finish_pixels()
	_check(blank.sample_color(Vector2i(11, 8)) == Color.BLUE and blank.sample_color(Vector2i(0, 8)) == Color.BLUE, "opposite edges share corner edits without moving other pixels")
	_fill(blank, Rect2i(0, 4, 1, 1), "#f8bd76")
	_check(Pixels.edge_marks(blank, true).size() > 0, "edge comparison notices a visible hard boundary")
	var shifted := Work._shifted_copy(blank, Vector2i(6, 4))
	_check(shifted.has("drawing"), "shift creates an independent layered copy")
	if shifted.has("drawing"):
		var from: Image = blank.composite()
		var to: Image = shifted.drawing.composite()
		_check(to.get_data() == Pixels.wrap_image(from, Vector2i(6, 4)).get_data() and Pixels.wrap_image(to, Vector2i(-6, -4)).get_data() == from.get_data(), "texture shift wraps exact source pixels including transparency")
	var split := Pixels.split_grid(Vector2i(17, 11), 3, 2)
	_check(split.size() == 6 and split[0].size == Vector2i(5, 5) and split[-1].end == Vector2i(17, 11), "uneven dimensions divide exactly without gaps")
	var panel := Artwork.blank(Vector2i(5, 5))
	panel.fill(Color.TEAL)
	panel.set_pixel(0, 0, Color.TOMATO)
	panel.set_pixel(4, 4, Color.YELLOW)
	panel.set_pixel(2, 1, Color.TRANSPARENT)
	var wide := Pixels.panel_picture(panel, Vector2i(13, 8), [1, 1, 1, 1], true, true)
	_check(wide and wide.get_pixel(0, 0) == Color.TOMATO and wide.get_pixel(12, 7) == Color.YELLOW and wide.get_pixel(2, 1).a == 0 and wide.get_pixel(5, 1).a == 0, "resized frame keeps corner pixels and repeats transparent center pixels")
	_check(not Pixels.panel_picture(panel, Vector2i(2, 8), [1, 1, 1, 1], false, false), "target with no center is rejected")
	var source := Artwork.blank(Vector2i(40, 24))
	source.fill_rect(Rect2i(1, 1, 18, 8), Color.BEIGE)
	source.fill_rect(Rect2i(21, 1, 18, 8), Color.ORANGE)
	var cells := Files.grid_cells(source.get_size(), Vector2i(18, 8), 2, 1, Vector2i.ONE, Vector2i(2, 0), false, false)
	var imported := Work._tiles_from_sheet(source, cells, "Sheet")
	_check(imported.records.size() == 2 and imported.size == Vector2i(18, 8), "grid import respects rectangular cells, margins, and spacing")
	var collection := Project.new()
	_check(collection.add_tiles_at_size(imported.records, imported.size), "choose a rectangular size and import tiles as one undo action")
	_check(collection.undo() and collection.tile_size == Vector2i(32, 32) and collection.redo() and collection.tile_size == Vector2i(18, 8), "Undo and Redo preserve the tile size change together with the import")
	_check(not collection.add_tiles_at_size(imported.records, Vector2i(18, 9)), "reject mismatched import dimensions")
	var rows := collection.entries("tile")
	collection.change(rows[0].id, {"edges": ["rock", "rock", "rock", "rock"], "tag": "river"})
	collection.change(rows[1].id, {"edges": ["sand", "sand", "sand", "sand"], "tag": "dune"})
	collection.paint(Vector2i(1, 1), rows[0].id, "place")
	_check(not collection.paint(Vector2i(2, 1), rows[1].id, "place", true) and "Missing transition" in collection.issue and not collection.board.has(Vector2i(2, 1)), "auto match leaves an unknown transition empty")
	_check(collection.paint(Vector2i(2, 1), rows[1].id, "place") and collection.conflicts().size() == 2, "manual placement reports both mismatched sides")
	_check(collection.undo() and collection.conflicts().is_empty() and collection.redo(), "test area Undo and Redo restore warnings and placements")
	_check(not collection.set_board_size(Vector2i.ONE), "a smaller test area protects existing placements")
	var many := Project.new()
	var max_draw := Artwork.new(Vector2i(4096, 4096))
	var stamp := Artwork.blank(Vector2i(8, 13))
	stamp.fill(Color.DARK_CYAN)
	_check(max_draw.add_piece(stamp, Vector2i(4072, 4074), "Water marker", 1, true).is_empty() and max_draw.allocated_bytes() == 416, "maximum-size artwork keeps a small painted region compact")
	var start := Time.get_ticks_msec()
	var captured := Art.capture(max_draw)
	var record := Project.entry("picture", "Large compact study", max_draw.dimensions, captured.art)
	var additions: Array = [record]
	for index in 63:
		var copy := record.duplicate()
		copy.id = Details.new_id()
		additions.append(copy)
	_check(many.add_many(additions) and many.resident_bytes() == captured.art.bytes, "64 maximum-size pictures share immutable compressed source data")
	var large_path := folder.path_join("compact-4096.pixelcollection")
	_check(many.save(large_path) == OK and Project.read(large_path).project.records.size() == 64, "maximum-size independently editable copies reopen")
	print("4,096 square compact collection: 64 records, %d compressed bytes, %d byte file, %d ms capture/save/reopen." % [many.resident_bytes(), FileAccess.get_file_as_bytes(large_path).size(), Time.get_ticks_msec() - start])
	var corrupt := FileAccess.get_file_as_bytes(large_path)
	corrupt[corrupt.size() - 1] ^= 1
	var invalid := folder.path_join("corrupt.pixelcollection")
	Artwork.write_local(invalid, corrupt)
	_check(Project.read(invalid).has("error"), "corrupt pixel data fails checksum before reopening")
	var spare := Project.new()
	for index in Project.MAX_RECORDS + 1:
		var copy := record.duplicate()
		copy.id = Details.new_id()
		additions.append(copy)
	_check(not spare.add_many(additions) and spare.records.is_empty(), "collection rejects oversized imports atomically")
	var medium := Artwork.new(Vector2i(960, 640))
	for index in 4:
		if index > 0:
			_layer(medium, "Painted study %d" % index)
		_fill(medium, Rect2i(index * 45, index * 30, 840 - index * 45, 480 - index * 30), Color(0.22 * index, 0.38, 0.55, 0.58))
		for stripe in range(17):
			_fill(medium, Rect2i(50 + stripe * 38 + index * 5, 40 + 18 * index, 11, 280), Color(0.8, 0.6, 0.37, 0.86))
	start = Time.get_ticks_msec()
	var divided := Work._split_drawing(medium, Pixels.split_grid(medium.dimensions, 3, 2), 3)
	var regional := Project.new()
	_check(divided.has("records") and regional.add_many(divided.records), "divide a realistic four-layer overview into six independent drawings")
	var medium_path := folder.path_join("medium-overview.pixelcollection")
	_check(regional.save(medium_path) == OK and Project.read(medium_path).project.entries("section").size() == 6, "reopen the larger layered overview as independent sections")
	print("960 × 640 four painted layers: six sections, %d compressed bytes, %d byte file, %d ms divide/save/reopen." % [regional.resident_bytes(), FileAccess.get_file_as_bytes(medium_path).size(), Time.get_ticks_msec() - start])
	var fixture := Artwork.load_project("res://tests/fixtures/pass-1-two-layers.pixelstudio")
	_check(fixture.has("document") and fixture.document.layers.size() == 2, "original pre-specialty artwork remains readable")


func _navigation() -> void:
	var menu = studio._studios_menu.get_popup()
	var names: Array[String] = []
	for index in menu.item_count:
		names.append(menu.get_item_text(index))
	_check(View.GOALS.keys().all(func(name: String) -> bool: return name in names) and "Character Production" in names, "compact navigation offers the ten specialty studios and Character Production")
	for goal in View.GOALS:
		studio._show_workspace(goal)
		await process_frame
		_check(view.visible and studio._workspace == goal and not studio._editor.visible, "%s opens a functional workspace" % goal)
	studio._show_workspace("Welcome")
	await process_frame
	var goal := studio.find_child("TerrainStudioGoal", true, false) as Button
	_check(goal != null, "Welcome has a terrain starting point")
	if goal:
		var scroll := studio._welcome as ScrollContainer
		scroll.ensure_control_visible(goal)
		await _click(goal)
		_check(studio._workspace == "Terrain Studio", "Welcome goal opens Terrain Studio")


func _terrain() -> void:
	var grass := _surface("Lakeside grass", GRASS, ["#628b5c", "#47694d", "#729768"])
	var soil := _surface("Copper soil", SOIL, ["#a27856", "#75563e", "#c99361"])
	var water := _surface("Slow blue water", WATER, ["#518ea1", "#427c95", "#68a6b6"])
	var shore := water.copy_for_variation() as Artwork
	shore.title = "Silt and shallows"
	_layer(shore, "Shallow banks")
	_poly(shore, [[0,0],[9,0],[10,2],[14,3],[15,6],[18,7],[19,10],[16,11],[0,11]], "#a7855d")
	_poly(shore, [[0,0],[7,0],[10,3],[12,4],[13,7],[17,8],[17,11],[0,11]], SOIL)
	_fill(grass, Rect2i(17, 1, 1, 10), "#c2c08d")
	_install(grass, "Terrain Studio")
	terrain = grass
	await process_frame
	_check(view.preview.repeats == Vector2i(3, 3), "repeat preview presents a configurable grid")
	_check(view.preview.marks_x.size() >= 10, "repeat preview locates the high-contrast seam")
	await _capture("01-terrain-visible-join")
	await _action("offset", "Bring the outer edges into the middle")
	await _accept("Bring the outer edges into the middle")
	var shifted: Artwork = studio.document
	_check(shifted != grass and shifted.layers.size() == grass.layers.size() and shifted.sample_color(Vector2i(8, 4)) != grass.sample_color(Vector2i(8, 4)), "offset edits a separate layered drawing and relocates the seam")
	_install(grass, "Terrain Studio")
	work.action("mirror_edge")
	studio._editor._choose_tool("Pencil")
	studio._editor._set_color(Color(GRASS))
	_check(studio._editor.canvas.match_opposite_edges, "studio applies opposite-edge assistance to the shared canvas")
	await _stroke(Vector2i(0, 0), Vector2i(0, 11))
	studio._show_workspace("Terrain Studio")
	_check(view.preview.marks_x.is_empty(), "a manual correction removes the marked horizontal repeat seam")
	await _capture("02-terrain-corrected-repeat")
	work.action("mirror_edge")
	studio._show_workspace("Terrain Studio")
	work._capture_drawing(grass, "tile", {}, true)
	for drawing in [soil, water, shore]:
		_install(drawing, "Tileset Studio")
		work.action("capture_tile")
	var rows := work.project.entries("tile")
	_check(rows.size() == 4 and work.project.tile_size == Vector2i(18, 12), "keep four original rectangular terrain pieces with their layers")
	if rows.size() < 4:
		return
	var edges := [["grass", "grass", "grass", "grass"], ["soil", "soil", "soil", "soil"], ["water", "water", "water", "water"], ["shore", "water", "shore", "soil"]]
	for index in rows.size():
		work.project.change(rows[index].id, {"edges": edges[index], "tag": "lakeside", "description": "Hand-painted for the lakeside test"})
	work.refresh(true)
	var before := work.project.revision
	view.set_selected(rows[0].id)
	_option("paint", 1)
	await _cell(Vector2i(1, 1))
	_check(work.project.board.size() == 70 and work.project.revision != before, "fill adjoining test cells through the visible board")
	_option("paint", 0)
	for y in 7:
		for x in range(5, 10):
			view.set_selected(rows[1].id if x == 5 else (rows[3].id if x == 6 else rows[2].id))
			await _cell(Vector2i(x, y), false)
	_check(work.project.board[Vector2i(6, 0)] == rows[3].id and not work.project.conflicts().is_empty(), "paint the shoreline manually and mark missing terrain transitions")
	view.set_selected(rows[2].id)
	_option("paint", 2)
	await _cell(Vector2i(9, 4))
	_check(not work.project.board.has(Vector2i(9, 4)), "erase a placed tile through the test area")
	work.action("undo")
	_check(work.project.board.has(Vector2i(9, 4)), "undo keeps the test layout recoverable")
	_option("paint", 0)
	var wave := Motion.new(water.dimensions, Art.capture(water).art)
	var second: Artwork = water.copy_for_variation()
	_fill(second, Rect2i(8, 3, 5, 1), "#9ec4bd")
	wave.insert_frames([{"art": Art.capture(second).art, "ms": 180}], 1)
	wave.set_duration([0], 110)
	var clip_path := folder.path_join("water-loop.pixelmotion")
	wave.save(clip_path)
	view.set_selected(rows[2].id)
	work.action("clip")
	await _file("Choose a saved animation of the tile’s size", clip_path)
	await _idle()
	await _accept("Choose a movement for the tile")
	await _idle()
	_check(work.project.item(rows[2].id).clip.size() == 2 and view.preview._animated, "animated water loops on the actual temporary board")
	_check(view.preview.pictures[rows[2].id].duration == 290, "test preview preserves independent frame durations")
	await _capture("03-painted-tileset-and-water")
	var bank: Artwork = soil.copy_for_variation()
	bank.title = "Grass and soil boundary"
	_layer(bank, "Grassy transition")
	_poly(bank, [[0,0],[7,0],[8,3],[11,5],[9,8],[7,11],[0,11]], GRASS)
	_fill(bank, Rect2i(4, 6, 3, 1), "#729768")
	_install(bank, "Tileset Studio")
	work.action("capture_tile")
	var transition := view.selected
	work.project.change(transition, {"tag": "lakeside", "edges": ["bank line", "soil", "bank line", "grass"]})
	for y in 7:
		await _cell(Vector2i(4, y), false)
	work.project.paint(Vector2i(4, 3), "", "erase")
	view.visible_controls["match"].button_pressed = true
	view.set_selected(rows[0].id)
	await _cell(Vector2i(4, 3))
	_check(work.project.board.get(Vector2i(4, 3)) == transition and work.project.conflicts().is_empty(), "auto matching chooses the mixed terrain transition after the user marks all four connections")
	view.visible_controls["match"].button_pressed = false
	await _capture("03b-connected-terrain-transitions")
	work.action("export_sheet")
	var sheet_path := folder.path_join("lakeside-tiles.png")
	await _accept("Export tile sheets")
	await _file("Save a transparent tile sheet", sheet_path)
	await _idle()
	_check(FileAccess.file_exists(sheet_path) and FileAccess.file_exists(sheet_path.get_basename() + ".tiles.json"), "finished tile sheet and descriptions export from the studio")
	var path := folder.path_join("lakeside.pixelcollection")
	work.action("save_as")
	await _file("Save an editable collection", path)
	await _idle()
	var saved := Project.read(path)
	_check(saved.has("project") and saved.project.board.size() == 70 and saved.project.item(rows[2].id).clip.size() == 2, "reopen tile layers, names, timings and local test arrangements")


func _sections() -> void:
	var drawing := _art("River at Bracken Reach", Vector2i(116, 72))
	_fill(drawing, Rect2i(Vector2i.ZERO, drawing.dimensions), "#536b50")
	_poly(drawing, [[0,17],[29,19],[53,29],[72,29],[90,20],[115,23],[115,42],[88,40],[62,48],[40,43],[16,31],[0,34]], "#bd9f6d")
	_poly(drawing, [[0,21],[24,23],[48,32],[72,33],[88,25],[115,27],[115,39],[89,36],[66,45],[42,39],[19,28],[0,30]], "#487e88")
	_layer(drawing, "River threads")
	for index in 10:
		_line(drawing, Vector2i(index * 11 + 2, 25 + index * 7 % 12), Vector2i(index * 11 + 6, 25 + index * 7 % 12), "#96bbb0", 1)
	_layer(drawing, "Marker trees")
	for point: Vector2i in [Vector2i(22, 49), Vector2i(31, 55), Vector2i(46, 53), Vector2i(77, 55), Vector2i(103, 13), Vector2i(86, 12)]:
		_poly(drawing, [[point.x,point.y-8],[point.x-4,point.y],[point.x+4,point.y]], "#304c48")
	_install(drawing, "Connected Sections")
	await _action("split", "Divide the current drawing")
	var cut := _window("Divide the current drawing")
	if cut:
		_spin_in(cut, "Columns", 2)
		_spin_in(cut, "Rows", 1)
	await _accept("Divide the current drawing")
	await _idle()
	var rows := work.project.entries("section")
	_check(rows.size() == 2 and rows[1].rect.position == Vector2i(58, 0) and Project.section_checks(rows).gaps == 0, "divide the original artwork with accurate shared edges")
	if rows.size() < 2:
		return
	work.project.change(rows[0].id, {"name": "West bank"})
	work.project.change(rows[1].id, {"name": "East bank"})
	work.refresh(true)
	view.set_selected(rows[0].id)
	await _capture("04-connected-sections-overview")
	var detail: Artwork = rows[0].art.restore(rows[0].size)
	_check(detail.change_size(Vector2i(116, 144), true, Vector2i.ZERO).is_empty(), "prepare an artist-edited section at twice the overview detail")
	_layer(detail, "Wood steps and boat")
	_poly(detail, [[21,51],[40,59],[37,65],[25,61]], "#c4a36b")
	_line(detail, Vector2i(48, 67), Vector2i(68, 72), "#c0d3ba", 1)
	_fill(detail, Rect2i(114, 68, 2, 15), "#db954e")
	var detail_path := folder.path_join("west-edited.pixelstudio")
	detail.save_project(detail_path)
	work.action("replace_section")
	await _file("Open a separately edited section", detail_path)
	await _accept("Replace West bank in the arrangement?")
	await _idle()
	var result := work.project.item(rows[0].id)
	_check(result.size == Vector2i(116, 144) and result.rect.size == Vector2i(58, 72), "reimport higher-detail art without changing the neighbor position")
	_option("section_mode", 1)
	var before := Work._section_edge_difference(result, work.project.item(rows[1].id))
	_check(before > 0, "shared-edge preview detects the new mismatch")
	await _capture("05-section-edge-comparison")
	work.action("edit_neighbor")
	await process_frame
	_check(studio._editor.visible and studio.document.reference.get("title") == "East bank", "neighbor is a separate visual reference in Draw Artwork")
	studio._editor._select_layer(studio.document.layers.size() - 1)
	var reference: Image = studio.document.reference.image
	for y in range(68, 83):
		var color := reference.get_pixel(0, y / 2)
		_fill(studio.document, Rect2i(114, y, 2, 1), color)
	work.keep_draft()
	_check(Work._section_edge_difference(work.project.item(rows[0].id), work.project.item(rows[1].id)) < before, "manual edge correction improves the shared join")
	await _capture("05b-section-after-edge-correction")
	var manifest := folder.path_join("bracken-sections.json")
	view.set_selected(rows[0].id)
	work.action("export_sections")
	await _file("Save section pictures and positions", manifest)
	await _idle()
	var meta = JSON.parse_string(FileAccess.get_file_as_string(manifest))
	_check(meta is Dictionary and meta.sections.size() == 1 and FileAccess.file_exists(folder.path_join(meta.sections[0].drawing)), "export selected editable section, PNG and layout")
	var saved := folder.path_join("bracken.pixelcollection")
	work._save_to(saved)
	await _idle()
	work.open(saved)
	await _idle()
	var reopened := work.project.item(rows[0].id)
	_check(reopened.size == Vector2i(116, 144) and reopened.rect == result.rect and work.project.entries("section").size() == 2, "reopen independent detailed sections and placement metadata")
	var overlaps := work.project.entries("section")
	overlaps[1] = overlaps[1].duplicate()
	overlaps[1].rect.position.x -= 3
	_check(Project.section_checks(overlaps).overlaps == 1, "detect unintended section overlaps")
	overlaps[1].rect.position.x += 7
	_check(Project.section_checks(overlaps).gaps > 0, "detect gaps between adjacent sections")


func _building() -> void:
	var hall := _art("Copperglass Observatory", Vector2i(112, 96))
	_fill(hall, Rect2i(22, 39, 66, 45), "#594253")
	_fill(hall, Rect2i(25, 43, 60, 36), "#a47773")
	_fill(hall, Rect2i(53, 43, 32, 36), "#8d6067")
	_fill(hall, Rect2i(20, 79, 70, 6), "#493747")
	for y in range(45, 76, 6):
		_line(hall, Vector2i(25, y), Vector2i(84, y), "#c28c7b", 1)
	_group(hall, "Wall and foundation", [_point("Roof rail", Vector2i(56, 41), "rail"), _point("Door threshold", Vector2i(53, 80), "threshold"), _point("Front window", Vector2i(38, 61), "sill"), _point("Flag holder", Vector2i(77, 43), "flag")])
	_install(hall, "Building Studio")
	await _capture("06-building-start-and-placement-guides")
	var roof := _art("Copperglass roof", Vector2i(78, 42))
	_poly(roof, [[0,36],[39,1],[76,35],[75,40],[2,40]], "#342d41")
	_poly(roof, [[5,35],[39,5],[71,35],[39,35]], "#487879")
	_poly(roof, [[39,5],[72,35],[39,35]], "#39616b")
	for y in range(17, 34, 5):
		_line(roof, Vector2i(39 - (y - 5), y), Vector2i(39 + y - 5, y), "#619693", 1)
	_fill(roof, Rect2i(5, 36, 67, 2), "#aa9873")
	var roof_id := _stash(roof, "Observatory roof", [_point("Roof rail", Vector2i(39, 38), "rail")])
	var door := _art("Copperglass door", Vector2i(20, 26))
	_poly(door, [[0,25],[0,7],[4,2],[14,2],[19,7],[19,25]], "#44364b")
	_poly(door, [[3,24],[3,9],[6,5],[13,5],[16,8],[16,24]], "#815655")
	_fill(door, Rect2i(12, 15, 3, 2), CREAM)
	var door_id := _stash(door, "Round oak doorway", [_point("Threshold", Vector2i(10, 25), "threshold")])
	var window := _art("Copperglass window", Vector2i(16, 20))
	_poly(window, [[0,18],[0,6],[3,1],[12,1],[15,6],[15,18]], "#463749")
	_fill(window, Rect2i(3, 5, 10, 11), "#edbd78")
	_fill(window, Rect2i(7, 5, 2, 12), "#94746b")
	_fill(window, Rect2i(3, 10, 10, 2), "#94746b")
	var window_id := _stash(window, "Amber window", [_point("Sill", Vector2i(8, 17), "sill")])
	var flag := _art("Copperglass flag", Vector2i(14, 18))
	_line(flag, Vector2i(2, 0), Vector2i(2, 17), "#c6b994", 2)
	_poly(flag, [[3,2],[13,2],[10,6],[13,10],[3,10]], "#cf816c")
	var flag_id := _stash(flag, "Lookout flag", [_point("Holder", Vector2i(2, 17), "flag")])
	var fit: Array = []
	for id in [roof_id, door_id, window_id, flag_id]:
		var fitted := await _place(id, true, "07-building-attaching-roof" if id == roof_id else "")
		fit.append(fitted)
	_check(fit.all(func(value: Variant) -> bool: return value) and hall.placements.size() == 5, "assemble independent wall, door, window, roof, and decoration with marked points")
	var stored := hall.asset.duplicate(true)
	stored.merge({"id": Details.new_id(), "kind": "assembly", "name": hall.title}, true)
	var assembly := folder.path_join("observatory.pixelassembly")
	_check(_store_assembly(hall, stored, assembly), "save the observatory as editable assembled artwork")
	_check(Export.write_png(folder.path_join("observatory.png"), hall.composite()), "export transparent building artwork")
	studio._show_workspace("Building Studio")
	work.action("capture_picture")
	await _capture("08-finished-building")


func _store_assembly(drawing: Artwork, notes: Dictionary, path: String) -> bool:
	var copy: Artwork = drawing.copy_for_variation()
	copy.asset = Details.clean(notes, copy.dimensions)
	if copy.save_project(path) != OK:
		return false
	var result := Artwork.load_project(path)
	return result.has("document") and result.document.placements.size() == drawing.placements.size()


func _characters() -> void:
	character = _art("Mira, watch keeper", Vector2i(78, 92))
	_poly(character, [[16,76],[19,56],[27,40],[50,40],[58,57],[63,76],[53,83],[53,90],[43,90],[41,82],[34,82],[31,90],[20,90],[22,81]], "#2d2c42")
	_poly(character, [[20,73],[25,53],[29,43],[48,43],[54,54],[58,75],[46,77],[40,69],[31,78]], "#396968")
	_poly(character, [[24,32],[25,16],[33,10],[48,12],[55,18],[55,34],[48,44],[33,42]], "#46304b")
	_poly(character, [[30,22],[40,17],[49,21],[52,28],[49,37],[42,42],[34,37]], "#dca47c")
	_fill(character, Rect2i(35, 27, 2, 3), "#433649")
	_fill(character, Rect2i(46, 27, 2, 3), "#433649")
	_fill(character, Rect2i(38, 36, 5, 1), "#9d5a60")
	_group(character, "Original body", [_point("Scarf collar", Vector2i(41, 42), "collar"), _point("Lantern hook", Vector2i(56, 63), "hook")])
	_install(character, "Character Studio")
	var scarf := _art("First-watch scarf", Vector2i(34, 20))
	_poly(scarf, [[1,4],[26,1],[32,7],[26,17],[19,15],[13,9],[3,10]], "#ba7667")
	_poly(scarf, [[4,5],[27,3],[28,7],[21,11],[14,7]], "#e2a581")
	var scarf_id := _stash(scarf, "First-watch scarf", [_point("Inside scarf", Vector2i(15, 6), "collar")])
	_check(await _place(scarf_id, true), "character styling uses one original clothing piece and its marked connection")
	studio._show_workspace("Character Studio")
	work.action("capture_picture")
	var id := view.selected
	work.action("duplicate")
	var copy := view.selected
	_check(id != copy and work.project.item(id).art == work.project.item(copy).art, "character variation begins as shared immutable artwork")
	character.mark_clean()
	work.action("edit")
	_fill(studio.document, Rect2i(41, 34, 2, 1), "#f8cdb3")
	work.keep_draft()
	_check(work.project.item(id).art != work.project.item(copy).art, "manual correction preserves the first character artwork")
	await _capture("09-original-character-study")
	var creature := _art("Saffron glider", Vector2i(110, 78))
	_poly(creature, [[19,58],[34,47],[37,35],[48,24],[66,28],[79,43],[96,35],[105,40],[103,47],[83,56],[72,68],[46,70],[32,65],[20,66],[6,61]], "#343346")
	_poly(creature, [[18,58],[32,52],[43,35],[49,29],[63,32],[71,42],[80,48],[100,40],[99,45],[82,53],[68,65],[45,66],[32,61],[20,63],[10,59]], "#c48258")
	_poly(creature, [[37,52],[40,43],[53,35],[65,41],[69,51],[57,58],[46,60]], "#ebbc78")
	_fill(creature, Rect2i(53, 41, 3, 4), "#523f4a")
	_fill(creature, Rect2i(48, 54, 3, 1), "#8a534e")
	var body_id := _group(creature, "Glider torso", [_point("High fin joint", Vector2i(62, 34), "fin"), _point("Tail joint", Vector2i(80, 53), "tail")])
	_install(creature, "Creature Studio")
	var fin := _art("Saffron fin", Vector2i(36, 29))
	_poly(fin, [[0,25],[9,12],[18,8],[28,1],[35,0],[30,11],[33,14],[26,16],[20,26],[7,28]], "#343346")
	_poly(fin, [[4,24],[11,14],[21,9],[31,3],[26,12],[30,14],[23,15],[17,23],[8,26]], "#7b98a4")
	_line(fin, Vector2i(7, 24), Vector2i(26, 11), "#aac1b8", 1)
	var fin_id := _stash(fin, "Glider dorsal sail", [_point("Fin saddle", Vector2i(4, 25), "fin")])
	_check(await _place(fin_id, true), "fictional creature uses a custom fin connection")
	studio._show_workspace("Creature Studio")
	work.action("capture_picture")
	var glider_id := view.selected
	work.action("details")
	var fields := _window("Name and describe this artwork")
	if fields:
		_text_in(fields, "Description", "Three-quarter study. A finned glider with a long curved body.")
	await _accept("Name and describe this artwork")
	_check(work.project.item(glider_id).description.contains("glider"), "save an arbitrary creature's design notes")
	await _capture("10-original-creature-study")
	work.action("animate")
	var motion: Motion = studio._animation.view.project
	_check(studio._animation.view.visible and motion and motion.frame().art.pieces.has(body_id) and not motion.sequence().links.is_empty(), "creature's linked fin is ready in Animation Studio")
	if motion:
		var initial: Art = motion.frame().art
		motion.describe_sequence("Fin sway", "Front", "")
		motion.set_directions(["Angled near the reeds", "Above the pond"])
		motion.describe_sequence("Fin sway", "Angled near the reeds", "")
		motion.add_sequence("Upward drift", "Above the pond", "", false, initial)
		_check(motion.sequences.size() == 2, "optional viewing names and independent creature movements")
		_check(motion.save(folder.path_join("saffron-glider.pixelmotion")) == OK, "save the original creature animation")
		await _capture("11-creature-animation-handoff")


func _equipment() -> void:
	var lamp := _art("Blue ferry lantern", Vector2i(26, 38))
	_poly(lamp, [[12,0],[18,3],[18,8],[25,14],[25,27],[21,32],[22,37],[5,37],[6,32],[1,29],[1,13],[8,7],[8,3]], "#383247")
	_poly(lamp, [[5,14],[13,10],[21,14],[21,26],[17,30],[9,30],[5,26]], "#47858a")
	_poly(lamp, [[8,25],[9,19],[13,15],[17,21],[18,25],[15,28],[11,28]], "#a2d0a5")
	_fill(lamp, Rect2i(6, 29, 16, 3), "#cd9861")
	_fill(lamp, Rect2i(11, 3, 4, 4), "#a58775")
	_install(lamp, "Equipment Studio")
	work.action("capture_picture")
	var lamp_id := _stash(lamp, "Ferry lantern", [_point("Ring", Vector2i(13, 4), "hook")])
	_install(character, "Equipment Studio")
	_check(await _place(lamp_id, true, "12-equipment-placement-on-character"), "equipment mounts onto a compatible custom character using a saved grip")
	_check(studio._components.library.open(lamp_id).document.composite().get_data() == lamp.composite().get_data(), "fitting a copy keeps the original equipment intact")
	var object := _art("Tide gauge", Vector2i(46, 55))
	_poly(object, [[4,51],[11,49],[16,24],[10,20],[10,7],[18,2],[33,2],[38,8],[38,23],[30,28],[35,48],[43,50],[43,53],[4,53]], "#333544")
	_poly(object, [[13,9],[20,5],[30,5],[34,9],[34,21],[27,25],[31,47],[17,47],[20,23],[13,18]], "#827969")
	_fill(object, Rect2i(17, 9, 14, 9), "#4c6464")
	_line(object, Vector2i(21, 12), Vector2i(28, 14), "#ebbb72", 2)
	_line(object, Vector2i(20, 29), Vector2i(17, 45), "#b29a76", 2)
	_install(object, "Object Studio")
	var id := _stash(object, "Tide gauge", [_point("Plinth", Vector2i(23, 51), "ground")])
	_check(not id.is_empty(), "save a reusable original environmental object")
	work.action("capture_picture")
	await _capture("13-original-environmental-object")
	studio._show_workspace("Tileset Studio")
	work.action("collect_library_object")
	_check(studio._components.view.visible and studio._components.view._buttons.test_object.visible, "tile test offers a direct reusable object choice")
	studio._components._library_action("test_object", id)
	var prop := view.selected
	_option("paint", 4)
	await _cell(Vector2i(7, 4))
	_check(work.project.objects.get(Vector2i(7, 4)) == prop and work.project.board.has(Vector2i(7, 4)), "place an environmental object above a painted tile")
	await _capture("14-reusable-object-on-test-area")


func _effects() -> void:
	var effect := _art("Ripple seed", Vector2i(88, 72))
	_poly(effect, [[28,42],[38,43],[45,32],[49,40],[61,44],[51,49],[46,62],[40,51]], "#e9b584")
	_poly(effect, [[38,43],[46,37],[49,44],[54,45],[48,48],[45,54],[42,48]], "#fff2bc")
	_fill(effect, Rect2i(21, 36, 2, 2), "#e2a77b")
	_fill(effect, Rect2i(62, 30, 2, 3), "#dfa884")
	_group(effect, "Bright seed", [_point("Seed center", Vector2i(45, 46), "light")])
	_install(effect, "Effects Studio")
	await _action("glow", "Paint a glow layer")
	await _capture("15-effects-custom-glow")
	await _accept("Paint a glow layer")
	_check(studio.document.layers.size() == 2 and studio.document.layers[1].image.get_width() < studio.document.dimensions.x and studio.document.layers[1].image.get_pixel(22, 21).a > 0.6, "custom glow lands on a compact editable gradient layer")
	studio._show_workspace("Effects Studio")
	work.action("animate")
	light_motion = studio._animation.view.project
	_check(light_motion != null and light_motion.frame().art.layers.size() == 2, "send glow and crisp core to animation as separate layers")
	if not light_motion:
		return
	var art: Art = light_motion.frame().art
	var glow_group: String = art.layers[1].group
	light_motion.name = "Ripple seed"
	light_motion.set_directions(["At the pool"])
	light_motion.describe_sequence("Opening ripple", "At the pool", "")
	light_motion.insert_frames([{"art": art, "ms": 115}, {"art": art, "ms": 210}], 1)
	light_motion.set_duration([0], 72)
	var pose := Motion.default_pose(art.pieces[glow_group], light_motion.dimensions)
	pose.width = 1.5
	pose.height = 1.5
	pose.opacity = 0.16
	light_motion.set_pose(glow_group, pose, [2])
	var jobs := Files.jobs(light_motion, false, [], false)
	var plan := Files.layout(light_motion.dimensions, jobs.size(), {"columns": 3, "gap": 2})
	_check(Files.save_animated(folder.path_join("ripple-animated.png"), light_motion.dimensions, jobs, true).is_empty(), "export original effect as timed animated PNG")
	_check(Files.save_sheet(folder.path_join("ripple-sheet.png"), light_motion.dimensions, jobs, plan, false, light_motion.guides).is_empty(), "export transparent effect sprite sheet with timing")
	studio._animation.view.go(2)
	if desktop:
		await _until(func() -> bool: return studio._animation.view.preview.current != null, 15000, "render original effect with fading pose")
	_check(Render.picture(light_motion.sequence(), 0, light_motion.dimensions).get_data() != Render.picture(light_motion.sequence(), 2, light_motion.dimensions).get_data(), "fading animation has genuinely different end pixels")
	await _capture("16-effects-fade-and-timing")


func _interface() -> void:
	var first := _art("Lamp day marker", Vector2i(35, 35))
	_poly(first, [[3,12],[12,3],[23,3],[31,11],[31,23],[25,30],[11,31],[3,23]], "#3a4358")
	_poly(first, [[6,13],[13,6],[22,6],[28,13],[28,21],[22,28],[13,28],[6,21]], "#63838a")
	_poly(first, [[15,10],[21,10],[22,15],[25,21],[20,26],[14,26],[11,21],[14,15]], "#e4ac70")
	_fill(first, Rect2i(16, 17, 3, 6), "#fbe4a1")
	_install(first, "Icon & Interface Studio")
	work.action("notes")
	var note := _window("Colors, scale, and style notes")
	if note:
		_text_in(note, "Colors(#codes)", "#3A4358 #63838A #E4AC70")
		_text_in(note, "Viewpoint", "Angled")
		_text_in(note, "Lightdirection", "Top left")
		_text_in(note, "Intendedsizeinuse", "Small menu artwork")
	await _accept("Colors, scale, and style notes")
	_check(work.palette().size() == 3 and work.project.notes.get("viewpoint") == "Angled", "shared palette and intended use remain optional")
	work.action("capture_picture")
	var icon := view.selected
	_option("show_size", 0)
	_check(view.preview.shown == 16 and view.preview.measured == Vector2i(35, 35), "16 pixel display leaves the original coordinates unchanged")
	_option("show_size", 4)
	_check(view.preview.shown == 64 and view.preview.measured == Vector2i(35, 35), "64 pixel display leaves the original coordinates unchanged")
	var second := _art("Water day marker", Vector2i(35, 35))
	_poly(second, [[3,12],[12,3],[23,3],[31,11],[31,23],[25,30],[11,31],[3,23]], "#3a4358")
	_poly(second, [[6,13],[13,6],[22,6],[28,13],[28,21],[22,28],[13,28],[6,21]], "#63838a")
	_poly(second, [[18,10],[23,18],[24,22],[20,26],[15,26],[11,22],[12,18]], "#8bbcb5")
	_fill(second, Rect2i(15, 19, 3, 3), "#d1d9b6")
	_install(second, "Icon & Interface Studio")
	work.action("capture_picture")
	view.compare_id = icon
	_option("interface_mode", 1)
	_check(view.preview.texture and view.preview.next_texture, "compare related icons using visible source artwork")
	await _capture("17-interface-icon-collection")
	var panel := _art("Bracken notice frame", Vector2i(62, 38))
	_fill(panel, Rect2i(3, 3, 56, 32), "#3b394f")
	_fill(panel, Rect2i(6, 6, 50, 26), "#5d6172")
	_fill(panel, Rect2i(8, 8, 46, 22), "#344052")
	_fill(panel, Rect2i(10, 10, 42, 18), "#3a4857")
	for corner: Vector2i in [Vector2i(4, 4), Vector2i(57, 4), Vector2i(4, 33), Vector2i(57, 33)]:
		_poly(panel, [[corner.x,corner.y-4],[corner.x+4,corner.y],[corner.x,corner.y+4],[corner.x-4,corner.y]], "#c09d75")
		_fill(panel, Rect2i(corner - Vector2i.ONE, Vector2i(3, 3)), "#f1ce91")
	for x in range(13, 54, 7):
		_fill(panel, Rect2i(x, 6, 3, 1), "#7d9a9b")
		_fill(panel, Rect2i(x, 31, 3, 1), "#7d9a9b")
	_install(panel, "Icon & Interface Studio")
	work.action("capture_picture")
	var card := view.selected
	work.action("borders")
	var marks := _window("Mark the parts of a resizable frame")
	if marks:
		for label in ["Leftborder", "Topborder", "Rightborder", "Bottomborder"]:
			_spin_in(marks, label, 9)
	await _accept("Mark the parts of a resizable frame")
	work.action("panel_size")
	var resize := _window("Try a panel size")
	if resize:
		_spin_in(resize, "Width", 137)
		_spin_in(resize, "Height", 53)
	await _accept("Try a panel size")
	_check(view.preview.mode == "panel" and view.preview.next_texture and view.preview.next_texture.get_size() == Vector2(137, 53), "visible frame preview preserves marked edges at a custom wide size")
	await _capture("18-interface-resizable-wide")
	work.action("panel_size")
	resize = _window("Try a panel size")
	if resize:
		_spin_in(resize, "Width", 87)
		_spin_in(resize, "Height", 95)
	await _accept("Try a panel size")
	_check(view.preview.next_texture and view.preview.next_texture.get_size() == Vector2(87, 95), "same frame previews a second taller target")
	await _capture("19-interface-resizable-tall")
	var png := folder.path_join("bracken-notice.png")
	work.action("export_panel")
	await _file("Save a finished PNG", png)
	await _idle()
	var meta = JSON.parse_string(FileAccess.get_file_as_string(png.get_basename() + ".regions.json"))
	_check(meta is Dictionary and meta.borders.left == 9 and meta.source_size == [62.0, 38.0], "export original PNG and documented region metadata")
	_check(work.project.item(card).size == Vector2i(62, 38) and work.project.item(card).panel.borders == [9, 9, 9, 9], "the editable frame keeps its original dimensions and saved region marks")


func _ai(real: bool) -> void:
	studio._show_workspace("Object Studio")
	work.action("ai")
	var helper = studio._assisted
	helper._pick_provider(0)
	helper.cloud.connect_key("specialty-simulation-only")
	helper.cloud.simulated_transport = _simulated
	helper.store.set_allowance(2000000)
	helper._prompt.text = "Simulated local test artwork"
	helper._confirm_request()
	await process_frame
	_check(online_hits == 0 and _window("Review your OpenAI request") != null, "specialized AI uses existing online approval before upload")
	await _accept("Review your OpenAI request")
	await _until(func() -> bool: return helper.active.is_empty() and helper._work == null, 15000, "simulated online request returns")
	_check(online_hits == 1 and helper.result_job.get("simulated", false), "the online verification is clearly simulated")
	helper.cloud.disconnect_key()
	helper.cloud.simulated_transport = Callable()
	helper._select_offline_model("sd15")
	var provider = helper.provider
	var calls: int = helper.store.calls.size()
	work._ai()
	helper._prompt.text = SD_PROMPT
	if not real:
		helper._confirm_request()
		_check(helper.active.is_empty() and online_hits == 1, "unavailable offline AI never falls back to paid creation")
		return
	_check(provider.ready_to_create(), "installed approved SD 1.5 runtime is ready")
	if not provider.ready_to_create():
		return
	var job: Dictionary = helper._job()
	job.seed = 80817
	job.quality = 1
	helper._submit(job, provider, 0)
	studio._show_workspace("Object Studio")
	await process_frame
	_check(view.visible and not helper.active.is_empty(), "studio remains responsive during offline creation")
	await _until(func() -> bool: return helper.active.is_empty() and helper._work == null, 240000, "real offline creation returns")
	_check(helper.result != null and helper.result_job.get("provider") == "sd15" and not helper.result_job.get("simulated", false), "verified engine creates original specialized artwork")
	if not helper.result or helper.result_job.get("provider") != "sd15":
		printerr(helper._status.text)
		return
	print("Real offline specialized generation: %s, %.2f s, %s." % [provider.last_device, provider.last_elapsed_ms / 1000.0, helper.result.get_size()])
	studio._show_workspace("Create Artwork")
	await _capture("20-real-offline-object-creation")
	studio.document.mark_clean()
	studio._open_assisted_drawing(helper.result, "")
	var frame: Artwork = studio.document
	_check(studio._editor.visible and frame.layers.size() == 1, "AI opens as editable artwork in the same editor")
	_layer(frame, "Local gleam corrections")
	var extent := frame.dimensions
	_fill(frame, Rect2i(extent.x / 2 + 16, extent.y / 2 - 14, 3, 3), "#fff1b8")
	_line(frame, Vector2i(extent.x / 2 + 17, extent.y / 2 - 18), Vector2i(extent.x / 2 + 17, extent.y / 2 - 9), "#ffe7a5", 1)
	frame.title = "AI lantern with hand-painted details"
	studio._editor._refresh_layers()
	await _capture("21-offline-artwork-edited-in-layers")
	var path := folder.path_join("offline-lantern.pixelstudio")
	_check(frame.save_project(path) == OK and Artwork.load_project(path).document.layers.size() == 2, "the locally corrected AI result saves and reopens with editable layers")
	studio._show_workspace("Tileset Studio")
	work.action("capture_object")
	_option("paint", 4)
	await _cell(Vector2i(4, 2))
	_check(work.project.objects[Vector2i(4, 2)] == view.selected and helper.store.calls.size() == calls and online_hits == 1, "reuse the real AI artwork in another studio without API spending")
	await _capture("22-offline-artwork-reused-in-tiles")


func _simulated(_endpoint: String, _data: PackedByteArray) -> Dictionary:
	online_hits += 1
	var image := Artwork.blank(Vector2i(24, 24))
	image.fill_rect(Rect2i(6, 4, 12, 15), Color.AQUAMARINE)
	var body := JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(image.save_png_to_buffer())}], "usage": {"output_tokens": 10}})
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": body.to_utf8_buffer()}


func _surface(title: String, background: String, colors: Array) -> Artwork:
	var drawing := _art(title, Vector2i(18, 12))
	_fill(drawing, Rect2i(Vector2i.ZERO, drawing.dimensions), background)
	_layer(drawing, "Surface detail")
	for index in 15:
		var x := 1 + index * 13 % 15
		var y := 1 + index * 7 % 10
		_fill(drawing, Rect2i(x, y, 1 + index % 2, 1), colors[index % colors.size()])
	return drawing


func _art(title: String, extent: Vector2i) -> Artwork:
	var drawing := Artwork.new(extent)
	drawing.title = title
	return drawing


func _install(drawing: Artwork, workspace: String) -> void:
	drawing.mark_clean()
	studio._install_document(drawing)
	studio._editor._refresh_layers()
	studio._show_workspace(workspace)


func _layer(drawing: Artwork, label: String) -> void:
	drawing.add_layer()
	drawing.rename_layer(label)


func _fill(drawing: Artwork, area: Rect2i, color: Variant) -> void:
	if drawing.begin_pixels():
		drawing.paint_rectangle(area.position, area.end - Vector2i.ONE, Color(color), true)
		drawing.finish_pixels()


func _line(drawing: Artwork, first: Vector2i, last: Vector2i, color: String, width: int) -> void:
	if drawing.begin_pixels():
		drawing.paint_line(first, last, Color(color), width)
		drawing.finish_pixels()


func _poly(drawing: Artwork, vertices: Array, color: String) -> void:
	var points := PackedVector2Array()
	for vertex in vertices:
		points.append(Vector2(vertex[0], vertex[1]))
	if drawing.begin_pixels():
		drawing.paint_coverage(Selection.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)), Color(color))
		drawing.finish_pixels()


func _point(name: String, at: Vector2i, edge: String) -> Dictionary:
	return {"name": name, "pixel": Details.packed(at), "match": edge, "direction": 0.0}


func _group(drawing: Artwork, title: String, points: Array) -> String:
	var id := Details.new_id()
	drawing.layers[drawing.selected].group = id
	drawing.layers[drawing.selected].name = title
	drawing.placements[id] = {"name": title, "source": id, "revision": 1, "points": points,
		"pivot": points[0].pixel, "attached_to": ""}
	return id


func _stash(drawing: Artwork, title: String, points: Array) -> String:
	var values := {"id": Details.new_id(), "kind": "piece", "name": title, "category": "Bracken artwork", "points": points}
	var saved: Dictionary = studio._components.library.save_piece(drawing, values)
	_check(saved.has("asset"), "save reusable original art " + title)
	return saved.asset.id if saved.has("asset") else ""


func _place(id: String, connect: bool, capture_path := "") -> bool:
	if id.is_empty():
		return false
	var target: Artwork = studio.document
	var count := target.layers.size()
	work.action("place_piece")
	var component = studio._components
	_check(component.view.visible, "specialized workflow uses the shared reusable artwork library")
	component._library_action("place", id)
	await process_frame
	var dialog: Piece
	for child in studio.get_children():
		if child is Piece and child.visible and not child.is_queued_for_deletion():
			dialog = child
			break
	_check(dialog != null, "shared artwork placement preview opens")
	if not dialog:
		return false
	await _until(func() -> bool: return dialog.picture != null, 15000, "preview renders the reusable piece")
	if connect:
		var button := _find_button(dialog, "Connect these points")
		_check(button != null, "shared placement offers custom connection points")
		if button:
			button.pressed.emit()
	if not capture_path.is_empty():
		await _capture(capture_path)
	await _until(func() -> bool: return not dialog._dirty and not dialog._worker, 15000, "connection preview settles")
	dialog._review_apply()
	await process_frame
	if is_instance_valid(dialog) and is_instance_valid(dialog._confirm):
		dialog._confirm.confirmed.emit()
	await _until(func() -> bool: return not component._worker, 15000, "placed artwork is committed")
	return target.layers.size() > count


func _find_button(parent: Node, caption: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == caption:
			return child
		var nested := _find_button(child, caption)
		if nested:
			return nested
	return null


func _action(key: String, title: String) -> void:
	var button := view.find_child("Action_" + key, true, false) as Button
	_check(button != null, "visible control opens " + title)
	if button:
		await _click(button)


func _option(key: String, index: int) -> void:
	var menu: OptionButton = view.visible_controls[key]
	menu.select(index)
	menu.item_selected.emit(index)


func _cell(point: Vector2i, actual := true) -> void:
	var preview := view.preview
	var area := preview._board_area()
	var at := area.position + (Vector2(point) + Vector2(0.5, 0.5)) * area.size / Vector2(work.project.board_size)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		if desktop and actual:
			event.position = preview.get_global_rect().position + at
			event.global_position = event.position
			Input.parse_input_event(event)
			await process_frame
		else:
			event.position = at
			preview._gui_input(event)


func _click(button: Button) -> void:
	var candidate := button.get_parent()
	while candidate:
		if candidate is ScrollContainer:
			candidate.ensure_control_visible(button)
			break
		candidate = candidate.get_parent()
	await process_frame
	if not desktop:
		button.pressed.emit()
		await process_frame
		return
	var at := button.get_global_rect().get_center()
	_check(root.get_visible_rect().has_point(at), "control is reachable at this desktop size")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await process_frame


func _stroke(first: Vector2i, last: Vector2i) -> void:
	await process_frame
	var canvas = studio._editor.canvas
	for index in 3:
		var pixel := first if index == 0 else last
		var at: Vector2 = canvas._origin() + (Vector2(pixel) + Vector2(0.5, 0.5)) * canvas.zoom
		var event: InputEvent
		if index == 1:
			var move := InputEventMouseMotion.new()
			move.button_mask = MOUSE_BUTTON_MASK_LEFT
			event = move
		else:
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = index == 0
			event = button
		if desktop:
			event.position = canvas.global_position + at
			event.global_position = event.position
			Input.parse_input_event(event)
		else:
			event.position = at
			canvas._gui_input(event)
		await process_frame


func _window(title: String, start: Node = null) -> Window:
	var parent := start if start else studio
	for child in parent.get_children():
		if child is Window and not child.is_queued_for_deletion() and child.visible and child.title == title:
			return child
		var nested := _window(title, child)
		if nested:
			return nested
	return null


func _spin_in(window: Node, key: String, value: int) -> void:
	var field := window.find_child(key, true, false) as SpinBox
	_check(field != null, "number control for " + key)
	if field:
		field.value = value


func _text_in(window: Node, key: String, value: String) -> void:
	var field := window.find_child(key, true, false) as LineEdit
	_check(field != null, "text control for " + key)
	if field:
		field.text = value


func _accept(title: String) -> void:
	await process_frame
	var dialog := _window(title) as AcceptDialog
	_check(dialog != null, "review dialog opens for " + title)
	if dialog:
		dialog.confirmed.emit()
	await process_frame


func _file(title: String, path: String) -> void:
	await process_frame
	var dialog := _window(title) as FileDialog
	_check(dialog != null, "file picker opens for " + path.get_file())
	if dialog:
		dialog.file_selected.emit(path)
	await process_frame


func _idle() -> void:
	await _until(func() -> bool: return not work._worker, 45000, "background file or preview work completes")
	await process_frame


func _capture(title: String) -> void:
	if not desktop:
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and image.save_jpg(folder.path_join(title + ".jpg"), 0.92) == OK, "capture desktop evidence " + title)


func _until(predicate: Callable, timeout: int, label: String) -> void:
	var deadline := Time.get_ticks_msec() + timeout
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(predicate.call(), label)


func _check(okay: bool, label: String) -> void:
	checks += 1
	if not okay:
		failures += 1
		printerr("FAIL: ", label)


func _argument(args: Array, label: String) -> String:
	var index := args.find(label)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else ""
