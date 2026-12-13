extends Window

const Body = preload("res://src/body_preparation.gd")
const Art = preload("res://src/artwork.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const UI = preload("res://src/studio_style.gd")
const Board = preload("res://src/preparation_canvas.gd")
const Files = preload("res://src/library_files.gd")
const STEPS := ["1   View","2   Joints","3   Separate","4   Repair","5   Build parts","6   Review"]
const INK := Color("#e0a65d")
var host
var studio
var original: Flat
var rig: Flat
var page := 0
var board := Board.new()
var controls: VBoxContainer
var scroller := ScrollContainer.new()
var status := UI.wrapped("",14)
var caption := UI.label("",14,UI.ACCENT)
var previous: Button
var again: Button
var next_button: Button
var tabs := []
var layer := 0
var joint := ""
var far := ""
var pose := {}
var dots := {}
var plan := {}
var proposed := {}
var mask: Image
var gaps := {}
var patch: Image
var part: Image
var part_name := ""
var brush_mode := 0
var radius := 3
var color := Color("#417e91")
var isolated := false
var behind := false
var busy := false
var local_undo := []
var local_redo := []
var preview_stroke := false
var clone_shift := Vector2i.ZERO
var placement := Vector2i.ZERO
var imported: Image
var job := {}
var separate_name: LineEdit
var detecting := false


func present(anatomy, start: int) -> void:
	host=anatomy
	studio=host.studio
	original=host.flat
	rig=original.copy()
	layer=clampi(host._flat_layer,0,rig.pieces.layers.size()-1)
	joint=host._flat_joint
	pose=rig.state.pose.duplicate()
	far=Body.SIDES.get(rig.state.view,"")
	title="Prepare a movable character"
	transient=true
	exclusive=true
	visible=false
	host.add_child(self)
	close_requested.connect(_close)
	window_input.connect(_keys)
	var margin := UI.margin(self,14,12,14,12)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var main := UI.column(margin,9)
	var head := UI.row(main,4)
	for i in STEPS.size():
		var key := UI.button(STEPS[i],"Go to "+STEPS[i].substr(4),_go.bind(i),"ghost")
		key.toggle_mode=true
		head.add_child(key)
		tabs.append(key)
	UI.spacer(head)
	previous=UI.button("Undo","Reverse a selection or change (Ctrl+Z).",_history.bind(false),"","undo")
	again=UI.button("Redo","Restore a change (Ctrl+Y).",_history.bind(true),"","redo")
	head.add_child(previous)
	head.add_child(again)
	var middle := UI.row(main,14)
	middle.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left := UI.column(middle,5)
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.clip_text=true
	left.add_child(caption)
	left.add_child(board)
	board.tooltip_text="Scroll to zoom. Drag with the middle button to pan. Right-click to remove brush marks."
	board.stroke.connect(_stroke)
	board.stroke_finished.connect(_end_stroke)
	var bottom := UI.row(left,5)
	bottom.add_child(UI.button("Fit view","See the whole drawing.",board.reset.bind(false)))
	bottom.add_child(UI.button("1:1","One screen pixel per artwork pixel.",board.reset.bind(true)))
	bottom.add_child(UI.button("Original","Hold to compare the untouched source.",func(): pass))
	bottom.get_child(2).button_down.connect(func(): board.points.clear(); board.show_image(rig.source.composite()))
	bottom.get_child(2).button_up.connect(_preview)
	scroller.custom_minimum_size.x=357
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.follow_focus=true
	middle.add_child(scroller)
	controls=UI.column(scroller,7)
	controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.custom_minimum_size.y=39
	status.max_lines_visible=3
	main.add_child(status)
	var foot := UI.row(main,6)
	foot.add_child(UI.button("Cancel","Discard this preparation draft only.",_close,"ghost"))
	foot.add_child(UI.button("Reject preview","Leave accepted changes in this draft.",_reject))
	UI.spacer(foot)
	next_button=UI.button("Next","Continue to the next step.",func(): _go(mini(5,page+1)))
	foot.add_child(next_button)
	foot.add_child(UI.button("Keep & pose","Keep the draft on the working character and try moving it.",_keep.bind(false),"primary"))
	foot.add_child(UI.button("Keep & save…","Keep this setup and save a new movable drawing.",_keep.bind(true)))
	page=start if start<=1 or not rig.state.joints.is_empty() else 0
	_build()
	reopen()


func reopen() -> void:
	if not job.is_empty():
		if original!=host.flat or original.state!=job.state or original.pieces!=job.pieces:
			_dismiss()
			host.open_guide(page)
			host.notice("The character changed. Reopened the current copy. Any returned picture stays in Create Artwork.")
			return
		studio._assisted.part_guide=null
		studio._assisted._refresh_actions()
		job={}
	popup_centered_clamped(Vector2i(1190,770),0.94)


func _keys(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode==KEY_ESCAPE:
		_close()
		return
	if gui_get_focus_owner() is LineEdit or not event.is_command_or_control_pressed():
		return
	if event.keycode in [KEY_Z,KEY_Y]:
		_history(event.keycode==KEY_Y or event.shift_pressed)
		set_input_as_handled()


func _say(text: String) -> void:
	status.text=text
	status.tooltip_text=text


func _ask(text: String, action: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title="Check before continuing"
	dialog.dialog_text=text
	dialog.ok_button_text="Continue"
	add_child(dialog)
	dialog.confirmed.connect(func(): dialog.queue_free(); action.call())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _pending() -> bool:
	return not dots.is_empty() or not plan.is_empty() or not proposed.is_empty() or part!=null or patch!=null or not local_undo.is_empty()


func _close() -> void:
	if busy:
		if detecting:
			host.reference.cancel()
		return
	if _pending() or rig.dirty() or rig.pieces!=original.pieces:
		_ask("Discard this guide's changes and previews? The working character will stay as it was.",_dismiss)
	else:
		_dismiss()


func _dismiss() -> void:
	if studio._assisted.part_guide==self:
		studio._assisted.part_guide=null
		studio._assisted._refresh_actions()
	host.guide=null
	hide()
	queue_free()


func _commit() -> bool:
	if original!=host.flat or busy:
		_say("The character changed. Reopen the guide to work on the current character.")
		return false
	if rig.dirty() or rig.pieces!=original.pieces:
		original._change(rig.state.duplicate(true),rig.pieces)
	host._flat_layer=layer
	host._flat_joint=joint
	host._changed()
	host._rebuild()
	return true


func _keep(save: bool) -> void:
	if busy:
		return
	if _pending():
		_say("Keep or reject the current preview first. A preview is never saved automatically.")
		return
	if not rig.state.get("view_confirmed",true):
		_say("Choose View and confirm the direction first.")
		return
	if _commit():
		_dismiss()
		host._switch_tab(1)
		host._back_to_character()
		if save:
			host._save_flat.call_deferred(true)


func _clear() -> void:
	plan={}
	dots={}
	proposed={}
	patch=null
	part=null
	imported=null
	placement=Vector2i.ZERO
	mask=null
	gaps={}
	local_undo.clear()
	local_redo.clear()
	brush_mode=0
	isolated=false


func _reject() -> void:
	if busy:
		if detecting:
			host.reference.cancel()
		return
	_clear()
	_build()
	_say("Preview rejected. Your working layers are unchanged.")


func _go(step: int) -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i==page)
	if busy:
		return
	if _pending():
		_say("Keep or reject the current preview before changing steps.")
		return
	if step>1 and rig.state.joints.is_empty():
		_say("Start by choosing a skeleton in View. You can add your own joints outside the guide.")
		return
	page=step
	_clear()
	_build()


func _btn(text: String, action: Callable, primary := false) -> Button:
	var button := UI.button(text,text,action,"primary" if primary else "")
	controls.add_child(button)
	return button


func _info(text: String) -> void:
	controls.add_child(UI.wrapped(text,13))


func _choose(text: String, names: Array, active: int, action: Callable) -> OptionButton:
	return host._choice(controls,text,names,active,action)


func _num(parent: Node, text: String, low: int, high: int, value: int, action: Callable) -> SpinBox:
	var field: SpinBox=studio._animation._number(parent,text,low,high,value)
	field.value_changed.connect(func(v): action.call(int(v)))
	return field


func _field(text: String, value: String) -> LineEdit:
	_info(text)
	var box := LineEdit.new()
	box.text=value
	box.max_length=60
	controls.add_child(box)
	return box


func _build(preserve_scroll := false) -> void:
	var position_before := scroller.scroll_vertical
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()
	layer=clampi(layer,0,rig.pieces.layers.size()-1)
	var ids := Body.ids(rig)
	if joint not in ids:
		joint=ids[0] if not ids.is_empty() else ""
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i==page)
	next_button.disabled=page==5
	var headings := ["Which way does the character face?","Line up the joints","Review the visible parts","Repair missing artwork","Build independent parts","Animation readiness"]
	controls.add_child(UI.label(headings[page],18,UI.TEXT,"heading"))
	_say(["Confirm the view, then choose a skeleton. Skip any step you don’t need.","Place dots on the bends. For hidden joints keep the starting positions until you have artwork.","Gold marks the selected part. Check the edges before keeping these layers.","Only selected pixels can become a repair. Check the layer underneath the moving part.","Keep the whole part, including the area normally covered. Add clothing separately.","Check the observations, then try moving the character. You can keep an unfinished copy."][page])
	match page:
		0: _view_panel()
		1: _joint_panel()
		2: _separate_panel()
		3: _repair_panel()
		4: _parts_panel()
		5: _review_panel()
	_preview()
	scroller.set_deferred("scroll_vertical",position_before if preserve_scroll else 0)


func _view_panel() -> void:
	var name: String=rig.state.view
	var saved: bool=rig.state.get("view_confirmed",true)
	_info(("Current view · "+name) if saved else ("No direction was saved. Choose the view below." if name=="Unconfirmed" else "The artwork name suggests "+name+". Check before using it."))
	var field := _field("Drawn view · choose below or type your own",name if name!="Unconfirmed" else "")
	var views: Array = host.DIRECTIONS.keys()
	_choose("",["Choose a view…"]+views,views.find(name)+1,func(i):
		if i>0:
			field.text=views[i-1])
	_btn("Confirm direction",func(): _direction(field.text),not saved)
	_info("This identifies the drawing. Changing the label cannot turn the body or invent another view.")
	var skeleton: int=rig.state.get("starter",Flat.STARTERS.find(rig.state.get("family","")))
	_info("No skeleton yet." if rig.state.joints.is_empty() else ("Customized · " if rig.state.get("customized",false) else "")+str(rig.state.get("family","My skeleton"))+" · %d joints" % rig.state.joints.size())
	var starter := _choose("Starting skeleton",Flat.STARTERS,maxi(0,skeleton),func(_v): pass)
	_btn("Use this skeleton",func(): _seed(starter.selected),true)
	_info("For a custom body, keep this draft and use Add a joint in Set up drawing.")
	_btn("Return to original artwork…",func(): _ask("Restore the original working pixels and clear their connections? You can undo this step.",_restore))


func _restore() -> void:
	var drawing: Art = rig.source.copy_for_variation(true)
	if not drawing:
		_say("There is not enough memory to restore the working layers.")
		return
	Flat.Sprite.identify_layers(drawing)
	var next := rig.state.duplicate(true)
	next.bindings={}
	next.pose={}
	next.parts_revision=Body.Details.new_id()
	rig._change(next,drawing)
	pose={}
	_build()


func _direction(value: String) -> void:
	value=value.strip_edges().left(40)
	if value.is_empty() or value=="Unconfirmed":
		_say("Choose or type the view you see in this drawing.")
		return
	var next := rig.state.duplicate(true)
	next.view=value
	next.view_confirmed=true
	far=Body.SIDES.get(value,"")
	rig._change(next)
	_build()
	_say("Direction confirmed · "+value+". Check the skeleton next.")


func _seed(index: int) -> void:
	var use := func():
		rig.seed(index)
		pose={}
		_go(1)
	if rig.state.joints.is_empty():
		use.call()
	else:
		_ask("Replace this skeleton, its connections and its pose? Your draft keeps an Undo step.",use)


func _side() -> void:
	_choose("Possibly hidden side · leave it out",["Neither","Character’s right","Character’s left"],["",".R",".L"].find(far),func(i):
		far=["",".R",".L"][i]
		_say("Check the choice against your drawing. It affects the next suggestion."))


func _joints() -> void:
	if rig.state.joints.is_empty():
		return
	var ids := Body.ids(rig)
	_choose("Part and bend",rig.state.joints.map(Body.label),ids.find(joint),func(i):
		joint=ids[i]
		if page==4 and not part:
			part_name=rig.joint(joint).label
		_build(true))


func _joint_panel() -> void:
	if rig.state.joints.is_empty():
		_info("Choose a starting skeleton on the View page first.")
		return
	_side()
	_btn("Automatically place joints",_detect,true)
	_joints()
	_info("Click the picture to move the selected dot. Mint dots are proposed. Amber dots keep their previous positions. Left and right belong to the character.")
	if not dots.is_empty():
		_btn("Keep suggested positions",func(): Body.move_points(rig,dots); _clear(); _build(),true)
		_info("Review every dot. Head, neck, hips and torso use approximate centers. The reader cannot see hidden joints.")
		for j in rig.state.joints:
			if not dots.has(j.id):
				_info("Check manually · "+Body.label(j))


func _detect() -> void:
	if busy or _pending():
		_say("Keep or reject the current positions first.")
		return
	if not Body.compatible(rig):
		_say("The local reader needs human limb joints. Place these dots by hand.")
		return
	busy=true
	detecting=true
	var image := rig.pieces.composite()
	_say("Looking for a single person locally… Reject preview stops the check.")
	var result: Dictionary=await host.reference.estimate(image)
	if not result.has("cancelled") and host.reference.available() and maxi(image.get_width(),image.get_height())<=512 and (not result.has("marks") or Body.suggested(rig,result.marks,far).is_empty()) and "More than one" not in result.get("error",""):
		_say("Trying an enlarged copy locally. Original pixels are unchanged.")
		result=await host.reference.estimate(Body.enlarge(image))
	var longest := maxi(image.get_width(),image.get_height())
	if longest>128 and not result.has("cancelled") and host.reference.available() and "More than one" not in result.get("error","") and Body.suggested(rig,result.get("marks",[]),far).is_empty():
		_say("Checking a smaller copy for a clearer silhouette…")
		var small := image.duplicate()
		small.resize(maxi(1,roundi(128.0*image.get_width()/longest)),maxi(1,roundi(128.0*image.get_height()/longest)),Image.INTERPOLATE_NEAREST)
		result=await host.reference.estimate(small)
	busy=false
	detecting=false
	dots=Body.suggested(rig,result.get("marks",[]),far)
	_build()
	if result.has("cancelled"):
		_say("Stopped the check. Your joint locations are unchanged.")
	elif dots.is_empty():
		_say(result.get("error","No clear joint suggestions. The old dots remain. Choose a joint and click where it bends."))
	else:
		_say("%d proposed positions. Check the mint dots before keeping them." % dots.size())


func _layers(text: String) -> void:
	var choices := []
	for row in rig.pieces.layers:
		var id: String=rig.state.bindings.get(row.prep_id,{}).get("joint","")
		var label: String=rig.joint(id).get("label","Unconnected")
		choices.append(row.name+" → "+label)
	_choose(text,choices,layer,func(i):
		if _pending():
			_build(true)
			_say("Keep or reject the preview before changing layers.")
		else:
			layer=i
			_build(true))


func _separate_panel() -> void:
	if not plan.is_empty():
		_joints()
		_info("%d selected pixels · paint to fix the outline." % plan.map.count(plan.ids.find(joint)+1))
		_brush(["Assign to selected part","Remove from selection"])
		separate_name=_field("Name this layer",plan.labels.get(joint,rig.joint(joint).label))
		separate_name.text_changed.connect(func(t): plan.labels[joint]=t.strip_edges() if t.strip_edges()!="" else rig.joint(joint).label)
		var other := _choose("Combine selected pixels with",rig.state.joints.map(Body.label),0,func(_i): pass)
		var row := UI.row(controls)
		row.add_child(UI.button("Combine","Add this part to the chosen part.",func(): _combine(plan.ids[other.selected])))
		row.add_child(UI.button("Reject this part","Return these pixels to the source layer.",_combine.bind("")))
		_btn("Keep reviewed layers",_apply_plan,true)
		_info("Use Assign to split a selection. Move pixels to a new joint, or name a separate piece for clothing. Remaining pixels stay on the source layer.")
		return
	if not proposed.is_empty():
		_info("Uncheck any connection you don’t want.")
		for index in proposed.keys():
			var tick := CheckBox.new()
			tick.text=rig.pieces.layers[index].name+" → "+rig.joint(proposed[index]).label
			tick.clip_text=true
			tick.button_pressed=true
			var id: String=proposed[index]
			tick.toggled.connect(func(enabled): proposed[index]=id if enabled else "")
			controls.add_child(tick)
		_btn("Keep checked connections",func():
			var chosen := {}
			for index in proposed:
				if proposed[index]!="":
					chosen[index]=proposed[index]
			Body.connect_matches(rig,chosen)
			_clear()
			_build(),true)
		return
	_layers("Layer to separate")
	_side()
	_btn("Automatically separate body parts",_separate,true)
	_info("The dots start selections. Similar colors spread through touching pixels. Check hair, clothing and crossed limbs closely. Hidden parts need their own artwork.")
	_btn("Suggest connections for named layers",func():
		proposed=Body.matches(rig)
		if proposed.is_empty():
			_say("No new matches. Choose a layer and its joint below.")
		else:
			_build())
	_joints()
	_btn("Connect layer to this joint",func(): rig.bind_layer(layer,joint); _build(true))


func _separate() -> void:
	if busy:
		return
	busy=true
	_say("Following painted edges and joint locations…")
	await get_tree().process_frame
	var result := Body.partition(rig,layer,far)
	busy=false
	if result.has("error"):
		_say(result.error)
		return
	plan=result
	_build()


func _combine(id: String) -> void:
	_record()
	Body.combine(plan,joint,id)
	_preview()


func _apply_plan() -> void:
	var issue := Body.apply_plan(rig,plan)
	if issue!="":
		_say(issue)
		return
	layer=rig.pieces.selected
	_clear()
	_build()
	_say("Kept the separated layers. The assembled pixels match. Try bending a joint in Repair.")


func _brush(options: Array) -> void:
	_choose("Click or drag to correct",options,brush_mode,func(i): brush_mode=i)
	_num(controls,"Brush radius in pixels",0,64,radius,func(i): radius=i)


func _bend_controls() -> void:
	_joints()
	var row := UI.row(controls,4)
	for amount in [0,30,60,-30,-60]:
		row.add_child(UI.button("Rest" if not amount else str(amount)+"°","Try just this joint in a temporary pose.",_bend.bind(amount)))


func _bend(amount: int) -> void:
	if _pending():
		_say("Keep or reject the current preview before changing poses.")
		return
	pose={} if not amount else {joint:amount}
	mask=null
	gaps={}
	_build(true)


func _repair_panel() -> void:
	if not mask:
		var drawing := rig.pose_image(pose,true)
		if not drawing:
			_info("This pose needs more memory. Try fewer layers.")
			return
		gaps=Body.gaps(rig.source.composite(),drawing.composite())
		mask=gaps.mask.duplicate()
	_layers("Repair behind this underlying layer")
	_bend_controls()
	_info("Gold · %d possible gap pixels. %d other pixels may simply be background. Paint only what needs filling." % [gaps.inside,gaps.outside])
	_brush(["Include pixels","Exclude pixels"])
	if patch:
		_btn("Keep repair on working character",_apply_patch,true)
	else:
		_btn("Extend nearby colors",_repair,true)
		_btn("Extend selected layer only",_repair.bind(true))
		_btn("Choose uncertain edge pixels too",func():
			_record()
			mask.blend_rect(gaps.edges,Rect2i(Vector2i.ZERO,mask.get_size()),Vector2i.ZERO)
			_preview())
		_btn("Clear selection",func(): _record(); mask.fill(Color.TRANSPARENT); _preview())
		var offsets := UI.column(controls)
		_num(offsets,"Sample across",-4096,4096,clone_shift.x,func(i): clone_shift.x=i)
		_num(offsets,"Sample down",-4096,4096,clone_shift.y,func(i): clone_shift.y=i)
		_btn("Copy nearby pattern or outline",_repair.bind(false,true))
		_btn("Review an AI repair request…",_ai.bind(true))
		_info("Choose your provider in Create Artwork first. Offline models redraw the whole picture. Only marked pixels return here.")
	_info("Keep the receiving layer still. Check its order first. A patch follows that layer’s joint when you pose again. Reject preview restores the automatic selection.")


func _repair(only_layer := false, pattern := false) -> void:
	if not mask or not mask.get_used_rect().has_area():
		_say("Mark the gap first. Drag over the picture to include pixels.")
		return
	if pattern and clone_shift==Vector2i.ZERO:
		_say("Choose how far away to sample the pattern.")
		return
	var drawing := rig.pose_image(pose,true)
	if not drawing:
		_say("There is not enough memory to sample this pose. Try fewer layers.")
		return
	var sample := drawing.composite()
	if only_layer:
		sample=Body.layer_pixels(rig,layer)
	var result := Body.fill(mask,sample,clone_shift if pattern else Vector2i.ZERO)
	if not result.get_used_rect().has_area():
		_say("No painted neighbor reached this selection. Adjust the area or use a separate drawn piece.")
		return
	patch=result
	_build()
	_say("Preview only. Check color, edges and uncovered pixels before keeping. Brush to change the selection.")


func _apply_patch() -> void:
	var issue := Body.permanent_patch(rig,patch,layer,pose)
	if issue!="":
		_say(issue)
		return
	layer=rig.pieces.selected
	_clear()
	_build()
	_say("Repair kept on a separate layer. Try Rest, then bend again. Keep & save preserves it.")


func _parts_panel() -> void:
	_joints()
	_layers("Existing layer to inspect or replace")
	if part_name=="":
		part_name=rig.joint(joint).label
	var box := _field("Name for your part",part_name)
	box.text_changed.connect(func(t): part_name=t)
	var row := UI.row(controls)
	row.add_child(UI.button("Only this part" if not isolated else "Assembled","Compare one layer with the full picture.",func(): isolated=not isolated; _build(true)))
	var bound: Dictionary=rig.state.bindings.get(rig.pieces.layers[layer].prep_id,Body.link(""))
	row.add_child(UI.button("Hide layer" if bound.visible else "Show layer","Inspect what is behind the selected part.",func():
		rig.bind_layer(layer,bound.joint,{"visible":not bound.visible})
		_build(true)))
	_brush(["Draw new pixels","Erase draft pixels"])
	var picker := ColorPickerButton.new()
	picker.color=color
	picker.custom_minimum_size.y=30
	picker.color_changed.connect(func(value): color=value)
	controls.add_child(picker)
	var back := CheckBox.new()
	back.text="Add behind the body (far side)"
	back.button_pressed=behind
	back.toggled.connect(func(value): behind=value; _preview())
	controls.add_child(back)
	if part:
		_btn("Keep as independent part",_apply_part,true)
		_btn("Replace selected working layer…",func(): _ask("Replace just this working layer? Your original and Undo stay available.",_apply_part.bind(true)))
		if imported:
			var offsets := UI.column(controls)
			_num(offsets,"Across",-4096,4096,placement.x,func(i): placement.x=i; _place())
			_num(offsets,"Down",-4096,4096,placement.y,func(i): placement.y=i; _place())
	else:
		_btn("Choose a drawing or reusable piece",_import_part,true)
		_btn("Copy the selected layer",func(): _copy_layer(false))
		_btn("Mirror a copy…",func(): _ask("Reverse this layer for the opposite side? Check markings, clothing and accessories before accepting.",_copy_layer.bind(true)))
		_btn("Review an AI part request…",_ai.bind(false))
	_info("Draw directly here, or bring in a transparent piece. Include the hidden ends. A whole drawing needs its own selection. A mirrored copy needs your review.")
	_info("For extra joints use Set up drawing. For independent clothing and equipment use Fit to character after keeping this draft.")
	for j in rig.state.joints:
		var found: bool=rig.pieces.layers.any(func(l): return rig.state.bindings.get(l.prep_id,{}).get("joint","")==j.id and Art.layer_ink_bounds(l).has_area())
		_info(("Has art · " if found else "Check · ")+Body.label(j))


func _copy_layer(mirror: bool) -> void:
	var image := Body.layer_pixels(rig,layer)
	if mirror:
		image.flip_x()
	_load_part(image)


func _import_part() -> void:
	studio._choose_file("Choose a separate part or reference",Files.FILTER,FileDialog.FILE_MODE_OPEN_FILE,func(path: String):
		var data := Files.open_artwork(path)
		var image := Files.image(data)
		if not image:
			_say("Choose a visible drawing or transparent piece.")
			return
		_load_part(image), "",self)


func _load_part(image: Image) -> void:
	imported=image
	var point := Body.point(rig.joint(joint))
	placement=Vector2i.ZERO if image.get_size()==rig.pieces.dimensions else Vector2i(point)-image.get_used_rect().get_center()
	_place()
	_build()
	_say("Preview the separate part. Position it, erase extra pixels or reject it before keeping.")


func _place() -> void:
	part=Art.blank(rig.pieces.dimensions)
	part.blit_rect(imported,Rect2i(Vector2i.ZERO,imported.get_size()),placement)
	_preview()


func _apply_part(replace := false) -> void:
	if not part:
		_say("Draw a part or choose a picture first.")
		return
	var issue := Body.put(rig,part,part_name,joint,layer if replace else -1,0 if behind else -1)
	if issue!="":
		_say(issue)
		return
	layer=rig.pieces.selected
	_clear()
	_build()
	_say("Kept this piece on the working character. Choose another bend or go to Review.")


func _review_panel() -> void:
	_bend_controls()
	var drawing := rig.pose_image(pose)
	if not drawing:
		_info("Too many layers or too little drawing memory. Remove a piece or use a smaller copy.")
		return
	var openings := Body.gaps(rig.source.composite(),drawing.composite())
	var notes := Body.review(rig,pose,openings.inside)
	_info("Technical checks · "+("No flagged issues in this pose." if notes.is_empty() else "Review the items below. You may continue with an incomplete drawing."))
	for text in notes:
		_info(text)
	if rig.state.view in ["Left","Right","Side"]:
		_info("Side view · check both arms and both legs independently before walking. One visible limb cannot supply a complete hidden one.")
	_info("Artist review · look for gaps, working layer order, side-specific details, clothing, and consistent contact with the ground. Check each intended direction separately.")
	_info("Connected layers")
	for row in rig.pieces.layers:
		_info(row.name+" → "+rig.joint(rig.state.bindings.get(row.prep_id,{}).get("joint","")).get("label","Unconnected"))


func _update_history() -> void:
	previous.disabled=busy or (local_undo.is_empty() and (_pending() or rig._undo.is_empty()))
	again.disabled=busy or (local_redo.is_empty() and (_pending() or rig._redo.is_empty()))


func _snapshot() -> Dictionary:
	return {"map":plan.map.duplicate() if not plan.is_empty() else null,"mask":mask.duplicate() if mask else null,
		"part":part.duplicate() if part else null,"dots":dots.duplicate(),"patch":patch}


func _record() -> void:
	local_undo.append(_snapshot())
	if local_undo.size()>10:
		local_undo.pop_front()
	local_redo.clear()


func _history(forward: bool) -> void:
	if busy:
		return
	var source := local_redo if forward else local_undo
	if not source.is_empty():
		var target := local_undo if forward else local_redo
		target.append(_snapshot())
		var snapshot: Dictionary=source.pop_back()
		if snapshot.map!=null:
			plan.map=snapshot.map
		dots=snapshot.dots
		mask=snapshot.mask
		part=snapshot.part
		patch=snapshot.patch
		_build(true)
	elif not _pending() and rig.history(forward):
		_clear()
		if rig.state.joints.is_empty():
			page=0
		far=Body.SIDES.get(rig.state.view,"")
		_build(true)


func _stroke(p: Vector2i, first: bool, erase: bool) -> void:
	if busy:
		return
	if not (page in [1,2,3,4]) or joint.is_empty():
		return
	if page==1:
		if rig.joint(joint).locked:
			_say("This dot is locked. Unlock it in Set up drawing to move it.")
			return
		if first:
			_record()
		dots[joint]=Vector2(p)
		board.points[joint]=Vector2(p)
		board.suggested=dots
		board.queue_redraw()
		return
	if (page==2 and plan.is_empty()) or (page==3 and not mask):
		return
	if first:
		_record()
		if page==3:
			patch=null
		if page==4 and not part:
			part=Art.blank(rig.pieces.dimensions)
	var size := rig.pieces.dimensions
	var remove := erase or brush_mode==1
	var selected: int=plan.ids.find(joint)+1 if page==2 else 0
	Body.brush(size,p,radius,func(q: Vector2i):
		if page==2 and plan.image.get_pixelv(q).a>0:
			plan.map[q.y*size.x+q.x]=0 if remove else selected
		elif page==3:
			mask.set_pixelv(q,Color.TRANSPARENT if remove else Color.WHITE)
		elif page==4:
			part.set_pixelv(q,Color.TRANSPARENT if remove else color)
	)
	if not preview_stroke:
		preview_stroke=true
		_preview.call_deferred()


func _end_stroke() -> void:
	if page==4:
		imported=null
	_build(true)


func _preview() -> void:
	preview_stroke=false
	_update_history()
	board.points={}
	board.links={}
	board.suggested=dots
	board.active=joint
	board.drawing=page in [1,3,4] or (page==2 and not plan.is_empty())
	var size := rig.pieces.dimensions
	var picture: Image
	if page in [3,5]:
		var output := rig.pose_image(pose,page==3)
		picture=output.composite() if output else null
	elif page==2 and not plan.is_empty():
		picture=Body.tint(plan,joint)
	elif page==4 and isolated:
		picture=part.duplicate() if part else Body.layer_pixels(rig,layer)
	else:
		var resting := rig.pose_image({},true) if page==4 else null
		picture=resting.composite() if resting else rig.pieces.composite()
	if not picture:
		board.show_image(null)
		_say("Not enough memory for this preview. Try fewer layers.")
		return
	var rect := Rect2i(Vector2i.ZERO,size)
	var note := ""
	if page==1 or (page==4 and not isolated) or page==5:
		var transforms := rig.world(pose if page==5 else {})
		for row in rig.state.joints:
			board.points[row.id]=dots.get(row.id,transforms[row.id]*Body.point(row))
			board.links[row.id]=row.parent
	if page==3 and mask:
		if patch:
			var under := patch.duplicate()
			under.blend_rect(picture,rect,Vector2i.ZERO)
			picture=under
			note=" · repair preview"
		else:
			var overlay := Art.blank(size)
			overlay.fill(Color("#fca840af"))
			picture.blend_rect_mask(overlay,mask,rect,Vector2i.ZERO)
			note=" · mark the gap"
	elif page==4 and part and not isolated:
		if behind:
			var base := part.duplicate()
			base.blend_rect(picture,rect,Vector2i.ZERO)
			picture=base
		else:
			picture.blend_rect(part,rect,Vector2i.ZERO)
		note=" · new part preview"
	if page==3 and mask and not patch and not local_undo.is_empty():
		note=" · selection changed"
	caption.text="%s  ·  %d × %d  ·  %d %s%s" % [rig.state.view,size.x,size.y,rig.pieces.layers.size(),"layer" if rig.pieces.layers.size()==1 else "layers",note]
	board.show_image(picture)


func _ai(repair: bool) -> void:
	var view=studio._assisted
	if not view.active.is_empty() or view._work or view._unarchived_result or view.prepared or not view.animation_result.is_empty():
		_say("Keep or dismiss the current Create Artwork result there before starting another request.")
		return
	if repair and (not mask or not mask.get_used_rect().has_area()):
		_say("Mark the area you want to repair first.")
		return
	var note := ""
	if view.provider and view.provider.provider_id in ["sd15","sdxl"]:
		note="\n"+view.provider.model_title+" changes the entire picture. Only marked pixels come back for repair." if repair else "\n"+view.provider.model_title+" returns a solid background. You can erase it in Build parts."
	_ask("Keep approved steps on this character and open Create Artwork?\nReview your choice and instructions there. Nothing is sent now."+note,_stage_request.bind(repair))


func _stage_request(repair: bool) -> void:
	if not _commit():
		return
	var source := rig.pose_image(pose,true) if repair else rig.pieces
	if not source:
		_say("This pose could not be prepared. Try fewer layers before requesting a picture.")
		return
	var image := source.composite()
	var text := "Draw just the %s of this ordinary game character as an independent part on transparent space. Complete both ends where they overlap. Leave out the rest of the character." % part_name
	if repair:
		text="Restore the missing artwork on %s behind the moving part. Continue the surrounding textures and edges." % rig.pieces.layers[layer].name
	text+=" Match the reference colors, proportions, lighting, style and %s view. Preserve the canvas and alignment." % rig.state.view
	var view=studio._assisted
	view.leave_layer_request()
	view._end_animation_request()
	view._reset_instructions()
	var offline: bool=view.provider!=null and view.provider.provider_id in ["sd15","sdxl"]
	var whole: bool=repair and offline
	if offline and view.options.get("background")=="transparent":
		view.options.background="auto"
	if whole:
		var box := mask.get_used_rect()
		text+=" Fill the gap near %d%% across and %d%% down the picture." % [100*box.get_center().x/image.get_width(),100*box.get_center().y/image.get_height()]
	elif offline:
		text=text.replace("on transparent space","against a plain background")
	view._set_mode(2 if whole else (3 if repair else (2 if image.get_used_rect().has_area() else 0)))
	if view.mode!=0:
		view.set_source(image,"Working character","",get_instance_id())
	else:
		view._clear_pictures()
		view.source_id=get_instance_id()
	view._prompt.text=text
	view._width.value=image.get_width()
	view._height.value=image.get_height()
	if repair and not whole:
		view._protect.button_pressed=true
		view._select_area(mask.get_used_rect())
		view._before.selection=view.area
		view._before.queue_redraw()
	view.part_guide=self
	view._refresh_actions()
	view._set_status("Review the instructions and any upload. The result returns to a separate preview on your character.")
	if whole:
		view._set_status("Offline AI changes the whole picture. Only your marked pixels return for review. Check their alignment.")
	job={"state":original.state.duplicate(true),"pieces":original.pieces,"repair":repair,"mode":view.mode,"local":whole,"image":image}
	hide()
	studio._show_workspace("Create Artwork")


func return_picture(view) -> void:
	if job.is_empty() or host.flat!=original or original.state!=job.state or original.pieces!=job.pieces:
		view._set_status("The character changed. Keep the result as a separate drawing and use Choose a drawing in Build parts.")
		return
	if not view.prepared or view.prepared.get_size()!=rig.pieces.dimensions:
		view._set_status("Choose the character’s original finished dimensions to review this piece.")
		return
	var request: Dictionary=view.result_job
	if request.get("source_id",0)!=get_instance_id() or request.get("mode")!=job.mode or (job.mode!=0 and (request.images.is_empty() or request.images[0]!=job.image)):
		view._set_status("The request or reference changed. Save this picture separately or return to the guide and begin again.")
		return
	if job.local and request.provider not in ["sd15","sdxl"]:
		view._set_status("This repair was prepared for a local model. Start a new repair for the provider you chose.")
		return
	if job.repair and not job.local and request.area!=mask.get_used_rect():
		view._set_status("The area changed. Keep the result as a separate drawing or restore the marked area.")
		return
	view.part_guide=null
	view._refresh_actions()
	studio._show_workspace(host.WORKSPACE)
	var repair: bool=job.repair
	job={}
	reopen()
	if repair:
		patch=Body.restrict_to(view.prepared,mask)
		_build()
		_say("Only marked pixels are shown. Keep this repair or reject the preview.")
	else:
		_load_part(view.prepared.duplicate())
