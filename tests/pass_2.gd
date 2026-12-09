extends SceneTree

const RootScene = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Profile = preload("res://src/character_profile.gd")
const Demo = preload("res://src/demo_art.gd")
const PassOneFixture := "res://tests/fixtures/pass-1-two-layers.pixelstudio"

var checks := 0
var failures := 0
var location := ""


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	location = ProjectSettings.globalize_path("res://build/pass-2-verify-" + Crypto.new().generate_random_bytes(5).hex_encode())
	check(DirAccess.make_dir_recursive_absolute(location) == OK, "create an isolated test folder")
	_test_scout_fidelity()
	var guided_studio = RootScene.instantiate()
	guided_studio.personal_folder = location.path_join("guided-profile")
	guided_studio.preferences_path = ""
	root.add_child(guided_studio)
	await process_frame
	await _guided_walkthrough(guided_studio)
	guided_studio.queue_free()
	await process_frame
	var studio = RootScene.instantiate()
	studio.personal_folder = location.path_join("test-profile")
	studio.preferences_path = location.path_join("workspace.cfg")
	root.add_child(studio)
	await process_frame
	await _walkthrough(studio)
	await _independent_work(studio)
	await _compatibility(studio)
	studio.queue_free()
	await process_frame
	var reopened = RootScene.instantiate()
	reopened.personal_folder = location.path_join("test-profile")
	reopened.preferences_path = location.path_join("workspace.cfg")
	root.add_child(reopened)
	await process_frame
	check(not reopened._tips and reopened._recent.size() >= 3, "optional guidance and recent work survive a restart")
	reopened.queue_free()
	await process_frame
	print("Pass 2: %d checks, %d failures." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_scout_fidelity() -> void:
	var source := Image.new()
	var status := source.load_png_from_buffer(FileAccess.get_file_as_bytes(Demo.SCOUT_IMAGE))
	check(status == OK and source.get_size() == Vector2i(1024, 1536), "the studio ships the full original scout illustration")
	if status != OK:
		return
	var expected := source.get_region(Demo.SCOUT_CROP)
	expected.resize(400, 640, Image.INTERPOLATE_NEAREST)
	expected.convert(Image.FORMAT_RGBA8)
	var scout := Profile.new()
	var drawing := scout.to_artwork()
	check(drawing.dimensions == Vector2i(400, 640), "the scout uses the detailed drawing and export size")
	check(scout.state.choices.armor == 0 and scout.state.choices.weapon == 0, "the new scout starts with the illustrated coat and no gear layers")
	var original := expected.get_data()
	var rendered := drawing.composite().get_data()
	var matches := original.size() == rendered.size()
	if matches:
		for i in range(0, original.size(), 4):
			var alpha := original[i + 3]
			if alpha != rendered[i + 3]:
				matches = false
				break
			if alpha == 0:
				continue
			# Godot can round a color channel by one unit at a translucent edge.
			var tolerance := 0 if alpha == 255 else 1
			for channel in range(i, i + 3):
				if absi(original[channel] - rendered[channel]) > tolerance:
					matches = false
					break
			if not matches:
				break
	check(matches, "default character preview preserves the source cutout’s colors and transparency")


func _guided_walkthrough(studio: Node) -> void:
	_click(studio, "WelcomeCharacter")
	var view = studio._character
	check(view.guided and view.step == 0, "new characters start with the guide instead of the full list")
	var name := view.find_child("CharacterName", true, false) as LineEdit
	name.text = "Harbor guard"
	name.text_submitted.emit(name.text)
	_click(view, "starterChoice1")
	check(studio.character.state.choices.armor == 2 and studio.character.state.choices.weapon == 1 and studio.character.state.choices.shield == 1, "the chosen role applies a matching starting outfit and equipment")
	_click(view, "CharacterNext")
	var haircut := view.find_child("hairstyleChoice0", true, false) as Button
	check(haircut != null and haircut.text.contains("Suggested") and haircut.icon != null, "appearance explains and pictures a suggested hair shape")
	check(view.find_child("faceChoice0", true, false) == null, "guided appearance asks one question and keeps finer controls out of the decision")
	_click(view, "CharacterNext")
	var outfit := view.find_child("outfitChoice1", true, false) as Button
	check(outfit != null and outfit.text.contains("Suggested"), "clothing recommendation follows the starting role")
	_click(view, "GuidePageDetails")
	_click(view, "clothChoice3")
	_click(view, "CharacterNext")
	check(view.guided and view.find_child("kitChoice1", true, false) != null and studio.character.state.choices.cloth == 3, "a detail change returns to the next guided question")
	var outfit_before: Dictionary = studio.character.state.choices.duplicate()
	var preview_before: PackedByteArray = view.preview_image().get_data()
	_click(view, "kitChoice2")
	check(studio.character.state.choices.weapon == 2 and studio.character.state.choices.shield == 0 and studio.character.state.choices.accessory == 1, "equipment guide applies the pictured set together")
	check(preview_before != view.preview_image().get_data(), "the equipment suggestion updates the live character")
	view.undo()
	check(studio.character.state.choices == outfit_before, "one undo restores the previous equipment set")
	view.redo()
	_click(view, "GuideMode")
	_click(view, "shieldChoice2")
	_click(view, "GuideMode")
	check(view.guided and view._suggestion.text.contains("Your own equipment mix") and studio.character.state.choices.shield == 2, "switching guide mode preserves individual choices")
	_click(view, "CharacterNext")
	check(view.step == 4 and not view._controls.get_children().any(func(child: Node) -> bool: return child is CheckBox), "guided review shows a summary instead of extra options")
	_click(view, "CharacterNext")
	_click(view, "CharacterAction_save")
	var saved_path := location.path_join("guided.pixelcharacter")
	await _select_file(studio, "Save an editable character", saved_path)
	var saved := Profile.load_character(saved_path)
	check(saved.has("character") and saved.character.title() == "Harbor guard" and saved.character.state.choices.shield == 2, "guide reaches a saved editable character")
	_click(view, "CharacterAction_export")
	var image_path := location.path_join("guided.png")
	await _select_file(studio, "Save a finished character image", image_path)
	var picture := Artwork.decode_png(FileAccess.get_file_as_bytes(image_path))
	check(picture != null and picture.get_size() == Demo.FIGURE and picture.get_pixel(0, 0).a == 0.0, "guide exports the larger sample artwork with transparency")
	check(picture != null and picture.get_used_rect().size.y > 130, "the revised adult sprite has a full-height rendered figure")


func _walkthrough(studio: Node) -> void:
	check(studio._welcome.visible and studio.character == null, "launch starts at Welcome with no active character")
	check(studio.find_child("WelcomeAssist", true, false) is Button, "welcome provides access to Create Artwork")
	_click(studio, "WelcomeCharacter")
	await process_frame
	var view = studio._character
	check(studio._workspace == "Fashion Studio" and view.step == 0, "welcome starts guided creation")
	var name := view.find_child("CharacterName", true, false) as LineEdit
	if name == null:
		check(false, "there is a name field")
		return
	name.text = "Alder Scout"
	name.text_submitted.emit(name.text)
	check(studio.character.title() == "Alder Scout" and studio.character.dirty(), "name is editable and marks unsaved changes")
	var starter := view.find_child("starterChoice2", true, false) as Button
	check(starter != null and starter.icon != null, "starting looks have thumbnails")
	_click(view, "starterChoice2")
	_click(view, "CharacterNext")
	check(view.step == 1, "next goes to Appearance")
	_click(view, "GuideMode")
	var original: PackedByteArray = view.preview_image().get_data()
	check((view.find_child("hairstyleChoice0", true, false) as Button).icon != null, "hairstyle choices have thumbnails")
	_click(view, "hairstyleChoice0")
	_click(view, "faceChoice1")
	_click(view, "buildChoice1")
	_click(view, "skinChoice3")
	_click(view, "hairChoice1")
	check(original != view.preview_image().get_data(), "appearance choices update the preview")
	var changed: PackedByteArray = view.preview_image().get_data()
	view.undo()
	check(changed != view.preview_image().get_data(), "undo reverses an appearance change")
	view.redo()
	check(changed == view.preview_image().get_data(), "redo restores the same preview")
	view.show_step(0)
	_click(view, "starterChoice0")
	await process_frame
	var change_look := _dialog(view, "Use a different starting look?")
	check(change_look != null and changed == view.preview_image().get_data(), "choosing a new starting look protects existing customization")
	if change_look:
		change_look.hide()
		change_look.canceled.emit()
		await process_frame
	view.show_step(1)
	view._reset_group(view.APPEARANCE)
	check(studio.character.state.choices.hair == Profile.DEFAULTS[2].hair and studio.character.state.choices.weapon == Profile.DEFAULTS[2].weapon, "reset this page affects only the appearance choices")
	view.undo()
	check(changed == view.preview_image().get_data(), "appearance page reset is reversible")
	_click(view, "CharacterNext")
	_click(view, "outfitChoice1")
	_click(view, "clothChoice0")
	_click(view, "CharacterNext")
	_click(view, "armorChoice2")
	_click(view, "weaponChoice2")
	_click(view, "shieldChoice1")
	_click(view, "accessoryChoice2")
	var appearance: Dictionary = studio.character.state.choices.duplicate()
	_click(view, "CharacterNext")
	check(view.step == 4 and view._preview.texture != null, "review displays the assembled character")
	view._toggle_part(false, "Shield")
	var hidden: PackedByteArray = view.preview_image().get_data()
	view._toggle_part(true, "Shield")
	check(hidden != view.preview_image().get_data(), "review visibility changes the artwork")
	view._confirm_reset()
	await process_frame
	var reset := _dialog(view, "Reset this character?")
	check(reset != null and studio.character.state.choices == appearance, "whole-character reset waits for confirmation")
	if reset:
		reset.hide()
		reset.canceled.emit()
		await process_frame
	_click(view, "CharacterBack")
	check(view.step == 3 and studio.character.state.choices == appearance, "back preserves equipment and earlier choices")
	_click(view, "CharacterNext")
	_click(view, "CharacterNext")
	check(view.step == 5 and studio.character.state.choices == appearance, "returning to Finish preserves every choice")
	_click(view, "CharacterAction_save")
	await _select_file(studio, "Save an editable character", location.path_join("alder.pixelcharacter"))
	var first := Profile.load_character(location.path_join("alder.pixelcharacter"))
	check(first.has("character") and first.character.state == studio.character.state, "save restores the name and every customization choice")
	_click(view, "CharacterAction_export")
	var png := location.path_join("alder.png")
	await _select_file(studio, "Save a finished character image", png)
	var image := Artwork.decode_png(FileAccess.get_file_as_bytes(png))
	check(image != null and image.get_pixel(0, 0).a == 0.0 and image.get_used_rect().has_area(), "finished character image contains artwork with a transparent corner")
	check(image != null and image.get_data() == view.preview_image().get_data(), "finished image matches the preview exactly")


func _independent_work(studio: Node) -> void:
	var view = studio._character
	var original_path := location.path_join("alder.pixelcharacter")
	var original_bytes := FileAccess.get_file_as_bytes(original_path)
	var original: Profile = studio.character
	var original_state := original.state.duplicate(true)
	_click(view, "CharacterAction_duplicate")
	check(studio.character != original and studio.character.path.is_empty() and studio.character.title() == "Alder Scout copy", "duplicate starts an independent unsaved character")
	view.show_step(3)
	_click(view, "weaponChoice1")
	_click(view, "armorChoice0")
	check(original.state == original_state, "customizing the duplicate leaves the original model unchanged")
	studio._save_character_to(original_path, Callable())
	await process_frame
	var protected := _dialog(studio, "Choose a different file name")
	check(protected != null and FileAccess.get_file_as_bytes(original_path) == original_bytes, "duplicate cannot overwrite the original character")
	if protected:
		protected.hide()
		protected.canceled.emit()
		await process_frame
	var duplicate_path := location.path_join("variation.pixelcharacter")
	studio._request_character("save")
	await _select_file(studio, "Save an editable character", duplicate_path)
	check(FileAccess.get_file_as_bytes(original_path) == original_bytes and FileAccess.file_exists(duplicate_path), "saving variation leaves original bytes unchanged")
	studio._request_character("new")
	await process_frame
	view.find_child("CharacterName", true, false).text = "Keep Watch"
	view.flush_name()
	_click(view, "starterChoice1")
	view.show_step(3)
	_click(view, "weaponChoice0")
	var second_path := location.path_join("watch.pixelcharacter")
	studio._request_character("save")
	await _select_file(studio, "Save an editable character", second_path)
	var second := Profile.load_character(second_path)
	check(second.has("character") and second.character.title() == "Keep Watch", "save a second character under its own name")
	check(second.has("character") and second.character.state.choices.armor == 2 and second.character.state.choices.weapon == 0, "second save keeps its own armor and weapon")
	check(Profile.load_character(original_path).character.state == original_state, "reopening the first save restores its own appearance and equipment")
	studio._request_character("open")
	await _select_file(studio, "Open an editable character", original_path)
	check(studio.character.state == original_state, "opening through Fashion Studio restores the saved options")
	view.show_step(5)
	_click(view, "CharacterAction_draw")
	check(studio._workspace == "Draw Artwork" and studio.document.layers.size() == Profile.PARTS.size(), "manual copy opens as editable separate layers")
	var copy: Artwork = studio.document
	copy.begin_pixels()
	copy.paint_line(Vector2i.ZERO, Vector2i.ZERO, Color.GOLD)
	copy.finish_pixels()
	check(copy.composite().get_pixel(0, 0).a > 0.0 and view.preview_image().get_pixel(0, 0).a == 0.0, "editing drawing pixels does not affect the original character")
	studio._show_workspace("Fashion Studio")
	check(studio.character.state == original_state and studio.document == copy, "switching modes keeps both sets of work")
	_click(view, "CharacterAction_draw")
	await process_frame
	var confirm := _dialog(studio, "Save changes?")
	check(confirm != null and studio.document == copy, "requesting a new drawing copy protects the current unsaved drawing")
	if confirm:
		confirm.hide()
		confirm.canceled.emit()
		await process_frame
	check(studio.document == copy and studio._workspace == "Fashion Studio", "cancel keeps both the drawing and guided choices")


func _compatibility(studio: Node) -> void:
	var old := Artwork.load_project(PassOneFixture)
	check(old.has("document"), "open a file produced by Pass 1")
	if old.has("document"):
		var drawing: Artwork = old.document
		check(drawing.dimensions == Vector2i(32, 32) and drawing.layers.size() == 2 and drawing.selected == 1, "Pass 1 preserves canvas size, layer order, and selection")
		check(drawing.layers[0].image.get_pixel(8, 8).a == 1.0 and drawing.composite().get_pixel(0, 0).a == 0.0, "Pass 1 artwork pixels and transparency remain intact")
		var copy: Artwork = drawing.copy_for_variation()
		copy.begin_pixels()
		copy.paint_line(Vector2i.ZERO, Vector2i.ZERO, Color.GOLD)
		copy.finish_pixels()
		check(copy.path.is_empty() and copy.protected_path == drawing.path and copy.title.ends_with(" copy"), "drawing duplication keeps the original file protected")
		check(copy.composite().get_pixel(0, 0).a > 0.0 and drawing.composite().get_pixel(0, 0).a == 0.0, "drawing duplication preserves independent editable pixels")
	studio._change_tips(false)
	check(not studio._editor._tool_hint.visible and not studio._character.extra_tips, "extra guidance can be turned off in both workspaces")
	studio._quick_start()
	await process_frame
	var guide := _dialog(studio, "Quick start")
	check(guide != null, "help stays available when extra guidance is off")
	if guide:
		guide.hide()
		guide.canceled.emit()
		await process_frame


func _click(parent: Node, name: String) -> void:
	var button := parent.find_child(name, true, false) as Button
	check(button != null, "find " + name)
	if button:
		button.pressed.emit()


func _select_file(parent: Node, heading: String, path: String) -> void:
	await process_frame
	var picker := _dialog(parent, heading) as FileDialog
	check(picker != null, "file picker opens for " + heading)
	if picker:
		picker.file_selected.emit(path)
		await process_frame


func _dialog(parent: Node, heading: String) -> AcceptDialog:
	for child in parent.get_children():
		if child is AcceptDialog and child.title == heading:
			return child
	return null
