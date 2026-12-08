extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Selection = preload("res://src/art_selection.gd")
const Details = preload("res://src/component_details.gd")
const Motion = preload("res://src/animation_project.gd")
const MotionArt = preload("res://src/animation_art.gd")
const Collection = preload("res://src/specialty_project.gd")
const Original = preload("res://src/character_construction.gd")
const Fashion = preload("res://src/character_profile.gd")
const Convert = preload("res://src/art_operations.gd")
const Component = preload("res://src/component_art.gd")
const Store = preload("res://src/recovery_store.gd")

var studio
var folder: String
var desktop := false
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	desktop = args.has("--desktop")
	folder = ProjectSettings.globalize_path("res://build/pass-10-" + Details.new_id().left(10))
	DirAccess.make_dir_recursive_absolute(folder)
	print("Pass 10 output folder: ", folder)
	_selection()
	_recovery_limits()
	await _open_studio()
	await _recovery()
	await _catalog()
	var photo := args.find("--photo")
	if photo >= 0 and photo + 1 < args.size():
		await _photograph(args[photo + 1])
	studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 10: %d checks, %d failures. Godot tracked peak %.1f MiB." % [checks, failures, OS.get_static_memory_peak_usage() / 1048576.0])
	quit(0 if failures == 0 else 1)


func _open_studio() -> void:
	studio = Studio.instantiate()
	studio.personal_folder = folder.path_join("personal")
	root.add_child(studio)
	await process_frame
	await process_frame


func _selection() -> void:
	var size := Vector2i(27, 18)
	for hole in [Rect2i(5, 5, 8, 7), Rect2i(-2, 4, 8, 20), Rect2i(3, 0, 2, 18)]:
		var area = Selection.rectangle(hole).reverse(size)
		var fast: Image = area.outline_image()
		area._rectangular_hole = Rect2i()
		_check(fast.get_data() == area.outline_image().get_data(), "optimized reverse preview has identical edge and interior alpha")
	var partial = Selection.rectangle(Rect2i(1, 1, 2, 4)).combine(Selection.rectangle(Rect2i(4, 0, 2, 5)), 1)
	var combined = partial.combine(Selection.rectangle(Rect2i(0, 0, 1, 1)), 1)
	_check(combined.includes(Vector2i(5, 0)) and combined.includes(Vector2i(5, 2)) and not combined.includes(Vector2i(3, 4)), "combining an irregular mask keeps the rightmost run on every row")
	_check(Artwork.valid_size(Vector2i(4096, 1)) and Artwork.valid_size(Vector2i(1, 4096)) and not Artwork.valid_size(Vector2i(4097, 1)), "independent verified per-side limits")


func _recovery_limits() -> void:
	var store := Store.new(folder.path_join("recovery-capacity"))
	var drawing := _painted("Recovery limit test")
	var id := Details.new_id()
	var first := store.write(id, "drawing", drawing.title, "", drawing.save_project)
	if not first.has("entry"):
		_check(false, "initial recovery entry writes")
		return
	var supersede := store.write(id, "drawing", drawing.title, "", func(_path: String) -> Error: return ERR_CANT_CREATE)
	_check(supersede.has("error") and store.entries()[0].payload == first.entry.payload, "failed replacement preserves the last complete recovery copy")
	for index in range(1, Store.MAX_COPIES):
		store.write(Details.new_id(), "drawing", "Checkpoint %d" % index, "", drawing.save_project)
	var full := store.write(Details.new_id(), "drawing", "Overflow", "", drawing.save_project)
	_check(full.has("error") and store.entries().size() == Store.MAX_COPIES, "recovery rejects additional copies at its record limit")
	var refreshed := store.write(id, "drawing", drawing.title, "", drawing.save_project)
	_check(refreshed.has("entry") and not FileAccess.file_exists(store.data_path(first.entry)), "an existing entry can rotate even at the record limit")


