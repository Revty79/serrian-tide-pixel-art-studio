extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Art = preload("res://src/animation_art.gd")
const Motion = preload("res://src/animation_project.gd")
const Terrain = preload("res://src/specialty_project.gd")
const Selection = preload("res://src/art_selection.gd")
const Source = preload("res://src/library_files.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Pack = preload("res://src/library_package.gd")
const Export = preload("res://src/library_export.gd")
const Task = preload("res://src/library_task.gd")
const Work = preload("res://src/library_workflow.gd")
const View = preload("res://src/library_view.gd")
const Sheet = preload("res://src/animation_files.gd")
const OFFLINE_PROMPT := "Create one tiny colorful mushroom street lamp with mint green metal and a warm amber light, isolated on a flat lavender background, pixel game prop, clear silhouette and original handmade appearance, no letters"

var studio: Control
var work: Work
var view: View
var catalog: Catalog
var folder: String
var desktop := false
var checks := 0
var failures := 0
var sent := 0
var _id := {}
var _project := ""
var _columns := {}
var _seed_art: Artwork
var _legacy_art := "res://tests/fixtures/pass-1-two-layers.pixelstudio"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	desktop = args.has("--desktop")
	var run_name := "pass-9-" + Crypto.new().generate_random_bytes(5).hex_encode()
	folder = ProjectSettings.globalize_path("res://build/" + run_name)
	# A packed project has no writable source tree or bundled test fixtures.
	if not OS.has_feature("editor"):
		var receipt := _arg(args, "--receipt").replace("\\", "/")
		_legacy_art = _arg(args, "--legacy-fixture").replace("\\", "/")
		if not args.has("--testing-profile") or not receipt.is_absolute_path() or not _legacy_art.is_absolute_path():
			printerr("Pass 9 needs --testing-profile, an absolute --receipt and the original --legacy-fixture when packaged.")
			quit(2)
			return
		folder = receipt.path_join(run_name)
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK or not FileAccess.file_exists(_legacy_art):
		printerr("Pass 9 needs a writable output folder and the version-one drawing fixture.")
		quit(2)
		return
	print("Pass 9 output folder: ", folder)
	studio = Studio.instantiate()
	studio.personal_folder = folder.path_join("test-profile")
	studio.preferences_path = ""
	studio.component_library_path = folder.path_join("pieces")
	studio.artwork_library_path = folder.path_join("library")
	studio.creation_history_path = folder.path_join("history")
	var installed := _arg(args, "--model-dir")
	studio.offline_ai_path = installed if not installed.is_empty() else folder.path_join("models")
	root.add_child(studio)
	await process_frame
	work = studio._library
	if not work:
		printerr("The test studio could not open its isolated library.")
		quit(2)
		return
	view = work.view
	studio._show_workspace("Artwork Library")
	catalog = work.catalog
	_fixture()
	await _organize()
	await _exports()
	await _transfer()
	if args.has("--large"):
		await _large()
	await _ai(args.has("--real"))
	studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 9: %d checks, %d failures. Godot tracked peak %.1f MiB." % [checks, failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if failures == 0 else 1)


func _fixture() -> void:
	var mentor := _art("Bracken Watch Keeper", Vector2i(72, 96))
	var body := _part(mentor, "Keeper coat", Vector2i(37, 62))
	_poly(mentor, [[15,81],[21,49],[29,40],[48,40],[57,52],[64,80],[51,88],[49,95],[41,95],[37,84],[31,94],[21,94],[22,86]], "#343449")
	_poly(mentor, [[21,78],[26,52],[32,45],[47,44],[52,53],[58,77],[46,82],[37,75],[29,83]], "#568185")
	_rect(mentor, Rect2i(31, 53, 17, 5), "#a8b9a3")
	_poly(mentor, [[24,17],[32,12],[45,13],[52,20],[53,34],[47,44],[31,44],[23,36]], "#654457")
	_poly(mentor, [[28,23],[34,18],[45,18],[49,24],[49,34],[43,40],[35,40],[30,35]], "#db9e72")
	_rect(mentor, Rect2i(34, 26, 2, 4), "#4b3848")
	_rect(mentor, Rect2i(44, 26, 2, 4), "#4b3848")
	var lantern := _art("Bracken Copper Lantern", Vector2i(22, 36))
	_poly(lantern, [[8,1],[14,1],[15,7],[20,12],[21,27],[17,30],[16,34],[5,34],[4,28],[1,26],[2,12],[7,8]], "#40354b")
	_poly(lantern, [[4,13],[11,9],[17,13],[18,26],[14,29],[7,28],[5,25]], "#957156")
	_rect(lantern, Rect2i(7, 14, 8, 10), "#54a69d")
	_rect(lantern, Rect2i(9, 16, 3, 6), "#ffe2a1")
	lantern.asset = Details.clean({"id": Details.new_id(), "name": lantern.title, "kind": "piece", "category": "Equipment", "tags": ["bracken", "lantern"], "view": "Front",
		"physical": {"width": 1, "height": 1.6, "unit": "ft"}, "points": [_point("Ring", Vector2i(11, 3))]}, lantern.dimensions)
	_save(lantern, "lantern.pixelpiece", "lantern")
	var attached := _part(mentor, "Carried lantern", Vector2i(53, 59), body)
	_check(mentor.put_piece(lantern.composite(), Vector2i(43, 56), null, null).is_empty(), "draw a separate equipment layer for the original character")
	mentor.asset = Details.clean({"id": Details.new_id(), "kind": "assembly", "name": mentor.title, "category": "Characters", "tags": ["bracken", "keeper"],
		"view": "Front", "physical": {"width": 3, "height": 6, "unit": "ft"}}, mentor.dimensions)
	_seed_art = mentor
	_save(mentor, "keeper.pixelassembly", "keeper")
	var motion := Motion.new(mentor.dimensions, Art.capture(mentor).art)
	motion.name = "Bracken Keeper Movements"
	motion.set_directions(["Front", "Facing the river"])
	motion.describe_sequence("Lantern sway", "Front", "")
	var art: Art = motion.frame().art
	motion.insert_frames([{"art": art, "ms": 110}, {"art": art, "ms": 174}], 1)
	motion.set_duration([0], 72)
	var pos := Motion.default_pose({}, mentor.dimensions)
	pos.x = -4
	pos.y = 3
	pos.angle = 16
	motion.set_pose(attached, pos, [2])
	motion.add_sequence("River salute", "Facing the river", "", false, art)
	motion.insert_frames([{"art": art, "ms": 95}], 1)
	motion.set_duration([0], 124)
	var motion_file := folder.path_join("keeper.pixelmotion")
	_check(motion.save(motion_file) == OK, "save editable frames and direction-specific movements")
	_id.motion = catalog.register(motion_file, {"category": "Animations", "source": "Hand drawn", "tags": ["bracken", "keeper"]})
	var icon := _art("Trail marker icon", Vector2i(26, 26))
	_poly(icon, [[2,10],[9,2],[16,2],[23,9],[24,17],[17,24],[9,24],[2,17]], "#3d4356")
	_poly(icon, [[5,11],[10,5],[16,5],[21,10],[21,16],[16,21],[10,21],[5,16]], "#699c92")
	_poly(icon, [[12,7],[18,17],[13,15],[8,17]], "#ffe1a0")
	_save(icon, "marker.pixelstudio", "icon")
	var prop := _art("Copper milepost", Vector2i(36, 49))
	_rect(prop, Rect2i(14, 11, 7, 36), "#745b60")
	_poly(prop, [[3,11],[23,5],[33,14],[25,24],[4,22]], "#344756")
	_poly(prop, [[7,12],[22,8],[28,14],[23,20],[8,19]], "#8DA292")
	_rect(prop, Rect2i(12, 13, 10, 2), "#f4d098")
	_save(prop, "milepost.pixelstudio", "prop")
	var overview := _art("Bracken Reach overview", Vector2i(76, 48))
	_rect(overview, Rect2i(Vector2i.ZERO, overview.dimensions), "#60805b")
	_poly(overview, [[0,14],[22,20],[43,27],[58,23],[75,14],[75,26],[59,32],[40,35],[14,26],[0,23]], "#6096a3")
	for i in 7:
		_rect(overview, Rect2i(6 + 9*i, 32 + i % 3, 4, 3), "#a4ac76")
	_save(overview, "overview.pixelstudio", "overview")
	_make_terrain(overview, prop, icon)
	_check(not _id.values().has(""), "all source asset types are registered in one library")


func _make_terrain(overview: Artwork, prop: Artwork, icon: Artwork) -> void:
	var project := Terrain.new()
	project.name = "Bracken Reach terrain and panels"
	project.set_tile_size(Vector2i(16, 12))
	var tiles: Array = []
	for index in 3:
		var tile := _art(["Trail grass", "Canal water", "Grassy bank"][index], project.tile_size)
		_rect(tile, Rect2i(Vector2i.ZERO, tile.dimensions), ["#607a58", "#4b8896", "#69845c"][index])
		for spot in 8:
			_rect(tile, Rect2i(1 + spot * 7 % 13, 1 + spot * 3 % 10, 2, 1), ["#7d9c6a", "#84b8b1", "#bea87d"][index])
		if index == 2:
			_poly(tile, [[7,0],[9,3],[10,6],[12,10],[12,11],[15,11],[15,0]], "#4b8896")
		var source: Art = Art.capture(tile).art
		var record := Terrain.entry("tile", tile.title, tile.dimensions, source)
		record.edges = [["field", "field", "field", "field"], ["water", "water", "water", "water"], ["mixed", "water", "mixed", "field"]][index]
		if index == 1:
			_rect(tile, Rect2i(4, 3, 6, 1), "#b3d2b2")
			record.clip = [{"art": source, "ms": 110}, {"art": Art.capture(tile).art, "ms": 210}]
		tiles.append(record)
	project.add_many(tiles)
	var rows: Array = []
	for index in 2:
		var area := Rect2i(index * 38, 0, 38, 48)
		var piece := _art("West reach" if index == 0 else "East reach", area.size)
		piece.layers[0] = Artwork.make_layer("Region", overview.composite_region(area))
		if index == 1:
			piece.change_size(Vector2i(76, 96), true, Vector2i.ZERO)
			piece.add_layer()
			_rect(piece, Rect2i(18, 33, 14, 4), "#d0b482")
		var region := Terrain.entry("section", piece.title, piece.dimensions, Art.capture(piece).art, area.position)
		region.rect = area
		rows.append(region)
	rows.append(Terrain.entry("object", prop.title, prop.dimensions, Art.capture(prop).art))
	rows.append(Terrain.entry("picture", icon.title, icon.dimensions, Art.capture(icon).art))
	var panel := _art("Harbor notice panel", Vector2i(30, 24))
	_rect(panel, Rect2i(2, 2, 26, 20), "#3e485f")
	_rect(panel, Rect2i(4, 4, 22, 16), "#776c73")
	_rect(panel, Rect2i(6, 6, 18, 12), "#485969")
	for point: Vector2i in [Vector2i(4, 4), Vector2i(25, 4), Vector2i(4, 19), Vector2i(25, 19)]:
		_rect(panel, Rect2i(point, Vector2i.ONE * 2), "#ffe2a1")
	var frame := Terrain.entry("picture", panel.title, panel.dimensions, Art.capture(panel).art)
	frame.panel = {"borders": [8, 8, 8, 8], "repeat_edges": false, "repeat_center": false}
	rows.append(frame)
	_check(project.add_many(rows), "keep editable tiles, animated water, detailed sections, objects, and panel marks")
	var path := folder.path_join("bracken.pixelcollection")
	_check(project.save(path) == OK, "save a layered specialized collection")
	_id.atlas = catalog.register(path, {"category": "Terrain and maps", "tags": ["bracken", "terrain", "interface"]})
	_save(panel, "notice.pixelstudio", "panel")


func _save(art: Artwork, name: String, key: String) -> void:
	var path := folder.path_join(name)
	_check(art.save_project(path) == OK, "save " + art.title)
	_id[key] = catalog.register(path, {"name": art.title, "source": "Hand drawn"})


func _organize() -> void:
	await _click(view.find_child("Library_project", true, false) as Button)
	var form := _window("Start an artwork project")
	_input(form, "Projectname", "Bracken Reach · Game Art")
	_input(form, "Description", "Original lamps, figures, terrain and interfaces for a river trading post.")
	_input(form, "Sharedpalette", "#60805b #54a69d #ffe2a1")
	_input(form, "Viewingperspective", "Front")
	_input(form, "Charactersize", "72x96")
	await _accept("Start an artwork project")
	_project = view.project
	_check(not _project.is_empty() and catalog.group(_project, true).settings.viewpoint == "Front", "create named local project with optional standards")
	for group in [["Characters", ["keeper", "motion"]], ["Equipment and props", ["lantern", "prop"]], ["Terrain", ["atlas", "overview"]], ["Interface", ["icon", "panel"]]]:
		work.action("collection")
		form = _window("Name your collection")
		_input(form, "Collectionname", group[0])
		await _accept("Name your collection")
		_columns[group[0]] = view.scope
		var ids: Array = group[1].map(func(key: String) -> String: return _id[key])
		_check(catalog.arrange(view.scope, false, ids, true), "organize " + group[0])
	_check(catalog.project_items(_project).size() == 8, "project sees all collection contents")
	var extra := catalog.make_project("A second prototype")
	_check(catalog.arrange(extra, true, [_id.lantern], true) and catalog.project_items(extra) == [_id.lantern], "share one saved artwork across arbitrary projects")
	var nested := catalog.make_collection("Earlier directions", _project, _columns.Characters)
	_check(catalog.arrange(nested, false, [_id.motion], true) and catalog.collection_items(_columns.Characters).size() == 2, "nested collections share identities without copying pixels")
	var duplicated := catalog.make_collection("Characters copy", _project, "", "", catalog.collection_items(_columns.Characters))
	_check(catalog.move_collection(duplicated, -1) and catalog.arrange(duplicated, false, [_id.keeper], false) and FileAccess.file_exists(catalog.items[_id.keeper].path), "reorder a duplicate arrangement and remove a link without deleting original")
	catalog.edit(_id.icon, {"category": "Custom signage", "tags": ["river", "menu"], "use": "HUD", "favorite": true, "source": "Hand drawn"})
	view.scope = ""
	view.search.text = "trail"
	work.refresh()

	await _wait_thumbs()
	_check(view.rows.size() == 1 and view.rows[0].id == _id.icon, "live project search matches saved metadata")
	var filtered := catalog.search({"project": _project, "category": "Custom signage", "tag": "menu", "use": "HUD", "source": "Hand drawn", "min_side": 26, "max_side": 26, "favorite": true, "added_after": Catalog.now() - 60})
	_check(filtered.size() == 1 and filtered[0].id == _id.icon, "filter by dimensions, date, category, tag, intended use, favorites, and source")
	catalog.edit(_id.icon, {"archived": true})
	_check(catalog.search({"words": "trail"}).is_empty() and catalog.search({"words": "trail", "archived": true}).size() == 1, "archive without deleting the source")
	catalog.edit(_id.icon, {"archived": false})
	view.search.text = ""
	work.refresh()
	_choose(["keeper", "lantern", "prop"])
	await _wait_thumbs()
	await _capture("01-game-artwork-project")
	await _click(view.find_child("Library_compare", true, false) as Button)
	await _capture("02-artwork-comparison")
	await _accept("Compare your artwork")
	_check(catalog.save_revision(_id.keeper, "Approved coat and lantern", true), "keep a named approved artwork revision")
	var saved_hash := Source.streaming_hash(catalog.items[_id.keeper].path)
	var variation := catalog.variation(_id.keeper, "Keeper winter variation", _project)
	_check(not variation.is_empty() and Source.streaming_hash(catalog.items[variation].path) == saved_hash, "duplicate a specific assembly as an independent editable file")
	var revision := catalog.restore_revision(_id.keeper, 0)
	_check(not revision.is_empty() and Source.streaming_hash(catalog.items[_id.keeper].path) == saved_hash, "restore historical artwork as new copy while keeping active original")
	_check(not catalog.drop_revision(_id.keeper, 0), "approved artwork requires specific confirmation to remove")
	var reopened := Catalog.new(catalog.directory)
	_check(reopened.project_items(_project).size() == 9 and reopened.items[_id.keeper].revisions[0].approved, "reopen project, nested collections, links, and approved history")
	_check(catalog.update_project(_project, {"cover": _id.keeper, "style_refs": [_id.icon, _id.lantern]}), "keep an optional project cover and shared artwork references")
	var old := Source.describe(_legacy_art)
	_check(old.get("layers") == 2 and Source.open_artwork(_legacy_art).has("document"), "original version-one artwork still indexes and opens")


func _exports() -> void:
	_choose(["keeper", "motion"])
	work.export_folder = folder.path_join("character")
	await _click(view.find_child("Library_export", true, false) as Button)
	await _accept("Prepare artwork for export")
	await _idle()
	await _capture("03-character-export-preview")
	await _accept("Review planned export")
	await _idle()
	_check(FileAccess.file_exists(folder.path_join("character/bracken-watch-keeper.png")), "unified workspace writes a finished original character")
	var sheet := folder.path_join("character/bracken-keeper-movements.frames.json")
	var metadata := Sheet.read_companion(sheet)
	_check(not metadata.has("error") and metadata.frames.size() == 5 and metadata.frames[2].duration_ms == 174 and metadata.frames[3].direction == "Facing the river", "verify exact character sheet count, timing, and named direction")
	assert(not metadata.has("error"), "main workspace sheet is required for compatibility tests")
	var checked := Sheet.import_companion(sheet)
	_check(checked.has("movements") and checked.movements.size() == 2, "reimport actual image pixels and movement data")
	for profile in ["godot", "phaser"]:
		var support := _export(["keeper", "motion"], profile, folder.path_join(profile), {"rows": 1, "columns": 2})
		_check(support.files.size() > 3 and support.issues.is_empty(), "write split sheets for " + profile)
		if profile == "godot":
			_check(FileAccess.file_exists(folder.path_join("godot/pixel-studio-import.gd")), "include the Godot SpriteFrames reader")
		else:
			_check(FileAccess.file_exists(folder.path_join("phaser/bracken-keeper-movements.phaser-animations.json")), "include Phaser atlas and timing files")
	_choose(["motion"])
	work.export_folder = folder.path_join("phaser-ui")
	work._export_form(Export.defaults("phaser"))
	await _accept("Prepare artwork for export")
	await _idle()
	await _capture("04-phaser-split-sheet-plan")
	await _accept("Review planned export")
	await _idle()
	var stills := _export(["motion"], "game", folder.path_join("frames"), {"action": "frames", "direction": "Front", "sizes": "32x48"})
	_check(stills.issues.is_empty() and stills.files.size() == 4, "export only front animation pictures plus timing at an explicit size")
	var layers := _export(["keeper"], "game", folder.path_join("layers"), {"action": "layers"})
	_check(layers.issues.is_empty() and layers.files.size() == 3, "separate layered character exports retain each layer")
	var atlas := _export(["atlas", "overview", "prop", "icon"], "atlas", folder.path_join("atlas"), {"format": "png"})
	_check(atlas.issues.is_empty() and FileAccess.file_exists(folder.path_join("atlas/atlas-manifest.json")), "write Atlas-ready terrain, places, icons and overview")
	_choose(["atlas", "overview", "prop", "icon"])
	work.export_folder = folder.path_join("atlas-plan")
	work._export_form(Export.defaults("atlas"))
	await _accept("Prepare artwork for export")
	await _idle()
	await _capture("05-atlas-package-file-review")
	_close("Review planned export")
	var web := _export(["atlas", "icon", "panel", "motion"], "website", folder.path_join("web"), {"format": "webp", "sizes": "32x32 74x40"})
	_check(web.issues.is_empty() and FileAccess.file_exists(folder.path_join("web/artwork-samples.css")), "export web artwork, CSS, sized panel copies, and animated PNG")
	var webp := Image.new()
	_check(webp.load(folder.path_join("web/trail-marker-icon-32x32.webp")) == OK and webp.get_size() == Vector2i(32, 32) and webp.get_pixel(0, 0).a == 0, "decode lossless WebP with transparency at the selected size")
	var jpeg := _export(["icon"], "website", folder.path_join("web"), {"action": "finished", "format": "jpg", "quality": 95, "background": "#d8b698", "sizes": "48x48", "metadata": false})
	var photo := Image.new()
	_check(jpeg.issues.is_empty() and photo.load(folder.path_join("web/trail-marker-icon.jpg")) == OK and photo.get_size() == Vector2i(48, 48), "decode a JPEG with explicitly chosen size and quality")
	if not photo.is_empty():
		_check(photo.get_pixel(0, 0).a == 1 and photo.get_pixel(0, 0).is_equal_approx(Color("#d8b698")) or (photo.get_pixel(0, 0).a == 1 and absf(photo.get_pixel(0, 0).r - 0.85) < 0.06), "JPEG fills transparent space with the approved background")
	_choose(["atlas", "icon", "panel"])
	work.export_folder = folder.path_join("web-plan")
	var prefs := Export.defaults("website")
	prefs.sizes = "32x32 74x40"
	work._export_form(prefs)
	await _accept("Prepare artwork for export")
	await _idle()
	await _capture("06-website-pictures-and-interface-plan")
	_close("Review planned export")
	var saved := catalog.save_profile("Web icons and river panels", "website", prefs)
	var duplicate := catalog.save_profile("Web icons alternate", "website", prefs)
	_check(not saved.is_empty() and saved != duplicate and catalog.update_project(_project, {"profile": saved}), "save, duplicate and attach export preferences")
	var plan := Export.plan([catalog.items[_id.icon]], folder.path_join("web"), {"profile": "website", "action": "finished", "format": "jpg", "conflict": "skip", "metadata": false}, [])
	_check(plan.skipped.size() == 1 and plan.jobs.is_empty(), "skip an existing export without overwriting any files")
	plan = Export.plan([catalog.items[_id.icon]], folder.path_join("web"), {"profile": "website", "action": "finished", "format": "jpg", "conflict": "keep", "metadata": false}, [])
	_check(plan.jobs.size() == 1 and plan.jobs[0].base.ends_with("-02"), "keep both colliding names with distinct output groups")
	var replace := Export.plan([catalog.items[_id.icon]], folder.path_join("web"), {"profile": "website", "action": "finished", "format": "jpg", "conflict": "replace", "metadata": false}, [])
	_check("trail-marker-icon.jpg" in replace.conflicts, "preflight reports exact replacements")
	var stop := Task.new()
	stop.cancel()
	var cancelled := Export.write(replace, stop)
	_check(cancelled.cancelled and cancelled.files.is_empty(), "cancelled export leaves earlier files intact")
	var protected_export := Export.plan([catalog.items[_id.icon]], folder, {"profile": "game", "action": "editable", "names": "marker", "conflict": "replace"}, [catalog.items[_id.icon].path])
	_check(protected_export.jobs[0].base == "marker-02", "known originals are protected even with replace selected")
	_check(not catalog.items[_id.keeper].exports.is_empty(), "visible export workflow records finished output history")


func _export(keys: Array, profile: String, path: String, custom: Dictionary) -> Dictionary:
	var items: Array = keys.map(func(key: String) -> Dictionary: return catalog.items[_id[key]])
	var options := Export.defaults(profile)
	options.merge(custom, true)
	var plan := Export.plan(items, path, options, [])
	_check(not plan.has("error") and plan.total > 0, "plan " + profile + " output files")
	var result := Export.write(plan, Task.new())
	if not result.get("issues", []).is_empty():
		printerr(result.issues)
	return result


func _transfer() -> void:
	_choose(["keeper", "lantern", "motion", "atlas", "icon", "overview"])
	work.action("pack")
	await _capture("07-portable-project-size-preview")
	await _accept("Move artwork to another computer")
	await _file("Save a portable artwork package", folder.path_join("bracken.pixelpack"))
	await _idle()
	var checked := Pack.read(folder.path_join("bracken.pixelpack"))
	_check(checked.has("manifest") and checked.manifest.records.size() == 9, "verified portable copy contains every linked editable project item")
	work._check_package(folder.path_join("bracken.pixelpack"), false)
	await _idle()
	await _capture("08-portable-import-review")
	await _accept("Review artwork to import")
	await _idle()
	var imported := work.catalog
	_check(imported != catalog and imported.project_items(work.view.project).size() == 9, "import the project into an isolated library through the visible review")
	var assembly := imported.search({"type": "Assembly"})[0]
	var art: Artwork = Source.open_artwork(assembly.path).document
	_check(art.layers.size() == 2 and art.placements.size() == 2, "transfer keeps the layers and component relationships intact")
	var original := Source.streaming_hash(catalog.items[_id.keeper].path)
	_rect(art, Rect2i(43, 66, 2, 2), "#ca7b81")
	_check(art.save_project(assembly.path) == OK and Source.streaming_hash(catalog.items[_id.keeper].path) == original, "editing an imported project leaves the original file intact")
	work._use_library(catalog)
	view.project = _project
	work.refresh()
	work.action("backup")
	await _capture("09-verified-backup-preview")
	await _accept("Back up this artwork library")
	await _file("Save a portable artwork package", folder.path_join("bracken.pixelbackup"))
	await _idle()
	var backup := Pack.read(folder.path_join("bracken.pixelbackup"))
	_check(backup.has("manifest") and backup.manifest.kind == "backup" and backup.files.size() > backup.manifest.records.size(), "backup verifies checksums and includes the selected revision history")
	work._check_package(folder.path_join("bracken.pixelbackup"), true)
	await _idle()
	await _capture("10-isolated-restore-preview")
	await _accept("Review artwork to restore")
	await _idle()
	var restored := work.catalog
	_check(restored != catalog and restored.revision_bytes() > 0 and restored.items.size() == catalog.items.size(), "isolated backup restores artwork, revisions, projects and collections")
	var count := restored.items.size()
	var merged := Pack.restore(backup, restored, Task.new())
	_check(merged.has("library") and restored.items.size() == count * 2, "identity conflicts merge as independent copies")
	_check(Source.streaming_hash(catalog.items[_id.keeper].path) == original, "backup and restore preserve the original library")
	var data := FileAccess.get_file_as_bytes(folder.path_join("bracken.pixelbackup"))
	data[data.size() - 1] ^= 19
	Artwork.write_local(folder.path_join("damaged.pixelbackup"), data)
	_check(Pack.read(folder.path_join("damaged.pixelbackup")).has("error"), "corrupted package fails verification")
	var encoded := JSON.stringify({"version": 1, "kind": "backup", "files": [{"name": "../escape.png", "bytes": 1, "sha256": "0".repeat(64)}], "records": [], "projects": [], "collections": [], "profiles": []}).to_utf8_buffer()
	var raw := Pack.SIGNATURE.to_ascii_buffer()
	var header := PackedByteArray([0, 0, 0, 0])
	header.encode_u32(0, encoded.size())
	raw.append_array(header)
	raw.append_array(encoded)
	raw.append(0)
	Artwork.write_local(folder.path_join("unsafe.pixelbackup"), raw)
	_check(Pack.read(folder.path_join("unsafe.pixelbackup")).has("error") and not FileAccess.file_exists(folder.path_join("escape.png")), "unsafe file names are refused before extraction")
	work._use_library(catalog)
	view.project = _project
	work.refresh()


func _large() -> void:
	var count := 5000
	var root_path := folder.path_join("synthetic-files")
	DirAccess.make_dir_recursive_absolute(root_path)
	var paths: Array = []
	var seed := Artwork.blank(Vector2i(24, 20))
	var start := Time.get_ticks_msec()
	for index in count:
		var color := Color.from_hsv(float(index % 360) / 360, 0.45, 0.7)
		seed.fill(color)
		seed.fill_rect(Rect2i(4 + index % 9, 3, 5, 9), Color("#e9c78c"))
		var path := root_path.path_join("Synthetic tile study %04d.png" % (index + 1))
		Artwork.write_local(path, seed.save_png_to_buffer())
		paths.append(path)
	print("Synthetic fixture generation: %d ms." % (Time.get_ticks_msec() - start))
	var index := Catalog.new(folder.path_join("synthetic-library"))
	start = Time.get_ticks_msec()
	var imported := index.register_many(paths, {"category": "Synthetic measurement", "tags": ["test-only"], "source": "synthetic"})
	var import_ms := Time.get_ticks_msec() - start
	_check(imported.ids.size() == count, "index 5,000 synthetic records without decoding any full artwork")
	start = Time.get_ticks_msec()
	index = Catalog.new(index.directory)
	var startup := Time.get_ticks_msec() - start
	start = Time.get_ticks_usec()
	var full := index.search({"words": "synthetic tile", "category": "Synthetic measurement", "tag": "test-only"})
	var filter_us := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	var result := index.search({"words": "study 4389", "min_side": 24, "max_side": 24})
	var search_us := Time.get_ticks_usec() - start
	_check(full.size() == count and result.size() == 1, "indexed search and filters operate on all 5,000 records")
	work._use_library(index)
	start = Time.get_ticks_msec()
	work.refresh()
	await _wait_thumbs()
	var thumb_ms := Time.get_ticks_msec() - start
	_check(work.thumbs.size() <= View.PAGE and view.rows.size() == count, "initial browse lazily loads only the first page")
	start = Time.get_ticks_msec()
	for _index in 4:
		view._shift(1)
		await _wait_thumbs()
	var page_ms := Time.get_ticks_msec() - start
	_check(work.thumbs.size() <= 120 and view.page == 4, "scroll pages while retaining a bounded thumbnail cache")
	await _capture("11-synthetic-library-5000")
	start = Time.get_ticks_msec()
	var plan := Export.plan(full.slice(0, 24), folder.path_join("synthetic-export"), {"action": "finished", "metadata": false}, [])
	var exported := Export.write(plan, Task.new())
	var export_ms := Time.get_ticks_msec() - start
	_check(exported.files.size() == 24, "export a batch directly from the measured large library")
	print("5,000 records: initial indexing %d ms; reopen %d ms; filtering %.1f ms; exact search %.1f ms; first page %d ms; four more pages %d ms; export 24 pictures %d ms." % [import_ms, startup, filter_us / 1000.0, search_us / 1000.0, thumb_ms, page_ms, export_ms])
	work._use_library(catalog)
	view.project = _project
	work.refresh()


func _ai(real: bool) -> void:
	studio._show_workspace("Create Artwork")
	var helper = studio._assisted
	helper._pick_provider(0)
	helper.cloud.connect_key("pass-nine-simulation-only")
	helper.cloud.simulated_transport = _simulate
	helper.store.set_allowance(2000000)
	helper._prompt.text = "Simulated picture for provider approval and isolation checks"
	helper._confirm_request()
	await process_frame
	_check(sent == 0 and _window("Review your OpenAI request") != null, "online service still asks for approval")
	await _accept("Review your OpenAI request")
	await _until(func() -> bool: return helper.active.is_empty() and not helper._work, 15000, "simulated online reply")
	_check(sent == 1 and helper.result_job.get("simulated", false), "one explicitly simulated provider call")
	helper.cloud.disconnect_key()
	helper.cloud.simulated_transport = Callable()
	helper._select_offline_model("sd15")
	helper._prompt.text = OFFLINE_PROMPT
	if not real:
		helper._confirm_request()
		_check(helper.active.is_empty() and sent == 1, "unavailable offline provider does not send an online request")
		return
	var provider = helper.provider
	var charged: int = helper.store.calls.size()
	_check(provider.ready_to_create(), "approved local model is ready")
	if not provider.ready_to_create():
		return
	var job: Dictionary = helper._job()
	job.seed = 90917
	job.quality = 1
	helper._submit(job, provider, 0)
	studio._show_workspace("Artwork Library")
	await process_frame
	_check(work.view.visible and not helper.active.is_empty(), "library stays responsive while the local model generates")
	await _until(func() -> bool: return helper.active.is_empty() and not helper._work, 240000, "real local generation completes")
	_check(helper.result != null and helper.result_job.get("provider") == "sd15", "actual approved offline model produced artwork")
	if not helper.result or helper.result_job.get("provider") != "sd15":
		printerr(helper._status.text)
		return
	print("Real offline artwork: %s %.2f seconds at %s." % [provider.last_device, provider.last_elapsed_ms / 1000.0, helper.result.get_size()])
	studio._show_workspace("Create Artwork")
	await _capture("12-real-offline-artwork")
	studio._open_assisted_drawing(helper.result, "")
	await process_frame
	var drawing: Artwork = studio.document
	_check(drawing.layers.size() == 1, "open offline artwork in the editable drawing workspace")
	drawing.add_layer()
	drawing.rename_layer("Local brush correction")
	_rect(drawing, Rect2i(271, 251, 2, 5), "#fff0b7")
	drawing.title = "Mushroom lantern · saved local artwork"
	_save(drawing, "local-lantern.pixelstudio", "ai")
	catalog.edit(_id.ai, {"source": "Offline AI and hand edits", "tags": ["bracken", "lamp"]})
	catalog.arrange(_columns["Equipment and props"], false, [_id.ai], true)
	studio._show_workspace("Artwork Library")
	view.project = _project
	view.scope = _columns["Equipment and props"]
	work.refresh()
	_choose(["ai"])
	await _wait_thumbs()
	await _capture("13-offline-artwork-saved-to-project")
	var exported := _export(["ai"], "game", folder.path_join("saved-ai"), {"action": "finished"})
	_check(exported.files.size() == 2 and helper.store.calls.size() == charged and sent == 1, "saved offline artwork is exported with no new generation or charge")
	var packed := Source.open_artwork(catalog.items[_id.ai].path)
	_check(packed.has("document") and packed.document.layers.size() == 2, "offline output remains reusable with a separate correction layer")


func _simulate(_endpoint: String, _payload: PackedByteArray) -> Dictionary:
	sent += 1
	var image := Artwork.blank(Vector2i(24, 24))
	image.fill_rect(Rect2i(6, 5, 12, 13), Color.AQUAMARINE)
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": 200, "body": JSON.stringify({"data": [{"b64_json": Marshalls.raw_to_base64(image.save_png_to_buffer())}]}).to_utf8_buffer()}


func _art(title: String, size: Vector2i) -> Artwork:
	var drawing := Artwork.new(size)
	drawing.title = title
	return drawing


func _point(title: String, at: Vector2i) -> Dictionary:
	return {"name": title, "pixel": Details.packed(at), "match": "bracken", "direction": 0.0}


func _part(drawing: Artwork, title: String, at: Vector2i, parent := "") -> String:
	if not drawing.layers[0].group.is_empty():
		drawing.add_layer()
	var id := Details.new_id()
	drawing.layers[drawing.selected].name = title
	drawing.layers[drawing.selected].group = id
	drawing.placements[id] = {"name": title, "source": id, "revision": 1, "points": [_point("Join", at)],
		"pivot": Details.packed(at), "attached_to": parent, "size": Details.packed(drawing.dimensions), "position": [0, 0]}
	return id


func _poly(drawing: Artwork, vertices: Array, shade: String) -> void:
	var points := PackedVector2Array()
	for vertex in vertices:
		points.append(Vector2(vertex[0], vertex[1]))
	if drawing.begin_pixels():
		drawing.paint_coverage(Selection.polygon(points, Rect2i(Vector2i.ZERO, drawing.dimensions)), Color(shade))
		drawing.finish_pixels()


func _rect(drawing: Artwork, area: Rect2i, shade: String) -> void:
	if drawing.begin_pixels():
		drawing.paint_rectangle(area.position, area.end - Vector2i.ONE, Color(shade), true)
		drawing.finish_pixels()


func _choose(keys: Array) -> void:
	view.focus_ids.clear()
	for key in keys:
		view.focus_id = _id[key]
		view.focus_ids[_id[key]] = true
	work._show_page()


func _input(window: Window, name: String, value: String) -> void:
	var field := window.find_child(name, true, false) as LineEdit if window else null
	_check(field != null, "field " + name + " is available")
	if field:
		field.text = value


func _window(title: String, within: Node = null) -> Window:
	var parent := within if within else studio
	for child in parent.get_children():
		if child is Window and child.visible and not child.is_queued_for_deletion() and child.title == title:
			return child
		var nested := _window(title, child)
		if nested:
			return nested
	return null


func _close(title: String) -> void:
	var dialog := _window(title) as ConfirmationDialog
	if dialog:
		dialog.hide()
		dialog.queue_free()


func _accept(title: String) -> void:
	await process_frame
	var dialog := _window(title) as AcceptDialog
	_check(dialog != null, "opened " + title)
	if dialog:
		dialog.confirmed.emit()
	await process_frame


func _file(heading: String, path: String) -> void:
	await process_frame
	var dialog := _window(heading) as FileDialog
	_check(dialog != null, "choose file " + path.get_file())
	if dialog:
		dialog.file_selected.emit(path)
	await process_frame


func _click(button: Button) -> void:
	_check(button != null, "the requested control is present")
	if not button:
		return
	await process_frame
	if not desktop:
		button.pressed.emit()
		await process_frame
		return
	var at := button.get_global_rect().get_center()
	_check(root.get_visible_rect().has_point(at), "the control is reachable on the Windows desktop")
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await process_frame


func _capture(title: String) -> void:
	if not desktop:
		return
	await process_frame
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and image.save_jpg(folder.path_join(title + ".jpg"), 0.92) == OK, "desktop screenshot " + title)


func _idle() -> void:
	await _until(func() -> bool: return not work._thread, 60000, "background operation completed")
	await process_frame


func _wait_thumbs() -> void:
	await _until(func() -> bool: return not work._thumb_thread, 60000, "visible thumbnails loaded")


func _until(predicate: Callable, timeout: int, caption: String) -> void:
	var deadline := Time.get_ticks_msec() + timeout
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(predicate.call(), caption)


func _check(okay: bool, label: String) -> void:
	checks += 1
	if not okay:
		failures += 1
		printerr("FAIL: ", label)


func _arg(args: Array, flag: String) -> String:
	var index := args.find(flag)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else ""
