extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const LANDSCAPE := Vector2i(96, 64)
const FIGURE_SCALE := 4
const FIGURE := Vector2i(100, 160) * FIGURE_SCALE
const HEAD_PREVIEW := Rect2i(Vector2i(36, 4) * FIGURE_SCALE, Vector2i(25, 39) * FIGURE_SCALE)
const OUTFIT_PREVIEW := Rect2i(Vector2i(19, 25) * FIGURE_SCALE, Vector2i(59, 95) * FIGURE_SCALE)
const BUILD_PREVIEW := Rect2i(Vector2i(21, 40) * FIGURE_SCALE, Vector2i(55, 50) * FIGURE_SCALE)
const SCOUT_IMAGE := "res://assets/character/trail-scout.png"
const SCOUT_CROP := Rect2i(32, 0, 960, 1536)
const SKIN := ["#c88d65", "#ac7753", "#92604c", "#674433"]
const HAIR := ["#45302b", "#8a5135", "#dab47d", "#b5adc7"]
const CLOTH := ["#39595a", "#98535d", "#68724f", "#75628c"]
const HAIRSTYLES := ["Cropped", "Swept", "Long braid"]
const OUTFITS := ["Trail coat", "Travel tunic", "Long mantle"]
const ARMORS := ["None", "Leather", "Steel"]
const WEAPONS := ["None", "Longsword", "Staff"]
const SHIELDS := ["None", "Round shield", "Kite shield"]
const ACCESSORIES := ["None", "Scarf", "Belt pouch"]
const FACES := ["Clean-shaven", "Short beard", "Freckles"]
const BUILDS := ["Lean arms", "Broad arms"]



