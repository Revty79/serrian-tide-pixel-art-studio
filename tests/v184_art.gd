extends SceneTree

# Visual comparison fixtures, not permanent art standards. Render every
# resolution from the original 1024 by 1536 painting or the licensed mesh.
const Body = preload("res://src/body_preparation.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Art = preload("res://src/artwork.gd")
const Film = preload("res://src/animation_render.gd")
const Moves = preload("res://src/animation_project.gd")
const Capture = preload("res://src/animation_art.gd")
const Files = preload("res://src/animation_files.gd")
const Draw = preload("res://src/demo_art.gd")
const Wizard = preload("res://src/preparation_guide.gd")
const SIZES := [Vector2i(64,128),Vector2i(128,256),Vector2i(256,512),Vector2i(512,1024),Vector2i(1024,1024)]
const PIVOTS := {
	"hips":Vector2(506,699),"waist":Vector2(509,559),"chest":Vector2(517,423),
	"neck":Vector2(498,261),"head":Vector2(506,220),"hair":Vector2(496,100),
	"shoulder.R":Vector2(363,363),"elbow.R":Vector2(316,535),"hand.R":Vector2(294,694),
	"thigh.R":Vector2(437,730),"knee.R":Vector2(401,1012),"foot.R":Vector2(349,1334),
	"shoulder.L":Vector2(630,379),"elbow.L":Vector2(657,547),"hand.L":Vector2(703,716),
	"thigh.L":Vector2(563,730),"knee.L":Vector2(552,1012),"foot.L":Vector2(552,1334)}
# Back to front. Sleeves sit over the rolled cuffs. The tunic covers
# the tops of the trousers. The far arm passes behind the coat.
const STACK := ["foot.L","knee.L","thigh.L","foot.R","knee.R","thigh.R","hips","waist",
	"hand.L","elbow.L","shoulder.L","neck","head","hair","chest","hand.R","elbow.R","shoulder.R"]
var output := ""
var input := ""
var app
var studio
var passed := 0
var failed := 0
var source:=Image.new()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, name: String) -> bool:
	print("PASS " if ok else "FAIL ",name)
	passed+=int(ok)
	failed+=int(not ok)
	return ok


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	for flag in ["--testing-profile","--receipt","--artwork-home","--prepared","--scout"]:
		if not args.has(flag):
			quit(2)
			return
	output=args[args.find("--receipt")+1].replace("\\","/")
	input=args[args.find("--prepared")+1].replace("\\","/")
	var path:=args[args.find("--scout")+1]
	if not output.is_absolute_path() or FileAccess.file_exists(output.path_join("Scout.pixelrig")):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output)
	var digest:=FileAccess.get_sha256(path)
	if not check(source.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK and source.get_size()==Vector2i(1024,1536),"Full painted source"):
		quit(1)
		return
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	app=current_scene
	studio=app._anatomy
	app.find_child("WelcomeAnatomy",true,false).pressed.emit()
	await process_frame
	for extent in SIZES:
		await scout(extent)
	check(FileAccess.get_sha256(path)==digest,"Original scout file unchanged")
	if not args.has("--scout-only"):
		await compare()
	print("ART_RESULT passed=",passed," failed=",failed," peak=",OS.get_static_memory_peak_usage())
	if failed:
		quit(1)
	else:
		app._finish_close()


func section(x: int, y: int) -> String:
	if y<230 and (y<118 or (y<162 and x<530-(y-118)) or (x<466 and y<220) or (x>=568 and y<147)):
		return "hair"
	if y<238 and (y<217 or x>455 and y<225+(x-492)*0.26):
		return "head"
	if y<260 and x>=450 and x<539:
		return "neck"
	if y>=260 and y<840:
		var near_edge:=397.0
		if y>=465: near_edge=388
		if y>=565: near_edge=370
		if y>=670: near_edge=351
		if y>=795: near_edge=343-(y-795)*0.19
		var far_edge:=612.0
		if y>=570: far_edge=613+(y-570)*0.21
		if y>=610: far_edge=622+(y-610)*0.45
		if y>=650: far_edge=640
		if y>=670: far_edge=665
		if x<near_edge:
			return "hand.R" if y>694 else ("elbow.R" if y>548+(x-310)*0.24 else "shoulder.R")
		if x>=far_edge:
			return "hand.L" if y>714 else ("elbow.L" if y>564-(x-649)*0.28 else "shoulder.L")
	if y<547:
		return "chest"
	if y<616:
		return "waist"
	if y<740 or (y<850 and x<435 and x<344+(850-y)*0.92) or (y<=904 and x>629):
		return "hips"
	var side:=".R" if x<490-(y-900)*0.035 else ".L"
	return ("foot" if y>=1334 else ("knee" if y>1012 else "thigh"))+side


