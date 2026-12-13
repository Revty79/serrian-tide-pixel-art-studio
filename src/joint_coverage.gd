extends RefCounted

# Coverage is a pose-time extension, never a paint operation on the working layers.
const Art = preload("res://src/artwork.gd")
const Render = preload("res://src/animation_render.gd")
const TYPES := {"shoulder":40, "elbow":100, "hand":70, "thigh":45, "knee":100, "foot":65}
const NEXT := {"shoulder":"elbow", "elbow":"hand", "thigh":"knee", "knee":"foot"}
const MAX_RADIUS := 128


static func center(row: Dictionary) -> Vector2:
	return Vector2(row.point[0],row.point[1])


static func painted(layer: Dictionary, at: Vector2) -> bool:
	var p := Vector2i(at.floor()) - Vector2i(layer.offset)
	return layer.image != null and Rect2i(Vector2i.ZERO,layer.image.get_size()).has_point(p) and layer.image.get_pixelv(p).a > 0.15


# Measure a cross-section *inside* the part. Do not extrapolate across a long
# empty interval, or treat a small separate decoration as an entire limb.
static func measure(rig, row: Dictionary, layer: Dictionary) -> Dictionary:
	var base: String = row.id.get_slice(".",0)
	var pivot := center(row)
	var next: Dictionary = rig.joint(NEXT.get(base,"")+row.id.substr(base.length()))
	var parent: Dictionary = rig.joint(row.parent)
	if parent.is_empty():
		return {}
	var vector := pivot-center(parent) if next.is_empty() else center(next)-pivot
	var axis := vector.normalized()
	var normal := axis.orthogonal()
	var limit := mini(MAX_RADIUS,roundi(vector.length()*0.43))
	if limit < 2:
		return {}
	var widths := []
	for fraction in [0.08,0.15,0.23,0.30]:
		var at: Vector2 = pivot + vector*fraction
		if not painted(layer,at):
			continue
		var width := 1
		for sign_value in [-1,1]:
			for d in range(1,limit+1):
				if not painted(layer,at+normal*d*sign_value):
					break
				width+=1
		widths.append(width)
	if widths.is_empty():
		return {}
	widths.sort()
	var radius := clampi(roundi(widths[widths.size()/2]*0.5),1,limit)
	return {"radius":radius,"flex":TYPES[base],"part":layer.prep_id}


static func suggest(rig) -> Dictionary:
	var result := {}
	for layer in rig.pieces.layers:
		var binding: Dictionary = rig.state.bindings.get(layer.prep_id,{})
		var id: String = binding.get("joint","")
		if not TYPES.has(id.get_slice(".",0)) or not layer.visible or not binding.visible or layer.opacity<=0 or not layer.image:
			continue
		var row: Dictionary = rig.joint(id)
		if row.is_empty():
			continue
		var option := measure(rig,row,layer)
		if option.get("radius",0)>result.get(id,{}).get("radius",0):
			result[id]=option
	# A shoe or open hand can be many times wider than the join. Sample
	# the narrower, proximal section at the wrist/ankle as a second bound.
	for id in result:
		if id.get_slice(".",0) not in ["hand","foot","elbow","knee"]:
			continue
		var row: Dictionary=rig.joint(id)
		if not result.has(row.parent):
			continue
		var pivot := center(row)
		var axis := center(rig.joint(row.parent))-pivot
		var normal := axis.normalized().orthogonal()
		for layer in rig.pieces.layers:
			if layer.prep_id!=result[row.parent].part:
				continue
			var widths := []
			for amount in [0.04,0.08,0.12,0.16]:
				var sample: Vector2=pivot+axis*amount
				if not painted(layer,sample):
					continue
				var width := 1
				for direction in [-1,1]:
					for k in range(1,MAX_RADIUS+1):
						if not painted(layer,sample+normal*direction*k):
							break
						width+=1
				widths.append(width)
			if widths.size()>1:
				widths.sort()
				result[id].radius=mini(result[id].radius,ceili(widths[widths.size()/2]*0.51))
	return result


static func clean(raw: Variant, joints: Dictionary, bindings: Dictionary) -> Dictionary:
	var result := {}
	if raw is Dictionary:
		for id in joints:
			var item: Variant = raw.get(id)
			if not item is Dictionary or not TYPES.has(id.get_slice(".",0)):
				continue
			if not item.get("part") is String or bindings.get(item.part,{}).get("joint")!=id:
				continue
			if typeof(item.get("radius")) in [TYPE_FLOAT,TYPE_INT] and typeof(item.get("flex")) in [TYPE_FLOAT,TYPE_INT]:
				result[id]={"part":item.part,"radius":clampi(int(item.radius),0,MAX_RADIUS),"flex":clampi(int(item.flex),0,100)}
	return result


