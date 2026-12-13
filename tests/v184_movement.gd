extends SceneTree

# Exercises the installed studio with a freshly rendered, clothed CC0 figure.
# No downloaded fixtures or personal drawings.
const Browser = preload("res://src/artwork_browser.gd")
const Body = preload("res://src/body_preparation.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Art = preload("res://src/artwork.gd")
const Files = preload("res://src/animation_files.gd")
const Motion = preload("res://src/animation_project.gd")
const Film = preload("res://src/animation_render.gd")
const Guide = preload("res://src/preparation_guide.gd")
var app
var studio
var folder := ""
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, note: String) -> bool:
	passed+=int(ok)
	failed+=int(not ok)
	print("PASS " if ok else "FAIL ",note)
	return ok


func shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not "--testing-profile" in args or not "--artwork-home" in args or not "--receipt" in args:
		quit(2)
		return
	folder=args[args.find("--receipt")+1].replace("\\","/")
	if FileAccess.file_exists(folder.path_join("Front.png")) or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app=current_scene
	studio=app._anatomy
	app.find_child("WelcomeAnatomy",true,false).pressed.emit()
	await process_frame
	studio._foundation(1)
	var base: Dictionary=studio.project.state.duplicate(true)
	base.hair="bob"
	base.skin="bc775a"
	base.view.tilt=0
	base.view.shift_y=0.16
	base.render.merge({"width":1024,"height":1024,"size":0.80,"colors":0,"detail":1.0,"outline":1},true)
	var bald:=base.duplicate(true)
	bald.hair="none"
	var hairless:=await render(bald,0,"Bald",{})
	test_hair(hairless,await render(base,0,"Style",{}))
	var front := await render(base,0,"Front",{})
	var side := await render(base,90,"Left",{})
	var sprite:=base.duplicate(true)
	sprite.render.width=192
	sprite.render.height=192
	sprite.render.colors=32
	benchmark(await render(sprite,0,"Small",{}))
	await render(base,0,"Raised",{"upperarm01.L":[0,0,80],"lowerarm01.L":[-60,0,0]})
	await render(base,90,"Step",{"upperleg01.L":[-42,0,0],"lowerleg01.L":[55,0,0],"upperarm01.L":[-34,0,0],"lowerarm01.L":[-55,0,0]})
	for spec in [[front,"Front"],[side,"Left"]]:
		await prepare(spec[0],spec[1])
	print("MOVEMENT_RESULT passed=",passed," failed=",failed," peak=",OS.get_static_memory_peak_usage())
	if failed:
		quit(1)
	else:
		app._finish_close()


func render(base: Dictionary, yaw: float, name: String, pose: Dictionary) -> Image:
	var started:=Time.get_ticks_msec()
	var result: Dictionary=await studio.render.picture(base,false,yaw,pose)
	check(result.has("picture"),name+" clothed model")
	var image: Image=result.picture
	print("RENDER ",name," ms=",Time.get_ticks_msec()-started," ink=",image.get_used_rect())
	image.save_png(folder.path_join(name+".png"))
	return image