func scout(extent: Vector2i) -> void:
	var s:=minf(extent.x/1320.0,extent.y/1750.0)
	var size:=Vector2i((Vector2(source.get_size())*s).round())
	var offset:=(extent-size)/2
	var label:="Scout-%dx%d" % [extent.x,extent.y]
	var drawing:=Art.new(extent)
	drawing.title=label
	drawing.layers.clear()
	var images:={}
	for id in STACK:
		images[id]=Art.blank(extent)
	var art: Image=source.duplicate()
	art.resize(size.x,size.y,Image.INTERPOLATE_NEAREST)
	for y in size.y:
		for x in size.x:
			var c:=art.get_pixel(x,y)
			if c.a<0.5:
				continue
			c.a=1
			var id:=section(roundi((x+0.5)/s),roundi((y+0.5)/s))
			# A deeper complexion for this edition of the painting. Preserve
			# the artist's lighting and keep the original file untouched.
			if (id in ["head","neck"] or id.begins_with("hand") or id.begins_with("elbow") or id=="chest" and y/s<342 and absf(x/s-507)<50) and c.r>1.28*c.g and c.g>c.b:
				c=Color(c.r*0.70,c.g*0.59,c.b*0.59,c.a)
			images[id].set_pixelv(Vector2i(x,y)+offset,c)
	var points:={}
	for key in PIVOTS:
		points[key]=PIVOTS[key]*s+Vector2(offset)
	# Author additional material for the buried ends using the measured
	# coat, cuff, wrist, trouser and boot cross sections of this painting.
	var overlap:=0
	for spec in [["elbow.R","shoulder.R",43],["hand.R","elbow.R",17],["knee.R","thigh.R",49],["foot.R","knee.R",36],
			["elbow.L","shoulder.L",40],["hand.L","elbow.L",17],["knee.L","thigh.L",51],["foot.L","knee.L",39],
			["shoulder.L","chest",48],["shoulder.R","chest",52],["thigh.L","hips",54],["thigh.R","hips",64],
			["head","neck",36],["hair","head",44]]:
		var key: String=spec[0]
		var a: String=spec[1] if STACK.find(spec[1])<STACK.find(key) else key
		var b: String=key if a!=key else spec[1]
		overlap+=underpaint(images[a],images[b],points[key],maxi(2,roundi(spec[2]*s)))
	for id in STACK:
		if images[id].get_used_rect().has_area():
			drawing.layers.append(Body.compact_layer(id,images[id]))
	var rig:=Flat.new()
	rig.prepare(drawing)
	rig.seed(0)
	Body.move_points(rig,points)
	Body.connect_matches(rig,Body.matches(rig))
	check(rig.connected_count()==drawing.layers.size() and overlap>0,label+" overlapping source layers")
	var raw:=drawing.composite()
	raw.save_png(output.path_join(label+"-rest.png"))
	var flat:=Art.new(extent)
	flat.layers[0]=Art.make_layer("Composite",raw)
	var scratch:=Flat.new()
	scratch.prepare(flat)
	scratch.seed(0)
	Body.move_points(scratch,points)
	var t:=Time.get_ticks_usec()
	var proposed:=Body.partition(scratch,0,"",true)
	var cost:=Time.get_ticks_usec()-t
	if not check(proposed.has("map") and Body.apply_plan(scratch,proposed)=="" and scratch.pieces.composite().get_data()==raw.get_data(),label+" flattened round trip"):
		return
	var setup:=Time.get_ticks_usec()-t
	rig.state.deform=3
	rig.state.coverage=Flat.Coverage.suggest(rig)
	var armor:=fit(rig,plate(),"Shoulder armor","shoulder.R",Vector2(-6,0)*s,s)
	var lamp:=fit(rig,lantern(),"Right wrist lantern","hand.R",Vector2(18,133)*s,s)
	rig.state.equipment=[armor,lamp]
	var pose:={"head":-9,"shoulder.L":-43,"elbow.L":-61,"hand.L":-16,"shoulder.R":12,"elbow.R":-23,"hand.R":11}
	t=Time.get_ticks_usec()
	var raised:=rig.pose_image(pose)
	var picture:=raised.composite()
	var elapsed:=Time.get_ticks_usec()-t
	check(raised.layers.size()==drawing.layers.size()+2 and rig.fit_warnings.is_empty(),label+" two independent fittings")
	picture.save_png(output.path_join(label+"-pose.png"))
	print("SIZE ",extent," partition_us=",cost," setup_us=",setup," posed_us=",elapsed," overlap_px=",overlap," layers_bytes=",drawing.allocated_bytes()," peak=",OS.get_static_memory_peak_usage())
	if extent.x==512:
		rig.pose_image({}).composite().save_png(output.path_join("Scout-equipped.png"))
		for id in STACK:
			images[id].save_png(output.path_join("Scout-part-"+id+".png"))
		check(rig.save(output.path_join("Scout.pixelrig"))==OK,"Save layered scout")
		studio.install_flat(rig)
		studio.open_guide(1)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("Scout-skeleton.png"))
		studio.guide._dismiss()
		var poses:=[]
		for i in 16:
			var t1:=TAU*i/16.0
			var u:=(1-cos(t1))*0.5
			poses.append({"head":-9*sin(t1),"shoulder.L":-43*u,"elbow.L":-61*u,"hand.L":-16*u,"shoulder.R":12*u,"elbow.R":-23*u,"hand.R":11*u})
		clip(rig,poses,"Lantern",95)
		var variation: Flat=rig.copy()
		var replacement:=armor.duplicate(true)
		replacement.tint="b8cdef"
		variation.state.equipment=[replacement,lamp]
		check(variation.pose_image(pose).composite().get_data()!=picture.get_data(),"Swap one fitted variation without changing source")
		check(rig.pose_image(pose).composite().get_data()==picture.get_data(),"Repeat original fit exactly")


