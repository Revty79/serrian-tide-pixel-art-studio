extends SceneTree

const Body = preload("res://src/body_preparation.gd")
const Art = preload("res://src/artwork.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Files = preload("res://src/animation_files.gd")
const Moves = preload("res://src/equipment_motion.gd")
const Motion = preload("res://src/animation_project.gd")
const Browser = preload("res://src/artwork_browser.gd")
const Paint = preload("res://src/demo_art.gd")
const Practice = preload("res://src/anatomy_practice.gd")
const Guide = preload("res://src/preparation_guide.gd")
var folder := ""
var desktop := false
var app
var anatomy
var passed := 0
var errors := 0
var started := 0
var reference := ""
var source: Image
var ink := "#1c1c32"


func poly(values: Array, shade: String) -> void:
	Paint.poly(source,values,shade)


func rect(x:int,y:int,w:int,h:int,shade:String) -> void:
	Paint.bar(source,x,y,w,h,shade)


# Original fixture. Keep only the flattened side, with a sleeve painted over
# the tunic, waistband and upper trousers. No part masks are given to the tool.
func _adventurer() -> Image:
	source=Art.blank(Vector2i(128,256))
	poly([72,58,95,76,94,118,106,172,97,168,93,173,80,163,70,141],ink)
	poly([73,61,93,77,92,121,102,168,90,163,94,170,80,160],"#713344")
	poly([77,75,92,93,90,115,97,156,83,131],"#ad4851")
	poly([44,120,82,114,84,144,76,178,80,218,59,218,53,177,45,150],ink)
	poly([46,120,80,118,82,143,72,177,78,214,60,214,55,177,46,151],"#41425b")
	poly([47,138,75,144,57,154,69,157,55,173],"#68708b")
	poly([74,146,70,173,63,174],"#292d4a")
	poly([51,174,77,172,81,183,77,213,82,233,80,241,32,241,30,231,38,227,55,217],ink)
	poly([53,176,76,174,78,182,75,215,79,233,33,234,39,229,57,219],"#864636")
	poly([61,187,72,184,67,217,56,228,40,230,60,218],"#c17b43")
	rect(34,234,45,3,"#d69a58")
	for n in 3:
		rect(56,181+n*10,21,5,"#4c2b32")
		rect(61,181+n*10,6,4,"#eba956")
		rect(62,182+n*10,3,2,ink)
	poly([43,50,71,48,85,70,83,105,92,143,76,139,66,145,37,138,44,99,39,75],ink)
	poly([44,54,70,50,82,72,80,106,89,141,75,136,64,142,39,136,46,98,41,75],"#1c5158")
	poly([45,55,68,59,54,103,62,137,42,134,48,103,42,76],"#327a72")
	poly([45,64,58,69,44,88],"#63a48c")
	rect(43,113,41,10,ink)
	rect(44,114,40,6,"#905133")
	rect(43,116,9,6,"#efb55f")
	rect(45,117,5,3,"#653d3c")
	for n in 5:
		rect(55+n*6,116,2,2,"#ffcc73")
	poly([46,19,75,21,77,46,69,52,68,62,53,62,51,51,39,50,39,41,32,40,39,32,38,24],ink)
	poly([46,21,73,23,71,44,64,57,54,58,52,48,40,49,40,39,35,39,42,32,40,24],"#bd7045")
	poly([45,22,54,25,51,39,46,46,41,44,42,38,36,39,42,31],"#f1b477")
	rect(40,29,11,2,ink)
	rect(42,32,6,3,ink)
	rect(43,32,2,1,"#f7ddae")
	rect(40,43,6,1,"#6f3437")
	poly([34,27,39,14,53,8,72,11,84,25,78,44,89,54,68,58,54,46,53,29,49,23,45,28],ink)
	poly([37,25,42,15,57,10,70,13,80,26,75,41,81,51,69,49,56,40,55,29,48,20,44,25],"#573242")
	poly([42,19,56,12,68,14,74,24,62,17,51,21,54,17],"#b15b36")
	poly([51,22,65,21,71,28,63,25,68,38,59,31],"#914237")
	rect(55,32,6,8,"#de9059")
	rect(57,34,3,4,"#8b4536")
	rect(56,40,2,4,"#ffcd68")
	poly([39,51,76,45,85,54,77,69,48,75,36,66],ink)
	poly([41,53,75,47,83,55,76,66,49,73,38,65],"#b13e44")
	poly([39,58,76,49,66,56,44,63,61,62,48,68],"#f47748")
	poly([54,69,67,63,78,71,77,106,60,110,53,90],ink)
	poly([56,70,67,65,76,72,74,104,62,108,55,90],"#316775")
	poly([56,70,67,65,74,71,62,76,55,88],"#67a6a0")
	rect(58,81,17,3,"#eac070")
	poly([59,98,77,97,73,119,63,139,46,131],ink)
	poly([60,100,75,99,71,118,62,137,48,130],"#9f5536")
	poly([61,103,67,103,56,131,50,129],"#e0904b")
	for n in 3:
		poly([60-n*4,103+n*11,74-n*4,105+n*11,73-n*4,109+n*11,58-n*4,107+n*11],"#502c35")
		rect(61-n*4,104+n*11,4,3,"#f7c16e")
	poly([47,130,64,137,61,150,55,155,43,149,41,141],ink)
	poly([48,132,62,138,59,149,54,153,45,148,43,141],"#bb7153")
	poly([48,134,54,138,46,146,44,141],"#f6b166")
	for n in 3:
		rect(49+n*3,146+n,1,4,"#7b413d")
	source.resize(256,512,Image.INTERPOLATE_NEAREST)
	return source


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> bool:
	passed+=int(ok)
	errors+=int(not ok)
	print("PASS " if ok else "FAIL ",label)
	return ok


func _shot(label: String) -> void:
	if desktop:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(label+".png"))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testing-profile" in args or not "--artwork-home" in args or not "--receipt" in args:
		quit(2)
		return
	folder=args[args.find("--receipt")+1].replace("\\","/")
	if "--reference" in args:
		reference=args[args.find("--reference")+1]
	desktop=DisplayServer.get_name()!="headless"
	started=Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(folder)
	var path:=folder.path_join("Test Adventurer – Master Left.png")
	if FileAccess.file_exists(path):
		quit(2)
		return
	_adventurer().save_png(path)
	var original:=FileAccess.get_sha256(path)
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app=current_scene
	anatomy=app._anatomy
	app._open_any_dialog()
	var gallery: Browser
	for node in app.get_children():
		if node is Browser:
			gallery=node
	if not check(gallery!=null,"Shared visual artwork chooser"):
		quit(1)
		return
	gallery.navigate(folder)
	var until:=Time.get_ticks_msec()+9000
	while not gallery.cards.has(path) and Time.get_ticks_msec()<until:
		await process_frame
	if not check(gallery.cards.has(path),"Unindexed original found"):
		quit(1)
		return
	gallery.cards[path].pressed.emit()
	while not gallery.picture.image and Time.get_ticks_msec()<until:
		await process_frame
	check(gallery.picture.image!=null,"Artwork preview")
	gallery._open_selected()
	await process_frame
	app._request("make_movable")
	await process_frame
	var rig: Flat=anatomy.flat
	if not check(rig!=null and rig.pieces.dimensions==Vector2i(256,512),"Open flattened side-view character"):
		quit(1)
		return
	check(rig.state.view=="Left" and not rig.state.view_confirmed,"Name is a suggestion, not a confirmed direction")
	await anatomy.capture()
	check(not anatomy.take,"An uncertain name cannot silently become a captured direction")
	anatomy.open_guide()
	await process_frame
	var guide: Guide=anatomy.guide
	await _shot("01-start")
	guide._direction("Left")
	guide._seed(0)
	await process_frame
	check(guide.rig.state.joints.size()==18,"Human starter")
	if not reference.is_empty() and desktop:
		await _recognize(guide)
	else:
		check(Body.suggested(guide.rig,[],"").is_empty(),"No invented marks without a person")
	await _work(guide)
	check(original==FileAccess.get_sha256(path),"Imported original unchanged")
	check(rig.source.composite().get_data()==source.get_data(),"Embedded original unchanged")
	await _new_character()
	print("PREPARATION_RESULT passed=",passed," failed=",errors," elapsed_ms=",Time.get_ticks_msec()-started," peak_bytes=",OS.get_static_memory_peak_usage())
	if errors:
		quit(1)
	else:
		app._finish_close()


