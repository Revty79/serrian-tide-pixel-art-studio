extends "res://src/gallery_preview.gd"

signal stroke(pixel: Vector2i, first: bool, erase: bool)
signal stroke_finished
var drawing := false
var points := {}
var suggested := {}
var active := ""
var links := {}
var dragging := false
var last := Vector2i.ZERO
var radius := -1
var ring := -1
var ring_center := Vector2.ZERO
var focus_box := Rect2i()
var hover := Vector2(-1,-1)


func _ready() -> void:
	super._ready()
	mouse_exited.connect(func(): hover=Vector2(-1,-1); queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover=event.position
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index in [4,5] and drawn.has_area():
		var before := zoom
		zoom=clampf(zoom*(1.25 if event.button_index==4 else 0.8),0.1,64)
		pan+=(event.position-drawn.get_center())*(1.0-zoom/before)
		accept_event()
		queue_redraw()
		return
	if event is InputEventMouseButton and not event.pressed and dragging and event.button_index in [1,2]:
		dragging=false
		stroke_finished.emit()
		accept_event()
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		pan += event.relative
		queue_redraw()
		return
	if drawing and image and drawn.has_area():
		var first: bool = event is InputEventMouseButton and event.pressed and event.button_index in [1,2]
		if first or (dragging and event is InputEventMouseMotion):
			if drawn.has_point(event.position):
				var p := Vector2i((event.position-drawn.position)*texture.get_size()/drawn.size)
				var erase: bool = (event.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0
				if first:
					dragging=true
					stroke.emit(p,true,erase)
				else:
					var count := ceili(last.distance_to(p)/maxf(1.0,radius*0.4))
					for n in range(1,count+1):
						stroke.emit(Vector2i(Vector2(last).lerp(Vector2(p),float(n)/count).round()),false,erase)
				last=p
			accept_event()
			return
	super._gui_input(event)


func _display(p: Vector2) -> Vector2:
	return drawn.position+(p+Vector2(0.5,0.5))*drawn.size/texture.get_size()


func _draw() -> void:
	super._draw()
	if not texture:
		return
	var ratio := drawn.size/texture.get_size()
	if radius>=0 and drawing and drawn.has_point(hover):
		var pixel := ((hover-drawn.position)/ratio).floor()
		var at := _display(pixel)
		var r := maxf(2.5,(radius+0.5)*ratio.x)
		draw_arc(at,r,0,TAU,64,Color.BLACK,3.4)
		draw_arc(at,r,0,TAU,64,Color.WHITE,1.5)
	if ring>0:
		draw_arc(drawn.position+ring_center*ratio,ring*ratio.x,0,TAU,64,Color("#69efd4"),1.5)
	if focus_box.has_area():
		draw_rect(Rect2(drawn.position+Vector2(focus_box.position)*ratio,Vector2(focus_box.size)*ratio).grow(4),Color("#f9698d"),false,2)
	for id in points:
		if points.has(links.get(id,"")):
			draw_line(_display(points[id]),_display(points[links[id]]),Color("#f1ece580"),1.6)
	for id in points:
		var at := _display(points[id])
		var color := Color("#56e7cc") if suggested.has(id) else Color("#fac184")
		draw_circle(at,5,Color("#131c2a"))
		draw_circle(at,3.4,color)
		if id==active:
			draw_arc(at,9,0,TAU,20,Color.WHITE,2.0)