func underpaint(under: Image, above: Image, pivot: Vector2, radius: int) -> int:
	var mask:=Art.blank(under.get_size())
	var box:=Rect2i(Vector2i(pivot)-Vector2i(radius,radius),Vector2i(2*radius+1,2*radius+1)).intersection(Rect2i(Vector2i.ZERO,under.get_size()))
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if Vector2(x+0.5,y+0.5).distance_to(pivot)<radius and above.get_pixel(x,y).a>0 and under.get_pixel(x,y).a==0:
				mask.set_pixel(x,y,Color.WHITE)
	var patch:=Body.fill(mask,under)
	var count:=0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if patch.get_pixel(x,y).a>0:
				under.set_pixel(x,y,patch.get_pixel(x,y))
				count+=1
	return count


func fit(rig: Flat, image: Image, title: String, id: String, shift: Vector2, scale: float) -> Dictionary:
	image.resize(maxi(2,roundi(image.get_width()*scale)),maxi(2,roundi(image.get_height()*scale)),Image.INTERPOLATE_NEAREST)
	var item:=Flat.Fit.prepare(title,image,"Front","Human")
	item.joint=id
	item.mode=0 # The rigid plate uses a pinned pivot, not a chest-size estimate.
	item.region=id
	item.adjust.original=true
	item.adjust.dx=roundi(shift.x)
	item.adjust.dy=roundi(shift.y)
	return item


# Original enamel shoulder plate with nested hammered bands, inlay and studs.
func plate() -> Image:
	var im:=Art.blank(Vector2i(156,126))
	for y in 126:
		for x in 156:
			var u:=(x-79.0)/76
			var v:=(y-68.0)/65
			var d:=sqrt(u*u+v*v)
			var h:=v-0.19*cos(u*PI*1.5)
			if d>1 or h>0.76:
				continue
			var light:=clampf(0.48-u*0.4-v*0.37+0.19*sin((u+v)*12)+0.045*sin(x*5+y*11),0,1)
			var edge:=minf(1-d,0.76-h)
			var shade:=Color("#14202f").lerp(Color("#86afbf"),floorf(light*7)/7)
			if edge<0.145 or (edge>0.19 and edge<0.24) or absf(h-0.22)<0.055:
				shade=Color("#664027").lerp(Color("#ffe394"),light)
			if edge<0.055 or absf(edge-0.14)<0.025 or absf(h-0.29)<0.026:
				shade=Color("#221d2a")
			im.set_pixel(x,y,shade)
	for k in 5:
		var at:=Vector2i(24+k*26,52+roundi(cos(k*1.5)*7))
		for r in [7,5,3]:
			for y in range(-r,r+1):
				for x in range(-r,r+1):
					if x*x+y*y<r*r:
						im.set_pixelv(at+Vector2i(x,y),Color("#28202a" if r==7 else ("#be813d" if r==5 else "#ffedaf")))
	Draw.poly(im,[79,18,100,50,79,88,58,50],"#302434")
	Draw.poly(im,[79,23,95,50,79,81,63,50],"#f7cb70")
	Draw.poly(im,[79,30,90,50,79,72,68,50],"#125061")
	Draw.poly(im,[79,30,79,53,68,50],"#79f4dc")
	return im