func _recognize(g: Guide) -> void:
	var old:=g.rig.state.duplicate(true)
	var clock:=Time.get_ticks_msec()
	await g._detect()
	print("MODEL side proposals=",g.dots.size()," elapsed_ms=",Time.get_ticks_msec()-clock)
	check(g.rig.state==old,"Recognition only proposes positions")
	check(g.dots.has("elbow.L") and g.dots.has("knee.L"),"Reduced side copy offers usable starting dots")
	check(g.dots.keys().all(func(id):return not id.ends_with(".R")),"Far side withheld")
	await _shot("02-model")
	g.joint="elbow.L"
	g._stroke(Vector2i(135,204),true,false)
	g._end_stroke()
	Body.move_points(g.rig,g.dots)
	g._clear()
	check(g.rig.joint("elbow.L").point==[135.0,204.0],"Correct and accept a suggested bend")
	g._history(false)
	var photo:=Image.load_from_file(reference)
	var result: Dictionary=await anatomy.reference.estimate(photo)
	var mapped:=Body.suggested(g.rig,result.get("marks",[]),"")
	print("MODEL photograph proposals=",mapped.size())
	check(mapped.has("hips") and mapped.has("chest") and mapped.has("elbow.L"),"Real local photograph landmarks")
	var low: Image=source.duplicate()
	low.resize(64,128,Image.INTERPOLATE_NEAREST)
	var bytes:=low.get_data()
	for image in [low,Body.enlarge(low)]:
		var data: Dictionary=await anatomy.reference.estimate(image)
		print("MODEL size=",image.get_size()," proposed=",Body.suggested(g.rig,data.get("marks",[]),".R").size()," issue=",data.get("error",""))
	check(bytes==low.get_data(),"Enlargement preserves small input")
	var blank:=Art.blank(Vector2i(64,128))
	var no_person: Dictionary=await anatomy.reference.estimate(blank)
	check(no_person.has("error") and g.rig.state==old,"Blank input leaves positions alone")


