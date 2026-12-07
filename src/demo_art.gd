extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const LANDSCAPE := Vector2i(96, 64)
const FIGURE := Vector2i(52, 76)
const SKIN := ["#e3ae88", "#b87b58", "#8e533e", "#60392f"]
const HAIR := ["#473442", "#8a5135", "#dab47d", "#b5adc7"]
const CLOTH := ["#507e87", "#98535d", "#68724f", "#75628c"]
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
	var skin := Color(SKIN[options.skin])
	var hair := Color(HAIR[options.hair])
	var cloth := Color(CLOTH[options.cloth])
	var body := Artwork.blank(FIGURE)
	var hair_image := Artwork.blank(FIGURE)
	var clothing := Artwork.blank(FIGURE)
	var armor := Artwork.blank(FIGURE)
	var weapon := Artwork.blank(FIGURE)
	var shield := Artwork.blank(FIGURE)
	var accessory := Artwork.blank(FIGURE)
	var shadow := skin.darkened(0.29).to_html()
	var light := skin.lightened(0.18).to_html()
	var mid := skin.to_html()
	poly(body, [22,7, 27,5, 32,7, 34,10, 34,16, 32,20, 31,24, 35,25, 36,30, 36,38, 33,45, 32,49, 32,58, 34,67, 37,69, 37,72, 29,72, 27,70, 26,62, 24,55, 23,63, 21,70, 18,72, 11,72, 11,70, 15,67, 17,58, 16,47, 15,41, 13,46, 12,52, 10,55, 7,53, 8,48, 9,40, 13,29, 19,25, 22,24, 22,20, 20,18, 20,11], "#251f2d")
	poly(body, [22,10, 25,7, 31,8, 33,11, 33,16, 31,21, 30,25, 34,27, 34,39, 31,44, 30,50, 31,58, 33,68, 36,70, 36,71, 30,71, 28,69, 26,59, 24,53, 22,58, 21,64, 19,70, 17,71, 12,71, 16,68, 18,59, 18,47, 16,40, 13,43, 11,52, 10,54, 8,52, 10,42, 13,32, 16,28, 23,25, 24,20, 21,17], shadow)
	poly(body, [22,10, 26,8, 31,9, 32,11, 32,16, 30,20, 26,21, 23,18, 22,16], mid)
	bar(body, 25, 11, 4, 2, light)
	bar(body, 27, 13, 2, 1, "#332936")
	dot(body, 31, 13, "#332936")
	bar(body, 29, 15, 2, 1, light)
	bar(body, 28, 18, 2, 1, shadow)
	poly(body, [34,28, 37,29, 39,36, 40,43, 43,47, 42,51, 39,52, 37,49, 36,44, 34,39], "#251f2d")
	poly(body, [36,30, 37,33, 38,38, 39,44, 42,47, 41,50, 39,50, 38,47, 37,43, 35,37], mid)
	dot(body, 40, 48, light)
	dot(body, 9, 51, light)
	if options.get("face", 0) == 1:
		poly(body, [22,15, 24,16, 25,18, 28,18, 31,16, 32,17, 30,21, 26,22, 23,20], hair.darkened(0.2).to_html())
		bar(body, 26, 18, 3, 1, hair.to_html())
	elif options.get("face", 0) == 2:
		for x in [24, 26, 28, 31]:
			dot(body, x, 15 + x % 2, shadow)
	if options.get("build", 0) == 1:
		poly(body, [10,40, 13,42, 12,50, 11,54, 8,55, 6,53, 7,47, 8,42], "#251f2d")
		poly(body, [10,41, 12,43, 11,48, 10,53, 8,54, 7,52, 8,46], mid)
		bar(body, 8, 46, 1, 4, light)
		poly(body, [37,36, 40,37, 41,43, 44,47, 43,51, 40,52, 38,50, 38,44], "#251f2d")
		poly(body, [38,38, 39,39, 40,44, 43,48, 42,50, 40,51, 39,49, 39,43], mid)

	var hair_dark := hair.darkened(0.34).to_html()
	var hair_light := hair.lightened(0.22).to_html()
	poly(hair_image, [20,16, 19,12, 20,8, 22,6, 25,5, 30,5, 33,7, 34,10, 34,13, 32,11, 29,10, 26,11, 23,12, 22,16], hair_dark)
	poly(hair_image, [20,11, 21,8, 24,6, 30,6, 33,9, 31,9, 28,8, 26,10, 24,9, 22,12], hair.to_html())
	bar(hair_image, 23, 7, 5, 1, hair_light)
	if options.hairstyle == 1:
		poly(hair_image, [19,11, 20,7, 24,4, 29,3, 34,4, 36,8, 35,10, 31,7, 26,9, 23,12, 20,14], hair.to_html())
		bar(hair_image, 25, 5, 7, 1, hair_light)
	elif options.hairstyle == 2:
		poly(hair_image, [20,8, 23,6, 23,13, 21,19, 20,25, 19,30, 17,33, 15,32, 16,29, 17,23, 18,15], hair_dark)
		poly(hair_image, [20,9, 21,12, 19,21, 19,26, 16,31, 17,24, 18,16], hair.to_html())
		for y in [16, 20, 24, 28]:
			dot(hair_image, 18, y, hair_light)
		bar(hair_image, 15, 31, 3, 1, "#dab18a")

	var fabric := cloth.to_html()
	var fold := cloth.darkened(0.29).to_html()
	var seam := cloth.lightened(0.20).to_html()
	poly(clothing, [17,48, 31,48, 32,54, 28,58, 25,58, 23,56, 18,56], "#2b2938")
	poly(clothing, [18,24, 23,23, 26,26, 30,25, 31,23, 36,25, 39,31, 39,36, 36,39, 34,35, 33,39, 33,44, 34,50, 32,52, 28,52, 26,49, 22,53, 17,52, 15,48, 17,41, 16,36, 13,42, 10,41, 10,37, 13,29], "#232431")
	poly(clothing, [19,25, 22,24, 26,27, 30,26, 32,24, 36,26, 38,31, 38,35, 36,37, 34,33, 32,39, 32,45, 33,49, 31,51, 28,50, 26,46, 22,51, 18,51, 16,48, 18,40, 16,34, 13,40, 11,40, 12,36, 15,29], fabric)
	poly(clothing, [17,29, 20,27, 23,28, 21,31, 20,37, 20,43, 17,48, 18,41], seam)
	poly(clothing, [27,27, 32,26, 33,31, 31,35, 30,43, 31,48, 29,49, 26,44, 26,35], fold)
	poly(clothing, [17,51, 22,51, 23,55, 21,63, 20,68, 18,71, 12,72, 10,71, 11,69, 15,67, 16,59], "#2b2938")
	poly(clothing, [26,50, 31,49, 32,54, 32,62, 34,68, 37,69, 38,72, 30,73, 27,70, 27,64, 25,56], "#2b2938")
	poly(clothing, [18,52, 21,52, 21,57, 19,64, 18,67, 15,68, 17,60], "#4b465a")
	poly(clothing, [27,52, 29,51, 31,57, 30,62, 32,69, 29,68, 28,61], "#4b465a")
	bar(clothing, 17, 42, 16, 3, "#49323b")
	bar(clothing, 24, 42, 4, 3, "#c39668")
	bar(clothing, 25, 43, 2, 1, "#6e4c4b")
	bar(clothing, 12, 69, 6, 1, "#795d5c")
	bar(clothing, 31, 70, 4, 1, "#795d5c")
	if options.outfit == 1:
		poly(clothing, [17,45, 31,45, 33,48, 34,51, 28,52, 25,49, 22,52, 16,50], fold)
		bar(clothing, 17, 48, 5, 1, seam)
		bar(clothing, 28, 49, 5, 1, seam)
		bar(clothing, 19, 32, 11, 1, seam)
	elif options.outfit == 2:
		poly(clothing, [17,26, 20,26, 18,34, 17,49, 15,56, 13,60, 11,59, 13,53, 14,39], fold)
		poly(clothing, [32,26, 35,27, 35,37, 36,47, 38,57, 35,63, 31,62, 31,54, 30,47, 31,39], fold)
		bar(clothing, 33, 29, 4, 2, seam)
		bar(clothing, 33, 59, 3, 1, seam)
	if options.armor != 0:
		var metal := "#9ea7b9" if options.armor == 2 else "#9e6952"
		var metal_dark := "#526078" if options.armor == 2 else "#5c393b"
		var shine := "#dae1e7" if options.armor == 2 else "#cc9670"
		poly(armor, [18,26, 22,25, 25,28, 29,28, 32,25, 35,25, 36,29, 33,32, 32,39, 29,42, 22,42, 18,40, 18,34, 14,33, 13,31, 15,28], "#292838")
		poly(armor, [19,27, 22,27, 25,30, 29,30, 32,27, 34,27, 33,33, 31,38, 28,41, 22,41, 19,39, 20,34], metal)
		poly(armor, [25,30, 29,30, 32,28, 31,37, 28,40, 24,39, 26,36], metal_dark)
		poly(armor, [14,30, 17,28, 21,28, 21,30, 17,33, 14,32], metal)
		bar(armor, 16, 29, 4, 1, shine)
		bar(armor, 22, 32, 3, 1, shine)
		bar(armor, 20, 38, 9, 1, metal_dark)
		bar(armor, 11, 40, 3, 3, metal_dark)
		bar(armor, 36, 39, 3, 3, metal_dark)
		dot(armor, 12, 41, shine)
		dot(armor, 37, 40, shine)
	if options.weapon == 1:
		poly(weapon, [39,45, 39,43, 40,42, 43,44, 43,47, 46,48, 46,50, 44,51, 48,61, 48,65, 45,64, 41,54, 38,52, 37,50, 38,48, 40,48], "#292838")
		poly(weapon, [42,51, 44,51, 47,61, 47,64, 45,63, 41,53], "#c0c7d4")
		poly(weapon, [43,52, 44,52, 47,62, 47,64, 46,62], "#6a809e")
		bar(weapon, 39, 49, 6, 2, "#b18c66")
		dot(weapon, 40, 44, "#d3a478")
		bar(weapon, 40, 47, 2, 1, mid)
	elif options.weapon == 2:
		poly(weapon, [42,69, 40,69, 41,31, 40,22, 42,18, 46,17, 49,21, 48,25, 44,27, 43,41], "#432e3f")
		poly(weapon, [42,67, 41,68, 42,29, 41,24, 43,20, 46,19, 48,21, 46,25, 43,26], "#9b6c59")
		poly(weapon, [43,19, 45,15, 48,17, 48,21, 46,24, 43,23], "#678b9c")
		bar(weapon, 45, 17, 2, 2, "#c0dfda")
		bar(weapon, 41, 47, 2, 1, mid)
	if options.get("shield", 0) == 1:
		poly(shield, [5,43, 11,42, 16,45, 18,50, 16,56, 11,59, 5,58, 1,53, 2,47], "#242537")
		poly(shield, [5,44, 11,43, 15,46, 17,51, 15,55, 11,58, 6,57, 2,53, 3,47], "#a58269")
		poly(shield, [6,45, 11,45, 15,49, 15,53, 11,56, 6,55, 4,52, 4,48], "#576f79")
		bar(shield, 8, 49, 3, 4, "#c7c8b2")
		dot(shield, 9, 51, "#edf0d6")
	elif options.get("shield", 0) == 2:
		poly(shield, [3,43, 16,43, 17,50, 14,56, 10,62, 6,57, 2,50], "#262433")
		poly(shield, [4,44, 15,44, 16,50, 13,55, 10,60, 7,56, 3,50], "#af8d76")
		poly(shield, [5,46, 14,46, 14,50, 12,54, 10,58, 6,53, 5,50], "#805365")
		bar(shield, 9, 48, 2, 6, "#ded0aa")
		bar(shield, 7, 50, 6, 1, "#ded0aa")
	if options.get("accessory", 0) == 1:
		poly(accessory, [21,23, 25,23, 28,25, 31,23, 33,25, 29,28, 30,34, 27,38, 25,34, 26,28, 21,26], "#a55268")
		bar(accessory, 24, 25, 6, 1, "#cd7887")
		bar(accessory, 27, 31, 1, 5, "#d48993")
	elif options.get("accessory", 0) == 2:
		poly(accessory, [16,42, 22,42, 23,44, 23,49, 22,51, 17,51, 15,49, 15,44], "#4d3540")
		bar(accessory, 16, 44, 6, 5, "#8f6553")
		bar(accessory, 16, 44, 6, 2, "#ba886a")
		bar(accessory, 18, 46, 2, 1, "#d4ad7b")
	return {"Body": body, "Clothing": clothing, "Armor": armor, "Hair": hair_image, "Weapon": weapon, "Shield": shield, "Accessory": accessory}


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
