extends RefCounted

# Suggestions live outside the movable drawing until the artist accepts them.
const Art = preload("res://src/artwork.gd")
const Flat = preload("res://src/anatomy_flat_rig.gd")
const Ref = preload("res://src/anatomy_reference.gd")
const Details = preload("res://src/component_details.gd")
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
		result.neck = result.chest.lerp(result.head,0.42)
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
static func partition(rig: Flat, index: int, far := "") -> Dictionary:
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
	var size := image.get_size()
	var names := ids(rig)
	var assignments := PackedByteArray()
	assignments.resize(size.x*size.y)
	var queue := PackedInt32Array()
	var delayed := PackedInt32Array()
	var ink := image.get_data()
	for n in names.size():
		var id: String = names[n]
		if not far.is_empty() and id.ends_with(far):
			continue
		var a := point(rig.joint(id))
		var base := id.get_slice(".",0)
		var child := rig.joint(NEXT.get(base,"")+id.substr(base.length()))
		var b := point(child) if not child.is_empty() else a
		if base=="hips":
			b = a.lerp(b,0.42)
		var count := maxi(1,ceili(a.distance_to(b)))
		for step in count:
			var p := Vector2i(a.lerp(b,float(step)/count).round())
			if not bounds.has_point(p):
				continue
			var k := p.y*size.x+p.x
			if ink[k*4+3] and assignments[k]==0:
				queue.append(k)
				assignments[k] = n+1
	if queue.is_empty():
		return {"error":"No joint touches visible artwork. Move the dots onto the drawing or mark the outline by hand."}
	var barrier := PackedByteArray()
	barrier.resize(assignments.size())
	var cursor := 0
	var limit := bounds.get_area()*4
	while cursor < queue.size() or not delayed.is_empty():
		if cursor==queue.size():
			queue = PackedInt32Array()
			cursor = 0
			for edge in range(0,delayed.size(),2):
				var dest := delayed[edge]
				if assignments[dest]==0:
					assignments[dest] = delayed[edge+1]
					queue.append(dest)
			delayed.clear()
			if queue.is_empty():
				break
		var at := queue[cursor]
		cursor += 1
		var x := at%size.x
		for neighbor in [at-1 if x>0 else -1,at+1 if x<size.x-1 else -1,at-size.x,at+size.x]:
			if neighbor<0 or neighbor>=assignments.size() or assignments[neighbor]!=0 or not ink[neighbor*4+3]:
				continue
			var delta := 0
			for channel in 3:
				delta += absi(ink[at*4+channel]-ink[neighbor*4+channel])
			if delta<=64:
				assignments[neighbor] = assignments[at]
				queue.append(neighbor)
			elif not barrier[neighbor] and delayed.size()<limit:
				barrier[neighbor]=1
				delayed.append(neighbor)
				delayed.append(assignments[at])
	return {"map":assignments,"ids":names,"image":image,"index":index,"labels":{}}


static func tint(plan: Dictionary, active: String) -> Image:
	var out: Image = plan.image.duplicate()
	var data: PackedByteArray = plan.map
	var selected: int = plan.ids.find(active)+1
	var pixels := out.get_data()
	for k in data.size():
		if not data[k]:
			continue
		var c := Color.from_hsv(fmod(float(data[k])*0.618,1.0),0.65,1.0)
		for i in 3:
			pixels[k*4+i] = roundi(lerpf(pixels[k*4+i], [c.r,c.g,c.b][i]*255,0.48))
		if data[k]==selected:
			pixels[k*4] = 255
			pixels[k*4+1] = 196
			pixels[k*4+2] = 75
	out.set_data(out.get_width(),out.get_height(),false,Image.FORMAT_RGBA8,pixels)
	return out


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
		if depth<0 or depth>=rig.pieces.layers.size() or occupied.has(depth):
			order.append(layer.name+" and "+occupied[depth] if occupied.has(depth) else layer.name)
		occupied[depth]=layer.name
	var absent := []
	var uncertain := []
	for j in rig.state.joints:
		if not connected.has(j.id):
			absent.append(j.label)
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
	if missing>0:
		notes.append("%d newly clear pixels inside narrow gaps. Review them in Repair." % missing)
	for item in rig.state.get("equipment",[]):
		var fit := Flat.Fit.propose(rig,item)
		if fit.has("error"):
			notes.append(item.name+" · "+fit.error)
	for msg in rig.fit_warnings:
		if not notes.has(msg):
			notes.append(msg)
	return notes