func _work(g: Guide) -> void:
	var rig := g.rig
	var old := rig.state.duplicate(true)
	var corrected := {"head":Vector2(104,75),"neck":Vector2(120,105),"hair":Vector2(128,42),"chest":Vector2(111,153),"waist":Vector2(105,218),"hips":Vector2(130,269),
		"shoulder.L":Vector2(134,145),"elbow.L":Vector2(135,204),"hand.L":Vector2(109,275),"thigh.L":Vector2(131,286),"knee.L":Vector2(130,355),"foot.L":Vector2(132,439)}
	g.joint="elbow.L"
	g._stroke(Vector2i(135,204),true,false)
	g._end_stroke()
	check(g.dots.has("elbow.L"),"Manual click corrects an elbow")
	g._history(false)
	check(g.dots.is_empty(),"Undo a dot")
	g._history(true)
	check(not g.dots.is_empty(),"Redo a dot")
	g._reject()
	check(old==rig.state,"Cancel before applying leaves the skeleton alone")
	Body.move_points(rig,corrected)
	g._go(2)
	var clock:=Time.get_ticks_msec()
	await g._separate()
	if not check(not g.plan.is_empty(),"Color and joint guided proposal"):
		return
	print("SEPARATE_MS ",Time.get_ticks_msec()-clock)
	var ids: Array=g.plan.ids
	var map: PackedByteArray=g.plan.map
	var arm:=ids.find("elbow.L")+1
	var hand:=ids.find("hand.L")+1
	print("AUTO arm=",map.count(arm)," hand=",map.count(hand))
	check(map.count(arm)>100 and map.count(hand)>100 and map.count(ids.find("elbow.R")+1)==0,"Visible forearm and hand proposed without inventing far side")
	g._build()
	await _shot("03-separate")
	g._stroke(Vector2i(136,206),true,true)
	g._end_stroke()
	g._history(false)
	g._combine("")
	check(g.plan.map.count(arm)==0,"Reject one part")
	g._history(false)
	check(g.plan.map.count(arm)>0,"Restore rejected part")
	# Script the artist's reviewed boundaries after the automatic preview.
	# Keep the cape on the torso, away from the moving arm and leg.
	_refine(g,"waist",[41,73,80,63,94,130,79,145,38,140])
	_refine(g,"chest",[37,51,80,46,100,76,108,176,79,165,78,80,36,70])
	_refine(g,"thigh.L",[44,140,81,143,75,177,54,177])
	_refine(g,"hips",[47,134,75,140,76,143,46,142])
	_refine(g,"knee.L",[48,174,80,171,81,217,55,219])
	_refine(g,"foot.L",[55,217,78,214,85,246,27,245,27,227])
	_refine(g,"shoulder.L",[54,69,67,63,78,71,77,106,60,110,53,90])
	_refine(g,"elbow.L",[59,98,77,97,73,119,63,139,46,131])
	_refine(g,"hand.L",[47,130,64,137,61,150,55,155,43,149,41,141])
	g.plan.labels["elbow.L"]="Left bracer"
	g._apply_plan()
	if not check(g.plan.is_empty() and rig.pieces.layers.size()>5,"Keep independent layers"):
		print(g.status.text)
		return
	check(rig.pieces.composite().get_data()==source.get_data(),"Exact source pixels, color and alpha after separation")
	check(rig.pieces.layers.any(func(l):return l.name=="Left bracer"),"Renamed layer")
	for i in rig.pieces.layers.size():
		if rig.pieces.layers[i].name=="Hips":
			g.layer=i
	g.joint="elbow.L"
	g._go(3)
	for angle in [30,60]:
		g._bend(angle)
		print("GAPS ",angle," inside=",g.gaps.inside," edges=",g.gaps.outside)
		check(g.gaps.inside>0 and g.mask.get_pixel(0,0).a==0,"Suspected gaps at %d degrees, clear background excluded" % angle)
	await _shot("04-gap")
	var original_count:=rig.pieces.layers.size()
	var marked:=g.mask.duplicate()
	var tick:=Time.get_ticks_msec()
	g._repair()
	print("REPAIR_MS ",Time.get_ticks_msec()-tick)
	if not check(g.patch!=null,"Local extension preview"):
		return
	var preview:=g.patch.duplicate()
	check(Body.restrict_to(preview,marked).get_data()==preview.get_data(),"Preview is confined to the mark")
	g._reject()
	check(rig.pieces.layers.size()==original_count,"Reject repair without changing layers")
	# Include the newly clear edge of the overlapping tunic and trousers.
	# Copy the fabric from the same row just to the right of the opening.
	g._record()
	g.mask.blend_rect(g.gaps.edges,Rect2i(Vector2i.ZERO,g.mask.get_size()),Vector2i.ZERO)
	for y in g.mask.get_height():
		for x in g.mask.get_width():
			if x<85 or x>141 or y<202 or y>306:
				g.mask.set_pixel(x,y,Color.TRANSPARENT)
	g.clone_shift=Vector2i(34,0)
	g._repair(false,true)
	if not check(g.patch!=null,"Continue the tunic, belt and trousers using an offset sample"):
		return
	# Exclude any locations with no sample. The user can paint these separately.
	marked=g.patch.duplicate()
	preview=g.patch.duplicate()
	await _shot("04b-pattern")
	g._apply_patch()
	if not check(rig.pieces.layers.size()==original_count+1,"Repair on underlying layer"):
		print(g.status.text)
		return
	g._history(false)
	check(rig.pieces.layers.size()==original_count,"Undo repair")
	g._history(true)
	check(rig.pieces.layers.size()==original_count+1,"Redo repair")
	var layer:=rig.pieces.layers.filter(func(l): return l.name.begins_with("Repair"))[0] as Dictionary
	var repaired:=layer.image.get_data() as PackedByteArray
	var identity: String=layer.prep_id
	g._bend(0)
	check(rig.pose_image({}).composite().get_data()==source.get_data(),"Invisible repair behind resting arm")
	g._bend(60)
	var repeated:=rig.pose_image(g.pose,true).composite()
	var matched:=0
	var expected:=0
	for y in marked.get_height():
		for x in marked.get_width():
			if marked.get_pixel(x,y).a>0:
				expected+=1
				if repeated.get_pixel(x,y)==preview.get_pixel(x,y) and preview.get_pixel(x,y).a>0:
					matched+=1
	print("REPEATED matched=",matched," expected=",expected," additional suspects=",g.gaps.inside)
	check(matched==expected and expected>0,"All marked pixels exactly match the preview on a second bend")
	await _shot("05-repair")
	g._go(4)
	for key in ["shoulder","elbow","hand","thigh","knee","foot"]:
		var near: String=key+".L"
		var other: String=key+".R"
		var idx: int=rig.pieces.layers.find_custom(func(l):return rig.state.bindings.get(l.prep_id,{}).get("joint")==near)
		if not check(idx>=0,"Independent near-side "+key):
			continue
		g.layer=idx
		g.joint=other
		g.part_name=rig.joint(other).label
		g.behind=true
		# Mirror only the arm pieces. Both feet should point left.
		g._copy_layer(key in ["shoulder","elbow","hand"])
		g.placement.x+=6
		g._place()
		g._apply_part()
		check(rig.pieces.layers[0].prep_id!=rig.pieces.layers[idx+1].prep_id and rig.state.bindings[rig.pieces.layers[0].prep_id].joint==other,"Explicit separate far-side "+key)
	var far_positions:={}
	for name in corrected:
		if name.ends_with(".L"):
			var arm_joint: bool=name in ["shoulder.L","elbow.L","hand.L"]
			far_positions[name.replace(".L",".R")]=Vector2(261-corrected[name].x if arm_joint else 6+corrected[name].x,corrected[name].y)
	Body.move_points(rig,far_positions)
	g._go(5)
	g.joint="elbow.L"
	g._bend(0)
	await _shot("06-review")
	g._keep(false)
	await process_frame
	var current: Flat=anatomy.flat
	check(current.state.view=="Left" and current.state.view_confirmed and current.state.customized,"Approved view and custom joints")
	var event:=InputEventKey.new()
	event.ctrl_pressed=true
	event.pressed=true
	event.keycode=KEY_Z
	app._unhandled_key_input(event)
	check(current.state.joints.is_empty() and not anatomy.redo_key.disabled,"Ctrl+Z and visible Redo")
	event.keycode=KEY_Y
	app._unhandled_key_input(event)
	check(current.state.joints.size()==18 and not anatomy.undo_key.disabled,"Ctrl+Y and visible Undo")
	var hat:=Art.blank(Vector2i(134,53))
	Paint.poly(hat,[0,43,27,34,37,7,64,0,104,4,110,31,133,38,131,47,85,51,28,50,2,47],ink)
	Paint.poly(hat,[4,43,30,36,39,10,66,3,101,7,107,34,128,39,127,44,83,48,26,47,4,45],"#82482f")
	Paint.poly(hat,[40,10,64,5,91,7,67,11,55,28,35,29],"#be743c")
	Paint.poly(hat,[33,26,105,24,108,34,29,37],"#254551")
	Paint.poly(hat,[51,26,65,25,64,34,49,35],"#d6a251")
	Paint.poly(hat,[5,43,42,39,92,37,115,40,47,42,8,45],"#d6a251")
	var gear:=Flat.Fit.prepare("Travel hat",hat,"Left","Human")
	# Fit to the whole silhouette including the separately connected hair.
	var initial:=Flat.Fit.propose(current,gear)
	gear.adjust.original=true
	gear.adjust.dx=roundi(115-initial.anchor.x)
	gear.adjust.dy=roundi(31-initial.anchor.y)
	var next:=current.state.duplicate(true)
	next.equipment=[gear]
	current._change(next)
	var save:=folder.path_join("Prepared.pixelrig")
	if not check(current.save(save)==OK,"Save the movable character"):
		return
	var read:=Flat.read(save)
	if not check(read.has("rig"),"Load the character"):
		return
	var loaded: Flat=read.rig
	var back: Array=loaded.pieces.layers.filter(func(l):return l.prep_id==identity)
	check(back.size()==1 and back[0].image.get_data()==repaired and loaded.state.view=="Left" and loaded.state.bindings==current.state.bindings,"Pixel repair, connections and viewing direction survive reopening")
	check(loaded.joint("elbow.L").point==[135.0,204.0] and loaded.state.equipment[0].joint=="head","Edited joint location and equipment")
	anatomy.install_flat(loaded)
	anatomy._switch_tab(1)
	var start:=Time.get_ticks_msec()
	for stride in [14,0,-14,0]:
		loaded.set_pose({"thigh.L":stride,"thigh.R":-stride,"knee.L":-maxi(0,stride),"knee.R":mini(0,stride),"shoulder.L":-stride,"shoulder.R":stride,"elbow.L":30+stride,"head":stride*0.25})
		await anatomy.capture()
	if not check(anatomy.take!=null and anatomy.take.sequence().frames.size()==4,"Capture walking poses"):
		return
	for i in [2,1,0]:
		await anatomy._between(i,1,0)
	var clip: Motion=anatomy.take
	check(clip.sequence().frames.size()==7,"Generate walking in-betweens")
	print("WALK_MS ",Time.get_ticks_msec()-start)
	await _shot("07-walk")
	var file:=folder.path_join("Repaired walk.pixelmotion")
	check(clip.save(file)==OK,"Save walking animation")
	var restored:=Motion.load_file(file)
	if not check(restored.has("project"),"Reopen walking animation"):
		return
	var result:=Moves.resume(restored.project)
	if not check(result.has("rig"),"Continue on the saved skeleton"):
		return
	var saved: Flat=result.rig
	var verified:=true
	var locations: Array=[]
	for f in restored.project.sequence().frames:
		var picture:=saved.pose_image(f.rig_pose)
		var items:=picture.layers.filter(func(l):return l.group==gear.id)
		verified=verified and items.size()==1 and picture.layers.any(func(l):return l.prep_id==identity)
		if not items.is_empty():
			locations.append(items[0].offset)
	check(verified and locations.any(func(at):return at!=locations[0]),"Repair present throughout and head attachment follows movement")
	var jobs:=Files.jobs(clip,false,[],false)
	var sheet:=Files.layout(clip.dimensions,jobs.size(),{"columns":4,"padding":0,"margin":0})
	check(Files.save_frames(folder.path_join("Walk.png"),clip.dimensions,jobs)=="","Transparent frame export")
	check(Files.save_sheet(folder.path_join("Strip.png"),clip.dimensions,jobs,sheet,false,clip.guides)=="","Matching sprite sheet")
	anatomy.take=null
	anatomy.take_setup.clear()
	anatomy._poses.clear()