static func landscape() -> Artwork:
	var doc := Artwork.new(LANDSCAPE)
	doc.title = "Moonrise at Alder Reach"
	var sky := Artwork.blank(LANDSCAPE)
	var bands := ["#34304e", "#403653", "#51405e", "#674d69", "#835a73", "#a1697d", "#bb7b88", "#ce8c91", "#dfa491"]
	for index in range(bands.size()):
		bar(sky, 0, index * 5, 96, 5, bands[index])
	for index in range(85):
		var x := (index * 43 + 11) % 96
		var y := (index * 13 + index * index) % 42
		var width := 1 + index % 5
		bar(sky, x, y, width, 1, bands[mini(y / 5 + 1, bands.size() - 1)])
	for star in [Vector2i(12, 6), Vector2i(32, 10), Vector2i(54, 4), Vector2i(76, 14), Vector2i(84, 7), Vector2i(90, 17), Vector2i(23, 16)]:
		dot(sky, star.x, star.y, "#c8a0a3")
	for dy in range(-8, 9):
		for dx in range(-8, 9):
			if dx * dx + dy * dy <= 68:
				dot(sky, 68 + dx, 21 + dy, "#fbd0ab" if dy < 4 else "#f1b69d")
	bar(sky, 70, 16, 3, 1, "#f4ba9b")
	bar(sky, 73, 17, 2, 1, "#f4ba9b")
	bar(sky, 61, 23, 3, 1, "#f5bc9d")
	bar(sky, 64, 24, 2, 1, "#f5bc9d")
	var ridges := Artwork.blank(LANDSCAPE)
	poly(ridges, [0,33, 11,25, 15,25, 23,30, 32,20, 35,18, 38,19, 55,34, 64,39, 74,34, 80,31, 83,31, 96,38, 96,47, 0,47], "#78627e")
	poly(ridges, [27,26, 35,18, 38,19, 45,25, 40,24, 37,22, 36,24, 34,22], "#bc909c")
	poly(ridges, [0,40, 9,34, 15,33, 20,35, 28,38, 43,31, 48,30, 54,32, 64,41, 80,42, 88,38, 96,37, 96,48, 0,51], "#565475")
	poly(ridges, [0,43, 15,38, 25,40, 38,43, 48,38, 53,38, 58,42, 68,46, 87,44, 96,40, 96,50, 0,53], "#3f4869")
	for foot in [Vector2i(4, 46), Vector2i(9, 44), Vector2i(13, 43), Vector2i(19, 44), Vector2i(24, 46), Vector2i(43, 45), Vector2i(48, 44), Vector2i(53, 45), Vector2i(89, 46), Vector2i(94, 44)]:
		tree(ridges, foot.x, foot.y, 4 + foot.x % 4, "#35405d", "#414d69")
	var water := Artwork.blank(LANDSCAPE)
	poly(water, [0,51, 19,48, 33,49, 47,47, 61,48, 79,47, 96,49, 96,64, 0,64], "#434763")
	bar(water, 7, 53, 89, 11, "#393e59")
	bar(water, 6, 59, 90, 5, "#30364e")
	for index in range(54):
		var y := 49 + (index * 7 + index * index) % 15
		var x := (index * 29 + 3) % 96
		bar(water, x, y, 1 + index % 12, 1, ["#52516d", "#656081", "#77718b", "#514e6b"][index % 4])
	for glint in [Vector3i(62, 48, 12), Vector3i(66, 50, 10), Vector3i(58, 52, 16), Vector3i(68, 54, 13), Vector3i(56, 56, 14), Vector3i(66, 58, 17), Vector3i(55, 61, 13)]:
		bar(water, glint.x, glint.y, glint.z, 1, "#a67785" if glint.y > 54 else "#c58c92")
	var shore := Artwork.blank(LANDSCAPE)
	poly(shore, [0,46, 9,47, 15,49, 26,49, 31,51, 39,51, 40,54, 32,56, 25,60, 19,64, 0,64], "#23273e")
	poly(shore, [0,46, 15,49, 27,49, 35,52, 27,54, 11,52, 0,56], "#323953")
	poly(shore, [0,53, 11,52, 17,54, 22,53, 27,54, 20,58, 12,61, 0,62], "#292e48")
	for foot in [Vector3i(2, 57, 19), Vector3i(9, 56, 15), Vector3i(14, 55, 11), Vector3i(20, 53, 8), Vector3i(29, 54, 8), Vector3i(35, 54, 6), Vector3i(86, 64, 6), Vector3i(94, 65, 10)]:
		tree(shore, foot.x, foot.y, foot.z, "#20263d", "#3c4662")
	var tower := Artwork.blank(LANDSCAPE)
	poly(tower, [17,49, 19,47, 21,46, 27,46, 30,49, 30,51, 17,51], "#25273b")
	bar(tower, 21, 34, 7, 16, "#5a4b60")
	bar(tower, 22, 34, 2, 15, "#8c6977")
	bar(tower, 27, 34, 2, 15, "#353047")
	poly(tower, [19,36, 20,33, 24,31, 26,31, 30,35, 30,36], "#332e49")
	bar(tower, 22, 34, 2, 1, "#996f81")
	bar(tower, 24, 30, 1, 2, "#cc9a9c")
	bar(tower, 24, 38, 2, 4, "#372d42")
	bar(tower, 24, 39, 1, 2, "#f6c986")
	bar(tower, 25, 46, 2, 4, "#2d2b3d")
	bar(tower, 26, 46, 1, 2, "#dba57a")
	bar(tower, 21, 44, 3, 1, "#6e566a")
	doc.layers = [
		Artwork.make_layer("Moonlit sky", sky), Artwork.make_layer("Mountain ridges", ridges),
		Artwork.make_layer("Water and reflections", water), Artwork.make_layer("Pine shore", shore),
		Artwork.make_layer("Alder watchtower", tower),
	]
	doc.selected = 4
	doc.mark_clean()
	return doc


static func timeline_frames() -> Array[Image]:
	var frames: Array[Image] = []
	for frame in range(3):
		var image := Artwork.blank(Vector2i(24, 20))
		poly(image, [0,16, 7,17, 12,16, 17,18, 24,17, 24,20, 0,20], "#34334e")
		bar(image, 9, 16, 7, 1, "#694d56")
		bar(image, 8, 17, 4, 1, "#9d6c62")
		bar(image, 12, 16, 5, 1, "#bd7e68")
		poly(image, [9,16, 7,13, 8,10, 10,11, 12,4 + frame * 2, 14,9, 16,8 - frame, 17,12, 16,15, 14,16], "#bd675e")
		poly(image, [11,16, 9,14, 12,10, 13,7 + frame, 14,12, 16,11, 15,15, 14,16], "#f0a26f")
		poly(image, [11,16, 12,13, 13,11, 14,14, 15,15, 14,16], "#f9d899")
		dot(image, 9 + frame * 2, 3 + frame, "#e79472")
		dot(image, 17, 4 + frame, "#f2b981")
		frames.append(image)
	return frames


