extends SceneTree

const Artwork = preload("res://src/artwork.gd")
const Project = preload("res://src/animation_project.gd")
const FrameArt = preload("res://src/animation_art.gd")
const TEST_KEY := "fixture-only-upgrade-no-network"
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String) -> String:
	var arguments := OS.get_cmdline_user_args()
	var index := arguments.find(name)
	return arguments[index + 1] if index >= 0 and index + 1 < arguments.size() else ""


func _check(ok: bool, label: String) -> bool:
	checks += 1
	failures += int(not ok)
	print(("PASS " if ok else "FAIL ") + label)
	return ok


func _run() -> void:
	var home := _arg("--artwork-home")
	var fixture := _arg("--picture")
	var expected := _arg("--version")
	if home.is_empty() or not home.is_absolute_path() or fixture.is_empty() or expected.is_empty():
		quit(2)
		return
	if not _check(str(ProjectSettings.get_setting("application/config/version")) == expected, "Expected release " + expected):
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await process_frame
	await process_frame
	var studio := current_scene
	var picture := Artwork.decode_png(FileAccess.get_file_as_bytes(fixture))
	if not studio or not picture or studio.personal_folder.replace("\\", "/") != home.simplify_path().replace("\\", "/"):
		printerr("Expected the test artwork home and a synthetic picture.")
		quit(2)
		return
	var drawing_path := home.path_join("Upgrade artwork.pixelstudio")
	var motion_path := home.path_join("Upgrade animation.pixelmotion")
	if expected == "1.5.0" or OS.get_cmdline_user_args().has("--seed-existing"):
		_seed(studio, picture, drawing_path, motion_path)
	else:
		await _inspect(studio, picture, drawing_path, motion_path)
	print("Profile upgrade " + expected + " · %d checks, %d failures." % [checks, failures])
	quit(int(failures > 0))


func _seed(studio: Control, picture: Image, drawing_path: String, motion_path: String) -> void:
	var drawing := Artwork.new(picture.get_size())
	drawing.title = "Upgrade artwork"
	drawing.layers[0] = Artwork.make_layer("Fixture", picture)
	_check(drawing.save_project(drawing_path) == OK, "Older release saves editable artwork")
	var art: FrameArt = FrameArt.capture(drawing).art
	var motion := Project.new(picture.get_size(), art)
	motion.set_master(picture, "Upgrade art")
	motion.add_sequence("Walking", "Front", "", true)
	_check(motion.save(motion_path) == OK, "Older release saves an animation with approved artwork")
	studio._tips = false
	studio._remember(drawing_path, "Upgrade artwork", "Drawing")
	studio._remember(motion_path, "Upgrade animation", "Animation")
	var assist = studio._assisted
	_check(assist._vault.keep(TEST_KEY), "Older release protects the synthetic test credential")
	_check(assist.store.set_allowance(17300000), "Older release saves a local allowance")
	var reservation: int = assist.store.reserve(17000, "openai", "Synthetic fixture")
	_check(reservation >= 0 and assist.store.settle(reservation, {"cost": 11000}), "Older release writes synthetic usage without contacting a provider")
	_check(assist.store.add_result(picture, [], {"draft": "Synthetic upgrade result", "instructions": "Saved before upgrade.", "simulated": true, "mode": 0}).is_empty(), "Older release writes Creation History")
	assist.provider_preferences.set_value("prompt", "custom", "Saved on 1.5.0")
	assist.save_providers()


func _inspect(studio: Control, picture: Image, drawing_path: String, motion_path: String) -> void:
	var assist = studio._assisted
	_check(assist._vault.restore() == TEST_KEY and assist.cloud.ready_to_create(), "Updated release reads the same protected synthetic credential")
	_check(assist.store.allowance_for("openai") == 17300000 and assist.store.monthly_estimate("openai") == 11000, "Updated release preserves the test allowance and usage")
	_check(not studio._tips and studio._recent.size() == 2, "Guidance preference and recent artwork remain discoverable")
	_check(assist.provider_preferences.get_value("prompt", "custom", "") == "Saved on 1.5.0", "The previous custom prompt remains available for migration")
	var entry: Dictionary = assist.store.results[0]
	_check(entry.instructions == "Saved before upgrade." and assist.store.open_image(entry.picture).get_data() == picture.get_data(), "Updated release reads the same History instructions and pixels")
	studio._open_saved_path(drawing_path)
	await process_frame
	_check(studio.document != null and studio.document.composite().get_data() == picture.get_data(), "Updated release opens the older editable drawing")
	studio._animation.open_file(motion_path, "Character Production")
	await process_frame
	var motion: Project = studio._animation.view.project
	_check(motion != null and motion.movement_indices().size() == 2 and motion.master_picture().get_data() == picture.get_data(), "Updated release opens both older movements and approved artwork")
