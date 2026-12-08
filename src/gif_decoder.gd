extends RefCounted

# First-party implementation of GIF87a/GIF89a. Decode into independent RGBA
# pictures on the logical screen, including transparent rectangle updates.
const Artwork = preload("res://src/artwork.gd")
const MAX_FILE := 32 * 1024 * 1024
const MAX_FRAMES := 120
const MAX_PIXELS := 32 * 1024 * 1024
const INVALID := "This GIF is incomplete, damaged, or larger than the studio can open."

var _data: PackedByteArray
var _at := 0


static func decode(bytes: PackedByteArray) -> Dictionary:
	var decoder = new()
	decoder._data = bytes
	return decoder._decode()


func _decode() -> Dictionary:
	if _data.size() < 14 or _data.size() > MAX_FILE or _data.slice(0, 6).get_string_from_ascii() not in ["GIF87a", "GIF89a"]:
		return {"error": INVALID}
	_at = 6
	var extent := Vector2i(_short(), _short())
	if not Artwork.valid_size(extent) or not Artwork.memory_available(Artwork.pixel_bytes(extent) * 5):
		return {"error": INVALID}
	var screen_flags := _byte()
	var background_index := _byte()
	_byte()
	var global_table := _table(screen_flags)
	if (screen_flags & 128) and global_table.is_empty():
		return {"error": INVALID}
	var frames: Array[Dictionary] = []
	var screen := Artwork.blank(extent)
	var background := Artwork.CLEAR
	var controls := {"disposal": 0, "transparent": -1, "ms": 0}
	var plays := 1
	while _at < _data.size():
		var kind := _byte()
		if kind == 59 and not frames.is_empty():
			return {"frames": frames, "size": extent, "plays": plays}
		if kind == 33:
			var label := _byte()
			if label == 249:
				if _at + 6 > _data.size() or _byte() != 4:
					break
				var flags := _byte()
				var delay := _short()
				var clear_index := _byte()
				if _byte() != 0 or ((flags >> 2) & 7) > 3:
					break
				controls = {"disposal": (flags >> 2) & 7, "transparent": clear_index if flags & 1 else -1, "ms": delay * 10}
			else:
				var extension := _blocks()
				if extension.is_empty() and _at > _data.size():
					break
				if label == 255 and extension.size() >= 14 and extension.slice(0, 11).get_string_from_ascii() in ["NETSCAPE2.0", "ANIMEXTS1.0"] and extension[11] == 1:
					var repeats := extension.decode_u16(12)
					plays = repeats + 1 if repeats else 0
				elif label == 1:
					# Plain text is a graphic block. It consumes a pending graphic
					# control, even though its text is outside the artwork import.
					controls = {"disposal": 0, "transparent": -1, "ms": 0}
			continue
		if kind != 44 or _at + 9 > _data.size():
			break
		if frames.size() >= MAX_FRAMES or extent.x * extent.y * (frames.size() + 1) > MAX_PIXELS or not Artwork.memory_available(Artwork.pixel_bytes(extent) * 4):
			return {"error": "This GIF has too many or too-large pictures. Use a shorter or smaller copy."}
		var area := Rect2i(_short(), _short(), _short(), _short())
		var flags := _byte()
		if not area.has_area() or not Rect2i(Vector2i.ZERO, extent).encloses(area):
			break
		var palette := _table(flags) if flags & 128 else global_table
		var bits := _byte()
		if bits < 2 or bits > 8 or palette.is_empty():
			break
		var codes := _blocks()
		var indices := _lzw(codes, bits, area.get_area())
		if indices.is_empty():
			break
		var tile := _rgba(indices, area.size, palette, controls.transparent, bool(flags & 64))
		if not tile:
			break
		if frames.is_empty() and controls.transparent < 0 and background_index * 3 + 2 < global_table.size():
			var base := background_index * 3
			background = Color8(global_table[base], global_table[base + 1], global_table[base + 2])
			screen.fill(background)
		var restored: Image = screen.duplicate() if controls.disposal == 3 else null
		screen.blit_rect_mask(tile, tile, Rect2i(Vector2i.ZERO, area.size), area.position)
		frames.append({"image": screen.duplicate(), "ms": controls.ms})
		match controls.disposal:
			2: screen.fill_rect(area, Artwork.CLEAR if controls.transparent >= 0 else background)
			3: screen = restored
		controls = {"disposal": 0, "transparent": -1, "ms": 0}
	return {"error": INVALID}