static func character(options: Dictionary) -> Dictionary:
	var _scout := _prepare_scout()
	var _skin_pixels: Array[Vector2i] = _scout.skin
	var _hair_pixels: Array[Vector2i] = _scout.hair
	var _cloth_pixels: Array[Vector2i] = _scout.cloth
	var body: Image = _scout.Body.duplicate()
	var hair: Image = _scout.Hair.duplicate()
	var clothing: Image = _scout.Clothing.duplicate()
	var armor := Artwork.blank(FIGURE)
	var weapon := Artwork.blank(FIGURE)
	var shield := Artwork.blank(FIGURE)
	var accessory := Artwork.blank(FIGURE)
	var complexion := Color(SKIN[options.skin])
	var hair_color := Color(HAIR[options.hair])
	var cloth := Color(CLOTH[options.cloth])
	if options.skin != 0:
		_tint(body, _skin_pixels, complexion, 0.42)
	if options.hair != 0:
		_tint(hair, _hair_pixels, hair_color, 0.13)
	if options.cloth != 0:
		_tint(clothing, _cloth_pixels, cloth, 0.22)
	_style_face(body, options.get("face", 0), complexion, hair_color)
	_style_hair(hair, options.hairstyle, hair_color)
	if options.get("build", 0) == 1:
		_widen_forearms(body)
	clothing = _outfit(clothing, options.outfit, cloth)
	_draw_armor(armor, options.armor)
	_draw_weapon(weapon, options.weapon)
	_draw_shield(shield, options.get("shield", 0))
	_draw_accessory(accessory, options.get("accessory", 0))
	return {"Body": body, "Clothing": clothing, "Armor": armor, "Hair": hair, "Weapon": weapon, "Shield": shield, "Accessory": accessory}


static func _prepare_scout() -> Dictionary:
	if Engine.has_meta("studio_scout"):
		return Engine.get_meta("studio_scout")
	var _hair_pixels: Array[Vector2i] = []
	var _skin_pixels: Array[Vector2i] = []
	var _cloth_pixels: Array[Vector2i] = []
	var _scout :=  {"Body": Artwork.blank(FIGURE), "Hair": Artwork.blank(FIGURE), "Clothing": Artwork.blank(FIGURE)}
	_scout.merge({"hair": _hair_pixels, "skin": _skin_pixels, "cloth": _cloth_pixels})
	var source := Image.new()
	var bytes := FileAccess.get_file_as_bytes(SCOUT_IMAGE)
	if bytes.is_empty() or source.load_png_from_buffer(bytes) != OK:
		var imported := load(SCOUT_IMAGE) as Texture2D
		if imported:
			source = imported.get_image()
	if not Rect2i(Vector2i.ZERO, source.get_size()).encloses(SCOUT_CROP):
		push_error("Could not load the temporary scout artwork.")
		return _scout
	source = source.get_region(SCOUT_CROP)
	source.resize(FIGURE.x, FIGURE.y, Image.INTERPOLATE_NEAREST)
	# Color and silhouette masks are measured against the scout cutout.
	var hairline := PackedVector2Array([
		Vector2(38, 5), Vector2(58, 4), Vector2(60, 13), Vector2(57, 17),
		Vector2(55, 12), Vector2(51, 13), Vector2(48, 15), Vector2(48, 18),
		Vector2(45, 18), Vector2(44, 17), Vector2(43, 20), Vector2(44, 23), Vector2(39, 23),
	])
	var neckline := PackedVector2Array([
		Vector2(43, 12), Vector2(57, 11), Vector2(57, 24), Vector2(53, 26),
		Vector2(56, 36), Vector2(52, 36), Vector2(48, 29), Vector2(44, 26), Vector2(43, 22),
	])
	for y in range(FIGURE.y):
		for x in range(FIGURE.x):
			var point := Vector2i(x, y)
			var sample := source.get_pixelv(point)
			if sample.a == 0.0:
				continue
			var at := (Vector2(point) + Vector2(0.5, 0.5)) / FIGURE_SCALE
			if at.y <= 23.0 and Geometry2D.is_point_in_polygon(at, hairline):
				_scout.Hair.set_pixelv(point, sample)
				_hair_pixels.append(point)
			elif _is_scout_skin(at, neckline):
				_scout.Body.set_pixelv(point, sample)
				if sample.r > sample.g + 0.07 and sample.g > sample.b + 0.03:
					_skin_pixels.append(point)
			else:
				_scout.Clothing.set_pixelv(point, sample)
				if at.y < 94.0 and sample.g > sample.r + 0.014 and sample.b > sample.r + 0.011:
					_cloth_pixels.append(point)
	# Fill the scalp only where fully opaque hair conceals it in the source.
	var scalp := Artwork.blank(FIGURE)
	_figure_poly(scalp, [43,13, 46,10, 53,10, 56,13, 55,18, 51,21, 45,22, 42,19], "#9e6147")
	for y in range(10 * FIGURE_SCALE, 23 * FIGURE_SCALE):
		for x in range(42 * FIGURE_SCALE, 57 * FIGURE_SCALE):
			var point := Vector2i(x, y)
			if _scout.Hair.get_pixelv(point).a == 1.0 and scalp.get_pixelv(point).a > 0.0:
				_scout.Body.set_pixelv(point, scalp.get_pixelv(point))
				_skin_pixels.append(point)
	Engine.set_meta("studio_scout", _scout)
	return _scout