func _recovery() -> void:
	var source := folder.path_join("last-saved.pixelstudio")
	var drawing := _painted("Juniper light")
	_check(drawing.save_project(source) == OK, "save a normally editable drawing")
	drawing.mark_saved(source)
	var original_hash := FileAccess.get_sha256(source)
	studio._install_document(drawing)
	_ink(drawing, Vector2i(8, 7), Color.AQUA)
	var workflow = studio._recovery
	_check(not workflow.checkpoint(), "automatic recovery waits while a change is recent")
	await create_timer(5.8).timeout
	_check(workflow.store.entries().size() == 1, "automatic checkpoint runs after drawing pauses")
	_check(FileAccess.get_sha256(source) == original_hash, "automatic checkpoint preserves the saved file")
	var original := Original.new()
	original.set_value("name", "Juniper keeper")
	original.place_shapes()
	studio._install_original(original)
	var outfit := Fashion.new()
	outfit.state.name = "Juniper traveler"
	studio._install_character(outfit)
	var motion := Motion.new(drawing.dimensions, MotionArt.capture(drawing).get("art"))
	motion.name = "Juniper lantern sway"
	studio._animation._show_project(motion)
	var collection := Collection.new()
	collection.set_notes("Juniper hillside collection", {"style": "Painted pixel study"})
	studio._specialty._swap(collection)
	for index in 7:
		workflow.checkpoint(true)
		workflow._finish_write(true)
	var records: Dictionary = {}
	for row in workflow.store.entries():
		records[row.kind] = row
	_check(records.size() == 5, "checkpoint stores drawing, construction, demo Fashion, animation and collection")
	if not records.has_all(["drawing", "original", "fashion", "animation", "collection"]):
		return
	var store: Store = workflow.store
	var interrupted := store.write(Details.new_id(), "drawing", "Interrupted copy", "", drawing.save_project)
	_check(interrupted.has("entry"), "prepare an isolated interrupted-write fixture")
	if interrupted.has("entry"):
		var broken := FileAccess.open(store.data_path(interrupted.entry), FileAccess.WRITE)
		broken.store_8(0)
		broken.close()
	studio.queue_free()
	await process_frame
	await _open_studio()
	await process_frame
	workflow = studio._recovery
	_check(workflow.button.visible and is_instance_valid(workflow._notice), "next studio session displays the recovery chooser")
	if desktop and is_instance_valid(workflow._notice):
		var dialog: Window = workflow._notice
		var confirm := workflow._notice.get_ok_button() as Button
		_check(confirm.get_global_rect().end.y + dialog.position.y < root.size.y, "recovery buttons fit inside the studio window")
	await _capture("01-recovery-after-interruption")
	if is_instance_valid(workflow._notice):
		workflow._dismiss(workflow._notice)
	_check(workflow.store.entries().any(func(row: Dictionary) -> bool: return row.title == "Interrupted copy" and not row.readable), "an incomplete copy leaves the other recovery choices available")
	workflow._restore(records.drawing, store.data_path(records.drawing))
	var recovered: Artwork = studio.document
	_check(recovered.is_dirty() and recovered.path.is_empty() and recovered.protected_path == source, "recovered drawing asks for its own name")
	_check(recovered.composite().get_pixel(8, 7).is_equal_approx(Color.AQUA), "recovered drawing includes the unsaved stroke")
	_check(recovered.composite().get_pixel(0, 0).a == 0, "transparent pixels survive recovery")
	studio._save_to(source, Callable())
	_check(FileAccess.get_sha256(source) == original_hash, "a recovered drawing cannot overwrite its original through Save")
	for child in studio.get_children():
		if child is AcceptDialog:
			child.hide()
			child.queue_free()
	await process_frame
	var separate := folder.path_join("recovered.pixelstudio")
	studio._save_to(separate, Callable())
	_check(Artwork.load_project(separate).has("document"), "save and reopen a recovered copy under a new name")
	workflow.checkpoint(true)
	_check(not workflow.store.entries().any(func(row: Dictionary) -> bool: return row.id == records.drawing.id), "normal Save clears its automatic copy")
	for kind in ["original", "fashion", "animation", "collection"]:
		workflow._restore(records[kind], store.data_path(records[kind]))
		_check(workflow._active.has(kind), "restore an editable " + kind)
	_check(studio.construction != null and studio.construction.title() == "Juniper keeper" and studio.character.title() == "Juniper traveler", "both character recovery formats keep their working titles")
	_check(studio._animation.view.project.name == motion.name and studio._specialty.project.name == collection.name, "recovered animation and collection keep their original names")
	if interrupted.has("entry"):
		_check(store.discard(interrupted.entry), "discard the bounded incomplete copy")


