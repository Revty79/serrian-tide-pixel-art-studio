extends SceneTree

const Fit = preload("res://src/equipment_fit.gd")
const Moves = preload("res://src/equipment_motion.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Art = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")
const Preview = preload("res://src/gallery_reader.gd")
const Files = preload("res://src/library_files.gd")
const Details = preload("res://src/component_details.gd")
const Browser = preload("res://src/artwork_browser.gd")
const Room = preload("res://src/fitting_room.gd")
const Practice = preload("res://src/anatomy_practice.gd")
const Render = preload("res://src/animation_render.gd")
const UI = preload("res://src/studio_style.gd")
var passed := 0
var failed := 0
var home := ""
var app
var desktop := false
var rig: Flat
var project: Motion
var outfit_path := ""
var walk_path := ""
var started := 0
var gallery: Browser
var room: Room


func _initialize():
	_run.call_deferred()


func check(value: bool, label: String) -> bool:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS " if value else "FAIL ", label)
	return value


func _run():
	var args := OS.get_cmdline_user_args()
	if "--artwork-home" not in args or "--receipt" not in args or "--testing-profile" not in args:
		quit(2)
		return
	home = args[args.find("--receipt")+1].replace("\\","/")
	DirAccess.make_dir_recursive_absolute(home)
	desktop = DisplayServer.get_name() != "headless"
	started = Time.get_ticks_msec()
	if not check(change_scene_to_file("res://studio.tscn") == OK, "Launch studio"):
		quit(2)
		return
	await process_frame
	await process_frame
	app = current_scene
	if desktop:
		await _model()
	_equipment()
	if rig:
		await _walk()
	if project:
		await _browse()
	print("V18_RESULT passed=",passed," failed=",failed," elapsed_ms=",Time.get_ticks_msec()-started," peak_bytes=",OS.get_static_memory_peak_usage())
	if failed:
		quit(1)
	else:
		app._finish_close()


func _piece(label: String, wide: int, tall: int, shade: String) -> Dictionary:
	var pixels := Art.blank(Vector2i(wide, tall))
	pixels.fill_rect(Rect2i(1,0,wide-2,tall),Color("#28334a"))
	pixels.fill_rect(Rect2i(0,2,wide,tall-4),Color("#28334a"))
	pixels.fill_rect(Rect2i(1,1,wide-2,tall-2),Color(shade))
	pixels.fill_rect(Rect2i(1,tall-3,wide-2,2),Color("#ffcc74"))
	pixels.fill_rect(Rect2i(2,1,maxi(1,wide/4),maxi(1,tall-4)), Color("#e9b981"))
	var paint = preload("res://src/demo_art.gd")
	var ink := "#233146"
	if "helmet" in label.to_lower():
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[1,13,1,8,4,4,10,1,20,1,27,4,30,10,30,14,27,14,26,11,5,11,4,14,1,14],ink)
		paint.poly(pixels,[2,10,4,6,10,2,19,2,25,4,29,10],shade)
		paint.poly(pixels,[5,8,8,4,15,2,12,4,11,8],"#a9d1e7")
		paint.bar(pixels,2,9,27,2,"#e2ab56")
		paint.bar(pixels,14,1,3,11,"#ffd88c")
	elif "sword" in label:
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[0,18,5,18,5,20,3,20,3,25,2,25,2,20,0,20],"#d69848")
		paint.poly(pixels,[1,17,1,4,3,0,4,4,4,17],"#9fc5d3")
		paint.bar(pixels,2,4,1,14,"#efffff")
	elif "shield" in label:
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[0,2,9,0,18,2,17,15,9,22,1,15],ink)
		paint.poly(pixels,[1,3,9,1,17,3,16,14,9,20,2,14],"#efb964")
		paint.poly(pixels,[3,5,9,3,15,5,14,13,9,18,4,13],shade)
		paint.poly(pixels,[9,5,12,10,9,15,6,10],"#efb964")
	elif label in ["Shirt","Armor"]:
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[0,2,9,0,15,4,21,0,wide-1,2,wide-4,tall-2,wide/2,tall-1,4,tall-2],ink)
		paint.poly(pixels,[1,3,9,1,15,6,21,1,wide-2,3,wide-5,tall-3,wide/2,tall-2,5,tall-3],shade)
		paint.bar(pixels,5,tall-5,wide-10,2,"#ddb067")
		paint.bar(pixels,wide/2-1,5,3,tall-6,"#f3c781")
	elif label=="Cape":
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[10,0,23,0,32,52,21,50,16,54,0,52],ink)
		paint.poly(pixels,[11,1,22,1,31,51,20,48,16,52,2,51],shade)
		paint.poly(pixels,[18,3,21,5,29,48,25,46],"#d26569")
	elif "boot" in label:
		pixels.fill(Color.TRANSPARENT)
		paint.poly(pixels,[1,0,10,0,10,5,13,8,13,13,1,13],ink)
		paint.poly(pixels,[2,1,9,1,9,6,12,9,12,11,2,11],shade)
		paint.bar(pixels,1,3,10,2,"#e7b970")
		if "Right" in label:
			pixels.flip_x()
	return Fit.prepare(label, pixels, "Front", "Human")