static func _is_scout_skin(at: Vector2, neckline: PackedVector2Array) -> bool:
	if at.y < 37 and Geometry2D.is_point_in_polygon(at, neckline):
		return true
	if at.y >= 88:
		return false
	# The edges tilt with the rolled cuffs and keep fabric on its own layer.
	if at.x <= 33.0 and at.y > 57.0 + (at.x - 24.0) * 0.36:
		return true
	return at.x >= 62.0 and at.y > 61.5 - (at.x - 62.0) * 0.39


static func _tint(image: Image, points: Array[Vector2i], tint: Color, midtone: float) -> void:
	for point in points:
		var original := image.get_pixelv(point)
		var fraction := original.get_luminance() / midtone
		var color := tint.darkened(0.86).lerp(tint, clampf(fraction, 0.0, 1.0))
		color = color.lerp(tint.lightened(0.61), clampf((fraction - 1.0) * 0.70, 0.0, 1.0))
		image.set_pixelv(point, color)


static func _style_face(body: Image, face: int, complexion: Color, hair_color: Color) -> void:
	if face == 1:
		var shade := hair_color.darkened(0.33).to_html()
		var lit := hair_color.darkened(0.08).to_html()
		_figure_poly(body, [45,19, 48,21, 50,22, 54,21, 55,20, 55,23, 53,25, 50,25, 46,22], shade)
		_figure_bar(body, 49, 23, 4, 1, lit)
		_figure_dot(body, 53, 24, lit)
	elif face == 2:
		for point in [Vector2i(49, 17), Vector2i(50, 18), Vector2i(51, 17), Vector2i(53, 18), Vector2i(54, 17)]:
			_figure_dot(body, point.x, point.y, complexion.darkened(0.38).to_html())


static func _style_hair(hair: Image, hairstyle: int, color: Color) -> void:
	var shadow := color.darkened(0.57).to_html()
	var mid := color.to_html()
	var highlight := color.lightened(0.27).to_html()
	if hairstyle == 0:
		hair.fill(Color(0, 0, 0, 0))
		_figure_poly(hair, [41,12, 43,9, 49,8, 54,9, 57,11, 57,15, 54,13, 49,13, 46,16, 44,20, 42,19], shadow)
		_figure_poly(hair, [42,13, 44,10, 49,9, 54,10, 56,12, 53,12, 50,11, 46,13, 44,16], mid)
		_figure_bar(hair, 44, 10, 4, 1, highlight)
		_figure_bar(hair, 50, 9, 3, 1, highlight)
	elif hairstyle == 2:
		_figure_poly(hair, [43,17, 46,17, 45,24, 44,29, 46,35, 45,41, 41,43, 39,41, 41,35, 40,29, 41,23], shadow)
		_figure_poly(hair, [43,19, 45,20, 44,27, 43,32, 45,37, 43,41, 41,41, 43,36, 41,30, 42,25], mid)
		for y in [22, 26, 30, 34, 38]:
			_figure_bar(hair, 42, y, 2, 1, highlight)
		_figure_bar(hair, 41, 40, 4, 1, "#c49a68")


