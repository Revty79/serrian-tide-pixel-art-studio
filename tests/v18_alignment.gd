extends SceneTree

const Practice = preload("res://src/anatomy_practice.gd")
const Motion = preload("res://src/animation_project.gd")
const Art = preload("res://src/artwork.gd")
var app
var errors := 0
var passed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> bool:
	print("PASS " if value else "FAIL ", label)
	if value:
		passed += 1
	else:
		errors += 1
	return value


func _dialog(title: String):
	var todo: Array[Node] = [app]
	while not todo.is_empty():
		var item: Node = todo.pop_back()
		if item is Window and item.visible and not item.is_queued_for_deletion() and item.title.contains(title):
			return item
		todo.append_array(item.get_children())
	return null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testing-profile" not in args or "--artwork-home" not in args or "--receipt" not in args:
		quit(2)
		return
	var folder := args[args.find("--receipt")+1].path_join("alignment")
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(2)
		return
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app = current_scene
	var art := Practice.courier()
	var image := art.composite()
	var original := folder.path_join("Original.pixelstudio")
	var other := folder.path_join("Other.pixelstudio")
	art.save_project(original)
	var alt := Practice.courier()
	alt.layers[0].image.flip_h()
	alt.save_project(other)
	var one := FileAccess.get_sha256(original)
	var two := FileAccess.get_sha256(other)
	var project := Motion.new(image.get_size(),Motion.Art.capture(art).art)
	project.set_directions(["Front","Left","Right"])
	project.set_master(image, "Courier")
	project.set_guides(true, 115, Vector2i(48,112), "")
	project.preparation = {}
	var path := folder.path_join("Prior layout.pixelmotion")
	project.save(path)
	project = Motion.load_file(path).project
	app._animation._show_project(project, [], "Character Production")
	check(project.preparation.is_empty(), "Older layout has no character settings")
	app._character_production._setup(project)
	await process_frame
	var dialog = _dialog("Character project settings")
	if not check(dialog!=null,"Open settings for the existing project"):
		quit(1)
		return
	dialog.confirmed.emit()
	await process_frame
	check(project.preparation.origin==[48,112] and project.preparation.ground==115 and project.guides.origin==[48,112], "Accepting settings preserves existing alignment")
	var height := image.get_used_rect().size.y
	check(project.preparation.standing_height==height, "Visible primary reference sets the standing height")
	project.set_guides(true, 110, Vector2i(49,110), "")
	var scaled := Motion.scale_movements(project._capture(), 0.75)
	if check(scaled.has("sequences") and project.accept_scale(scaled), "Apply a smaller shared movement scale"):
		check(project.preparation.standing_height==roundi(height * 0.75) and project.master_picture().get_data()==image.get_data(), "Standing size changes independently of approved pixels")
		check(project.preparation.origin==[49,110] and project.preparation.ground==110, "New alignment survives scaling")
	app._animation._approve_drawing(alt, project, "Right", other, false)
	await process_frame
	for target in [original, other]:
		var job := {"direction":"Left","character_name":"Courier","drawing_size":project.dimensions,"source_path":original,
			"images":[image],"character_preparation":project.preparation, "reference_destination":{
			"project":project.get_instance_id(),"revision":project.revision,"guides":project.guides}}
		app._animation.finish_still(image, job)
		await process_frame
		var view = _dialog("Finish the Left reference")
		if not check(view!=null, "Directional review"):
			break
		var deadline := Time.get_ticks_msec()+10000
		while not view._ready_project and Time.get_ticks_msec()<deadline:
			await process_frame
		if not check(view._ready_project!=null, "Local reference ready"):
			break
		view._approve_reference.pressed.emit()
		await process_frame
		await process_frame
		var picker = _dialog("Save the editable directional reference")
		if not check(picker!=null, "Approval opens save dialog"):
			break
		picker.hide()
		picker.file_selected.emit(target)
		await process_frame
		var warning = _dialog("Save a separate copy")
		if not check(warning!=null and app._workspace=="Draw Artwork" and app.document.has_meta("protect_approved"), "Protect " + target.get_file() + " and recover the unsaved copy"):
			break
		warning.hide()
		warning.queue_free()
		var copy: String = folder.path_join("Copy-" + target.get_file())
		app._save_to(copy, Callable())
		await process_frame
		check(Art.load_project(copy).has("document") and not project.directional_masters.has("Left"), "Separate editable copy reopens without automatic approval")
		app._show_workspace("Character Production")
		await process_frame
	check(one==FileAccess.get_sha256(original) and two==FileAccess.get_sha256(other), "Both source files remain byte-identical")
	print("ALIGNMENT_RESULT passed=",passed," errors=",errors)
	if errors:
		quit(1)
	else:
		app._finish_close()