func lantern() -> Image:
	var im:=Art.blank(Vector2i(110,187))
	for y in 95:
		for x in 110:
			var d:=Vector2((x-55.0)/32,(y-50.0)/44).length()
			if absf(d-1)<0.13:
				im.set_pixel(x,y,Color("#b8854d" if absf(d-1)<0.06 else "#291b26"))
	Draw.poly(im,[4,80,48,49,63,49,105,80,97,87,90,157,99,168,56,185,12,169,20,157,13,88],"#231a29")
	Draw.poly(im,[9,79,49,52,62,52,99,79,63,86],"#956037")
	Draw.poly(im,[13,78,51,52,56,52,33,80],"#f3c270")
	Draw.poly(im,[62,54,90,78,66,81],"#53333a")
	for y in range(89,158):
		for x in range(22,89):
			var t:=Vector2((x-48.0)/44,(y-128.0)/45).length()
			var color:=Color("#fff4ac").lerp(Color("#b84124"),clampf(floorf(t*6)/6,0,1))
			if x>=65:
				color=color.darkened(0.25)
			if x in range(59,67) or y in range(97,101) or y>150 or x<25 or x>85:
				color=Color("#523137")
			if x in [25,59,67] or y in [91,149]:
				color=Color("#e6aa59")
			im.set_pixel(x,y,color)
	Draw.poly(im,[16,164,58,170,93,162,89,168,58,178,19,169],"#c18a4b")
	Draw.poly(im,[39,139,46,119,44,111,55,129,52,141],"#fff9d5")
	return im


func clip(rig: Flat, poses: Array, name: String, ms: int) -> void:
	var frames:=[]
	var started:=Time.get_ticks_msec()
	for pose in poses:
		var art:=rig.pose_image(pose)
		if not art:
			check(false,name+" render")
			return
		var image:=art.composite()
		if name in ["Sit","Crouch"]:
			# Frame placement in the test, equivalent to manually moving the
			# finished drawing down. The application does not lock the feet.
			var placed:=Art.blank(image.get_size())
			placed.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(0,948-image.get_used_rect().end.y))
			image=placed
		frames.append(image)
	print("ACTION ",name," count=",frames.size()," render_ms=",Time.get_ticks_msec()-started)
	sequence(frames,name,ms)


func sequence(images: Array, name: String, ms: int) -> void:
	var motion: Moves
	var items: Array[Dictionary]=[]
	for image: Image in images:
		var art:=Art.new(image.get_size())
		art.layers[0]=Body.compact_layer(name,image)
		var frame:=Capture.capture(art)
		if not frame.has("art"):
			check(false,"Capture "+name)
			return
		if not motion:
			motion=Moves.new(image.get_size(),frame.art)
			motion.frame().ms=ms
			motion.sequence().name=name
			motion.sequence().direction="Left" if name!="Lantern" else "Front"
		else:
			items.append({"art":frame.art,"ms":ms})
	if not check(motion.insert_frames(items,1),name+" timeline"):
		return
	var jobs:=Files.jobs(motion,false,[],false)
	var layout:=Files.layout(motion.dimensions,jobs.size(),{"columns":4,"padding":0,"margin":0})
	check(Files.save_sheet(output.path_join(name+"-sheet.png"),motion.dimensions,jobs,layout,false,motion.guides)=="",name+" sheets")
	check(Files.save_animated(output.path_join(name+"-loop.png"),motion.dimensions,jobs,true)=="",name+" animation")


