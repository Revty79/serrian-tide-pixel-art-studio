extends RefCounted

const Flat = preload("res://src/anatomy_flat_rig.gd")
const Art = preload("res://src/animation_art.gd")
const Drawing = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Details = preload("res://src/component_details.gd")
const Fit = preload("res://src/equipment_fit.gd")


static func resume(project: Motion) -> Dictionary:
	var sequence := project.sequence()
	if not sequence.has("rig"):
		return {"error": "This movement only has pixels. Mark joints on a copy of a frame and check its placement by hand."}
	var loaded := Flat.from_packed(sequence.rig)
	if not loaded.has("rig"):
		return loaded
	if loaded.rig.pieces.dimensions != project.dimensions or loaded.rig.state.view != sequence.direction:
		return {"error": "The saved skeleton uses another view or canvas. Use a matching movement."}
	return loaded


static func refit(project: Motion, rig: Flat) -> Dictionary:
	var movement := project.sequence()
	if not movement.has("rig") or not Fit.ready(rig) or project.dimensions != rig.pieces.dimensions or movement.direction != rig.state.view:
		return {"error": "Use a movement with a saved skeleton and matching canvas, attachments and view."}
	var next: Motion = project.variation()
	var replacements := {}
	var poses := []
	var cost := 0
	for i in movement.frames.size():
		var frame: Dictionary = movement.frames[i]
		if not frame.has("rig_pose") or not frame.poses.is_empty() or not movement.links.is_empty():
			return {"error": "Frame %d has separate edits or no stored joints. Keep this movement and adjust its pieces by hand." % (i + 1)}
		var drawing := rig.pose_image(frame.rig_pose)
		if not drawing:
			return {"error": "This pose needs more memory or fewer layers."}
		for item in rig.state.get("equipment", []):
			if item.visible and not drawing.layers.any(func(layer): return layer.group == item.id):
				return {"error": "Check %s on frame %d before continuing." % [item.name, i + 1]}
		var captured := Art.capture(drawing)
		if not captured.has("art"):
			return captured
		cost += captured.art.bytes
		if cost > Motion.MAX_MEMORY:
			return {"error": "This movement needs more memory. Try a shorter copy."}
		replacements[i] = captured.art
		poses.append(frame.rig_pose)
	var packed := rig.packed_copy()
	if packed.is_empty():
		return {"error": "Could not preserve this skeleton. Try smaller layers or check disk space."}
	next.sequence().rig = packed
	if not next.update_art(replacements):
		return {"error": next.edit_problem}
	for i in poses.size():
		next.sequence().frames[i].rig_pose = poses[i].duplicate()
	if rig.state.has("profile"):
		var setup := Fit.profile(rig)
		next.set_guides(true, setup.ground, Details.pair(setup.origin), next.guides.palette)
	next._undo.clear()
	next._redo.clear()
	next.saved_revision = -1
	return {"project": next}


static func save_layers(project: Motion, folder: String) -> String:
	var opened := resume(project)
	if not opened.has("rig"):
		return opened.error
	var rig: Flat = opened.rig
	var extent := project.dimensions
	var movement := project.sequence()
	var indices := Motion.active_indices(movement.frames)
	var pixels := extent.x * extent.y * indices.size()
	var gear := {}
	var meta := []
	for item in rig.state.get("equipment", []):
		if item.visible:
			var joint := Fit.joint_for(rig, item.joint)
			if joint.is_empty():
				return "An attachment is missing. Refit the movement before exporting."
			gear[item.id] = "piece-%02d" % (gear.size() + 1)
			meta.append({"layer": gear[item.id], "name": item.name, "category": item.category, "region": item.region,
				"joint": joint.label, "point": joint.point, "side": Fit.SIDES[item.side], "method": Fit.METHODS[item.mode]})
	if gear.is_empty():
		return "Fit and capture at least one visible piece first."
	if pixels > 16777216 or pixels * (gear.size() + 3) > 64000000 or not Drawing.memory_available(pixels * (gear.size() + 4) * 5):
		return "This set is too large for separate sheets. Try a shorter movement or smaller canvas."
	var columns := maxi(1, mini(indices.size(), 4096 / extent.x))
	var sheet_size := Vector2i(columns * extent.x, ceili(float(indices.size()) / columns) * extent.y)
	if sheet_size.y > 4096:
		return "This sheet would be taller than 4,096 pixels. Use fewer frames."
	var parts := ["base", "combined"] + gear.values()
	var sheets := {}
	for key in parts:
		sheets[key] = Drawing.blank(sheet_size)
	var records := []
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder) != OK:
		return "Choose a new folder for this export."
	for index in indices:
		var drawing := Render.editable(movement, index, extent, {}, false)
		if not drawing:
			return "A picture needs more memory. This export is incomplete."
		var images := {"combined": drawing.composite(), "base": Drawing.blank(extent)}
		var order := []
		var layer_bounds := Rect2i(Vector2i.ZERO, extent)
		for layer in drawing.layers:
			if not layer.visible:
				continue
			var key: String = gear.get(layer.group, "base")
			if key != "base":
				if images.has(key):
					return "A piece spans several layers. Keep the combined sheet for this movement."
				images[key] = Drawing.blank(extent)
			Drawing._blend_layer(images[key], layer, layer_bounds)
			if order.is_empty() or order[-1] != key:
				order.append(key)
		if order.count("base") != 1:
			return "Body parts cross the equipment. Move each piece fully in front or behind, or use the combined sheet."
		var test := Drawing.blank(extent)
		for key in order:
			test.blend_rect(images[key], layer_bounds, Vector2i.ZERO)
		if test.get_data() != images.combined.get_data():
			return "These transparent layers do not recombine exactly. Use the combined export."
		var number := records.size()
		var at := Vector2i(number % columns, number / columns) * extent
		for key in parts:
			if not images.has(key):
				return "A frame is missing an equipped layer. Refit the full movement before export."
			sheets[key].blit_rect(images[key], layer_bounds, at)
			if images[key].save_png(folder.path_join("%s-%03d.png" % [key, number])) != OK:
				return "A frame could not be written. Check disk space. This folder is incomplete."
		records.append({"index": number, "source_index": index, "x": at.x, "y": at.y, "ms": movement.frames[index].ms, "order": order})
	for key in sheets:
		if sheets[key].save_png(folder.path_join(key + ".png")) != OK:
			return "A sheet could not be written. Check disk space. This folder is incomplete."
	var manifest := {"format": "pixel-studio-equipment", "version": 1, "family": Fit.profile(rig).family, "movement": movement.name,
		"direction": movement.direction, "canvas": Details.packed(extent), "origin": project.guides.origin, "ground": project.guides.ground,
		"frames": records, "parts": parts, "equipment": meta, "loop": movement.loop, "plays": movement.get("plays", 0 if movement.loop else 1)}
	return "" if Drawing.write_local(folder.path_join("equipment.json"), JSON.stringify(manifest, "  ").to_utf8_buffer()) == OK else "The companion file could not be saved. This set is incomplete."
