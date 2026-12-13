extends SceneTree
# Round-trip a detailed, fully attached drawing using the guide buttons.
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Body = preload("res://src/body_preparation.gd")
var passed := 0
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ",label)
	passed+=int(ok)
	failed+=int(not ok)
	return ok


func press(guide: Window, label: String) -> void:
	for button in guide.find_children("*","Button",true,false):
		if button.text==label and not button.disabled and button.is_visible_in_tree() and not button.is_queued_for_deletion():
			button.pressed.emit()
			await process_frame
			return
	check(false,"Button unavailable · "+label)
	await process_frame


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	for flag in ["--testing-profile","--artwork-home","--receipt","--prepared"]:
		if not args.has(flag):
			quit(2)
			return
	var file:=args[args.find("--prepared")+1].path_join("Scout.pixelrig")
	var output:=args[args.find("--receipt")+1].path_join("Reviewed.pixelrig")
	if FileAccess.file_exists(output) or not output.is_absolute_path():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var original:=FileAccess.get_sha256(file)
	var opened:=Flat.read(file)
	if not check(opened.has("rig"),"Read prepared scout"):
		quit(1)
		return
	var rig: Flat=opened.rig
	var pixels:=rig.pieces.composite().get_data()
	var connected: Dictionary=rig.state.bindings.duplicate(true)
	check(rig.state.joints.size()==18 and rig.connected_count()==18 and rig.state.equipment.size()==2,"18 joints, 18 attachments and two fittings")
	change_scene_to_file("res://studio.tscn")
	await process_frame
	await process_frame
	var app=current_scene
	app.find_child("WelcomeAnatomy",true,false).pressed.emit()
	await process_frame
	var studio=app._anatomy
	studio.install_flat(rig)
	studio.open_guide(1)
	await process_frame
	var g=studio.guide
	var previous:=Body.point(rig.joint("head"))
	var changed:=Vector2i(previous)+Vector2i(1,1)
	g.joint="head"
	g._stroke(changed,true,false)
	g._end_stroke()
	await press(g,"Next")
	check(g.page==1 and g.dots.has("head"),"Next waits for an unaccepted dot")
	await press(g,"Keep suggested positions")
	check(Body.point(g.rig.joint("head"))==Vector2(changed) and g.rig.connected_count()==18,"Keep corrected positions")
	await press(g,"Next")
	check(g.page==2 and g.rig.connected_count()==18,"Layers retained")
	await press(g,"Test movement")
	check(g.page==5 and g.rig.connected_count()==18,"Direct movement test")
	g.joint="elbow.R"
	g._bend(60)
	await press(g,"Rest")
	await press(g,"Reject preview")
	check(g.pose.is_empty() and g.rig.state.bindings==connected,"Rest and reject retain accepted connections")
	await press(g,"Undo")
	check(Body.point(g.rig.joint("head"))==previous and g.rig.connected_count()==18,"Undo retains attachments")
	await press(g,"Redo")
	check(Body.point(g.rig.joint("head"))==Vector2(changed) and g.rig.connected_count()==18,"Redo retains attachments")
	await press(g,"Keep & pose")
	check(rig.state.bindings==connected and rig.pieces.composite().get_data()==pixels,"Kept draft preserves all layers")
	check(rig.save(output)==OK,"Save to separate file")
	var restored:=Flat.read(output)
	if check(restored.has("rig"),"Reopen the separate file"):
		var result: Flat=restored.rig
		check(result.connected_count()==18 and result.state.bindings==connected and result.pieces.composite().get_data()==pixels,"All connections and pixels survived")
		check(result.state.equipment.size()==2 and result.state.coverage.size()==12,"Fittings and overlaps survived")
		var before:=FileAccess.get_sha256(output)
		result.state.bindings.values()[0].joint="missing joint"
		check(result.save(output)==ERR_INVALID_DATA and FileAccess.get_sha256(output)==before,"Invalid connection cannot replace the last good file")
	check(FileAccess.get_sha256(file)==original,"Original untouched")
	print("CONNECTED_RESULT passed=",passed," failed=",failed)
	if failed:
		quit(1)
	else:
		app._finish_close()