func _character() -> Flat:
	var subject := Flat.new()
	subject.prepare(Practice.courier())
	subject.seed(0)
	for i in subject.pieces.layers.size():
		var row := Fit.joint_for(subject, subject.pieces.layers[i].name)
		if not row.is_empty():
			subject.bind_layer(i, row.id)
	for joint in subject.state.joints:
		var area := Fit._body_area(subject, joint.id)
		if area.has_area():
			var pivot := area.get_center()
			if "." in joint.id:
				pivot.y = area.position.y + 2
			joint.point = [pivot.x, pivot.y]
	subject.state.fit_id = Details.new_id()
	subject.state.profile = {"family":"Human","scale":100,"build":100,"height":100,"origin":[49,110],"ground":110}
	return subject


func _model():
	var anatomy = app._anatomy
	anatomy.project.state.helmet = true
	var model_path := home.path_join("Courier.pixelanatomy")
	anatomy.project.save(model_path)
	app._equipment(1)
	room = _window(Room)
	if not check(room!=null,"Prepare equipment opens from Welcome"):
		return
	await room._render_gear("helmet",0)
	if check(room._items().size()==1, "Existing 3D attachment rendered alone"):
		room._set_view("Left")
		await process_frame
		await room._render_gear("helmet",-90)
		check(room._current().views.has("Left"),"Existing renderer makes a separate side view")
	room.hide()
	room.queue_free()
	await process_frame
	app._open_any_dialog()
	gallery = _window(Browser)
	await _show(model_path)
	check("rendered preview" in gallery.notes.text, "Native 3D browser preview")
	gallery.hide()
	gallery.queue_free()
	await process_frame