func prepare(image: Image, view: String) -> void:
	var drawing:=Art.new(image.get_size())
	drawing.layers[0]=Art.make_layer("Full picture",image.duplicate())
	drawing.title="Aster "+view
	var original:=FileAccess.get_sha256(folder.path_join(view+".png"))
	var rig:=Flat.new()
	rig.prepare(drawing)
	rig.seed(0)
	rig.state.view=view
	rig.state.view_confirmed=true
	studio.install_flat(rig)
	studio._switch_tab(1)
	studio._turn_flat(30)
	await studio.capture()
	check(not studio.take and rig.state.pose.is_empty() and studio._status.text==Body.NO_ART,"Block posing and capture before connection")
	studio.open_guide(1)
	var g: Guide=studio.guide
	await g._detect()
	print(view," suggestions ",g.dots)
	if view=="Front":
		check(g.dots.has("hair") and g.dots.head.y<g.dots.neck.y and g.dots.hair.y<g.dots.head.y,"Automatic head, neck and scalp pivot order")
	await shot(view+"-dots")
	# Measured corrections on the actual projection. A side view may need
	# manual placement. No hidden side is supplied to the partitioner.
	var corrections:=marks(view)
	for id in corrections:
		g.joint=id
		g._stroke(Vector2i(corrections[id]),true,false)
	Body.move_points(g.rig,g.dots)
	g._clear()
	g._build()
	await shot(view+"-skeleton")
	check(Body.point(g.rig.joint("head"))==corrections.head,"Corrected skull pivot")
	g._go(2)
	g.joint="shoulder.L"
	var start:=Time.get_ticks_msec()
	await g._separate()
	print("PARTITION ",view," ms=",Time.get_ticks_msec()-start)
	await shot(view+"-layers")
	Body.tint(g.plan,g.joint).save_png(folder.path_join(view+"-map.png"))
	check(not g.plan.is_empty(),"Joint and color proposal")
	if view=="Front":
		# Deliberately move a patch of the shirt to the hand.
		g.joint="hand.L"
		g.radius=3
		g._stroke(Vector2i(536,396),true,false)
		g._end_stroke()
		g._find_fragment(0)
		await shot("fragment")
		if check(not g.fragment.is_empty() and g.fragment.to>0,"Detached group has a touching neighbor"):
			g._move_fragment(g.fragment.to)
			check(g.plan.map[396*1024+536]==g.plan.ids.find("chest")+1,"Return shirt pixels to chest")
		# Shoulder fabric ends at the sleeve seam, not the center of the coat.
		g.joint="chest"
		g.radius=4
		g._stroke(Vector2i(558,374),true,false)
		g._end_stroke()
		# Taper the moving sleeve at the armpit. Leave the collar on
		# the shirt and keep the cuff on the arm.
		for y in range(355,438):
			var seam:=roundi(563+0.29*(y-355))
			for x in range(558,596):
				if g.plan.image.get_pixel(x,y).a:
					g.plan.map[y*1024+x]=g.plan.ids.find("chest" if x<seam else "shoulder.L")+1
	else:
		profile_edges(g)
		# The first run exposed a four-pixel waist fleck travelling with the
		# profile hand. Review and move it before making the opposite copy.
		g.joint="hand.L"
		g._find_fragment(0)
		if check(not g.fragment.is_empty() and g.fragment.points.size()==4 and 528*1024+447 in g.fragment.points,"Find actual misplaced hip edge"):
			await shot("profile-fragment")
			if g.fragment.to==g.plan.ids.find("hips")+1:
				g._move_fragment(g.fragment.to)
			else:
				var group: PackedInt32Array=g.fragment.points.duplicate()
				g._move_fragment(0)
				g.joint="hips"
				g.radius=0
				for k in group:
					g._stroke(Vector2i(k%1024,k/1024),true,false)
					g._end_stroke()
			check(Body.Select.fragments(g.plan,g.plan.ids.find("hand.L")+1).total==0,"Clean hand before copying the far side")
		g.joint="shoulder.L"
	Body.tint(g.plan,"shoulder.L").save_png(folder.path_join(view+"-review.png"))
	g._apply_plan()
	check(g.rig.pieces.composite().get_data()==image.get_data(),"Preserve pixels")
	check(g.rig.connected_count()>=10,"Connected visible parts")
	var count:=g.rig.connected_count()
	g._go(1)
	g._go(2)
	g._reject()
	check(count==g.rig.connected_count(),"Back, next and reject retain accepted layers")
	if view=="Front":
		test_transfer(g)
	else:
		await repair_under_arm(g)
		await opposite(g)
	g.joint="shoulder.L"
	g._go(5)
	g._bend(-80 if view=="Front" else 32)
	g._try_coverage()
	await shot(view+"-test")
	if g.coverage:
		check(g.rig.state.deform==0,"Automatic extensions are previews")
		g._reject()
		check(g.rig.state.deform==0,"Reject does not paint")
		g._try_coverage()
		g._keep_coverage()
		g._history(false)
		check(g.rig.state.deform==0,"Undo joint coverage")
		g._history(true)
		g._bend(0)
		check(g.rig.state.deform==3 and g.rig.pose_image({}).composite().get_data()==image.get_data(),"Rest and redo preserve artwork")
		check(g.rig.state.coverage.size()==12,"Twelve prepared limb joints")
	else:
		check(false,"Expected junctions")
	if view=="Front":
		await recover_draft(g)
	g._keep(view=="Front")
	await process_frame
	await process_frame
	var path:=folder.path_join(view+".pixelrig")
	if view=="Front":
		for window in app.get_children():
			if window is Browser and window.visible:
				window.navigate(folder)
				for frame in 300:
					await process_frame
					if frame>5 and not window.worker and not window.scan_needed:
						break
				window.save_name.text=view
				window.save_name.text_changed.emit(view)
				window.open_button.pressed.emit()
				await process_frame
				break
		check(FileAccess.file_exists(path) and rig.path.get_file()=="Front.pixelrig","Keep and save via thumbnail browser")
	else:
		check(rig.save(path)==OK,"Keep and pose, then save prepared drawing")
	var reopened: Dictionary=Flat.read(path)
	if not check(reopened.has("rig") and rig.state.bindings==reopened.rig.state.bindings and reopened.rig.state.coverage==rig.state.coverage,"Keep approved joints, layers and settings"):
		return
	rig=reopened.rig
	studio.install_flat(rig)
	studio._switch_tab(1)
	for i in rig.pieces.layers.size():
		Body.layer_pixels(rig,i).save_png(folder.path_join("%s-part-%02d-%s.png" % [view,i,rig.pieces.layers[i].name]))
	compare(rig,view)
	await movement(rig,view)
	check(FileAccess.get_sha256(folder.path_join(view+".png"))==original,"Original file")
	await process_frame