static func _widen_forearms(body: Image) -> void:
	var before := body.duplicate() as Image
	for y in range(59 * FIGURE_SCALE, 78 * FIGURE_SCALE):
		for x in range(23 * FIGURE_SCALE, 75 * FIGURE_SCALE):
			var sample := before.get_pixel(x, y)
			if sample.a == 0.0:
				continue
			var adjacent := x - FIGURE_SCALE if x < 45 * FIGURE_SCALE else x + FIGURE_SCALE
			if before.get_pixel(adjacent, y).a == 0.0:
				body.set_pixel(adjacent, y, sample.darkened(0.2))


static func _outfit(clothing: Image, selection: int, color: Color) -> Image:
	if selection == 1:
		# Close the coat tails with two dark folded trouser panels.
		_figure_poly(clothing, [32,78, 40,77, 46,78, 43,85, 35,97, 32,94], "#252127")
		_figure_poly(clothing, [34,82, 39,80, 44,81, 40,87, 35,94, 34,88], "#383238")
		_figure_poly(clothing, [57,77, 63,79, 65,87, 63,92, 60,89], "#252127")
		_figure_poly(clothing, [58,80, 62,82, 63,87, 61,88, 60,85], "#3d373b")
		_figure_poly(clothing, [31,76, 42,74, 50,71, 56,76, 64,77, 65,81, 56,80, 50,76, 44,78, 31,80], color.darkened(0.50).to_html())
		_figure_bar(clothing, 37, 77, 5, 1, "#9b805e")
		_figure_bar(clothing, 55, 78, 7, 1, "#9b805e")
	elif selection == 2:
		var mantle := Artwork.blank(FIGURE)
		_figure_poly(mantle, [39,30, 45,27, 52,30, 63,32, 69,38, 72,69, 70,94, 74,115, 66,118, 58,111, 52,115, 40,119, 19,115, 25,95, 27,70, 28,41], "#191726")
		_figure_poly(mantle, [39,32, 61,34, 65,43, 68,72, 65,92, 71,112, 65,115, 59,108, 51,113, 40,116, 23,113, 29,92, 29,63, 31,43], color.darkened(0.64).to_html())
		_figure_poly(mantle, [33,42, 39,39, 35,60, 32,91, 31,107, 25,112, 29,90, 29,61], color.darkened(0.29).to_html())
		_figure_poly(mantle, [62,41, 66,53, 66,79, 64,95, 69,111, 65,112, 60,96, 63,75], color.darkened(0.81).to_html())
		mantle.blend_rect(clothing, Rect2i(Vector2i.ZERO, FIGURE), Vector2i.ZERO)
		return mantle
	return clothing


