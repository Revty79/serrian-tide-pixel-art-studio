extends RefCounted

const Art = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")

# Bucketed shortest paths from inset anatomical axes. Bounded integer costs
# keep the queue small. Transparent pixels never enter it. A crease costs a
# handful of steps, instead of deferring that whole region indefinitely.
static func grow(image: Image, segments: Array) -> PackedByteArray:
	var w := image.get_width()
	var count := w*image.get_height()
	var ink := image.get_data()
	var labels := PackedByteArray()
	var distance := PackedInt32Array()
	labels.resize(count)
	distance.resize(count)
	distance.fill(2147483647)
	var buckets := []
	for i in 64:
		buckets.append([])
	var pending := 0
	for i in segments.size():
		var region: Dictionary = segments[i]
		if region.is_empty():
			continue
		var steps := maxi(1,ceili(region.length))
		for step in range(steps+1):
			var p := Vector2i(Vector2(region.a).lerp(region.b,float(step)/steps).floor())
			if p.x<0 or p.x>=w or p.y<0 or p.y>=image.get_height():
				continue
			var key := p.y*w+p.x
			if ink[key*4+3] and labels[key]==0:
				labels[key]=i+1
				distance[key]=0
				buckets[0].append(key)
				pending+=1
	var cost := 0
	while pending>0:
		var bucket: Array = buckets[cost%64]
		if bucket.is_empty():
			cost+=1
			continue
		var k: int = bucket.pop_back()
		pending-=1
		if distance[k]!=cost:
			continue
		var label := labels[k]
		var region: Dictionary = segments[label-1]
		var x := k%w
		var src := k*4
		for n: int in [k-w,k+w,k-1 if x else -1,k+1 if x<w-1 else -1]:
			var dst := n*4
			if n<0 or n>=count or distance[n]<=cost+3 or not ink[dst+3]:
				continue
			var delta := absi(ink[src]-ink[dst])+absi(ink[src+1]-ink[dst+1])+absi(ink[src+2]-ink[dst+2])
			var price := cost+3+mini(17,delta/14)
			if region.limb:
				var v: Vector2 = Vector2(n%w+0.5,n/w+0.5)-region.a
				var along: float = v.dot(region.axis)
				if along < -region.start or (region.stop and along>region.length+region.start):
					price+=19
				if absf(v.cross(region.axis))>region.width:
					price+=8
			if price<distance[n]:
				labels[n]=label
				distance[n]=price
				buckets[price%64].append(n)
				pending+=1
	return labels


static func shade(image: Image, p: Vector2i, owner: int, selected: int, isolate: bool) -> Color:
	var c := image.get_pixelv(p)
	if c.a==0 or isolate:
		return c if owner==selected else Color.TRANSPARENT
	if owner==selected:
		return c.lerp(Color(1.0,0.71,0.06,c.a),0.71)
	return c.lerp(Color.from_hsv(fmod(float(owner)*0.618,1.0),0.65,1.0,c.a),0.48) if owner else c


static func tint(plan: Dictionary, selected: int, isolate: bool) -> Image:
	var source: Image = plan.image
	var view := Art.blank(source.get_size()) if isolate else source.duplicate()
	var w := source.get_width()
	var map: PackedByteArray = plan.map
	for k in map.size():
		if map[k] and (not isolate or selected==map[k]):
			var p := Vector2i(k%w,k/w)
			view.set_pixelv(p,shade(source,p,map[k],selected,isolate))
	return view


# Eight neighbours keep diagonally drawn outlines together. Only shared
# four-neighbour edges vote on destinations. Never classify by distance alone.
static func fragments(plan: Dictionary, label: int) -> Dictionary:
	var map: PackedByteArray = plan.map
	var w: int = plan.image.get_width()
	var seen := PackedByteArray()
	seen.resize(map.size())
	var groups := []
	var total := 0
	for k in map.size():
		if seen[k] or map[k]!=label:
			continue
		var points := PackedInt32Array([k])
		var contacts := {}
		var cursor := 0
		seen[k]=1
		while cursor<points.size():
			var at := points[cursor]
			cursor+=1
			var x := at%w
			for dx in range(-1 if x else 0,2 if x<w-1 else 1):
				for dy in range(-1,2):
					var n: int = at+dx+dy*w
					if n<0 or n>=map.size() or seen[n]:
						continue
					if map[n]==label:
						points.append(n)
						seen[n]=1
					elif map[n] and (dx==0 or dy==0):
						contacts[map[n]]=contacts.get(map[n],0)+1
		total+=1
		if groups.size()<257:
			var destination := 0
			for id in contacts:
				if contacts[id]>=3 and contacts[id]*3>=contacts.values().reduce(func(a,b):return a+b)*2:
					destination=id
			groups.append({"points":points,"to":destination})
	groups.sort_custom(func(a,b):return a.points.size()<b.points.size())
	if total==groups.size() and not groups.is_empty():
		groups.pop_back()
	return {"groups":groups,"total":maxi(0,total-1)}


