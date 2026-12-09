extends RefCounted

const Render = preload("res://src/animation_render.gd")


static func inspect(movement: Dictionary, extent: Vector2i, guides: Dictionary) -> Dictionary:
	var exact := extent.x * extent.y <= 1048576
	var active := 0
	var active_time := 0
	var thumbs: Array[Image] = []
	var bounds: Array[Rect2i] = []
	var timings: Array[int] = []
	var repeated: Array[String] = []
	var previous := PackedByteArray()
	var first := PackedByteArray()
	var touching := 0
	var clear := 0
	var wraps: bool = movement.get("plays", 0 if movement.loop else 1) != 1
	var area := Rect2i()
	var low := Vector2i(4096, 4096)
	var high := Vector2i.ZERO
	var greatest_shift := 0.0
	for index in movement.frames.size():
		if movement.frames[index].get("enabled", true):
			active += 1
			active_time += int(movement.frames[index].ms)
		var image := Render.picture(movement, index, extent, 0 if exact else 320)
		if not image:
			return {"error": "There is not enough memory to review every animation picture."}
		var used := image.get_used_rect()
		var inverse := Vector2(extent) / Vector2(image.get_size())
		var scaled := Rect2i(Vector2i((Vector2(used.position) * inverse).round()), Vector2i((Vector2(used.size) * inverse).round()))
		if used.has_area():
			area = area.merge(scaled) if area.has_area() else scaled
			low = low.min(scaled.size)
			high = high.max(scaled.size)
			if index > 0 and bounds[index - 1].has_area():
				greatest_shift = maxf(greatest_shift, scaled.get_center().distance_to(bounds[index - 1].get_center()))
			if used.position.x == 0 or used.position.y == 0 or used.end.x == image.get_width() or used.end.y == image.get_height():
				touching += 1
		bounds.append(scaled)
		if image.detect_alpha() != Image.ALPHA_NONE:
			clear += 1
		var bytes := image.get_data()
		if index == 0:
			first = bytes
		elif bytes == previous:
			repeated.append("%d and %d" % [index, index + 1])
		previous = bytes
		timings.append(movement.frames[index].ms)
		var down := minf(1.0, 100.0 / maxi(image.get_width(), image.get_height()))
		if down < 1.0:
			var small := Vector2i((Vector2(image.get_size()) * down).round()).max(Vector2i.ONE)
			image.resize(small.x, small.y, Image.INTERPOLATE_NEAREST)
		thumbs.append(image)
	if wraps and thumbs.size() > 1:
		if first == previous:
			repeated.append("last and first")
		if bounds[0].has_area() and bounds[-1].has_area():
			greatest_shift = maxf(greatest_shift, bounds[0].get_center().distance_to(bounds[-1].get_center()))
	var total := 0
	for duration in timings:
		total += duration
	var play_count: int = movement.get("plays", 0 if movement.loop else 1)
	var play_text := "Repeats" if play_count == 0 else ("Plays once" if play_count == 1 else "Plays %d times" % play_count)
	var facts: Array[String] = ["%d × %d pixels · %d pictures · %d ms total · %s · %s" % [extent.x, extent.y, thumbs.size(), total, play_text, movement.direction],
		"Transparency in %d pictures. Visible artwork touches an edge in %d pictures. Check those edges for possible clipping." % [clear, touching],
		"Ground row %d · Origin (%d, %d)%s" % [guides.ground, guides.origin[0], guides.origin[1], "" if guides.enabled else " · guides hidden"]]
	if active < movement.frames.size():
		facts.append("Enabled playback and default export use %d pictures (%d ms). The contact sheet also shows %d disabled pictures." % [active, active_time, movement.frames.size() - active])
	if area.has_area():
		facts.append("Visible sizes %d–%d wide and %d–%d tall. Largest change between picture centers is %.1f pixels." % [low.x, high.x, low.y, high.y, greatest_shift])
	var matching := ", ".join(repeated.slice(0, 8))
	if repeated.size() > 8:
		matching += " and %d more" % (repeated.size() - 8)
	facts.append("Matching adjacent pictures: " + matching if not matching.is_empty() else "No identical adjacent pictures found.")
	if not exact:
		facts.append("Picture comparisons and positions use a smaller preview at this drawing size.")
	return {"thumbs": thumbs, "times": timings, "facts": facts}