func marks(view: String) -> Dictionary:
	if view=="Left":
		return {"head":Vector2(494,321),"neck":Vector2(504,347),"hair":Vector2(492,251),"chest":Vector2(477,394),"waist":Vector2(474,469),"hips":Vector2(489,558),
			"shoulder.L":Vector2(503,383),"elbow.L":Vector2(501,455),"hand.L":Vector2(441,512),"thigh.L":Vector2(502,584),"knee.L":Vector2(491,744),"foot.L":Vector2(499,905)}
	return {"head":Vector2(512,321),"neck":Vector2(512,347),"hair":Vector2(512,253),"chest":Vector2(512,387),"waist":Vector2(512,485),"hips":Vector2(512,568),
		"shoulder.L":Vector2(580,383),"elbow.L":Vector2(642,452),"hand.L":Vector2(695,511),"thigh.L":Vector2(554,581),"knee.L":Vector2(571,744),"foot.L":Vector2(584,904),
		"shoulder.R":Vector2(444,383),"elbow.R":Vector2(382,452),"hand.R":Vector2(329,511),"thigh.R":Vector2(470,581),"knee.R":Vector2(453,744),"foot.R":Vector2(440,904)}


func layer_at(rig: Flat, id: String) -> int:
	return rig.pieces.layers.find_custom(func(l):return rig.state.bindings.get(l.prep_id,{}).get("joint")==id)


func test_transfer(g: Guide) -> void:
	var bytes:=g.rig.pieces.composite().get_data()
	g.layer=layer_at(g.rig,"chest")
	g._transfer(layer_at(g.rig,"shoulder.L"))
	g.radius=2
	g._stroke(Vector2i(550,384),true,false)
	g._end_stroke()
	g._keep_transfer()
	check(g.plan.is_empty() and g.rig.pieces.composite().get_data()==bytes,"Move pixels between accepted layers")
	g._history(false)
	g.layer=layer_at(g.rig,"chest")
	g._transfer(-1)
	g.part_name="Collar"
	g.joint="chest"
	g.radius=4
	g.pick_color=true
	g._stroke(Vector2i(513,380),true,false)
	g._end_stroke()
	g._keep_transfer()
	check(g.plan.is_empty() and g.rig.pieces.layers[g.layer].name=="Collar" and g.rig.pieces.composite().get_data()==bytes,"Separate accessory, preserve exact composite")
	g._history(false)


func profile_edges(g: Guide) -> void:
	# Scripted artist corrections. The near arm crosses the torso. The stripe
	# below the shoulder belongs to the sleeve, the trousers to the leg.
	var ids: Array=g.plan.ids
	for y in range(342,948):
		for x in range(380,558):
			if not g.plan.image.get_pixel(x,y).a:
				continue
			var id: String
			if y>=905: id="foot.L"
			elif y>=744: id="knee.L"
			elif y>=580: id="thigh.L"
			elif x<448 and y>=494: id="hand.L" if x+y*-0.85<6 else "elbow.L"
			elif y>=445 and y<=520 and x>=maxi(435,487-(y-450)) and x<=520-(maxi(0,y-450)*1.10):
				id="elbow.L" if y>=454 else "shoulder.L"
			elif y<454 and y>352 and x>=485 and x<=(521 if y<420 else 520) and (Vector2(x,y).distance_to(Vector2(503,383))<=22 or y>383 or x in range(500,509)):
				id="shoulder.L"
			elif y>523: id="hips"
			elif y>=458: id="waist"
			elif y>350: id="chest"
			else: id="neck"
			g.plan.map[y*1024+x]=ids.find(id)+1


