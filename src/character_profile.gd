extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const EXTENSION := "pixelcharacter"
const KIND := "pixel-art-studio-character"
const VERSION := 1
const PARTS := ["Body", "Clothing", "Armor", "Hair", "Weapon", "Shield", "Accessory"]
const STARTERS := ["Trail scout", "Keep guard", "Grove wanderer"]
const DEFAULTS := [
	{"skin": 0, "hair": 0, "cloth": 0, "hairstyle": 1, "face": 0, "build": 0, "outfit": 0, "armor": 1, "weapon": 1, "shield": 0, "accessory": 0},
	{"skin": 2, "hair": 3, "cloth": 1, "hairstyle": 0, "face": 1, "build": 1, "outfit": 1, "armor": 2, "weapon": 1, "shield": 1, "accessory": 0},
	{"skin": 1, "hair": 2, "cloth": 2, "hairstyle": 2, "face": 2, "build": 0, "outfit": 2, "armor": 0, "weapon": 2, "shield": 0, "accessory": 1},
]
const CHOICE_COUNTS := {"skin": 4, "hair": 4, "cloth": 4, "hairstyle": 3, "face": 3, "build": 2, "outfit": 3, "armor": 3, "weapon": 3, "shield": 3, "accessory": 3}
const CHOICE_PARTS := {"skin": "Body", "face": "Body", "build": "Body", "hair": "Hair", "hairstyle": "Hair", "cloth": "Clothing", "outfit": "Clothing", "armor": "Armor", "weapon": "Weapon", "shield": "Shield", "accessory": "Accessory"}

var state: Dictionary
var path := ""
var protected_path := ""
var _saved: Dictionary
var _past: Array[Dictionary] = []
var _future: Array[Dictionary] = []


func _init() -> void:
	var visibility := {}
	for part in PARTS:
		visibility[part] = true
	state = {"name": "", "starter": 0, "choices": DEFAULTS[0].duplicate(), "visibility": visibility}
	_saved = state.duplicate(true)


func title() -> String:
	return state.name if not state.name.is_empty() else "Untitled character"


func dirty() -> bool:
	return state != _saved


func mark_saved(file_path: String) -> void:
	path = file_path
	_saved = state.duplicate(true)


func rename(value: String) -> void:
	var updated := state.duplicate(true)
	updated.name = value.strip_edges().left(80)
	_apply(updated)


func choose(key: String, index: int) -> void:
	choose_parts({key: index})


func choose_parts(choices: Dictionary) -> void:
	var updated := state.duplicate(true)
	for key in choices:
		updated.choices[key] = choices[key]
		updated.visibility[CHOICE_PARTS[key]] = true
	_apply(updated)


func set_visible(part: String, visible: bool) -> void:
	var updated := state.duplicate(true)
	updated.visibility[part] = visible
	_apply(updated)


func starter(index: int) -> void:
	var updated := state.duplicate(true)
	updated.starter = index
	updated.choices = DEFAULTS[index].duplicate()
	for part in PARTS:
		updated.visibility[part] = true
	_apply(updated)


func has_custom_choices() -> bool:
	return state.choices != DEFAULTS[state.starter] or state.visibility.values().has(false)


func reset_choices(keys: Array) -> void:
	var updated := state.duplicate(true)
	for key in keys:
		updated.choices[key] = DEFAULTS[state.starter][key]
	_apply(updated)


func can_undo() -> bool:
	return not _past.is_empty()


func can_redo() -> bool:
	return not _future.is_empty()


func undo() -> void:
	if can_undo():
		_future.append(state)
		state = _past.pop_back()


func redo() -> void:
	if can_redo():
		_past.append(state)
		state = _future.pop_back()


func _apply(updated: Dictionary) -> void:
	if updated == state:
		return
	_past.append(state)
	if _past.size() > 48:
		_past.pop_front()
	state = updated
	_future.clear()


func copy_for_variation():
	var copy = new()
	copy.state = state.duplicate(true)
	copy.state.name = title().left(75) + " copy"
	copy.protected_path = path if not path.is_empty() else protected_path
	return copy


func to_artwork() -> Artwork:
	var doc := Artwork.new(Demo.FIGURE)
	doc.title = title() + " artwork"
	doc.layers.clear()
	var images := Demo.character(state.choices)
	for part in PARTS:
		doc.layers.append(Artwork.make_layer(part, images[part], state.visibility[part]))
	doc.selected = doc.layers.size() - 1
	return doc


func serialize() -> PackedByteArray:
	return JSON.stringify({"format": KIND, "version": VERSION, "character": state}).to_utf8_buffer()


static func load_character(file_path: String) -> Dictionary:
	var file := Artwork.read_local(file_path, 64 * 1024)
	if file.has("error"):
		return {"error": "The file could not be read. Make sure it is available on this computer and try again."}
	var parser := JSON.new()
	if parser.parse(file.bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "This file does not contain a readable character. Choose an editable character saved by Pixel Art Studio."}
	var data: Dictionary = parser.data
	if data.get("format") != KIND:
		return {"error": "Choose an editable character saved by Pixel Art Studio."}
	if data.get("version") != VERSION:
		return {"error": "This character uses a different save version. Try opening it with the studio version that saved it."}
	var saved: Variant = data.get("character")
	if not saved is Dictionary or not saved.get("name") is String or saved.name.length() > 80:
		return {"error": "The character name is missing or damaged. Try an earlier copy of this character."}
	if not _valid_option(saved.get("starter"), STARTERS.size()) or not saved.get("choices") is Dictionary or not saved.get("visibility") is Dictionary:
		return {"error": "Some character choices are missing. Try an earlier copy of this character."}
	var profile = new()
	profile.state.name = saved.name
	profile.state.starter = int(saved.starter)
	for key in CHOICE_COUNTS:
		var choice: Variant = saved.choices.get(key)
		if not _valid_option(choice, CHOICE_COUNTS[key]):
			return {"error": "A character choice could not be restored. Try an earlier copy of this character."}
		profile.state.choices[key] = int(choice)
	for part in PARTS:
		var visible: Variant = saved.visibility.get(part)
		if not visible is bool:
			return {"error": "A part of the character could not be restored. Try an earlier copy of this character."}
		profile.state.visibility[part] = visible
	profile.mark_saved(file_path)
	return {"character": profile}


static func _valid_option(value: Variant, count: int) -> bool:
	return (value is int or value is float) and value >= 0 and value < count and float(value) == floorf(float(value))