# Editing an accepted layer is intentionally pairwise. Hidden overlapping
# material in every other layer stays intact, even behind the selected pixel.
static func transfer_plan(rig, source: int, target: int) -> Dictionary:
	if source==target:
		return {"error":"Choose two different layers."}
	var size: Vector2i = rig.pieces.dimensions
	var image := Art.blank(size)
	var map := PackedByteArray()
	map.resize(size.x*size.y)
	for i in [source,target]:
		if i<0:
			continue
		var row: Dictionary=rig.pieces.layers[i]
		if row.locked or not row.group.is_empty() or not row.visible or not rig.state.bindings.get(row.prep_id,{}).get("visible",true) or not row.image or not Rect2i(Vector2i.ZERO,size).encloses(Art.layer_ink_bounds(row)):
			return {"error":"Choose painted, visible, unlocked layers inside the canvas, outside any groups."}
		if row.opacity!=rig.pieces.layers[source].opacity:
			return {"error":"These layers have different opacity. Choose a matching layer or separate the detail first."}
		var area := Art.layer_ink_bounds(row)
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var p := Vector2i(x,y)
				var c := Art.layer_sample(row,p)
				if c.a==0:
					continue
				var k := y*size.x+x
				map[k]=3 if map[k] else (1 if i==source else 2)
				image.set_pixelv(p,c)
	return {"map":map,"before":map.duplicate(),"image":image,"index":source,"target":target,"ids":["from","to"],"labels":{}}


static func apply_transfer(rig, plan: Dictionary, joint: String, name: String) -> String:
	var create: bool=plan.target<0
	if create and rig.pieces.layers.size()+rig.state.get("equipment",[]).size()>=Art.MAX_LAYERS:
		return "All 32 layers are in use. Choose an existing destination."
	var size: Vector2i=rig.pieces.dimensions
	if not Art.memory_available(Art.pixel_bytes(size)*6+rig.pieces.allocated_bytes()*2):
		return "There is too little memory to move these pixels. Try a smaller copy."
	var draft: Art=rig.pieces.copy_for_variation(true)
	if not draft:
		return "There is too little memory to make a safe working copy."
	var from := draft.layers[plan.index]
	var next: Dictionary=rig.state.duplicate(true)
	if create:
		var extra := Art.make_layer(name.strip_edges().left(64),null,true,from.opacity)
		extra.prep_id=Details.new_id()
		if extra.name.is_empty() or rig.joint(joint).is_empty():
			return "Name the new layer and choose its joint."
		next.bindings[extra.prep_id]={"joint":joint,"order":next.bindings.get(from.prep_id,{}).get("order",0),"visible":true}
		draft.layers.insert(plan.index+1,extra)
	var to := draft.layers[plan.index+1 if create else plan.target]
	var images := [Art.blank(size),Art.blank(size)]
	for i in 2:
		var layer: Dictionary=[from,to][i]
		if layer.image:
			images[i].blit_rect(layer.image,Rect2i(Vector2i.ZERO,layer.image.get_size()),layer.offset)
	var changed := 0
	var before: PackedByteArray=plan.before
	var after: PackedByteArray=plan.map
	for k in after.size():
		if before[k]==after[k] or before[k] not in [1,2] or after[k] not in [1,2]:
			continue
		var p:=Vector2i(k%size.x,k/size.x)
		images[before[k]-1].set_pixelv(p,Color.TRANSPARENT)
		images[after[k]-1].set_pixelv(p,plan.image.get_pixelv(p))
		changed+=1
	if changed==0:
		return "Paint over the pixels you want to move. Existing overlaps are protected."
	for i in 2:
		var layer: Dictionary=[from,to][i]
		var area: Rect2i=images[i].get_used_rect()
		if not area.has_area():
			return "This would empty a layer. Leave some pixels or change its joint instead."
		layer.image=images[i].get_region(area)
		layer.offset=area.position
	if draft.allocated_bytes()>Art.LAYER_BYTES_LIMIT or draft.composite().get_data()!=rig.pieces.composite().get_data():
		return "Moving this selection would change the visible drawing or exceed its layer budget. No changes kept."
	next.parts_revision=Details.new_id()
	draft.selected=plan.index+1 if create else plan.target
	rig._change(next,draft)
	return ""


# Pick a connected fabric colour without following a gradual colour ramp
# all the way across a face or limb. Only proposes a mask.
static func touching(plan: Dictionary, start: Vector2i, target: int, tolerance: int) -> int:
	var image: Image=plan.image
	var data:=image.get_data()
	var w:=image.get_width()
	var k:=start.y*w+start.x
	var map: PackedByteArray=plan.map
	var source:=map[k]
	if data[k*4+3]==0 or source==target or (plan.has("target") and source==3):
		return 0
	var todo:=PackedInt32Array([k])
	map[k]=target
	var cursor:=0
	while cursor<todo.size():
		var at:=todo[cursor]
		cursor+=1
		var x:=at%w
		for n: int in [at-w,at+w,at-1 if x else -1,at+1 if x<w-1 else -1]:
			if n<0 or n>=map.size() or map[n]!=source or not data[n*4+3]:
				continue
			var difference:=0
			for c in 3:
				difference=maxi(difference,absi(data[n*4+c]-data[k*4+c]))
			if difference<=tolerance:
				map[n]=target
				todo.append(n)
	return cursor
