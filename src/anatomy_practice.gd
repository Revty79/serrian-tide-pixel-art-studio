extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Paint = preload("res://src/demo_art.gd")
const INK := "#293641"
const TEAL := "#447777"
const CLOTH_LIGHT := "#73a39a"
const CLOTH_DARK := "#305657"
const LEATHER := "#6e4e3d"
const BRASS := "#dca964"
const STEEL := "#647987"
const SKIN := "#cf9875"
const SKIN_SHADOW := "#a16c58"


static func courier() -> Artwork:
	var drawing := Artwork.new(Vector2i(100, 124))
	drawing.title = "Practice courier"
	drawing.layers.clear()
	for side in [-1, 1]:
		var label := "Left " if side == 1 else "Right "
		_piece(drawing, label + "foot", Vector2i(36 + side * 9 - 2, 97), Vector2i(14, 13),
			[0,4, 5,2, 12,3, 13,9, 12,11, 1,11, 0,9], LEATHER,
			[[2,6, 11,5, 11,8, 2,8], [2,10, 12,10, 12,11, 2,11]], [BRASS, INK])
		_piece(drawing, label + "lower leg", Vector2i(36 + side * 9 - 1, 78), Vector2i(12, 23),
			[1,0, 10,0, 10,9, 8,17, 9,21, 1,22, 0,16], CLOTH_DARK,
			[[2,3, 5,2, 5,11, 3,17, 2,17], [1,18, 9,17, 8,21, 2,21]], [TEAL, LEATHER])
		_piece(drawing, label + "upper leg", Vector2i(36 + side * 9 - 2, 56), Vector2i(15, 27),
			[1,2, 12,0, 14,7, 12,19, 11,25, 1,25, 0,17], TEAL,
			[[2,5, 6,4, 7,10, 6,19, 3,21], [2,20, 12,18, 11,24, 1,24]], [CLOTH_LIGHT, CLOTH_DARK])
	_piece(drawing, "Lower torso", Vector2i(36, 46), Vector2i(26, 17),
		[4,0, 21,0, 25,8, 24,15, 17,16, 8,15, 0,16, 1,9], TEAL,
		[[3,6, 22,6, 23,9, 2,10], [10,6, 15,6, 15,10, 10,10], [17,10, 23,10, 22,15, 17,14]], [LEATHER, BRASS, CLOTH_DARK])
	_piece(drawing, "Upper torso", Vector2i(32, 27), Vector2i(35, 26),
		[6,2, 26,0, 32,5, 33,13, 28,24, 7,25, 2,18, 0,8], TEAL,
		[[5,6, 15,1, 21,3, 10,9, 7,18, 4,14], [29,4, 32,11, 27,23, 19,24, 22,15], [12,3, 19,2, 25,8, 20,12, 12,7], [10,8, 14,10, 13,25, 11,25]],
		[CLOTH_LIGHT, CLOTH_DARK, LEATHER, BRASS])
	for side in [-1, 1]:
		var label := "Left " if side == 1 else "Right "
		var x := 26 if side < 0 else 62
		_piece(drawing, label + "upper arm", Vector2i(x, 29), Vector2i(13, 20),
			[3,0, 9,1, 12,6, 10,16, 8,19, 1,18, 0,9], TEAL,
			[[2,4, 7,2, 7,7, 4,14, 2,15], [1,15, 8,16, 10,15, 8,18, 2,18]], [CLOTH_LIGHT, CLOTH_DARK])
		_piece(drawing, label + "forearm", Vector2i(x + side * 2, 45), Vector2i(12, 18),
			[1,1, 8,0, 11,4, 9,11, 9,16, 2,17, 0,12], TEAL,
			[[2,2, 5,2, 4,9, 2,12], [1,12, 9,11, 8,16, 2,16]], [CLOTH_LIGHT, CLOTH_DARK])
		_piece(drawing, label + "hand", Vector2i(x + side * 2 + 1, 59), Vector2i(11, 12),
			[2,0, 8,1, 9,4, 10,8, 8,10, 4,11, 0,8, 0,4], SKIN,
			[[0,5, 3,4, 3,8, 5,9, 4,10, 1,8]], [SKIN_SHADOW])
	_piece(drawing, "Neck", Vector2i(44, 23), Vector2i(13, 11),
		[2,1, 9,0, 10,7, 12,9, 1,10, 0,8], SKIN,
		[[1,5, 9,4, 8,8, 3,9]], [SKIN_SHADOW])
	var face := _piece(drawing, "Head", Vector2i(36, 5), Vector2i(29, 24),
		[4,4, 10,1, 21,2, 26,6, 25,14, 23,18, 19,22, 11,23, 5,20, 4,15, 1,14, 1,9], SKIN,
		[[1,8, 6,3, 19,1, 25,5, 26,9, 21,8, 18,6, 12,9, 6,9, 6,14, 2,13], [22,10, 25,9, 24,15, 20,20, 12,22, 10,18, 18,18]],
		[LEATHER, SKIN_SHADOW])
	Paint.bar(face, 8, 11, 3, 2, INK)
	Paint.bar(face, 18, 11, 3, 2, INK)
	Paint.dot(face, 8, 11, "#eee1c8")
	Paint.dot(face, 18, 11, "#eee1c8")
	Paint.bar(face, 12, 17, 5, 1, "#7b574d")
	_piece(drawing, "Hair", Vector2i(35, 3), Vector2i(30, 18),
		[1,11, 3,5, 10,1, 22,2, 28,6, 29,12, 24,11, 21,8, 18,10, 13,9, 9,13, 4,12, 3,16, 1,15], LEATHER,
		[[5,6, 12,3, 20,4, 21,6, 15,6, 9,9, 5,10], [21,4, 26,6, 27,9, 24,8]], ["#ac7a51", "#875c43"])
	_piece(drawing, "Left wristband", Vector2i(64, 59), Vector2i(12, 6),
		[0,1, 10,0, 11,4, 1,5], LEATHER, [[2,1, 9,1, 9,3, 2,4]], [BRASS])
	return drawing


static func _piece(drawing: Artwork, label: String, position: Vector2i, extent: Vector2i,
		contour: Array, shade: String, shapes: Array, colors: Array) -> Image:
	var picture := Artwork.blank(extent)
	Paint.poly(picture, contour, shade)
	for index in shapes.size():
		Paint.poly(picture, shapes[index], colors[index])
	var source := picture.duplicate()
	for y in extent.y:
		for x in extent.x:
			if source.get_pixel(x, y).a == 0.0:
				continue
			if x == 0 or y == 0 or x + 1 == extent.x or y + 1 == extent.y or source.get_pixel(x - 1, y).a == 0.0 or source.get_pixel(x + 1, y).a == 0.0 or source.get_pixel(x, y - 1).a == 0.0 or source.get_pixel(x, y + 1).a == 0.0:
				picture.set_pixel(x, y, Color(INK))
	drawing.layers.append(Artwork.make_layer(label, picture, true, 1.0, false, position))
	return picture
