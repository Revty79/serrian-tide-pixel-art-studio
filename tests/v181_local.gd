extends SceneTree

# Explicit real-model test only. Use a preverified developer store, never user://.
const Studio=preload("res://studio.tscn")
const Body=preload("res://src/body_preparation.gd")
const Art=preload("res://src/artwork.gd")
const Flat=preload("res://src/anatomy_flat_rig.gd")
const Practice=preload("res://src/anatomy_practice.gd")
const Offline=preload("res://src/offline_image_provider.gd")
var folder: String
var app
var view
var anatomy
var id: String
var good:=0
var bad:=0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, text: String) -> bool:
	print("PASS " if ok else "FAIL ",text)
	good+=int(ok)
	bad+=int(not ok)
	return ok


func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	for flag in ["--model-store","--model","--receipt","--testing-profile","--artwork-home"]:
		if flag not in args:
			quit(2)
			return
	id=args[args.find("--model")+1]
	folder=args[args.find("--receipt")+1].replace("\\","/")
	var directory:=args[args.find("--model-store")+1].replace("\\","/")
	if id not in ["sd15","sdxl"] or not directory.is_absolute_path() or not folder.is_absolute_path() or "user://" in directory:
		quit(2)
		return
	app=Studio.instantiate()
	app.personal_folder=args[args.find("--artwork-home")+1]
	app.offline_ai_path=directory
	root.add_child(app)
	await process_frame
	view=app._assisted
	anatomy=app._anatomy
	app._show_workspace("Create Artwork")
	var manager=view.offline_install
	manager.selected_model=id
	manager.backend="vulkan"
	view._select_offline_model(id)
	if not check(view.provider is Offline and not view.provider.online and view.provider.model_id==id and view.provider.ready_to_create(),"Ready in the real offline picker"):
		quit(1)
		return
	view.provider.working_directory=folder.path_join("work")
	await _make(false)
	if not bad:
		await _make(true)
	check(view.store.calls.is_empty(),"No spending records")
	print("LOCAL_RESULT model=",id," passed=",good," failed=",bad)
	app.queue_free()
	await process_frame
	quit(1 if bad else 0)


func _make(repair: bool) -> void:
	var rig:=Flat.new()
	var drawing:=Practice.courier() if repair else Art.new(Vector2i(128,128))
	if repair:
		for piece in drawing.layers:
			if piece.name=="Upper torso":
				piece.image.fill_rect(Rect2i(14,11,6,6),Color.TRANSPARENT)
	var before:=drawing.composite().get_data()
	rig.prepare(drawing)
	rig.seed(0)
	if repair:
		Body.connect_matches(rig,Body.matches(rig))
	app._show_workspace(anatomy.WORKSPACE)
	anatomy.install_flat(rig)
	anatomy.open_guide(3 if repair else 4)
	await process_frame
	var g=anatomy.guide
	var mark: Image
	var tag: String="repair" if repair else "part"
	if repair:
		g.layer=g.rig.pieces.layers.find_custom(func(l):return l.name=="Upper torso")
		g.radius=2
		g._stroke(Vector2i(49,41),true,false)
		g._end_stroke()
		mark=g.mask.duplicate()
	else:
		g.joint="foot.L"
		g.part_name="Left boot"
	g._stage_request(repair)
	await process_frame
	var job: Dictionary=view._job()
	job.seed=841991
	job.quality=0
	job.size=view.provider.sizes[0]
	if not repair:
		job.prompt="A single embroidered leather brown boot, side view, video game equipment icon, detailed pixel art, plain white background"
		job.draft=job.prompt
	if not check(job.provider==id and not view.provider.online and job.mode==(2 if repair else 0) and job.images.size()==int(repair) and job.drawing_size==drawing.dimensions,"Prepared "+tag+" request"):
		print(job.mode,job.images.size(),job.drawing_size,job.provider)
		return
	var count: int=view.store.results.size()
	var start:=Time.get_ticks_msec()
	view._submit(job,view.provider,0)
	while (not view.active.is_empty() or view._work!=null) and Time.get_ticks_msec()<start+480000:
		await create_timer(0.1).timeout
	print("LOCAL_MS ",tag," ",Time.get_ticks_msec()-start," ",view._status.text)
	if not check(view.prepared!=null and view.result.get_size()==job.size and view.store.results.size()==count+1 and view.return_part.visible,"Genuine result, history and return button"):
		return
	view.result.save_png(folder.path_join(tag+"-raw.png"))
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(tag+"-preview.png"))
	view.return_part.pressed.emit()
	await process_frame
	if not check(g.visible and (g.patch!=null if repair else g.part!=null),"Independent preview · "+tag):
		print(view._status.text)
		return
	if repair:
		check(g.patch.get_data()==Body.restrict_to(view.prepared,mark).get_data(),"Only marked pixels returned")
		g._apply_patch()
	else:
		var item:=Flat.Fit.prepare("Left boot",g.part,"Front","Human")
		check(not item.is_empty() and not item.has("error"),"Equipment source accepts generated pixels")
		g._apply_part()
	g._keep(false)
	await process_frame
	var path:=folder.path_join(tag+".pixelrig")
	check(rig.save(path)==OK,"Save "+tag)
	var loaded:=Flat.read(path)
	if check(loaded.has("rig") and loaded.rig.pieces.layers.size()==drawing.layers.size()+1 and loaded.rig.source.composite().get_data()==before,"Reopen independent piece and untouched original"):
		var output: Art=loaded.rig.pose_image({"foot.L":10})
		check(output!=null and output.composite().save_png(folder.path_join(tag+"-pose.png"))==OK,"Pose and PNG export")
	view._reject_result()