func compare() -> void:
	var base: Dictionary=studio.project.state.duplicate(true)
	base.foundation=1
	base.outfit="training_clothes"
	base.hair="bob"
	base.skin="bc775a"
	base.view.tilt=0
	base.view.shift_y=0.16
	base.render.merge({"width":1024,"height":1024,"size":0.80,"colors":0,"detail":1.0,"outline":1},true)
	for view in ["Front","Left"]:
		var saved:=Flat.read(input.path_join(view+".pixelrig"))
		if not check(saved.has("rig"),"Prepared "+view):
			return
		var rig: Flat=saved.rig
		var layered: Flat=rig.copy()
		var pieces:=layered.pieces.copy_for_variation(true) as Art
		var overlap:=0
		for id in layered.state.coverage:
			var joint:=rig.joint(id)
			var other: String=joint.parent
			var a:=rig.pieces.layers.find_custom(func(l): return rig.state.bindings.get(l.prep_id,{}).get("joint")==other and not l.name.begins_with("Repair"))
			var b:=rig.pieces.layers.find_custom(func(l): return l.prep_id==rig.state.coverage[id].part)
			if a<0 or b<0:
				continue
			var under:=mini(a,b)
			var above:=maxi(a,b)
			var back:=Art.blank(pieces.dimensions)
			var layer:=pieces.layers[under]
			back.blit_rect(layer.image,Rect2i(Vector2i.ZERO,layer.image.get_size()),layer.offset)
			overlap+=underpaint(back,Body.layer_pixels(rig,above),Body.point(joint),rig.state.coverage[id].radius)
			var rect:=back.get_used_rect()
			layer.offset=rect.position
			layer.image=back.get_region(rect)
		layered.pieces=pieces
		layered.state.deform=0
		print("OVERLAPS ",view," additional=",overlap)
		check(overlap>0 and layered.pose_image({}).composite().get_data()==rig.pose_image({}).composite().get_data(),"Additional hidden material keeps the same rest")
		check(layered.save(output.path_join(view+"-overlap.pixelrig"))==OK,"Save layered comparison")
		var pose: Dictionary={"shoulder.L":-80,"elbow.L":-56,"hand.L":-32,"thigh.L":-14,"knee.L":58,"foot.L":-28} if view=="Front" else {"shoulder.L":34,"elbow.L":55,"thigh.L":42,"knee.L":-55,"foot.L":18}
		layered.pose_image(pose).composite().save_png(output.path_join(view+"-layered.png"))
		var related: Dictionary={"upperarm01.L":[0,0,80],"lowerarm01.L":[-60,0,0],"upperleg01.L":[-14,0,14],"lowerleg01.L":[58,0,0]} if view=="Front" else {"upperleg01.L":[-42,0,0],"lowerleg01.L":[55,0,0],"upperarm01.L":[-34,0,0],"lowerarm01.L":[-55,0,0]}
		var real: Dictionary=await studio.render.picture(base,false,0 if view=="Front" else 90,related)
		real.picture.save_png(output.path_join(view+"-3D.png"))
		if view=="Left":
			var run_poses:=[]
			var sitting:=[]
			var crouching:=[]
			for i in 12:
				var angle:=TAU*i/12.0
				var u:=(1-cos(angle))*0.5
				var stretch:=cos(angle)*32
				run_poses.append({"thigh.L":stretch+10,"thigh.R":10-stretch,"knee.L":-18-maxf(0,-sin(angle))*61,"knee.R":-18-maxf(0,sin(angle))*61,"foot.L":10-stretch,"foot.R":10+stretch,"shoulder.L":-stretch-8,"shoulder.R":stretch-8,"elbow.L":33,"elbow.R":33,"head":3*sin(angle*2)})
				sitting.append({"thigh.L":79*u,"thigh.R":79*u,"knee.L":-79*u,"knee.R":-79*u,"shoulder.L":20*u,"elbow.L":20*u,"head":-6*u})
				crouching.append({"thigh.L":54*u,"thigh.R":54*u,"knee.L":-100*u,"knee.R":-100*u,"foot.L":46*u,"foot.R":46*u,"chest":-12*u,"head":7*u})
			clip(rig,run_poses,"Run",75)
			clip(rig,sitting,"Sit",120)
			clip(rig,crouching,"Crouch",105)
			var model_frames:=[]
			base.render.width=512
			base.render.height=512
			for i in 12:
				var values:=Flat.Project.pose_at(Flat.Project.TEMPLATES.Run,i/12.0,true)
				var shot: Dictionary=await studio.render.picture(base,false,90,values)
				model_frames.append(shot.picture)
			sequence(model_frames,"Run-3D",75)