# In rest coordinates, rotate opposite ends of the cut toward the same
# half-angle. The inverse is a radial twist, so it preserves distance to the
# pivot and has no inverted mesh cells. Limit each zone to its half of the bone.
static func zones(rig, pose: Dictionary) -> Dictionary:
	var result := {}
	var settings: Dictionary = rig.state.get("coverage",{})
	for id in settings:
		var angle := deg_to_rad(float(pose.get(id,0)))
		var spec: Dictionary = settings[id]
		if is_zero_approx(angle) or spec.radius<=0:
			continue
		var row: Dictionary = rig.joint(id)
		if row.is_empty() or rig.state.bindings.get(spec.part,{}).get("joint")!=id:
			continue
		var pivot := center(row)
		var parent: Dictionary = rig.joint(row.parent)
		if parent.is_empty():
			continue
		var base: String = id.get_slice(".",0)
		var child: Dictionary = rig.joint(NEXT.get(base,"")+id.substr(base.length()))
		var length := pivot.distance_to(center(parent)) if child.is_empty() else pivot.distance_to(center(child))
		var radius := float(spec.radius)
		var scale: float = angle*spec.flex*0.005
		var dist := minf(radius*1.65,length*0.49)
		var own := {"pivot":pivot,"angle":scale,"reach":dist,"cap":radius,"axis":(center(child)-pivot).normalized() if not child.is_empty() else (pivot-center(parent)).normalized()}
		if not result.has(spec.part):
			result[spec.part]=[]
		result[spec.part].append(own)
		# Do not bend the whole coat when raising a shoulder or thigh.
		if base in ["shoulder","thigh"] or not settings.has(row.parent):
			continue
		var proximal: Dictionary = settings[row.parent]
		if rig.state.bindings.get(proximal.part,{}).get("joint")!=row.parent:
			continue
		if not result.has(proximal.part):
			result[proximal.part]=[]
		result[proximal.part].append({"pivot":pivot,"angle":-scale,"reach":minf(radius*1.65,pivot.distance_to(center(parent))*0.49),"cap":0.0})
	return result


static func bounds(layer: Dictionary, world: Transform2D, regions: Array) -> Rect2i:
	var area := Render.bounds(Art.layer_ink_bounds(layer),world).grow(1)
	for zone in regions:
		var r := ceili(maxf(zone.reach,zone.cap))+1
		area=area.merge(Rect2i(Vector2i((world*zone.pivot).floor())-Vector2i(r,r),Vector2i(2*r+1,2*r+1)))
	return area


static func raster(rig, layer: Dictionary, world: Transform2D, area: Rect2i, regions: Array, smooth: bool) -> Image:
	var out := Art.blank(area.size)
	var source: Image = layer.image
	var box := Rect2i(layer.offset,source.get_size())
	var inverse := world.affine_inverse()
	for y in range(area.position.y,area.end.y):
		var rest := inverse*Vector2(area.position.x+0.5,y+0.5)
		for x in range(area.position.x,area.end.x):
			var sample := rest
			for zone in regions:
				var v: Vector2 = rest-zone.pivot
				if v.length_squared() < zone.reach*zone.reach:
					var weight := 1.0-smoothstep(zone.reach*0.18,zone.reach,v.length())
					sample=zone.pivot+v.rotated(zone.angle*weight)
					break
			var point := Vector2i(sample.floor())
			if box.has_point(point):
				var pixel := source.get_pixelv(point-box.position)
				if smooth:
					pixel=rig._filtered(source,sample-Vector2(box.position)-Vector2(0.5,0.5))
				if pixel.a>0:
					out.set_pixel(x-area.position.x,y-area.position.y,pixel)
			rest+=inverse.x
	return out


# Extend a short cross-section along the limb axis into a rounded overlap.
# Never use another layer's colours (for example, a strap on a coat).
static func extend(layer: Dictionary, world: Transform2D, zone: Dictionary, rendered: Dictionary, visible: Array) -> void:
	var out: Image=rendered.image
	var area:=Art.layer_bounds(rendered)
	var pivot: Vector2 = world*zone.pivot
	var r := int(zone.cap)
	var normal: Vector2 = zone.axis.orthogonal()
	var rotated := world.basis_xform(normal).rotated(-float(zone.angle))
	var strip := PackedColorArray()
	for lateral in range(-r,r+1):
		var color := Color.TRANSPARENT
		for distance in [0.25,0.45,0.68,0.90,1.12,0.0]:
			var p: Vector2 = zone.pivot+normal*lateral+zone.axis*distance*r
			if painted(layer,p):
				color=layer.image.get_pixelv(Vector2i(p.floor())-layer.offset)
				break
		strip.append(color)
	# Carry edge colour out to the contour only when the strip has actual ink.
	var middle := r
	for i in strip.size():
		if strip[i].a>0 and (strip[middle].a==0 or absi(i-r)<absi(middle-r)):
			middle=i
	if strip[middle].a==0:
		return
	for i in range(middle+1,strip.size()):
		if strip[i].a==0:
			strip[i]=strip[i-1]
	for i in range(middle-1,-1,-1):
		if strip[i].a==0:
			strip[i]=strip[i+1]
	var corner := Vector2i(pivot.floor())-Vector2i(r,r)
	var box := Rect2i(corner,Vector2i(2*r+1,2*r+1)).intersection(area)
	if not box.has_area():
		return
	# Fill only exposed space. Keep an underlying collar, glove or other
	# painted surface intact, even when the turning limb is in front of it.
	var occupied := Art.blank(box.size)
	for other in visible:
		if other.visible and other.image and other.opacity>0 and other.image!=out:
			var overlap := Art.layer_bounds(other).intersection(box)
			if overlap.has_area():
				occupied.blend_rect(other.image,Rect2i(overlap.position-other.offset,overlap.size),overlap.position-box.position)
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var d := Vector2(x+0.5,y+0.5)-pivot
			var dst := Vector2i(x,y)-area.position
			if d.length_squared()<=r*r and out.get_pixelv(dst).a==0 and occupied.get_pixel(x-box.position.x,y-box.position.y).a==0:
				out.set_pixelv(dst,strip[clampi(roundi(d.dot(rotated))+r,0,r*2)])