func _catalog() -> void:
	var library = studio._library
	var drawing := _painted("Synthetic bracken tile")
	drawing.add_layer()
	_ink(drawing, Vector2i(8, 7), Color.GOLD)
	var pieces := folder.path_join("external-pieces")
	DirAccess.make_dir_recursive_absolute(pieces)
	var paths := []
	var started := Time.get_ticks_usec()
	for number in range(650):
		drawing.asset = Details.clean({"id": Details.new_id(), "revision": 1, "kind": "piece", "name": "Indexed test piece %04d" % number,
			"points": [{"name": "Grip", "pixel": [7, 7], "direction": 90}], "physical": {"width": 1, "height": 2, "unit": "ft"}}, drawing.dimensions)
		var path := pieces.path_join("piece-%04d.pixelpiece" % number)
		if drawing.save_project(path) == OK:
			paths.append(path)
	_check(paths.size() == 650, "write 650 individually usable synthetic component files")
	if paths.size() != 650:
		return
	studio._install_document(Artwork.new(Vector2i(48, 32)))
	studio._components.browse()
	library.browse_pieces("", "Draw Artwork")
	var catalog = library.catalog
	catalog.register_many(paths)
	library.refresh()
	_check(library.view.rows.size() == 650 and library.view.visible_rows().size() == 30, "browse the 650 pieces in bounded pages")
	library.view.search.text = "Indexed test piece 0649"
	library.view._filter()
	_check(library.view.rows.size() == 1 and library.view.rows[0].path == paths[649], "indexed search finds a piece beyond the previous shelf limit")
	var id: String = catalog.identified(paths[649])
	library._show_item(id)
	_check(library.view.use_piece.visible, "selected piece offers direct placement")
	await _capture("02-piece-beyond-the-shelf")
	library.action("place_piece")
	await process_frame
	var found: ConfirmationDialog
	for child in studio.get_children():
		if child is ConfirmationDialog and child.get("accept_piece") is Callable:
			found = child
			break
	_check(found != null and studio._workspace == "Draw Artwork", "catalog places through the existing adjustment preview")
	if not found:
		return
	var artwork_hash := FileAccess.get_sha256(paths[649])
	while found._dirty or found._worker:
		await process_frame
	found._review_apply()
	if is_instance_valid(found._confirm):
		found._confirm.confirmed.emit()
	await process_frame
	while studio._components._worker:
		await process_frame
	var target: Artwork = studio.document
	_check(target.placements.size() == 1 and target.layers.size() > 1, "placed catalog artwork stays independently editable")
	_check(FileAccess.get_sha256(paths[649]) == artwork_hash, "placing a copy preserves its source")
	_check(library.placement_source(drawing.asset.id) == paths[649], "an explicit update can find the uniquely registered source")
	print("650 reusable files indexed, searched and placed in %.1f ms." % ((Time.get_ticks_usec() - started) / 1000.0))


func _photograph(path: String) -> void:
	var source_hash := FileAccess.get_sha256(path)
	studio._import_picture(path)
	var original: Artwork = studio.document
	_check(not source_hash.is_empty() and original.protected_path == path, "import a real local JPEG into an editable drawing")
	var preview := Convert.convert_picture(original.composite(), {"detail": Vector2i(96, 72), "size": Vector2i(96, 72),
		"cleanup": false, "replace": false, "brightness": 0.04, "contrast": 1.1, "saturation": 1.0, "hue": 0.0,
		"palette": "#2c2232 #76504a #bd8267 #edba95", "levels": 4, "dither": false, "outline": false})
	var edited := Artwork.new(Vector2i(96, 72))
	edited.title = "Lunar surface color study"
	edited.layers[0] = Artwork.make_layer("Converted photograph", preview.picture)
	var mask = Selection.polygon(PackedVector2Array([Vector2(10, 56), Vector2(21, 34), Vector2(32, 22), Vector2(60, 24), Vector2(79, 55)]), Rect2i(Vector2i.ZERO, edited.dimensions))
	_check(edited.add_layer(), "add an independent refinement layer to the converted photo")
	_ink(edited, Vector2i(43, 29), Color("#edba95"))
	var cut := Component.extract(edited, [0, 1], mask, true)
	_check(cut.has("document"), "isolate and refine a photo region on separate layers")
	if not cut.has("document"):
		return
	var piece: Artwork = cut.document
	piece.asset = Details.clean({"id": Details.new_id(), "kind": "piece", "name": edited.title, "origin": "Local photograph color study"}, piece.dimensions)
	var saved := folder.path_join("lunar-study.pixelpiece")
	_check(piece.save_project(saved) == OK and Artwork.load_project(saved).has("document"), "save and reopen the local photo study for reuse")
	_check(piece.composite().get_pixel(0, 0).a == 0 and FileAccess.get_sha256(path) == source_hash, "reusable photo conversion preserves transparency and the original JPEG")
	studio._install_document(piece)
	await _capture("03-reusable-photo-study")


func _painted(title: String) -> Artwork:
	var drawing := Artwork.new(Vector2i(16, 16))
	drawing.title = title
	_ink(drawing, Vector2i(7, 7), Color.CORAL)
	return drawing


func _ink(drawing: Artwork, at: Vector2i, color: Color) -> void:
	if drawing.begin_pixels():
		drawing.paint_rectangle(at, at, color, true)
		drawing.finish_pixels()


func _capture(name: String) -> void:
	if not desktop:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join(name + ".jpg"), 0.88)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL Pass 10: ", label)