static func _draw_armor(image: Image, selection: int) -> void:
	if selection == 0:
		return
	if selection == 1:
		_figure_poly(image, [34,32, 43,30, 48,34, 48,40, 44,44, 37,45, 31,41, 30,36], "#231b20")
		_figure_poly(image, [34,34, 42,32, 46,35, 46,39, 43,42, 37,43, 32,40, 32,36], "#654334")
		_figure_poly(image, [33,35, 41,32, 45,34, 41,38, 35,40, 32,38], "#a77555")
		_figure_poly(image, [44,36, 49,39, 49,44, 53,49, 60,54, 58,58, 52,55, 48,52, 41,46, 41,41], "#261b20")
		_figure_poly(image, [44,38, 47,41, 46,44, 50,49, 58,54, 57,56, 51,53, 46,48, 43,44], "#916446")
		for point in [Vector2i(34, 37), Vector2i(38, 35), Vector2i(42, 34), Vector2i(45, 42), Vector2i(54, 52)]:
			_figure_dot(image, point.x, point.y, "#d3a779")
		return
	_figure_poly(image, [31,34, 37,30, 43,30, 47,35, 49,38, 54,36, 58,33, 63,35, 65,40, 62,43, 62,49, 60,57, 55,61, 45,61, 39,57, 37,48, 34,46, 29,44, 29,39], "#22232d")
	_figure_poly(image, [31,34, 37,31, 43,32, 45,36, 42,40, 35,43, 30,41, 30,38], "#8a9aab")
	_figure_poly(image, [31,35, 37,32, 41,33, 39,35, 32,38], "#c6c9c8")
	_figure_poly(image, [42,38, 47,38, 50,41, 58,36, 62,37, 63,40, 60,43, 60,49, 58,56, 54,59, 46,59, 40,56, 39,49, 38,44], "#536679")
	_figure_poly(image, [42,39, 47,39, 50,42, 58,37, 60,38, 59,42, 55,47, 51,50, 47,51, 41,48, 40,43], "#8e9fac")
	_figure_poly(image, [41,43, 43,40, 47,40, 51,43, 47,45, 42,46], "#ccd1cc")
	_figure_poly(image, [55,45, 59,42, 58,51, 56,55, 52,57, 47,57, 46,54, 51,52], "#63798b")
	_figure_poly(image, [40,49, 46,51, 52,50, 60,46, 59,48, 51,52, 43,53, 40,52], "#3f4f61")
	_figure_poly(image, [42,55, 47,56, 52,55, 58,52, 57,54, 52,58, 47,59, 42,57], "#a3a9a7")
	_figure_bar(image, 49, 43, 3, 1, "#d6ac6b")
	_figure_dot(image, 50, 44, "#eed092")
	for point in [Vector2i(33, 39), Vector2i(36, 37), Vector2i(43, 47), Vector2i(56, 53)]:
		_figure_dot(image, point.x, point.y, "#d4c19a")


static func _draw_weapon(image: Image, selection: int) -> void:
	if selection == 1:
		_figure_poly(image, [68,75, 71,74, 74,77, 73,80, 78,84, 77,87, 74,87, 87,116, 88,125, 82,121, 70,88, 66,85, 66,82, 69,81, 68,78], "#25232c")
		_figure_poly(image, [73,86, 76,86, 86,116, 87,123, 83,120, 71,88], "#adbdc3")
		_figure_poly(image, [74,87, 76,88, 86,120, 86,122, 83,118], "#ebdfcb")
		_figure_poly(image, [73,90, 83,117, 86,122, 84,119, 73,96, 72,90], "#687d91")
		_figure_poly(image, [67,83, 70,81, 76,83, 78,85, 76,86, 70,84, 67,85], "#a98158")
		_figure_bar(image, 70, 76, 2, 4, "#6a493c")
		_figure_dot(image, 70, 76, "#e8c38c")
	elif selection == 2:
		_figure_poly(image, [72,75, 72,58, 74,47, 73,37, 75,30, 82,26, 88,30, 91,39, 88,47, 82,49, 79,54, 78,65, 77,96, 76,118, 74,149, 71,149, 71,120, 72,95], "#281e25")
		_figure_poly(image, [74,81, 74,58, 77,48, 76,42, 80,44, 85,43, 88,37, 88,43, 84,47, 79,50, 76,58, 76,84, 75,118, 73,148, 72,148, 73,118], "#8d6148")
		_figure_poly(image, [76,30, 82,26, 88,30, 90,38, 86,44, 81,45, 77,41, 74,37], "#366066")
		_figure_poly(image, [77,31, 82,28, 85,33, 84,40, 80,42, 76,37], "#79a6a1")
		_figure_poly(image, [78,32, 81,30, 83,33, 82,38, 78,36], "#d3d9b9")
		_figure_bar(image, 73, 75, 4, 2, "#b49068")
		_figure_bar(image, 73, 78, 3, 1, "#d4aa79")


