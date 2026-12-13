extends RefCounted

# Suggestions live outside the movable drawing until the artist accepts them.
const Select = preload("res://src/part_selection.gd")
const Art = preload("res://src/artwork.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Ref = preload("res://src/anatomy_reference.gd")
const Details = preload("res://src/component_details.gd")
const NO_ART := "No visible artwork is attached. Connect your body-part layers in Layers before moving the character."
const LIMIT := 1048576
const STEPS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const NEXT := {"shoulder":"elbow","elbow":"hand","thigh":"knee","knee":"foot","chest":"neck","waist":"chest","hips":"waist","neck":"head"}
const SIDES := {"Left":".R", "Right":".L"}
const BENDS := {"shoulder":"Shoulder","elbow":"Elbow","hand":"Wrist","thigh":"Hip","knee":"Knee","foot":"Ankle"}
const MARKS := {"shoulder":11,"elbow":13,"hand":15,"thigh":23,"knee":25,"foot":27}


static func label(joint: Dictionary) -> String:
	var code := str(joint.id).get_slice(".",0)
	if BENDS.has(code) and "(" not in joint.label:
		return joint.label + " (" + BENDS[code] + ")"
	return joint.label


static func direction(drawing: Art) -> Dictionary:
	for data in [drawing.preparation,drawing.asset]:
		var view := str(data.get("view","")).strip_edges()
		if not view.is_empty():
			return {"view":view.left(40),"origin":"Saved artwork"}
	for title in [drawing.title, drawing.path.get_file().get_basename(),drawing.protected_path.get_file().get_basename()]:
		var words := " " + str(title).to_lower().replace("-"," ").replace("_"," ").replace("–"," ") + " "
		for name in ["Front left","Front right","Back left","Back right","Left","Right","Front","Back"]:
			if (" " + name.to_lower() + " ") in words:
				return {"view":name,"origin":"Name suggests"}
	return {"view":"","origin":"No saved direction"}


static func point(row: Dictionary) -> Vector2:
	return Vector2(row.point[0],row.point[1])


static func compatible(rig: Flat) -> bool:
	return not rig.joint("shoulder.L").is_empty() and not rig.joint("thigh.R").is_empty()


static func suggested(rig: Flat, marks: Array, far: String) -> Dictionary:
	if marks.size()!=33 or not compatible(rig):
		return {}
	var pixels := Vector2(rig.pieces.dimensions)
	var result := {}
	for suffix in [".L",".R"]:
		if suffix == far:
			continue
		for part in MARKS:
			var index: int = MARKS[part] + (1 if suffix==".R" else 0)
			if Ref.trusted(marks,index):
				result[part+suffix] = Vector2(marks[index][0],marks[index][1])*pixels
	for part in ["shoulder","thigh"]:
		var positions := []
		for suffix in [".L",".R"]:
			if result.has(part+suffix):
				positions.append(result[part+suffix])
		if positions.size()==2 or (positions.size()==1 and not far.is_empty()):
			result["hips" if part=="thigh" else "chest"] = positions[0].lerp(positions[-1],0.5)
	if not result.has("hips") or not result.has("chest") or result.chest.distance_to(result.hips) < pixels.y*0.05:
		return {}
	result.waist = result.hips.lerp(result.chest,0.54)
	var ears := []
	for i in [7,8]:
		if Ref.trusted(marks,i) and not ((far==".R" and i==8) or (far==".L" and i==7)):
			ears.append(Vector2(marks[i][0],marks[i][1])*pixels)
	if not ears.is_empty():
		result.head = ears[0].lerp(ears[-1],0.5)
	elif Ref.trusted(marks,0):
		result.head = Vector2(marks[0][0],marks[0][1])*pixels
	if result.has("head"):
		var ears_at: Vector2 = result.head
		var up: Vector2 = (result.chest-result.hips).normalized()
		var height := absf((ears_at-Vector2(result.chest)).dot(up))
		# A profile nose projects beyond the neck. Bias that fallback toward
		# the shoulder line, using the ears when both sides are visible.
		if ears.is_empty():
			ears_at=ears_at.lerp(result.chest+up*height,0.65)
		result.neck=result.chest.lerp(ears_at,0.20)
		result.head=ears_at.lerp(result.chest,0.26)
		result.hair=ears_at+up*height*0.52
	for id in result.keys():
		if rig.joint(id).is_empty() or rig.joint(id).locked:
			result.erase(id)
		else:
			result[id] = result[id].clamp(Vector2.ZERO,pixels-Vector2.ONE)
	return result


static func move_points(rig: Flat, dots: Dictionary) -> void:
	var next := rig.state.duplicate(true)
	for joint in next.joints:
		if dots.has(joint.id):
			var p: Vector2 = dots[joint.id]
			joint.point = [p.x,p.y]
	next.customized = true
	rig._change(next)


static func enlarge(picture: Image) -> Image:
	var longest := maxi(picture.get_width(),picture.get_height())
	var ratio := mini(6, 1024 / longest)
	var copy := picture.duplicate()
	if ratio>1:
		copy.resize(picture.get_width()*ratio,picture.get_height()*ratio,Image.INTERPOLATE_NEAREST)
	return copy


static func matches(rig: Flat) -> Dictionary:
	var rows := {}
	for i in rig.pieces.layers.size():
		var layer := rig.pieces.layers[i]
		if rig.state.bindings.has(layer.prep_id):
			continue
		var name := str(layer.name).strip_edges().to_lower().replace("_"," ")
		for joint in rig.state.joints:
			if name in [str(joint.label).to_lower(), label(joint).to_lower(),str(joint.id).to_lower()]:
				rows[i] = joint.id
				break
		if not rows.has(i):
			var hint := Flat.Fit.prepare(layer.name,layer.image,rig.state.view,"") if layer.image else {}
			if not rig.joint(hint.get("joint","")).is_empty() and (not hint.joint.contains(".") or "left" in name or "right" in name):
				rows[i] = hint.joint
	return rows


static func link(id: String, order := 0) -> Dictionary:
	return {"joint":id,"order":order,"visible":true}


static func connect_matches(rig: Flat, rows: Dictionary) -> void:
	var next := rig.state.duplicate(true)
	for i in rows:
		next.bindings[rig.pieces.layers[i].prep_id] = link(rows[i])
	rig._change(next)


static func layer_pixels(rig: Flat, index: int) -> Image:
	var layer := rig.pieces.layers[index]
	var image := Art.blank(rig.pieces.dimensions)
	if layer.image:
		image.blit_rect(layer.image,Rect2i(Vector2i.ZERO,layer.image.get_size()),layer.offset)
	return image


static func ids(rig: Flat) -> Array:
	return rig.state.joints.map(func(j): return j.id)


# Multi-source growth. Prefer paths on the same painted surface before
# crossing a color edge. Transparent islands without seeds stay unassigned.
static func partition(rig: Flat, index: int, far := "", hair := false) -> Dictionary:
	if rig.state.joints.is_empty() or rig.pieces.dimensions.x*rig.pieces.dimensions.y>LIMIT:
		return {"error":"Place joints first. Assisted selection works on up to 1,048,576 pixels."}
	var layer := rig.pieces.layers[index]
	if not layer.image or layer.locked or not layer.visible or not layer.group.is_empty():
		return {"error":"Choose a visible, unlocked drawing layer outside a placed group."}
	var image := layer_pixels(rig,index)
	var bounds := image.get_used_rect()
	if not bounds.has_area() or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(Art.layer_ink_bounds(layer)):
		return {"error":"Choose a painted layer fully inside the drawing."}
	if bounds == Rect2i(Vector2i.ZERO,image.get_size()) and image.detect_alpha()==Image.ALPHA_NONE:
		return {"error":"This picture has a solid background. Isolate the character on transparency first, or trace a part manually."}
	var names := ids(rig)
	var axes := []
	for id: String in names:
		var base := id.get_slice(".",0)
		if (not far.is_empty() and id.ends_with(far)) or (id=="hair" and not hair):
			axes.append({})
			continue
		var row := rig.joint(id)
		var parent := rig.joint(row.parent)
		var a := point(row)
		var child := rig.joint(NEXT.get(base,"")+id.substr(base.length()))
		var b := point(child) if not child.is_empty() else a
		if base=="hips":
			b=a.lerp(b,0.4)
		if base=="waist":
			b=a.lerp(b,0.43)
		if base=="chest" and far.is_empty() and compatible(rig):
			var left := point(rig.joint("shoulder.L"))
			var right := rig.joint("shoulder.R")
			if not right.is_empty():
				b=a.lerp(left,0.58)
				a=a.lerp(point(right),0.58)
		if base=="head" and not rig.joint("hair").is_empty():
			b=a.lerp(point(rig.joint("hair")),0.64 if hair else 1.0)
		if base in ["hand","foot"] and not parent.is_empty():
			b=a+(a-point(parent))*0.24
		var length := a.distance_to(b)
		var limb := (BENDS.has(base) or base=="neck") and length>0
		var inset := length*0.055 if limb else 0.0
		var axis := a.direction_to(b)
		var end := base in ["foot","hand"]
		var span := length*(1.45 if end else (0.38 if base in ["thigh","shoulder"] else 0.29))
		if base=="neck":
			span=length*0.53
		axes.append({"a":a+axis*inset,"b":b-axis*inset,"length":length-2*inset,"axis":axis,
			"limb":limb,"start":inset,"stop":not end,"width":maxf(2,span)})
	var assignments := Select.grow(image,axes)
	if assignments.count(0)==assignments.size():
		return {"error":"No joint touches visible artwork. Move the dots onto the drawing or mark the outline by hand."}
	return {"map":assignments,"ids":names,"image":image,"index":index,"labels":{}}


static func tint(plan: Dictionary, active: String, isolate := false) -> Image:
	return Select.tint(plan,plan.ids.find(active)+1,isolate)


static func combine(plan: Dictionary, from: String, to: String) -> void:
	var old: int = plan.ids.find(from)+1
	var dest: int = plan.ids.find(to)+1
	for i in plan.map.size():
		if plan.map[i]==old:
			plan.map[i]=dest


static func compact_layer(name: String, image: Image, offset := Vector2i.ZERO) -> Dictionary:
	var area := image.get_used_rect()
	var row := Art.make_layer(name.left(64),image.get_region(area) if area.has_area() else null,true,1.0,false,offset+area.position)
	row.prep_id = Details.new_id()
	return row


static func apply_plan(rig: Flat, plan: Dictionary) -> String:
	var index: int = plan.index
	var size: Vector2i = rig.pieces.dimensions
	var data: PackedByteArray = plan.map
	var regions := {}
	for k in data.size():
		if not data[k]:
			continue
		var p := Vector2i(k%size.x,k/size.x)
		var key := data[k]
		regions[key] = regions[key].merge(Rect2i(p,Vector2i.ONE)) if regions.has(key) else Rect2i(p,Vector2i.ONE)
	if regions.is_empty():
		return "No selected pixels. Paint a selection or return to manual tracing."
	if regions.size()+rig.pieces.layers.size()+rig.state.get("equipment",[]).size()>Art.MAX_LAYERS:
		return "Too many layers. Combine or reject some suggestions to stay within 32 layers."
	var cost := 0
	for area in regions.values():
		cost+=Art.pixel_bytes(area.size)
	if cost+rig.pieces.allocated_bytes()>Art.LAYER_BYTES_LIMIT or not Art.memory_available(cost*2+rig.pieces.allocated_bytes()*2):
		return "Not enough room for these parts. Try fewer parts on a smaller copy."
	var next := rig.state.duplicate(true)
	var drawing: Art = rig.pieces.copy_for_variation(true)
	if not drawing:
		return "Could not keep a working copy. Close another drawing and retry."
	var existing := drawing.layers[index]
	var copies := {}
	for key in regions:
		var id: String = plan.ids[key-1]
		var area: Rect2i = regions[key]
		var name: String = plan.labels.get(id,rig.joint(id).label)
		var row := Art.make_layer(name,Art.blank(area.size),true,existing.opacity,false,area.position)
		row.prep_id = Details.new_id()
		next.bindings[row.prep_id] = link(id, next.bindings.get(existing.prep_id,{}).get("order",0))
		copies[key]=row
	for k in data.size():
		if not data[k]:
			continue
		var p := Vector2i(k%size.x,k/size.x)
		var row: Dictionary = copies[data[k]]
		row.image.set_pixelv(p-row.offset,plan.image.get_pixelv(p))
		existing.image.set_pixelv(p-existing.offset,Color.TRANSPARENT)
	var order := copies.keys()
	order.sort()
	for i in order.size():
		drawing.layers.insert(index+1+i,copies[order[i]])
	if not existing.image.get_used_rect().has_area() and existing.group.is_empty():
		next.bindings.erase(existing.prep_id)
		drawing.layers.remove_at(index)
	drawing.selected = mini(index,drawing.layers.size()-1)
	if drawing.composite().get_data()!=rig.pieces.composite().get_data():
		return "The assembled pixels changed. Nothing was applied. Try manual separation."
	next.parts_revision = Details.new_id()
	rig._change(next,drawing)
	return ""


static func brush(size: Vector2i, center: Vector2i, radius: int, paint: Callable) -> void:
	for y in range(maxi(0,center.y-radius),mini(size.y,center.y+radius+1)):
		for x in range(maxi(0,center.x-radius),mini(size.x,center.x+radius+1)):
			if (x-center.x)**2+(y-center.y)**2<=radius*radius:
				paint.call(Vector2i(x,y))


static func gaps(original: Image, posed: Image) -> Dictionary:
	var size := original.get_size()
	var missing := Art.blank(size)
	var possible := Art.blank(size)
	var coverage := posed.get_data()
	var source := original.get_data()
	var counts := [0,0]
	# Consider only newly vacated pixels, and require enclosing ink on an axis.
	# Edge movement stays separate for manual review.
	var span := clampi(ceili(size.y*0.12),4,72)
	var flags := PackedByteArray()
	flags.resize(size.x*size.y)
	for axis in 2:
		var stride := 1 if axis==0 else size.x
		var length := size.x if axis==0 else size.y
		for start in (size.y if axis==0 else size.x):
			var left := -1
			var offset := start*size.x if axis==0 else start
			for x in length:
				var k := offset + x*stride
				if coverage[k*4+3]<48:
					continue
				if left>=0 and x-left<=span+1:
					for i in range(left+1,x):
						flags[offset+i*stride]=1
				left = x
	for k in flags.size():
		if source[k*4+3]>50 and coverage[k*4+3]<10:
			var dest := missing if flags[k] else possible
			dest.set_pixel(k%size.x,k/size.x,Color.WHITE)
			counts[flags[k]]+=1
	return {"mask":missing,"edges":possible,"inside":counts[1],"outside":counts[0]}


# Work in posed coordinates for inspection. Store accepted pixels in the
# resting coordinates of the chosen underlying joint.
static func fill(mask: Image, texture: Image, shift := Vector2i.ZERO) -> Image:
	var size := mask.get_size()
	var work := texture.duplicate()
	var patch := Art.blank(size)
	var area := mask.get_used_rect()
	var bounds := Rect2i(Vector2i.ZERO,size)
	var frontier := PackedVector2Array()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if mask.get_pixel(x,y).a>0:
				work.set_pixel(x,y,Color.TRANSPARENT)
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if mask.get_pixel(x,y).a==0:
				continue
			var p := Vector2i(x,y)
			if shift!=Vector2i.ZERO:
				if bounds.has_point(p+shift):
					patch.set_pixelv(p,texture.get_pixelv(p+shift))
				continue
			for delta in STEPS:
				var q: Vector2i = p+delta
				if bounds.has_point(q) and work.get_pixelv(q).a>0:
					frontier.append(q)
					break
	var cursor := 0
	while cursor<frontier.size():
		var p := Vector2i(frontier[cursor])
		cursor+=1
		for delta in STEPS:
			var q: Vector2i = p+delta
			if bounds.has_point(q) and mask.get_pixelv(q).a>0 and work.get_pixelv(q).a==0:
				var c: Color = work.get_pixelv(p)
				work.set_pixelv(q,c)
				patch.set_pixelv(q,c)
				frontier.append(q)
	return patch


static func restrict_to(image: Image, mask: Image) -> Image:
	var out := Art.blank(mask.get_size())
	if image.get_size()==mask.get_size():
		out.blit_rect_mask(image,mask,Rect2i(Vector2i.ZERO,mask.get_size()),Vector2i.ZERO)
	return out


static func permanent_patch(rig: Flat, patch: Image, target: int, pose: Dictionary) -> String:
	var base := rig.pieces.layers[target]
	var binding: Dictionary = rig.state.bindings.get(base.prep_id,link(""))
	var id := str(binding.joint)
	var transform: Transform2D = rig.world(pose).get(id,Transform2D.IDENTITY)
	if transform!=Transform2D.IDENTITY:
		return "This layer also moved. Choose a still underlying layer or test only the covering joint, then repair."
	if not base.visible or not binding.get("visible",true):
		return "Show the underlying layer before repairing it."
	return put(rig,patch,"Repair · "+base.name,id,-1,target,int(binding.get("order",0)))


static func put(rig: Flat, image: Image, name: String, joint: String, replace := -1, at := -1, order := 0) -> String:
	if image.get_size()!=rig.pieces.dimensions or not image.get_used_rect().has_area():
		return "There are no visible pixels to keep. Check the selection, position and source."
	if replace<0 and rig.pieces.layers.size()+rig.state.get("equipment",[]).size()>=Art.MAX_LAYERS:
		return "This would exceed 32 layers. Try a separate copy with fewer pieces."
	if name.strip_edges().is_empty():
		return "Name the new part first."
	var cost := Art.pixel_bytes(image.get_used_rect().size)+rig.pieces.allocated_bytes()
	if cost>Art.LAYER_BYTES_LIMIT or not Art.memory_available(cost*2):
		return "These layers need too much memory. Make a smaller working copy."
	var drawing: Art = rig.pieces.copy_for_variation(true)
	if not drawing:
		return "Could not prepare an editable copy. Try a smaller drawing."
	var next := rig.state.duplicate(true)
	var row := compact_layer(name.strip_edges(),image)
	if replace>=0:
		var old := drawing.layers[replace]
		if old.locked or not old.group.is_empty():
			return "This layer is locked or grouped. Add a separate piece."
		row.prep_id = old.prep_id
		row.visible = old.visible
		order = next.bindings.get(old.prep_id,{}).get("order",0)
		drawing.layers[replace] = row
		drawing.selected = replace
	else:
		if at<0:
			at = drawing.layers.size()
		drawing.layers.insert(at,row)
		drawing.selected = at
	next.bindings[row.prep_id] = link(joint,order)
	next.parts_revision = Details.new_id()
	rig._change(next,drawing)
	return ""


static func review(rig: Flat, pose: Dictionary, missing: int) -> Array:
	var connected := {}
	var unbound := []
	var hidden := []
	var outside := []
	var order := []
	var occupied := {}
	var notes := []
	var box := Rect2i(Vector2i.ZERO,rig.pieces.dimensions)
	var transforms := rig.world(pose)
	for i in rig.pieces.layers.size():
		var layer := rig.pieces.layers[i]
		var bounds := Art.layer_ink_bounds(layer)
		if not bounds.has_area():
			continue
		var binding: Dictionary = rig.state.bindings.get(layer.prep_id,link(""))
		var id := str(binding.joint)
		if not layer.visible or not binding.visible:
			hidden.append(layer.name)
		elif id=="":
			unbound.append(layer.name)
		else:
			connected[id]=true
		if not box.encloses(Flat.Render.bounds(bounds,transforms.get(id,Transform2D.IDENTITY))):
			outside.append(layer.name)
		var depth := i+int(binding.order)
		if occupied.has(depth):
			order.append(layer.name+" and "+occupied[depth] if occupied.has(depth) else layer.name)
		occupied[depth]=layer.name
	var absent := []
	var uncertain := []
	for j in rig.state.joints:
		if not connected.has(j.id) and j.id!="hair":
			absent.append(j.label)
		if j.id=="hair" and not connected.has(j.id):
			continue
		if not box.has_point(Vector2i(point(j))) or (not j.parent.is_empty() and point(rig.joint(j.parent)).distance_to(point(j))<1.0):
			uncertain.append(j.label)
	if rig.state.joints.is_empty():
		notes.append("Choose a skeleton or add your own joints.")
	if not rig.state.get("view_confirmed",true) or rig.state.view in ["","Unconfirmed"]:
		notes.append("Confirm the drawing direction.")
	else:
		notes.append("Only the current view is checked · "+rig.state.view+". Other directions need their own artwork.")
	for pair in [["No separate visible layer",absent],["Unconnected",unbound],["Hidden",hidden],["Check joint positions",uncertain],["May leave the canvas",outside],["Check stacking",order]]:
		if not pair[1].is_empty():
			notes.append(pair[0]+" · "+", ".join(pair[1]))
	for id in pose:
		if absf(pose[id])>85 and not rig.joint(id).is_empty():
			notes.append("Large turn · "+rig.joint(id).label+". Check the outline. A flat picture cannot reveal hidden surfaces. Try a smaller angle or supply another drawing.")
	if missing>0:
		notes.append("%d newly clear pixels between edges. Check layer assignments, order and overlap first. Leave intentional openings clear. Repair only missing ink." % missing)
	for item in rig.state.get("equipment",[]):
		var fit := Flat.Fit.propose(rig,item)
		if fit.has("error"):
			notes.append(item.name+" · "+fit.error)
	for msg in rig.fit_warnings:
		if not notes.has(msg):
			notes.append(msg)
	return notes


static func status(rig: Flat) -> String:
	var attached := rig.connected_count()
	var message := "Ready to test" if attached>0 else "Attach artwork first"
	if not rig.state.get("view_confirmed",true):
		message="Confirm view"
	return "%d %s · %d joints · %d connected · %s" % [rig.pieces.layers.size(),"layer" if rig.pieces.layers.size()==1 else "layers",rig.state.joints.size(),attached,message]


# Use a separate preview rig so moving the far joints and copying the pieces
# is one undoable operation. Pixel direction never changes.
static func opposite(rig: Flat, index: int, chain: bool, shift: Vector2i, shade: int) -> Dictionary:
	var selected: String=rig.state.bindings.get(rig.pieces.layers[index].prep_id,{}).get("joint","")
	var part := selected.get_slice(".",0)
	var side := selected.get_slice(".",1)
	if side not in ["L","R"] or not BENDS.has(part):
		return {"error":"Choose a connected arm, hand, leg or foot first."}
	var other := ".L" if side=="R" else ".R"
	var parts := ["shoulder","elbow","hand"] if part in ["shoulder","elbow","hand"] else ["thigh","knee","foot"]
	if not chain:
		parts=[part]
	if rig.pieces.layers.size()+parts.size()+rig.state.get("equipment",[]).size()>Art.MAX_LAYERS:
		return {"error":"There is no room for these copies within 32 layers. Try a single piece."}
	var steps := []
	var extra := 0
	var canvas := Rect2i(Vector2i.ZERO,rig.pieces.dimensions)
	for name in parts:
		var src: String=name+"."+side
		var dst: String=name+other
		var joint := rig.joint(dst)
		if joint.is_empty() or rig.joint(src).is_empty() or joint.locked:
			return {"error":"Check that both sides have matching, unlocked joints."}
		var found := []
		for i in rig.pieces.layers.size():
			var layer := rig.pieces.layers[i]
			var bind: Dictionary=rig.state.bindings.get(layer.prep_id,{})
			if bind.get("joint")==dst and Art.layer_ink_bounds(layer).has_area():
				return {"error":"There is already artwork attached to "+joint.label+". Use Build parts to adjust or replace it."}
			if bind.get("joint")==src and layer.visible and bind.visible and layer.opacity>0 and Art.layer_ink_bounds(layer).has_area() and (chain or i==index):
				found.append(i)
		if found.size()!=1:
			return {"error":"Choose one visible layer for "+rig.joint(src).label+". A chain needs exactly one per section. Try copying just the selected layer."}
		var source := rig.pieces.layers[found[0]]
		var at := point(rig.joint(src))+Vector2(shift)
		if not source.group.is_empty() or not canvas.encloses(Rect2i(Art.layer_ink_bounds(source).position+shift,Art.layer_ink_bounds(source).size)) or not Rect2(canvas).has_point(at):
			return {"error":"Use a separate piece and keep the full limb and joint inside the drawing."}
		steps.append({"layer":source,"dst":dst,"point":at,"name":joint.label})
		extra+=Art.pixel_bytes(source.image.get_size())
	if extra+rig.pieces.allocated_bytes()>Art.LAYER_BYTES_LIMIT or not Art.memory_available(extra*2+rig.pieces.allocated_bytes()*2):
		return {"error":"There is not enough memory to duplicate this limb. Try a smaller copy."}
	var preview: Flat=rig.copy()
	var drawing: Art=rig.pieces.copy_for_variation(true)
	if not drawing:
		return {"error":"There is not enough memory for a separate preview."}
	for i in steps.size():
		var step: Dictionary=steps[i]
		var row: Dictionary=step.layer.duplicate()
		row.image=row.image.duplicate()
		if shade:
			var bytes: PackedByteArray=row.image.get_data()
			for k in range(0,bytes.size(),4):
				for c in 3:
					bytes[k+c]=bytes[k+c]*(100-shade)/100
			row.image.set_data(row.image.get_width(),row.image.get_height(),false,Image.FORMAT_RGBA8,bytes)
		row.name=step.name
		row.prep_id=Details.new_id()
		row.offset+=shift
		row.locked=false
		drawing.layers.insert(i,row)
		preview.state.bindings[row.prep_id]=link(step.dst,-100)
		var joint := preview.joint(step.dst)
		joint.point=[step.point.x,step.point.y]
		preview.state.pose.erase(step.dst)
		var source_id: String=rig.state.bindings[step.layer.prep_id].joint
		var region: Dictionary=rig.state.get("coverage",{}).get(source_id,{})
		if region.get("part")==step.layer.prep_id:
			preview.state.coverage[step.dst]=region.merged({"part":row.prep_id},true)
	preview.pieces=drawing
	preview.pieces.selected=0
	preview.state.customized=true
	preview.state.parts_revision=Details.new_id()
	return {"rig":preview,"first":steps[0].dst,"count":steps.size()}