func _equipment():
	rig = _character()
	var helmet := _piece("Helmet",32,15,"#477eab")
	var shirt := _piece("Shirt",32,26,"#a53745")
	var original := home.path_join("Original.pixelrig")
	var path := home.path_join("Helmet.pixelfit")
	check(rig.save(original)==OK and Fit.save(path,[helmet])==OK, "Save independent character and helmet")
	var hashes := [FileAccess.get_sha256(path),FileAccess.get_sha256(original)]
	var other := _character()
	for layer in other.pieces.layers:
		if layer.name in ["Head","Upper torso"]:
			layer.image.resize(layer.image.get_width()+10,layer.image.get_height()+4,Image.INTERPOLATE_NEAREST)
	for item in [Fit.read(path).items[0],shirt]:
		var one := Fit.propose(rig,item)
		var two := Fit.propose(other,item)
		check(two.local.x.length() > one.local.x.length() and two.anchor != one.anchor, item.name+" automatically changes size and center with bound anatomy")
		var output := Fit.render_item(other,item,other.world({}),{})
		check(output.has("layer") and output.layer.image.get_used_rect().has_area(), "Measured fit renders on the second body")
	helmet.adjust.limit = 0
	helmet.adjust.dy = -7
	Fit.remember(helmet,rig,0,1,4096)
	var copy := helmet.duplicate(true)
	copy.adjust.dy = 0
	Fit.recall(copy,other)
	check(copy.adjust.dy==0, "Character correction stays private to this body")
	Fit.recall(copy,rig)
	check(copy.adjust.dy==-7,"Remembered correction applies to this character")
	var sword := _piece("Right sword",6,26,"#99babe")
	sword.views.Front.pivot = [50,85]
	sword.adjust.angle = -46
	sword.order = 65
	var shield := _piece("Left shield",19,23,"#3d6598")
	shield.order = -1
	shield.adjust.dx = 7
	var sleeve := _piece("Right sleeve",12,34,"#a53745")
	var trouser := _piece("Left trousers",13,44,"#284c62")
	var cape := _piece("Cape",33,55,"#903e52")
	var pieces := [helmet,shirt,sword,shield,_piece("Left boot",14,14,"#644151"),_piece("Right boot",14,14,"#724652"),
		_piece("Right wristband",13,6,"#39b79a"),_piece("Left glove",11,12,"#824642"),sleeve,trouser,_piece("Armor",26,12,"#567692"),cape]
	pieces[10].joint = "waist"
	pieces[10].adjust.limit = 0
	pieces[6].order = 70
	outfit_path = home.path_join("Courier.pixelfit")
	check(Fit.save(outfit_path,pieces)==OK and Fit.save(outfit_path,pieces)!=OK,"Save 12 independent pieces and refuse overwrite")
	rig.state.equipment = Fit.read(outfit_path).items
	var fitted := home.path_join("Fitted.pixelrig")
	if not check(rig.save(fitted)==OK, "Fitted copy saved"):
		return
	rig = Flat.read(fitted).rig
	check(rig.state.equipment[0].adjust.dy==-7 and rig.state.profile.origin==[49,110],"Correction and alignment survive reopening")
	check(Fit.ready(rig), "All compatible matches")
	var rest := rig.pose_image({})
	check(rest.layers[0].group==shield.id and rest.layers[-1].group==pieces[6].id,"Explicit behind and foreground order")
	var pose := {"shoulder.R":33,"elbow.R":42,"shoulder.L":-24,"head":12,"thigh.L":22,"thigh.R":-22,"knee.L":-44,"waist":-12,cape.id:30}
	var posed := rig.pose_image(pose)
	for item in pieces:
		var start := rest.layers.filter(func(row): return row.group==item.id)
		var end := posed.layers.filter(func(row): return row.group==item.id)
		check(start.size()==1 and end.size()==1 and (start[0].offset!=end[0].offset or start[0].image.get_data()!=end[0].image.get_data()),item.name+" follows articulated pose")
	for pair in [[sleeve,"elbow.R"],[trouser,"knee.L"]]:
		var joint_pose := {pair[1]:48}
		var bend := Fit.render_item(rig,pair[0],rig.world(joint_pose),joint_pose)
		var fixed := Fit.render_item(rig,pair[0],rig.world({}),{})
		check(bend.layer.image.get_data()!=fixed.layer.image.get_data(),pair[0].name+" deforms when only the bend changes")
	rig.state.equipment[1].visible = false
	check(rig.pose_image({}).layers.size()==rest.layers.size()-1,"Hiding one piece retains the body")
	rig.state.equipment[1].visible = true
	rig.state.view = "Back left"
	check(Fit.propose(rig,helmet).error.contains("Missing view"),"Missing diagonal is explicit")
	helmet.views["Back left"] = _piece("Alternate",29,17,"#923840").views.Front
	check(Fit.propose(rig,helmet).size == Vector2(29,17), "Selects a distinct supplied diagonal")
	rig.state.view = "Front"
	other.state.profile.family = "Four legs"
	check(Fit.propose(other,helmet).error.contains("anatomy"),"Incompatible family blocked")
	helmet.joint = "absent"
	check(Fit.propose(rig,helmet).error.contains("attachment"),"Missing joint blocked")
	check(hashes==[FileAccess.get_sha256(path),FileAccess.get_sha256(original)],"Original files unchanged")