static func _draw_shield(image: Image, selection: int) -> void:
	if selection == 1:
		_figure_poly(image, [9,72, 16,66, 27,64, 36,70, 41,80, 40,91, 34,101, 24,105, 14,103, 7,95, 5,84], "#28252f")
		_figure_poly(image, [10,73, 17,67, 26,66, 35,71, 39,80, 38,91, 33,100, 24,103, 15,101, 8,94, 7,84], "#a08369")
		_figure_poly(image, [12,74, 18,70, 26,68, 34,73, 37,81, 36,90, 31,98, 23,101, 15,98, 10,93, 9,85], "#4a5f61")
		_figure_poly(image, [12,74, 18,70, 26,69, 29,71, 23,77, 18,89, 14,95, 10,91, 10,84], "#637e7c")
		_figure_poly(image, [16,76, 17,76, 15,93, 14,94], "#445755")
		_figure_poly(image, [27,73, 28,73, 26,98, 25,99], "#354748")
		_figure_poly(image, [19,80, 24,78, 29,80, 31,84, 29,90, 24,93, 19,90, 17,85], "#564b43")
		_figure_poly(image, [20,81, 24,79, 29,82, 28,88, 24,91, 20,88, 18,85], "#acac91")
		_figure_bar(image, 21, 81, 4, 2, "#e2d9b7")
		for point in [Vector2i(12, 74), Vector2i(23, 68), Vector2i(35, 77), Vector2i(35, 94), Vector2i(20, 101), Vector2i(9, 90)]:
			_figure_dot(image, point.x, point.y, "#d3b98b")
	elif selection == 2:
		_figure_poly(image, [7,69, 21,65, 36,69, 38,81, 35,93, 30,104, 23,113, 16,106, 9,94, 5,81], "#27232f")
		_figure_poly(image, [8,70, 21,67, 35,70, 36,81, 33,92, 29,103, 23,111, 17,105, 10,93, 7,81], "#ad8b68")
		_figure_poly(image, [10,72, 21,69, 33,72, 34,81, 31,92, 27,102, 23,108, 19,104, 12,92, 9,81], "#74465c")
		_figure_poly(image, [10,72, 21,69, 24,71, 21,86, 22,106, 18,102, 12,91, 9,80], "#936178")
		_figure_poly(image, [22,73, 24,81, 30,83, 24,86, 23,95, 21,87, 15,85, 21,82], "#dfc998")
		_figure_bar(image, 14, 72, 4, 1, "#e0b981")
		_figure_dot(image, 32, 74, "#dec096")


static func _draw_accessory(image: Image, selection: int) -> void:
	if selection == 1:
		_figure_poly(image, [44,25, 49,26, 53,26, 56,24, 58,28, 56,32, 53,33, 56,40, 53,47, 49,44, 50,37, 48,32, 44,30], "#422b40")
		_figure_poly(image, [45,26, 51,28, 56,26, 57,29, 54,31, 51,33, 54,40, 52,45, 50,42, 51,37, 49,31, 44,29], "#a75e73")
		_figure_bar(image, 46, 28, 6, 1, "#d28d95")
		_figure_bar(image, 52, 38, 2, 1, "#d28d95")
	elif selection == 2:
		_figure_poly(image, [34,57, 43,58, 45,62, 44,69, 41,71, 34,70, 32,66, 33,60], "#30212a")
		_figure_poly(image, [34,60, 42,60, 43,63, 42,68, 39,69, 34,68, 33,65], "#855841")
		_figure_poly(image, [34,60, 43,60, 42,64, 35,64, 33,62], "#b18159")
		_figure_bar(image, 38, 63, 2, 2, "#deba83")


static func _figure_poly(image: Image, coordinates: Array, ink: String) -> void:
	var scaled := coordinates.map(func(coordinate: int) -> int: return coordinate * FIGURE_SCALE)
	poly(image, scaled, ink)


static func _figure_bar(image: Image, x: int, y: int, width: int, height: int, ink: String) -> void:
	bar(image, x * FIGURE_SCALE, y * FIGURE_SCALE, width * FIGURE_SCALE, height * FIGURE_SCALE, ink)


static func _figure_dot(image: Image, x: int, y: int, ink: String) -> void:
	_figure_bar(image, x, y, 1, 1, ink)


