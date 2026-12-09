extends RefCounted

const Data = preload("res://src/movement_templates.gd")
const IDEAS := Data.IDEAS
const PRESERVE := ["Face", "Hair and beard", "Body proportions and scale", "Skin colors", "Clothing and armor", "Equipment and its side", "Palette", "Outlines", "Shading", "Viewing direction"]
const GAIT := ["Walking", "Running", "Sprinting", "Sneaking"]
const AIR := ["Jumping", "Falling", "Landing", "Flying"]
const DIRECTION := ["front", "back", "right", "left", "front right", "front left", "back right", "back left"]


static func stages(index: int, count: int) -> String:
	var template: Dictionary = Data.TEMPLATES[index]
	var phases: Array = template.stages
	if phases.is_empty() or count >= phases.size():
		return "\n".join(phases)
	var selected := PackedStringArray()
	if template.name in GAIT and count < 5:
		for i in [0, phases.size() / 2, phases.size() - 1]:
			selected.append(phases[i])
		if count <= 2:
			selected.resize(2)
	else:
		for i in count:
			selected.append(phases[roundi(float(i) * (phases.size() - 1) / maxi(1, count - 1))])
	return "\n".join(selected)


static func direction_key(value: String) -> String:
	return value.strip_edges().to_lower().replace("-", " ").trim_suffix(" diagonal")


static func instructions(stages_text: String, looping: bool, traveling: bool) -> String:
	return assemble({"stages": stages_text, "loop": looping, "travel": traveling})


static func assemble(settings: Dictionary) -> String:
	var blocks := Data.BLOCKS
	var template: Dictionary = Data.TEMPLATES[int(settings.get("preset", 0))]
	var movement: String = template.name
	var approved: bool = settings.get("reference", false)
	var pixel: bool = settings.get("pixel", false)
	var looping: bool = settings.get("loop", template.loop)
	var turning: bool = movement == "Turning" or settings.get("turn", false)
	var direction := str(settings.get("direction", "")).strip_edges()
	var source := str(settings.get("source_direction", "")).strip_edges()
	var changed_view := not source.is_empty() and not direction.is_empty() and direction_key(source) != direction_key(direction)
	var parts := PackedStringArray([blocks.reference[0 if approved else 1]])
	for line in settings.get("style", []):
		if not str(line).is_empty():
			parts.append(line)
	if pixel:
		parts.append(blocks.pixel[0 if approved else 1])
	parts.append(str(template.instruction).replace("{starting_direction}", "the " + source + " view" if not source.is_empty() else "the starting view").replace("{ending_direction}", "the " + direction + " view" if not direction.is_empty() else "the chosen ending view"))
	for extra: String in template.extra:
		parts.append(extra)
	var plan := str(settings.get("stages", "")).strip_edges()
	if not plan.is_empty():
		parts.append("Ordered movement stages\n" + plan)
	parts.append(str(blocks.timing[0]).replace("{frame_count}", str(settings.get("count", template.count))).replace("{frame_duration_ms}", str(settings.get("delay", template.delay))))
	if approved:
		var keep := PackedStringArray()
		for item: String in settings.get("features", []):
			if item == "Viewing direction" and (changed_view or turning or source.is_empty()):
				continue
			keep.append(item)
		if not keep.is_empty():
			parts.append("Preserve the following selected features throughout the movement: " + ", ".join(keep) + ".")
	if turning:
		if not source.is_empty():
			parts.append("Start in the " + source + " view.")
		if not direction.is_empty():
			parts.append("Finish in the " + direction + " view.")
	elif not direction.is_empty():
		var index := DIRECTION.find(direction_key(direction))
		var instruction: String = blocks.direction[index] if index >= 0 else str(blocks.direction[8]).replace("{direction}", direction)
		if index == 1 and not approved:
			instruction = instruction.replace(" Reconstruct the rear view of the approved design where necessary.", "")
		parts.append(instruction)
	if settings.get("travel", false):
		parts.append(blocks.position[3])
	elif movement in GAIT:
		parts.append(blocks.position[1])
	elif movement in AIR:
		parts.append(blocks.position[2])
	elif movement in ["Opening and closing", "Open", "Close", "Rotating", "Glowing"]:
		parts.append(blocks.position[4])
	elif movement != "Custom movement":
		parts.append(blocks.position[0])
	if settings.get("fixed", false):
		parts.append(blocks.camera[1 if turning else 0])
	if settings.get("transparent", false):
		parts.append(blocks.background[0])
	parts.append(blocks.playback[0 if looping else 1])
	return "\n".join(parts)