func _walk():
	var anatomy = app._anatomy
	anatomy.install_flat(rig)
	anatomy._switch_tab(1)
	anatomy._back_to_character()
	var fit_start := Time.get_ticks_msec()
	for i in 4:
		var step := [26,0,-26,0][i] as int
		rig.set_pose({"thigh.L":step,"thigh.R":-step,"knee.L":-maxi(0,step),"knee.R":mini(0,step),"shoulder.R":step,"shoulder.L":-step,"elbow.R":-12,"head":step*0.2})
		anatomy._changed()
		await anatomy.capture()
	if not check(anatomy.take!=null and anatomy.take.sequence().frames.size()==4, "Capture four walking stages"):
		return
	project = anatomy.take
	project.describe_sequence("Courier walk","Front","Equipped")
	for i in [2,1,0]:
		await anatomy._between(i,1,0)
	var last: Array[int] = [6]
	project.set_duration(last,175)
	check(project.sequence().frames.size()==7 and project.sequence().frames[1].rig_pose["thigh.L"]==13, "Interpolated joint poses and timing")
	var midpoint := rig.pose_image(project.sequence().frames[1].rig_pose).composite()
	check(midpoint.get_data()==Render.picture(project.sequence(),1,project.dimensions).get_data(),"Intermediate pixels match posed equipment")
	print("WALK_MS ",Time.get_ticks_msec()-fit_start)
	walk_path = home.path_join("Courier walk.pixelmotion")
	if not check(project.save(walk_path)==OK,"Save rigged movement"):
		return
	var reopened := Motion.load_file(walk_path)
	if not check(reopened.has("project"),"Reopen equipped animation"):
		project = null
		return
	project = reopened.project
	var opened := Moves.resume(project)
	if not check(opened.has("rig"),"Restore embedded rig without external artwork"):
		return
	var new_rig: Flat = opened.rig
	new_rig.state.equipment[0].views.Front = _piece("Different helmet",34,15,"#e7c981").views.Front
	var change := Moves.refit(project,new_rig)
	check(change.has("project") and change.project.sequence().frames[1].rig_pose==project.sequence().frames[1].rig_pose and Render.picture(change.project.sequence(),1,project.dimensions).get_data()!=midpoint.get_data(),"New equipment on unchanged skeletal poses")
	var issue := Moves.save_layers(project,home.path_join("aligned"))
	check(issue.is_empty(),"Export separate aligned frames, sheets and manifest "+issue)
	anatomy.play()
	await create_timer(0.15).timeout
	await _shot("walk")
	anatomy.play()
	var args := OS.get_cmdline_user_args()
	if desktop and "--reference" in args:
		var picture := Image.load_from_file(args[args.find("--reference")+1])
		var result: Dictionary = await anatomy.reference.estimate(picture)
		if check(result.has("marks"), "Real local pose estimate"):
			anatomy._ref_marks = result.marks
			anatomy._ref_image = picture
			var target: Dictionary = anatomy._reference_target()
			if check(target.has("pose"),"Transfer estimate to equipped joints"):
				var estimate := rig.pose_image(target.pose)
				check(estimate!=null and estimate.layers.size()>rig.pieces.layers.size(),"Render transferred pose with equipment attached")
			anatomy._ref_marks = []
			anatomy._ref_image = null
	app._equipment(0)
	room = _window(Room)
	if not check(room!=null and room.fit_ok,"Fitting room opens on the equipped drawing"):
		return
	room._page(2)
	room._change(-6,"dy","adjust")
	room._history(false)
	check(room._current().adjust.dy==-7,"Undo proposed correction")
	room._history(true)
	check(room._current().adjust.dy==-6,"Redo proposed correction")
	await _shot("fitting")
	room._choose_equipment()
	gallery = _window(Browser,room)
	await _show(outfit_path)
	gallery._open_selected()
	await process_frame
	check(room._items().size()==24 and not room.fit_ok,"Equipment gallery adds an outfit and layer limit blocks unsafe acceptance")
	room.hide()
	room.queue_free()
	await process_frame


func _window(script, parent=null):
	if not parent:
		parent=app
	for child in parent.get_children():
		if child.get_script()==script and child.visible and not child.is_queued_for_deletion():
			return child
	return null


func _shot(name: String):
	if desktop:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(home.path_join(name+".png"))


