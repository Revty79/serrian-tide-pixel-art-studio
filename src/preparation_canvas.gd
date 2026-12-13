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


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and dragging:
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
					var count := ceili(last.distance_to(p))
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
