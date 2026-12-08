extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Motion = preload("res://src/animation_project.gd")
const Render = preload("res://src/animation_render.gd")
const Pieces = preload("res://src/component_art.gd")
const UI = preload("res://src/studio_style.gd")


static func observations(drawing: Artwork, motion: Motion = null) -> Array[String]:
	var facts: Array[String] = []
	if motion:
		facts.append("Animation space is %d × %d pixels. This movement has %d pictures and is labeled %s." % [motion.dimensions.x, motion.dimensions.y, motion.sequence().frames.size(), motion.sequence().direction])
		facts.append("The current movement has %d connected moving pieces." % motion.sequence().links.size())
		var index := motion.current
		if index + 1 < motion.sequence().frames.size():
			var first := Render.picture(motion.sequence(), index, motion.dimensions, 120)
			var second := Render.picture(motion.sequence(), index + 1, motion.dimensions, 120)
			if first and second and first.get_data() == second.get_data():
				facts.append("The current picture and the next look the same at preview size. A pause can be intentional.")
		facts.append("An editable animation is saved." if not motion.path.is_empty() and FileAccess.file_exists(motion.path) and not motion.dirty() else "Save the editable animation to keep current changes.")
	elif drawing:
		facts.append("Drawing space is %d × %d pixels across %d editable layers." % [drawing.dimensions.x, drawing.dimensions.y, drawing.layers.size()])
		if drawing.layers[drawing.selected].locked:
			facts.append("The selected layer is locked. Unlock it to draw there, or choose another layer.")
		var points: int = drawing.asset.get("points", []).size()
		for group in drawing.placements.values():
			points += group.get("points", []).size()
		if points > 0:
			facts.append("%d artwork connection points are recorded." % points)
		var sample := Pieces.thumbnail(drawing, 96)
		var clear := 0
		var dark := 1.0
		var bright := 0.0
		var painted := 0
		for y in sample.get_height():
			for x in sample.get_width():
				var pixel := sample.get_pixel(x, y)
				if pixel.a < 1.0:
					clear += 1
				if pixel.a > 0.95:
					painted += 1
					dark = minf(dark, pixel.get_luminance())
					bright = maxf(bright, pixel.get_luminance())
		facts.append("Clear or partially clear pixels appear in the preview." if clear > 0 else "Every sampled preview pixel is opaque. Check the background if you wanted clear areas.")
		if painted > 5 and bright - dark < 0.13:
			facts.append("The solid preview pixels have similar brightness. If the subject is hard to see, compare a lighter or darker area.")
		facts.append("The editable drawing is saved." if not drawing.path.is_empty() and FileAccess.file_exists(drawing.path) and not drawing.is_dirty() else "Save the editable drawing to keep current changes.")
	return facts


static func open(parent: Control, drawing: Artwork, motion: Motion, collection: Array[String], exported: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "Artwork readiness"
	var body := UI.column(dialog, 6)
	body.add_child(UI.wrapped("Use these observations when they fit what you intend to make. You can export whenever you are ready.", 15))
	for fact in observations(drawing, motion) + collection:
		body.add_child(UI.wrapped(fact, 14))
	if not exported.is_empty() and FileAccess.file_exists(exported):
		body.add_child(UI.wrapped("This session's last recorded finished image still exists: " + exported.get_file(), 14))
	body.add_child(UI.wrapped("Compare the actual dimensions and artwork with what you want to publish. Preview observations cannot determine artistic quality.", 13))
	parent.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_clamped(Vector2i(560, 395))