func _wait(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+15000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await process_frame
	return predicate.call()


func _show(path: String):
	gallery.navigate(path.get_base_dir())
	if not await _wait(func(): return gallery.cards.has(path)):
		check(false,"Could not find "+path)
		return
	gallery.cards[path].pressed.emit()
	check(await _wait(func(): return gallery.picture.image!=null), "Preview "+path.get_file())


func _browse():

	var mix := home.path_join("Unindexed")
	DirAccess.make_dir_recursive_absolute(mix)
	var art := Practice.courier()
	var path := mix.path_join("000 Courier.pixelstudio")
	art.save_project(path)
	var png := mix.path_join("001 Courier.png")
	var sample := art.composite()
	sample.save_png(png)
	var webp := mix.path_join("002 Courier.webp")
	sample.save_webp(webp)
	var jpg := mix.path_join("003 Courier.jpg")
	sample.save_jpg(jpg)
	var corrupt := mix.path_join("004 Broken.png")
	Art.write_local(corrupt,"broken".to_utf8_buffer())
	var files := [path,png,webp,jpg,outfit_path,walk_path,home.path_join("Fitted.pixelrig")]
	var inputs := []
	for file in files:
		inputs.append(FileAccess.get_file_as_bytes(file))
	var hashes := []
	for file in files:
		hashes.append(FileAccess.get_sha256(file))
	for i in 1000:
		var at := i % files.size()
		Art.write_local(mix.path_join("Study %04d." % i + files[at].get_extension()),inputs[at])
	app._show_workspace("Welcome")
	app._open_any_dialog()
	gallery = _window(Browser)
	if not check(gallery!=null,"Welcome uses shared gallery"):
		return
	# A headless display has no usable screen bounds for the clamped popup.
	if not desktop:
		gallery.size = Vector2i(910, 630)
	var memory := OS.get_static_memory_usage()
	var clock := Time.get_ticks_msec()
	gallery.navigate(mix)
	check(await _wait(func(): return gallery.rows.size()==1005 and gallery.cache.size()>=3),"1,005 local unindexed entries and visible thumbnails")
	print("BROWSER_FIRST_MS ",Time.get_ticks_msec()-clock," memory_delta=",OS.get_static_memory_usage()-memory," cards=",gallery.cards.size()," cache=",gallery.cache.size())
	check(gallery.cards.size()==Browser.PAGE and gallery.pending.size()>0,"Only one page and visible file previews prepared")
	gallery.navigate(home)
	gallery._travel(-1)
	gallery._travel(1)
	check(await _wait(func(): return gallery.cards.has(walk_path)) and not gallery.cards.has(png),"Rapid changes ignore late scan results")
	gallery.cards[walk_path].pressed.emit()
	if check(await _wait(func(): return not gallery.play.disabled),"Animation preview available"):
		gallery.play.pressed.emit()
		check(await _wait(func(): return gallery.frame>0),"Preview actually advances")
		await _shot("animation-preview")
	gallery._favorite(false)
	gallery.navigate("@favorites")
	check(gallery.cards.has(walk_path),"Favorite artwork")
	gallery.navigate(mix)
	await _wait(func(): return gallery.cards.has(path))
	gallery._favorite(true)
	for file in [path,png,webp,jpg]:
		gallery._select(file)
		check(await _wait(func(): return gallery.picture.image!=null), "Local preview "+file.get_extension())
	gallery._select(corrupt)
	check(await _wait(func(): return not gallery.notes.text.begins_with("Preparing")) and gallery.picture.image==null,"Corrupt artwork handled")
	gallery.sizes.select(0)
	gallery._setting(0,"size")
	gallery.layout.select(1)
	gallery._setting(1,"layout")
	gallery.sort_order.select(2)
	gallery._setting(2,"sort")
	gallery.search.text="000 Courier"
	gallery.search.text_changed.emit(gallery.search.text)
	check(gallery.cards.size()==1 and gallery.cards.has(path),"Search by name")
	gallery.search.clear()
	gallery._filter()
	gallery.types.select(gallery.allowed.find("webp")+1)
	gallery._filter()
	check(gallery.cards.size()==60 and gallery.filtered.size()>100 and gallery.cards.keys().all(func(file):return file.ends_with(".webp")),"File type filter")
	gallery.types.select(0)
	gallery._filter()
	gallery.search.text="000 Courier"
	gallery.search.text_changed.emit(gallery.search.text)
	gallery._select(path)
	await _wait(func(): return gallery.picture.image!=null)
	await _shot("list")
	gallery._open_selected()
	await process_frame
	check(app._workspace=="Draw Artwork" and app.document.dimensions==art.dimensions,"Visual choice opens layered drawing")
	app._show_workspace("Welcome")
	app._open_any_dialog()
	gallery = _window(Browser)
	if not desktop:
		gallery.size = Vector2i(910, 630)
	check(gallery.folder==mix and gallery.sizes.selected==0 and gallery.layout.selected==1 and gallery.sort_order.selected==2 and mix in gallery.prefs.get_value("favorites","folders",[]),"Remember view, size, sorting and workflow folder")
	gallery.navigate("@recent")
	check(gallery.cards.has(path),"Recently used drawing")
	var catalog = app._library.catalog
	var registered: String = catalog.register(path)
	var project_id: String = catalog.make_project("Courier studies")
	var collection: String = catalog.make_collection("Practice", project_id, "", "", [registered])
	gallery.navigate("@library")
	check(gallery.cards.has(path),"Indexed artwork appears alongside folder browsing")
	gallery.navigate("@project/"+project_id)
	check(gallery.cards.has(path),"Shared project membership")
	gallery.navigate("@collection/"+collection)
	check(gallery.cards.has(path),"Shared collection membership")
	gallery.sizes.select(1)
	gallery._setting(1,"size")
	gallery.layout.select(0)
	gallery._setting(0,"layout")
	gallery.sort_order.select(0)
	gallery._setting(0,"sort")
	gallery.navigate(mix)
	await _wait(func(): return gallery.cards.has(path))
	await _wait(func(): return gallery.cache.size()>=6)
	gallery._select(png)
	await _wait(func(): return gallery.picture.image!=null)
	await _shot("gallery")
	var peak := 0
	for i in 13:
		gallery._page(1)
		await process_frame
		await process_frame
		await _wait(func(): return not gallery.worker and gallery.pending.size()<58)
		peak=maxi(peak,gallery.cache.size())
	print("BROWSER_PAGES_MS ",Time.get_ticks_msec()-clock," cache_high=",peak," memory_delta=",OS.get_static_memory_usage()-memory)
	check(peak>0 and peak<=Browser.CACHE,"Bounded thumbnail cache")
	var updated := mix.path_join("000 Change.png")
	sample.save_png(updated)
	await _show(updated)
	var original := gallery.picture.image.get_size()
	Art.blank(Vector2i(13,21)).save_png(updated)
	gallery.refresh()
	await _wait(func(): return gallery.cards.has(updated))
	gallery._select(updated)
	check(await _wait(func(): return gallery.picture.image!=null) and original!=gallery.picture.image.get_size(),"Preview refreshed after replacement")
	# Simulate a file moving outside the gallery after its preview has loaded.
	await _wait(func(): return not gallery.worker)
	var moved := DirAccess.rename_absolute(updated, updated + ".moved")
	if moved != OK or FileAccess.file_exists(updated):
		check(false,"Could not move temporary preview fixture (%d)" % moved)
		return
	gallery._open_selected()
	check(gallery.visible and "unavailable" in gallery.notes.text,"Missing file remains recoverable")
	await _show(walk_path)
	gallery._open_selected()
	await process_frame
	check(app._workspace=="Animation Studio","Open an editable movement from the gallery")
	app._equipment(0)
	room = _window(Room)
	if check(room!=null and room.movement!=null and not room.manual_frame, "Timeline restores equipment preview"):
		room._change(-5,"dy","adjust")
		await process_frame
		room.keep.pressed.emit()
		await process_frame
		var next: Motion = app._animation.view.project
		check(next.path=="" and next.sequence().frames.size()==7 and Moves.resume(next).rig.state.equipment[0].adjust.dy==-5, "UI keeps refitted movement as a variation")
		next.save(home.path_join("New movement.pixelmotion"))
		rig.save(home.path_join("Final character.pixelrig"))
		app._equipment(2)
		await process_frame
		check(app._anatomy.take==next and app._anatomy._poses.size()==7,"Continue posing reopened movement")
		await app._anatomy._between(0,1,0)
		check(next.sequence().frames.size()==8, "Generate a new in-between after reopening")
	app._show_workspace("Character Production")
	app._character_production._view="Front"
	app._character_production._choose_master(true)
	gallery = _window(Browser)
	check(gallery.folder!=mix and "pixelmotion" not in gallery.allowed,"Approval uses an independent folder and contextual filter")
	await _show(path)
	gallery._open_selected()
	await process_frame
	var approved: Motion = app._animation.view.project
	check(approved.directional_masters.has("Front"),"Directional reference selected")
	check(app._animation._protected_reference(path,"") and app._animation._protected_reference(png,png),"Protect current and other approved paths")
	approved.set_character_details("Test","Courier",{"ground":110,"origin":[49,110]})
	approved.set_guides(true,109,Vector2i(50,109),"")
	check(approved.preparation.ground==109 and approved.preparation.origin==[50,109],"Shared placement updates preparation")
	app._show_workspace("Anatomy & Pose Studio")
	app._anatomy._reference_picker()
	gallery = _window(Browser)
	await _show(png)
	gallery._open_selected()
	await process_frame
	check(app._anatomy._ref_image!=null and app._anatomy._ref_image.get_size()==sample.get_size(),"Picture-to-pose selection reaches local review")
	for i in files.size():
		check(FileAccess.get_sha256(files[i])==hashes[i],"Source unchanged "+files[i].get_file())
