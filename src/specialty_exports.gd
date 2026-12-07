extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/animation_art.gd")
const Pixels = preload("res://src/specialty_pixels.gd")
const Files = preload("res://src/animation_files.gd")
const Details = preload("res://src/component_details.gd")
const Project = preload("res://src/specialty_project.gd")


static func write_png(path: String, image: Image) -> bool:
	if not image or not Artwork.memory_available(Artwork.pixel_bytes(image.get_size()) * 2):
		return false
	var png := image.save_png_to_buffer()
	return not png.is_empty() and Artwork.write_local(path, png) == OK


static func write_json(path: String, data: Dictionary) -> bool:
	return Artwork.write_local(path, JSON.stringify(data, "  ", true, true).to_utf8_buffer()) == OK


static func tile_sheet_paths(path: String, count: int, plan: Dictionary) -> Array[String]:
	var result := Files.sheet_names(path, ceili(float(count) / plan.per_page))
	result.append(path.get_basename() + ".tiles.json")
	return result


static func tiles(path: String, rows: Array, extent: Vector2i, plan: Dictionary) -> String:
	var outputs := tile_sheet_paths(path, rows.size(), plan)
	var pages: Array[Dictionary] = []
	var entries: Array[Dictionary] = []
	for page in outputs.size() - 1:
		var rendered := Pixels.sheet_page(rows, extent, plan, page)
		if rendered.has("error"):
			return rendered.error
		if not write_png(outputs[page], rendered.image):
			return "Could not write a sheet. Check the destination folder and available space."
		pages.append({"file": outputs[page].get_file(), "size": Details.packed(rendered.image.get_size())})
		entries.append_array(rendered.records)
	var manifest := {"version": 1, "format": "pixel-art-studio-tiles", "tile_size": Details.packed(extent), "sheets": pages, "tiles": entries,
		"edge_order": ["top", "right", "bottom", "left"]}
	return "" if write_json(outputs[-1], manifest) else "The PNG files were written, but the tile descriptions could not be saved."


static func section_paths(manifest: String, rows: Array, artwork: bool) -> Array[String]:
	var paths: Array[String] = []
	if artwork:
		for index in rows.size():
			var stem := manifest.get_basename() + "-%02d-" % (index + 1) + str(rows[index].name).validate_filename().left(45)
			paths.append(stem + ".pixelstudio")
			paths.append(stem + ".png")
	paths.append(manifest)
	return paths


static func sections(manifest: String, rows: Array, artwork: bool) -> String:
	var paths := section_paths(manifest, rows, artwork)
	var entries: Array[Dictionary] = []
	for index in rows.size():
		var row: Dictionary = rows[index]
		var info := {"id": row.id, "name": row.name, "drawing_size": Details.packed(row.size), "rect": Pixels.packed_rect(row.rect), "description": row.description}
		if artwork:
			var art: Art = row.art
			var drawing := art.restore(row.size)
			if not drawing or drawing.save_project(paths[index * 2]) != OK:
				return "A section could not be saved. Check the destination and available memory."
			if not Artwork.memory_available(Artwork.pixel_bytes(row.size) * 2) or not write_png(paths[index * 2 + 1], drawing.composite()):
				return "One of the finished section pictures could not be written."
			info.drawing = paths[index * 2].get_file()
			info.picture = paths[index * 2 + 1].get_file()
		entries.append(info)
	var tests := Project.section_checks(rows)
	var data := {"format": "pixel-art-studio-sections", "version": 1, "sections": entries,
		"touching": tests.neighbors, "uncovered_positions": tests.gaps, "overlapping_pairs": tests.overlaps}
	return "" if write_json(manifest, data) else "Could not write the section positions."


static func panel(path: String, row: Dictionary, target: Vector2i) -> String:
	var art: Art = row.art
	var drawing := art.restore(row.size, false)
	if not drawing or not Artwork.memory_available(Artwork.pixel_bytes(row.size) * 2):
		return "The original drawing is too large to read with the available memory."
	var image := drawing.composite()
	var data: Dictionary = row.panel
	if target != Vector2i.ZERO:
		if data.is_empty():
			return "Mark the borders first so the studio knows what to keep fixed."
		var resized := Pixels.panel_picture(image, target, data.borders, data.repeat_edges, data.repeat_center)
		return "" if write_png(path, resized) else "Could not save this size. Check the borders, memory and destination."
	if not write_png(path, image):
		return "Could not save the finished picture."
	if data.is_empty():
		return ""
	var metadata := {"format": "pixel-art-studio-interface-regions", "version": 1, "picture": path.get_file(),
		"source_size": Details.packed(row.size), "borders": {
			"left": data.borders[0], "top": data.borders[1], "right": data.borders[2], "bottom": data.borders[3],
		}, "edges": "repeat" if data.repeat_edges else "stretch", "center": "repeat" if data.repeat_center else "stretch"}
	return "" if write_json(path.get_basename() + ".regions.json", metadata) else "The PNG was written, but the resize regions could not be saved."
