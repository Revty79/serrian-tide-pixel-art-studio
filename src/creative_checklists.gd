extends RefCounted

const TASK_LIMIT := 150
const EXAMPLES := {
	"Character": ["Plan the appearance", "Draw body and face", "Make hair and clothing", "Prepare equipment", "Mark connections", "Approve the primary and directional references", "Set standing height, ground and origin", "Create and review movements", "Check transparency", "Save the editable project and export finished artwork"],
	"Environment": ["Create an overview", "Choose terrain colors", "Draw surface textures and transitions", "Create buildings and props", "Prepare detail sections", "Check adjoining edges", "Export finished artwork"],
}


static func task(title: String, depth := 0) -> Dictionary:
	return {"title": local_text(title, 160).strip_edges(), "depth": clampi(depth, 0, 1), "state": 0, "notes": "", "artwork": ""}


static func local_text(text: String, limit: int) -> String:
	if text.contains("sk-"):
		var key := RegEx.create_from_string("\\bsk-[A-Za-z0-9_-]{20,}\\b")
		return key.sub(text, "[API key removed]", true).left(limit)
	return text.left(limit)


static func clean(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not value is Array:
		return result
	for entry in value.slice(0, 30):
		if not entry is Dictionary or not entry.get("tasks", []) is Array:
			continue
		var title := local_text(str(entry.get("title", "")), 120).strip_edges()
		if title.is_empty():
			continue
		var tasks: Array[Dictionary] = []
		for item in entry.get("tasks", []).slice(0, TASK_LIMIT):
			if not item is Dictionary:
				continue
			var row := task(str(item.get("title", "")), 1 if item.get("depth", 0) == 1 and not tasks.is_empty() else 0)
			if row.title.is_empty():
				continue
			var state: Variant = item.get("state", 0)
			row.state = clampi(int(state), 0, 2) if state is int or state is float else 0
			row.notes = local_text(str(item.get("notes", "")), 1000)
			row.artwork = str(item.get("artwork", "")).left(1000)
			tasks.append(row)
		result.append({"title": title, "tasks": tasks})
	return result


static func template(entry: Dictionary) -> Dictionary:
	var copy := entry.duplicate(true)
	for item in copy.tasks:
		item.state = 0
		item.artwork = ""
	return copy


static func move_task(tasks: Array, index: int, direction: int) -> int:
	if index < 0 or index >= tasks.size() or absi(direction) != 1:
		return index
	var first := index
	var last := index + 1
	var next := index + direction
	if tasks[index].depth == 1:
		if next < 0 or next >= tasks.size() or tasks[next].depth != 1:
			return index
	else:
		while last < tasks.size() and tasks[last].depth == 1:
			last += 1
		if direction < 0:
			while next >= 0 and tasks[next].depth == 1:
				next -= 1
		else:
			next = last + 1
			while next < tasks.size() and tasks[next].depth == 1:
				next += 1
			if last >= tasks.size():
				return index
	if next < 0 or next > tasks.size():
		return index
	var block := tasks.slice(first, last)
	for offset in range(last - first):
		tasks.remove_at(first)
	var destination := next
	if direction > 0 and block[0].depth == 0:
		destination -= block.size()
	for offset in range(block.size()):
		tasks.insert(destination + offset, block[offset])
	return destination


static func progress(entry: Dictionary) -> Vector2i:
	var count := Vector2i.ZERO
	for item in entry.get("tasks", []):
		if item.state != 2:
			count.y += 1
			count.x += int(item.state == 1)
	return count