func opposite(g: Guide) -> void:
	g._go(4)
	for id in ["shoulder.L","thigh.L"]:
		g.layer=layer_at(g.rig,id)
		var before:=g.rig.pieces.layers.size()
		g._duplicate_preview()
		if not check(g.duplicate_part.get("count")==3 and g.rig.pieces.layers.size()==before,"Independent chain preview"):
			print(g.status.text)
			return
		g._reject()
		check(g.rig.pieces.layers.size()==before,"Reject opposite copy")
		g._duplicate_preview()
		g.test_copy=true
		g._build()
		await shot("copy-"+id)
		g._keep_duplicate()
		check(g.rig.pieces.layers.size()==before+3 and layer_at(g.rig,id.replace(".L",".R"))<layer_at(g.rig,id),"Far side behind body")
	var a:=g.rig.pieces.layers[layer_at(g.rig,"foot.L")]
	var b:=g.rig.pieces.layers[layer_at(g.rig,"foot.R")]
	check(a.image!=b.image and a.offset==b.offset and a.image.get_used_rect()==b.image.get_used_rect(),"Independent feet preserve facing")


func compare(rig: Flat, view: String) -> void:
	var pose: Dictionary={"shoulder.L":-80,"elbow.L":-56,"hand.L":-32,"thigh.L":-14,"knee.L":58,"foot.L":-28} if view=="Front" else {"shoulder.L":34,"elbow.L":55,"thigh.L":42,"knee.L":-55,"foot.L":18}
	var old: Flat=rig.copy()
	old.state.deform=2
	old.state.erase("coverage")
	var t:=Time.get_ticks_usec()
	var baseline:=old.pose_image(pose).composite()
	var previous:=Time.get_ticks_usec()-t
	t=Time.get_ticks_usec()
	var after:=rig.pose_image(pose).composite()
	print("POSE ",view," old_us=",previous," new_us=",Time.get_ticks_usec()-t)
	baseline.save_png(folder.path_join(view+"-before.png"))
	after.save_png(folder.path_join(view+"-after.png"))
	var rigid: Flat=old.copy()
	rigid.state.deform=0
	rigid.pose_image(pose).composite().save_png(folder.path_join(view+"-rigid.png"))
	var filtered: Flat=rig.copy()
	filtered.state.smooth=true
	var started:=Time.get_ticks_usec()
	filtered.pose_image(pose).composite().save_png(folder.path_join(view+"-filtered.png"))
	print("FILTERED_PNG ",view," us=",Time.get_ticks_usec()-started)
	var a:=0
	var b:=0
	for id in pose:
		var pivot: Vector2=rig.world(pose)[id]*Body.point(rig.joint(id))
		var r:=int(rig.state.coverage[id].radius)
		var old_clear:=inside(baseline,pivot,r)
		var now_clear:=inside(after,pivot,r)
		print(view," ",id," center=",pivot," radius=",r," missing before=",old_clear," after=",now_clear)
		a+=old_clear
		b+=now_clear
		var rectangle:=Rect2i(Vector2i(pivot)-Vector2i(62,62),Vector2i(124,124))
		var pair:=Art.blank(Vector2i(252,124))
		pair.blit_rect(baseline,rectangle,Vector2i.ZERO)
		pair.blit_rect(after,rectangle,Vector2i(128,0))
		pair.resize(1008,496,Image.INTERPOLATE_NEAREST)
		pair.save_png(folder.path_join(view+"-"+id+".png"))
	check(a>b and b==0,"Fewer clear pixels inside measured joint cores")
	check(rig.pose_image(pose).composite().get_data()==after.get_data(),"Repeat from preserved artwork")
	check(after.get_pixel(0,0).a==0,"Transparent corner")


func inside(image: Image, center: Vector2, r: int) -> int:
	var total:=0
	for y in range(int(center.y)-r,int(center.y)+r+1):
		for x in range(int(center.x)-r,int(center.x)+r+1):
			if Vector2(x+0.5,y+0.5).distance_to(center)<r*0.9 and image.get_pixel(x,y).a==0:
				total+=1
	return total