func _refine(g: Guide, id: String, outline: Array) -> void:
	var area:=Art.blank(Vector2i(128,256))
	Paint.poly(area,outline,"#ffffff")
	var bounds:=area.get_used_rect()
	g.radius=0
	g.joint=id
	var first:=true
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if area.get_pixel(x,y).a:
				for dy in 2:
					for dx in 2:
						g._stroke(Vector2i(x*2+dx,y*2+dy),first,false)
						first=false
	g._end_stroke()


func _new_character() -> void:
	var blank:=Art.new(Vector2i(100,124))
	var empty:=Flat.new()
	empty.prepare(blank)
	empty.seed(0)
	check(Body.partition(empty,0).has("error"),"Empty artwork does not produce invented selections")
	check(Body.direction(blank).view=="","Unlabelled artwork needs confirmation")
	var opaque:=Art.new(Vector2i(100,124))
	var background:=Art.blank(opaque.dimensions)
	background.fill(Color.WHITE)
	opaque.layers[0]=Art.make_layer("White",background)
	var solid:=Flat.new()
	solid.prepare(opaque)
	solid.seed(0)
	check(Body.partition(solid,0).has("error"),"Solid backgrounds need isolation")
	var layered:=Flat.new()
	layered.prepare(Practice.courier())
	layered.seed(0)
	var matches:=Body.matches(layered)
	check(matches.size()>=12 and layered.state.bindings.is_empty(),"Named layer suggestions wait for approval")
	Body.connect_matches(layered,matches)
	check(layered.state.bindings.size()==matches.size(),"Apply reviewed layer connections")
	blank.preparation={"view":"Back right"}
	check(Body.direction(blank).view=="Back right","Saved diagonal direction")
	blank.preparation={"view":"My custom view"}
	check(Body.direction(blank).view=="My custom view","Saved custom direction")
	# Start through Original Character just as a new user would.
	anatomy.install_flat(Flat.read(folder.path_join("Prepared.pixelrig")).rig)
	app._show_workspace("Original Character")
	await process_frame
	app._request_original("animation_ready")
	await process_frame
	var dialog: ConfirmationDialog
	for node in anatomy.get_children():
		if node is ConfirmationDialog and node.title=="Create an animation-ready character":
			dialog=node
	if not check(dialog!=null,"Original Character offers independent construction"):
		return
	var fields:=dialog.find_children("*","SpinBox",true,false)
	fields[0].value=100
	fields[1].value=124
	dialog.confirmed.emit()
	await process_frame
	var g: Guide=anatomy.guide
	if not check(g!=null and g.rig.pieces.dimensions==blank.dimensions,"Start a new guided drawing at the chosen size"):
		return
	g._direction("Front")
	g._seed(0)
	# Script the manual fit to these particular reusable components.
	Body.move_points(g.rig,{"head":Vector2(50,22),"hair":Vector2(50,10),"neck":Vector2(50,28),"chest":Vector2(49,38),"waist":Vector2(49,50),"hips":Vector2(46,58),
		"shoulder.R":Vector2(33,33),"elbow.R":Vector2(30,46),"hand.R":Vector2(30,61),"thigh.R":Vector2(33,59),"knee.R":Vector2(32,80),"foot.R":Vector2(32,100),
		"shoulder.L":Vector2(68,33),"elbow.L":Vector2(70,46),"hand.L":Vector2(70,61),"thigh.L":Vector2(50,59),"knee.L":Vector2(50,80),"foot.L":Vector2(50,100)})
	g._go(4)
	var parts:=Practice.courier()
	for piece in parts.layers:
		var joint:=Flat.Fit.joint_for(g.rig,piece.name)
		if joint.is_empty():
			continue
		g.joint=joint.id
		g.part_name=piece.name
		var pixels:=Art.blank(blank.dimensions)
		pixels.blit_rect(piece.image,Rect2i(Vector2i.ZERO,piece.image.get_size()),piece.offset)
		g._load_part(pixels)
		g._apply_part()
	check(g.rig.state.bindings.size()>=12,"Build a new character from independent parts")
	g.joint="head"
	g._stroke(Vector2i(48,6),true,false)
	g._end_stroke()
	g.part_name="Hair detail"
	g._apply_part()
	check(g.rig.pieces.layers[-1].name=="Hair detail","Draw a separate original piece")
	var count:=g.rig.pieces.layers.size()
	var id: String=g.rig.pieces.layers[-1].prep_id
	g._copy_layer(false)
	g._stroke(Vector2i(45,6),true,false)
	g._end_stroke()
	g._apply_part(true)
	check(g.rig.pieces.layers.size()==count and g.rig.pieces.layers[-1].prep_id==id,"Replace only one part and retain the connection")
	g._history(false)
	g._history(true)
	g._build()
	await _shot("08-build")
	g._keep(false)
	check(anatomy.flat.save(folder.path_join("New layered character.pixelrig"))==OK,"Save a new layered character")
	await process_frame
	var before:=anatomy.flat.pieces.composite().get_data() as PackedByteArray
	anatomy.open_guide(4)
	var cancel: Guide=anatomy.guide
	cancel._stroke(Vector2i(4,5),true,false)
	cancel._end_stroke()
	cancel._close()
	await process_frame
	for child in cancel.get_children():
		if child is ConfirmationDialog:
			child.confirmed.emit()
	await process_frame
	check(not is_instance_valid(anatomy.guide) and anatomy.flat.pieces.composite().get_data()==before,"Cancel the whole guide without changing the character")
	await _simulated_edit()


func _simulated_edit() -> void:
	var view=app._assisted
	anatomy.open_guide(3)
	var guide: Guide=anatomy.guide
	guide._stroke(Vector2i(3,3),true,false)
	guide._end_stroke()
	var size:=guide.rig.pieces.dimensions
	var before:=guide.rig.pieces.composite().get_data()
	guide._stage_request(true)
	await process_frame
	var job: Dictionary=view._job()
	check(view.active.is_empty() and job.mode==3 and job.area.has_area() and job.protect,"Online review stages a protected edit without submission")
	var result:=Art.blank(size)
	result.fill(Color.CORAL)
	job.simulated=true
	view._show_result(result,job)
	await process_frame
	view.return_part.pressed.emit()
	await process_frame
	check(guide.patch!=null and guide.patch.get_pixel(3,3).to_rgba32()==Color.CORAL.to_rgba32() and guide.patch.get_pixel(10,10).a==0,"Simulated provider result returns only within the brush")
	guide._reject()
	guide._dismiss()
	view._reject_result()
	check(anatomy.flat.pieces.composite().get_data()==before and view.store.calls.is_empty(),"Rejection preserves artwork and spends nothing")