func _byte() -> int:
	if _at >= _data.size():
		_at = _data.size() + 1
		return -1
	var value := int(_data[_at])
	_at += 1
	return value


func _short() -> int:
	var low := _byte()
	var high := _byte()
	return low | (high << 8)


func _table(flags: int) -> PackedByteArray:
	if not (flags & 128):
		return PackedByteArray()
	var end := _at + 3 * (2 << (flags & 7))
	if end > _data.size():
		_at = _data.size() + 1
		return PackedByteArray()
	var table := _data.slice(_at, end)
	_at = end
	return table


func _blocks() -> PackedByteArray:
	var result := PackedByteArray()
	var count := _byte()
	while count > 0 and _at + count <= _data.size():
		result.append_array(_data.slice(_at, _at + count))
		_at += count
		count = _byte()
	if count != 0:
		_at = _data.size() + 1
		return PackedByteArray()
	return result


static func _lzw(bytes: PackedByteArray, initial: int, expected: int) -> PackedByteArray:
	var clear := 1 << initial
	var end := clear + 1
	var width := initial + 1
	var slot := end + 1
	var prefix := PackedInt32Array()
	var suffix := PackedByteArray()
	var stack := PackedByteArray()
	prefix.resize(4096)
	suffix.resize(4096)
	stack.resize(4097)
	var output := PackedByteArray()
	output.resize(expected)
	var used := 0
	var bucket := 0
	var available := 0
	var at := 0
	var previous := -1
	var first := 0
	while true:
		while available < width:
			if at >= bytes.size():
				return PackedByteArray()
			bucket |= int(bytes[at]) << available
			available += 8
			at += 1
		var code := bucket & ((1 << width) - 1)
		bucket >>= width
		available -= width
		if code == clear:
			slot = end + 1
			width = initial + 1
			previous = -1
			continue
		if code == end:
			return output if used == expected else PackedByteArray()
		if code > slot or (previous < 0 and code >= clear):
			return PackedByteArray()
		var cursor := code
		var depth := 0
		if code == slot:
			stack[depth] = first
			depth += 1
			cursor = previous
		while cursor > end and depth < 4096:
			stack[depth] = suffix[cursor]
			depth += 1
			cursor = prefix[cursor]
		if cursor < 0 or cursor >= clear or used + depth + 1 > expected:
			return PackedByteArray()
		first = cursor
		output[used] = first
		used += 1
		while depth > 0:
			depth -= 1
			output[used] = stack[depth]
			used += 1
		if previous >= 0 and slot < 4096:
			prefix[slot] = previous
			suffix[slot] = first
			slot += 1
			if slot == (1 << width) and width < 12:
				width += 1
		previous = code
	return PackedByteArray()


static func _rgba(indices: PackedByteArray, size: Vector2i, palette: PackedByteArray, transparent: int, interlaced: bool) -> Image:
	var pixels := PackedByteArray()
	pixels.resize(indices.size() * 4)
	var rows := PackedInt32Array()
	if interlaced:
		for pass_info in [[0, 8], [4, 8], [2, 4], [1, 2]]:
			for y in range(pass_info[0], size.y, pass_info[1]):
				rows.append(y)
	else:
		rows.resize(size.y)
		for y in size.y:
			rows[y] = y
	var at := 0
	for y in rows:
		var output := y * size.x * 4
		for x in size.x:
			var index := int(indices[at])
			if index != transparent:
				var rgb := index * 3
				if rgb + 2 >= palette.size():
					return null
				pixels[output] = palette[rgb]
				pixels[output + 1] = palette[rgb + 1]
				pixels[output + 2] = palette[rgb + 2]
				pixels[output + 3] = 255
			output += 4
			at += 1
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, pixels)