func recover_draft(g: Guide) -> void:
	var recovery=app._recovery
	recovery._finish_write(true)
	g._go(1)
	g.joint="head"
	g._stroke(Vector2i(2,2),true,false)
	var row: Dictionary={}
	for i in 8:
		recovery.checkpoint(true)
		recovery._finish_write(true)
		row=recovery._active.get("flat_rig",{}).get("entry",{})
		if not row.is_empty():
			var opened:=Flat.read(recovery.store.data_path(row))
			if opened.has("rig") and opened.rig.state.has("coverage"):
				break
	if check(not row.is_empty(),"Recovery kept a draft checkpoint"):
		var restored: Dictionary=Flat.read(recovery.store.data_path(row))
		check(restored.has("rig") and restored.rig.state.bindings==g.rig.state.bindings and restored.rig.state.coverage==g.rig.state.coverage and Body.point(restored.rig.joint("head"))==Vector2(512,321),"Recovery retains accepted layers and excludes live dots")
	g._reject()
	g._go(5)


func repair_under_arm(g: Guide) -> void:
	g._go(3)
	g.joint="shoulder.L"
	g._bend(70)
	# Before adding the far limb, reveal and restore the covered shirt/waist.
	# Restrict the review to the measured torso silhouette, excluding open air.
	for id in ["chest","waist"]:
		g.layer=layer_at(g.rig,id)
		var sleeve:=Body.layer_pixels(g.rig,layer_at(g.rig,"shoulder.L"))
		var forearm:=Body.layer_pixels(g.rig,layer_at(g.rig,"elbow.L"))
		g.mask.fill(Color.TRANSPARENT)
		var top:=353 if id=="chest" else 458
		var bottom:=458 if id=="chest" else 523
		for y in range(top,bottom):
			for x in range(460 if id=="chest" else 449,521):
				if sleeve.get_pixel(x,y).a>0 or forearm.get_pixel(x,y).a>0:
					g.mask.set_pixel(x,y,Color.WHITE)
		g._repair(true,false)
		if check(g.patch!=null,"Review local patch for concealed "+id):
			g._apply_patch()
			check(g.patch==null,"Accepted reusable patch")
	g._bend(0)


func test_hair(bald: Image, style: Image) -> void:
	var art:=Art.new(bald.get_size())
	art.layers[0]=Art.make_layer("Head",bald)
	var rig:=Flat.new()
	rig.prepare(art)
	rig.seed(0)
	Body.move_points(rig,marks("Front"))
	rig.bind_layer(0,"head")
	check(not "Hair" in str(Body.review(rig,{},0)),"Bald character has no missing hair warning")
	var hair:=Art.blank(style.get_size())
	for y in range(230,336):
		for x in range(455,562):
			var c:=style.get_pixel(x,y)
			if c!=bald.get_pixel(x,y) and c.a>0:
				hair.set_pixel(x,y,c)
	var issue:=Body.put(rig,hair,"Short bob","hair")
	check(issue=="" and rig.connected_count()==2 and rig.pose_image({"hair":12}).composite().get_data()!=rig.pose_image({}).composite().get_data(),"Independent hairstyle turns on scalp")
	check(rig.source.composite().get_data()==bald.get_data(),"Preserve bald base")


func benchmark(image: Image) -> void:
	var art:=Art.new(image.get_size())
	art.layers[0]=Art.make_layer("Small athlete",image)
	var rig:=Flat.new()
	rig.prepare(art)
	rig.seed(0)
	var scaled:=marks("Front")
	for key in scaled:
		scaled[key]*=192.0/1024
	Body.move_points(rig,scaled)
	var start:=Time.get_ticks_usec()
	var plan:=Body.partition(rig,0)
	var partition:=Time.get_ticks_usec()-start
	check(Body.apply_plan(rig,plan)=="","Separate sprite")
	rig.state.coverage=Flat.Coverage.suggest(rig)
	rig.state.deform=3
	var elapsed:=Time.get_ticks_usec()-start
	var palette:={}
	for y in 192:
		for x in 192:
			palette[image.get_pixel(x,y).to_rgba32()]=true
	start=Time.get_ticks_usec()
	var last: Image
	for angle in [0,-30,-60,-90,-100,-75,-50,-30,10,25]:
		last=rig.pose_image({"elbow.L":angle,"shoulder.L":-60}).composite()
	print("SMALL partition_us=",partition," setup_us=",elapsed," ten_poses_us=",Time.get_ticks_usec()-start)
	var added:=0
	for y in 192:
		for x in 192:
			if not palette.has(last.get_pixel(x,y).to_rgba32()):
				added+=1
	check(added==0,"Crisp 192 px bends introduce no new colors")