static func idea_preview(subject: String) -> Image:
	var tile := Artwork.blank(Vector2i(30, 24))
	match subject:
		"Creatures":
			poly(tile, [2,16, 4,11, 9,10, 11,4, 14,8, 18,8, 21,5, 23,11, 29,14, 27,18, 22,18, 19,22, 8,22, 6,18], "#807397")
			poly(tile, [5,14, 12,10, 20,11, 25,14, 21,17, 14,14, 8,18], "#a895b8")
			bar(tile, 20, 12, 2, 1, "#f8c998")
		"Clothing and equipment":
			poly(tile, [8,4, 13,3, 15,6, 17,6, 19,3, 24,5, 26,10, 22,13, 21,20, 10,20, 9,12, 5,10], "#70959a")
			poly(tile, [10,8, 14,8, 16,11, 22,7, 21,15, 18,19, 12,18], "#456976")
			bar(tile, 11, 15, 9, 2, "#d4aa81")
		"Buildings and scenery":
			poly(tile, [3,11, 15,3, 27,11, 24,12, 23,21, 7,21, 6,12], "#9c715e")
			poly(tile, [2,12, 15,3, 27,11, 25,13, 15,7, 4,14], "#b8879c")
			bar(tile, 13, 13, 5, 8, "#423a55")
			bar(tile, 20, 13, 2, 4, "#e8b885")
		"Terrain and tiles":
			poly(tile, [2,9, 15,3, 28,9, 28,15, 15,21, 2,15], "#594a60")
			poly(tile, [2,9, 15,3, 28,9, 15,15], "#80a58c")
			poly(tile, [15,15, 28,9, 28,15, 15,21], "#64698a")
			bar(tile, 14, 7, 4, 1, "#b7bd90")
		"Objects and decorations":
			poly(tile, [10,4, 20,4, 22,9, 25,13, 23,20, 19,22, 11,22, 7,19, 6,13, 8,9], "#9b5d72")
			bar(tile, 9, 4, 12, 3, "#ddb38c")
			bar(tile, 9, 14, 13, 2, "#d29385")
		"Visual effects":
			return timeline_frames()[1]
		"Icons":
			poly(tile, [15,2, 18,8, 26,10, 20,14, 21,21, 15,18, 9,21, 10,14, 4,10, 12,8], "#daa477")
			poly(tile, [15,5, 17,10, 22,11, 15,13, 10,17, 12,12, 8,11, 13,10], "#f5ce98")
		"Create with AI":
			poly(tile, [14,2, 17,9, 24,12, 17,15, 14,22, 11,15, 4,12, 11,9], "#ad91b6")
			poly(tile, [24,2, 25,5, 28,6, 25,7, 24,10, 23,7, 20,6, 23,5], "#d9abaf")
	return tile


static func tree(image: Image, x: int, y: int, height: int, dark: String, lit: String) -> void:
	bar(image, x, y - height, 1, height, dark)
	for tier in range(3):
		var width := maxi(1, height / 5 + tier - 1)
		var top := y - height + tier * height / 4
		poly(image, [x, top, x + width + 1, top + height / 2, x - width, top + height / 2], dark)
		if height >= 8:
			bar(image, x - width + 1, top + height / 2 - 1, width, 1, lit)


static func dot(image: Image, x: int, y: int, ink: String) -> void:
	if Rect2i(Vector2i.ZERO, image.get_size()).has_point(Vector2i(x, y)):
		image.set_pixel(x, y, Color(ink))


static func bar(image: Image, x: int, y: int, width: int, height: int, ink: String) -> void:
	var region := Rect2i(x, y, width, height).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.has_area():
		image.fill_rect(region, Color(ink))


static func poly(image: Image, coordinates: Array, ink: String) -> void:
	var points := PackedVector2Array()
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	for index in range(0, coordinates.size(), 2):
		var point := Vector2(coordinates[index], coordinates[index + 1])
		points.append(point)
		minimum = minimum.min(point)
		maximum = maximum.max(point)
	var color := Color(ink)
	for y in range(maxi(0, int(minimum.y)), mini(image.get_height(), int(maximum.y))):
		for x in range(maxi(0, int(minimum.x)), mini(image.get_width(), int(maximum.x))):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), points):
				image.set_pixel(x, y, color)