func movement(rig: Flat, view: String) -> void:
	var front:=view=="Front"
	var title:="Wave" if front else "Walk"
	var keys:=[]
	if front:
		for angles in [[0,0,0],[-30,-45,-8],[-60,-71,-10],[-80,-56,22],[-80,-56,-24],[-80,-56,22],[-80,-56,-24],[-47,-50,0],[0,0,0]]:
			keys.append({"shoulder.L":angles[0],"elbow.L":angles[1],"hand.L":angles[2]})
	else:
		for phase in 8:
			var t:=TAU*phase/8.0
			var stride:=19*cos(t)
			var left:=-maxf(0,-sin(t))*32
			var right:=-maxf(0,sin(t))*32
			keys.append({"thigh.L":stride,"thigh.R":-stride,"knee.L":left,"knee.R":right,"foot.L":-stride-left*0.65,"foot.R":stride-right*0.65,"shoulder.L":-stride,"shoulder.R":stride,"elbow.L":-stride*0.4,"elbow.R":stride*0.4})
		for trial in [{"thigh.L":79,"thigh.R":79,"knee.L":-79,"knee.R":-79},{"thigh.L":54,"thigh.R":54,"knee.L":-100,"knee.R":-100,"foot.L":46,"foot.R":46}]:
			var lower:=rig.pose_image(trial).composite()
			check(lower.get_used_rect().has_area() and Body.review(rig,trial,0).size()>0,"Profile bend review")
			lower.save_png(folder.path_join("sit.png" if trial["thigh.L"]==79 else "crouch.png"))
	var t0:=Time.get_ticks_msec()
	var original:=rig.source.composite().get_data()
	var resting:=rig.pose_image({}).composite()
	var misses:=0
	for pose in keys:
		rig.set_pose(pose)
		await studio.capture()
		var frame:=rig.pose_image(rig.state.pose).composite()
		if front:
			var still:=Rect2i(290,348,150,260)
			check(frame.get_region(still).get_data()==resting.get_region(still).get_data(),"Opposite arm remains still")
		for id in rig.state.pose:
			if rig.state.coverage.has(id):
				misses+=inside(frame,rig.world(rig.state.pose)[id]*Body.point(rig.joint(id)),rig.state.coverage[id].radius)
	check(misses==0,"No clear core pixels across active limb turns")
	var clip: Motion=studio.take
	if not check(clip!=null and clip.sequence().frames.size()==keys.size(),title+" captures"):
		print(studio._status.text)
		return
	for index in range(keys.size()-2,-1,-1):
		await studio._between(index,1,3)
	var count: int=clip.sequence().frames.size()
	check(count==keys.size()*2-1,title+" intermediate frames")
	print(title," frames=",count," capture_check_ms=",Time.get_ticks_msec()-t0," memory=",clip.resident_bytes())
	studio.play()
	await shot(title)
	studio.play()
	var file:=folder.path_join(title+".pixelmotion")
	check(clip.save(file)==OK,"Save "+title)
	var loaded:=Motion.load_file(file)
	check(loaded.has("project") and loaded.project.sequence().frames.size()==count,"Reopen "+title)
	var jobs:=Files.jobs(clip,false,[],false)
	var layout:=Files.layout(clip.dimensions,count,{"columns":5,"padding":0,"margin":0})
	check(Files.save_animated(folder.path_join(title+"-loop.png"),clip.dimensions,jobs,true)=="","Animated PNG "+title)
	check(Files.save_sheet(folder.path_join(title+"-sheet.png"),clip.dimensions,jobs,layout,false,clip.guides)=="","Transparent "+title+" sheet")
	var first:=Film.picture(clip.sequence(),0,clip.dimensions).get_data()
	rig.bind_layer(0,"head")
	await studio.capture()
	check(clip.sequence().frames.size()==count and Film.picture(clip.sequence(),0,clip.dimensions).get_data()==first and rig.source.composite().get_data()==original,"Changing setup cannot overwrite captures or original")
	rig.history(false)
	studio.take=null
	studio.take_setup.clear()
	studio._poses.clear()
	studio._refresh_frames()
